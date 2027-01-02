// 自有播放器:AVPlayer 队列 + 系统 Now Playing/灵动岛 + 远程控制。
// 前台也发布 Now Playing(隐藏实时活动后岛走系统,前台抑制正是
// 岛消失根因之一);封面带 UA/Referer 下载,占位先行真图回填。
// 本轮深挖:切歌代次令牌防慢取流覆盖、淡变连点累进/暂停不吞、
// isPlaying 真实观察(中断/耳机/卡顿/失败)、恢复位置绑歌、
// 顺序队尾重播、失败跳歌尊重模式、封面缓存去重重试。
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
    /// 真实出声态:只由 AVPlayer timeControlStatus 驱动,不靠猜。
    @Published private(set) var isPlaying = false
    /// 取流/装载中(pending 态,UI 显示暂停图标可取消)。
    @Published private(set) var isLoading = false
    /// 已装载但缓冲等待出声。
    @Published private(set) var isBuffering = false
    /// 淡变/取流的目标曲下标(连点下一首在此基础上累进)。
    @Published private(set) var pendingIndex: Int?
    /// 自然播完/失败耗尽的终态:锁屏卡与实时活动据此清理。
    @Published private(set) var ended = false
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var lyricLines: [(time: Double, text: String)] = []
    @Published private(set) var lyricsLoaded = false
    @Published private(set) var lastError: String?
    /// 播放顺序:sequential/repeatAll/repeatOne/shuffle,持久化。
    @Published var playMode: String =
        UserDefaults.standard.string(forKey: "id.player.playMode.v1")
        ?? "repeatAll" {
        didSet {
            UserDefaults.standard.set(
                playMode, forKey: "id.player.playMode.v1")
            shuffleBag = []; shuffleHistory = []
        }
    }
    /// 状态变化回调(桥接层装:同步灵动岛/锁屏,不等网页 tick)。
    var stateChanged: (() -> Void)?

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var itemObservers: [NSKeyValueObservation] = []
    private var itemNotifications: [NSObjectProtocol] = []
    private var playerObserver: NSKeyValueObservation?
    private var sessionObserversInstalled = false
    private var artwork: UIImage?
    private var artworkKey = ""
    private var artworkCache: [String: UIImage] = [:]
    private var artworkCacheOrder: [String] = []
    private var artworkInFlight: Set<String> = []
    private var coverDataCacheKey = ""
    private var coverDataCache = ""
    private var remoteInstalled = false
    private var consecutiveFailures = 0
    private var pendingSeek: Double = 0
    private var pendingSeekKey = ""
    private var fadeTask: Task<Void, Never>?
    private var transitionTask: Task<Void, Never>?
    /// 切歌代次:每次 playAt 自增,慢取流回来代次不符直接丢弃。
    private var generation = 0
    private var lyricsInFlightKey = ""
    /// 用户播放意图(与真实 isPlaying 分开:加载/缓冲/中断期保留)。
    private var wantPlay = false
    private var interruptedWasPlaying = false
    /// 录音协调:开始时音乐渐弱后暂停,结束时渐强恢复;
    /// 录音期间不切 Playback 会话、不自动续播,手动暂停可取消恢复。
    private var voiceRecordingActive = false
    private var voiceResumeFadePending = false
    private var shuffleBag: [Int] = []
    private var shuffleHistory: [Int] = []
    private var lastPersistAt = Date.distantPast
    /// 淡变目标音量记忆(不是每次都回 1)。
    private(set) var userVolume: Float =
        UserDefaults.standard.object(forKey: "id.player.volume.v1") == nil
        ? 1 : Float(UserDefaults.standard.double(
            forKey: "id.player.volume.v1"))

    func setVolume(_ v: Float) {
        userVolume = min(1, max(0, v))
        UserDefaults.standard.set(
            Double(userVolume), forKey: "id.player.volume.v1")
        if fadeTask == nil { player?.volume = userVolume }
    }

    /// AVPlayer 无 setVolume(_:fadeDuration:)(那是 AVAudioPlayer 的),
    /// 淡入淡出用 volume 步进实现:30 步线性插值,可被新淡变取消。
    private func fadeVolume(to target: Float, duration: Double,
                            completion: (() -> Void)? = nil) {
        fadeTask?.cancel()
        guard let player else { completion?(); return }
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
            if !Task.isCancelled {
                self?.fadeTask = nil
                completion?()
            }
        }
    }

    override init() {
        super.init()
        installSessionObservers()
        // 冷启动恢复上次队列/位置/时长(不自动播放,点播放从原处续;
        // 恢复位置绑歌曲键,队列换了不串到别的歌)。
        if let data = UserDefaults.standard.data(
            forKey: "id.player.queue.v1"),
           let arr = try? JSONSerialization.jsonObject(with: data)
               as? [IDMJSON], !arr.isEmpty {
            queue = arr
            index = min(max(0, UserDefaults.standard.integer(
                forKey: "id.player.queueIndex.v1")), arr.count - 1)
            duration = Self.metadataDuration(queue[index])
            let savedKey = UserDefaults.standard.string(
                forKey: "id.player.queueSongKey.v1") ?? ""
            if savedKey.isEmpty || savedKey == Self.songKey(queue[index]) {
                pendingSeek = UserDefaults.standard.double(
                    forKey: "id.player.queuePos.v1")
                pendingSeekKey = Self.songKey(queue[index])
                if duration > 0, pendingSeek >= duration - 1 {
                    pendingSeek = 0   // 上次已播完,重播从头
                }
                position = pendingSeek
            }
        }
    }
    private func persistQueue(force: Bool = false) {
        let now = Date()
        if !force, now.timeIntervalSince(lastPersistAt) < 4 { return }
        lastPersistAt = now
        let safe = queue.map { song in
            song.filter {
                JSONSerialization.isValidJSONObject([$0.key: $0.value])
            }
        }
        if let data = try? JSONSerialization.data(withJSONObject: safe) {
            UserDefaults.standard.set(data, forKey: "id.player.queue.v1")
        }
        UserDefaults.standard.set(index, forKey: "id.player.queueIndex.v1")
        UserDefaults.standard.set(
            ended ? 0 : position, forKey: "id.player.queuePos.v1")
        UserDefaults.standard.set(
            current.map(Self.songKey) ?? "",
            forKey: "id.player.queueSongKey.v1")
    }

    var current: IDMJSON? {
        queue.indices.contains(index) ? queue[index] : nil
    }
    nonisolated static func songKey(_ song: IDMJSON) -> String {
        let id = song["id"].map { "\($0)" } ?? ""
        if !id.isEmpty {
            return "\(song["source"] as? String ?? ""):\(id)"
        }
        return "\(song["source"] as? String ?? ""):"
            + "\(song["title"] as? String ?? "")|\(artistText(song))"
    }
    nonisolated static func metadataDuration(_ song: IDMJSON) -> Double {
        if let ms = (song["durationMs"] as? NSNumber)?.doubleValue,
           ms > 0 { return ms / 1000 }
        if let s = (song["duration"] as? NSNumber)?.doubleValue, s > 0 {
            return s > 3600 ? s / 1000 : s
        }
        return 0
    }
    var title: String { current?["title"] as? String ?? "" }
    var artist: String { current.map(Self.artistText) ?? "" }
    var album: String { current.map(Self.albumText) ?? "" }
    var coverURL: String {
        (current?["coverUrl"] as? String)
            ?? (current?["cover"] as? String)
            ?? (current?["picUrl"] as? String) ?? ""
    }
    nonisolated static func favoriteKey(_ song: IDMJSON) -> String { songKey(song) }
    /// 收藏整单:存歌曲字典(JSON 安全过滤),收藏页可列可播;读时去重。
    var favoriteSongs: [IDMJSON] {
        guard let data = UserDefaults.standard.data(
            forKey: "id.player.favoriteSongs.v1"),
            let arr = try? JSONSerialization.jsonObject(with: data)
                as? [IDMJSON] else { return [] }
        var seen = Set<String>()
        return arr.filter { seen.insert(Self.favoriteKey($0)).inserted }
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
        guard let current, current["id"] != nil
                || !(current["title"] as? String ?? "").isEmpty
        else { return }
        toggleFavorite(song: current)
    }
    func toggleFavorite(song: IDMJSON) {
        let key = Self.favoriteKey(song)
        var songs = favoriteSongs
        var favs = UserDefaults.standard.stringArray(
            forKey: "id.player.favorites") ?? []
        if songs.contains(where: { Self.favoriteKey($0) == key })
            || favs.contains(key) {
            songs.removeAll { Self.favoriteKey($0) == key }
            favs.removeAll { $0 == key }
        } else {
            let safe = song.filter {
                JSONSerialization.isValidJSONObject([$0.key: $0.value])
            }
            songs.append(safe)
            if !favs.contains(key) { favs.append(key) }
        }
        if let data = try? JSONSerialization.data(withJSONObject: songs) {
            UserDefaults.standard.set(
                data, forKey: "id.player.favoriteSongs.v1")
        }
        UserDefaults.standard.set(favs, forKey: "id.player.favorites")
        objectWillChange.send()
        publishNowPlaying()
    }
    var coverDataBase64: String {
        guard let artwork else { return "" }
        // 同封面只编码一次(stateJSON 每 tick 调用,不重渲染 JPEG)。
        if coverDataCacheKey == artworkKey, !coverDataCache.isEmpty {
            return coverDataCache
        }
        let small = UIGraphicsImageRenderer(
            size: CGSize(width: 72, height: 72)).image { _ in
            artwork.draw(in: CGRect(x: 0, y: 0, width: 72, height: 72))
        }
        coverDataCache = small.jpegData(compressionQuality: 0.6)?
            .base64EncodedString() ?? ""
        coverDataCacheKey = artworkKey
        return coverDataCache
    }
    var activeLyric: String {
        lyricLines.last { $0.time <= position }?.text ?? ""
    }

    // MARK: 队列操作(删除/排序/清空,当前曲不被误删串位)
    func removeFromQueue(at i: Int) {
        guard queue.indices.contains(i) else { return }
        if i == index {
            generation += 1
            transitionTask?.cancel(); fadeTask?.cancel()
            player?.pause(); wantPlay = false; isPlaying = false
            isLoading = false; isBuffering = false; pendingIndex = nil
            queue.remove(at: i)
            index = queue.isEmpty ? -1 : min(i, queue.count - 1)
            resetTrackState()
            if queue.isEmpty { clearNowPlaying() } else {
                publishNowPlaying()
            }
        } else {
            queue.remove(at: i)
            if i < index { index -= 1 }
        }
        shuffleBag = []; shuffleHistory = []
        persistQueue(force: true)
        objectWillChange.send()
    }
    func sortQueue(byTitle: Bool) {
        guard queue.count > 1 else { return }
        let curKey = current.map(Self.songKey)
        queue.sort {
            let a = byTitle ? ($0["title"] as? String ?? "")
                            : Self.artistText($0)
            let b = byTitle ? ($1["title"] as? String ?? "")
                            : Self.artistText($1)
            return a.localizedCompare(b) == .orderedAscending
        }
        if let curKey,
           let i = queue.firstIndex(where: { Self.songKey($0) == curKey }) {
            index = i
        }
        shuffleBag = []; shuffleHistory = []
        persistQueue(force: true)
    }
    func clearQueue() {
        generation += 1
        transitionTask?.cancel(); fadeTask?.cancel()
        player?.pause()
        queue = []; index = -1
        wantPlay = false; isPlaying = false; isLoading = false
        isBuffering = false; pendingIndex = nil; ended = false
        resetTrackState()
        shuffleBag = []; shuffleHistory = []
        persistQueue(force: true)
        clearNowPlaying()
    }
    private func resetTrackState() {
        position = 0
        duration = current.map(Self.metadataDuration) ?? 0
        lyricLines = []; lyricsLoaded = false
        artwork = nil; artworkKey = ""
        coverDataCache = ""; coverDataCacheKey = ""
        pendingSeek = 0; pendingSeekKey = ""
    }
    /// 歌词加载:失败/空结果重试一次;代次+下标双 guard 防切歌串词。
    /// 冷启动恢复队列、暂停续播时 playAt 不走,靠 ensure 补载——
    /// 旧版只在 playAt 成功后加载,恢复态打开播放器永远"加载中"。
    func ensureLyricsLoaded() {
        guard let song = current, queue.indices.contains(index) else {
            return
        }
        if lyricsLoaded, !lyricLines.isEmpty { return }
        if lyricsInFlightKey == Self.songKey(song) { return }
        loadLyrics(song: song, generation: generation, index: index)
    }
    private func loadLyrics(song: IDMJSON, generation gen: Int,
                            index i: Int) {
        let key = Self.songKey(song)
        lyricsInFlightKey = key
        Task { [weak self] in
            for attempt in 0..<2 {
                let lyrics = await IDMusicHost.shared.lyrics(song: song)
                guard let self, gen == self.generation,
                      self.index == i else { return }
                let raw = lyrics?["lrc"] as? String ?? ""
                let trans = lyrics?["tlyric"] as? String ?? ""
                let lines = Self.parseLRC(
                    raw, translation: trans,
                    duration: Self.metadataDuration(song))
                if !lines.isEmpty {
                    self.lyricLines = lines
                    self.lyricsLoaded = true
                    self.lyricsInFlightKey = ""
                    IDMHostLog.info(
                        "music.lyric 解析成功 "
                        + "source=\(song["source"] as? String ?? "?") "
                        + "lines=\(lines.count) attempt=\(attempt + 1) "
                        + "webui.music")
                    self.publishNowPlaying()
                    return
                }
                if attempt == 0 {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    guard gen == self.generation, self.index == i
                    else { return }
                }
            }
            IDMHostLog.warn(
                "music.lyric 解析无行 "
                + "source=\(song["source"] as? String ?? "?") "
                + "attempts=2 webui.music")
            self?.lyricsLoaded = true
            self?.lyricsInFlightKey = ""
            self?.publishNowPlaying()
        }
    }
    private func clearNowPlaying() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        stateChanged?()
    }

    func play(queue: [IDMJSON], startAt: Int) {
        guard !queue.isEmpty else { return }
        self.queue = queue
        pendingSeek = 0; pendingSeekKey = ""
        shuffleBag = []; shuffleHistory = []
        consecutiveFailures = 0
        persistQueue(force: true)
        let target = min(max(0, startAt), queue.count - 1)
        Task { await playAt(target) }
    }

    /// 本地文件/直链歌曲不走插件取流(本地音乐导入 file://)。
    private func directSource(_ song: IDMJSON) -> IDMJSON? {
        for key in ["url", "file", "path"] {
            guard let raw = song[key] as? String, !raw.isEmpty else {
                continue
            }
            if raw.hasPrefix("file://") { return ["url": raw] }
            if raw.hasPrefix("/") {
                return ["url": URL(fileURLWithPath: raw).absoluteString]
            }
            if (song["source"] as? String) == nil
                || (song["source"] as? String) == "local",
               raw.hasPrefix("http") { return ["url": raw] }
        }
        return nil
    }

    func playAt(_ i: Int) async {
        guard queue.indices.contains(i) else { return }
        generation += 1
        let gen = generation
        transitionTask?.cancel(); transitionTask = nil
        index = i
        ended = false
        wantPlay = true
        isLoading = true
        pendingIndex = i
        // 切歌先清旧曲状态:进度/时长/封面/歌词不残留到新曲。
        let keepSeek = pendingSeekKey == Self.songKey(queue[i])
            ? pendingSeek : 0
        resetTrackState()
        pendingSeek = keepSeek
        pendingSeekKey = keepSeek > 0 ? Self.songKey(queue[i]) : ""
        position = keepSeek
        lastError = nil
        persistQueue(force: true)
        publishNowPlaying()
        let song = queue[i]
        do {
            let source: IDMJSON
            if let direct = directSource(song) {
                source = direct
            } else {
                source = try await IDMusicHost.shared.audioSource(song: song)
            }
            // 代次令牌:慢取流回来时用户已切走,丢弃不覆盖新歌。
            guard gen == generation, index == i else { return }
            guard let urlString = source["url"] as? String,
                  let url = Self.normalizedURL(urlString) else {
                throw IDMError.message("取流地址无效")
            }
            if source["encryption"] != nil {
                throw IDMError.message("加密音频暂不支持(qmc/qishui)")
            }
            var headers: [String: String] = [
                "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 "
                    + "like Mac OS X) AppleWebKit/605.1.15",
            ]
            if let referer = Self.originReferer(coverURL) {
                headers["Referer"] = referer
            }
            // 插件回传的流请求头(YouTube 等)优先,不被默认头覆盖。
            if let extra = source["headers"] as? IDMJSON {
                for (k, v) in extra { headers[k] = "\(v)" }
            }
            let asset = AVURLAsset(url: url, options: url.isFileURL
                ? nil
                : ["AVURLAssetHTTPHeaderFieldsKey": headers])
            let item = AVPlayerItem(asset: asset)
            item.preferredForwardBufferDuration = 8
            if player == nil {
                player = AVPlayer(playerItem: item)
                player?.automaticallyWaitsToMinimizeStalling = true
                installObservers()
            } else {
                player?.replaceCurrentItem(with: item)
            }
            observeItem(item, generation: gen)
            configureSession()
            isLoading = false
            pendingIndex = nil
            consecutiveFailures = 0
            lastError = nil
            // pendingSeek 先跳后播:seek 完成才出声,不先播开头再跳。
            let startPlayback = { [weak self] in
                guard let self, gen == self.generation else { return }
                guard self.wantPlay else {
                    self.voiceResumeFadePending = false
                    self.player?.pause()
                    self.publishNowPlaying()
                    return
                }
                if self.voiceRecordingActive {
                    // 录音中取流完成也只装载不发声,结束统一渐强恢复。
                    self.player?.pause()
                    self.player?.volume = self.userVolume
                    self.isPlaying = false; self.isBuffering = false
                    self.publishNowPlaying()
                    return
                }
                if self.voiceResumeFadePending {
                    self.voiceResumeFadePending = false
                    self.player?.volume = 0
                    self.player?.play()
                    self.fadeVolume(
                        to: self.userVolume, duration: 0.45)
                    self.publishNowPlaying()
                    return
                }
                let automix = self.automixOn
                if automix {
                    self.player?.volume = 0
                    self.player?.play()
                    self.fadeVolume(to: self.userVolume, duration: 1.5)
                } else {
                    self.fadeTask?.cancel()
                    self.player?.volume = self.userVolume
                    self.player?.play()
                }
                self.publishNowPlaying()
            }
            if pendingSeek > 1 {
                let target = pendingSeek
                pendingSeek = 0; pendingSeekKey = ""
                player?.seek(
                    to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero
                ) { _ in
                    Task { @MainActor in startPlayback() }
                }
                position = target
            } else {
                startPlayback()
            }
            publishNowPlaying()
            loadArtwork()
            loadLyrics(song: song, generation: gen, index: i)
            NSLog("[IDMusicHost] playing %@ - %@", title, artist)
        } catch {
            guard gen == generation, index == i else { return }
            isLoading = false
            pendingIndex = nil
            lastError = error.localizedDescription
            NSLog("[IDMusicHost] play failed: %@", lastError ?? "")
            handleFailure(from: i)
        }
    }

    /// 失败跳歌尊重模式:顺序到队尾停、单曲不原地死循环、
    /// 整队都失败停并清卡,防无限跳。
    private func handleFailure(from i: Int) {
        consecutiveFailures += 1
        wantPlay = false
        isPlaying = false; isBuffering = false
        if queue.count <= 1 || consecutiveFailures >= queue.count {
            ended = true
            persistQueue(force: true)
            publishNowPlaying()
            return
        }
        if playMode == "sequential", i >= queue.count - 1 {
            ended = true
            persistQueue(force: true)
            publishNowPlaying()
            return
        }
        let nextIdx = playMode == "shuffle"
            ? shuffleNextIndex()
            : (i + 1) % queue.count
        let gen = generation
        Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard gen == self.generation, !self.wantPlay,
                  self.index == i else { return }
            await self.playAt(nextIdx)
        }
    }

    func toggle() {
        // 淡变切歌途中点暂停:取消切歌并暂停当前,不被吞。
        if transitionTask != nil {
            transitionTask?.cancel(); transitionTask = nil
            fadeTask?.cancel()
            pendingIndex = nil
            pausePlayback()
            return
        }
        if isLoading {
            // 取流中点暂停:记意图,装载完不自动出声。
            wantPlay.toggle()
            if !wantPlay { player?.pause() }
            publishNowPlaying()
            return
        }
        guard player != nil, player?.currentItem != nil,
              player?.currentItem?.status != .failed else {
            if queue.indices.contains(index) {
                Task { await playAt(index) }
            }
            return
        }
        if wantPlay || isPlaying || isBuffering {
            pausePlayback()
        } else {
            resumePlayback()
        }
    }
    private func pausePlayback() {
        wantPlay = false
        voiceResumeFadePending = false
        fadeTask?.cancel()
        player?.pause()
        player?.volume = userVolume
        isPlaying = false; isBuffering = false
        persistQueue(force: true)
        publishNowPlaying()
        releaseSessionIfIdle()
    }
    private func resumePlayback(fadeIn: Bool = false) {
        if voiceRecordingActive {
            // 录音中手动点播放只记意图,不切会话不发声;结束渐强恢复。
            wantPlay = true
            publishNowPlaying()
            return
        }
        // 队尾播完/终态再点播放:从头重播本曲。
        if ended || (duration > 0 && position >= duration - 0.4) {
            ended = false
            if let player, player.currentItem != nil,
               player.currentItem?.status != .failed {
                wantPlay = true
                configureSession()
                player.seek(to: .zero) { [weak self] _ in
                    Task { @MainActor in
                        guard let self, self.wantPlay else { return }
                        if self.voiceRecordingActive {
                            self.player?.pause()
                            self.publishNowPlaying()
                            return
                        }
                        self.position = 0
                        self.player?.volume = fadeIn
                            ? 0 : self.userVolume
                        self.player?.play()
                        if fadeIn {
                            self.fadeVolume(
                                to: self.userVolume, duration: 0.45)
                        }
                        self.publishNowPlaying()
                    }
                }
                publishNowPlaying()
                return
            }
            Task { await playAt(index) }
            return
        }
        wantPlay = true
        configureSession()
        player?.volume = fadeIn ? 0 : userVolume
        player?.play()
        if fadeIn {
            fadeVolume(to: userVolume, duration: 0.45)
        }
        persistQueue(force: true)
        publishNowPlaying()
    }

    /// 录音开始:正在出声先渐弱再暂停,保留 wantPlay 供结束恢复;
    /// 取流/缓冲未出声直接暂停装载态,结束或装载完成再渐强。
    func beginVoiceRecording() {
        guard !voiceRecordingActive else { return }
        voiceRecordingActive = true
        voiceResumeFadePending = false
        guard wantPlay, let player else {
            publishNowPlaying()
            return
        }
        if player.timeControlStatus != .paused {
            fadeVolume(to: 0, duration: 0.35) { [weak self] in
                guard let self, self.voiceRecordingActive,
                      self.wantPlay else { return }
                self.player?.pause()
                self.player?.volume = self.userVolume
                self.isPlaying = false; self.isBuffering = false
                self.publishNowPlaying()
            }
        } else {
            player.pause()
            player.volume = userVolume
            isPlaying = false; isBuffering = false
        }
        publishNowPlaying()
    }

    /// 录音结束/取消/失败:原先想播且未被手动暂停才渐强恢复;
    /// 仍在取流则标记待渐入,装载完成由 startPlayback 渐强。
    func endVoiceRecording() {
        guard voiceRecordingActive else { return }
        voiceRecordingActive = false
        fadeTask?.cancel(); fadeTask = nil
        guard wantPlay else {
            player?.volume = userVolume
            publishNowPlaying()
            return
        }
        if isLoading {
            voiceResumeFadePending = true
            publishNowPlaying()
            return
        }
        guard player?.currentItem != nil,
              player?.currentItem?.status != .failed else {
            if queue.indices.contains(index) {
                voiceResumeFadePending = true
                Task { await playAt(index) }
            }
            return
        }
        resumePlayback(fadeIn: true)
    }

    private var automixOn: Bool {
        UserDefaults.standard.object(forKey: "id.player.automix.v1") == nil
            || UserDefaults.standard.bool(forKey: "id.player.automix.v1")
    }
    /// 切歌:淡入淡出开且正在播时先渐出再切(新曲渐入在 playAt)。
    /// 连点累进:目标以 pendingIndex 为基数,旧淡变任务作废。
    private func transition(to i: Int) {
        guard queue.indices.contains(i) else { return }
        transitionTask?.cancel()
        pendingIndex = i
        wantPlay = true
        ended = false
        if automixOn, isPlaying || isBuffering, player != nil {
            fadeVolume(to: 0, duration: 0.8)
            transitionTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 850_000_000)
                guard !Task.isCancelled, let self else { return }
                self.transitionTask = nil
                await self.playAt(i)
            }
        } else {
            transitionTask = nil
            Task { await playAt(i) }
        }
    }
    /// 随机:洗牌袋不重复,历史栈供上一首回退。
    private func shuffleNextIndex() -> Int {
        if shuffleBag.isEmpty {
            shuffleBag = queue.indices.filter { $0 != index }.shuffled()
        }
        guard !shuffleBag.isEmpty else { return index }
        let n = shuffleBag.removeFirst()
        if index >= 0 { shuffleHistory.append(index) }
        return n
    }
    private var baseIndex: Int { pendingIndex ?? index }
    func next() {
        guard !queue.isEmpty else { return }
        if playMode == "shuffle", queue.count > 1 {
            transition(to: shuffleNextIndex())
        } else {
            // 手动下一首语义统一:顺序模式队尾也回第一首
            // (自然播完才停,见 handleTrackEnd)。
            transition(to: (baseIndex + 1) % queue.count)
        }
    }
    /// 自然播完:单曲原地重播不重取流/顺序到队尾停/其余下一首。
    func handleTrackEnd() {
        switch playMode {
        case "repeatOne":
            guard let player, player.currentItem != nil else {
                Task { await playAt(index) }; return
            }
            wantPlay = true
            player.seek(to: .zero) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.wantPlay else { return }
                    self.position = 0
                    if self.voiceRecordingActive {
                        self.player?.pause()
                    } else {
                        self.player?.play()
                    }
                    self.publishNowPlaying()
                }
            }
        case "sequential" where index >= queue.count - 1:
            wantPlay = false
            isPlaying = false; isBuffering = false
            ended = true
            position = duration
            persistQueue(force: true)
            publishNowPlaying()
            releaseSessionIfIdle()
        default:
            next()
        }
    }
    func previous() {
        guard !queue.isEmpty else { return }
        // 播过 3 秒先回本曲开头(与系统播放器一致)。
        if pendingIndex == nil, position > 3, player != nil {
            seek(0)
            return
        }
        if playMode == "shuffle", queue.count > 1 {
            if let prev = shuffleHistory.popLast(),
               queue.indices.contains(prev) {
                transition(to: prev)
            } else {
                transition(to: shuffleNextIndex())
            }
        } else {
            transition(to: (baseIndex - 1 + queue.count) % queue.count)
        }
    }
    func seek(_ seconds: Double) {
        let dur = duration > 0 ? duration
            : (current.map(Self.metadataDuration) ?? 0)
        var target = max(0, seconds.isFinite ? seconds : 0)
        if dur > 0 { target = min(target, dur) }
        // 拖满不立刻切歌:停在结尾前一瞬,自然播完逻辑接管。
        if dur > 1, target >= dur { target = dur - 0.25 }
        position = target
        ended = false
        guard let player, player.currentItem != nil, !isLoading else {
            // 无播放器/取流中:记 pendingSeek,装载后先跳后播。
            pendingSeek = target
            pendingSeekKey = current.map(Self.songKey) ?? ""
            persistQueue(force: true)
            publishNowPlaying()
            return
        }
        let gen = generation
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero) { _ in
            Task { @MainActor [weak self] in
                guard let self, gen == self.generation else { return }
                self.publishNowPlaying()
            }
        }
        persistQueue(force: true)
        publishNowPlaying()
    }

    /// 混音开关切换后立即重配会话,不中断播放;空闲时不抢会话。
    func applyMusicMix() {
        if wantPlay || isPlaying { configureSession() }
    }

    private var mixOn: Bool {
        UserDefaults.standard.object(forKey: "ce.musicMix") == nil
            || UserDefaults.standard.bool(forKey: "ce.musicMix")
    }
    private func configureSession() {
        // 录音期间会话归 PlayAndRecord,播放器不得切回 Playback。
        guard !voiceRecordingActive else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(
            .playback, mode: .default,
            options: mixOn ? [.mixWithOthers] : [])
        try? session.setActive(true)
    }
    /// 暂停/播完且不混音:释放会话,让控制中心归还其他应用。
    private func releaseSessionIfIdle() {
        guard !voiceRecordingActive, !mixOn, !wantPlay else { return }
        try? AVAudioSession.sharedInstance().setActive(
            false, options: .notifyOthersOnDeactivation)
    }

    private func installSessionObservers() {
        guard !sessionObserversInstalled else { return }
        sessionObserversInstalled = true
        let nc = NotificationCenter.default
        nc.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self,
                      let raw = note.userInfo?[
                        AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(
                        rawValue: raw) else { return }
                switch type {
                case .began:
                    self.interruptedWasPlaying = self.wantPlay
                    if self.voiceRecordingActive {
                        // 录音切 PlayAndRecord 触发的中断不硬停,
                        // 交 beginVoiceRecording 渐弱后暂停。
                        self.publishNowPlaying()
                        return
                    }
                    self.player?.pause()
                    self.isPlaying = false; self.isBuffering = false
                    self.persistQueue(force: true)
                    self.publishNowPlaying()
                case .ended:
                    let optsRaw = note.userInfo?[
                        AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                    let opts = AVAudioSession.InterruptionOptions(
                        rawValue: optsRaw)
                    if opts.contains(.shouldResume),
                       self.interruptedWasPlaying, self.wantPlay,
                       !self.voiceRecordingActive {
                        self.resumePlayback(fadeIn: true)
                    }
                    self.interruptedWasPlaying = false
                    self.publishNowPlaying()
                @unknown default: break
                }
            }
        }
        nc.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self,
                      let raw = note.userInfo?[
                        AVAudioSessionRouteChangeReasonKey] as? UInt,
                      let reason = AVAudioSession.RouteChangeReason(
                        rawValue: raw) else { return }
                // 拔耳机/断开蓝牙:暂停,不从扬声器突然出声。
                if reason == .oldDeviceUnavailable, self.wantPlay {
                    self.pausePlayback()
                } else {
                    self.publishNowPlaying()
                }
            }
        }
        for name in [UIApplication.didEnterBackgroundNotification,
                     UIApplication.willResignActiveNotification,
                     UIApplication.willTerminateNotification] {
            nc.addObserver(forName: name, object: nil, queue: .main) {
                [weak self] _ in
                MainActor.assumeIsolated {
                    self?.persistQueue(force: true)
                }
            }
        }
    }

    private func installObservers() {
        timeObserver = player?.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self else { return }
                if time.seconds.isFinite { self.position = time.seconds }
                if let d = self.player?.currentItem?.duration.seconds,
                   d.isFinite, d > 0, abs(d - self.duration) > 0.5 {
                    self.duration = d
                    self.publishNowPlaying()
                }
                // 播放中定期落盘,杀进程恢复位置不丢。
                if self.isPlaying { self.persistQueue() }
            }
        }
        playerObserver = player?.observe(
            \.timeControlStatus, options: [.new]) { [weak self] p, _ in
            Task { @MainActor in
                guard let self else { return }
                let status = p.timeControlStatus
                let wasPlaying = self.isPlaying
                self.isPlaying = status == .playing
                self.isBuffering = status
                    == .waitingToPlayAtSpecifiedRate && self.wantPlay
                if wasPlaying != self.isPlaying || self.isBuffering {
                    self.publishNowPlaying()
                }
            }
        }
        installRemoteCommands()
    }

    /// 每曲 item 独立观察:播完/失败/卡顿只认自身 item,不串扰。
    private func observeItem(_ item: AVPlayerItem, generation gen: Int) {
        itemObservers.forEach { $0.invalidate() }
        itemObservers = []
        itemNotifications.forEach {
            NotificationCenter.default.removeObserver($0)
        }
        itemNotifications = []
        let nc = NotificationCenter.default
        itemNotifications.append(nc.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: item, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self, gen == self.generation,
                      (note.object as? AVPlayerItem) === item,
                      self.player?.currentItem === item else { return }
                self.handleTrackEnd()
            }
        })
        itemNotifications.append(nc.addObserver(
            forName: AVPlayerItem.failedToPlayToEndTimeNotification,
            object: item, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self, gen == self.generation,
                      self.player?.currentItem === item else { return }
                let err = note.userInfo?[
                    AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
                self.lastError = "播放中断:\(err?.localizedDescription ?? "流已断开")"
                self.handleFailure(from: self.index)
            }
        })
        itemNotifications.append(nc.addObserver(
            forName: AVPlayerItem.playbackStalledNotification,
            object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, gen == self.generation,
                      self.player?.currentItem === item else { return }
                self.isBuffering = self.wantPlay
                self.isPlaying = false
                self.publishNowPlaying()
            }
        })
        itemObservers.append(item.observe(\.status, options: [.new]) {
            [weak self] it, _ in
            Task { @MainActor in
                guard let self, gen == self.generation,
                      self.player?.currentItem === it else { return }
                if it.status == .failed {
                    self.lastError = "播放失败:\(it.error?.localizedDescription ?? "流地址已失效")"
                    self.handleFailure(from: self.index)
                } else if it.status == .readyToPlay {
                    let d = it.duration.seconds
                    if d.isFinite, d > 0 { self.duration = d }
                    self.publishNowPlaying()
                }
            }
        })
        itemObservers.append(item.observe(
            \.isPlaybackLikelyToKeepUp, options: [.new]) {
            [weak self] it, _ in
            Task { @MainActor in
                guard let self, gen == self.generation,
                      self.player?.currentItem === it else { return }
                if it.isPlaybackLikelyToKeepUp, self.wantPlay,
                   self.player?.timeControlStatus == .paused,
                   !self.ended, !self.voiceRecordingActive {
                    self.player?.play()   // 卡顿恢复自动续播
                }
                self.isBuffering = !it.isPlaybackLikelyToKeepUp
                    && self.wantPlay && !self.isPlaying
                self.publishNowPlaying()
            }
        })
    }

    private func installRemoteCommands() {
        guard !remoteInstalled else { return }
        remoteInstalled = true
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.wantPlay == false { self?.toggle() }
            }; return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.wantPlay == true { self?.toggle() }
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
        center.skipForwardCommand.preferredIntervals = [15]
        center.skipForwardCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.seek(self.position + 15)
            }; return .success
        }
        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.seek(self.position - 15)
            }; return .success
        }
        center.likeCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.toggleFavorite() }
            return .success
        }
        center.changePlaybackRateCommand.isEnabled = false
        center.ratingCommand.isEnabled = false
    }

    func publishNowPlaying() {
        guard current != nil else {
            clearNowPlaying()
            return
        }
        // 控制中心互斥:我们没在播且别的应用在播时不发布抢卡。
        if !wantPlay, !isPlaying,
           AVAudioSession.sharedInstance().isOtherAudioPlaying {
            stateChanged?()
            return
        }
        let dur = duration > 0 ? duration
            : (current.map(Self.metadataDuration) ?? 0)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: artist,
            MPMediaItemPropertyAlbumTitle: album,
            MPMediaItemPropertyPlaybackDuration: dur,
            MPNowPlayingInfoPropertyElapsedPlaybackTime:
                min(position, dur > 0 ? dur : position),
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyMediaType:
                MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: false,
        ]
        let image = artwork ?? Self.placeholderArtwork()
        info[MPMediaItemPropertyArtwork] =
            MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = info
        center.playbackState = ended ? .stopped
            : isPlaying ? .playing : .paused
        let remote = MPRemoteCommandCenter.shared()
        remote.nextTrackCommand.isEnabled = queue.count > 1
        remote.previousTrackCommand.isEnabled = queue.count > 1
        remote.likeCommand.isEnabled = true
        remote.likeCommand.isActive = isFavorite
        stateChanged?()
    }

    nonisolated static func normalizedURL(_ raw: String) -> URL? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("//") { s = "https:" + s }
        if let url = URL(string: s), url.scheme != nil { return url }
        let encoded = s.addingPercentEncoding(
            withAllowedCharacters: .urlFragmentAllowed) ?? s
        return URL(string: encoded)
    }
    nonisolated static func originReferer(_ raw: String) -> String? {
        guard let url = normalizedURL(raw), let host = url.host else {
            return nil
        }
        return "\(url.scheme ?? "https")://\(host)/"
    }

    private func loadArtwork() {
        let key = coverURL
        guard !key.isEmpty else {
            artwork = nil; artworkKey = ""
            publishNowPlaying()
            return
        }
        if key == artworkKey, artwork != nil { return }
        artworkKey = key
        if let cached = artworkCache[key] {
            artwork = cached
            coverDataCache = ""; coverDataCacheKey = ""
            publishNowPlaying()
            return
        }
        artwork = nil
        coverDataCache = ""; coverDataCacheKey = ""
        publishNowPlaying()
        guard !artworkInFlight.contains(key) else { return }
        artworkInFlight.insert(key)
        Task {
            defer { self.artworkInFlight.remove(key) }
            // 失败重试一次:先带 Referer,再不带(部分 CDN 反之)。
            for attempt in 0..<2 {
                guard let url = Self.normalizedURL(key) else { break }
                var req = URLRequest(url: url)
                req.timeoutInterval = 15
                req.setValue(
                    "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
                    + "AppleWebKit/605.1.15",
                    forHTTPHeaderField: "User-Agent")
                if attempt == 0, let ref = Self.originReferer(key) {
                    req.setValue(ref, forHTTPHeaderField: "Referer")
                }
                if let (data, resp) = try? await URLSession.shared
                    .data(for: req),
                   (resp as? HTTPURLResponse).map({
                       (200..<300).contains($0.statusCode)
                   }) ?? true,
                   let image = UIImage(data: data) {
                    if self.artworkCache[key] == nil {
                        self.artworkCacheOrder.append(key)
                    }
                    self.artworkCache[key] = image
                    while self.artworkCacheOrder.count > 40 {
                        let old = self.artworkCacheOrder.removeFirst()
                        self.artworkCache[old] = nil
                    }
                    if self.artworkKey == key {
                        self.artwork = image
                        self.coverDataCache = ""
                        self.coverDataCacheKey = ""
                        self.publishNowPlaying()
                    }
                    return
                }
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

    /// LRC 解析:offset 偏移、多时间戳、逐字 <mm:ss.xx> 标签、
    /// 纯文本歌词(按时长均分)、空行间奏、翻译行同时间戳合并。
    nonisolated static func parseLRC(_ lrc: String, translation: String = "",
                         duration: Double = 0)
        -> [(time: Double, text: String)] {
        func parse(_ raw: String) -> [(Double, String)] {
            var offset = 0.0
            var out: [(Double, String)] = []
            var plain: [String] = []
            for line in raw.split(separator: "\n",
                                  omittingEmptySubsequences: false) {
                var rest = String(line)
                var times: [Double] = []
                // 逐字格式行头 [startMs,durMs](qrc/krc/yrc)。
                if rest.hasPrefix("["),
                   let close = rest.firstIndex(of: "]") {
                    let tag = String(
                        rest[rest.index(after: rest.startIndex)..<close])
                    let parts = tag.split(separator: ",")
                    if parts.count == 2,
                       let ms = Double(parts[0]),
                       Double(parts[1]) != nil {
                        times.append(ms / 1000)
                        rest = String(rest[rest.index(after: close)...])
                    }
                }
                while rest.hasPrefix("["),
                      let close = rest.firstIndex(of: "]") {
                    let tag = String(
                        rest[rest.index(after: rest.startIndex)..<close])
                    if tag.lowercased().hasPrefix("offset:") {
                        offset = (Double(tag.dropFirst(7)) ?? 0) / 1000
                    } else {
                        let parts = tag.split(separator: ":")
                        if parts.count == 2,
                           let m = Double(parts[0]),
                           let s = Double(parts[1]) {
                            times.append(m * 60 + s)
                        }
                    }
                    rest = String(rest[rest.index(after: close)...])
                }
                // 逐字歌词内嵌 <mm:ss.xx>/<start,dur>/(start,dur)
                // 时间标签剥掉只留字。
                while let lt = rest.firstIndex(of: "<"),
                      let gt = rest.firstIndex(of: ">"), lt < gt {
                    rest.removeSubrange(lt...gt)
                }
                rest = rest.replacingOccurrences(
                    of: "\\(\\d+,\\d+\\)", with: "",
                    options: .regularExpression)
                let text = rest.trimmingCharacters(in: .whitespaces)
                if times.isEmpty {
                    if !text.isEmpty { plain.append(text) }
                } else {
                    for t in times {
                        out.append((max(0, t + offset), text))
                    }
                }
            }
            if out.isEmpty, !plain.isEmpty {
                let step = duration > 0
                    ? duration / Double(plain.count) : 4
                return plain.enumerated().map {
                    (Double($0.offset) * step, $0.element)
                }
            }
            return out.sorted { $0.0 < $1.0 }
        }
        var lines = parse(lrc)
        if !translation.isEmpty {
            let trans = parse(translation)
            if !trans.isEmpty {
                lines = lines.map { line in
                    if let t = trans.first(where: {
                        abs($0.0 - line.0) < 0.6
                    }), !t.1.isEmpty, t.1 != line.1 {
                        return (line.0, line.1 + "\n" + t.1)
                    }
                    return line
                }
            }
        }
        // 同时间戳多行(原文+翻译同文件)合并;连续空行只留一个间奏。
        var merged: [(Double, String)] = []
        for line in lines {
            if let last = merged.last, abs(last.0 - line.0) < 0.01 {
                if !line.1.isEmpty, line.1 != last.1 {
                    merged[merged.count - 1] = (
                        last.0,
                        last.1.isEmpty ? line.1 : last.1 + "\n" + line.1)
                }
                continue
            }
            if line.1.isEmpty, merged.last?.1.isEmpty == true { continue }
            merged.append(line)
        }
        return merged.map { (time: $0.0, text: $0.1) }
    }

    func stateJSON() -> String {
        guard current != nil else { return "" }
        let obj: IDMJSON = [
            "title": title, "artist": artist, "album": album,
            "playing": isPlaying, "loading": isLoading || isBuffering,
            "wantPlay": wantPlay, "ended": ended,
            "pos": position,
            "dur": duration > 0 ? duration
                : (current.map(Self.metadataDuration) ?? 0),
            "cover": coverURL,
            "provider": current?["source"] as? String ?? "",
            "songKey": current.map(Self.songKey) ?? "",
            "lyric": activeLyric, "favorite": isFavorite,
            "coverData": coverDataBase64,
        ]
        guard let data = IDMJSONSafe.data(wrapping: obj)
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
    private static var searchGeneration = 0
    @objc public static func search(_ query: String,
                                    completion: @escaping (String) -> Void) {
        Task { @MainActor in
            searchGeneration += 1
            let gen = searchGeneration
            // 增量合并进缓存(网页回调只回一次终态,增量展示在
            // 原生搜歌页);新搜索代次作废旧结果不覆盖。
            let rows = await IDMusicHost.shared.searchAll(
                query, onPartial: { partial in
                    if gen == searchGeneration { searchCache = partial }
                })
            guard gen == searchGeneration else { return }
            searchCache = rows
            completion(Self.slimJSON(rows))
        }
    }
    private static func slimJSON(_ rows: [IDMJSON]) -> String {
        let slim: [IDMJSON] = rows.map {
            ["title": $0["title"] as? String ?? "",
             "artist": IDMusicPlayer.artistText($0),
             "album": IDMusicPlayer.albumText($0),
             "cover": $0["coverUrl"] as? String ?? "",
             "dur": IDMusicPlayer.metadataDuration($0),
             "source": $0["source"] as? String ?? ""]
        }
        let data = IDMJSONSafe.data(wrapping: slim)
        return data.flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
    }
    @objc public static func playSearch(_ index: Int) {
        Task { @MainActor in
            guard searchCache.indices.contains(index) else { return }
            IDMusicPlayer.shared.play(queue: searchCache, startAt: index)
        }
    }
    /// 安装插件(插件源条目 id),回调错误文案或空串。
    @objc public static func installPlugin(
        _ entryID: String, completion: @escaping (String) -> Void) {
        Task { @MainActor in
            await IDMusicHost.shared.bootstrap()
            let entry = IDMusicHost.shared.allEntries
                .first { $0.id == entryID }
            guard let entry else { completion("插件源里没有 \(entryID)"); return }
            do {
                try await IDMusicHost.shared.install(entry)
                completion("")
            } catch { completion(error.localizedDescription) }
        }
    }
}

extension IDMusicPlayer {
    nonisolated static func artistText(_ song: IDMJSON) -> String {
        if let s = song["artists"] as? String { return s }
        if let arr = song["artists"] as? [IDMJSON] {
            return arr.compactMap { $0["name"] as? String }
                .joined(separator: " / ")
        }
        if let s = song["artist"] as? String { return s }
        if let arr = song["ar"] as? [IDMJSON] {
            return arr.compactMap { $0["name"] as? String }
                .joined(separator: " / ")
        }
        return ""
    }
    nonisolated static func albumText(_ song: IDMJSON) -> String {
        if let s = song["album"] as? String { return s }
        if let name = (song["album"] as? IDMJSON)?["name"] as? String {
            return name
        }
        if let s = song["albumName"] as? String { return s }
        return (song["al"] as? IDMJSON)?["name"] as? String ?? ""
    }
}
