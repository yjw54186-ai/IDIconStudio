import ActivityKit
import AppIntents
import Foundation
struct IDPlayerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        var isPlaying: Bool
        var coverURL: String?
        // 主 App 下载压小的封面 JPEG base64(≤约2.4KB,状态总限4KB内)。
        // Widget 扩展里 AsyncImage 网络加载不可靠,改数据直达。
        var coverData: String?
        // 真实进度/歌词行/收藏态(可选兼容旧活动)
        var pos: Double?
        var dur: Double?
        var lyric: String?
        var favorite: Bool?
        // 封面主色 "#RRGGBB":波形按专辑封面渲染(黄封面黄波形),
        // 主 App 提取随状态传;取不到为 nil,扩展侧回退系统灰/黄。
        var waveformColor: String?
    }
}
// 锁屏/灵动岛真控制:LiveActivityIntent 在主 App 进程执行,
// 发通知由 IDMusicBridge 观察者接 PlayerService(扩展不链 Coda)。
enum IDPlayerIntentAction {
    static let notification = Notification.Name("id.player.intent")
    static func post(_ action: String) {
        // 冷启动时观察者可能未装:先按类名直达 IDMusicBridge 对应方法,
        // 再发通知同步状态(观察者重复执行同动作会双跳,故直达成功
        // 只发 sync 通知,不发动作通知)。
        let selectors = ["toggle": "toggle", "next": "next", "prev": "prev",
                         "favorite": "toggleFavorite", "airplay": "presentFromURL"]
        if let name = selectors[action],
           let cls = NSClassFromString("IDMusicBridge") as? NSObject.Type {
            cls.perform(Selector(name))
            NotificationCenter.default.post(
                name: notification, object: nil, userInfo: ["action": "sync"])
            return
        }
        NotificationCenter.default.post(
            name: notification, object: nil, userInfo: ["action": action])
    }
}
struct IDPlayerToggleIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "播放/暂停"
    func perform() async throws -> some IntentResult {
        IDPlayerIntentAction.post("toggle"); return .result()
    }
}
struct IDPlayerNextIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "下一首"
    func perform() async throws -> some IntentResult {
        IDPlayerIntentAction.post("next"); return .result()
    }
}
struct IDPlayerPrevIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "上一首"
    func perform() async throws -> some IntentResult {
        IDPlayerIntentAction.post("prev"); return .result()
    }
}
struct IDPlayerFavoriteIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "收藏"
    func perform() async throws -> some IntentResult {
        IDPlayerIntentAction.post("favorite"); return .result()
    }
}
struct IDPlayerAirPlayIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "AirPlay"
    // 系统不许扩展直接弹路由选择器:打开 App 播放页,用页内 AirPlay 钮选。
    static var openAppWhenRun: Bool = true
    func perform() async throws -> some IntentResult {
        IDPlayerIntentAction.post("airplay"); return .result()
    }
}
