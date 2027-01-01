// SPDX-License-Identifier: AGPL-3.0-or-later
// IDIconStudio build429:DawnUI 播放器内页(选定版式)。
// 本文件在 CI 时由 cloud/build-xcframework.sh 注入 CodaPkg 的 CodaCore
// 模块内编译,因此可直接用 Coda 源码功能:PlayerService 播放/队列/歌词、
// AccountStore 平台账号、loginSheet 扫码登录、MusicLibrary 专辑/歌单。
// 版式:大封面(点开选 6 种样式)、标题左对齐、歌词、细进度、音量、
// 上一首/暂停/下一首,底部仅歌词/AirPlay/列表三圆钮;播放顺序/淡入
// 淡出/封面背景/专辑/播放列表/平台/接下来收进标题旁 ··· 的液态玻璃
// 播放选项,不再底部常显。专辑页一屏。
// Coda(Wow-CaiCai/Coda,AGPL-3.0-or-later)声明见 NOTICE.md。
import AVFoundation
import AVKit
import Combine
import Foundation
import MediaPlayer
import SwiftUI
import UIKit

/// DawnUI 动效令牌(与网页层 --dawn-spring/gooey/squash/tide 同语言):
/// 所有界面切换/展开/按压统一弹簧,禁止默认 withAnimation。
enum DawnMotion {
    static let spring = Animation.spring(response: 0.38, dampingFraction: 0.86)
    static let squash = Animation.spring(response: 0.32, dampingFraction: 0.62)
    static let tide = Animation.spring(response: 0.45, dampingFraction: 0.92)
}
/// DawnUI squash 按压:按下挤压、松手弹簧回弹;减弱动态只变透明度。
struct DawnPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.94 : 1))
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.squash,
                       value: configuration.isPressed)
    }
}

/// CodaCore 部署目标低于主 App(iOS26):iOS16/16.4+ 的 sheet 与
/// contentTransition 必须守卫,否则 CI 在 CodaCore 编译直接失败
/// (build422 run 52949116139:presentationCornerRadius 16.4+、
/// onChange 双参 17+)。运行时是 iOS27,守卫分支照常生效,
/// DawnUI 28 圆角/拖拽条/标题潮汐过渡不变;低版本降级为系统默认。
extension View {
    /// build431 小按钮触控区补足 44pt(HIG):视觉胶囊/圆钮尺寸不变,
    /// 只把可点范围扩到至少 44x44 并整区可点。
    func dawnHit44() -> some View {
        frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
    /// 液态玻璃:跟随全局开关 ce.theme.glass(网页「液态玻璃
    /// 效果」开关落盘同一键,默认开);关时降为普通半透明
    /// 材质,与全界面关玻璃口径一致。开时 iOS26 用系统
    /// glassEffect(可交互折射),低版本超薄材质+高光描边。
    func dawnLiquidGlass(cornerRadius: CGFloat,
                         tint: Color = .clear) -> some View {
        modifier(DawnLiquidGlassModifier(cornerRadius: cornerRadius,
                                         tint: tint))
    }
}

/// 玻璃开关必须用 @AppStorage 观察:开关变化时已打开的
/// 播放器立即跟随,不用重开。
private struct DawnLiquidGlassModifier: ViewModifier {
    var cornerRadius: CGFloat
    var tint: Color = .clear
    @AppStorage("ce.theme.glass") private var glassEnabled = true

    @ViewBuilder
    func body(content: Content) -> some View {
        if glassEnabled, #available(iOS 26.0, *) {
            // build431 统一液态玻璃:主题色只作玻璃 tint,不在玻璃
            // 下垫 card 色板(黑/灰底+色块断层/灰边根源)
            // .regular 由系统按「设置>显示与亮度>Liquid Glass」
            // 滑杆(透明↔色调)及降低透明度自动渲染,不写死 .clear
            content.glassEffect(.regular.tint(tint).interactive(),
                             in: RoundedRectangle(cornerRadius: cornerRadius,
                                                  style: .continuous))
        } else {
            // 关玻璃时不用 ultraThinMaterial:面板盖在旋转封面/
            // 歌词上,实时背景模糊每帧重算,展开/收起必掉帧
            // (日志 glass=false)。改近不透明实底,视觉仍是
            // 主题色面板,切换只走合成层动画。
            content.background(Color(uiColor: UIColor(tint)
                                        .withAlphaComponent(0.96)),
                            in: RoundedRectangle(cornerRadius: cornerRadius,
                                                 style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius,
                                          style: .continuous)
                    .stroke(LinearGradient(
                        colors: [.white.opacity(0.55), .white.opacity(0.10)],
                        startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1))
        }
    }
}

extension View {
    @ViewBuilder
    func dawnSheetStyle() -> some View {
        if #available(iOS 16.4, *) {
            self.presentationDetents([.large])
                .presentationCornerRadius(28)
                .presentationDragIndicator(.visible)
                // build431 去系统灰底板:内容自带背景,边缘不露灰边
                .presentationBackground(.clear)
        } else if #available(iOS 16.0, *) {
            self.presentationDetents([.large])
                .presentationDragIndicator(.visible)
        } else {
            self
        }
    }
    @ViewBuilder
    func dawnContentTransition() -> some View {
        if #available(iOS 16.0, *) {
            self.contentTransition(.opacity)
        } else {
            self
        }
    }
}

/// 系统音量滑杆(MPVolumeView 只留滑杆,路由钮由底部 AirPlay 圆钮承担)
private struct DawnVolumeView: UIViewRepresentable {
    var tint: UIColor
    func makeUIView(context: Context) -> MPVolumeView {
        let v = MPVolumeView()
        v.showsRouteButton = false
        v.tintColor = tint
        return v
    }
    func updateUIView(_ uiView: MPVolumeView, context: Context) {
        uiView.tintColor = tint
    }
}

/// AirPlay 路由选择(AVRoutePickerView),嵌进底部圆钮。
/// 前台为不显示灵动岛,NowPlayingManager 会撤下 nowPlayingInfo;
/// 系统 AirPlay 面板也读同一份信息,所以不临时发布就会显示
/// “未在播放”+灰色封面占位。打开面板前同步发布当前曲目与
/// 预取好的封面,关闭后立刻恢复前台抑制,不影响退后台发布。
private struct DawnAirPlayView: UIViewRepresentable {
    var tint: UIColor

    @MainActor
    final class Coordinator: NSObject, AVRoutePickerViewDelegate {
        private var presentingRoutes = false
        private var artworkTrackID: String?
        private var artworkImage: UIImage?
        private var artworkTask: Task<Void, Never>?

        @MainActor
        func prepareArtwork() {
            let player = PlayerService.shared
            guard let track = player.currentTrack else {
                artworkTask?.cancel()
                artworkTrackID = nil
                artworkImage = nil
                return
            }
            let trackKey = String(describing: track.id)
            guard artworkTrackID != trackKey else { return }
            artworkTask?.cancel()
            artworkTrackID = trackKey
            artworkImage = nil
            let pic = track.album.picUrl ?? ""
            guard !pic.isEmpty else { return }
            artworkTask = Task { @MainActor [weak self] in
                var urls: [URL] = []
                for size in [512, 300, 1024] {
                    if let url = pic.resizedImageURL(size),
                       !urls.contains(url) {
                        urls.append(url)
                    }
                }
                if let url = URL(string: pic), !urls.contains(url) {
                    urls.append(url)
                }
                for url in urls {
                    if Task.isCancelled { return }
                    if let image = await ImageCache.shared.image(for: url) {
                        guard let self, !Task.isCancelled,
                              self.artworkTrackID == trackKey else { return }
                        self.artworkImage = image
                        if self.presentingRoutes {
                            self.publishForRoutePicker()
                        }
                        return
                    }
                }
            }
        }

        @MainActor
        private func publishForRoutePicker() {
            let player = PlayerService.shared
            guard let track = player.currentTrack else { return }
            prepareArtwork()
            let duration = player.duration > 0
                ? player.duration : track.duration
            var info: [String: Any] = [
                MPMediaItemPropertyTitle: track.name,
                MPMediaItemPropertyArtist: track.artistNames,
                MPMediaItemPropertyAlbumTitle: track.album.name,
                MPMediaItemPropertyPlaybackDuration: duration,
                MPNowPlayingInfoPropertyElapsedPlaybackTime: player.progress,
                MPNowPlayingInfoPropertyPlaybackRate: player.isPlaying ? 1.0 : 0.0,
            ]
            if artworkTrackID == String(describing: track.id), let image = artworkImage {
                info[MPMediaItemPropertyArtwork] =
                    MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            } else {
                // artworkStable446:真封面未到先发占位,不让系统面空白
                let size = CGSize(width: 512, height: 512)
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
                info[MPMediaItemPropertyArtwork] =
                    MPMediaItemArtwork(boundsSize: size) { _ in image }
            }
            let center = MPNowPlayingInfoCenter.default()
            center.nowPlayingInfo = info
            center.playbackState = player.isPlaying ? .playing : .paused
        }

        nonisolated func routePickerViewWillBeginPresentingRoutes(
            _ routePickerView: AVRoutePickerView) {
            MainActor.assumeIsolated {
                presentingRoutes = true
                publishForRoutePicker()
            }
        }

        nonisolated func routePickerViewDidEndPresentingRoutes(
            _ routePickerView: AVRoutePickerView) {
            MainActor.assumeIsolated {
                presentingRoutes = false
                // 恢复前台不显示灵动岛的抑制;若已退后台则保留,
                // 交给 NowPlayingManager 的后台发布逻辑接管。
                if UIApplication.shared.applicationState == .active {
                    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
                }
            }
        }

        @MainActor
        func refreshIfPresenting() {
            prepareArtwork()
            if presentingRoutes {
                publishForRoutePicker()
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.tintColor = tint
        v.activeTintColor = tint
        v.prioritizesVideoDevices = false
        v.delegate = context.coordinator
        context.coordinator.prepareArtwork()
        return v
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.tintColor = tint
        uiView.activeTintColor = tint
        uiView.delegate = context.coordinator
        context.coordinator.refreshIfPresenting()
    }
}

// MARK: - 宿主桥(顶部胶囊播放状态跟随)

@MainActor
public enum IDDawnPlayerBridge {
    // 内置 Coda 插件源:首次启动自动添加 meizi 源 + 国内备用,
    // 用户不用手动粘贴地址、不用先登录。只加源(index),插件
    // 本体仍由用户在插件页点安装/确认,不静默装第三方代码。
    // 必须先 bootstrap() 读 registry 再 addIndex:未 load 时
    // addIndex 的 save() 会把已有插件/状态写成空表覆盖掉。
    private static var pluginSourceSeedStarted = false
    public static func seedPluginSourcesIfNeeded() {
        let seededKey = "id.player.pluginSourcesSeeded.v1"
        guard !pluginSourceSeedStarted,
              !UserDefaults.standard.bool(forKey: seededKey) else { return }
        pluginSourceSeedStarted = true
        let sources = [
            "https://raw.githubusercontent.com/meizijiu-18/coda-plugins/main/index.json",
            "https://gh-proxy.org/raw.githubusercontent.com/meizijiu-18/coda-plugins/main/index-ghproxy.json",
        ]
        Task { @MainActor in
            await PluginManager.shared.bootstrap()
            for address in sources
            where !PluginManager.shared.indexes.contains(
                where: { $0.url == address }) {
                try? await PluginManager.shared.addIndex(address)
            }
            // 两个都在才记完成;只成一个下次冷启动补另一个。
            // 记完成后用户手动删源不会被自动加回。
            if sources.allSatisfy({ address in
                PluginManager.shared.indexes.contains { $0.url == address }
            }) {
                UserDefaults.standard.set(true, forKey: seededKey)
            }
        }
    }

    // 入口胶囊封面只有 30pt,原图常 1MB+ 下完整张才显示必然慢:
    // 给网页层的是 Coda resizedImageURL(128) 缩略图(各平台 CDN
    // 尺寸参数/档位由 Coda 逻辑处理,含签名 CDN 不改 query)。
    // 同时按曲目预热内页 512 图进 Coda ImageCache,点开播放器
    // 时大封面直接命中缓存,不再现下。
    private static var warmedCover = ""
    // 锁屏/灵动岛封面小图 base64 缓存(pic -> b64)。
    // 管理器在 App target 里裸 URLSession 下封面会被部分平台
    // CDN 拒(无 UA/Referer 头),448 锁屏卡一直音符占位;
    // 这里走已验证的 Coda ImageCache 拿到图,压小随 stateJSON
    // 直传管理器,不再让它自己下载。
    private static var coverDataCache: [String: String] = [:]
    private static var coverDataFetching: Set<String> = []

    // MARK: 不被其他应用打断(混音开关 ce.musicMix,默认开)
    // 开:.playback + .mixWithOthers,与其他应用同时出声,不被
    // 暂停也不压低别人(不带 duckOthers);关:去掉 mixWithOthers
    // 独占,其他应用播放时按系统规则中断。Coda 内部起播可能
    // 重设会话盖掉混音,stateJSON tick 发现选项不符且在播时
    // 自愈重配;切换开关立即重配,不停当前曲。
    private static var interruptionObserverInstalled = false
    private static var wasPlayingBeforeInterruption = false

    public static var musicMixEnabled: Bool {
        UserDefaults.standard.object(forKey: "ce.musicMix") == nil
            || UserDefaults.standard.bool(forKey: "ce.musicMix")
    }

    public static func applyMusicMix() {
        installInterruptionObserver()
        let session = AVAudioSession.sharedInstance()
        let options: AVAudioSession.CategoryOptions =
            musicMixEnabled ? [.mixWithOthers] : []
        try? session.setCategory(.playback, mode: .default,
                                 options: options)
        try? session.setActive(true)
    }

