import ActivityKit
import Foundation
import UIKit

// 灵动岛点按进应用(2027-01-01 用户定案):系统 Now Playing 岛
// 点按/长按都只展开,App 无法改;只有 Live Activity 紧凑态
// Link 能做到点按进播放器、长按展开。故恢复实时活动启动链,
// 紧凑左封面/右波形/最小态均为 Link(idstudio://player)。
// 代价:锁屏实时活动卡与系统播放卡可能并存(系统行为)。
@MainActor
enum IDLiveActivityManager {
    private static var lastSyncKey = ""

    static var hasExistingActivity: Bool {
        !Activity<IDPlayerActivityAttributes>.activities.isEmpty
    }

    /// stateJSON tick/进后台/按钮通知统一入口:有曲启动或更新
    /// 活动,无曲结束。同步键节流,每秒 tick 不刷活动。
    static func sync(stateJSON: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled,
              let data = stateJSON.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data)
                as? [String: Any],
              let title = obj["title"] as? String, !title.isEmpty else {
            if stateJSON.isEmpty { endExistingActivities() }
            return
        }
        let artist = obj["artist"] as? String ?? ""
        let playing = obj["playing"] as? Bool ?? false
        let cover = obj["cover"] as? String
        let coverData = obj["coverData"] as? String
        let pos = obj["pos"] as? Double ?? 0
        let dur = obj["dur"] as? Double ?? 0
        let lyric = obj["lyric"] as? String
        let favorite = obj["favorite"] as? Bool
        // 进度按 5 秒分桶进同步键:展开态进度条靠 timerInterval
        // 系统推进,不必每秒 update。
        let key = [title, artist, playing ? "1" : "0",
                   coverData.map { String($0.count) } ?? "-",
                   lyric ?? "", favorite == true ? "1" : "0",
                   String(Int(pos / 5))].joined(separator: "|")
        guard key != lastSyncKey else { return }
        lastSyncKey = key
        let state = IDPlayerActivityAttributes.ContentState(
            title: title, artist: artist, isPlaying: playing,
            coverURL: cover, coverData: coverData,
            pos: pos, dur: dur, lyric: lyric, favorite: favorite,
            waveformColor: waveformColor(fromCoverData: coverData))
        let content = ActivityContent(state: state, staleDate: nil)
        if let activity = Activity<IDPlayerActivityAttributes>
            .activities.first {
            Task { await activity.update(content) }
        } else {
            do {
                _ = try Activity.request(
                    attributes: IDPlayerActivityAttributes(),
                    content: content, pushType: nil)
                NSLog("[IDLiveActivity] started tap-to-player")
            } catch {
                NSLog("[IDLiveActivity] start failed: %@",
                      String(describing: error))
                lastSyncKey = ""
            }
        }
    }

    static func endExistingActivities() {
        lastSyncKey = ""
        for activity in Activity<IDPlayerActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// 波形主色:封面缩 16px 分桶,数量×(0.3+饱和度)选主导彩色。
    private static func waveformColor(fromCoverData b64: String?) -> String? {
        guard let b64, let data = Data(base64Encoded: b64),
              let image = UIImage(data: data)?.cgImage else { return nil }
        let side = 16
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(
            data: &pixels, width: side, height: side, bitsPerComponent: 8,
            bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        var buckets: [Int: (count: Int, r: Int, g: Int, b: Int)] = [:]
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Int(pixels[i]), g = Int(pixels[i + 1]),
                b = Int(pixels[i + 2])
            let key = (r >> 5) << 6 | (g >> 5) << 3 | (b >> 5)
            var bucket = buckets[key] ?? (0, 0, 0, 0)
            bucket.count += 1; bucket.r += r; bucket.g += g; bucket.b += b
            buckets[key] = bucket
        }
        var best: (score: Double, r: Int, g: Int, b: Int)?
        for bucket in buckets.values {
            let r = bucket.r / bucket.count, g = bucket.g / bucket.count,
                b = bucket.b / bucket.count
            let mx = max(r, g, b), mn = min(r, g, b)
            guard mx > 40, mn < 235 else { continue }
            let saturation = mx == 0 ? 0 : Double(mx - mn) / Double(mx)
            let score = Double(bucket.count) * (0.3 + saturation)
            if best == nil || score > best!.score {
                best = (score, r, g, b)
            }
        }
        guard let best else { return nil }
        var r = Double(best.r) / 255, g = Double(best.g) / 255,
            b = Double(best.b) / 255
        let mx = max(r, g, b)
        if mx > 0, mx < 0.72 { let f = 0.72 / mx; r *= f; g *= f; b *= f }
        return String(format: "#%02X%02X%02X",
                      Int(min(r, 1) * 255), Int(min(g, 1) * 255),
                      Int(min(b, 1) * 255))
    }
}
