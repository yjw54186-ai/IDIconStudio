import ActivityKit
import Foundation
import UIKit
@MainActor
enum IDLiveActivityManager {
    private static var activity: Activity<IDPlayerActivityAttributes>?
    private static var lastKey = ""
    private static var lastSync = Date.distantPast
    private static var lastState: IDPlayerActivityAttributes.ContentState?
    private static var coverCache: [String: String] = [:]
    // 封面主色缓存;空串=已提取但无可用主色,不重复下载
    private static var colorCache: [String: String] = [:]
    private static var coverFetching: Set<String> = []
    private static let launchedAt = Date()
    static var hasExistingActivity: Bool {
        activity != nil || !Activity<IDPlayerActivityAttributes>.activities.isEmpty
    }
    static func sync(stateJSON: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            NSLog("[IDLiveActivity] activities disabled"); return
        }
        guard let data = stateJSON.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = obj["title"] as? String, !title.isEmpty else {
            // 冷启动点岛进来时 Coda 曲目可能尚未恢复,stateJSON 先空;
            // 立刻 endAll 会把正在点的活动杀掉且后续无岛。启动 30s 内
            // 空状态只保留已有活动,真无曲时超时后再清。
            if hasExistingActivity, Date().timeIntervalSince(launchedAt) < 30 { return }
            endAll(); return
        }
        var state = IDPlayerActivityAttributes.ContentState(
            title: title,
            artist: obj["artist"] as? String ?? "",
            isPlaying: obj["playing"] as? Bool ?? obj["isPlaying"] as? Bool ?? false,
            coverURL: obj["cover"] as? String,
            pos: (obj["pos"] as? NSNumber)?.doubleValue,
            dur: (obj["dur"] as? NSNumber)?.doubleValue,
            lyric: obj["lyric"] as? String,
            favorite: obj["favorite"] as? Bool)
        if let cover = state.coverURL, !cover.isEmpty {
            state.coverData = coverCache[cover]
            if let hex = colorCache[cover], !hex.isEmpty {
                state.waveformColor = hex
            }
            if state.coverData == nil || colorCache[cover] == nil {
                fetchCover(cover)
            }
        }
        lastState = state
        // tick 每秒都来:同状态 5 秒内不重复 update,状态变立刻同步。
        // build430 只在进后台同步一次,岛上常是系统 Now Playing,
        // 点按只回 App 不带 widgetURL,故日志无跳转记录。
        let key = "\(title)|\(state.artist)|\(state.isPlaying)|\(state.coverURL ?? "")|\(state.coverData == nil ? 0 : 1)|\(state.waveformColor ?? "")|\(state.lyric ?? "")|\(state.favorite == true)|\(Int(state.pos ?? 0))"
        if key == lastKey, Date().timeIntervalSince(lastSync) < 5 { return }
        lastKey = key; lastSync = Date()
        // 接管已有活动(重装/重启后旧活动还在),多余的结束,防双岛
        if activity == nil {
            activity = Activity<IDPlayerActivityAttributes>.activities.first
        }
        for extra in Activity<IDPlayerActivityAttributes>.activities
        where extra.id != activity?.id {
            Task { await extra.end(nil, dismissalPolicy: .immediate) }
        }
        if let activity {
            Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
        } else {
            do {
                // build433:保持默认 .standard。不要为了藏锁屏白卡改
                // .transient——它在锁屏/收起灵动岛/离开 App 时自动结束
                // 活动,常驻岛和点按跳转会一起没;锁屏卡只能在 Widget
                // 侧压成透明底小胶囊(见 IDPlayerLiveActivityWidget)。
                activity = try Activity.request(
                    attributes: IDPlayerActivityAttributes(),
                    content: ActivityContent(state: state, staleDate: nil))
                NSLog("[IDLiveActivity] requested %@", title)
            } catch {
                NSLog("[IDLiveActivity] request failed %@", "\(error)")
            }
        }
    }
    // 主 App 下载封面压 72px 小 JPEG 随状态传岛上;扩展 AsyncImage
    // 网络加载不可靠(447 右边仍音符),数据直达才稳。状态限 4KB,
    // base64 压到约 2.4KB 内,超限降 48px。
    private static func fetchCover(_ cover: String) {
        guard !coverFetching.contains(cover) else { return }
        coverFetching.insert(cover)
        var candidates = [cover]
        for size in ["300", "512"] {
            let v = cover
                .replacingOccurrences(of: "param=128y128", with: "param=\(size)y\(size)")
                .replacingOccurrences(of: "/128/", with: "/\(size)/")
            if !candidates.contains(v) { candidates.append(v) }
        }
        Task { @MainActor in
            defer { coverFetching.remove(cover) }
            for candidate in candidates {
                guard let url = URL(string: candidate),
                      let (data, response) = try? await URLSession.shared.data(from: url),
                      (response as? HTTPURLResponse).map({ $0.statusCode == 200 }) ?? true,
                      let image = UIImage(data: data) else { continue }
                // 波形色取封面主色,随状态传扩展侧
                let hex = dominantColorHex(image) ?? ""
                colorCache[cover] = hex
                NSLog("[IDLiveActivity] cover color %@", hex.isEmpty ? "none" : hex)
                for side in [72.0, 48.0] {
                    let renderer = UIGraphicsImageRenderer(
                        size: CGSize(width: side, height: side))
                    let small = renderer.image { _ in
                        image.draw(in: CGRect(x: 0, y: 0, width: side, height: side))
                    }
                    for quality in [0.55, 0.4, 0.28] {
                        guard let jpeg = small.jpegData(compressionQuality: quality)
                        else { continue }
                        let b64 = jpeg.base64EncodedString()
                        guard b64.count <= 2400 else { continue }
                        coverCache[cover] = b64
                        NSLog("[IDLiveActivity] cover ok bytes=%d", jpeg.count)
                        if var state = lastState, state.coverURL == cover {
                            state.coverData = b64
                            state.waveformColor = hex.isEmpty ? nil : hex
                            lastState = state
                            lastKey = ""
                            if let activity {
                                await activity.update(
                                    ActivityContent(state: state, staleDate: nil))
                            }
                        }
                        return
                    }
                }
            }
            NSLog("[IDLiveActivity] cover fetch failed %@", cover)
        }
    }
    // 封面主色:缩 32px 分桶,按 数量×(0.3+饱和度) 选最显眼的
    // 主导色(黄封面选黄,不被黑字/白底带偏);过暗提亮保证黑岛/
    // 灰锁屏卡上可见。全灰阶封面返回 nil,扩展侧回退系统灰/黄。
    private static func dominantColorHex(_ image: UIImage) -> String? {
        let side = 32
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: side, height: side))
        let small = renderer.image { _ in
            image.draw(in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        guard let cg = small.cgImage,
              let provider = cg.dataProvider,
              let data = provider.data,
              let bytes = CFDataGetBytePtr(data) else { return nil }
        let bpp = cg.bitsPerPixel / 8
        let bpr = cg.bytesPerRow
        guard bpp >= 3 else { return nil }
        // RGBA/BGRA 由 bitmapInfo 判定,默认 RGBA
        let bgra = cg.bitmapInfo.contains(.byteOrder32Little)
        var buckets: [Int: (count: Int, r: Double, g: Double, b: Double)] = [:]
        for y in 0..<side {
            for x in 0..<side {
                let i = y * bpr + x * bpp
                var r = Double(bytes[i]) / 255
                var g = Double(bytes[i + 1]) / 255
                var b = Double(bytes[i + 2]) / 255
                if bgra { swap(&r, &b) }
                let mx = max(r, g, b), mn = min(r, g, b)
                if mx < 0.06 || mn > 0.96 { continue } // 纯黑/纯白不作主色
                let key = (Int(r * 15) << 8) | (Int(g * 15) << 4) | Int(b * 15)
                var bucket = buckets[key] ?? (0, 0, 0, 0)
                bucket.count += 1; bucket.r += r; bucket.g += g; bucket.b += b
                buckets[key] = bucket
            }
        }
        var best: (score: Double, r: Double, g: Double, b: Double)?
        for bucket in buckets.values {
            let n = Double(bucket.count)
            let r = bucket.r / n, g = bucket.g / n, b = bucket.b / n
            let mx = max(r, g, b), mn = min(r, g, b)
            let saturation = mx <= 0 ? 0 : (mx - mn) / mx
            if saturation < 0.18 { continue } // 灰阶不抢彩色主色
            let score = n * (0.3 + saturation)
            if best == nil || score > best!.score {
                best = (score, r, g, b)
            }
        }
        guard var color = best else { return nil }
        // 提亮:最大分量至少 0.72,深色封面波形在黑岛上也看得清
        let mx = max(color.r, color.g, color.b)
        if mx > 0, mx < 0.72 {
            let scale = 0.72 / mx
            color.r = min(color.r * scale, 1)
            color.g = min(color.g * scale, 1)
            color.b = min(color.b * scale, 1)
        }
        return String(format: "#%02X%02X%02X",
                      Int(color.r * 255), Int(color.g * 255),
                      Int(color.b * 255))
    }
    private static func endAll() {
        lastKey = ""
        lastState = nil
        activity = nil
        for a in Activity<IDPlayerActivityAttributes>.activities {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
