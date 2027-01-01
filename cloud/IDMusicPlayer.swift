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
    @Published private(set) var lyricsLoaded = false
    @Published private(set) var lastError: String?
    /// 播放顺序:sequential/repeatAll/repeatOne/shuffle,持久化。
    @Published var playMode: String =
        UserDefaults.standard.string(forKey: "id.player.playMode.v1")
        ?? "repeatAll" {
        didSet { UserDefaults.standard.set(
            playMode, forKey: "id.player.playMode.v1") }
    }

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var artwork: UIImage?
    private var artworkKey = ""
    private var remoteInstalled = false
    private var consecutiveFailures = 0
    private var pendingSeek: Double = 0
    private var fadeTask: Task<Void, Never>?

    /// AVPlayer 无 setVolume(_:fadeDuration:)(那是 AVAudioPlayer 的),
    /// 淡入淡出用 volume 步进实现:30 步线性插值,可被新淡变取消。
    private func fadeVolume(to target: Float, duration: Double) {
        fadeTask?.cancel()
        guard let player else { return }
        let start = player.volume
        let steps = 30
        fadeTask = Task { [weak self] in
            for step in 1...steps {
                try? await Task.sleep(
                    nanoseconds: UInt64(duration * 1_000_000_000)
                        / UInt64(steps))
                if Task.isCancelled { return }
                guard let self, self.player === player else { return }
                player.volume = start
                    + (target - start) * Float(step) / Float(steps)
            }
        }
    }

    override init() {
        super.init()
        // 冷启动恢复上次队列/位置(不自动播放,点播放从原处续)。
        if let data = UserDefaults.standard.data(
            forKey: "id.player.queue.v1"),
           let arr = try? JSONSerialization.jsonObject(with: data)
               as? [IDMJSON], !arr.isEmpty {
            queue = arr
            index = min(max(0, UserDefaults.standard.integer(
                forKey: "id.player.queueIndex.v1")), arr.count - 1)
            pendingSeek = UserDefaults.standard.double(
                forKey: "id.player.queuePos.v1")
            position = pendingSeek
        }
    }
    private func persistQueue() {
        let safe = queue.map { song in
            song.filter {
                JSONSerialization.isValidJSONObject([$0.key: $0.value])
            }
        }
        if let data = try? JSONSerialization.data(withJSONObject: safe) {
            UserDefaults.standard.set(data, forKey: "id.player.queue.v1")
        }
        UserDefaults.standard.set(index, forKey: "id.player.queueIndex.v1")
        UserDefaults.standard.set(position, forKey: "id.player.queuePos.v1")
    }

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
    static func favoriteKey(_ song: IDMJSON) -> String {
        "\(song["source"] as? String ?? ""):\(song["id"] ?? "")"
    }
    /// 收藏整单:存歌曲字典(JSON 安全过滤),收藏页可列可播。
    var favoriteSongs: [IDMJSON] {
        guard let data = UserDefaults.standard.data(
            forKey: "id.player.favoriteSongs.v1"),
            let arr = try? JSONSerialization.jsonObject(with: data)
                as? [IDMJSON] else { return [] }
        return arr
    }
    var isFavorite: Bool {
        guard let current else { return false }
        let key = Self.favoriteKey(current)
        if favoriteSongs.contains(where: { Self.favoriteKey($0) == key }) {
            return true
        }
        return (UserDefaults.standard.stringArray(
            forKey: "id.player.favorites") ?? []).contains(key)
    }
    func toggleFavorite() {
        guard let current, current["id"] != nil else { return }
        let key = Self.favoriteKey(current)
        var songs = favoriteSongs
        var favs = UserDefaults.standard.stringArray(
            forKey: "id.player.favorites") ?? []
        if songs.contains(where: { Self.favoriteKey($0) == key })
            || favs.contains(key) {
            songs.removeAll { Self.favoriteKey($0) == key }
            favs.removeAll { $0 == key }
        } else {
            let safe = current.filter {
                JSONSerialization.isValidJSONObject([$0.key: $0.value])
            }
            songs.append(safe); favs.append(key)
        }
        if let data = try? JSONSerialization.data(withJSONObject: songs) {
            UserDefaults.standard.set(
                data, forKey: "id.player.favoriteSongs.v1")
        }
        UserDefaults.standard.set(favs, forKey: "id.player.favorites")
        objectWillChange.send()
    }
    var coverDataBase64: String {
        guard let artwork else { return "" }
        let small = UIGraphicsImageRenderer(
            size: CGSize(width: 72, height: 72)).image { _ in
            artwork.draw(in: CGRect(x: 0, y: 0, width: 72, height: 72))
        }
        return small.jpegData(compressionQuality: 0.6)?
            .base64EncodedString() ?? ""
    }
    var activeLyric: String {
        lyricLines.last { $0.time <= position }?.text ?? ""
    }

    func play(queue: [IDMJSON], startAt: Int) {
        self.queue = queue
        pendingSeek = 0
        persistQueue()
        Task { await playAt(startAt) }
    }

    func playAt(_ i: Int) async {
        guard queue.indices.contains(i) else { return }
        index = i
        persistQueue()
        let song = queue[i]
        lyricLines = []
        lyricsLoaded = false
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
            // 淡入淡出开时新曲音量渐入(旧版 AutoMix 的可感知部分)。
            let automix = UserDefaults.standard.object(
                forKey: "id.player.automix.v1") == nil
                || UserDefaults.standard.bool(forKey: "id.player.automix.v1")
            if automix {
                player?.volume = 0
                player?.play()
                fadeVolume(to: 1, duration: 1.5)
            } else {
                fadeTask?.cancel()
                player?.volume = 1
                player?.play()
            }
            if pendingSeek > 1 {
                player?.seek(to: CMTime(seconds: pendingSeek,
                                        preferredTimescale: 600),
                             completionHandler: { _ in })
                position = pendingSeek
                pendingSeek = 0
            }
            isPlaying = true
            consecutiveFailures = 0
            lastError = nil
            publishNowPlaying()
            loadArtwork()
            Task {
                let lyrics = await IDMusicHost.shared.lyrics(song: song)
                if self.index == i {
                    let raw = (lyrics?["lrc"] as? String)
                        ?? (lyrics?["lyric"] as? String)
                        ?? (lyrics?["text"] as? String) ?? ""
                    self.lyricLines = Self.parseLRC(raw)
                    self.lyricsLoaded = true
                    self.publishNowPlaying()
                }
            }
            NSLog("[IDMusicHost] playing %@ - %@", title, artist)
        } catch {
            lastError = error.localizedDescription
            isPlaying = false
            NSLog("[IDMusicHost] play failed: %@", lastError ?? "")
            // 取流失败自动跳下一首,整队都失败才停(防死循环)。
            consecutiveFailures += 1
            if queue.count > 1, consecutiveFailures < queue.count {
                let failed = i
                Task {
                    try? await Task.sleep(nanoseconds: 600_000_000)
                    if self.index == failed, !self.isPlaying {
                        await self.playAt((failed + 1) % self.queue.count)
                    }
                }
            }
        }
    }

    func toggle() {
        guard player != nil else {
            if queue.indices.contains(index) {
                Task { await playAt(index) }
            }
            return
        }
        if isPlaying { player?.pause() } else {
            configureSession(); player?.play()
        }
        isPlaying.toggle()
        persistQueue()
        publishNowPlaying()
    }
    private var automixOn: Bool {
        UserDefaults.standard.object(forKey: "id.player.automix.v1") == nil
            || UserDefaults.standard.bool(forKey: "id.player.automix.v1")
    }
    /// 切歌:淡入淡出开且正在播时先渐出再切(新曲渐入在 playAt)。
    private func transition(to i: Int) {
        guard queue.indices.contains(i) else { return }
        if automixOn, isPlaying, let player {
            fadeVolume(to: 0, duration: 0.8)
            Task {
                try? await Task.sleep(nanoseconds: 850_000_000)
                await self.playAt(i)
            }
        } else {
            Task { await playAt(i) }
        }
    }
    private func randomIndex() -> Int {
        var n = index
        while n == index, queue.count > 1 {
            n = Int.random(in: 0..<queue.count)
        }
        return n
    }
    func next() {
        guard !queue.isEmpty else { return }
        if playMode == "shuffle", queue.count > 1 {
            transition(to: randomIndex())
        } else {
            transition(to: (index + 1) % queue.count)
        }
    }
    /// 自然播完:单曲重播/顺序到队尾停/其余下一首。
    func handleTrackEnd() {
        switch playMode {
        case "repeatOne":
            Task { await playAt(index) }
        case "sequential" where index >= queue.count - 1:
            isPlaying = false
            publishNowPlaying()
        default:
            next()
        }
    }
    func previous() {
        guard !queue.isEmpty else { return }
        if playMode == "shuffle", queue.count > 1 {
            transition(to: randomIndex())
        } else {
            transition(to: (index - 1 + queue.count) % queue.count)
        }
    }
    func seek(_ seconds: Double) {
        player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600),
                     completionHandler: { _ in })
        position = seconds
        publishNowPlaying()
    }

    /// 混音开关切换后立即重配会话,不中断播放。
    func applyMusicMix() { configureSession() }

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
            MainActor.assumeIsolated { self?.handleTrackEnd() }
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
            "lyric": activeLyric, "favorite": isFavorite,
            "coverData": coverDataBase64,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: obj)
        else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

/// ObjC 搜歌/插件桥,网页层搜歌走新宿主。
@objc(IDMusicHostBridge)
public final class IDMusicHostBridge: NSObject {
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
