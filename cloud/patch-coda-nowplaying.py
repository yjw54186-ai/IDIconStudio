#!/usr/bin/env python3
"""IDIconStudio build422:Coda NowPlaying 前台抑制补丁。

用户要求:进软件(前台)不显示灵动岛播放;退到后台/锁屏才发布
Now Playing(灵动岛/锁屏/控制中心照常控制);在其他软件点灵动岛
只把 App 拉回原页面,不进播放器、不自动弹。
CI 克隆 CodaPkg 后由 build-xcframework.sh 调用本脚本原地改
Sources/Coda/Core/Player/NowPlayingManager.swift。
幂等:已打过补丁直接退出;锚点找不到报错退出,避免静默失效。

build422 修打架点(421 版问题):
1) 前台抑制时不再写 playbackState=.stopped:歌还在播,写 stopped
   等于向系统宣告会话结束,系统可能收回 Now Playing 归属,之后
   退后台灵动岛/点岛回 App 的目标就不稳。前台只撤 nowPlayingInfo,
   且只撤一次,不每秒 tick 反复写 nil 搅动系统灵动岛状态。
2) 前后台观察者同步执行(原版 Task 跳一帧):退后台若播放已暂停,
   App 可能在 Task 跑到之前就被挂起,后台发布丢失=灵动岛不出现/
   点岛无目标;回前台同理撤岛迟到。通知在主队列投递,本类
   @MainActor,直接 assumeIsolated 同步 publish。
3) 回前台在 willEnterForeground 就撤岛(不等 didBecomeActive),
   点灵动岛回来时岛随转场收起,不在 App 内停留;didBecomeActive
   作兜底(中断结束等不经后台的回活)。点岛本身是系统普通激活,
   不带 URL,不经 idstudio://player,本补丁不拦截也不误路由。
4) 后台发布时确保远程命令启用:前台抑制只撤信息、从不禁用
   MPRemoteCommandCenter,退后台灵动岛/锁屏控制立即可用。
"""
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
src = path.read_text(encoding="utf-8")

if "suppressForForeground" in src:
    print("== NowPlaying 前台抑制补丁已存在,跳过")
    sys.exit(0)


def replace_once(old: str, new: str) -> None:
    global src
    if src.count(old) != 1:
        raise SystemExit(f"补丁锚点不唯一/不存在({src.count(old)}): {old[:60]!r}")
    src = src.replace(old, new)


# 1) UIKit 导入(iOS 才有 UIApplication)
replace_once(
    "import Combine\nimport Foundation\nimport MediaPlayer\n",
    "import Combine\nimport Foundation\nimport MediaPlayer\n"
    "#if os(iOS)\nimport UIKit\n#endif\n",
)