    private static func installInterruptionObserver() {
        guard !interruptionObserverInstalled else { return }
        interruptionObserverInstalled = true
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(), queue: .main) { note in
            MainActor.assumeIsolated {
                guard let raw = note.userInfo?[
                        AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(
                        rawValue: raw) else { return }
                switch type {
                case .began:
                    wasPlayingBeforeInterruption =
                        PlayerService.shared.isPlaying
                    // 混音开时其他媒体本不该打断;真打断多为来电,
                    // 先重激活会话,结束时按系统建议恢复。
                    if musicMixEnabled { applyMusicMix() }
                case .ended:
                    let optsRaw = note.userInfo?[
                        AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                    let shouldResume = AVAudioSession
                        .InterruptionOptions(rawValue: optsRaw)
                        .contains(.shouldResume)
                    if wasPlayingBeforeInterruption,
                       shouldResume || musicMixEnabled {
                        applyMusicMix()
                        if !PlayerService.shared.isPlaying {
                            PlayerService.shared.togglePlayPause()
                        }
                    }
                    wasPlayingBeforeInterruption = false
                @unknown default:
                    break
                }
            }
        }
    }

    // 起播/切歌后 Coda 可能重设会话:稍后按开关重配一遍。
    private static func reapplyMusicMixSoon() {
        applyMusicMix()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            MainActor.assumeIsolated { applyMusicMix() }
        }
    }

    public static func stateJSON() -> String {
        let p = PlayerService.shared
        guard let t = p.currentTrack else { return "" }
        // 混音自愈:Coda 起播重设会话盖掉开关选项时,在播中
        // 发现不符立即按开关重配(只查选项,相符零动作)。
        if p.isPlaying {
            let hasMix = AVAudioSession.sharedInstance()
                .categoryOptions.contains(.mixWithOthers)
            if hasMix != musicMixEnabled { applyMusicMix() }
        }
        let pic = t.album.picUrl ?? ""
        if !pic.isEmpty, pic != warmedCover
            || (coverDataCache[pic] == nil
                && !coverDataFetching.contains(pic)) {
            warmedCover = pic
            coverDataFetching.insert(pic)
            Task {
                defer { coverDataFetching.remove(pic) }
                if let image = await dawnCoverImage(pic: pic) {
                    // 压 72px JPEG,base64 ≤约 2.4KB(活动状态 4KB 限)
                    for side in [72.0, 48.0] {
                        let small = UIGraphicsImageRenderer(
                            size: CGSize(width: side, height: side)
                        ).image { _ in
                            image.draw(in: CGRect(x: 0, y: 0,
                                                  width: side, height: side))
                        }
                        var done = false
                        for quality in [0.55, 0.4, 0.28] {
                            guard let jpeg = small.jpegData(
                                compressionQuality: quality) else { continue }
                            let b64 = jpeg.base64EncodedString()
                            guard b64.count <= 2400 else { continue }
                            coverDataCache[pic] = b64
                            done = true
                            break
                        }
                        if done { break }
                    }
                }
            }
            // build431:封面背景色场提前算好缓存,点开播放器首帧
            // 直接铺渲染背景,不再先灰一帧等异步加载。
            DawnCoverArtCache.prewarm(key: pic)
        }
        let lyricLines = p.lyrics?.lines ?? []
        let lyricIdx = p.lyrics?.activeIndex(at: p.progress) ?? -1
        let lyricLine = lyricLines.indices.contains(lyricIdx) ? lyricLines[lyricIdx].text : ""
        var obj: [String: Any] = [
            "title": t.name,
            "artist": t.artistNames,
            "album": t.album.name,
            "playing": p.isPlaying,
            "pos": p.progress,
            "dur": p.duration > 0 ? p.duration : t.duration,
            "cover": pic.resizedImageURL(128)?.absoluteString ?? pic,
            "provider": AccountStore.shared.provider.rawValue,
            "lyric": lyricLine,
            "favorite": favoriteKeys.contains("\(t.name)|\(t.artistNames)"),
        ]
        if let b64 = coverDataCache[pic] { obj["coverData"] = b64 }
        guard let data = try? JSONSerialization.data(withJSONObject: obj),
              let s = String(data: data, encoding: .utf8) else { return "" }
        return s
    }
    // 锁屏星标收藏:本地收藏集持久化(平台收藏接口无单曲 toggle,
    // 不假装同步平台);stateJSON 回读 favorite 显示实心星。
    private static var favoriteKeys: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "id.player.favorites") ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: "id.player.favorites") }
    }
    public static func toggleFavoriteCurrent() {
        guard let t = PlayerService.shared.currentTrack else { return }
        var keys = favoriteKeys
        let k = "\(t.name)|\(t.artistNames)"
        if keys.contains(k) { keys.remove(k) } else { keys.insert(k) }
        favoriteKeys = keys
    }
    public static func toggle() {
        PlayerService.shared.togglePlayPause()
        reapplyMusicMixSoon()
    }
    public static func next() {
        PlayerService.shared.next()
        reapplyMusicMixSoon()
    }
    public static func prev() {
        PlayerService.shared.previous()
        reapplyMusicMixSoon()
    }

    // build421 简单搜歌(DawnUI 设计):顶部搜索展开只留搜索框+最近搜过+
    // 结果列表,不列平台;搜索走 Coda AggregateSearch 全平台合并匹配,
    // 点歌直接播放,顶部胶囊跟随。结果缓存于此,点播按下标取。
    private static let aggregate = AggregateSearch()
    private static var searchCache: [Track] = []
    private static var searchGeneration = 0

    public static func search(_ query: String,
                              completion: @escaping (String) -> Void) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        // 代次防竞态:连发搜索时旧请求后返回会覆盖新结果的缓存与回调,
        // 网页层点歌下标就和屏幕上列表对不上。只认最后一次。
        searchGeneration += 1
        let generation = searchGeneration
        guard !q.isEmpty else { searchCache = []; completion("[]"); return }
        Task { @MainActor in
            do {
                let page = try await aggregate.search(q, .songs, 20, 0)
                guard generation == searchGeneration else { return }
                let songs = page.songs ?? []
                searchCache = songs
                // 搜歌列表封面 40pt 同样给 128 缩略图;点歌后胶囊
                // 用同一 URL,网页缓存直接命中,不二次下载原图。
                let rows: [[String: Any]] = songs.map { t in
                    ["title": t.name,
                     "artist": t.artistNames,
                     "album": t.album.name,
                     "cover": (t.album.picUrl ?? "")
                        .resizedImageURL(128)?.absoluteString
                        ?? (t.album.picUrl ?? ""),
                     "dur": t.duration]
                }
                let data = try JSONSerialization.data(withJSONObject: rows)
                completion(String(data: data, encoding: .utf8) ?? "[]")
            } catch {
                guard generation == searchGeneration else { return }
                searchCache = []
                completion("[]")
            }
        }
    }

    public static func playSearch(index: Int) {
        guard searchCache.indices.contains(index) else { return }
        PlayerService.shared.play(tracks: searchCache, source: .none,
                                  startAt: searchCache[index])
        reapplyMusicMixSoon()
    }
}

// MARK: - 主题跟随(build422:播放器不跟主题色根因=写死绿色+没人通知原生)
// 网页主题落盘 UserDefaults:ce.theme.webColor(hex)/ce.theme.color(9色索引)/
// ce.theme.mode(0跟随 1浅 2深),wuiTheme 落盘后发 IDThemeDidChange 通知;
// 本类观察通知+UserDefaults 变化,已打开的播放器立即变色不重启。
@MainActor
public final class IDDawnTheme: ObservableObject {
    public static let shared = IDDawnTheme()
    @Published public private(set) var accentHex: String = "#1d1d1f" /* 默认白色主题 */
    @Published public private(set) var mode: Int = 0   // 0跟随 1浅 2深
    private var observers: [NSObjectProtocol] = []
    // 与网页 THEMES 九色同序同值
    private static let palette = ["#34c759", "#6d4ac8", "#0e7c86", "#b45309",
                                  "#c2185b", "#3a3a3c", "#050505", "#377af6",
                                  "#79b31b"]
    private init() {
        reload()
        let nc = NotificationCenter.default
        for name in [Notification.Name("IDThemeDidChange"),
                     UserDefaults.didChangeNotification] {
            observers.append(nc.addObserver(forName: name, object: nil,
                                            queue: .main) { [weak self] _ in
                Task { @MainActor in self?.reload() }
            })
        }
    }
    public func reload() {
        let ud = UserDefaults.standard
        var hex = ud.string(forKey: "ce.theme.webColor") ?? ""
        if !(hex.hasPrefix("#") && hex.count == 7) {
            let idx = ud.object(forKey: "ce.theme.color") == nil
                ? 0 : ud.integer(forKey: "ce.theme.color")
            hex = Self.palette.indices.contains(idx) ? Self.palette[idx]
                                                     : Self.palette[0]
        }
        let m = ud.integer(forKey: "ce.theme.mode")
        if hex != accentHex { accentHex = hex }
        if m != mode { mode = m }
    }
    public var isDark: Bool {
        if mode == 2 { return true }
        if mode == 1 { return false }
        return UITraitCollection.current.userInterfaceStyle == .dark
    }
    private var rawRGB: (Double, Double, Double) {
        var v: UInt64 = 0
        Scanner(string: String(accentHex.dropFirst())).scanHexInt64(&v)
        return (Double((v >> 16) & 255) / 255, Double((v >> 8) & 255) / 255,
                Double(v & 255) / 255)
    }
    /// 对比度钳制(build435):白色/极浅自定义色直接作强调色时播放器
    /// 按钮白底白图标、歌词当前行白字全糊(网页层白色主题已映射深灰,
    /// 原生此前拿 #ffffff 原样用)。按相对亮度自动调整保色相:亮度
    /// >0.55 换成文字色 ink #17181c 作按钮底配白图标(深浅同口径,
    /// 深色不再换近白底——白钮白图标全糊),
    /// 普通主题色不动;深色下极暗色
    /// 提亮到 0.06 防黑钮融进深底。网页 applyTheme 同口径,全 App 一致。
    private var rgb: (Double, Double, Double) {
        var (r, g, b) = rawRGB
        func lum(_ r: Double, _ g: Double, _ b: Double) -> Double {
            func f(_ v: Double) -> Double {
                v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)
        }
        if lum(r, g, b) > 0.55 {
            r = 23/255; g = 24/255; b = 28/255
        }
        if isDark && lum(r, g, b) < 0.06 {
            var lo = 0.0, hi = 1.0
            for _ in 0..<24 {
                let t = (lo + hi) / 2
                if lum(r + (1 - r) * t, g + (1 - g) * t,
                       b + (1 - b) * t) < 0.06 { lo = t } else { hi = t }
            }
            r += (1 - r) * hi; g += (1 - g) * hi; b += (1 - b) * hi
        }
        return (r, g, b)
    }
    private func mix(_ a: (Double, Double, Double), _ b: (Double, Double, Double),
                     _ t: Double) -> Color {
        Color(red: a.0 + (b.0 - a.0) * t, green: a.1 + (b.1 - a.1) * t,
              blue: a.2 + (b.2 - a.2) * t)
    }
    /// 主题色:深色提亮保对比(同原生色板 dark 口径),浅色原色
    public var accent: Color {
        isDark ? mix(rgb, (1, 1, 1), 0.28) : mix(rgb, rgb, 0)
    }
    /// 页底/墨/次级/卡:与网页 --bg/--ink/--sub/--card 同配方 color-mix
    public var bg: Color {
        isDark ? mix((0.063, 0.063, 0.071), rgb, 0.12)
               : mix((0.961, 0.961, 0.965), rgb, 0.07)
    }
    public var ink: Color {
        isDark ? mix((0.949, 0.949, 0.957), rgb, 0.10)
               : mix((0.090, 0.094, 0.110), rgb, 0.14)
    }
    public var sub: Color {
        isDark ? mix((0.604, 0.616, 0.639), rgb, 0.18)
               : mix((0.463, 0.478, 0.502), rgb, 0.20)
    }
    public var card: Color {
        isDark ? mix((0.106, 0.106, 0.118), rgb, 0.10)
               : mix((1, 1, 1), rgb, 0.03)
    }
    public var uiBg: UIColor { UIColor(bg) }
}

// MARK: - 封面背景渲染(DawnUI 设计,苹果音乐质感)
// 不是把封面高斯糊一层:封面先降采样成抽象色场(无可辨细节),
// 再提取主/副色做渐变基底,叠第二层错位色场(softLight)、主副色
// 光晕、主题色融合、噪点颗粒与暗角;切歌新旧两层交叉淡化,
// 加载失败/无封面不进层,露出默认主题背景。
fileprivate struct DawnRGB {
    var r: Double, g: Double, b: Double
    var color: Color { Color(red: r, green: g, blue: b) }
    var luminance: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b }
    var saturation: Double {
        let mx = max(r, g, b), mn = min(r, g, b)
        return mx <= 0 ? 0 : (mx - mn) / mx
    }
    func distance(to o: DawnRGB) -> Double {
        let dr = r - o.r, dg = g - o.g, db = b - o.b
        return (dr * dr + dg * dg + db * db).squareRoot()
    }
    /// 提纯:绕灰轴放大色度,封面灰蒙蒙时背景仍有色彩层次
    func vivified(_ k: Double = 1.28) -> DawnRGB {
        let avg = (r + g + b) / 3
        func f(_ v: Double) -> Double { min(1, max(0, avg + (v - avg) * k)) }
        return DawnRGB(r: f(r), g: f(g), b: f(b))
    }
}

