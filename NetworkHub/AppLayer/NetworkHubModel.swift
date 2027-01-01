// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Network
import NetworkExtension
import NetworkHubCore
import Observation
import os

struct HubService: Identifiable, Sendable {
    let name: String
    let endpoint: URL
    var id: String { name }

    static let catalog = [
        ("ChatGPT", "https://chatgpt.com/"), ("OpenAI API", "https://api.openai.com/v1/models"),
        ("Claude", "https://claude.ai/"), ("Anthropic API", "https://api.anthropic.com/v1/models"),
        ("Gemini", "https://gemini.google.com/"), ("Google AI Studio", "https://aistudio.google.com/"),
        ("Microsoft Copilot", "https://copilot.microsoft.com/"), ("Perplexity", "https://www.perplexity.ai/"),
        ("GitHub", "https://github.com/"), ("GitHub Copilot", "https://api.githubcopilot.com/"),
        ("Hugging Face", "https://huggingface.co/"), ("Apple Intelligence", "https://www.apple.com/apple-intelligence/"),
        ("Telegram", "https://telegram.org/"), ("WhatsApp", "https://www.whatsapp.com/"),
        ("YouTube", "https://www.youtube.com/"), ("X", "https://x.com/"),
        ("Discord", "https://discord.com/"), ("Netflix", "https://www.netflix.com/")
    ].compactMap { name, value in URL(string: value).map { HubService(name: name, endpoint: $0) } }
}

@MainActor @Observable
final class NetworkHubModel {
    /// 全 App 只用一个实例:网页桥更新订阅与原生网络中心若各建
    /// 一个,两份资料库快照会互相覆盖落盘、节点计数互相写回旧值。
    static let shared = NetworkHubModel()
    private let vault = NetworkHubVault()
    private let monitor = NWPathMonitor()
    private var task: Task<Void, Never>?
    @ObservationIgnored private var inboxScan: Task<Void, Never>?
    @ObservationIgnored private var rescanInbox = false
    @ObservationIgnored private var changingInbox = false
    @ObservationIgnored private var ipContext = UUID()
    @ObservationIgnored private var currentIPRun: UUID?
    @ObservationIgnored private var didReceivePath = false
    @ObservationIgnored private var vpnObserver: NSObjectProtocol?
    @ObservationIgnored private var enabledNodeProjection: [HubNode]?
    var sharedConfiguration: SharedNetworkInbox.Entry?
    private(set) var nodeLibraryRevision: UInt64 = 0
    private(set) var library = HubLibrary() {
        didSet {
            enabledNodeProjection = nil
            nodeLibraryRevision &+= 1
            // 网页层「网络中心 节点 N 个」读这个计数(资料库加密,
            // 网页拿不到);旧版写死 0,永远显示节点 0 个。
            UserDefaults.standard.set(
                library.subscriptions.lazy.filter(\.enabled).reduce(0) { $0 + $1.nodes.count },
                forKey: "idhub.nodeCount.v1")
        }
    }
    var loaded = false
    var activity: String?
    var progress: String?
    private(set) var canCancelOperation = true
    var error: String?
    var notice: String?
    var serviceResults: [String: HubHTTPResult] = [:]
    var publicIPv4: HubPublicIP?
    var publicIPv6: HubPublicIP?
    var ipCheckedAt: Date?
    var path = "—"
    var pathChanges: [String] = []
    var lastServicesRun: Date?
    var lastIPRun: Date?
    var backupKey: String?
    private(set) var pendingRestore: NetworkHubVault.PreparedRestore?
    private var restorePreviewTicket: UUID?
    private var pendingOpen = false
    /// busy 时被丢弃操作的提示:进行中操作收尾后若没有更新的
    /// notice/error,再显示它,避免提示被成功收尾覆盖吞掉。
    private var pendingBusyNotice: String?
    var protectedExport: URL?
    var changeToken = 0

    var nodes: [HubNode] {
        let subscriptions = library.subscriptions // Observation must track the stored library even on a hit.
        if let enabledNodeProjection { return enabledNodeProjection }
        let projection = subscriptions.lazy.filter(\.enabled).flatMap(\.nodes)
        let result = Array(projection)
        enabledNodeProjection = result
        return result
    }
    var busy: Bool { activity != nil }

    /// The node list keys its task on both query and nodeLibraryRevision.
    /// The old result cannot commit if the source library changed meanwhile.
    func projectNodes(_ query: HubNodeQuery) async throws -> HubNodeListProjection {
        let revision = nodeLibraryRevision
        let subscriptions = library.subscriptions
        let worker = Task.detached(priority: .userInitiated) {
            let trace = CorePerformanceTrace.signposter
            let interval = trace.beginInterval("ProjectHubNodeList", id: trace.makeSignpostID())
            defer { trace.endInterval("ProjectHubNodeList", interval) }
            return try HubNodeListProjection.build(subscriptions: subscriptions, query: query)
        }
        let result = try await withTaskCancellationHandler(operation: { try await worker.value },
                                                          onCancel: { worker.cancel() })
        try Task.checkCancellation()
        guard revision == nodeLibraryRevision else { throw CancellationError() }
        return result
    }

    private func startMonitor() {
        vpnObserver = NotificationCenter.default.addObserver(forName: .NEVPNStatusDidChange, object: nil, queue: .main) { [weak self] _ in
            // The observer is always delivered on the main queue.
            MainActor.assumeIsolated { self?.invalidateIP() }
        }
        monitor.pathUpdateHandler = { [weak self] path in
            let label: String
            if path.status != .satisfied { label = hubText("离线", "Offline") }
            else if path.usesInterfaceType(.wifi) { label = "Wi-Fi" }
            else if path.usesInterfaceType(.cellular) { label = hubText("蜂窝网络", "Cellular") }
            else if path.usesInterfaceType(.wiredEthernet) { label = hubText("以太网", "Ethernet") }
            else { label = hubText("其他网络", "Other network") }
            Task { @MainActor [weak self] in
                guard let self else { return }
                // A new path can still have exactly the same visible label.
                if self.didReceivePath { self.invalidateIP() }
                self.didReceivePath = true
                guard self.path != label else { return }
                self.path = label
                self.pathChanges = Array(([Date().formatted(date: .omitted, time: .standard) + "  " + label] + self.pathChanges).prefix(12))
            }
        }
        monitor.start(queue: DispatchQueue(label: "LilaShift.NetworkHub.Path"))
    }