# 2) 抑制/发布逻辑 + 前后台观察者,插在 attach 之前
replace_once(
    "    func attach(to player: PlayerService) {\n",
    """    // IDIconStudio:进软件(前台 active)不显示灵动岛播放——不发布
    // Now Playing;inactive(控制中心/锁屏转场)/后台发布,音乐播放器
    // 始终占控制中心/锁屏,不被抖音 WebView 抢占。在其他
    // 软件点灵动岛是系统普通激活(不带 URL),只回原页面;本逻辑只
    // 负责回前台撤岛、退后台发布,不拦截、不误路由到播放器。
    private var foregroundObserversInstalled = false
    private var foregroundSuppressed = false

    private var suppressForForeground: Bool {
        #if os(iOS)
        return UIApplication.shared.applicationState == .active
        #else
        return false
        #endif
    }

    // forceSuppress447:willResignActive 通知时 applicationState 仍是
    // .active(状态在通知后才变 inactive),只看状态会误判前台抑制、
    // 直接 return,控制中心/锁屏转场永远拿不到信息=未在播放+无封面。
    // 观察者按通知名强制:resign/background 强制发布,enterForeground/
    // becomeActive 强制抑制;其余调用(nil)才看 applicationState。
    private func publish(forceSuppress: Bool? = nil) {
        let center = MPNowPlayingInfoCenter.default()
        if info.isEmpty {
            // 无曲目:与上游 clear() 一致,信息与状态一起清。
            foregroundSuppressed = false
            center.nowPlayingInfo = nil
            center.playbackState = .stopped
            return
        }
        if forceSuppress ?? suppressForForeground {
            // 前台只撤信息、只撤一次;不写 .stopped(歌还在播,写了
            // 系统可能收回 Now Playing 归属,退后台点岛目标不稳),
            // 也不每秒 tick 反复写 nil 搅动灵动岛状态。缓存 info
            // 照常更新,退后台 publish 时发布最新曲目/进度/封面。
            if !foregroundSuppressed {
                foregroundSuppressed = true
                center.nowPlayingInfo = nil
            }
            return
        }
        foregroundSuppressed = false
        center.nowPlayingInfo = info
        let rate = (info[MPNowPlayingInfoPropertyPlaybackRate] as? Double) ?? 0
        center.playbackState = rate > 0 ? .playing : .paused
        // 前台抑制从不禁用远程命令;后台发布时再确保启用,灵动岛/
        // 锁屏/控制中心的播放暂停上下曲拖进度立即可用。
        let commands = MPRemoteCommandCenter.shared()
        commands.playCommand.isEnabled = true
        commands.pauseCommand.isEnabled = true
        commands.togglePlayPauseCommand.isEnabled = true
        commands.nextTrackCommand.isEnabled = true
        commands.previousTrackCommand.isEnabled = true
        commands.changePlaybackPositionCommand.isEnabled = true
    }

    private func installForegroundObservers() {
        #if os(iOS)
        guard !foregroundObserversInstalled else { return }
        foregroundObserversInstalled = true
        // 同步 publish,不用 Task 跳帧:退后台若已暂停,App 可能在
        // Task 跑到前就被挂起,后台发布丢失=灵动岛不出现、点岛无
        // 目标;回前台撤岛同理不能迟到。通知投递在主队列,本类
        // @MainActor,assumeIsolated 安全。
        // willEnterForeground 先撤岛(点灵动岛回来岛随转场收起,不在
        // App 内停留),didBecomeActive 兜底不经后台的回活。
        for name in [UIApplication.willEnterForegroundNotification,
                     UIApplication.didBecomeActiveNotification,
                     UIApplication.willResignActiveNotification,
                     UIApplication.didEnterBackgroundNotification] {
            NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main) { [weak self] note in
                MainActor.assumeIsolated {
                    // resign 时状态仍 .active,必须按通知名强制发布,
                    // 暂停也保留标题+封面,控制中心不显示未在播放。
                    let suppress = note.name == UIApplication.willEnterForegroundNotification
                        || note.name == UIApplication.didBecomeActiveNotification
                    self?.publish(forceSuppress: suppress)
                }
            }
        }
        #endif
    }

    func attach(to player: PlayerService) {
        installForegroundObservers()
""",
)

# 3) updateMetadata 的发布改走 publish()
replace_once(
    """        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = .playing
        refreshLikeState()""",
    """        publish()
        refreshLikeState()""",
)

# 2b) artworkStable446:切歌同步占位/同曲缓存,不再先发无封面信息
replace_once(
    """            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        publish()
        refreshLikeState()""",
    """            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        currentArtworkKey446 = "\\(track.id)|\\(track.album.picUrl ?? "")"
        if let art = lastArtwork433, lastArtworkKey446 == currentArtworkKey446 {
            info[MPMediaItemPropertyArtwork] = art
        } else {
            info[MPMediaItemPropertyArtwork] = placeholderArtwork446
        }
        publish()
        refreshLikeState()""",
)

# 4) 封面回填的发布改走 publish()
replace_once(
    """                self.info[MPMediaItemPropertyArtwork] = artwork
                MPNowPlayingInfoCenter.default().nowPlayingInfo = self.info""",
    """                self.info[MPMediaItemPropertyArtwork] = artwork
                self.publish()""",
)

# 5) updateElapsed 的发布改走 publish()(tick 在前台不再把灵动岛写回来)
replace_once(
    """        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = rate
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = rate > 0 ? .playing : .paused""",
    """        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = rate
        publish()""",
)

