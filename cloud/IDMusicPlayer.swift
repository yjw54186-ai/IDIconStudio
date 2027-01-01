// 自有播放器:AVPlayer 队列 + 系统 Now Playing/灵动岛 + 远程控制。
// 前台也发布 Now Playing(隐藏实时活动后岛走系统,前台抑制正是
// 岛消失根因之一);封面带 UA/Referer 下载,占位先行真图回填。
import AVFoundation
import Combine
import Foundation
import MediaPlayer
import UIKit

@MainActor
final class IDMusicPlayer: NSObject, ObservableObject {
    static let shared = IDMusicPlayer()
    @Published private(set) var queue: [IDMJSON] = []
    @Published private(set) var index = -1
    @Published private(set) var isPlaying = false
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var lyricLines: [(time: Double, text: String)] = []
    @Published private(set) var lastError: String?

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var artwork: UIImage?
    private var artworkKey = ""
    private var remoteInstalled = false

    var current: IDMJSON? {
        queue.indices.contains(index) ? queue[index] : nil
    }
    var title: String { current?["title"] as? String ?? "" }
    var artist: String {
        if let s = current?["artists"] as? String { return s }
        if let arr = current?["artists"] as? [IDMJSON] {
            return arr.compactMap { $0["name"] as? String }
                .joined(separator: " / ")
        }
        return ""
    }
    var album: String {
        if let s = current?["album"] as? String { return s }
        return (current?["album"] as? IDMJSON)?["name"] as? String ?? ""
    }
    var coverURL: String { current?["coverUrl"] as? String ?? "" }
    var activeLyric: String {
        lyricLines.last { $0.time <= position }?.text ?? ""
    }

    func play(queue: [IDMJSON], startAt: Int) {
        self.queue = queue
        Task { await playAt(startAt) }
    }

    func playAt(_ i: Int) async {
        guard queue.indices.contains(i) else { return }
        index = i
        let song = queue[i]
        lyricLines = []
        do {
            let source = try await IDMusicHost.shared.audioSource(song: song)
            guard let urlString = source["url"] as? String,
                  let url = URL(string: urlString) else {
                throw IDMError.message("取流地址无效")
            }
            if source["encryption"] != nil {
                throw IDMError.message("加密音频暂不支持(qmc/qishui)")
            }
            let asset = AVURLAsset(url: url, options: [
                "AVURLAssetHTTPHeaderFieldsKey": [
                    "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 "
                        + "like Mac OS X) AppleWebKit/605.1.15",
                    "Referer": coverURL,
                ]])
            let item = AVPlayerItem(asset: asset)
            if player == nil {
                player = AVPlayer(playerItem: item)
                installObservers()
            } else {
                player?.replaceCurrentItem(with: item)
            }
            configureSession()
            player?.play()
            isPlaying = true
            lastError = nil
            publishNowPlaying()
            loadArtwork()
            Task {
                if let lyrics = await IDMusicHost.shared.lyrics(song: song),
                   self.index == i {
                    self.lyricLines = Self.parseLRC(
                        lyrics["lrc"] as? String ?? "")
                    self.publishNowPlaying()
                }
            }
            NSLog("[IDMusicHost] playing %@ - %@", title, artist)
        } catch {
            lastError = error.localizedDescription
            isPlaying = false
            NSLog("[IDMusicHost] play failed: %@", lastError ?? "")
        }
    }

    func toggle() {
        guard player != nil else { return }
        if isPlaying { player?.pause() } else {
            configureSession(); player?.play()
        }
        isPlaying.toggle()
        publishNowPlaying()
    }
    func next() {
        guard !queue.isEmpty else { return }
        Task { await playAt((index + 1) % queue.count) }
    }
    func previous() {
        guard !queue.isEmpty else { return }
        Task { await playAt((index - 1 + queue.count) % queue.count) }
    }
    func seek(_ seconds: Double) {
        player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        position = seconds
        publishNowPlaying()
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        let mix = UserDefaults.standard.object(forKey: "ce.musicMix") == nil
            || UserDefaults.standard.bool(forKey: "ce.musicMix")
        try? session.setCategory(
            .playback, mode: .default,
            options: mix ? [.mixWithOthers] : [])
        try? session.setActive(true)
    }