    deinit {
        inboxScan?.cancel()
        monitor.cancel()
        if let vpnObserver { NotificationCenter.default.removeObserver(vpnObserver) }
    }

    func open() {
        if busy && !loaded {
            // 打开请求不能被正在跑的任务吞掉:等它结束再打开,
            // 否则资料库没加载、节点数一直是 0 且无提示。
            pendingOpen = true
            return
        }
        if loaded {
            // 已打开过但内置订阅缺失(用户未退出内置订阅时),或仍
            // 有订阅 0 节点(首拉失败/切后台被取消/上次打开中途
            // 抛错):每次进网络中心都重试。已退出则不种回来。
            let builtinURL = try? HubSubscriptionParser.subscriptionURL(Self.builtinSubscriptionURL)
            let builtinMissing = !Self.builtinOptedOut && (builtinURL.map { url in
                !library.subscriptions.contains(where: { $0.source == url })
            } ?? false)
            if builtinMissing
                || library.subscriptions.contains(where: { $0.enabled && $0.source != nil && $0.nodes.isEmpty }) {
                perform(hubText("更新订阅", "Refreshing subscriptions"), notifyIfBusy: false) {
                    try await self.ensureBuiltinSubscription()
                    let failures = try await self.refreshSubscriptions(dueOnly: true)
                    self.recordSubUpdateResult(failures: failures)
                    self.reportZeroNodesIfNeeded()
                }
            }
            return
        }
        perform(hubText("读取本地资料", "Loading local data")) {
            let library = try await self.vault.snapshot()
            try Task.checkCancellation()
            self.library = library
            self.cleanTemporaryExports()
            self.startMonitor()
            self.loaded = true
            try? await self.vault.prepareShare()
            self.findSharedConfiguration()
            try await self.purgeRemovedSubscription()
            try await self.ensureBuiltinSubscription()
            await self.migrateWebSubscriptions()
            let failures = try await self.refreshSubscriptions(dueOnly: true)
            self.recordSubUpdateResult(failures: failures)
            self.reportZeroNodesIfNeeded()
        }
    }

    /// 节点为 0 时明说原因方向,不让计数和隧道页一起装没事。
    private func reportZeroNodesIfNeeded() {
        guard loaded, nodes.isEmpty, error == nil else { return }
        let hasSource = library.subscriptions.contains { $0.enabled && $0.source != nil }
        notice = hasSource
            ? hubText("当前节点为 0 个:订阅拉取或解析未成功,请在订阅页点更新重试,或检查网络后重新打开网络中心。",
                      "No nodes yet: the subscription fetch or parse did not succeed. Refresh it on the Subscriptions page or reopen Network Hub.")
            : hubText("当前节点为 0 个:还没有可用订阅,请先导入订阅或手动添加节点。",
                      "No nodes yet: import a subscription or add a node manually.")
    }

    // 用户要求删掉速网云订阅:它不在代码里,是设备上旧订阅库
    // (ce.sub.urls / 旧版 idhub.*)里存的链接,迁移逻辑会把它带进
    // 本资料库。打开时一次性清掉三处存量并打标记,清完之后用户
    // 手动再添加同类订阅不受影响;紫序免费订阅内置不受影响。
    private static let removedSubscriptionPurgeKey = "idhub.purgedSuwangSubscription.v1"

    // 纯函数/常量标 nonisolated:vault.update 的 @Sendable 闭包里引用
    // @MainActor 隔离的静态成员在 Swift 5 模式是警告、Swift 6 是错误。
    private nonisolated static func isRemovedSubscriptionText(_ text: String) -> Bool {
        text.lowercased().contains("suwang") || text.contains("速网云")
    }

    private nonisolated static func isRemovedSubscription(_ subscription: HubSubscription) -> Bool {
        if isRemovedSubscriptionText(subscription.name) { return true }
        if let source = subscription.source,
           isRemovedSubscriptionText(source.host ?? source.absoluteString) { return true }
        return !subscription.nodes.isEmpty
            && subscription.nodes.allSatisfy { isRemovedSubscriptionText($0.host) }
    }

