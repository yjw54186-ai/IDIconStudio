// IDIconStudio 播放器内页:外观恢复旧版选定版式(大封面点开选
// 6 种样式、标题左对齐、歌词、细进度、音量、上一首/暂停/下一首,
// 底部仅歌词/AirPlay/列表三圆钮;播放顺序/淡入淡出/封面背景/
// 专辑/播放列表/平台/接下来收进标题旁 ··· 液态玻璃播放选项)。
// 逻辑全走自有新宿主 IDMusicPlayer/IDMusicHost,不依赖第三方源码。
import AVFoundation
import AVKit
import Combine
import Foundation
import MediaPlayer
import SwiftUI
import UIKit

/// 动效令牌(与网页层同语言):所有切换/展开/按压统一弹簧。
enum DawnMotion {
    static let spring = Animation.spring(response: 0.38, dampingFraction: 0.86)
    static let squash = Animation.spring(response: 0.32, dampingFraction: 0.62)
    static let tide = Animation.spring(response: 0.45, dampingFraction: 0.92)
}
/// squash 按压:按下挤压、松手弹簧回弹;减弱动态只变透明度。
struct DawnPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.94 : 1))
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.squash,
                       value: configuration.isPressed)
    }
}

extension View {
    /// 小按钮触控区补足 44pt(HIG):视觉尺寸不变,只扩可点范围。
    func dawnHit44() -> some View {
        frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
    /// 液态玻璃:跟随全局开关 ce.theme.glass(默认开);关时降为
    /// 近不透明实底+高光描边,不用实时背景模糊(掉帧)。
    func dawnLiquidGlass(cornerRadius: CGFloat,
                         tint: Color = .clear) -> some View {
        modifier(DawnLiquidGlassModifier(cornerRadius: cornerRadius,
                                         tint: tint))
    }
    @ViewBuilder
    func dawnSheetStyle() -> some View {
        if #available(iOS 16.4, *) {
            self.presentationDetents([.large])
                .presentationCornerRadius(28)
                .presentationDragIndicator(.visible)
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

private struct DawnLiquidGlassModifier: ViewModifier {
    var cornerRadius: CGFloat
    var tint: Color = .clear
    @AppStorage("ce.theme.glass") private var glassEnabled = true
    // 液态玻璃强度跟随:原生落盘的强度值(0..1)调 tint 浓度,
    // 未落盘时用系统 regular 原生强度,不固定档位。
    @AppStorage("ce.theme.glassTint") private var glassTint = -1.0

    @ViewBuilder
    func body(content: Content) -> some View {
        if glassEnabled, #available(iOS 26.0, *) {
            content.glassEffect(
                .regular.tint(glassTint >= 0
                              ? tint.opacity(0.25 + 0.75 * glassTint)
                              : tint).interactive(),
                             in: RoundedRectangle(cornerRadius: cornerRadius,
                                                  style: .continuous))
        } else {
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
/// 打开面板前同步发布当前曲目,系统面板不显示「未在播放」。
private struct DawnAirPlayView: UIViewRepresentable {
    var tint: UIColor

    @MainActor
    final class Coordinator: NSObject, AVRoutePickerViewDelegate {
        nonisolated func routePickerViewWillBeginPresentingRoutes(
            _ routePickerView: AVRoutePickerView) {
            MainActor.assumeIsolated {
                IDMusicPlayer.shared.publishNowPlaying()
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
        return v
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.tintColor = tint
        uiView.activeTintColor = tint
        uiView.delegate = context.coordinator
    }
}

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
            // 全新安装默认白色主题,与主界面一致(不再落色板第一色绿)。
            if ud.object(forKey: "ce.theme.color") == nil {
                hex = "#ffffff"
            } else {
                let idx = ud.integer(forKey: "ce.theme.color")
                hex = Self.palette.indices.contains(idx)
                    ? Self.palette[idx] : "#ffffff"
            }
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



/// 封面加载:带 UA/Referer 下载+内存缓存,失败才落占位;
/// 切歌按 pic 重新加载,旧图不串到新曲。
@MainActor
fileprivate enum DawnCoverLoader {
    private static var cache: [String: UIImage] = [:]
    private static var order: [String] = []
    private static var inFlight: [String: Task<UIImage?, Never>] = [:]
    static func cachedImage(pic: String) -> UIImage? { cache[pic] }
    static func image(pic: String) async -> UIImage? {
        if let hit = cache[pic] { return hit }
        if let task = inFlight[pic] { return await task.value }
        let task = Task<UIImage?, Never> {
            // 失败重试一次:带 Referer / 不带各试一遍。
            for attempt in 0..<2 {
                guard let url = IDMusicPlayer.normalizedURL(pic) else {
                    return nil
                }
                var req = URLRequest(url: url)
                req.timeoutInterval = 15
                req.setValue(
                    "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
                    + "AppleWebKit/605.1.15",
                    forHTTPHeaderField: "User-Agent")
                if attempt == 0,
                   let ref = IDMusicPlayer.originReferer(pic) {
                    req.setValue(ref, forHTTPHeaderField: "Referer")
                }
                if let (data, resp) = try? await URLSession.shared
                    .data(for: req),
                   (resp as? HTTPURLResponse).map({
                       (200..<300).contains($0.statusCode)
                   }) ?? true,
                   let image = UIImage(data: data) {
                    return image
                }
            }
            return nil
        }
        inFlight[pic] = task
        let image = await task.value
        inFlight[pic] = nil
        if let image {
            if cache[pic] == nil { order.append(pic) }
            cache[pic] = image
            while order.count > 60 {
                cache[order.removeFirst()] = nil
            }
        }
        return image
    }
}

private struct DawnCoverView<Placeholder: View>: View {
    let pic: String
    @ViewBuilder var placeholder: () -> Placeholder
    @State private var image: UIImage?
    @State private var shownPic = ""

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
                    .transition(.opacity)
            } else {
                placeholder().transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: shownPic)
        .task(id: pic) {
            // 交叉淡化:新图加载好才换,失败才落占位,不闪空白。
            let loaded = await DawnCoverLoader.image(pic: pic)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.35)) {
                image = loaded
                shownPic = pic
            }
        }
    }
}

/// 封面背景缓存:打开首帧同步取用,切歌交叉淡化。
@MainActor
fileprivate enum DawnCoverArtCache {
    private static var art: DawnCoverArt?
    static func cached(key: String) -> DawnCoverArt? {
        art?.key == key ? art : nil
    }
    static func store(_ a: DawnCoverArt) { art = a }
}


// MARK: - 播放器内页(旧版外观,新宿主逻辑)

struct IDMusicPlayerView: View {
    var onClose: () -> Void
    @ObservedObject private var player = IDMusicPlayer.shared
    @ObservedObject private var theme = IDDawnTheme.shared

    private enum Page { case player, album, playlist, playlistDetail, search, plugin }
    private enum ListTab { case queue, playlists, favorites }
    // 6 种封面样式:浅蓝黑胶/居中黑胶/偏置黑胶/圆形/方形/粒子圆盘。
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
        var rotates: Bool { self != .square }
    }
    @State private var page: Page = .player
    @State private var listTab: ListTab = .queue
    @State private var vinylAngle: Double = 0
    @State private var spinAnchorDate: Date? = nil
    @State private var spinAnchorAngle: Double = 0
    @State private var restoredSpin = false
    // 跨次打开保存角度+时刻:重开从离开时角度按播放时长续转,
    // 不回0再转,避免进入时角度跳变/停顿感。
    private static var savedSpinAngle: Double = 0
    private static var savedSpinDate: Date? = nil
    @State private var scrubFrac: Double? = nil
    @State private var showOptions = false
    @State private var showCoverPicker = false
    @AppStorage("id.player.coverStyle.v1")
    private var coverStyleRaw = CoverStyle.lightVinyl.rawValue
    @AppStorage("id.player.coverRotate.v1")
    private var coverRotate = true
    @AppStorage("id.player.showLyrics.v1")
    private var showLyrics = true
    @State private var expandedLyrics = false
    private var coverStyle: CoverStyle {
        CoverStyle(rawValue: coverStyleRaw) ?? .lightVinyl
    }
    @AppStorage("id.player.coverBackground.v1")
    private var coverBackground = false
    @AppStorage("ce.musicMix")
    private var musicMix = true
    @AppStorage("id.player.themeFollowApp.v1")
    private var themeFollowApp = false
    @AppStorage("id.player.automix.v1")
    private var automix = true
    @State private var bgLayers: [DawnCoverArt] = []
    @State private var bgDrift = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase

    // 搜歌/歌单/插件(新宿主)
    @State private var query = ""
    @State private var results: [IDMJSON] = []
    @State private var busy = ""
    @State private var message = ""
    @State private var entries: [IDMIndexEntry] = []
    @State private var installedIDs: Set<String> = []
    @State private var playlists: [IDMJSON] = []
    @State private var playlistSource = ""
    @State private var sourceIDs: [String] = []
    // 宿主统一登录:扫码弹窗状态
    @State private var qrSource = ""
    @State private var qrKey = ""
    @State private var qrURL = ""
    @State private var qrPrompt = ""
    @State private var qrStatus = ""
    @State private var qrPoll: Task<Void, Never>? = nil
    @State private var authTick = 0
    // 竞态/防连点/增量状态
    @State private var searchTask: Task<Void, Never>? = nil
    @State private var searchOffset = 0
    @State private var searchHasMore = false
    @State private var playlistGen = 0
    @State private var openingPlaylist = false
    @State private var detailSongs: [IDMJSON] = []
    @State private var detailTitle = ""
    @State private var authKinds: [String: IDMAuthKind] = [:]
    @State private var caps: [String: [String: Bool]] = [:]
    @State private var qrGen = 0
    @State private var qrOpening = false
    @State private var lyricManualUntil = Date.distantPast
    @State private var newSourceURL = ""
    @State private var updateCount = 0
    @GestureState private var scrubbing = false

    // 背景始终跟随主题;关主题跟随=文字控件固定黑(深色下固定白,
    // 深底黑字不可读)。accentInk 与 green 底色配对保对比。
    private var green: Color {
        themeFollowApp ? theme.accent : (theme.isDark ? .white : .black)
    }
    private var bg: Color { theme.bg }
    private var ink: Color {
        themeFollowApp ? theme.ink : (theme.isDark ? .white : .black)
    }
    private var sub: Color {
        themeFollowApp ? theme.sub
            : (theme.isDark ? .white.opacity(0.62)
                            : .black.opacity(0.55))
    }
    private var accentInk: Color {
        !themeFollowApp && theme.isDark ? .black : .white
    }
    private var card: Color { theme.card }
    private var coverBGActive: Bool {
        coverBackground && page == .player && !bgLayers.isEmpty
    }
    private var chipBg: Color {
        coverBGActive ? card.opacity(theme.isDark ? 0.48 : 0.68)
                      : green.opacity(0.13)
    }
    private var hasTrack: Bool { player.current != nil }
    private var coverPic: String? {
        player.coverURL.isEmpty ? nil : player.coverURL
    }

    var body: some View {
        ZStack {
            bg.frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()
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
                    case .playlistDetail: playlistDetailPage
                    case .search: searchPage
                    case .plugin: pluginPage
                    }
                }
                .transition(reduceMotion ? .opacity
                    : .asymmetric(
                        insertion: .move(edge: .trailing)
                            .combined(with: .opacity),
                        removal: .move(edge: .leading)
                            .combined(with: .opacity)))
                .animation(reduceMotion ? .easeOut(duration: 0.2)
                                        : DawnMotion.spring, value: page)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(ink)
        .preferredColorScheme(theme.mode == 2 ? .dark
                              : theme.mode == 1 ? .light : nil)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : DawnMotion.tide,
                   value: theme.accentHex)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : DawnMotion.tide,
                   value: coverBackground)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : DawnMotion.tide,
                   value: themeFollowApp)
        .sheet(isPresented: Binding(
            get: { !qrSource.isEmpty },
            set: { if !$0 { closeQr() } })) { qrSheet }
        .task { await refreshPlugins() }
        .task(id: "\(coverBackground)|\(player.coverURL)") {
            await loadCoverBackground()
        }
        .onChange(of: colorScheme) { _ in theme.reload() }
        .onChange(of: reduceMotion) { rm in
            if rm { withAnimation(.easeOut(duration: 0.2)) { bgDrift = false } }
            updateSpin()
        }
        .onAppear {
            if !restoredSpin {
                restoredSpin = true
                if let saved = Self.savedSpinDate {
                    let elapsed = player.isPlaying
                        ? Date().timeIntervalSince(saved) : 0
                    vinylAngle = (Self.savedSpinAngle + elapsed * 30)
                        .truncatingRemainder(dividingBy: 360)
                }
            }
            updateSpin(force: true)
        }
        .onDisappear { stopSpin() }
        .onChange(of: player.isPlaying) { _ in updateSpin(force: true) }
        .onChange(of: player.index) { _ in updateSpin(force: true) }
        .onChange(of: page) { _ in updateSpin(force: true) }
        .onChange(of: coverRotate) { _ in updateSpin() }
        .onChange(of: coverStyleRaw) { _ in updateSpin(force: true) }
        .onChange(of: showCoverPicker) { open in
            if !open { updateSpin(force: true) }
        }
        .onChange(of: expandedLyrics) { _ in updateSpin(force: true) }
        .onChange(of: showLyrics) { _ in updateSpin(force: true) }
        .onChange(of: showOptions) { open in
            if !open { updateSpin(force: true) }
        }
        .onChange(of: coverBackground) { _ in updateSpin(force: true) }
        .onChange(of: musicMix) { _ in player.applyMusicMix() }
        .onChange(of: page) { _ in
            // 弹窗叠层清理:切页关选项/样式面板,不叠着带过去。
            showOptions = false; showCoverPicker = false
        }
        .onChange(of: showOptions) { open in
            if open { showCoverPicker = false }
        }
        .onChange(of: showCoverPicker) { open in
            if open { showOptions = false }
        }
        .onChange(of: theme.accentHex) { _ in updateSpin(force: true) }
        .onChange(of: theme.mode) { _ in updateSpin(force: true) }
        .onChange(of: scenePhase) { phase in
            if phase == .active { updateSpin(force: true) }
            else { stopSpin() }
        }
        .task(id: shouldSpin) {
            guard shouldSpin else { return }
            try? await Task.sleep(nanoseconds: 500_000_000)
            if !Task.isCancelled { updateSpin(force: true) }
        }
    }

    // 封面旋转:按时间匀速算角度(30°/s,一圈12秒),不重启动画。
    // 暂停冻结当前角度,续播从冻结角度接着转;所有旋转元素同速。
    private var shouldSpin: Bool {
        player.isPlaying && page == .player && !reduceMotion
            && coverRotate && coverStyle.rotates
    }

    private func currentAngle(at date: Date) -> Double {
        guard shouldSpin, let anchor = spinAnchorDate else {
            return vinylAngle
        }
        let elapsed = date.timeIntervalSince(anchor)
        return (spinAnchorAngle + elapsed * 30)
            .truncatingRemainder(dividingBy: 360)
    }

    private func updateSpin(force: Bool = false) {
        if shouldSpin {
            guard spinAnchorDate == nil else { return }
            spinAnchorAngle = vinylAngle
                .truncatingRemainder(dividingBy: 360)
            spinAnchorDate = Date()
        } else {
            stopSpin()
        }
    }

    private func stopSpin() {
        guard let anchor = spinAnchorDate else {
            Self.savedSpinAngle = vinylAngle
            Self.savedSpinDate = Date()
            return
        }
        let elapsed = Date().timeIntervalSince(anchor)
        spinAnchorDate = nil
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            vinylAngle = (spinAnchorAngle + elapsed * 30)
                .truncatingRemainder(dividingBy: 360)
        }
        Self.savedSpinAngle = vinylAngle
        Self.savedSpinDate = Date()
    }

    // 头部栏:标题居中,只留右上「收起」胶囊。
    private var header: some View {
        ZStack {
            Text(page == .player ? "播放器"
                 : page == .album ? "专辑"
                 : page == .playlist ? "播放列表"
                 : page == .playlistDetail ? detailTitle
                 : page == .search ? "搜歌" : "插件")
                .lineLimit(1).padding(.horizontal, 90)
                .font(.system(size: 17, weight: .bold))
                .frame(maxWidth: .infinity, alignment: .center)
                .dawnContentTransition()
                .animation(reduceMotion ? .easeOut(duration: 0.2)
                                        : DawnMotion.tide, value: page)
            HStack {
                if page != .player {
                    Button {
                        withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                                   : DawnMotion.spring) {
                            page = page == .playlistDetail
                                ? .playlist : .player
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(ink)
                            .frame(width: 38, height: 38)
                            .background(chipBg, in: Circle())
                    }
                    .buttonStyle(DawnPressStyle())
                    .dawnHit44()
                    .accessibilityLabel("返回播放器")
                }
                Spacer()
                Button { onClose() } label: {
                    Text("收起")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(ink)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(chipBg, in: Capsule())
                }
                .buttonStyle(DawnPressStyle())
                .dawnHit44()
                .accessibilityLabel("收起播放器")
            }
            .padding(.horizontal, 18)
        }
        .frame(height: 54)
        // 头部下滑收起(子页滚动区不抢手势)。
        .gesture(DragGesture(minimumDistance: 24)
            .onEnded { v in
                if v.translation.height > 64,
                   abs(v.translation.width) < 80 { onClose() }
            })
        .accessibilityAction(named: "收起播放器") { onClose() }
    }

    // MARK: 封面背景

    @MainActor
    private func loadCoverBackground() async {
        let fade = reduceMotion ? Animation.easeOut(duration: 0.2)
                                : Animation.easeInOut(duration: 0.35)
        guard coverBackground, !player.coverURL.isEmpty else {
            if !bgLayers.isEmpty { withAnimation(fade) { bgLayers = [] } }
            return
        }
        let key = player.coverURL
        if bgLayers.last?.key == key { return }
        func show(_ art: DawnCoverArt) {
            // 双层淡化:旧层垫底,新层淡入后撤旧层,不硬切。
            let old = bgLayers.last
            if let old {
                withAnimation(fade) { bgLayers = [old, art] }
            } else {
                // 首帧直接全屏铺满,不等淡入动画。
                var tx = Transaction(); tx.disablesAnimations = true
                withTransaction(tx) { bgLayers = [art] }
            }
            if old != nil {
                Task {
                    try? await Task.sleep(nanoseconds: 400_000_000)
                    if bgLayers.count > 1, bgLayers.last?.key == key {
                        bgLayers = [art]
                    }
                }
            }
        }
        if let cached = DawnCoverArtCache.cached(key: key) {
            show(cached); return
        }
        // 唱片封面已下载时同步生成色场,进入即铺满不等网络。
        if let img = DawnCoverLoader.cachedImage(pic: key) {
            let art = DawnCoverArt.make(key: key, cover: img)
            DawnCoverArtCache.store(art)
            show(art); return
        }
        let image = await DawnCoverLoader.image(pic: key)
        guard !Task.isCancelled, coverBackground,
              player.coverURL == key else { return }
        if let image {
            let art = DawnCoverArt.make(key: key, cover: image)
            DawnCoverArtCache.store(art)
            show(art)
        } else if !bgLayers.isEmpty {
            withAnimation(fade) { bgLayers = [] }
        }
    }

    @ViewBuilder
    private var coverBackgroundLayer: some View {
        if coverBackground, page == .player {
            ZStack {
                ForEach(bgLayers.isEmpty
                        ? (DawnCoverArtCache.cached(key: player.coverURL)
                           .map { [$0] } ?? [])
                        : bgLayers) { art in
                    coverArtLayer(art)
                        // 背景层本身四边各过扫描 96pt(见
                        // coverArtLayer),漂移只在过扫描内移动,
                        // 右侧/四边都不露宿主白底。
                        .scaleEffect(bgDrift ? 1.06 : 1.03)
                        .offset(x: bgDrift ? 8 : -8,
                                y: bgDrift ? -5 : 5)
                        .frame(maxWidth: .infinity,
                               maxHeight: .infinity)
                        .ignoresSafeArea()
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .transition(.opacity)
            .onAppear {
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
            // 四边各过扫描 96pt:即使漂移/模糊/转场裁切,
            // 背景也越过屏幕边缘,不露右侧白边。
            let w = geo.size.width + 192
            let h = geo.size.height + 192
            let dark = theme.isDark
            let lum = art.averageLuminance
            let veilBoost = dark ? (lum > 0.75 ? 0.22 : 0)
                                 : (lum < 0.35 ? 0.20 : lum > 0.8 ? 0.10 : 0)
            ZStack {
                art.primary.color
                LinearGradient(
                    colors: [art.primary.color, art.secondary.color,
                             art.primary.color],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(uiImage: art.image)
                    .resizable().scaledToFill()
                    .frame(width: w, height: h)
                    .scaleEffect(1.38)
                    .blur(radius: 26, opaque: true)
                    .saturation(1.32).contrast(1.06)
                    .opacity(dark ? 0.92 : 0.88)
                Image(uiImage: art.image)
                    .resizable().scaledToFill()
                    .frame(width: w, height: h)
                    .scaleEffect(1.65)
                    .offset(x: w * 0.16, y: h * 0.18)
                    .blur(radius: 44, opaque: true)
                    .saturation(1.55)
                    .opacity(0.38)
                    .blendMode(.softLight)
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
                LinearGradient(
                    colors: [green.opacity(0.12), .clear, bg.opacity(0.38)],
                    startPoint: .top, endPoint: .bottom)
                LinearGradient(stops: [
                    .init(color: bg.opacity((dark ? 0.40 : 0.44) + veilBoost),
                          location: 0),
                    .init(color: bg.opacity((dark ? 0.26 : 0.30) + veilBoost),
                          location: 0.45),
                    .init(color: bg.opacity((dark ? 0.62 : 0.64) + veilBoost),
                          location: 1),
                ], startPoint: .top, endPoint: .bottom)
                Image(uiImage: DawnCoverArt.grainTile)
                    .resizable(resizingMode: .tile)
                    .opacity(0.055)
                    .blendMode(.overlay)
                RadialGradient(
                    colors: [.clear, Color.black.opacity(dark ? 0.30 : 0.16)],
                    center: .center, startRadius: min(w, h) * 0.42,
                    endRadius: max(w, h) * 0.78)
            }
            .frame(width: w, height: h)
            .clipped()
            .drawingGroup()
            .position(x: geo.size.width / 2,
                      y: geo.size.height / 2)
        }
        .ignoresSafeArea()
    }

    // MARK: 播放器内页(一屏不滚动)

    private struct PlayerMetrics {
        var s: CGFloat
        var cover: CGFloat
        var gap: CGFloat
    }
    private func playerMetrics(height h: CGFloat, width w: CGFloat)
        -> PlayerMetrics {
        let s = min(1, max(0.72, h / 810))
        let fixed = (56 + (showLyrics ? (expandedLyrics ? 320 : 82) : 0)
                     + 42 + 28 + 80 + 52 + 16) * s
        var gap = 10 * s
        var cover = max(expandedLyrics ? 96 : 132,
                        min(w - 56, h - fixed - 7 * gap))
        let total = fixed + 7 * gap + cover
        if total > h {
            gap = max(3, gap - (total - h) / 7)
            cover = max(expandedLyrics ? 84 : 112,
                        cover - max(0, (fixed + 7 * gap + cover) - h))
        }
        if w > h { cover = min(cover, max(84, h * 0.46)) }
        return PlayerMetrics(s: s, cover: cover, gap: gap)
    }

    private var playerPage: some View {
        GeometryReader { geo in
            let m = playerMetrics(height: geo.size.height,
                                  width: geo.size.width)
            ZStack {
                VStack(spacing: m.gap) {
                    Button {
                        withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                                   : DawnMotion.spring) {
                            showCoverPicker = true
                        }
                    } label: {
                        TimelineView(.animation(
                            minimumInterval: 1.0 / 60.0,
                            paused: !shouldSpin)) { ctx in
                            styledCover(url: coverPic, size: m.cover,
                                        style: coverStyle,
                                        angle: currentAngle(at: ctx.date))
                                .transition(.opacity)
                        }
                        .animation(reduceMotion
                                   ? .easeOut(duration: 0.2)
                                   : .easeInOut(duration: 0.6),
                                   value: coverPic)
                    }
                    .buttonStyle(DawnPressStyle())
                    .accessibilityLabel("封面样式 \(coverStyle.label),点按更换")

                    titleRow(m)
                        // 展开歌词时歌名不参与布局动画,防闪烁/重影。
                        .animation(nil, value: expandedLyrics)

                    if !hasTrack {
                        emptyState(m)
                    } else {
                        if showLyrics { lyricsView(m) }
                        progressView(m)
                        volumeView(m)
                        controlsView(m)
                        if let e = player.lastError {
                            Text(e).font(.system(size: 13 * m.s))
                                .foregroundStyle(.red)
                                .lineLimit(2)
                                .padding(.horizontal, 28)
                        }
                    }
                    Spacer(minLength: 0)
                    bottomRow(m)
                }
                .padding(.top, 6 * m.s)
                .padding(.bottom, 10 * m.s)
                .frame(width: geo.size.width, height: geo.size.height,
                       alignment: .top)

                if showOptions { optionsPanel(m, height: geo.size.height) }
                if showCoverPicker {
                    coverStylePicker(m, height: geo.size.height)
                }
            }
            .animation(reduceMotion ? .easeOut(duration: 0.15)
                                    : DawnMotion.spring, value: showOptions)
            .animation(reduceMotion ? .easeOut(duration: 0.15)
                                    : DawnMotion.spring,
                       value: showCoverPicker)
            .animation(reduceMotion ? .easeOut(duration: 0.15)
                                    : DawnMotion.tide, value: showLyrics)
            .animation(reduceMotion ? .easeOut(duration: 0.2)
                                    : DawnMotion.spring,
                       value: expandedLyrics)
        }
    }

    private func titleRow(_ m: PlayerMetrics) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4 * m.s) {
                Text(hasTrack ? player.title : "还没有播放的歌曲")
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
        guard hasTrack else { return "搜一首开始听" }
        let album = player.album.isEmpty ? "" : " · \(player.album)"
        return "\(player.artist.isEmpty ? "未知歌手" : player.artist)\(album)"
    }

    private func emptyState(_ m: PlayerMetrics) -> some View {
        VStack(spacing: 12 * m.s) {
            Text(sourceIDs.isEmpty
                 ? "还没装平台插件。点标题旁 ··· 进插件页安装,或搜歌前先装好。"
                 : "队列是空的。搜一首开始听,播放后顶部胶囊和这里会同步。")
                .font(.system(size: 15 * m.s)).foregroundStyle(sub)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Button {
                withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                           : DawnMotion.spring) {
                    page = sourceIDs.isEmpty ? .plugin : .search
                }
            } label: {
                Text(sourceIDs.isEmpty ? "去装插件" : "搜歌")
                    .font(.system(size: 16 * m.s, weight: .bold))
                    .foregroundStyle(accentInk)
                    .frame(maxWidth: .infinity).padding(.vertical, 13 * m.s)
                    .background(green, in: Capsule())
            }
            .buttonStyle(DawnPressStyle())
            .padding(.horizontal, 28)
        }
    }

    private func lyricsView(_ m: PlayerMetrics) -> some View {
        let lines = player.lyricLines
        let idx = lines.lastIndex { $0.time <= player.position } ?? 0
        return Group {
            if lines.isEmpty {
                Text(player.lyricsLoaded ? "这首歌暂时没有歌词" : "歌词加载中…")
                    .font(.system(size: 16 * m.s)).foregroundStyle(sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if expandedLyrics {
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 14 * m.s) {
                            ForEach(lines.indices, id: \.self) { i in
                                Text(lines[i].text.isEmpty
                                     ? "♪" : lines[i].text)
                                    .contentShape(Rectangle())
                                    .highPriorityGesture(
                                        TapGesture().onEnded {
                                            // 点行 seek,不触发收起。
                                            player.seek(lines[i].time)
                                            lyricManualUntil = Date()
                                                .addingTimeInterval(4)
                                        })
                                    .font(.system(
                                        size: i == idx ? 20 * m.s : 16 * m.s,
                                        weight: i == idx ? .bold : .regular))
                                    .foregroundStyle(i == idx ? ink : sub)
                                    .fixedSize(horizontal: false,
                                               vertical: true)
                                    .frame(maxWidth: .infinity,
                                           alignment: .leading)
                                    .id(i)
                                    .animation(
                                        reduceMotion
                                            ? .easeOut(duration: 0.15)
                                            : DawnMotion.spring,
                                        value: i == idx)
                            }
                        }
                        .padding(.vertical, 12 * m.s)
                    }
                    .onAppear { proxy.scrollTo(idx, anchor: .center) }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 6)
                            .onChanged { _ in
                                // 手动滚动后 6 秒不拽回当前行。
                                lyricManualUntil = Date()
                                    .addingTimeInterval(6)
                            })
                    .onChange(of: idx) { newIdx in
                        guard Date() >= lyricManualUntil else { return }
                        withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                                   : DawnMotion.spring) {
                            proxy.scrollTo(newIdx, anchor: .center)
                        }
                    }
                }
                .transition(.opacity)
            } else {
                VStack(alignment: .leading, spacing: 8 * m.s) {
                    ForEach(-1...1, id: \.self) { off in
                        let i = idx + off
                        if lines.indices.contains(i) {
                            Text(lines[i].text.isEmpty ? "♪" : lines[i].text)
                                .font(.system(size: 16 * m.s,
                                              weight: off == 0
                                                  ? .bold : .regular))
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
        .frame(height: (expandedLyrics ? 320 : 82) * m.s,
               alignment: .topLeading)
        .padding(.horizontal, 28)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2)
                                       : DawnMotion.spring) {
                expandedLyrics.toggle()
            }
        }
        .onAppear { player.ensureLyricsLoaded() }
        .accessibilityLabel(expandedLyrics ? "收起完整歌词" : "展开完整歌词")
        .accessibilityAddTraits(.isButton)
    }

    // 细进度:4pt 细轨+小圆钮,点按/拖动 seek,左已播右剩余
    private func progressView(_ m: PlayerMetrics) -> some View {
        let dur = player.duration > 0 ? player.duration
            : ((player.current?["durationMs"] as? NSNumber)?.doubleValue
               ?? 0) / 1000
        let frac = scrubFrac
            ?? (dur > 0 ? min(1, max(0, player.position / dur)) : 0)
        return VStack(spacing: 4 * m.s) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(sub.opacity(0.28)).frame(height: 4)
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
                    .updating($scrubbing) { _, state, _ in
                        state = true
                    }
                    .onChanged { v in
                        guard dur > 0 else { return }
                        scrubFrac = min(1, max(0,
                                               v.location.x / geo.size.width))
                    }
                    .onEnded { _ in
                        if let f = scrubFrac, dur > 0 {
                            // 拖满停结尾前,不立刻切下一首。
                            player.seek(f >= 0.999
                                        ? max(0, dur - 1) : f * dur)
                        }
                        scrubFrac = nil
                    })
            }
            // 视觉细轨不变,触控区补足 44pt。
            .frame(height: max(44, 22 * m.s))
            .onChange(of: scrubbing) { active in
                // 手势被系统取消:恢复原进度,不卡在拖动态。
                if !active, scrubFrac != nil {
                    DispatchQueue.main.asyncAfter(
                        deadline: .now() + 0.05) {
                        if !scrubbing { scrubFrac = nil }
                    }
                }
            }
            HStack {
                Text(fmt(dur > 0 ? frac * dur : player.position))
                Spacer()
                Text("-" + fmt(max(0, dur - frac * dur)))
            }
            .font(.system(size: 12 * m.s)).foregroundStyle(sub)
        }
        .padding(.horizontal, 28)
    }

    private func volumeView(_ m: PlayerMetrics) -> some View {
        let vol = AVAudioSession.sharedInstance().outputVolume
        return HStack(spacing: 10) {
            Image(systemName: vol == 0 ? "speaker.slash.fill"
                                         : "speaker.fill")
                .font(.system(size: 12 * m.s)).foregroundStyle(sub)
            DawnVolumeView(tint: UIColor(green))
                .frame(maxWidth: .infinity)
                .frame(height: 28 * m.s)
            Image(systemName: "speaker.wave.3.fill")
                .font(.system(size: 14 * m.s)).foregroundStyle(sub)
        }
        .padding(.horizontal, 28)
        .accessibilityLabel("音量")
        .accessibilityValue(vol == 0 ? "静音"
                            : "\(Int((vol * 100).rounded()))%")
    }

    private func controlsView(_ m: PlayerMetrics) -> some View {
        HStack(spacing: 40 * m.s) {
            Button { player.previous() } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 26 * m.s)).foregroundStyle(green)
                    .frame(width: 60 * m.s, height: 60 * m.s)
                    .background(chipBg, in: Circle())
            }
            .accessibilityLabel("上一首")
            Button { player.toggle() } label: {
                Image(systemName: player.isPlaying || player.isLoading
                      || player.isBuffering
                      || player.pendingIndex != nil
                      ? "pause.fill" : "play.fill")
                    .font(.system(size: 33 * m.s))
                    .foregroundStyle(accentInk)
                    .frame(width: 80 * m.s, height: 80 * m.s)
                    .background(green, in: Circle())
                    .shadow(color: green.opacity(0.4), radius: 14, y: 6)
            }
            .accessibilityLabel(player.isPlaying || player.isLoading
                                ? "暂停" : "播放")
            .accessibilityValue(player.isLoading ? "加载中"
                                : player.isBuffering ? "缓冲中" : "")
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
                    .frame(width: max(44, 30 * m.s),
                           height: max(44, 30 * m.s))
            }
            .dawnHit44()
            .accessibilityLabel("AirPlay")

            Button {
                withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                           : DawnMotion.spring) {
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

    // MARK: ··· 播放选项

    private enum PlayMode: String, CaseIterable {
        case sequential = "顺序", repeatAll = "列表循环"
        case repeatOne = "单曲循环", shuffle = "随机"
        var key: String {
            switch self {
            case .sequential: return "sequential"
            case .repeatAll: return "repeatAll"
            case .repeatOne: return "repeatOne"
            case .shuffle: return "shuffle"
            }
        }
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
        PlayMode.allCases.first { $0.key == player.playMode } ?? .repeatAll
    }

    private func optionsPanel(_ m: PlayerMetrics, height: CGFloat)
        -> some View {
        ZStack(alignment: .bottom) {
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
                .padding(.horizontal, 18).padding(.top, 16)
                .padding(.bottom, 6)

                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 14 * m.s) {
                        VStack(alignment: .leading, spacing: 8 * m.s) {
                            optionSectionTitle("播放顺序", m)
                            HStack(spacing: 8 * m.s) {
                                ForEach(PlayMode.allCases, id: \.self) { mode in
                                    let on = currentMode == mode
                                    Button {
                                        withAnimation(
                                            reduceMotion
                                                ? .easeOut(duration: 0.15)
                                                : DawnMotion.spring) {
                                            player.playMode = mode.key
                                        }
                                    } label: {
                                        VStack(spacing: 5 * m.s) {
                                            Image(systemName: mode.icon)
                                                .font(.system(
                                                    size: 16 * m.s,
                                                    weight: .bold))
                                                .foregroundStyle(
                                                    on ? .white : green)
                                            Text(mode.rawValue)
                                                .font(.system(
                                                    size: 12 * m.s,
                                                    weight: on
                                                        ? .bold : .medium))
                                                .foregroundStyle(
                                                    on ? accentInk : ink)
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.75)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10 * m.s)
                                        .background(
                                            on ? green : green.opacity(0.12),
                                            in: RoundedRectangle(
                                                cornerRadius: 16,
                                                style: .continuous))
                                    }
                                    .buttonStyle(DawnPressStyle())
                                    .accessibilityLabel(
                                        "播放顺序 \(mode.rawValue)")
                                    .accessibilityAddTraits(
                                        on ? .isSelected : [])
                                }
                            }
                        }

                        VStack(spacing: 8 * m.s) {
                            optionToggleRow(
                                icon: "waveform.path", title: "淡入淡出",
                                sub: "上一首渐出 · 下一首渐入",
                                on: automix, m) { automix.toggle() }
                            optionToggleRow(
                                icon: "photo.on.rectangle.angled",
                                title: "封面背景", sub: "封面渲染整屏",
                                on: coverBackground, m) {
                                coverBackground.toggle()
                            }
                            optionToggleRow(
                                icon: "speaker.wave.2",
                                title: "不被其他应用打断",
                                sub: "开启后与其他应用同时出声",
                                on: musicMix, m) { musicMix.toggle() }
                            optionToggleRow(
                                icon: "paintpalette", title: "主题跟随应用",
                                sub: "开:全部跟随应用 · 关:文字控件固定黑",
                                on: themeFollowApp, m) {
                                themeFollowApp.toggle()
                            }
                            optionToggleRow(
                                icon: player.isFavorite
                                    ? "star.fill" : "star",
                                title: "收藏这首歌",
                                sub: hasTrack ? player.title : "还没播放",
                                on: player.isFavorite, m) {
                                player.toggleFavorite()
                                UINotificationFeedbackGenerator()
                                    .notificationOccurred(.success)
                                message = player.isFavorite
                                    ? "已收藏" : "已取消收藏"
                            }
                        }

                        VStack(spacing: 8 * m.s) {
                            optionEntryRow(icon: "magnifyingglass",
                                           title: "搜歌",
                                           sub: sourceIDs.isEmpty
                                               ? "先装平台插件"
                                               : "全平台合并搜索", m) {
                                goPage(.search)
                            }
                            optionEntryRow(icon: "square.stack", title: "专辑",
                                           sub: player.album, m) {
                                goPage(.album)
                            }
                            optionEntryRow(
                                icon: "list.bullet", title: "播放列表",
                                sub: player.queue.isEmpty
                                    ? "队列是空的"
                                    : "共 \(player.queue.count) 首", m) {
                                listTab = .queue
                                goPage(.playlist)
                            }
                            optionEntryRow(
                                icon: "music.note.list", title: "我的歌单",
                                sub: sourceIDs.isEmpty
                                    ? "先装平台插件" : "登录后加载个人歌单",
                                m) {
                                listTab = .playlists
                                goPage(.playlist)
                            }
                            optionEntryRow(
                                icon: "puzzlepiece.extension", title: "插件",
                                sub: updateCount > 0
                                    ? "有 \(updateCount) 个插件可更新"
                                    : "内置插件源 · 点安装", m) {
                                goPage(.plugin)
                            }
                        }

                        VStack(alignment: .leading, spacing: 8 * m.s) {
                            optionSectionTitle("平台", m)
                            if sourceIDs.isEmpty {
                                Text("还没装平台插件,进插件页安装网易云/QQ音乐/酷狗等。")
                                    .font(.system(size: 14 * m.s))
                                    .foregroundStyle(sub)
                            } else {
                                ScrollView(.horizontal,
                                           showsIndicators: false) {
                                HStack(spacing: 8 * m.s) {
                                    ForEach(sourceIDs, id: \.self) { src in
                                        Text(IDMusicHost.shared
                                            .sourceName(src))
                                            .font(.system(size: 13 * m.s,
                                                          weight: .semibold))
                                            .foregroundStyle(green)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(chipBg,
                                                        in: Capsule())
                                            .lineLimit(1)
                                    }
                                }
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 8 * m.s) {
                            optionSectionTitle("接下来", m)
                            if nextUp.isEmpty {
                                Text(currentMode == .shuffle
                                     ? "随机播放,下一首随机"
                                     : "队列里没有下一首")
                                    .font(.system(size: 14 * m.s))
                                    .foregroundStyle(sub)
                                    .padding(.vertical, 4)
                            } else {
                                ForEach(nextUp, id: \.offset) { item in
                                    songRowButton(item.song) {
                                        player.play(queue: player.queue,
                                                    startAt: item.offset)
                                        withAnimation(
                                            reduceMotion
                                                ? .easeOut(duration: 0.15)
                                                : DawnMotion.spring) {
                                            showOptions = false
                                        }
                                    }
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

    private func goPage(_ p: Page) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                   : DawnMotion.spring) {
            showOptions = false
            page = p
        }
    }

    private var nextUp: [(offset: Int, song: IDMJSON)] {
        guard player.index >= 0 else {
            return Array(player.queue.enumerated().prefix(3))
                .map { (offset: $0.offset, song: $0.element) }
        }
        switch currentMode {
        case .repeatOne:
            // 单曲循环接下来就是本曲重播。
            return player.current.map {
                [(offset: player.index, song: $0)]
            } ?? []
        case .shuffle:
            return []   // 随机下一首不预定,面板显示随机提示
        case .sequential:
            return Array(player.queue.enumerated()
                .dropFirst(player.index + 1).prefix(3))
                .map { (offset: $0.offset, song: $0.element) }
        case .repeatAll:
            var rest = Array(player.queue.enumerated()
                .dropFirst(player.index + 1))
            if rest.count < 3 {
                rest += Array(player.queue.enumerated()
                    .filter { $0.offset != player.index })
            }
            return Array(rest.prefix(3))
                .map { (offset: $0.offset, song: $0.element) }
        }
    }

    private func optionSectionTitle(_ title: String,
                                    _ m: PlayerMetrics) -> some View {
        Text(title)
            .font(.system(size: 13 * m.s, weight: .bold))
            .foregroundStyle(sub)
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
                        .font(.system(size: 12 * m.s))
                        .foregroundStyle(self.sub)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer()
                optionSwitch(on: on, m)
            }
            .padding(.horizontal, 14).padding(.vertical, 11 * m.s)
            .background(green.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: 18,
                                             style: .continuous))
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
                            .font(.system(size: 12 * m.s))
                            .foregroundStyle(self.sub)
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
                        in: RoundedRectangle(cornerRadius: 18,
                                             style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(DawnPressStyle())
    }

    // MARK: 子页(专辑/播放列表/搜歌/插件,旧版行样式)

    private func isCurrentSong(_ song: IDMJSON) -> Bool {
        guard let cur = player.current else { return false }
        return IDMusicPlayer.songKey(song) == IDMusicPlayer.songKey(cur)
    }
    private func songRowButton(_ song: IDMJSON,
                               action: @escaping () -> Void) -> some View {
        let current = isCurrentSong(song)
        return Button(action: action) {
            HStack(spacing: 12) {
                coverImage(url: song["coverUrl"] as? String,
                           size: 44, shadow: false)
                VStack(alignment: .leading, spacing: 3) {
                    Text(song["title"] as? String ?? "")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(ink).lineLimit(1)
                    Text(IDMusicPlayer.artistText(song).isEmpty
                         ? "未知歌手" : IDMusicPlayer.artistText(song))
                        .font(.system(size: 13)).foregroundStyle(sub)
                        .lineLimit(1)
                    if let src = song["source"] as? String, !src.isEmpty {
                        Text(IDMusicHost.shared.sourceName(src))
                            .font(.system(size: 11)).foregroundStyle(sub)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if current {
                    Image(systemName: player.isPlaying
                          ? "waveform" : "pause.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(green)
                        .accessibilityLabel("正在播放")
                }
                Text(fmt(((song["durationMs"] as? NSNumber)?
                    .doubleValue ?? 0) / 1000))
                    .font(.system(size: 13)).foregroundStyle(sub)
            }
            .padding(.horizontal, current ? 10 : 0)
            .padding(.vertical, current ? 6 : 0)
            .background(current ? green.opacity(0.12) : .clear,
                        in: RoundedRectangle(cornerRadius: 14,
                                             style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(DawnPressStyle())
        .accessibilityAddTraits(current ? .isSelected : [])
    }

    /// 本专辑歌曲:只列与当前曲同专辑的,当前曲高亮。
    private var albumSongs: [(offset: Int, song: IDMJSON)] {
        let album = player.album.trimmingCharacters(in: .whitespaces)
        guard !album.isEmpty else {
            return player.current.map { [(player.index, $0)] } ?? []
        }
        let rows = player.queue.enumerated().filter {
            IDMusicPlayer.albumText($0.element)
                .trimmingCharacters(in: .whitespaces)
                .caseInsensitiveCompare(album) == .orderedSame
        }.map { (offset: $0.offset, song: $0.element) }
        return rows.isEmpty
            ? (player.current.map { [(player.index, $0)] } ?? []) : rows
    }
    private var albumPage: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                styledCover(url: coverPic, size: 240,
                            style: .square, angle: 0)
                VStack(spacing: 4) {
                    Text(player.album.isEmpty ? "未知专辑" : player.album)
                        .font(.system(size: 20, weight: .bold))
                        .multilineTextAlignment(.center)
                    Text(player.artist.isEmpty ? "未知歌手" : player.artist)
                        .font(.system(size: 15)).foregroundStyle(sub)
                }
                if albumSongs.isEmpty {
                    Text("队列里没有这张专辑的歌")
                        .font(.system(size: 14)).foregroundStyle(sub)
                } else {
                    LazyVStack(spacing: 14) {
                        ForEach(albumSongs, id: \.offset) { item in
                            songRowButton(item.song) {
                                // 专辑内播放:队列换成本专辑曲目。
                                let start = albumSongs.firstIndex {
                                    $0.offset == item.offset
                                } ?? 0
                                player.play(
                                    queue: albumSongs.map(\.song),
                                    startAt: start)
                                page = .player
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 16)
        }
    }

    /// 平台行:名称 + 登录/账号 + 加载歌单。登录按插件能力:
    /// 扫码型弹二维码,网页型弹登录页,不支持的不显示登录。
    @ViewBuilder
    private func sourceRow(_ src: String) -> some View {
        // authKind/能力在 refreshPlugins 预载,不在 View body 建 runtime。
        let kind = authKinds[src] ?? .none
        let nickname = IDMusicHost.shared.loggedInNickname(sourceID: src)
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(IDMusicHost.shared.sourceName(src))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(ink)
                if kind == .none {
                    Text("该插件不支持登录")
                        .font(.system(size: 12)).foregroundStyle(sub)
                } else if let nickname {
                    Text(nickname)
                        .font(.system(size: 12)).foregroundStyle(sub)
                        .lineLimit(1)
                }
                if let c = caps[src], c["playlistDetail"] == false
                    || c["lyrics"] == false {
                    Text([c["playlistDetail"] == false ? "不支持打开歌单" : "",
                          c["lyrics"] == false ? "无歌词" : ""]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.system(size: 11)).foregroundStyle(sub)
                }
            }
            Spacer()
            if kind != .none {
                if nickname != nil {
                    Button("退出") {
                        Task {
                            await IDMusicHost.shared.logout(sourceID: src)
                            authTick += 1
                            if playlistSource == src { playlists = [] }
                            message = "已退出\(IDMusicHost.shared.sourceName(src))"
                        }
                    }
                    .font(.system(size: 13)).foregroundStyle(sub)
                    .buttonStyle(DawnPressStyle())
                } else {
                    Button(busy == "login-\(src)" ? "登录中" : "登录") {
                        Task { await startLogin(src, kind: kind) }
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(accentInk)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(green, in: Capsule())
                    .buttonStyle(DawnPressStyle())
                    .disabled(busy == "login-\(src)")
                }
            }
            Button(busy == src ? "加载中" : "加载歌单") {
                Task { await loadPlaylists(src) }
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(green)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(green.opacity(0.10), in: Capsule())
            .buttonStyle(DawnPressStyle())
            .disabled(busy == src)
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(green.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 18,
                                         style: .continuous))
        .id("\(src)-\(authTick)")
    }

    /// 扫码登录弹窗:二维码 + 提示 + 状态,轮询 checkLogin。
    private var qrSheet: some View {
        VStack(spacing: 16) {
            Text("登录\(IDMusicHost.shared.sourceName(qrSource))")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(ink)
            if let image = qrImage(qrURL) {
                Image(uiImage: image)
                    .interpolation(.none).resizable()
                    .frame(width: 220, height: 220)
                    .padding(12)
                    .background(.white,
                                in: RoundedRectangle(cornerRadius: 20,
                                                     style: .continuous))
            } else {
                ProgressView().frame(width: 220, height: 220)
            }
            Text(qrPrompt.isEmpty ? "请使用对应 App 扫码并确认登录"
                                  : qrPrompt)
                .font(.system(size: 14)).foregroundStyle(sub)
                .multilineTextAlignment(.center)
            Text(qrStatus)
                .font(.system(size: 13)).foregroundStyle(sub)
            HStack(spacing: 12) {
                Button("取消") { closeQr() }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(ink)
                    .padding(.horizontal, 22).padding(.vertical, 10)
                    .background(green.opacity(0.10), in: Capsule())
                    .buttonStyle(DawnPressStyle())
                if qrStatus.contains("过期") || qrStatus.contains("失败") {
                    Button("刷新二维码") {
                        Task { await openQr(qrSource) }
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(accentInk)
                    .padding(.horizontal, 22).padding(.vertical, 10)
                    .background(green, in: Capsule())
                    .buttonStyle(DawnPressStyle())
                }
            }
        }
        .padding(28)
        .presentationDetents([.medium])
    }

    private func qrImage(_ text: String) -> UIImage? {
        guard !text.isEmpty,
              let filter = CIFilter(name: "CIQRCodeGenerator") else {
            return nil
        }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(
            by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cg = CIContext().createCGImage(scaled,
                                                 from: scaled.extent)
        else { return nil }
        return UIImage(cgImage: cg)
    }

    private var playlistPage: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach([("队列", ListTab.queue),
                         ("我的歌单", ListTab.playlists),
                         ("收藏", ListTab.favorites)], id: \.0) { item in
                    let on = listTab == item.1
                    Button {
                        withAnimation(reduceMotion ? .easeOut(duration: 0.15)
                                                   : DawnMotion.spring) {
                            listTab = item.1
                        }
                    } label: {
                        Text(item.0)
                            .font(.system(size: 14,
                                          weight: on ? .bold : .medium))
                            .foregroundStyle(on ? accentInk : ink)
                            .padding(.horizontal, 16).padding(.vertical, 8)
                            .background(on ? green : green.opacity(0.12),
                                        in: Capsule())
                    }
                    .buttonStyle(DawnPressStyle())
                }
                Spacer()
                if listTab == .queue, !player.queue.isEmpty {
                    Menu {
                        Button("按歌名排序") {
                            player.sortQueue(byTitle: true)
                        }
                        Button("按歌手排序") {
                            player.sortQueue(byTitle: false)
                        }
                        Button("清空队列", role: .destructive) {
                            player.clearQueue()
                            message = "队列已清空"
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 18))
                            .foregroundStyle(green)
                    }
                    .accessibilityLabel("队列管理")
                }
            }
            .padding(.horizontal, 28)
            if !message.isEmpty {
                Text(message).font(.system(size: 13))
                    .foregroundStyle(sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28)
            }
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 14) {
                    switch listTab {
                    case .queue:
                        if player.queue.isEmpty {
                            Text("队列是空的,去搜歌")
                                .font(.system(size: 14))
                                .foregroundStyle(sub)
                        }
                        ForEach(Array(player.queue.enumerated()),
                                id: \.offset) { i, song in
                            songRowButton(song) {
                                player.play(queue: player.queue, startAt: i)
                                page = .player
                            }
                            .contextMenu {
                                Button(player.isFavorite
                                       && isCurrentSong(song)
                                       ? "取消收藏" : "收藏") {
                                    player.toggleFavorite(song: song)
                                }
                                Button("从队列删除", role: .destructive) {
                                    player.removeFromQueue(at: i)
                                }
                            }
                        }
                    case .playlists:
                        if sourceIDs.isEmpty {
                            Text("先到插件页安装平台插件")
                                .font(.system(size: 14))
                                .foregroundStyle(sub)
                        }
                        ForEach(sourceIDs, id: \.self) { src in
                            sourceRow(src)
                        }
                        ForEach(Array(playlists.enumerated()),
                                id: \.offset) { _, pl in
                            Button {
                                Task { await openPlaylist(pl) }
                            } label: {
                                // 防连点在 openPlaylist 内守卫
                                HStack(spacing: 12) {
                                    coverImage(
                                        url: pl["coverUrl"] as? String
                                            ?? pl["cover"] as? String,
                                        size: 44, shadow: false)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(pl["title"] as? String
                                             ?? pl["name"] as? String
                                             ?? "歌单")
                                            .font(.system(size: 15,
                                                          weight: .medium))
                                            .foregroundStyle(ink)
                                            .lineLimit(1)
                                        Text(IDMusicHost.shared
                                            .sourceName(playlistSource))
                                            .font(.system(size: 13))
                                            .foregroundStyle(sub)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13,
                                                      weight: .semibold))
                                        .foregroundStyle(sub)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(DawnPressStyle())
                        }
                    case .favorites:
                        if player.favoriteSongs.isEmpty {
                            Text("还没有收藏,在播放选项里收藏歌曲")
                                .font(.system(size: 14)).foregroundStyle(sub)
                        }
                        ForEach(Array(player.favoriteSongs.enumerated()),
                                id: \.offset) { i, song in
                            songRowButton(song) {
                                player.play(
                                    queue: player.favoriteSongs, startAt: i)
                                page = .player
                            }
                            .contextMenu {
                                Button("取消收藏", role: .destructive) {
                                    player.toggleFavorite(song: song)
                                    message = "已取消收藏"
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 28).padding(.vertical, 8)
            }
        }
        .padding(.top, 8)
    }

    /// 歌单详情独立页:与搜歌结果数组分离,不互相覆盖。
    private var playlistDetailPage: some View {
        VStack(spacing: 12) {
            if !message.isEmpty {
                Text(message).font(.system(size: 13))
                    .foregroundStyle(sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28)
            }
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 14) {
                    if detailSongs.isEmpty {
                        Text("这个歌单是空的")
                            .font(.system(size: 14)).foregroundStyle(sub)
                    }
                    ForEach(Array(detailSongs.enumerated()),
                            id: \.offset) { i, song in
                        songRowButton(song) {
                            player.play(queue: detailSongs, startAt: i)
                            page = .player
                        }
                    }
                }
                .padding(.horizontal, 28).padding(.vertical, 8)
            }
        }
        .padding(.top, 8)
    }

    private var searchPage: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                TextField("搜歌名 / 歌手", text: $query)
                    .font(.system(size: 15))
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .background(green.opacity(0.10), in: Capsule())
                    .onSubmit { Task { await search() } }
                Button {
                    Task { await search() }
                } label: {
                    Text(busy == "search" ? "搜索中" : "搜索")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(accentInk)
                        .padding(.horizontal, 18).padding(.vertical, 11)
                        .background(green, in: Capsule())
                }
                .buttonStyle(DawnPressStyle())
                .disabled(busy == "search")
            }
            .padding(.horizontal, 28)
            if !message.isEmpty {
                Text(message).font(.system(size: 13))
                    .foregroundStyle(sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28)
            }
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 14) {
                    if results.isEmpty, busy != "search" {
                        Text(sourceIDs.isEmpty
                             ? "还没装插件,先到插件页安装"
                             : "输入歌名或歌手搜索,全平台合并结果")
                            .font(.system(size: 14)).foregroundStyle(sub)
                    }
                    ForEach(Array(results.enumerated()),
                            id: \.offset) { i, song in
                        songRowButton(song) {
                            player.play(queue: results, startAt: i)
                            page = .player
                        }
                    }
                    if searchHasMore, !results.isEmpty {
                        Button(busy == "searchMore"
                               ? "加载中…" : "加载更多") {
                            Task { await searchMore() }
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(green)
                        .disabled(busy == "searchMore")
                    }
                }
                .padding(.horizontal, 28).padding(.vertical, 8)
            }
        }
        .padding(.top, 8)
    }

    private var pluginPage: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                TextField("添加插件源地址 https://…/index.json",
                          text: $newSourceURL)
                    .font(.system(size: 13))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(green.opacity(0.10), in: Capsule())
                Button(busy == "addSource" ? "添加中" : "添加源") {
                    Task { await addCustomSource() }
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(accentInk)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(green, in: Capsule())
                .buttonStyle(DawnPressStyle())
                .disabled(busy == "addSource"
                          || newSourceURL.trimmingCharacters(
                            in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 28)
            if entries.isEmpty {
                Button("插件源拉取失败,点此重试") {
                    Task {
                        busy = "bootstrap"
                        await IDMusicHost.shared.bootstrap()
                        await refreshPlugins()
                        busy = ""
                    }
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(green)
            }
            if !message.isEmpty {
                Text(message).font(.system(size: 13))
                    .foregroundStyle(sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28)
            }
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    ForEach(entries) { entry in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.name)
                                    .font(.system(size: 15,
                                                  weight: .semibold))
                                    .foregroundStyle(ink).lineLimit(1)
                                Text(entry.description ?? entry.version)
                                    .font(.system(size: 12))
                                    .foregroundStyle(sub).lineLimit(2)
                            }
                            Spacer()
                            if installedIDs.contains(entry.id),
                               !IDMusicHost.shared.hasUpdate(entry) {
                                VStack(spacing: 4) {
                                    Text("已安装")
                                        .font(.system(size: 14))
                                        .foregroundStyle(sub)
                                    Button("卸载") {
                                        Task { await uninstall(entry) }
                                    }
                                    .font(.system(size: 12))
                                    .foregroundStyle(.red)
                                    .buttonStyle(DawnPressStyle())
                                }
                            } else {
                                Button {
                                    Task { await install(entry) }
                                } label: {
                                    Text(busy == entry.id ? "安装中"
                                         : installedIDs.contains(entry.id)
                                             ? "更新" : "安装")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(accentInk)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 8)
                                        .background(green, in: Capsule())
                                }
                                .buttonStyle(DawnPressStyle())
                                .disabled(!busy.isEmpty)
                            }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 11)
                        .background(green.opacity(0.10),
                                    in: RoundedRectangle(cornerRadius: 18,
                                                         style: .continuous))
                    }
                }
                .padding(.horizontal, 28).padding(.vertical, 8)
            }
        }
        .padding(.top, 8)
    }

    // MARK: 新宿主逻辑

    private func fmt(_ s: Double) -> String {
        let v = Int(s.isFinite ? max(0, s) : 0)
        if v >= 3600 {
            return String(format: "%d:%02d:%02d",
                          v / 3600, (v % 3600) / 60, v % 60)
        }
        return String(format: "%d:%02d", v / 60, v % 60)
    }

    private func search() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        searchTask?.cancel()
        busy = "search"; message = ""; results = []
        searchOffset = 0; searchHasMore = false
        let task = Task {
            let detailed = await IDMusicHost.shared.searchDetailed(
                q, limit: 20, offset: 0,
                onPartial: { partial in
                    // 增量返回:先到的平台先显示。
                    if !Task.isCancelled { results = partial }
                })
            guard !Task.isCancelled else { return }
            results = detailed.rows
            searchHasMore = detailed.rows.count >= 20
            busy = ""
            if results.isEmpty {
                // 错误分类:超时/未登录/不支持/无结果分开提示。
                message = sourceIDs.isEmpty
                    ? "还没装插件,先到插件页安装"
                    : detailed.errors.isEmpty
                        ? "没搜到,换个关键词"
                        : detailed.errors.joined(separator: ";")
            } else if !detailed.errors.isEmpty {
                message = detailed.errors.joined(separator: ";")
            }
        }
        searchTask = task
        await task.value
    }
    private func searchMore() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty, busy != "searchMore" else { return }
        busy = "searchMore"
        searchOffset += 20
        let detailed = await IDMusicHost.shared.searchDetailed(
            q, limit: 20, offset: searchOffset)
        let merged = IDMusicHost.dedupeSongs(results + detailed.rows)
        searchHasMore = merged.count > results.count
            && detailed.rows.count >= 20
        results = merged
        busy = ""
        if detailed.rows.isEmpty { message = "没有更多了" }
    }

    private func refreshPlugins() async {
        await IDMusicHost.shared.bootstrap()
        // 主备源去重:19 插件不翻倍。
        entries = IDMusicHost.shared.allEntries
            .sorted { $0.name < $1.name }
        installedIDs = Set(IDMusicHost.shared.installed.keys)
        sourceIDs = IDMusicHost.shared.sourceIDs
        updateCount = IDMusicHost.shared.pluginUpdates.count
        // 预载登录类型/能力,View body 不建 runtime。
        for src in sourceIDs {
            authKinds[src] = IDMusicHost.shared.authKind(sourceID: src)
            caps[src] = IDMusicHost.shared.capabilities(sourceID: src)
        }
        let dup = IDMusicHost.shared.duplicateSourceIDs
        if entries.isEmpty {
            message = "插件源拉取失败,检查网络后点重试"
        } else if !dup.isEmpty {
            message = "注意:平台 \(dup.joined(separator: ",")) 被多个插件声明"
        } else if updateCount > 0, message.isEmpty {
            message = "有 \(updateCount) 个插件可更新"
        }
    }

    private func install(_ entry: IDMIndexEntry) async {
        busy = entry.id; message = ""
        do {
            try await IDMusicHost.shared.install(entry)
            message = "\(entry.name) 已安装"
        } catch { message = "安装失败:\(error.localizedDescription)" }
        busy = ""; await refreshPlugins()
    }
    private func uninstall(_ entry: IDMIndexEntry) async {
        busy = entry.id
        await IDMusicHost.shared.uninstall(pluginID: entry.id)
        message = "\(entry.name) 已卸载"
        busy = ""; authTick += 1
        await refreshPlugins()
    }
    private func addCustomSource() async {
        let address = newSourceURL.trimmingCharacters(in: .whitespaces)
        guard address.hasPrefix("http") else {
            message = "插件源地址要以 http 开头"; return
        }
        busy = "addSource"
        do {
            _ = try await IDMusicHost.shared.addSource(address)
            newSourceURL = ""
            message = "插件源已添加"
        } catch {
            message = "添加源失败:\(error.localizedDescription)"
        }
        busy = ""; await refreshPlugins()
    }

    private func loadPlaylists(_ source: String) async {
        // 竞态防错平台:切平台先清旧列表,代次不符的结果丢弃。
        playlistGen += 1
        let gen = playlistGen
        playlistSource = source; busy = source
        playlists = []
        message = "加载\(IDMusicHost.shared.sourceName(source))歌单中…"
        do {
            let rows = try await IDMusicHost.shared
                .userPlaylists(sourceID: source)
            guard gen == playlistGen, playlistSource == source else {
                return
            }
            playlists = rows
            busy = ""
            if playlists.isEmpty {
                let kind = authKinds[source] ?? .none
                let logged = IDMusicHost.shared
                    .loggedInNickname(sourceID: source) != nil
                message = kind == .none
                    ? "该插件不支持登录,换网易/QQ 等插件登录后看歌单"
                    : logged ? "没有歌单" : "还没有歌单,先点登录"
            } else {
                message = ""
            }
        } catch {
            guard gen == playlistGen else { return }
            busy = ""
            message = "歌单加载失败:\(error.localizedDescription)"
        }
    }

    // 宿主统一登录:扫码型弹二维码轮询,网页型弹登录页。
    private func startLogin(_ source: String, kind: IDMAuthKind) async {
        switch kind {
        case .qr:
            await openQr(source)
        case .web:
            guard busy != "login-\(source)" else { return }
            busy = "login-\(source)"; message = ""
            do {
                try await IDMusicHost.shared.webLogin(sourceID: source)
                authTick += 1
                message = "登录成功"
                await loadPlaylists(source)
            } catch {
                message = "登录失败:\(error.localizedDescription),点登录重试"
            }
            busy = ""
        case .none:
            message = "该插件不支持登录,换网易/QQ 等插件"
        }
    }

    private func openQr(_ source: String) async {
        guard !qrOpening else { return }   // 刷新双击只起一条
        qrOpening = true
        defer { qrOpening = false }
        qrGen += 1
        let gen = qrGen
        qrPoll?.cancel()
        // 刷新:旧二维码先服务端取消,再生成新的。
        if !qrSource.isEmpty, !qrKey.isEmpty {
            await IDMusicHost.shared.cancelQr(
                sourceID: qrSource, key: qrKey)
        }
        guard gen == qrGen else { return }
        qrSource = source; qrURL = ""; qrKey = ""
        qrPrompt = ""; qrStatus = "正在生成二维码…"
        do {
            let qr = try await IDMusicHost.shared.createQr(sourceID: source)
            guard gen == qrGen, qrSource == source else { return }
            qrKey = qr["key"] as? String ?? ""
            qrURL = qr["url"] as? String ?? ""
            qrPrompt = qr["prompt"] as? String ?? ""
            qrStatus = "等待扫码…"
            pollQr(source: source, key: qrKey, gen: gen)
        } catch {
            guard gen == qrGen else { return }
            qrStatus = "二维码生成失败:\(error.localizedDescription),点刷新重试"
        }
    }

    private func pollQr(source: String, key: String, gen: Int) {
        qrPoll?.cancel()
        qrPoll = Task {
            let deadline = Date().addingTimeInterval(180)
            var transientFailures = 0
            while !Task.isCancelled, gen == qrGen {
                if Date() > deadline {
                    qrStatus = "二维码已过期,点刷新二维码"
                    return
                }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled || gen != qrGen { return }
                do {
                    let status = try await IDMusicHost.shared
                        .checkLogin(sourceID: source, key: key)
                    transientFailures = 0
                    switch status {
                    case "waiting":
                        qrStatus = "等待扫码…"
                    case "scanned":
                        qrStatus = "已扫码,请在 App 里确认"
                    case "confirmed":
                        qrStatus = "登录成功"
                        authTick += 1
                        // 成功不自发 cancelQr;closeQr 只关弹窗,
                        // 后续加载歌单独立任务不被取消。
                        closeQr(success: true)
                        message = "登录成功"
                        Task { await loadPlaylists(source) }
                        return
                    case "expired":
                        qrStatus = "二维码已过期,点刷新二维码"
                        return
                    default:
                        qrStatus = "等待扫码…"
                    }
                } catch {
                    // 瞬时失败重试 3 次,持续失败才报错。
                    transientFailures += 1
                    if transientFailures >= 3 {
                        qrStatus = "登录失败:\(error.localizedDescription),点刷新重试"
                        return
                    }
                    qrStatus = "网络波动,重试中…"
                }
            }
        }
    }

    private func closeQr(success: Bool = false) {
        qrGen += 1
        qrPoll?.cancel(); qrPoll = nil
        let source = qrSource, key = qrKey
        qrSource = ""; qrKey = ""; qrURL = ""
        if !success, !source.isEmpty, !key.isEmpty {
            Task { await IDMusicHost.shared.cancelQr(
                sourceID: source, key: key) }
        }
    }

    private func openPlaylist(_ pl: IDMJSON) async {
        guard !openingPlaylist else { return }   // 防连点
        openingPlaylist = true
        defer { openingPlaylist = false }
        let source = playlistSource
        message = "打开歌单中…"
        do {
            let songs = try await IDMusicHost.shared.playlistSongs(
                sourceID: source, playlist: pl)
            if songs.isEmpty {
                message = "这个歌单是空的"
                return
            }
            detailSongs = songs
            detailTitle = pl["title"] as? String
                ?? pl["name"] as? String ?? "歌单"
            page = .playlistDetail
            message = "\(detailTitle) 共 \(detailSongs.count) 首,点歌播放"
        } catch {
            message = "歌单打开失败:\(error.localizedDescription)"
        }
    }

    // 封面 6 样式:颜色派生自 green,黑胶/粒子/圆形播放时转。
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
            .rotationEffect(.degrees(angle))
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
                                    url: coverPic,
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
            if let url, !url.isEmpty {
                DawnCoverView(pic: url) {
                    coverPlaceholder(size: size)
                }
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

}
