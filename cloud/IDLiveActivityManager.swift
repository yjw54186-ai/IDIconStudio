import ActivityKit
import Foundation

// 用户决定(2027-01-01):隐藏实时活动,只留系统播放卡。
// 本管理器不再启动/更新 Live Activity,只负责把旧版本遗留的
// 活动立即结束;锁屏/控制中心/灵动岛全部走系统 Now Playing
// (MPNowPlayingInfoCenter 发布链不受影响,封面/标题/控制照常)。
// Widget 扩展与属性类型保留在包内,只是不再被启动。
@MainActor
enum IDLiveActivityManager {
    private static var didLogHidden = false

    static var hasExistingActivity: Bool {
        !Activity<IDPlayerActivityAttributes>.activities.isEmpty
    }

    /// 旧 sync 入口保留给现有调用方(tick/进后台/按钮通知):
    /// 不解析状态、不请求新活动,只清理遗留活动。
    static func sync(stateJSON: String) {
        endExistingActivities()
    }

    /// 立即结束全部已有活动(升级前启动的旧活动也在内)。
    /// tick 每秒都会走到这里,无活动时直接返回,不刷日志。
    static func endExistingActivities() {
        let existing = Activity<IDPlayerActivityAttributes>.activities
        guard !existing.isEmpty else { return }
        if !didLogHidden {
            didLogHidden = true
            NSLog("[IDLiveActivity] hidden: ending %d existing, system Now Playing only",
                  existing.count)
        }
        for activity in existing {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