# 锚点外的直接发布点只警告不报错(清 nil 的合法写法不警告):
# CI 日志里能看到,上游新增发布路径时不会悄悄绕过前台抑制。
for line in src.splitlines():
    stripped = line.strip()
    if "MPNowPlayingInfoCenter.default().nowPlayingInfo =" in stripped \
            and not stripped.endswith("= nil"):
        print("警告: 补丁后仍有直接发布点,请确认是否绕过前台抑制:", stripped)

# 6) build433 封面空白修复:1024 地址在部分平台 CDN 404(酷狗尺寸段/
#    固定档位),旧版只试一个地址,失败即系统状态/AirPlay/锁屏无封面。
#    改 1024->512->300->原图逐级兜底;发布时若 info 缺封面而缓存里有
#    本曲封面则回填(前台抑制期抓到的封面退后台不丢)。
replace_once(
    """        artworkTask?.cancel()
        // 1024px: the lock screen's tap-to-fullscreen artwork presentation
        // needs high-resolution art to engage.
        guard let url = track.album.picUrl?.resizedImageURL(1024) else { return }
        artworkTask = Task { [weak self] in
            let apply: ImageCache.CachedImageHandler = { [weak self] image in
                guard let self, !Task.isCancelled else { return }
                let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                self.info[MPMediaItemPropertyArtwork] = artwork
                self.publish()
            }
            if let image = await ImageCache.shared.image(for: url, onCachedImage: apply) {
                apply(image)
            }
        }""",
    """        artworkTask?.cancel()
        // artworkFallback433:1024 失败逐级降档到原图,不再一失败就空白
        guard let pic = track.album.picUrl, !pic.isEmpty else { return }
        let trackID = track.id
        artworkTask = Task { [weak self] in
            let apply: ImageCache.CachedImageHandler = { [weak self] image in
                guard let self, !Task.isCancelled,
                      self.player?.currentTrack?.id == trackID else { return }
                let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                self.lastArtwork433 = artwork
                self.lastArtworkKey446 = self.currentArtworkKey446
                self.info[MPMediaItemPropertyArtwork] = artwork
                self.publish()
            }
            var urls: [URL] = []
            for size in [512, 300, 1024] {
                if let u = pic.resizedImageURL(size), !urls.contains(u) { urls.append(u) }
            }
            if let u = URL(string: pic), !urls.contains(u) { urls.append(u) }
            for url in urls {
                if Task.isCancelled { return }
                if let image = await ImageCache.shared.image(for: url, onCachedImage: apply) {
                    apply(image)
                    return
                }
            }
        }""",
)
replace_once(
    "    private var foregroundObserversInstalled = false\n",
    """    private var foregroundObserversInstalled = false
    // artworkStable446:占位图同步发布,真封面按曲目键回填
    private var lastArtwork433: MPMediaItemArtwork?
    private var lastArtworkKey446: String?
    private var currentArtworkKey446: String?
    private lazy var placeholderArtwork446: MPMediaItemArtwork = {
        let size = CGSize(width: 512, height: 512)
        #if os(iOS)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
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
        #else
        let image = PlatformImage(size: size)
        #endif
        return MPMediaItemArtwork(boundsSize: size) { _ in image }
    }()
""",
)
replace_once(
    """        foregroundSuppressed = false
        center.nowPlayingInfo = info""",
    """        foregroundSuppressed = false
        if info[MPMediaItemPropertyArtwork] == nil {
            if let art = lastArtwork433,
               lastArtworkKey446 == currentArtworkKey446 {
                info[MPMediaItemPropertyArtwork] = art
            } else {
                info[MPMediaItemPropertyArtwork] = placeholderArtwork446
            }
        }
        center.nowPlayingInfo = info""",
)

# 7) clear 同步清封面缓存键,防下一首串图
replace_once(
    """    func clear() {
        artworkTask?.cancel()
        artworkTask = nil
        info = [:]""",
    """    func clear() {
        artworkTask?.cancel()
        artworkTask = nil
        lastArtwork433 = nil
        lastArtworkKey446 = nil
        currentArtworkKey446 = nil
        info = [:]""",
)

path.write_text(src, encoding="utf-8")
print("== NowPlaying 前台抑制补丁已应用:", path)
