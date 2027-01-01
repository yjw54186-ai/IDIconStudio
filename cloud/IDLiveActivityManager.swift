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

    private static var pausedSince: Date?
    private static var nextRetryAt = Date.distantPast
    private static var updateChain: Task<Void, Never>?

    /// stateJSON tick/进后台/按钮通知统一入口:有曲启动或更新
    /// 活动,无曲/播完/失败结束。同步键节流,每秒 tick 不刷活动。
    /// 锁屏双卡收尾:冷启动暂停态不新建卡(只更新已有)、暂停
    /// 超 10 分钟过期清理、播完/失败立即结束、重复活动只留一。
    static func sync(stateJSON: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            return
        }
        let activities = Activity<IDPlayerActivityAttributes>.activities
        // 重复活动清理:只保留最新一张,其余结束。
        if activities.count > 1 {
            for extra in activities.dropFirst() {
                Task { await extra.end(nil, dismissalPolicy: .immediate) }
            }
        }
        guard let data = stateJSON.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data)
                as? [String: Any],
              let title = obj["title"] as? String, !title.isEmpty else {
            if stateJSON.isEmpty { endExistingActivities() }
            return
        }
        let artist = obj["artist"] as? String ?? ""
        let album = obj["album"] as? String ?? ""
        let playing = obj["playing"] as? Bool ?? false
        let ended = obj["ended"] as? Bool ?? false
        let cover = obj["cover"] as? String
        var coverData = obj["coverData"] as? String
        // 状态总限 4KB:封面数据过大就丢数据只留 URL,防更新被拒。
        if let cd = coverData, cd.count > 2600 { coverData = nil }
        let pos = obj["pos"] as? Double ?? 0
        let dur = obj["dur"] as? Double ?? 0
        let lyric = obj["lyric"] as? String
        let favorite = obj["favorite"] as? Bool
        if ended {
            endExistingActivities()
            return
        }
        if playing {
            pausedSince = nil
        } else if pausedSince == nil {
            pausedSince = Date()
        }
        // 冷启动不造暂停卡:无已有活动且没在播,不新建。
        if activities.isEmpty, !playing { return }
        // 暂停过期清理:暂停超 10 分钟结束活动,不长期占锁屏。
        if !playing, let since = pausedSince,
           Date().timeIntervalSince(since) > 600 {
            endExistingActivities()
            return
        }
        // 同步键含时长/封面/seek:进度 5 秒分桶(暂停时精确到秒,
        // seek 后岛上进度立刻对齐),封面用 URL+数据长度防碰撞。
        let posBucket = playing ? Int(pos / 5) : Int(pos)
        let key = [obj["songKey"] as? String ?? title, artist, album,
                   playing ? "1" : "0",
                   cover ?? "-",
                   coverData.map { String($0.count) } ?? "-",
                   lyric ?? "", favorite == true ? "1" : "0",
                   String(Int(dur)), String(posBucket)]
            .joined(separator: "|")
        guard key != lastSyncKey else { return }
        // request 失败退避:失败后 30 秒内不重试,不每 tick 刷。
        if activities.isEmpty, Date() < nextRetryAt { return }
        lastSyncKey = key
        let state = IDPlayerActivityAttributes.ContentState(
            title: title, artist: artist, isPlaying: playing,
            coverURL: cover, coverData: coverData,
            pos: pos, dur: dur, lyric: lyric, favorite: favorite,
            waveformColor: waveformColor(fromCoverData: coverData))
        let stale = playing && dur > pos
            ? Date().addingTimeInterval(dur - pos + 120)
            : Date().addingTimeInterval(600)
        let content = ActivityContent(state: state, staleDate: stale)
        if let activity = activities.first {
            // 并发有序:更新串行排队,后到状态不被先到覆盖。
            let previous = updateChain
            updateChain = Task {
                await previous?.value
                await activity.update(content)
            }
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
                nextRetryAt = Date().addingTimeInterval(30)
            }
        }
    }

    static func endExistingActivities() {
        lastSyncKey = ""
        pausedSince = nil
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