    private func installObservers() {
        timeObserver = player?.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.position = time.seconds.isFinite ? time.seconds : 0
                if let d = self.player?.currentItem?.duration.seconds,
                   d.isFinite, d > 0 { self.duration = d }
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.next() }
        }
        installRemoteCommands()
    }

    private func installRemoteCommands() {
        guard !remoteInstalled else { return }
        remoteInstalled = true
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.isPlaying == false { self?.toggle() }
            }; return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.isPlaying == true { self?.toggle() }
            }; return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.toggle() }; return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.next() }; return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.previous() }; return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let e = event as? MPChangePlaybackPositionCommandEvent {
                MainActor.assumeIsolated { self?.seek(e.positionTime) }
            }
            return .success
        }
    }

    func publishNowPlaying() {
        guard current != nil else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        let dur = duration > 0 ? duration
            : ((current?["durationMs"] as? NSNumber)?.doubleValue ?? 0) / 1000
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: artist,
            MPMediaItemPropertyAlbumTitle: album,
            MPMediaItemPropertyPlaybackDuration: dur,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyMediaType:
                MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        let image = artwork ?? Self.placeholderArtwork()
        info[MPMediaItemPropertyArtwork] =
            MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = info
        center.playbackState = isPlaying ? .playing : .paused
    }

    private func loadArtwork() {
        let key = coverURL
        guard !key.isEmpty, key != artworkKey else { return }
        artworkKey = key
        artwork = nil
        publishNowPlaying()
        Task {
            guard let url = URL(string: key) else { return }
            var req = URLRequest(url: url)
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
                         + "AppleWebKit/605.1.15",
                         forHTTPHeaderField: "User-Agent")
            req.setValue(url.scheme.map { "\($0)://\(url.host ?? "")/" } ?? "",
                         forHTTPHeaderField: "Referer")
            if let (data, _) = try? await URLSession.shared.data(for: req),
               let image = UIImage(data: data), self.artworkKey == key {
                self.artwork = image
                self.publishNowPlaying()
            }
        }
    }

    static func placeholderArtwork() -> UIImage {
        let size = CGSize(width: 512, height: 512)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(red: 0.16, green: 0.18, blue: 0.24, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let note = "♪" as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 230, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92)]
            let box = note.size(withAttributes: attrs)
            note.draw(at: CGPoint(x: (size.width - box.width) / 2,
                                  y: (size.height - box.height) / 2),
                      withAttributes: attrs)
        }
    }

    static func parseLRC(_ lrc: String) -> [(time: Double, text: String)] {
        var out: [(Double, String)] = []
        for line in lrc.split(separator: "\n") {
            var rest = String(line)
            var times: [Double] = []
            while rest.hasPrefix("["),
                  let close = rest.firstIndex(of: "]") {
                let tag = String(rest[rest.index(after: rest.startIndex)..<close])
                let parts = tag.split(separator: ":")
                if parts.count == 2,
                   let m = Double(parts[0]), let s = Double(parts[1]) {
                    times.append(m * 60 + s)
                }
                rest = String(rest[rest.index(after: close)...])
            }
            let text = rest.trimmingCharacters(in: .whitespaces)
            if !text.isEmpty {
                for t in times { out.append((t, text)) }
            }
        }
        return out.sorted { $0.0 < $1.0 }
            .map { (time: $0.0, text: $0.1) }
    }

    func stateJSON() -> String {
        guard current != nil else { return "" }
        let obj: IDMJSON = [
            "title": title, "artist": artist, "album": album,
            "playing": isPlaying, "pos": position,
            "dur": duration > 0 ? duration
                : ((current?["durationMs"] as? NSNumber)?.doubleValue ?? 0) / 1000,
            "cover": coverURL,
            "provider": current?["source"] as? String ?? "",
            "lyric": activeLyric, "favorite": false,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: obj)
        else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

/// ObjC 桥:与 IDCodaBridge 同形,开关 id.music.useNativeHost 开时
/// 网页层可切到新链;默认关,旧链不动。
@objc(IDMusicHostBridge)
public final class IDMusicHostBridge: NSObject {
    @objc public static var useNativeHost: Bool {
        UserDefaults.standard.bool(forKey: "id.music.useNativeHost")
    }
    @objc public static func bootstrap() {
        Task { @MainActor in await IDMusicHost.shared.bootstrap() }
    }
    @objc public static func stateJSON() -> String {
        guard Thread.isMainThread else { return "" }
        return MainActor.assumeIsolated {
            IDMusicPlayer.shared.stateJSON()
        }
    }
    @objc public static func toggle() {
        Task { @MainActor in IDMusicPlayer.shared.toggle() }
    }
    @objc public static func next() {
        Task { @MainActor in IDMusicPlayer.shared.next() }
    }
    @objc public static func prev() {
        Task { @MainActor in IDMusicPlayer.shared.previous() }
    }
    private static var searchCache: [IDMJSON] = []
    @objc public static func search(_ query: String,
                                    completion: @escaping (String) -> Void) {
        Task { @MainActor in
            let rows = await IDMusicHost.shared.searchAll(query)
            searchCache = rows
            let slim: [IDMJSON] = rows.map {
                ["title": $0["title"] as? String ?? "",
                 "artist": IDMusicPlayer.artistText($0),
                 "album": IDMusicPlayer.albumText($0),
                 "cover": $0["coverUrl"] as? String ?? "",
                 "dur": ((($0["durationMs"] as? NSNumber)?.doubleValue ?? 0) / 1000),
                 "source": $0["source"] as? String ?? ""]
            }
            let data = try? JSONSerialization.data(withJSONObject: slim)
            completion(data.flatMap { String(data: $0, encoding: .utf8) }
                       ?? "[]")
        }
    }
    @objc public static func playSearch(_ index: Int) {
        Task { @MainActor in
            IDMusicPlayer.shared.play(queue: searchCache, startAt: index)
        }
    }
    /// 安装插件(插件源条目 id),回调错误文案或空串。
    @objc public static func installPlugin(
        _ entryID: String, completion: @escaping (String) -> Void) {
        Task { @MainActor in
            await IDMusicHost.shared.bootstrap()
            let entry = IDMusicHost.shared.indexes.values
                .flatMap(\.plugins).first { $0.id == entryID }
            guard let entry else { completion("插件源里没有 \(entryID)"); return }
            do {
                try await IDMusicHost.shared.install(entry)
                completion("")
            } catch { completion(error.localizedDescription) }
        }
    }
}

extension IDMusicPlayer {
    static func artistText(_ song: IDMJSON) -> String {
        if let s = song["artists"] as? String { return s }
        if let arr = song["artists"] as? [IDMJSON] {
            return arr.compactMap { $0["name"] as? String }
                .joined(separator: " / ")
        }
        return ""
    }
    static func albumText(_ song: IDMJSON) -> String {
        if let s = song["album"] as? String { return s }
        return (song["album"] as? IDMJSON)?["name"] as? String ?? ""
    }
}