fileprivate struct DawnCoverArt: Identifiable {
    let key: String
    let image: UIImage          // 72px 色场图,放大后天然柔和
    let primary: DawnRGB        // 主色(饱和度加权占比最高)
    let secondary: DawnRGB      // 副色(与主色拉开距离的第二色)
    let averageLuminance: Double // 整图平均亮度,决定可读性纱幕厚度
    var id: String { key }

    static func make(key: String, cover: UIImage) -> DawnCoverArt {
        let side: CGFloat = 72
        let field = UIGraphicsImageRenderer(
            size: CGSize(width: side, height: side)).image { _ in
            // aspectFill 居中裁切,和封面显示口径一致
            let s = max(side / cover.size.width, side / cover.size.height)
            let w = cover.size.width * s, h = cover.size.height * s
            cover.draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2,
                                  width: w, height: h))
        }
        let fallback = DawnRGB(r: 0.45, g: 0.5, b: 0.55)
        guard let cg = field.cgImage else {
            return DawnCoverArt(key: key, image: field, primary: fallback,
                                secondary: fallback, averageLuminance: 0.5)
        }
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &px, width: w, height: h, bitsPerComponent: 8,
            bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else {
            return DawnCoverArt(key: key, image: field, primary: fallback,
                                secondary: fallback, averageLuminance: 0.5)
        }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        // 量化分桶(每通道 3bit),饱和色权重更高:主色要的是
        // 封面的「性格色」,不是大面积灰白底
        var buckets: [Int: (weight: Double, r: Double, g: Double, b: Double)] = [:]
        var lumSum = 0.0, lumCount = 0.0
        var i = 0
        while i < px.count {
            let a = Double(px[i + 3]) / 255
            if a > 0.6 {
                let c = DawnRGB(r: Double(px[i]) / 255 / a,
                                g: Double(px[i + 1]) / 255 / a,
                                b: Double(px[i + 2]) / 255 / a)
                let lum = c.luminance
                lumSum += lum; lumCount += 1
                if lum > 0.04, lum < 0.97 {
                    // 近白/近黑大面积底降权,性格色才当得了主色
                    var weight = 0.35 + c.saturation * 2.4
                    if lum > 0.92 { weight *= 0.15 }
                    else if lum < 0.08 { weight *= 0.3 }
                    let bk = (Int(c.r * 7.99) << 6) | (Int(c.g * 7.99) << 3)
                        | Int(c.b * 7.99)
                    var e = buckets[bk] ?? (0, 0, 0, 0)
                    e.weight += weight
                    e.r += c.r * weight; e.g += c.g * weight; e.b += c.b * weight
                    buckets[bk] = e
                }
            }
            i += 8   // 隔像素采样,72px 图足够代表整图
        }
        // 按饱和度加权后的桶权重排序:面积大但灰的底色压不过性格色
        let byWeight = buckets.values.sorted { $0.weight > $1.weight }
            .map { DawnRGB(r: $0.r / $0.weight, g: $0.g / $0.weight,
                           b: $0.b / $0.weight) }
        let primary = (byWeight.first ?? fallback).vivified()
        let secondary = (byWeight.first {
            $0.distance(to: primary) > 0.34
        } ?? primary).vivified(1.18)
        return DawnCoverArt(key: key, image: field, primary: primary,
                            secondary: secondary,
                            averageLuminance: lumCount > 0
                                ? lumSum / lumCount : 0.5)
    }

    /// 噪点颗粒贴图:确定性伪随机,全屏平铺,消除大面积渐变色带
    static let grainTile: UIImage = {
        let side: CGFloat = 160
        return UIGraphicsImageRenderer(
            size: CGSize(width: side, height: side)).image { ctx in
            var seed: UInt64 = 0x9E3779B97F4A7C15
            func rnd() -> Double {
                seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
                return Double(seed % 10000) / 10000
            }
            for _ in 0..<9000 {
                let v = rnd()
                UIColor(white: v > 0.5 ? 1 : 0, alpha: 0.5).setFill()
                ctx.fill(CGRect(x: rnd() * Double(side),
                                y: rnd() * Double(side), width: 1, height: 1))
            }
        }
    }()
}

/// 大封面多档兜底:512 档 404/失败时依次降 300/256/128
/// 与原图,不直接落占位图。CDN 某些尺寸档不存在是常事,
/// 单档失败不等于没封面。
@MainActor
fileprivate func dawnCoverImage(pic: String) async -> UIImage? {
    var urls: [URL] = []
    for size in [512, 300, 256, 128] {
        if let url = pic.resizedImageURL(size), !urls.contains(url) {
            urls.append(url)
        }
    }
    if let url = URL(string: pic), !urls.contains(url) {
        urls.append(url)
    }
    for url in urls {
        if Task.isCancelled { return nil }
        if let image = await ImageCache.shared.image(for: url) {
            return image
        }
    }
    return nil
}

/// 大封面视图:走多档兜底加载,全部失败才显示占位;
/// 切歌按 pic 重新加载,旧图不串到新曲。
private struct DawnFallbackCoverView<Placeholder: View>: View {
    let pic: String
    @ViewBuilder var placeholder: () -> Placeholder
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: pic) {
            image = nil
            let loaded = await dawnCoverImage(pic: pic)
            if !Task.isCancelled { image = loaded }
        }
    }
}

/// build431 封面背景缓存:顶部胶囊 tick 时预热当前曲色场,
/// 播放器打开首帧同步取用;切歌预热新曲,旧层交叉淡化不变。
@MainActor
fileprivate enum DawnCoverArtCache {
    private static var art: DawnCoverArt?
    private static var warming = ""
    static func cached(key: String) -> DawnCoverArt? {
        art?.key == key ? art : nil
    }
    static func store(_ a: DawnCoverArt) { art = a }
    static func prewarm(key: String) {
        guard !key.isEmpty, art?.key != key, warming != key,
              UserDefaults.standard.bool(
                forKey: "id.player.coverBackground.v1")
        else { return }
        warming = key
        Task { @MainActor in
            // 512 档失败降档兜底,封面背景不因单档 404 缺席
            let image = await dawnCoverImage(pic: key)
            if warming == key { warming = "" }
            if let image {
                art = DawnCoverArt.make(key: key, cover: image)
            }
        }
    }
}

// MARK: - DawnUI 播放器内页

public struct IDDawnPlayerView: View {
    private let onClose: () -> Void
    public init(onClose: @escaping () -> Void) {
        self.onClose = onClose
        // 首帧即铺缓存色场,不等 .task 异步加载(灰首帧根因)。
        // DawnCoverArtCache 是 @MainActor 隔离,init 非隔离:
        // 只在主线程(呈现入口恒在主线程)assumeIsolated 取缓存,
        // 非主线程构造时跳过首帧种子,.task 里照常加载。
        if Thread.isMainThread,
           UserDefaults.standard.bool(
            forKey: "id.player.coverBackground.v1"),
           let cached = MainActor.assumeIsolated({ () -> DawnCoverArt? in
               guard let key = PlayerService.shared.currentTrack?.album.picUrl
               else { return nil }
               return DawnCoverArtCache.cached(key: key)
           }) {
            _bgLayers = State(initialValue: [cached])
        }
    }

    @ObservedObject private var player = PlayerService.shared
    @ObservedObject private var account = AccountStore.shared
    // 五平台已保存账号(头像/昵称):非当前平台也显示真实头像
    @ObservedObject private var savedAccounts = MusicAccountManager.shared
    @ObservedObject private var settings = SettingsManager.shared
    @ObservedObject private var theme = IDDawnTheme.shared

    private enum Page { case player, album, playlist }
    // 6 种封面样式:浅蓝黑胶/居中黑胶/偏置黑胶/圆形/方形/粒子圆盘。
    // 浅蓝=主题色浅色调,全部颜色派生自 green,换主题自动跟随。
    private enum CoverStyle: String, CaseIterable {
        case lightVinyl, centeredVinyl, offsetVinyl, circle, square, particle
        var label: String {
            switch self {
            case .lightVinyl: return "浅蓝黑胶"
            case .centeredVinyl: return "居中黑胶"
            case .offsetVinyl: return "偏置黑胶"
            case .circle: return "圆形"
            case .square: return "方形"
            case .particle: return "粒子圆盘"
            }
        }
        var rotates: Bool {
            switch self {
            case .lightVinyl, .centeredVinyl, .offsetVinyl, .particle, .circle:
                return true
            case .square:
                return false
            }
        }
    }
    @State private var page: Page = .player
    @State private var loginExpanded = false
    @State private var selectedProvider = ""
    @State private var showLogin = false
    @State private var showCodaLibrary = false
    @State private var albumOverrideID: Int? = nil
    @State private var vinylAngle: Double = 0
    // 旋转锚点:起转时刻与当时角度,停转时按流逝时间算回当前角
    @State private var spinAnchorDate: Date? = nil
    @State private var spinAnchorAngle: Double = 0
    // 起转代次:冻结后下一 runloop 才真正起动画(见 updateSpin),
    // 代次对不上说明期间已暂停/收起/重启,旧的延迟起转作废
    @State private var spinGeneration = 0
    @State private var scrubFrac: Double? = nil
    // build429:··· 播放选项 / 点封面选样式,两块液态玻璃浮层
    @State private var showOptions = false
    @State private var showCoverPicker = false
    // 封面样式(6 种,颜色全走主题色 green)与黑胶/粒子旋转开关,持久化
    @AppStorage("id.player.coverStyle.v1")
    private var coverStyleRaw = CoverStyle.lightVinyl.rawValue
    @AppStorage("id.player.coverRotate.v1")
    private var coverRotate = true
    // 底部歌词圆钮:歌词区显隐,关掉封面自动变大补位
    @AppStorage("id.player.showLyrics.v1")
    private var showLyrics = true
    // 点歌词展开完整歌词:封面同步缩小让位,再点收回三行
    @State private var expandedLyrics = false
    private var coverStyle: CoverStyle {
        CoverStyle(rawValue: coverStyleRaw) ?? .lightVinyl
    }
    // 封面背景:手动开关,默认关,选择持久化;打开后当前封面渲染
    // 整屏背景,切歌交叉淡化,加载失败/无封面回默认主题背景。
    @AppStorage("id.player.coverBackground.v1")
    private var coverBackground = false
    // 不被其他应用打断:默认开(与本地音乐会话原混音行为一致),
    // 开=与其他应用同时出声不被暂停/压低,关=独占。键与原生
    // 本地音乐/视频会话共用 ce.musicMix,一处开关全 App 生效。
    @AppStorage("ce.musicMix")
    private var musicMix = true
    // 主题跟随应用:默认关=文字与控件固定中性黑、背景跟随主题;
    // 开=文字、背景与控件全部跟随应用主题色/深浅色。持久化,
    // 切换立即生效(green/ink/sub/accentInk 按开关取色)。
    @AppStorage("id.player.themeFollowApp.v1")
    private var themeFollowApp = false
    @State private var bgLayers: [DawnCoverArt] = []
    @State private var bgDrift = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // 跟随系统深浅时靠它感知外观切换并 reload 主题(build422 漏声明,
    // body 里 onChange(of: colorScheme) 直接编译失败)。
    @Environment(\.colorScheme) private var colorScheme
    // 进后台系统会撤掉 repeatForever 动画,回前台不会自动恢复,
    // 且视图没消失不会再走 onAppear——靠 scenePhase 补重启
    @Environment(\.scenePhase) private var scenePhase

    // 背景始终跟随主题;文字与控件看「主题跟随应用」开关:
    // 关=文字固定黑色(次级黑 55%),控件中性黑(green 派生色
    // 全变黑/黑透明度:主按钮与选中态黑底白图标、其余图标黑、
    // 进度/音量已播段黑、未播段灰),不出现主题色;
    // 开=文字与控件全部跟随应用主题。accent 底上的字恒白色
    // (开时主题色底、关时黑底)。
    private var green: Color { themeFollowApp ? theme.accent : .black }
    private var bg: Color { theme.bg }
    private var ink: Color { themeFollowApp ? theme.ink : .black }
    private var sub: Color {
        themeFollowApp ? theme.sub : .black.opacity(0.55)
    }
    private var accentInk: Color { .white }
    private var card: Color { theme.card }

    private static let platforms: [(raw: String, name: String)] = [
        ("qq", "QQ音乐"), ("netease", "网易云"), ("kugou", "酷狗"),
        ("qishui", "汽水"), ("bodian", "波点"),
    ]

    // 封面背景生效中:胶囊底换半透卡色,忙背景上文字仍可读
    private var coverBGActive: Bool {
        coverBackground && page == .player && !bgLayers.isEmpty
    }
    private var chipBg: Color {
        coverBGActive ? card.opacity(theme.isDark ? 0.48 : 0.68)
                      : green.opacity(0.13)
    }