    private func purgeRemovedSubscription() async throws {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.removedSubscriptionPurgeKey) else { return }
        // 网页旧订阅库:删掉匹配链接,迁移就不会再把它带进来。
        if let saved = defaults.stringArray(forKey: "ce.sub.urls") {
            let kept = saved.filter { !Self.isRemovedSubscriptionText($0) }
            if kept.count != saved.count {
                if kept.isEmpty { defaults.removeObject(forKey: "ce.sub.urls") }
                else { defaults.set(kept, forKey: "ce.sub.urls") }
            }
        }
        // 旧版网络中心(idhub.*)存量:订阅、节点、单链接、选中节点。
        if let old = defaults.string(forKey: "idhub.subscriptionURL.v1"),
           Self.isRemovedSubscriptionText(old) {
            defaults.removeObject(forKey: "idhub.subscriptionURL.v1")
        }
        Self.scrubLegacyList(defaults, key: "idhub.subscriptions.v2",
                             fields: ["name", "url"])
        let removedNodeIDs = Self.scrubLegacyList(defaults, key: "idhub.nodes.v1",
                                                  fields: ["name", "host", "configuration"])
        if let selected = defaults.string(forKey: "idhub.selectedNode.v1"),
           removedNodeIDs.contains(selected.lowercased()) {
            defaults.removeObject(forKey: "idhub.selectedNode.v1")
        }
        // 本资料库:已导入的同名/同源订阅整条删掉(含其节点)。
        if library.subscriptions.contains(where: Self.isRemovedSubscription) {
            library = try await vault.update { library in
                library.subscriptions.removeAll(where: Self.isRemovedSubscription)
            }
        }
        defaults.set(true, forKey: Self.removedSubscriptionPurgeKey)
    }

    /// 旧版库是 JSON 数组:按字段文本匹配删行,返回被删行的 id 集合。
    @discardableResult
    private static func scrubLegacyList(_ defaults: UserDefaults, key: String,
                                        fields: [String]) -> Set<String> {
        guard let data = defaults.data(forKey: key),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
        else { return [] }
        var removedIDs: Set<String> = []
        let kept = rows.filter { row in
            let hit = fields.contains { field in
                (row[field] as? String).map(isRemovedSubscriptionText) ?? false
            }
            if hit, let id = row["id"] as? String { removedIDs.insert(id.lowercased()) }
            return !hit
        }
        if kept.count != rows.count {
            if kept.isEmpty { defaults.removeObject(forKey: key) }
            else if let encoded = try? JSONSerialization.data(withJSONObject: kept) {
                defaults.set(encoded, forKey: key)
            }
        }
        return removedIDs
    }

    // 内置订阅:首次打开时种入,6 小时自动更新,首次为空节点,
    // 由 open 的到期刷新拉取解析。用户停用/删除后写 tombstone
    // 持久标记,之后打开、更新、清除全部数据都不再恢复启用或
    // 重新种入;只有用户手动重新启用或重新导入才清除标记。
    // tombstone 只存布尔、不存订阅地址,清除全部数据不删此键。
    private nonisolated static let builtinSubscriptionName = "紫序免费订阅"
    private nonisolated static let builtinOptedOutKey = "idhub.builtinSubscriptionOptedOut.v1"

    private static var builtinOptedOut: Bool {
        UserDefaults.standard.bool(forKey: builtinOptedOutKey)
    }

    private static func setBuiltinOptedOut(_ optedOut: Bool) {
        if optedOut {
            UserDefaults.standard.set(true, forKey: builtinOptedOutKey)
        } else {
            UserDefaults.standard.removeObject(forKey: builtinOptedOutKey)
        }
    }

    /// 是否内置订阅来源(只比对,不把地址写进日志或提示)。
    private static func isBuiltinSource(_ source: URL?) -> Bool {
        guard let source,
              let builtin = try? HubSubscriptionParser.subscriptionURL(builtinSubscriptionURL)
        else { return false }
        return source == builtin
    }
    private static let builtinSubscriptionURL =
        "https://isdbh.xueshanlink.com/api/xueshanlink/68d7cf11b5ce57f9349a61a130c3addd"

    private func ensureBuiltinSubscription() async throws {
        // 用户已停用/删除内置订阅:不恢复启用、不重新种入。
        guard !Self.builtinOptedOut else { return }
        let url = try HubSubscriptionParser.subscriptionURL(Self.builtinSubscriptionURL)
        if let existing = library.subscriptions.first(where: { $0.source == url }) {
            // 旧版本里已被停用的同样视为用户选择:补写 tombstone
            // 后保持停用,不再强制恢复启用,也不改其更新间隔。
            guard existing.enabled else {
                Self.setBuiltinOptedOut(true)
                return
            }
            let generic = ["我的订阅", "已导入节点", "My subscription", "Imported nodes"]
            guard generic.contains(existing.name) else { return }
            library = try await vault.update { library in
                guard let index = library.subscriptions.firstIndex(where: { $0.source == url }) else { return }
                if generic.contains(library.subscriptions[index].name) {
                    library.subscriptions[index].name = Self.builtinSubscriptionName
                }
            }
            return
        }
        var subscription = HubSubscription(name: Self.builtinSubscriptionName, source: url, nodes: [])
        subscription.autoRefreshHours = 6
        let builtin = subscription
        library = try await vault.update { library in
            guard !library.subscriptions.contains(where: { $0.source == url }) else { return }
            library.subscriptions.insert(builtin, at: 0)
        }
    }

    // idstudio 网页旧订阅页把链接存在 UserDefaults ce.sub.urls,只拉取
    // 校验从不解析,与本资料库是两个库:用户在网页添加的订阅在这里
    // 永远看不到。打开时把旧库链接逐条导入本库(真拉取+真解析),
    // 成功或已存在的从旧库移除,避免删掉后又被迁回来;失败的留旧库
    // 下次重试并如实提示,不假装已导入。
    func importWebSubscriptions() {
        // 网页「更新订阅」入口:不管旧库有没有链接都真刷新全部
        // 已启用订阅(内置订阅已退出时不恢复)。未加载时 open()
        // 会种内置(未退出时)并刷新到期项,结果落盘回网页。
        guard loaded else { open(); return }
        perform(hubText("更新订阅", "Refreshing subscriptions")) {
            try await self.ensureBuiltinSubscription()
            await self.migrateWebSubscriptions()
            let failures = try await self.refreshSubscriptions(dueOnly: false)
            self.recordSubUpdateResult(failures: failures)
            self.reportZeroNodesIfNeeded()
        }
    }

    private func migrateWebSubscriptions() async {
        let key = "ce.sub.urls"
        let defaults = UserDefaults.standard
        guard let saved = defaults.stringArray(forKey: key), !saved.isEmpty else { return }
        var remaining: [String] = []
        var failures = 0
        for text in saved {
            do {
                let url = try HubSubscriptionParser.subscriptionURL(text)
                // 已退出内置订阅时旧库里的同源链接直接丢弃,不迁回。
                if Self.builtinOptedOut, Self.isBuiltinSource(url) { continue }
                if library.subscriptions.contains(where: { $0.source == url }) { continue }
                let response = try await NetworkHubRequests.subscription(url, userAgent: nil)
                guard let parsed = response.parsed, !parsed.nodes.isEmpty else { throw HubError.invalidFormat }
                try Task.checkCancellation()
                var subscription = HubSubscription(
                    name: hubText("我的订阅", "My subscription"), source: url, nodes: [])
                Self.applyImport(to: &subscription, parsed: parsed, quota: response.quota ?? HubQuota(header: nil), at: Date())
                subscription.validators = response.validators
                try await add(subscription, parsed: parsed)
            } catch is CancellationError {
                remaining.append(text)
            } catch {
                failures += 1
                remaining.append(text)
            }
        }
        if remaining.isEmpty { defaults.removeObject(forKey: key) }
        else { defaults.set(remaining, forKey: key) }
        if failures > 0 {
            notice = hubText("有 \(failures) 条旧订阅链接未能解析,已保留待重试",
                             "\(failures) saved subscription link(s) could not be parsed and were kept for retry")
        }
    }

    func findSharedConfiguration() {
        guard sharedConfiguration == nil, !changingInbox else { return }
        guard inboxScan == nil else { rescanInbox = true; return }
        let scan = Task.detached(priority: .utility) { SharedNetworkInbox.oldest() }
        inboxScan = Task { [weak self] in
            let oldest = await withTaskCancellationHandler(operation: { await scan.value },
                                                          onCancel: { scan.cancel() })
            guard !Task.isCancelled, let self else { return }
            self.inboxScan = nil
            if self.sharedConfiguration == nil { self.sharedConfiguration = oldest }
            if self.rescanInbox {
                self.rescanInbox = false
                self.findSharedConfiguration()
            }
        }
    }

    func discardSharedConfiguration() {
        if let entry = sharedConfiguration {
            do { try entry.remove() }
            catch { self.error = HubError.storageFailure.userFacingMessage; return }
        }
        sharedConfiguration = nil
        findSharedConfiguration()
    }

    func acceptSharedConfiguration() {
        guard let entry = sharedConfiguration else { return }
        perform(hubText("导入共享配置", "Importing shared configuration")) {
            if !self.library.subscriptions.contains(where: { $0.id == entry.id }) {
                let data = try await self.vault.readSharedConfiguration(entry)
                let parsed = try await Self.parseSubscription { data }
                try Task.checkCancellation()
                var subscription = HubSubscription(name: hubText("共享节点", "Shared nodes"), source: nil, nodes: parsed.nodes)
                subscription.id = entry.id
                try await self.add(subscription, parsed: parsed)
            }
            try entry.remove()
            self.sharedConfiguration = nil
            self.findSharedConfiguration()
        }
    }

    func runDueRefresh() {
        if library.subscriptions.contains(where: { $0.isDue(at: Date()) }) {
            updateAll(dueOnly: true, notifyIfBusy: false)
        }
    }

    func cancel() {
        if canCancelOperation { task?.cancel() }
        stopInboxScan()
    }

    private func stopInboxScan() {
        inboxScan?.cancel()
        inboxScan = nil
        rescanInbox = false
    }

    func importText(_ text: String, remote: Bool, name: String) {
        perform(hubText("导入订阅", "Importing subscription")) {
            let displayName = Self.name(name, fallback: hubText("已导入节点", "Imported nodes"))
            if remote {
                let url = try HubSubscriptionParser.subscriptionURL(text)
                guard !self.library.subscriptions.contains(where: { $0.source == url }) else { throw HubError.duplicateSource }
                let response = try await NetworkHubRequests.subscription(url, userAgent: nil)
                guard let parsed = response.parsed else { throw HubError.httpFailure }
                try Task.checkCancellation()
                var subscription = HubSubscription(name: displayName, source: url, nodes: [])
                Self.applyImport(to: &subscription, parsed: parsed, quota: response.quota ?? HubQuota(header: nil), at: Date())
                subscription.validators = response.validators
                try await self.add(subscription, parsed: parsed)
                if Self.isBuiltinSource(url) { Self.setBuiltinOptedOut(false) }
            } else {
                let parsed = try await Self.parseSubscription { Data(text.utf8) }
                try Task.checkCancellation()
                try await self.add(HubSubscription(name: displayName, source: nil, nodes: parsed.nodes), parsed: parsed)
            }
        }
    }

    func importFile(_ url: URL) {
        perform(hubText("读取节点文件", "Reading node file")) {
            let parsed = try await Self.parseSubscription {
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                return try NetworkHubVault.read(url, limit: HubSubscriptionParser.byteLimit)
            }
            try Task.checkCancellation()
            let title = url.deletingPathExtension().lastPathComponent
            try await self.add(HubSubscription(name: Self.name(title, fallback: hubText("文件导入", "File import")),
                                               source: nil, nodes: parsed.nodes), parsed: parsed)
        }
    }

    private nonisolated static func parseSubscription(
        _ read: @escaping @Sendable () throws -> Data
    ) async throws -> HubImportResult {
        try Task.checkCancellation()
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            return try HubSubscriptionImport.parse(read())
        }
        return try await withTaskCancellationHandler(operation: {
            let parsed = try await worker.value
            try Task.checkCancellation()
            return parsed
        }, onCancel: { worker.cancel() })
    }

    private func add(_ subscription: HubSubscription, parsed: HubImportResult) async throws {
        library = try await vault.update { library in
            library.subscriptions.append(subscription)
            Self.recordImport(in: &library, parsed: parsed, kind: .imported)
        }
        announce(parsed)
    }

    func updateAll(dueOnly: Bool = false, notifyIfBusy: Bool = true) {
        perform(hubText("更新订阅", "Refreshing subscriptions"), notifyIfBusy: notifyIfBusy) {
            let failures = try await self.refreshSubscriptions(dueOnly: dueOnly)
            self.recordSubUpdateResult(failures: failures)
        }
    }

    func updateSubscription(_ id: UUID) {
        perform(hubText("更新订阅", "Refreshing subscription")) {
            guard let input = self.library.subscriptions.first(where: { $0.id == id }).flatMap(HubRefreshInput.init) else {
                throw HubError.missingSource
            }
            let attempt = await Self.fetchSubscription(input)
            let committed = try await self.commitOne(attempt)
            try self.announceRefresh(committed)
        }
    }

    private struct RefreshAttempt: Sendable {
        let input: HubRefreshInput
        let started: Date
        let result: Result<NetworkHubRequests.SubscriptionResponse, Error>
    }

    private nonisolated static func fetchSubscription(_ input: HubRefreshInput) async -> RefreshAttempt {
        let started = Date()
        do {
            try Task.checkCancellation()
            let response = try await NetworkHubRequests.subscription(
                input.url, userAgent: input.userAgent, validators: input.validators)
            return RefreshAttempt(input: input, started: started, result: .success(response))
        } catch {
            return RefreshAttempt(input: input, started: started, result: .failure(error))
        }
    }

    /// 更新结果落盘给网页层读(idhub.subUpdateResult.v1):网页点
    /// 更新订阅后轮询这个键拿成功节点数/失败原因并记日志。
    /// 只记计数与脱敏文案,绝不记订阅链接。
    func recordSubUpdateResult(failures: Int) {
        let count = nodes.count
        let message: String
        if failures > 0 && count == 0 {
            message = hubText("订阅更新失败,节点仍为 0 个,请检查网络后重试",
                              "Subscription refresh failed; still no nodes. Check the network and retry.")
        } else if failures > 0 {
            message = hubText("订阅已更新,现有 \(count) 个节点(\(failures) 条订阅失败)",
                              "Subscriptions refreshed: \(count) nodes (\(failures) failed)")
        } else {
            message = hubText("订阅已更新,现有 \(count) 个节点",
                              "Subscriptions refreshed: \(count) nodes")
        }
        UserDefaults.standard.set(
            ["nodes": count, "failures": failures,
             "at": Date().timeIntervalSince1970, "message": message],
            forKey: "idhub.subUpdateResult.v1")
    }

    @discardableResult
    private func refreshSubscriptions(dueOnly: Bool) async throws -> Int {
        let trace = CorePerformanceTrace.signposter
        let interval = trace.beginInterval("RefreshSubscriptions", id: trace.makeSignpostID())
        defer { trace.endInterval("RefreshSubscriptions", interval) }
        let now = Date()
        let sources: [HubRefreshInput] = library.subscriptions.compactMap { source in
            dueOnly && !source.isDue(at: now) ? nil : HubRefreshInput(source)
        }
        // Bound retained payloads as well as connections. Each successful
        // group is durably committed before the next group starts.
        let limit = 3
        var failures = 0
        for start in stride(from: 0, to: sources.count, by: limit) {
            try Task.checkCancellation()
            let end = min(start + limit, sources.count)
            let group = sources[start..<end]
            progress = "\(start) / \(sources.count)"
            let fetched = await HubWorkWindow.collect(group, limit: limit) { await Self.fetchSubscription($0) }
            try Task.checkCancellation()
            let byID = Dictionary(uniqueKeysWithValues: fetched.map { ($0.input.id, $0) })
            let ordered = group.compactMap { byID[$0.id] }
            var committed = ordered
            do {
                try await commitRefreshes(ordered)
            } catch HubError.tooLarge {
                // One oversized update must not prevent unrelated sources
                // from updating. Retry storage only, not the HTTP requests.
                committed = []
                for attempt in ordered { committed.append(try await commitOne(attempt)) }
            }
            for attempt in committed {
                do { try announceRefresh(attempt) }
                catch is CancellationError { throw CancellationError() }
                catch { failures += 1 }
            }
            progress = "\(end) / \(sources.count)"
        }
        if failures > 0 {
            notice = hubText("更新失败的订阅数", "Subscriptions that failed to refresh") + " · \(failures)"
        }
        return failures
    }

    private func commitOne(_ attempt: RefreshAttempt) async throws -> RefreshAttempt {
        do {
            try await commitRefreshes([attempt])
            return attempt
        } catch HubError.tooLarge {
            let failure = RefreshAttempt(input: attempt.input, started: attempt.started, result: .failure(HubError.tooLarge))
            try await commitRefreshes([failure])
            return failure
        }
    }

    private func commitRefreshes(_ attempts: [RefreshAttempt]) async throws {
        try Task.checkCancellation()
        guard !attempts.isEmpty else { return }
        library = try await vault.update { library in
            try Task.checkCancellation()
            for attempt in attempts {
                switch attempt.result {
                case let .success(response):
                    try Self.applyRefreshResult(to: &library, input: attempt.input, started: attempt.started, response: response)
                case let .failure(error):
                    if error is CancellationError || (error as? URLError)?.code == .cancelled { throw CancellationError() }
                    try Self.applyRefreshResult(to: &library, input: attempt.input, started: attempt.started, response: nil)
                }
            }
            try Task.checkCancellation()
        }
    }

    private func announceRefresh(_ attempt: RefreshAttempt) throws {
        if let parsed = try attempt.result.get().parsed { announce(parsed) }
    }

    func saveSubscription(id: UUID, name: String, source: String, userAgent: String, enabled: Bool, interval: Int?) {
        perform(hubText("保存订阅", "Saving subscription")) {
            let url = source.isEmpty ? nil : try HubSubscriptionParser.subscriptionURL(source)
            let agent = userAgent.isEmpty ? nil : userAgent
            guard agent.map(HubLibrary.validUserAgent) ?? true else { throw HubError.invalidFormat }
            let label = Self.name(name, fallback: hubText("订阅", "Subscription"))
            guard let previous = self.library.subscriptions.first(where: { $0.id == id }) else { throw HubError.missingSource }
            let old = previous.source
            let fetched: NetworkHubRequests.SubscriptionResponse?
            if let url, old != url || previous.userAgent != agent {
                guard !self.library.subscriptions.contains(where: { $0.source == url && $0.id != id }) else {
                    throw HubError.duplicateSource
                }
                fetched = try await NetworkHubRequests.subscription(url, userAgent: agent)
            } else { fetched = nil }
            try Task.checkCancellation()
            self.library = try await self.vault.update { library in
                guard let index = library.subscriptions.firstIndex(where: { $0.id == id }) else { throw HubError.missingSource }
                library.subscriptions[index].name = label
                library.subscriptions[index].source = url
                library.subscriptions[index].userAgent = agent
                library.subscriptions[index].enabled = enabled
                library.subscriptions[index].autoRefreshHours = url == nil ? nil : interval
                if let fetched, let parsed = fetched.parsed {
                    Self.applyImport(to: &library.subscriptions[index], parsed: parsed, quota: fetched.quota ?? HubQuota(header: nil), at: Date())
                    library.subscriptions[index].validators = fetched.validators
                    Self.recordImport(in: &library, parsed: parsed, kind: .refreshed)
                } else if url == nil, old != nil {
                    library.subscriptions[index].quota = HubQuota(header: nil)
                    library.subscriptions[index].validators = nil
                }
            }
            // 内置订阅以用户这次保存为准:停用、清空或改走来源
            // 都写 tombstone 不再自动恢复;重新启用清除标记。
            if Self.isBuiltinSource(old) || Self.isBuiltinSource(url) {
                Self.setBuiltinOptedOut(!(enabled && Self.isBuiltinSource(url)))
            }
            if let parsed = fetched?.parsed { self.announce(parsed) }
        }
    }

    func removeSubscription(_ id: UUID) {
        let wasBuiltin = library.subscriptions.first(where: { $0.id == id })
            .map { Self.isBuiltinSource($0.source) } ?? false
        perform(hubText("保存变更", "Saving changes")) {
            self.library = try await self.vault.update { library in
                library.subscriptions.removeAll { $0.id == id }
            }
            // 删除成功后才写 tombstone,下次打开不再种回来。
            if wasBuiltin { Self.setBuiltinOptedOut(true) }
        }
    }

    func removeNodes(_ ids: Set<UUID>) {
        change { library in
            for index in library.subscriptions.indices { library.subscriptions[index].nodes.removeAll { ids.contains($0.id) } }
        }
    }

    func saveNode(id: UUID, name: String, group: String, favorite: Bool, configuration: String?, original: HubNode) {
        perform(hubText("保存节点", "Saving node")) {
            var node = original
            if let configuration {
                let parsed = try await Self.parseSubscription { Data(configuration.utf8) }
                guard parsed.nodes.count == 1, parsed.rejected == 0, parsed.invalidReality == 0,
                      let replacement = parsed.nodes.first else { throw HubError.invalidNode }
                node = replacement
                node.id = id
            }
            node.customName = name.isEmpty ? nil : Self.name(name, fallback: original.name)
            node.group = group.isEmpty ? nil : Self.name(group, fallback: "")
            node.favorite = favorite
            let updated = node
            self.library = try await self.vault.update { library in
                for index in library.subscriptions.indices {
                    if let row = library.subscriptions[index].nodes.firstIndex(where: { $0.id == id }) {
                        library.subscriptions[index].nodes[row] = updated
                        return
                    }
                }
                throw HubError.missingSource
            }
            // 编辑的是已选节点时,选中身份跟随新配置,不因改凭据丢失。
            HubNodeSelectionStore.followEditedNode(updated)
        }
    }

    func probe(_ nodes: [HubNode]) {
        guard !nodes.isEmpty else { return }
        perform(hubText("测试服务器 TCP", "Measuring server TCP")) {
            let trace = CorePerformanceTrace.signposter
            let interval = trace.beginInterval("MeasureNodes", id: trace.makeSignpostID())
            defer { trace.endInterval("MeasureNodes", interval) }
            let targets = await Task.detached(priority: .userInitiated) { HubProbeTarget.group(nodes) }.value
            try Task.checkCancellation()
            let totalNodes = targets.reduce(0) { $0 + $1.nodeIDs.count }
            var measured = 0
            for start in stride(from: 0, to: targets.count, by: 128) {
                try Task.checkCancellation()
                let end = min(start + 128, targets.count)
                self.progress = "\(measured) / \(totalNodes)"
                let results = await HubWorkWindow.collect(targets[start..<end], limit: 8) { target in
                    let sample = try? await HubTCPProbe.run(host: target.host, port: target.port)
                    return (target, sample)
                }
                try Task.checkCancellation()
                var completed: [UUID: HubProbeSample] = [:]
                for (target, sample) in results {
                    guard let sample else { continue }
                    for id in target.nodeIDs {
                        var copy = sample
                        copy.id = UUID()
                        completed[id] = copy
                    }
                }
                measured += completed.count
                let total = !Task.isCancelled && end == targets.count && measured == totalNodes ? totalNodes : nil
                try await self.saveProbes(completed, total: total)
                try Task.checkCancellation()
                self.progress = "\(measured) / \(totalNodes)"
            }
        }
    }

    private func saveProbes(_ batch: [UUID: HubProbeSample], total: Int?) async throws {
        guard !batch.isEmpty else { return }
        library = try await vault.update { library in
            try Task.checkCancellation()
            for index in library.subscriptions.indices {
                for row in library.subscriptions[index].nodes.indices {
                    let id = library.subscriptions[index].nodes[row].id
                    guard let sample = batch[id] else { continue }
                    var samples = library.subscriptions[index].nodes[row].samples
                    samples.append(sample)
                    library.subscriptions[index].nodes[row].samples = Array(samples.suffix(24))
                }
            }
            if let total { library.record(.probeFinished, count: total) }
        }
    }

    func checkServices(_ services: [HubService]) {
        guard lastServicesRun.map({ Date().timeIntervalSince($0) >= 10 }) ?? true else {
            notice = hubText("请间隔至少 10 秒再检测", "Wait at least 10 seconds between checks.")
            return
        }
        perform(hubText("检测公开服务", "Checking public services")) {
            self.lastServicesRun = Date()
            for (index, service) in services.enumerated() {
                try Task.checkCancellation()
                self.progress = "\(index + 1) / \(services.count)"
                let result = try await NetworkHubRequests.check(service.endpoint)
                try Task.checkCancellation()
                self.serviceResults[service.id] = result
                if index + 1 < services.count { try await Task.sleep(for: .milliseconds(350)) }
            }
        }
    }

    func checkIP() {
        guard lastIPRun.map({ Date().timeIntervalSince($0) >= 10 }) ?? true else {
            notice = hubText("请间隔至少 10 秒再检测", "Wait at least 10 seconds between checks.")
            return
        }
        perform(hubText("查询公网地址", "Checking public IP addresses")) {
            let context = self.ipContext
            self.currentIPRun = context
            defer { self.currentIPRun = nil }
            self.lastIPRun = Date()
            guard let v4 = URL(string: "https://api.ipify.org?format=json"),
                  let v6 = URL(string: "https://api6.ipify.org?format=json"),
                  let info = URL(string: "https://ipinfo.io/json") else { throw HubError.invalidURL }
            async let ipv4 = try? NetworkHubRequests.publicIP(v4, version: 4)
            async let ipv6 = try? NetworkHubRequests.publicIP(v6, version: 6)
            async let routing = try? NetworkHubRequests.publicIP(info, version: 4)
            try await self.showIP(ipv4: ipv4, ipv6: ipv6, routing: routing, context: context)
        }
    }

    private func invalidateIP() {
        ipContext = UUID()
        if currentIPRun != nil { task?.cancel() }
        if publicIPv4 != nil { publicIPv4 = nil }
        if publicIPv6 != nil { publicIPv6 = nil }
        if ipCheckedAt != nil { ipCheckedAt = nil }
        if lastIPRun != nil { lastIPRun = nil }
    }

    private func showIP(ipv4: HubPublicIP?, ipv6: HubPublicIP?, routing: HubPublicIP?, context: UUID) throws {
        try Task.checkCancellation()
        guard ipContext == context else { throw CancellationError() }
        publicIPv4 = ipv4.flatMap { routing?.address == $0.address ? routing : $0 }
        publicIPv6 = ipv6
        ipCheckedAt = Date()
        if ipv4 == nil, ipv6 == nil { throw HubError.unavailable }
    }

    func clearEvents() { change { $0.events.removeAll() } }

    func clearLibrary() {
        perform(hubText("清除网络资料", "Erasing Network Hub data")) {
            self.changingInbox = true
            self.stopInboxScan()
            defer { self.changingInbox = false }
            self.library = try await self.vault.clear()
            // 清除全部数据后内置订阅不复活:tombstone 不随清除
            // 删除,清除本身也写标记;手动重新导入仍可恢复。
            Self.setBuiltinOptedOut(true)
            NetworkHubLocalSettings.eraseRoutingSettings()
            HubNodeSelectionStore.erase()
            self.sharedConfiguration = nil
            try? await self.vault.prepareShare()
            self.serviceResults = [:]
            self.publicIPv4 = nil
            self.publicIPv6 = nil
            self.ipCheckedAt = nil
            self.pathChanges = []
            self.backupKey = nil
            self.cleanTemporaryExports()
            self.loaded = true
        }
    }

    func exportBackup() {
        perform(hubText("生成加密备份", "Creating encrypted backup")) {
            let backup = try await self.vault.backup()
            self.backupKey = backup.recoveryKey
            try self.writeExport(backup.data, filename: "LilaShift.lilanetbackup")
        }
    }

    func previewBackup(_ url: URL, recoveryKey: String) {
        guard !busy else { reportBusy(); return }
        pendingRestore = nil
        let ticket = UUID()
        restorePreviewTicket = ticket
        perform(hubText("检查加密备份", "Checking encrypted backup")) {
            defer { if self.restorePreviewTicket == ticket { self.restorePreviewTicket = nil } }
            let data = try await Task.detached {
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                return try NetworkHubVault.read(url, limit: NetworkHubVault.maxBackupBytes)
            }.value
            try Task.checkCancellation()
            let prepared = try await self.vault.prepareRestore(data, recoveryKey: recoveryKey)
            try Task.checkCancellation()
            guard self.restorePreviewTicket == ticket else { return }
            self.pendingRestore = prepared
        }
    }

    func discardBackupPreview() {
        restorePreviewTicket = nil
        pendingRestore = nil
    }

    func restorePreparedBackup() {
        guard !busy else { reportBusy(); return }
        guard let prepared = pendingRestore else { return }
        discardBackupPreview()
        perform(hubText("恢复加密备份", "Restoring encrypted backup"), canCancel: false) {
            self.library = try await self.vault.restore(prepared)
            self.loaded = true
            // 备份里有内置订阅时以其启用状态为准;没有则保留
            // 原 tombstone,恢复后不把内置订阅种回来。
            if let builtin = self.library.subscriptions.first(where: { Self.isBuiltinSource($0.source) }) {
                Self.setBuiltinOptedOut(!builtin.enabled)
            }
            self.notice = hubText("网络资料已读取验证。未更改系统 VPN、DNS 或设备钥匙串设置。", "Network library read back. System VPN, DNS and device Keychain settings were not restored.")
        }
    }

    func exportNode(_ node: HubNode) {
        do { try writeExport(Data(node.export.utf8), filename: "LilaShift-node." + node.format.fileExtension) }
        catch { self.error = HubError.storageFailure.userFacingMessage }
    }

    func exportDiagnostics() {
        let events = library.events.reversed().map {
            "\($0.date.ISO8601Format())  \($0.kind.rawValue)" + ($0.count.map { "  \($0)" } ?? "")
        }
        do { try writeExport(Data(events.joined(separator: "\n").utf8), filename: "LilaShift-network-diagnostics.txt") }
        catch { self.error = HubError.storageFailure.userFacingMessage }
    }

    func cleanExport() {
        if let url = protectedExport { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        protectedExport = nil
    }

    private var exportRoot: URL {
        URL.temporaryDirectory.appending(path: "LilaShiftNetworkHubExports", directoryHint: .isDirectory)
    }

    private func cleanTemporaryExports() {
        cleanExport()
        try? FileManager.default.removeItem(at: exportRoot)
    }

    private func writeExport(_ data: Data, filename: String) throws {
        cleanExport()
        let folder = exportRoot.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: filename)
        do { try data.write(to: file, options: [.atomic, .completeFileProtection]) }
        catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        protectedExport = file
    }

    private func change(_ transaction: @escaping @Sendable (inout HubLibrary) throws -> Void) {
        perform(hubText("保存变更", "Saving changes")) { self.library = try await self.vault.update(transaction) }
    }

    /// busy 时被丢弃的操作必须让用户看见:现有反馈条先显示
    /// 进行中的操作,它结束后这条 notice 随即显示。
    private func reportBusy(droppedTitle: String? = nil) {
        let current = activity ?? hubText("其他操作", "another operation")
        notice = droppedTitle.map {
            hubText("正在进行「\(current)」,本次「\($0)」未执行,请等完成后再试。",
                    "Another operation is in progress, so this one was not run. Try again when it finishes.")
        } ?? hubText("正在进行「\(current)」,请等完成后再试。",
                     "Another operation is in progress. Try again when it finishes.")
        pendingBusyNotice = notice
    }

    private func perform(_ title: String, canCancel: Bool = true, notifyIfBusy: Bool = true,
                         _ body: @escaping @MainActor () async throws -> Void) {
        guard task == nil else {
            if notifyIfBusy { reportBusy(droppedTitle: title) }
            return
        }
        canCancelOperation = canCancel
        activity = title
        error = nil
        notice = nil
        task = Task {
            defer {
                self.task = nil
                self.activity = nil
                self.progress = nil
                self.canCancelOperation = true
                if let pendingBusyNotice = self.pendingBusyNotice {
                    self.pendingBusyNotice = nil
                    if self.notice == nil, self.error == nil {
                        self.notice = pendingBusyNotice
                    }
                }
                if self.pendingOpen {
                    self.pendingOpen = false
                    self.open()
                }
            }
            do {
                try Task.checkCancellation()
                try await body()
                try Task.checkCancellation()
                self.changeToken += 1
                await NetworkHubQuotaReminders.sync(self.library.subscriptions)
            } catch is CancellationError {
                self.notice = hubText("已取消", "Canceled")
            } catch {
                // Raw system errors may contain subscription URLs and tokens.
                self.error = NetworkHubModel.userMessage(error)
            }
        }
    }

    private func announce(_ parsed: HubImportResult) {
        if parsed.rejected + parsed.invalidReality > 0 {
            notice = hubText("跳过不支持或无效的记录", "Unsupported or invalid entries skipped")
                + " · \(parsed.rejected) · Reality \(parsed.invalidReality)"
        }
    }

    /// 刷新/重导入时按稳定身份(非配置原文)把旧节点的 ID、自定义名、
    /// 分组、收藏与测速样本带到新节点上:服务商改名、改参数顺序、
    /// 换格式别名都不再让选中节点和本地元数据丢失。
    nonisolated private static func preservedNodes(old: [HubNode], new: [HubNode]) -> [HubNode] {
        var byKey: [String: [HubNode]] = [:]
        for node in old { byKey[HubNodeIdentity.key(for: node), default: []].append(node) }
        return new.map { node in
            var node = node
            let key = HubNodeIdentity.key(for: node)
            if var queue = byKey[key], !queue.isEmpty {
                let previous = queue.removeFirst()
                byKey[key] = queue
                node.id = previous.id
                node.customName = previous.customName
                node.group = previous.group
                node.favorite = previous.favorite
                node.samples = previous.samples
            }
            return node
        }
    }

    nonisolated private static func applyImport(
        to subscription: inout HubSubscription, parsed: HubImportResult,
        quota: HubQuota, at now: Date
    ) {
        subscription.nodes = preservedNodes(old: subscription.nodes, new: parsed.nodes)
        subscription.quota = quota
        subscription.updated = now
        subscription.lastAttempt = now
    }

    /// 与核心 applyRefresh 相同语义(校验/304/失败节流/事件记录),
    /// 只是节点合并走稳定身份保留。
    nonisolated private static func applyRefreshResult(
        to library: inout HubLibrary, input: HubRefreshInput, started: Date,
        response: NetworkHubRequests.SubscriptionResponse?
    ) throws {
        guard let index = library.subscriptions.firstIndex(where: { $0.id == input.id }),
              library.subscriptions[index].enabled,
              library.subscriptions[index].source == input.url,
              library.subscriptions[index].userAgent == input.userAgent,
              library.subscriptions[index].validators == input.validators
        else { throw HubError.missingSource }
        guard let response else {
            library.subscriptions[index].lastAttempt = started
            library.record(.refreshFailed)
            return
        }
        library.subscriptions[index].validators = response.validators
        if let parsed = response.parsed {
            applyImport(to: &library.subscriptions[index], parsed: parsed,
                        quota: response.quota ?? HubQuota(header: nil), at: started)
            library.record(.refreshed, count: parsed.nodes.count)
            if parsed.rejected > 0 { library.record(.importsRejected, count: parsed.rejected) }
            if parsed.invalidReality > 0 {
                library.record(.invalidReality, count: parsed.invalidReality)
            }
        } else {
            library.subscriptions[index].updated = started
            library.subscriptions[index].lastAttempt = started
            if let quota = response.quota { library.subscriptions[index].quota = quota }
            library.record(.refreshed)
        }
    }

    nonisolated private static func recordImport(
        in library: inout HubLibrary, parsed: HubImportResult, kind: HubEvent.Kind
    ) {
        library.record(kind, count: parsed.nodes.count)
        if parsed.rejected > 0 { library.record(.importsRejected, count: parsed.rejected) }
        if parsed.invalidReality > 0 { library.record(.invalidReality, count: parsed.invalidReality) }
    }

    private static func userMessage(_ error: Error) -> String {
        if let error = error as? NetworkHubVault.RestoreFailure {
            switch error {
            case .previousLibraryVerified:
                return hubText("恢复未完成；已回滚并验证原网络资料。", "Restore did not complete. The previous library was restored and verified.")
            case .rollbackNotVerified:
                return hubText("未能验证回滚。恢复前的加密安全副本已保留。", "Rollback could not be verified. The encrypted pre-restore copy was retained.")
            }
        }
        if let error = error as? NetworkHubVault.RecoveryError {
            switch error {
            case .missingLibraryKey:
                return hubText("当前签名身份下找不到原网络资料密钥，现有资料未改动。", "The original library key is missing under this signing identity. The existing library was left intact.")
            case .invalidRecoveryKey:
                return hubText("请输入导出时提供的完整恢复密钥。", "Enter the complete recovery key supplied when the backup was exported.")
            case .truncatedBackup:
                return hubText("备份文件不完整，请重新选取原始导出文件。", "The backup file is incomplete. Select the original export again.")
            }
        }
        if let error = error as? HubError {
            if error == .invalidBackup {
                return hubText("备份无法验证：文件可能损坏，或恢复密钥与此备份不匹配。", "Backup verification failed. The file may be corrupt or the recovery key may not match.")
            }
            return error.userFacingMessage
        }
        if let error = error as? URLError, error.code == .timedOut { return hubText("网络请求超时。", "The network request timed out.") }
        return error is URLError ? HubError.unavailable.userFacingMessage : HubError.storageFailure.userFacingMessage
    }

    private static func name(_ value: String, fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : String(trimmed.prefix(100))
    }
}

nonisolated func hubText(_ chinese: String, _ english: String, localizationKey: String? = nil) -> String {
    let language = Bundle.main.preferredLocalizations.first ?? "en"
    if language.hasPrefix("zh-Hant") { return hubLocalized(localizationKey ?? english) }
    return language.hasPrefix("zh") ? chinese : english
}

private nonisolated func hubLocalized(_ english: String) -> String {
    String(localized: String.LocalizationValue(english), table: "NetworkHub")
}

extension HubError {
    nonisolated var userFacingMessage: String {
        hubLocalized(localizedDescription)
    }
}
