import ActivityKit
import Foundation
@MainActor
enum IDLiveActivityManager {
    private static var activity: Activity<IDPlayerActivityAttributes>?
    private static var lastKey = ""
    private static var lastSync = Date.distantPast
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
        let state = IDPlayerActivityAttributes.ContentState(
            title: title,
            artist: obj["artist"] as? String ?? "",
            isPlaying: obj["playing"] as? Bool ?? obj["isPlaying"] as? Bool ?? false,
            coverURL: obj["cover"] as? String)
        // tick 每秒都来:同状态 5 秒内不重复 update,状态变立刻同步。
        // build430 只在进后台同步一次,岛上常是系统 Now Playing,
        // 点按只回 App 不带 widgetURL,故日志无跳转记录。
        let key = "\(title)|\(state.artist)|\(state.isPlaying)|\(state.coverURL ?? "")"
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
    private static func endAll() {
        lastKey = ""
        activity = nil
        for a in Activity<IDPlayerActivityAttributes>.activities {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
