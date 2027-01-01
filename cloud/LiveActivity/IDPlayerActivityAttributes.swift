import ActivityKit
import Foundation
struct IDPlayerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        var isPlaying: Bool
        // 专辑封面 URL(compact 右侧/minimal 显示);可选型兼容旧活动
        // 状态解码(无此键时为 nil,不抛错)。
        var coverURL: String?
    }
}