    public var body: some View {
        ZStack {
            bg.ignoresSafeArea()
            // 封面背景进出子页的淡入淡出只挂在背景层自己身上;
            // 挂根部会与子页 spring 同时动画同一布局,双弹簧打架掉帧
            coverBackgroundLayer
                .animation(reduceMotion ? .easeOut(duration: 0.2)
                                        : DawnMotion.tide, value: page)
            VStack(spacing: 0) {
                header
                Group {
                    switch page {
                    case .player: playerPage
                    case .album: albumPage
                    case .playlist: playlistPage
                    }
                }
                .transition(reduceMotion ? .opacity
                    : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                  removal: .move(edge: .leading).combined(with: .opacity)))
                .animation(reduceMotion ? .easeOut(duration: 0.2) : DawnMotion.spring, value: page)
            }
        }
        .foregroundStyle(ink)
        .preferredColorScheme(theme.mode == 2 ? .dark
                              : theme.mode == 1 ? .light : nil)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : DawnMotion.tide, value: theme.accentHex)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : DawnMotion.tide, value: theme.mode)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : DawnMotion.tide,
                   value: coverBackground)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : DawnMotion.tide,
                   value: themeFollowApp)
        .loginSheet(isPresented: $showLogin)
        .sheet(isPresented: $showCodaLibrary) {
            ZStack(alignment: .topLeading) {
                IOSMainWindow()
                Button {
                    showCodaLibrary = false
                } label: {
                    Label("返回播放器", systemImage: "chevron.down")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .dawnHit44()
                .padding(.leading, 14).padding(.top, 10)
            }
            .dawnSheetStyle()
        }
        .task {
            // 交叉淡化(AutoMix)默认开:用户从没设置过时打开,
            // 上一首结尾渐出、下一首渐入;手动关过则尊重选择。
            if UserDefaults.standard.object(forKey: "settings.automixEnabled") == nil {
                settings.automixEnabled = true
            }
            if selectedProvider.isEmpty { selectedProvider = account.provider.rawValue }
            await account.bootstrap()
            if selectedProvider.isEmpty { selectedProvider = account.provider.rawValue }
        }
        // 封面背景加载:开关/切歌(封面 URL 变)触发;新图没到之前
        // 旧层不撤,到了交叉淡化,失败/超时/无封面淡回默认背景。
        .task(id: "\(coverBackground)|\(player.currentTrack?.album.picUrl ?? "")") {
            await loadCoverBackground()
        }
        // 单参 onChange(iOS14+):双参/initial 是 iOS17+,CodaCore 目标低
        .onChange(of: colorScheme) { _ in theme.reload() }
        .onChange(of: reduceMotion) { rm in
            // build431 减弱动态中途打开:封面背景漂移(repeatForever)
            // 立即停;黑胶/粒子旋转同步停转并冻结在当前角度。
            if rm { withAnimation(.easeOut(duration: 0.2)) { bgDrift = false } }
            updateSpin()
        }
        .onChange(of: account.provider.rawValue) { raw in
            // 登录页内切换/启动恢复改了当前平台时,胶囊选择跟随,不停在旧平台。
            selectedProvider = raw
        }
        // 封面旋转:合成层连续动画(见 updateSpin),状态变化时启停。
        // 进播放器/切歌/切样式/关选择器都会重建封面视图,旧
        // repeatForever 动画随视图丢弃,但锚点还在——必须强制
        // 重锚重启,否则只能手动开关一次清锚点才转。
        .onAppear {
            updateSpin(force: true)
            if player.isPlaying { IDDawnPlayerBridge.applyMusicMix() }
        }
        .onDisappear { stopSpin() }
        .onChange(of: player.isPlaying) { _ in updateSpin(force: true) }
        .onChange(of: player.currentTrack?.id) { _ in updateSpin(force: true) }
        .onChange(of: page) { _ in updateSpin(force: true) }
        .onChange(of: coverRotate) { _ in updateSpin() }
        .onChange(of: coverStyleRaw) { _ in updateSpin(force: true) }
        .onChange(of: showCoverPicker) { open in
            if !open { updateSpin(force: true) }
        }
        // 以下都会重建/缩放封面视图,repeatForever 动画随旧视图
        // 丢弃而锚点还在,不强制重启就一直停着(日志 14:55 开
        // 播放器后进后台又回前台、14:56 主题/玻璃反复变化):
        // 歌词展开收起、歌词显隐、选项面板、封面背景、主题色/
        // 深浅、回前台。全部补强制重锚,角度不跳。
        .onChange(of: expandedLyrics) { _ in updateSpin(force: true) }
        .onChange(of: showLyrics) { _ in updateSpin(force: true) }
        .onChange(of: showOptions) { open in
            if !open { updateSpin(force: true) }
        }
        .onChange(of: coverBackground) { _ in updateSpin(force: true) }
        // 混音开关切换立即重配音频会话,不中断当前播放
        .onChange(of: musicMix) { _ in
            IDDawnPlayerBridge.applyMusicMix()
        }
        .onChange(of: theme.accentHex) { _ in updateSpin(force: true) }
        .onChange(of: theme.mode) { _ in updateSpin(force: true) }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                updateSpin(force: true)
            } else {
                // 进后台先冻结当前角,回前台从该角续转不跳
                stopSpin()
            }
        }
        // 打开转场(快照 morph)期间起的动画会被转场吞掉,转场
        // 结束后补一次强制重启,进播放器自动转、无需手动开关
        .task(id: shouldSpin) {
            guard shouldSpin else { return }
            try? await Task.sleep(nanoseconds: 500_000_000)
            if !Task.isCancelled { updateSpin(force: true) }
        }
    }

    // 封面旋转走 SwiftUI 线性 repeatForever 动画:rotationEffect 是
    // 图层 transform,由合成器(GPU)逐帧插值,跟随屏幕刷新率
    // (ProMotion 120Hz),不触发 body 重绘。旧版 0.05s 定时器改
    // @State 只有 20fps 且每帧整页重算,是帧率低的根因。
    // 转速与旧版一致:36°/s,一圈 10 秒。
    private var shouldSpin: Bool {
        player.isPlaying && page == .player && !reduceMotion
            && coverRotate && coverStyle.rotates
    }

    private func updateSpin(force: Bool = false) {
        guard shouldSpin else {
            spinGeneration += 1
            stopSpin()
            return
        }
        if spinAnchorDate != nil {
            guard force else { return }
            // 强制重启:先按锚点冻结当前角,再从该角起转,不跳角度
            stopSpin()
        }
        spinGeneration += 1
        let generation = spinGeneration
        spinAnchorAngle = vinylAngle.truncatingRemainder(dividingBy: 360)
        spinAnchorDate = Date()
        vinylAngle = spinAnchorAngle
        // 冻结值与动画目标同帧写入会被 SwiftUI 合并,动画可能
        // 被吞掉只剩静止角度。下一 runloop 再起 repeatForever,
        // 先让冻结角真正落到视图上;期间暂停/收起/再次重启
        // 代次对不上,这次延迟起转自动作废。
        DispatchQueue.main.async {
            guard generation == spinGeneration, shouldSpin,
                  spinAnchorDate != nil else { return }
            withAnimation(.linear(duration: 10)
                .repeatForever(autoreverses: false)) {
                vinylAngle = spinAnchorAngle + 360
            }
        }
    }

    // 停转:按锚点算回当前角度,无动画冻结,暂停不跳回 0 度
    private func stopSpin() {
        guard let anchor = spinAnchorDate else { return }
        let elapsed = Date().timeIntervalSince(anchor)
        spinAnchorDate = nil
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            vinylAngle = (spinAnchorAngle + elapsed * 36)
                .truncatingRemainder(dividingBy: 360)
        }
    }

    // 头部栏:只留右上「收起」胶囊,无返回、无横线把手;
    // 标题严格居中,不受右侧按钮影响。专辑/播放列表子页
    // 同样只留收起,点按关闭整个播放器。
    private var header: some View {
        ZStack {
            Text(page == .player ? "播放器" : page == .album ? "专辑" : "播放列表")
                .font(.system(size: 17, weight: .bold))
                .frame(maxWidth: .infinity, alignment: .center)
                .dawnContentTransition()
                .animation(reduceMotion ? .easeOut(duration: 0.2) : DawnMotion.tide, value: page)
            HStack {
                Spacer()
                Button {
                    onClose()
                } label: {
                    Text("收起")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(ink)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(chipBg, in: Capsule())
                }
                .dawnHit44()
                .accessibilityLabel("收起播放器")
            }
            .padding(.horizontal, 18)
        }
        .frame(height: 54)
    }

    // MARK: 封面背景(DawnUI 设计)

    @MainActor
    private func loadCoverBackground() async {
        let fade = reduceMotion ? Animation.easeOut(duration: 0.25)
                                : Animation.easeInOut(duration: 0.9)
        guard coverBackground else {
            if !bgLayers.isEmpty { withAnimation(fade) { bgLayers = [] } }
            return
        }
        let key = player.currentTrack?.album.picUrl ?? ""
        guard !key.isEmpty else {
            if !bgLayers.isEmpty { withAnimation(fade) { bgLayers = [] } }
            return
        }
        if bgLayers.last?.key == key { return }
        if let cached = DawnCoverArtCache.cached(key: key) {
            bgLayers = [cached]; return
        }
        // 与封面同键(512)走 Coda ImageCache,预热过的基本秒回;
        // 7 秒没回来按加载失败处理,回默认背景,不无限等。
        let image: UIImage? = await withTaskGroup(of: UIImage?.self) { group in
            group.addTask { await dawnCoverImage(pic: key) }
            group.addTask {
                try? await Task.sleep(nanoseconds: 7_000_000_000)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        guard !Task.isCancelled, coverBackground,
              (player.currentTrack?.album.picUrl ?? "") == key else { return }
        if let image {
            let art = DawnCoverArt.make(key: key, cover: image)
            DawnCoverArtCache.store(art)
            // 只留新层:旧层走 opacity transition 与新层交叉淡化
            withAnimation(fade) { bgLayers = [art] }
        } else if !bgLayers.isEmpty {
            withAnimation(fade) { bgLayers = [] }
        }
    }

    @ViewBuilder
    private var coverBackgroundLayer: some View {
        if coverBackground, page == .player {
            ZStack {
                ForEach(bgLayers) { art in
                    // 整层色场(双全屏模糊+混合模式+噪点)光栅化成
                    // 一张纹理,漂移只变换纹理;旧版漂移直接动模糊
                    // 层,每帧全屏重算 blur,子功能切换必卡。
                    coverArtLayer(art)
                        .drawingGroup()
                        .scaleEffect(bgDrift ? 1.10 : 1.04)
                        .offset(x: bgDrift ? 14 : -14,
                                y: bgDrift ? -8 : 8)
                        .transition(.opacity)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .transition(.opacity)
            .onAppear {
                // 环境光缓慢漂移(苹果音乐式呼吸),减弱动态时静止;
                // 每次进内页从头漂,避免停在上次的偏移上不动
                if !reduceMotion {
                    bgDrift = false
                    DispatchQueue.main.async {
                        withAnimation(.easeInOut(duration: 16)
                            .repeatForever(autoreverses: true)) {
                            bgDrift = true
                        }
                    }
                }
            }
        }
    }

    private func coverArtLayer(_ art: DawnCoverArt) -> some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let dark = theme.isDark
            let lum = art.averageLuminance
            // 可读性纱幕:封面与当前墨色越冲,主题底纱越厚
            let veilBoost = dark ? (lum > 0.75 ? 0.22 : 0)
                                 : (lum < 0.35 ? 0.20 : lum > 0.8 ? 0.10 : 0)
            ZStack {
                // 1 基底:提取色渐变,尾端落回主题底
                LinearGradient(
                    colors: [art.primary.color, art.secondary.color, bg],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
                // 2 主色场:降采样封面放大,柔和无细节,缓慢漂移
                Image(uiImage: art.image)
                    .resizable().scaledToFill()
                    .frame(width: w, height: h)
                    .scaleEffect(1.38)
                    .blur(radius: 26, opaque: true)
                    .saturation(1.32).contrast(1.06)
                    .opacity(dark ? 0.92 : 0.88)
                // 3 副色场:错位叠加 softLight,出光影层次
                Image(uiImage: art.image)
                    .resizable().scaledToFill()
                    .frame(width: w, height: h)
                    .scaleEffect(1.65)
                    .offset(x: w * 0.16, y: h * 0.18)
                    .blur(radius: 44, opaque: true)
                    .saturation(1.55)
                    .opacity(0.38)
                    .blendMode(.softLight)
                // 4 主/副色光晕:对角两团环境光
                Circle()
                    .fill(RadialGradient(
                        colors: [art.primary.color.opacity(0.55), .clear],
                        center: .center, startRadius: 0, endRadius: 230))
                    .frame(width: 460, height: 460)
                    .offset(x: -w * 0.34, y: -h * 0.36)
                    .blur(radius: 36)
                    .blendMode(dark ? .screen : .overlay)
                Circle()
                    .fill(RadialGradient(
                        colors: [art.secondary.color.opacity(0.5), .clear],
                        center: .center, startRadius: 0, endRadius: 210))
                    .frame(width: 420, height: 420)
                    .offset(x: w * 0.36, y: h * 0.38)
                    .blur(radius: 36)
                    .blendMode(dark ? .screen : .overlay)
                // 5 主题融合:顶部主题光,底部落回主题底
                LinearGradient(
                    colors: [green.opacity(0.12), .clear, bg.opacity(0.38)],
                    startPoint: .top, endPoint: .bottom)
                // 6 可读性纱幕:上下厚中间薄,标题与底部控件最稳
                LinearGradient(stops: [
                    .init(color: bg.opacity((dark ? 0.40 : 0.44) + veilBoost),
                          location: 0),
                    .init(color: bg.opacity((dark ? 0.26 : 0.30) + veilBoost),
                          location: 0.45),
                    .init(color: bg.opacity((dark ? 0.62 : 0.64) + veilBoost),
                          location: 1),
                ], startPoint: .top, endPoint: .bottom)
                // 7 噪点颗粒:消除渐变色带,出高级感
                Image(uiImage: DawnCoverArt.grainTile)
                    .resizable(resizingMode: .tile)
                    .opacity(0.055)
                    .blendMode(.overlay)
                // 8 暗角:视线收回中央封面
                RadialGradient(
                    colors: [.clear, Color.black.opacity(dark ? 0.30 : 0.16)],
                    center: .center, startRadius: min(w, h) * 0.42,
                    endRadius: max(w, h) * 0.78)
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }

    // MARK: 播放器内页

    // 一屏适配(build429 选定版式):大封面吃剩余高度,标题左对齐+
    // ···、歌词、细进度、音量、上一首/暂停/下一首、底部三圆钮,
    // 全部一屏不滚动;选项/封面样式是悬浮玻璃层,不顶布局。
    private struct PlayerMetrics {
        var s: CGFloat      // 全局缩放(小屏压缩字号/间距/控件)
        var cover: CGFloat  // 封面边长(剩余高度,上限屏宽-56)
        var gap: CGFloat    // 区块间距(富余时撑开,不足时收紧)
    }
    private func playerMetrics(height h: CGFloat, width w: CGFloat)
        -> PlayerMetrics {
        let s = min(1, max(0.72, h / 810))
        // 非封面区块:标题 56 + 歌词 82(关掉为 0,封面补位) +
        // 细进度 42 + 音量 28 + 控制 80 + 底部圆钮 52 + 上下留白 16
        let fixed = (56 + (showLyrics ? (expandedLyrics ? 320 : 82) : 0) + 42 + 28 + 80 + 52 + 16) * s
        var gap = 10 * s
        var cover = max(expandedLyrics ? 96 : 132, min(w - 56, h - fixed - 7 * gap))
        let total = fixed + 7 * gap + cover
        if total > h {
            gap = max(3, gap - (total - h) / 7)
            cover = max(expandedLyrics ? 84 : 112, cover - max(0, (fixed + 7 * gap + cover) - h))
        }
        return PlayerMetrics(s: s, cover: cover, gap: gap)
    }

    private var playerPage: some View {
        GeometryReader { geo in
            let m = playerMetrics(height: geo.size.height, width: geo.size.width)
            ZStack {
                VStack(spacing: m.gap) {
                    // 大封面:点开选 6 种样式;封面上无文字,
                    // 固定占位不挡标题与歌词
                    Button {
                        withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                                   : DawnMotion.spring) {
                            showCoverPicker = true
                        }
                    } label: {
                        styledCover(url: player.currentTrack?.album.picUrl,
                                    size: m.cover, style: coverStyle,
                                    angle: vinylAngle)
                    }
                    .buttonStyle(DawnPressStyle())
                    .accessibilityLabel("封面样式 \(coverStyle.label),点按更换")

                    titleRow(m)

                    if player.currentTrack == nil {
                        emptyState(m)
                    } else {
                        if showLyrics { lyricsView(m) }
                        progressView(m)
                        volumeView(m)
                        controlsView(m)
                    }
                    Spacer(minLength: 0)
                    bottomRow(m)
                }
                .padding(.top, 6 * m.s)
                .padding(.bottom, 10 * m.s)
                .frame(width: geo.size.width, height: geo.size.height,
                       alignment: .top)

                if showOptions { optionsPanel(m, height: geo.size.height) }
                if showCoverPicker { coverStylePicker(m, height: geo.size.height) }
            }
            .animation(reduceMotion ? .easeOut(duration: 0.15)
                                    : DawnMotion.spring, value: showOptions)
            .animation(reduceMotion ? .easeOut(duration: 0.15)
                                    : DawnMotion.spring, value: showCoverPicker)
            .animation(reduceMotion ? .easeOut(duration: 0.15)
                                    : DawnMotion.tide, value: showLyrics)
            .animation(reduceMotion ? .easeOut(duration: 0.2)
                                    : DawnMotion.spring, value: expandedLyrics)
        }
    }

    // 标题左对齐 + 右侧 ···(展开液态玻璃播放选项)
    private func titleRow(_ m: PlayerMetrics) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4 * m.s) {
                Text(player.currentTrack?.name ?? "还没有播放的歌曲")
                    .font(.system(size: 24 * m.s, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.62)
                    .truncationMode(.tail)
                Text(subtitleLine)
                    .font(.system(size: 15 * m.s)).foregroundStyle(sub)
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 8)
            Button {
                withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                           : DawnMotion.spring) {
                    showOptions = true
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17 * m.s, weight: .bold))
                    .foregroundStyle(green)
                    .frame(width: 42 * m.s, height: 42 * m.s)
                    .background(chipBg, in: Circle())
            }
            .buttonStyle(DawnPressStyle())
            .dawnHit44()
            .accessibilityLabel("播放选项")
        }
        .padding(.horizontal, 28)
    }

    private var subtitleLine: String {
        guard let t = player.currentTrack else { return "登录平台后选一首开始听" }
        let album = t.album.name.isEmpty ? "" : " · \(t.album.name)"
        return "\(t.artistNames.isEmpty ? "未知歌手" : t.artistNames)\(album)"
    }

    private func emptyState(_ m: PlayerMetrics) -> some View {
        VStack(spacing: 12 * m.s) {
            Text("队列是空的。点标题旁 ··· 登录音乐平台,或打开 Coda 曲库选歌,播放后顶部胶囊和这里会同步。")
                .font(.system(size: 15 * m.s)).foregroundStyle(sub)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Button { showCodaLibrary = true } label: {
                Text("打开 Coda 曲库选歌")
                    .font(.system(size: 16 * m.s, weight: .bold)).foregroundStyle(accentInk)
                    .frame(maxWidth: .infinity).padding(.vertical, 13 * m.s)
                    .background(green, in: Capsule())
            }
            .buttonStyle(DawnPressStyle())
            .padding(.horizontal, 28)
        }
    }

    // 平台账号身份:当前平台取实时 profile,其余平台取已保存账号;
    // 登录过就有真实头像+昵称,没登录/无头像回默认图标。
    private func platformIdentity(_ raw: String)
        -> (nickname: String?, avatar: String?) {
        if raw == account.provider.rawValue, account.isLoggedIn {
            return (account.profile?.nickname,
                    account.profile?.avatarUrl.flatMap { $0.isEmpty ? nil : $0 })
        }
        // 同平台多个账号时优先当前账号,其次最近保存的一个
        let owned = savedAccounts.accounts.filter { $0.provider.rawValue == raw }
        let item = owned.first { $0.id == savedAccounts.currentID } ?? owned.last
        guard let item else { return (nil, nil) }
        return (item.nickname.isEmpty ? nil : item.nickname,
                item.avatarURL.flatMap { $0.isEmpty ? nil : $0 })
    }

    // 平台头像(DawnUI):真实头像圆形裁切+主题描边,加载中/失败/
    // 未登录显示默认音符图标;尺寸与原图标一致,不撑高一屏布局。
    private func platformAvatar(_ raw: String, size: CGFloat,
                                onAccent: Bool = false) -> some View {
        let avatar = platformIdentity(raw).avatar
        return Group {
            if let avatar {
                CachedAsyncImage(url: avatar.resizedImageURL(128)
                                     ?? URL(string: avatar)) {
                    defaultPlatformIcon(size: size, onAccent: onAccent)
                }
            } else {
                defaultPlatformIcon(size: size, onAccent: onAccent)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(onAccent ? Color.white.opacity(0.85)
                                           : green.opacity(0.35),
                                 lineWidth: 1))
    }

    private func defaultPlatformIcon(size: CGFloat,
                                     onAccent: Bool) -> some View {
        Image(systemName: "music.note")
            .font(.system(size: size * 0.5, weight: .bold))
            .foregroundStyle(onAccent ? green : .white)
            .frame(width: size, height: size)
            .background(onAccent ? Color.white.opacity(0.92) : green,
                        in: Circle())
    }

    // 平台(··· 播放选项内):一行当前平台,点开才展开切换+扫码登录
    private func platformOptions(_ m: PlayerMetrics) -> some View {
        let selectedName = Self.platforms.first { $0.raw == selectedProvider }?.name
            ?? account.provider.name
        let identity = platformIdentity(selectedProvider)
        let loggedIn = identity.nickname != nil || identity.avatar != nil
            || (selectedProvider == account.provider.rawValue
                && account.isLoggedIn)
        return VStack(spacing: 10 * m.s) {
            Button {
                withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                           : DawnMotion.spring) {
                    loginExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    platformAvatar(selectedProvider, size: 26 * m.s)
                    Text("平台 · \(selectedName)")
                        .font(.system(size: 15 * m.s, weight: .semibold))
                        .foregroundStyle(ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer()
                    Text(loggedIn ? (identity.nickname ?? "已登录") : "未登录")
                        .font(.system(size: 14 * m.s)).foregroundStyle(sub).lineLimit(1)
                    Image(systemName: loginExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 13 * m.s, weight: .bold)).foregroundStyle(sub)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DawnPressStyle())

            if loginExpanded {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)],
                          spacing: 10) {
                    ForEach(Self.platforms, id: \.raw) { p in
                        Button {
                            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) {
                                selectedProvider = p.raw
                            }
                        } label: {
                            HStack(spacing: 6) {
                                platformAvatar(p.raw, size: 22 * m.s,
                                               onAccent: selectedProvider == p.raw)
                                Text(p.name)
                                    .font(.system(size: 15 * m.s,
                                                  weight: selectedProvider == p.raw ? .bold : .medium))
                                    .foregroundStyle(ink)
                                    .lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 7 * m.s)
                            .background(selectedProvider == p.raw
                                        ? green : green.opacity(0.13),
                                        in: Capsule())
                        }
                        .buttonStyle(DawnPressStyle())
                        .dawnHit44()
                    }
                }
                Button {
                    // 选中平台与当前平台不一致时先真正切换再开登录页,
                    // 否则 loginSheet 登的还是旧平台,按钮文案对不上。
                    // 切换顺序与 Coda 账号管理一致:activate + changeProvider。
                    if selectedProvider == account.provider.rawValue {
                        showOptions = false
                        showLogin = true
                    } else if let target = MusicProvider(rawValue: selectedProvider) {
                        Task {
                            MusicProviderContext.shared.activate(target)
                            await account.changeProvider(target)
                            // 切换期间用户又选了别的平台就不弹登录页,
                            // 免得登的平台和按钮文案对不上。
                            if selectedProvider == target.rawValue {
                                    showOptions = false
                                    showLogin = true
                                }
                        }
                    }
                } label: {
                    Text(loggedIn ? "切换账号 / 重新登录\(selectedName)"
                                  : "扫码登录\(selectedName)")
                        .font(.system(size: 16 * m.s, weight: .bold)).foregroundStyle(accentInk)
                        .frame(maxWidth: .infinity).padding(.vertical, 13 * m.s)
                        .background(green, in: Capsule())
                }
                .buttonStyle(DawnPressStyle())
                Text("在 Coda 的登录页里扫码,凭证只存本机。")
                    .font(.system(size: 12 * m.s)).foregroundStyle(sub)
            }
        }
        .padding(14 * m.s)
        .background(green.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // 歌词:默认三行;点按展开完整歌词(封面同步缩小),再点收回。
    // 展开时整首歌词可滚动,当前行高亮并自动滚到中间。
    private func lyricsView(_ m: PlayerMetrics) -> some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let lines = player.lyrics?.lines ?? []
            let idx = player.lyrics?.activeIndex(at: player.progress) ?? 0
            Group {
                if lines.isEmpty {
                    Text(player.lyricsLoadFailed ? "这首歌暂时没有歌词" : "歌词加载中…")
                        .font(.system(size: 16 * m.s)).foregroundStyle(sub)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if expandedLyrics {
                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            // Lazy:展开只建可见行,旧版整首歌词
                            // 一次全建+每 0.5s Timeline 全量重排
                            LazyVStack(alignment: .leading, spacing: 14 * m.s) {
                                ForEach(lines.indices, id: \.self) { i in
                                    Text(lines[i].text.isEmpty ? "♪" : lines[i].text)
                                        .font(.system(size: i == idx ? 20 * m.s : 16 * m.s,
                                                      weight: i == idx ? .bold : .regular))
                                        .foregroundStyle(i == idx ? ink : sub)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .id(i)
                                        // 只动画自己进出当前行的两行,
                                        // 不让整首歌词每行都跟 idx 动
                                        .animation(reduceMotion ? .easeOut(duration: 0.15)
                                                                : DawnMotion.spring,
                                                   value: i == idx)
                                }
                            }
                            .padding(.vertical, 12 * m.s)
                        }
                        .onAppear {
                            proxy.scrollTo(idx, anchor: .center)
                        }
                        .onChange(of: idx) { newIdx in
                            withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                                       : DawnMotion.spring) {
                                proxy.scrollTo(newIdx, anchor: .center)
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else {
                    VStack(alignment: .leading, spacing: 8 * m.s) {
                        ForEach(-1...1, id: \.self) { off in
                            let i = idx + off
                            if lines.indices.contains(i) {
                                Text(lines[i].text.isEmpty ? "♪" : lines[i].text)
                                    .font(.system(size: 16 * m.s,
                                                  weight: off == 0 ? .bold : .regular))
                                    .foregroundStyle(off == 0 ? ink : sub)
                                    .lineLimit(1).minimumScaleFactor(0.75)
                                    .truncationMode(.tail)
                            } else {
                                Text(" ").font(.system(size: 16 * m.s))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
                }
            }
            .frame(height: (expandedLyrics ? 320 : 82) * m.s, alignment: .topLeading)
            .padding(.horizontal, 28)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(reduceMotion ? .easeOut(duration: 0.2)
                                           : DawnMotion.spring) {
                    expandedLyrics.toggle()
                }
            }
            .accessibilityLabel(expandedLyrics ? "收起完整歌词" : "展开完整歌词")
            .accessibilityAddTraits(.isButton)
        }
    }

    // 细进度:4pt 细轨+小圆钮,点按/拖动 seek,左已播右剩余
    private func progressView(_ m: PlayerMetrics) -> some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let dur = player.duration > 0 ? player.duration
                : (player.currentTrack?.duration ?? 0)
            let frac = scrubFrac ?? (dur > 0 ? min(1, max(0, player.progress / dur)) : 0)
            VStack(spacing: 4 * m.s) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(sub.opacity(0.28))
                            .frame(height: 4)
                        Capsule().fill(green)
                            .frame(width: max(4, geo.size.width * frac),
                                   height: 4)
                        Circle().fill(.white)
                            .overlay(Circle().stroke(green, lineWidth: 1.5))
                            .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
                            .frame(width: 13, height: 13)
                            .offset(x: min(max(0, geo.size.width * frac - 6.5),
                                           max(0, geo.size.width - 13)))
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            // 拖动中只更新本地进度;seek 每 tick 都落盘/
                            // 重置歌词/驱动引擎,松手时 seek 一次即可。
                            guard dur > 0 else { return }
                            scrubFrac = min(1, max(0, v.location.x / geo.size.width))
                        }
                        .onEnded { _ in
                            if let f = scrubFrac, dur > 0 { player.seek(to: f * dur) }
                            scrubFrac = nil
                        })
                }
                .frame(height: 22 * m.s)
                HStack {
                    Text(fmt(dur > 0 ? frac * dur : player.progress))
                    Spacer()
                    Text("-" + fmt(max(0, dur - frac * dur)))
                }
                .font(.system(size: 12 * m.s)).foregroundStyle(sub)
            }
            .padding(.horizontal, 28)
        }
    }

    // 音量:系统音量滑杆,主题色 tint,小/大喇叭夹两侧
    private func volumeView(_ m: PlayerMetrics) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "speaker.fill")
                .font(.system(size: 12 * m.s)).foregroundStyle(sub)
            DawnVolumeView(tint: UIColor(green))
                .frame(maxWidth: .infinity)
                .frame(height: 28 * m.s)
            Image(systemName: "speaker.wave.3.fill")
                .font(.system(size: 14 * m.s)).foregroundStyle(sub)
        }
        .padding(.horizontal, 28)
        .accessibilityLabel("音量")
    }

    // 上一首 / 暂停 / 下一首
    private func controlsView(_ m: PlayerMetrics) -> some View {
        HStack(spacing: 40 * m.s) {
            Button { player.previous() } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 26 * m.s)).foregroundStyle(green)
                    .frame(width: 60 * m.s, height: 60 * m.s)
                    .background(chipBg, in: Circle())
            }
            .accessibilityLabel("上一首")
            Button { player.togglePlayPause() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 33 * m.s)).foregroundStyle(.white)
                    .frame(width: 80 * m.s, height: 80 * m.s)
                    .background(green, in: Circle())
                    .shadow(color: green.opacity(0.4), radius: 14, y: 6)
            }
            .accessibilityLabel(player.isPlaying ? "暂停" : "播放")
            Button { player.next() } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 26 * m.s)).foregroundStyle(green)
                    .frame(width: 60 * m.s, height: 60 * m.s)
                    .background(chipBg, in: Circle())
            }
            .accessibilityLabel("下一首")
        }
        .buttonStyle(DawnPressStyle())
    }

    // 底部仅三圆钮:歌词显隐 / AirPlay / 播放列表
    private func bottomRow(_ m: PlayerMetrics) -> some View {
        HStack(spacing: 52 * m.s) {
            Button {
                withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                           : DawnMotion.tide) {
                    showLyrics.toggle()
                    if !showLyrics { expandedLyrics = false }
                }
            } label: {
                Image(systemName: "text.quote")
                    .font(.system(size: 19 * m.s, weight: .semibold))
                    .foregroundStyle(showLyrics ? .white : green)
                    .frame(width: 52 * m.s, height: 52 * m.s)
                    .background(showLyrics ? green : chipBg, in: Circle())
                    .shadow(color: showLyrics ? green.opacity(0.35) : .clear,
                            radius: 9, y: 4)
            }
            .buttonStyle(DawnPressStyle())
            .accessibilityLabel(showLyrics ? "隐藏歌词" : "显示歌词")
            .accessibilityAddTraits(showLyrics ? .isSelected : [])

            ZStack {
                Circle().fill(chipBg)
                    .frame(width: 52 * m.s, height: 52 * m.s)
                DawnAirPlayView(tint: UIColor(green))
                    .frame(width: 30 * m.s, height: 30 * m.s)
            }
            .accessibilityLabel("AirPlay")

            Button {
                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) {
                    listTab = .queue
                    page = .playlist
                }
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 19 * m.s, weight: .semibold))
                    .foregroundStyle(green)
                    .frame(width: 52 * m.s, height: 52 * m.s)
                    .background(chipBg, in: Circle())
            }
            .buttonStyle(DawnPressStyle())
            .accessibilityLabel("播放列表")
        }
    }

    // 播放模式(DawnUI 胶囊行):顺序/列表循环/单曲循环/随机 + 交叉淡化。
    // 逻辑全走 Coda PlayerService 的 repeatMode/shuffleEnabled 与
    // SettingsManager.automixEnabled(AutoMix 上一首渐出下一首渐入),
    // 状态持久化由 Coda 自己负责,重启不丢。
    private enum PlayMode: String, CaseIterable {
        case sequential = "顺序", repeatAll = "列表循环"
        case repeatOne = "单曲循环", shuffle = "随机"
        var icon: String {
            switch self {
            case .sequential: return "arrow.right"
            case .repeatAll: return "repeat"
            case .repeatOne: return "repeat.1"
            case .shuffle: return "shuffle"
            }
        }
    }

    private var currentMode: PlayMode {
        if player.shuffleEnabled { return .shuffle }
        switch player.repeatMode {
        case .off: return .sequential
        case .all: return .repeatAll
        case .one: return .repeatOne
        }
    }

    private func applyMode(_ mode: PlayMode) {
        // 先关随机再设循环,避免 toggleShuffle 的队列重排与 repeat 互相打架。
        if mode != .shuffle, player.shuffleEnabled { player.toggleShuffle() }
        switch mode {
        case .sequential: player.repeatMode = .off
        case .repeatAll: player.repeatMode = .all
        case .repeatOne: player.repeatMode = .one
        case .shuffle:
            player.repeatMode = .all
            if !player.shuffleEnabled { player.toggleShuffle() }
        }
    }

    // ··· 液态玻璃播放选项(build429):播放顺序/淡入淡出/封面背景/
    // 专辑/播放列表/平台/接下来全收进来,底部不再常显。点遮罩或
    // 关闭钮收起;逻辑仍走 PlayMode/applyMode、settings.automixEnabled
    // (淡入淡出)、coverBackground 与原专辑/列表页。
    private func optionsPanel(_ m: PlayerMetrics, height: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            // build431 无黑底遮罩:透明点按收起层,背景原样透出
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                               : DawnMotion.spring) {
                        showOptions = false
                    }
                }
            VStack(spacing: 0) {
                HStack {
                    Text("播放选项")
                        .font(.system(size: 17 * m.s, weight: .bold))
                    Spacer()
                    Button {
                        withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                                   : DawnMotion.spring) {
                            showOptions = false
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13 * m.s, weight: .bold))
                            .foregroundStyle(green)
                            .frame(width: 32 * m.s, height: 32 * m.s)
                            .background(chipBg, in: Circle())
                    }
                    .buttonStyle(DawnPressStyle())
                    .dawnHit44()
                    .accessibilityLabel("关闭播放选项")
                }
                .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 6)

                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 14 * m.s) {
                        // 播放顺序
                        VStack(alignment: .leading, spacing: 8 * m.s) {
                            optionSectionTitle("播放顺序", m)
                            HStack(spacing: 8 * m.s) {
                                ForEach(PlayMode.allCases, id: \.self) { mode in
                                    let on = currentMode == mode
                                    Button {
                                        withAnimation(reduceMotion
                                                      ? .easeOut(duration: 0.15)
                                                      : DawnMotion.spring) {
                                            applyMode(mode)
                                        }
                                    } label: {
                                        VStack(spacing: 5 * m.s) {
                                            Image(systemName: mode.icon)
                                                .font(.system(size: 16 * m.s,
                                                              weight: .bold))
                                                .foregroundStyle(on ? .white : green)
                                            Text(mode.rawValue)
                                                .font(.system(size: 12 * m.s,
                                                              weight: on ? .bold : .medium))
                                                .foregroundStyle(on ? accentInk : ink)
                                                .lineLimit(1).minimumScaleFactor(0.75)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10 * m.s)
                                        .background(on ? green : green.opacity(0.12),
                                                    in: RoundedRectangle(cornerRadius: 16,
                                                                         style: .continuous))
                                    }
                                    .buttonStyle(DawnPressStyle())
                                    .accessibilityLabel("播放顺序 \(mode.rawValue)")
                                    .accessibilityAddTraits(on ? .isSelected : [])
                                }
                            }
                        }

                        // 淡入淡出 / 封面背景
                        VStack(spacing: 8 * m.s) {
                            optionToggleRow(icon: "waveform.path",
                                            title: "淡入淡出",
                                            sub: "上一首渐出 · 下一首渐入",
                                            on: settings.automixEnabled, m) {
                                settings.automixEnabled.toggle()
                            }
                            optionToggleRow(icon: "photo.on.rectangle.angled",
                                            title: "封面背景",
                                            sub: "封面渲染整屏",
                                            on: coverBackground, m) {
                                coverBackground.toggle()
                            }
                            optionToggleRow(icon: "speaker.wave.2",
                                            title: "不被其他应用打断",
                                            sub: "开启后与其他应用同时出声",
                                            on: musicMix, m) {
                                musicMix.toggle()
                            }
                            optionToggleRow(icon: "paintpalette",
                                            title: "主题跟随应用",
                                            sub: "开:全部跟随应用 · 关:文字控件固定黑",
                                            on: themeFollowApp, m) {
                                themeFollowApp.toggle()
                            }
                        }

                        // 专辑 / 播放列表
                        VStack(spacing: 8 * m.s) {
                            optionEntryRow(icon: "square.stack", title: "专辑",
                                           sub: player.currentTrack?.album.name ?? "",
                                           m) {
                                albumOverrideID = nil
                                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) {
                                    showOptions = false
                                    page = .album
                                }
                            }
                            optionEntryRow(icon: "list.bullet", title: "播放列表",
                                           sub: player.activeQueue.isEmpty
                                               ? "队列是空的"
                                               : "共 \(player.activeQueue.count) 首",
                                           m) {
                                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) {
                                    showOptions = false
                                    listTab = .queue
                                    page = .playlist
                                }
                            }
                        }

                        // 平台
                        VStack(alignment: .leading, spacing: 8 * m.s) {
                            optionSectionTitle("平台", m)
                            platformOptions(m)
                        }

                        // 接下来
                        VStack(alignment: .leading, spacing: 8 * m.s) {
                            optionSectionTitle("接下来", m)
                            if nextUpTracks.isEmpty {
                                Text("队列里没有下一首")
                                    .font(.system(size: 14 * m.s))
                                    .foregroundStyle(sub)
                                    .padding(.vertical, 4)
                            } else {
                                ForEach(Array(nextUpTracks.enumerated()),
                                        id: \.offset) { _, t in
                                    Button {
                                        player.playTrack(t)
                                        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) {
                                            showOptions = false
                                        }
                                    } label: {
                                        HStack(spacing: 12) {
                                            coverImage(url: t.album.picUrl,
                                                       size: 44, shadow: false)
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(t.name)
                                                    .font(.system(size: 15 * m.s,
                                                                  weight: .medium))
                                                    .foregroundStyle(ink)
                                                    .lineLimit(1)
                                                Text(t.artistNames.isEmpty
                                                     ? "未知歌手" : t.artistNames)
                                                    .font(.system(size: 13 * m.s))
                                                    .foregroundStyle(sub)
                                                    .lineLimit(1)
                                            }
                                            Spacer()
                                            Text(fmt(t.duration))
                                                .font(.system(size: 13 * m.s))
                                                .foregroundStyle(sub)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(DawnPressStyle())
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8).padding(.bottom, 18)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: height * 0.88)
            .dawnLiquidGlass(cornerRadius: 28,
                             tint: bg.opacity(theme.isDark ? 0.38 : 0.45))
            .shadow(color: .black.opacity(0.12), radius: 24, y: 10)
            .padding(.horizontal, 14).padding(.bottom, 12)
        }
        .transition(reduceMotion ? .opacity
            : .move(edge: .bottom).combined(with: .opacity))
    }

    private func optionSectionTitle(_ title: String,
                                    _ m: PlayerMetrics) -> some View {
        Text(title)
            .font(.system(size: 13 * m.s, weight: .bold))
            .foregroundStyle(sub)
    }

    // 接下来:队列中当前曲之后最多 3 首;队尾且列表循环/随机时绕回队首
    private var nextUpTracks: [Track] {
        let queue = player.activeQueue
        guard let cur = player.currentTrack,
              let i = queue.firstIndex(where: { $0.id == cur.id })
        else { return Array(queue.prefix(3)) }
        var rest = Array(queue.dropFirst(i + 1))
        if rest.isEmpty, player.repeatMode == .all || player.shuffleEnabled {
            rest = queue.filter { $0.id != cur.id }
        }
        return Array(rest.prefix(3))
    }

    private func optionSwitch(on: Bool, _ m: PlayerMetrics) -> some View {
        ZStack(alignment: on ? .trailing : .leading) {
            Capsule()
                .fill(on ? green : sub.opacity(0.35))
                .frame(width: 46 * m.s, height: 27 * m.s)
            Circle()
                .fill(.white)
                .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                .frame(width: 23 * m.s, height: 23 * m.s)
                .padding(.horizontal, 2 * m.s)
        }
    }

    private func optionToggleRow(icon: String, title: String, sub: String,
                                 on: Bool, _ m: PlayerMetrics,
                                 action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                       : DawnMotion.spring) { action() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16 * m.s, weight: .semibold))
                    .foregroundStyle(green)
                    .frame(width: 24 * m.s)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15 * m.s, weight: .semibold))
                        .foregroundStyle(ink).lineLimit(1)
                    Text(sub)
                        .font(.system(size: 12 * m.s)).foregroundStyle(self.sub)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer()
                optionSwitch(on: on, m)
            }
            .padding(.horizontal, 14).padding(.vertical, 11 * m.s)
            .background(green.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(DawnPressStyle())
        .accessibilityLabel(title)
        .accessibilityValue(on ? "开" : "关")
    }

    private func optionEntryRow(icon: String, title: String, sub: String,
                                _ m: PlayerMetrics,
                                action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16 * m.s, weight: .semibold))
                    .foregroundStyle(green)
                    .frame(width: 24 * m.s)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15 * m.s, weight: .semibold))
                        .foregroundStyle(ink).lineLimit(1)
                    if !sub.isEmpty {
                        Text(sub)
                            .font(.system(size: 12 * m.s)).foregroundStyle(self.sub)
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13 * m.s, weight: .semibold))
                    .foregroundStyle(self.sub)
            }
            .padding(.horizontal, 14).padding(.vertical, 11 * m.s)
            .background(green.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(DawnPressStyle())
    }

    // 封面 6 样式(build429):颜色全部派生自主题色 green,封面上
    // 无文字;黑胶/粒子播放时转、暂停停(见 updateSpin+coverRotate
    // 开关),圆形同转、方形静止。主封面与选择器缩略图共用此渲染。
    @ViewBuilder
    private func styledCover(url: String?, size: CGFloat,
                             style: CoverStyle, angle: Double) -> some View {
        Group {
            switch style {
            case .lightVinyl:
                vinylCover(url: url, size: size, light: true, angle: angle)
            case .centeredVinyl:
                vinylCover(url: url, size: size, light: false, angle: angle)
            case .offsetVinyl:
                // 方封面左、黑胶从右侧露边转,整体不超出封面占位
                ZStack {
                    vinylDisc(size: size * 0.80, light: false)
                        .rotationEffect(.degrees(angle))
                        .offset(x: size * 0.10)
                    coverImage(url: url, size: size * 0.80)
                        .offset(x: -size * 0.10)
                }
            case .circle:
                coverImage(url: url, size: size, cornerRadius: size / 2)
                    .overlay(Circle().stroke(green.opacity(0.35), lineWidth: 1.5))
                    .rotationEffect(.degrees(angle))
            case .square:
                coverImage(url: url, size: size)
            case .particle:
                particleCover(url: url, size: size, angle: angle)
            }
        }
        .frame(width: size, height: size)
    }

    // 居中/浅蓝黑胶:整盘黑胶+中心圆形封面唱片标,一起旋转
    private func vinylCover(url: String?, size: CGFloat,
                            light: Bool, angle: Double) -> some View {
        ZStack {
            vinylDisc(size: size, light: light)
                .rotationEffect(.degrees(angle))
            coverImage(url: url, size: size * 0.46,
                       cornerRadius: size * 0.23, shadow: false)
                .overlay(Circle().stroke(light ? green.opacity(0.40)
                                               : Color.white.opacity(0.25),
                                         lineWidth: 1.5))
                .rotationEffect(.degrees(angle))
            Circle().fill(card)
                .overlay(Circle().stroke(green.opacity(0.45), lineWidth: 1))
                .frame(width: size * 0.065, height: size * 0.065)
        }
        .shadow(color: .black.opacity(0.20), radius: 16, y: 9)
    }

    // 黑胶盘面:浅蓝=主题色浅调盘+主题色纹路;深色=黑盘+白纹。
    // 盘缘一颗标记点,旋转一眼可见。
    private func vinylDisc(size: CGFloat, light: Bool) -> some View {
        ZStack {
            Circle()
                .fill(LinearGradient(
                    colors: light
                        ? [green.opacity(0.36), green.opacity(0.16),
                           card.opacity(0.92)]
                        : [Color(white: 0.24), Color(white: 0.05)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
            ForEach([0.93, 0.82, 0.71, 0.60] as [CGFloat], id: \.self) { f in
                Circle()
                    .stroke(light ? green.opacity(0.28)
                                  : Color.white.opacity(0.10),
                            lineWidth: 1)
                    .frame(width: size * f, height: size * f)
            }
            Circle()
                .stroke(light ? green.opacity(0.45) : Color.white.opacity(0.16),
                        lineWidth: 1.5)
            Circle()
                .fill(light ? green : Color.white.opacity(0.85))
                .frame(width: max(3, size * 0.04), height: max(3, size * 0.04))
                .offset(y: -size * 0.435)
        }
        .frame(width: size, height: size)
        // 盘面渐变+纹路环光栅化成单张纹理,旋转只转纹理不重绘
        .drawingGroup()
    }

    // 粒子圆盘:主题色粒子盘面缓转,中心圆形封面静止可读
    private func particleCover(url: String?, size: CGFloat,
                               angle: Double) -> some View {
        ZStack {
            Circle().fill(green.opacity(0.07))
            Circle().stroke(green.opacity(0.20), lineWidth: 1)
            ZStack {
                ForEach(0..<110, id: \.self) { i in
                    let pt = particle(i, size: size)
                    Circle()
                        .fill(i % 9 == 0 ? Color.white.opacity(0.75)
                                         : green.opacity(pt.opacity))
                        .frame(width: pt.d, height: pt.d)
                        .offset(x: pt.x, y: pt.y)
                }
            }
            .frame(width: size, height: size)
            // 110 颗粒子光栅化成单张纹理,旋转不逐颗合成
            .drawingGroup()
            .rotationEffect(.degrees(angle * 0.5))
            coverImage(url: url, size: size * 0.42,
                       cornerRadius: size * 0.21, shadow: false)
                .overlay(Circle().stroke(green.opacity(0.40), lineWidth: 1.5))
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.16), radius: 16, y: 9)
    }

    // 确定性粒子:同一下标永远同位置,重绘不跳
    private func particle(_ i: Int, size: CGFloat)
        -> (x: CGFloat, y: CGFloat, d: CGFloat, opacity: Double) {
        func hash01(_ seed: UInt64) -> Double {
            var h = seed &* 2654435761
            h ^= h >> 13; h &*= 0x5bd1e995; h ^= h >> 15
            return Double(h % 10000) / 10000
        }
        let radius = sqrt(hash01(UInt64(i * 3 + 1))) * Double(size) * 0.46
        let theta = hash01(UInt64(i * 3 + 2)) * 2 * Double.pi
        return (x: CGFloat(cos(theta) * radius),
                y: CGFloat(sin(theta) * radius),
                d: max(1.2, size * CGFloat(0.008 + 0.020 * hash01(UInt64(i * 3 + 3)))),
                opacity: 0.25 + 0.65 * hash01(UInt64(i * 3 + 4)))
    }

    // 点封面展开:液态玻璃样式选择(6 缩略图+旋转开关)
    private func coverStylePicker(_ m: PlayerMetrics,
                                  height: CGFloat) -> some View {
        ZStack {
            // build431 无黑底遮罩:透明点按收起层,背景原样透出
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                               : DawnMotion.spring) {
                        showCoverPicker = false
                    }
                }
            VStack(spacing: 14 * m.s) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("封面样式")
                            .font(.system(size: 17 * m.s, weight: .bold))
                        Text("颜色跟随主题色 · 点封面随时更换")
                            .font(.system(size: 12 * m.s)).foregroundStyle(sub)
                    }
                    Spacer()
                    Button {
                        withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                                   : DawnMotion.spring) {
                            showCoverPicker = false
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13 * m.s, weight: .bold))
                            .foregroundStyle(green)
                            .frame(width: 32 * m.s, height: 32 * m.s)
                            .background(chipBg, in: Circle())
                    }
                    .buttonStyle(DawnPressStyle())
                    .dawnHit44()
                    .accessibilityLabel("关闭封面样式")
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                    GridItem(.flexible())],
                          spacing: 14 * m.s) {
                    ForEach(CoverStyle.allCases, id: \.self) { style in
                        let on = coverStyle == style
                        Button {
                            withAnimation(reduceMotion
                                          ? .easeOut(duration: 0.15)
                                          : DawnMotion.spring) {
                                coverStyleRaw = style.rawValue
                            }
                        } label: {
                            VStack(spacing: 7 * m.s) {
                                styledCover(
                                    url: player.currentTrack?.album.picUrl,
                                    size: 80 * m.s, style: style, angle: 0)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18,
                                                         style: .continuous)
                                            .stroke(on ? green : .clear,
                                                    lineWidth: 2.5)
                                            .padding(-5))
                                    .overlay(alignment: .topTrailing) {
                                        if on {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 19 * m.s))
                                                .foregroundStyle(.white, green)
                                                .offset(x: 7, y: -7)
                                        }
                                    }
                                Text(style.label)
                                    .font(.system(size: 13 * m.s,
                                                  weight: on ? .bold : .medium))
                                    .foregroundStyle(ink)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(DawnPressStyle())
                        .accessibilityLabel("封面样式 \(style.label)")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }

                optionToggleRow(icon: "arrow.triangle.2.circlepath",
                                title: "封面旋转",
                                sub: "播放时旋转 · 暂停自动停",
                                on: coverRotate, m) {
                    coverRotate.toggle()
                }

                Button {
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                               : DawnMotion.spring) {
                        showCoverPicker = false
                    }
                } label: {
                    Text("完成")
                        .font(.system(size: 16 * m.s, weight: .bold))
                        .foregroundStyle(accentInk)
                        .frame(maxWidth: .infinity).padding(.vertical, 12 * m.s)
                        .background(green, in: Capsule())
                }
                .buttonStyle(DawnPressStyle())
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .frame(maxHeight: height * 0.92)
            .dawnLiquidGlass(cornerRadius: 28,
                             tint: bg.opacity(theme.isDark ? 0.38 : 0.45))
            .shadow(color: .black.opacity(0.12), radius: 24, y: 10)
            .padding(.horizontal, 20)
        }
        .transition(reduceMotion ? .opacity
            : .scale(scale: 0.94).combined(with: .opacity))
    }

    private func coverImage(url: String?, size: CGFloat,
                            cornerRadius: CGFloat? = nil,
                            shadow: Bool = true) -> some View {
        Group {
            if let url, !url.isEmpty, size >= 200 {
                // 大封面:512 档失败依次降档兜底,不落占位。
                DawnFallbackCoverView(pic: url) {
                    coverPlaceholder(size: size)
                }
            } else if let url, !url.isEmpty {
                // 不用 AsyncImage 下原图:按显示尺寸取 CDN 缩略图
                // 并吸附到固定档(列表 128),走 Coda ImageCache
                // 内存+磁盘缓存,重开/切回同曲不闪占位。
                CachedAsyncImage(
                    url: url.resizedImageURL(size >= 100 ? 256 : 128)
                        ?? URL(string: url)
                ) { coverPlaceholder(size: size) }
            } else {
                coverPlaceholder(size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius ?? size * 0.09,
                                    style: .continuous))
        .shadow(color: shadow ? .black.opacity(0.22) : .clear,
                radius: 18, y: 10)
    }

    private func coverPlaceholder(size: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: [green.opacity(0.55), green],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(card.opacity(0.9))
                .frame(width: size * 0.26, height: size * 0.26)
                .offset(x: size * 0.22, y: -size * 0.22)
            Image(systemName: "music.note")
                .font(.system(size: size * 0.22)).foregroundStyle(.white.opacity(0.85))
        }
    }

    // MARK: 专辑页

    @State private var albumResp: AlbumDetailResponse? = nil
    @State private var albumLoading = false
    @State private var albumSaved: Bool? = nil

    private var albumID: Int { albumOverrideID ?? player.currentTrack?.album.id ?? 0 }

    private var albumPage: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                coverImage(url: albumResp?.album.picUrl
                           ?? player.currentTrack?.album.picUrl, size: 96)
                VStack(alignment: .leading, spacing: 5) {
                    Text(albumResp?.album.name
                         ?? player.currentTrack?.album.name ?? "专辑")
                        .font(.system(size: 21, weight: .bold))
                        .lineLimit(2).minimumScaleFactor(0.75)
                    Text(albumMetaLine)
                        .font(.system(size: 14)).foregroundStyle(sub)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    HStack(spacing: 9) {
                        Button {
                            if let songs = albumResp?.songs, !songs.isEmpty {
                                player.play(tracks: songs, source: .album(albumID),
                                            context: .album(id: albumID,
                                                             name: albumResp?.album.name ?? ""))
                                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) { page = .player }
                            }
                        } label: {
                            Label("播放全部", systemImage: "play.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(accentInk)
                                .lineLimit(1).minimumScaleFactor(0.8)
                                .padding(.horizontal, 13).padding(.vertical, 9)
                                .background(green, in: Capsule())
                        }
                        .dawnHit44()
                        .disabled(albumResp?.songs.isEmpty ?? true)
                        Button {
                            let id = albumID
                            Task {
                                let target = !(albumSaved ?? false)
                                // 失败不假装已收藏,保持原状态让用户能重试;
                                // 请求期间切了专辑,结果不能写到新专辑上。
                                if (try? await MusicLibrary.subscribeAlbum(id: id,
                                                                           subscribe: target)) != nil,
                                   albumID == id {
                                    albumSaved = target
                                }
                            }
                        } label: {
                            Label(albumSaved == true ? "已收藏" : "收藏专辑",
                                  systemImage: albumSaved == true ? "heart.fill" : "plus")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(ink)
                                .lineLimit(1).minimumScaleFactor(0.8)
                                .padding(.horizontal, 11).padding(.vertical, 9)
                                .background(chipBg, in: Capsule())
                        }
                        .dawnHit44()
                        .disabled(albumID == 0)
                    }
                    .buttonStyle(DawnPressStyle())
                    .padding(.top, 3)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18).padding(.top, 8)

            if albumLoading {
                Spacer()
                ProgressView()
                Spacer()
            } else if let songs = albumResp?.songs, !songs.isEmpty {
                ScrollView(showsIndicators: false) {
                    // Lazy:切进专辑页只建可见行,不一次建整张专辑
                    LazyVStack(spacing: 2) {
                        ForEach(Array(songs.enumerated()), id: \.offset) { i, t in
                            trackRow(index: i + 1, track: t) {
                                player.play(tracks: songs, source: .album(albumID),
                                            startAt: t,
                                            context: .album(id: albumID,
                                                             name: albumResp?.album.name ?? ""))
                                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) { page = .player }
                            }
                        }
                    }
                    .padding(.horizontal, 18).padding(.bottom, 16)
                }
            } else {
                Spacer()
                Text(albumID == 0 ? "当前歌曲没有专辑信息"
                                  : "专辑曲目加载失败,登录平台后再试")
                    .font(.system(size: 15)).foregroundStyle(sub)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: albumID) {
            let id = albumID
            albumResp = nil; albumSaved = nil
            guard id != 0 else { albumLoading = false; return }
            albumLoading = true
            let resp = try? await MusicLibrary.album(id: id)
            // 切歌/换专辑后旧任务返回不能覆盖新专辑的数据。
            guard !Task.isCancelled, albumID == id else { return }
            albumResp = resp
            let saved = (try? await MusicLibrary.albumDynamic(id: id))?.isSub
            guard !Task.isCancelled, albumID == id else { return }
            albumSaved = saved
            albumLoading = false
        }
    }

    private var albumMetaLine: String {
        var parts: [String] = []
        if let a = albumResp?.album {
            if let name = a.artist?.name, !name.isEmpty { parts.append(name) }
            if a.publishTime > 0 {
                let year = Calendar.current.component(
                    .year, from: Date(timeIntervalSince1970: TimeInterval(a.publishTime) / 1000))
                parts.append("\(year)")
            }
            let count = albumResp?.songs.count ?? a.size
            if count > 0 { parts.append("\(count) 首") }
        } else if let t = player.currentTrack {
            if !t.artistNames.isEmpty { parts.append(t.artistNames) }
        }
        return parts.isEmpty ? " " : parts.joined(separator: " · ")
    }

    // MARK: 播放列表

    private enum ListTab { case queue, playlists, favorites }
    @State private var listTab: ListTab = .queue
    @State private var openedPlaylist: (summary: PlaylistSummary, tracks: [Track])? = nil
    @State private var listLoading = false
    @State private var playlistGeneration = 0
    // 个人歌单加载态:失败原因必须明示,不能装成「还没有歌单」。
    @State private var libraryLoading = false
    @State private var playlistDetailError: String? = nil

    private var playlistPage: some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                listTabButton("播放队列", .queue)
                listTabButton("我的歌单", .playlists)
                listTabButton("收藏", .favorites)
            }
            .padding(4)
            .background(green.opacity(0.12), in: Capsule())
            .padding(.horizontal, 28)

            ScrollView(showsIndicators: false) {
                // Lazy:队列/歌单/收藏切换只建可见行,旧版整列
                // 一次全建(每行封面图任务+阴影),切 tab 必卡
                LazyVStack(spacing: 2) {
                    switch listTab {
                    case .queue: queueList
                    case .playlists: playlistsList
                    case .favorites: favoritesList
                    }
                }
                .padding(.horizontal, 18).padding(.bottom, 16)
            }

            if player.currentTrack != nil {
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    let dur = player.duration > 0 ? player.duration
                        : (player.currentTrack?.duration ?? 0)
                    VStack(spacing: 6) {
                        HStack(spacing: 10) {
                            Button { player.togglePlayPause() } label: {
                                Image(systemName: player.isPlaying
                                      ? "pause.fill" : "play.fill")
                                    .foregroundStyle(.white)
                                    .frame(width: 38, height: 38)
                                    .background(green, in: Circle())
                            }
                            .dawnHit44()
                            .accessibilityLabel(player.isPlaying ? "暂停" : "播放")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(player.currentTrack?.name ?? "")
                                    .font(.system(size: 15, weight: .semibold))
                                    .lineLimit(1)
                                Text(player.currentTrack?.artistNames ?? "")
                                    .font(.system(size: 13)).foregroundStyle(sub)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text("\(fmt(player.progress)) / \(fmt(dur))")
                                .font(.system(size: 13)).foregroundStyle(sub)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(sub.opacity(0.25))
                                Capsule().fill(green)
                                    .frame(width: geo.size.width
                                           * (dur > 0 ? min(1, player.progress / dur) : 0))
                            }
                        }
                        .frame(height: 5)
                    }
                    .padding(.horizontal, 22).padding(.vertical, 12)
                    .background(card.opacity(0.85),
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(.horizontal, 18).padding(.bottom, 14)
                }
            }
        }
        .task { await refreshUserLibrary(force: false) }
        // 登录在 sheet 里完成、歌单页已挂载时 .task 不会重跑;
        // 登录态/账号/平台一变就强制重拉,不靠退出重进。
        .onChange(of: account.isLoggedIn) { loggedIn in
            if loggedIn { Task { await refreshUserLibrary(force: true) } }
        }
        .onChange(of: account.profile?.userId) { _ in
            if account.isLoggedIn { Task { await refreshUserLibrary(force: true) } }
        }
        .onChange(of: listTab) { tab in
            // 切到歌单/收藏且为空或上次失败:强制重拉(force:false
            // 会被 Coda 的 300 秒新鲜度门挡住,失败后一直空)。
            if tab != .queue,
               account.userPlaylists.isEmpty || account.sublistsError != nil {
                Task { await refreshUserLibrary(force: true) }
            }
        }
    }

    /// 拉个人歌单+收藏。失败原因留在 account.sublistsError 里
    /// 由列表页明示;插件没注册 library@1.getUserPlaylists 时
    /// Coda 把 unsupported 过滤掉当成功,只能靠 supports() 区分。
    private func refreshUserLibrary(force: Bool) async {
        guard account.isLoggedIn else { return }
        libraryLoading = true
        await account.refreshLibrary(force: force)
        await account.refreshSublists(force: force)
        libraryLoading = false
    }

    @ViewBuilder
    private func libraryEmptyState(kind: String) -> some View {
        VStack(spacing: 14) {
            if !account.isLoggedIn {
                Text("登录平台后显示你的\(kind)")
                    .font(.system(size: 15)).foregroundStyle(sub)
            } else if libraryLoading {
                ProgressView()
                Text("正在加载\(kind)…")
                    .font(.system(size: 15)).foregroundStyle(sub)
            } else if kind == "歌单" && !account.provider.supports(.userPlaylists) {
                Text("当前平台插件不支持个人歌单")
                    .font(.system(size: 15)).foregroundStyle(sub)
                Text("换一个支持歌单的插件或平台后再试")
                    .font(.system(size: 13)).foregroundStyle(sub)
            } else if let error = account.sublistsError {
                Text("\(kind)加载失败")
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(ink)
                Text(error)
                    .font(.system(size: 13)).foregroundStyle(sub)
                    .multilineTextAlignment(.center)
                Button { Task { await refreshUserLibrary(force: true) } } label: {
                    Text("重试")
                        .font(.system(size: 15, weight: .bold)).foregroundStyle(accentInk)
                        .padding(.horizontal, 24).padding(.vertical, 12)
                        .background(green, in: Capsule())
                }
                .buttonStyle(DawnPressStyle())
            } else {
                Text("还没有\(kind)")
                    .font(.system(size: 15)).foregroundStyle(sub)
                Button { Task { await refreshUserLibrary(force: true) } } label: {
                    Text("刷新")
                        .font(.system(size: 15, weight: .bold)).foregroundStyle(accentInk)
                        .padding(.horizontal, 24).padding(.vertical, 12)
                        .background(green, in: Capsule())
                }
                .buttonStyle(DawnPressStyle())
            }
        }
        .padding(.vertical, 36)
    }

    private func listTabButton(_ title: String, _ tab: ListTab) -> some View {
        Button {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) {
                listTab = tab; openedPlaylist = nil
                playlistGeneration += 1; listLoading = false
            }
        } label: {
            Text(title)
                .font(.system(size: 15, weight: listTab == tab ? .bold : .medium))
                .foregroundStyle(listTab == tab ? accentInk : ink)
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(listTab == tab ? green : .clear, in: Capsule())
        }
        .buttonStyle(DawnPressStyle())
        .dawnHit44()
    }

    @ViewBuilder
    private var queueList: some View {
        let queue = player.activeQueue
        HStack {
            Text(queue.isEmpty ? "队列是空的"
                 : "共 \(queue.count) 首\(player.isPlaying ? " · 正在播放" : "")")
                .font(.system(size: 14)).foregroundStyle(sub)
            Spacer()
            if !queue.isEmpty {
                Button("清空队列") { player.resetForMusicAccountChange() }
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(ink)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(green.opacity(0.13), in: Capsule())
                    .dawnHit44()
            }
        }
        .padding(.vertical, 8)
        if queue.isEmpty {
            Text("登录平台选歌后,这里显示播放队列")
                .font(.system(size: 15)).foregroundStyle(sub).padding(.vertical, 36)
            Button { showCodaLibrary = true } label: {
                Text("打开 Coda 曲库选歌")
                    .font(.system(size: 15, weight: .bold)).foregroundStyle(accentInk)
                    .padding(.horizontal, 24).padding(.vertical, 12)
                    .background(green, in: Capsule())
            }
            .buttonStyle(DawnPressStyle())
        } else {
            ForEach(Array(queue.enumerated()), id: \.offset) { _, t in
                trackRow(index: nil, track: t) {
                    player.playTrack(t)
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) { page = .player }
                }
            }
        }
    }

    @ViewBuilder
    private var playlistsList: some View {
        if let opened = openedPlaylist {
            HStack {
                Button {
                    openedPlaylist = nil
                    playlistGeneration += 1; listLoading = false
                } label: {
                    Label("全部歌单", systemImage: "chevron.left")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(ink)
                }
                .dawnHit44()
                Spacer()
                Text(opened.summary.name)
                    .font(.system(size: 15, weight: .bold)).lineLimit(1)
                Spacer()
                Button("播放全部") {
                    player.play(tracks: opened.tracks,
                                source: .playlist(opened.summary.id),
                                context: .playlist(id: opened.summary.id,
                                                    name: opened.summary.name))
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) { page = .player }
                }
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(ink)
                .dawnHit44()
                .disabled(opened.tracks.isEmpty)
            }
            .padding(.vertical, 8)
            if listLoading {
                ProgressView().padding(.vertical, 30)
            } else if let error = playlistDetailError {
                VStack(spacing: 12) {
                    Text("歌单加载失败")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(ink)
                    Text(error).font(.system(size: 13)).foregroundStyle(sub)
                        .multilineTextAlignment(.center)
                    Button { openPlaylist(opened.summary) } label: {
                        Text("重试")
                            .font(.system(size: 15, weight: .bold)).foregroundStyle(accentInk)
                            .padding(.horizontal, 24).padding(.vertical, 12)
                            .background(green, in: Capsule())
                    }
                    .buttonStyle(DawnPressStyle())
                }
                .padding(.vertical, 30)
            } else if opened.tracks.isEmpty {
                Text("这个歌单暂时没有歌曲").font(.system(size: 15))
                    .foregroundStyle(sub).padding(.vertical, 30)
            } else {
                ForEach(Array(opened.tracks.enumerated()), id: \.offset) { i, t in
                    trackRow(index: i + 1, track: t) {
                        player.play(tracks: opened.tracks,
                                    source: .playlist(opened.summary.id), startAt: t,
                                    context: .playlist(id: opened.summary.id,
                                                        name: opened.summary.name))
                        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) { page = .player }
                    }
                }
            }
        } else if account.userPlaylists.isEmpty {
            libraryEmptyState(kind: "歌单")
        } else {
            ForEach(account.userPlaylists) { pl in
                Button { openPlaylist(pl) } label: {
                    HStack(spacing: 12) {
                        coverImage(url: pl.coverURL, size: 52, shadow: false)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(pl.name).font(.system(size: 16, weight: .medium))
                                .foregroundStyle(ink).lineLimit(1)
                            Text("\(pl.trackCount) 首")
                                .font(.system(size: 13)).foregroundStyle(sub)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(sub)
                    }
                    .padding(.vertical, 7).contentShape(Rectangle())
                }
                .buttonStyle(DawnPressStyle())
            }
        }
    }

    @ViewBuilder
    private var favoritesList: some View {
        if account.likedAlbums.isEmpty && account.likedSongsPlaylist == nil {
            libraryEmptyState(kind: "收藏")
        } else {
            if let liked = account.likedSongsPlaylist {
                Button { openPlaylist(liked); listTab = .playlists } label: {
                    HStack(spacing: 12) {
                        coverImage(url: liked.coverURL, size: 52, shadow: false)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("我喜欢的音乐")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(ink)
                            Text("\(liked.trackCount) 首")
                                .font(.system(size: 13)).foregroundStyle(sub)
                        }
                        Spacer()
                        Image(systemName: "heart.fill").foregroundStyle(green)
                    }
                    .padding(.vertical, 7).contentShape(Rectangle())
                }
                .buttonStyle(DawnPressStyle())
            }
            ForEach(account.likedAlbums) { al in
                Button {
                    albumOverrideID = al.id
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.spring) { page = .album }
                } label: {
                    HStack(spacing: 12) {
                        coverImage(url: al.picUrl, size: 52, shadow: false)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(al.name).font(.system(size: 16, weight: .medium))
                                .foregroundStyle(ink).lineLimit(1)
                            Text(al.artistName.isEmpty ? "专辑" : al.artistName)
                                .font(.system(size: 13)).foregroundStyle(sub).lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(sub)
                    }
                    .padding(.vertical, 7).contentShape(Rectangle())
                }
                .buttonStyle(DawnPressStyle())
            }
        }
    }

    private func openPlaylist(_ pl: PlaylistSummary) {
        openedPlaylist = (pl, [])
        listLoading = true
        playlistDetailError = nil
        playlistGeneration += 1
        let generation = playlistGeneration
        Task {
            // 失败明示原因,不再 try? 吞掉装成空歌单。
            var tracks: [Track] = []
            var failure: String? = nil
            do {
                tracks = try await MusicLibrary.playlistDetail(id: pl.id).playlist.tracks
            } catch {
                failure = error.localizedDescription
            }
            // 已返回列表/打开别的歌单时,旧请求不能把页面顶回去,
            // 也不能把新歌单的 loading 提前关掉(同 id 重开也要靠代次区分)。
            guard generation == playlistGeneration,
                  openedPlaylist?.summary.id == pl.id else { return }
            openedPlaylist = (pl, tracks)
            playlistDetailError = failure
            listLoading = false
        }
    }

    private func trackRow(index: Int?, track: Track,
                          action: @escaping () -> Void) -> some View {
        let isCurrent = player.currentTrack?.id == track.id
        return Button(action: action) {
            HStack(spacing: 12) {
                if let index {
                    Text("\(index)")
                        .font(.system(size: 15,
                                      weight: isCurrent ? .bold : .regular))
                        .foregroundStyle(isCurrent ? ink : sub)
                        .frame(width: 26)
                } else {
                    // 行内小封面不带阴影:每行一次离屏阴影渲染,
                    // 列表切换/滚动掉帧
                    coverImage(url: track.album.picUrl, size: 48,
                               shadow: false)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.name)
                        .font(.system(size: 16,
                                      weight: isCurrent ? .bold : .medium))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                    if index == nil {
                        Text(track.artistNames.isEmpty ? "未知歌手" : track.artistNames)
                            .font(.system(size: 13)).foregroundStyle(sub).lineLimit(1)
                    }
                }
                Spacer()
                if isCurrent && player.isPlaying {
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .bold)).foregroundStyle(green)
                }
                Text(fmt(track.duration))
                    .font(.system(size: 13)).foregroundStyle(sub)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(isCurrent ? green.opacity(0.14) : .clear,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(DawnPressStyle())
        .frame(minHeight: 44)
    }

    private func fmt(_ sec: TimeInterval) -> String {
        let s = max(0, Int(sec.isFinite ? sec : 0))
        return "\(s / 60):\(String(format: "%02d", s % 60))"
    }
}
