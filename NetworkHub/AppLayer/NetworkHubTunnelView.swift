// SPDX-License-Identifier: GPL-3.0-only
import Charts
import CryptoKit
import Foundation
import NetworkExtension
import NetworkHubCore
import Observation
import SwiftUI

struct HubTrafficSample: Identifiable {
    let id = UUID()
    let date: Date
    let uploadPerSecond: Double
    let downloadPerSecond: Double
}

struct HubProxyMeasurement: Decodable {
    let address: String
    let milliseconds: Double
}

private struct HubPacketTraffic: Decodable {
    let uploaded: UInt64
    let downloaded: UInt64
    let residentMemory: UInt64?
    let routes: HubRouteTraffic?
}

struct HubEgressInfo: Sendable {
    let address: String
    let countryCode: String?
    let organization: String?
    let matchesProxy: Bool?
    let checkedAt: Date

    var countryName: String? {
        countryCode.flatMap { Locale.current.localizedString(forRegionCode: $0) } ?? countryCode
    }
}

struct HubRouteTraffic: Decodable {
    let directUpload: UInt64
    let directDownload: UInt64
    let proxyUpload: UInt64
    let proxyDownload: UInt64
    let routeMatches: UInt64
}

/// 最近一次断开原因。系统状态变化只能推断到这一层:
/// App 主动断的在 stop() 前标好,其余一律如实写系统断开,不编。
enum HubDisconnectReason: String {
    case manual
    case antiBlackhole
    case system

    var text: String {
        switch self {
        case .manual: hubText("手动断开", "Disconnected manually")
        case .antiBlackhole: hubText("节点多次检测不通，自动断开恢复直连", "Node failed repeated checks; disconnected to restore direct access")
        case .system: hubText("系统断开", "Disconnected by the system")
        }
    }
}

@MainActor @Observable
final class NetworkHubTunnelController {
    var status: NEVPNStatus = .invalid
    var error: String?
    var busy = false
    var measuring = false
    var measurement: HubProxyMeasurement?
    var hasMeasurementError = false
    var egress: HubEgressInfo?
    var hasEgressError = false
    private var verifiedSession: Date?
    var uploaded: UInt64?
    var downloaded: UInt64?
    var residentMemory: UInt64?
    var routeTraffic: HubRouteTraffic?
    var samples: [HubTrafficSample] = []
    var connectedAt: Date?
    /// 当前/最近一次连接用的节点名(自动优选/直连写模式名),
    /// 持久化:系统按需重连、重启 App 后状态区仍能显示在用哪个节点。
    var activeNodeName: String?
    var lastDisconnectReason: HubDisconnectReason?
    var lastDisconnectAt: Date?
    private var previousStatus: NEVPNStatus?
    private var pendingDisconnectReason: HubDisconnectReason?
    /// 重连/清除数据等中间断开不记原因,免得误报系统断开。
    private var suppressDisconnectRecord = false
    private var egressCheckSession: Date?
    private var lastSample: ContinuousClock.Instant?
    private var manager: NETunnelProviderManager?
    private var stopping = false
    /// 连接成功后才落盘的待应用状态(activeNodeName 与
    /// appliedFingerprint):启动失败回滚显示,不冒充已应用。
    private struct PendingAppliedState {
        let token: UUID
        let nodeName: String?
        let fingerprint: String?
    }
    private var pendingApplied: PendingAppliedState?

    init() {
        let defaults = UserDefaults.standard
        activeNodeName = defaults.string(forKey: Self.activeNodeNameKey)
        lastDisconnectReason = defaults.string(forKey: Self.lastDisconnectReasonKey)
            .flatMap(HubDisconnectReason.init(rawValue:))
        let stamp = defaults.double(forKey: Self.lastDisconnectAtKey)
        lastDisconnectAt = stamp > 0 ? Date(timeIntervalSince1970: stamp) : nil
    }

    nonisolated static var providerIdentifier: String? {
        guard let plugins = Bundle.main.builtInPlugInsURL else { return nil }
        let extensionURL = plugins.appending(path: "LilaShiftPacketTunnel.appex")
        return Bundle(url: extensionURL)?.bundleIdentifier
    }

    func load() async {
        // 自动读取而非用户操作:busy 时进行中的连接会同步状态,
        // 这里不报错打扰;用户主动连接的 busy 提示见 start()。
        guard !busy else { return }
        guard let identifier = Self.providerIdentifier else {
            error = hubText("隧道扩展不在包里，无法连接。请确认企业签保留了扩展。", "The tunnel extension is missing from the bundle. Keep it when re-signing.")
            return
        }
        busy = true
        defer { busy = false }
        do {
            manager = try await NETunnelProviderManager.loadAllFromPreferences().first {
                ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == identifier
            }
            updateStatus()
            if status == .connected {
                // 上次会话留下的隧道也要验出口,不能默认它还通。
                Task { @MainActor [weak self] in await self?.verifyEgress() }
            }
        } catch {
            self.error = hubText("无法读取 VPN 设置。请检查签名和 VPN 权限。", "VPN settings could not be read. Check the signature and VPN capability.")
        }
    }

    /// 四态一眼可辨,以 NEVPNStatus 为准。已连接但出口测不到
    /// 单独标出,和真断开区分,不拿“已连接”糊弄。
    var statusText: String {
        switch status {
        case .invalid: hubText("未配置", "Not configured")
        case .disconnected: hubText("已断开", "Disconnected")
        case .connecting: hubText("连接中", "Connecting")
        case .connected:
            egressUnreachable
                ? hubText("已连接 · 出口未通", "Connected · egress unreachable")
                : hubText("已连接", "Connected")
        case .reasserting: hubText("重连中", "Reconnecting")
        case .disconnecting: hubText("断开中", "Disconnecting")
        @unknown default: hubText("未知", "Unknown")
        }
    }

    /// 出口实测失败且没有成功结果:隧道在、节点不通。
    var egressUnreachable: Bool {
        status == .connected && measurement == nil && hasMeasurementError
    }

    /// 状态区出口一行:IP · 国家 / 检测中 / 未通 / 未检测,如实分开。
    var egressText: String {
        if let measurement {
            if let country = egress?.countryName {
                return measurement.address + " · " + country
            }
            return measurement.address
        }
        if measuring { return hubText("检测中…", "Checking…") }
        if hasMeasurementError { return hubText("测不到（节点可能不通）", "Unreachable (node may be down)") }
        return hubText("未检测", "Not checked yet")
    }

    var lastDisconnectText: String? {
        guard let lastDisconnectReason, let lastDisconnectAt else { return nil }
        let when = lastDisconnectAt.formatted(date: .abbreviated, time: .shortened)
        return lastDisconnectReason.text + " · " + when
    }

    func updateStatus() {
        let newStatus = manager?.connection.status ?? .invalid
        // 断开原因记录:从在连状态掉到已断开才记,首次读到
        // 已断开不编造。App 主动断的 pending 已标好原因,
        // 其余(系统杀扩展/切网/设置里关)如实写系统断开。
        if let previousStatus,
           previousStatus != .disconnected, previousStatus != .invalid,
           newStatus == .disconnected || newStatus == .invalid {
            if suppressDisconnectRecord {
                suppressDisconnectRecord = false
                pendingDisconnectReason = nil
            } else {
                recordDisconnect(pendingDisconnectReason ?? .system)
            }
        }
        if newStatus == .connected || newStatus == .connecting {
            pendingDisconnectReason = nil
        }
        let enteringConnected = newStatus == .connected && previousStatus != .connected
        previousStatus = newStatus
        status = newStatus
        // 真正连上才把本次节点名/指纹落盘为已应用状态,并清掉
        // 启动期旧错误(含 busy 未执行提示),不挂在已连接状态下。
        if newStatus == .connected {
            commitPendingApplied()
            if enteringConnected { error = nil }
        }
        connectedAt = manager?.connection.connectedDate
        if status == .connected, let sessionStart = connectedAt,
           egressCheckSession != sessionStart, !measuring {
            // 新会话(包括系统按需重连拉起的)自动验一次出口,
            // 状态区不用等用户手动点检测才知道通不通。
            egressCheckSession = sessionStart
            Task { @MainActor [weak self] in await self?.verifyEgress() }
        }
        if status != .connected {
            uploaded = nil
            downloaded = nil
            residentMemory = nil
            routeTraffic = nil
            lastSample = nil
            samples = []
            measurement = nil
            hasMeasurementError = false
            egress = nil
            hasEgressError = false
            verifiedSession = nil
            egressCheckSession = nil
        }
    }

    private func recordDisconnect(_ reason: HubDisconnectReason) {
        lastDisconnectReason = reason
        lastDisconnectAt = Date()
        pendingDisconnectReason = nil
        let defaults = UserDefaults.standard
        defaults.set(reason.rawValue, forKey: Self.lastDisconnectReasonKey)
        defaults.set(lastDisconnectAt?.timeIntervalSince1970 ?? 0,
                     forKey: Self.lastDisconnectAtKey)
    }

    private func commitPendingApplied(token: UUID? = nil) {
        guard let pending = pendingApplied,
              token == nil || pending.token == token else { return }
        pendingApplied = nil
        activeNodeName = pending.nodeName
        let defaults = UserDefaults.standard
        if let name = pending.nodeName {
            defaults.set(name, forKey: Self.activeNodeNameKey)
        } else {
            defaults.removeObject(forKey: Self.activeNodeNameKey)
        }
        if let fingerprint = pending.fingerprint {
            defaults.set(fingerprint, forKey: Self.appliedFingerprintKey)
        }
    }

    private func rollbackPendingApplied(token: UUID) {
        guard pendingApplied?.token == token else { return }
        pendingApplied = nil
        // 回滚显示到落盘的上一已应用状态,没有则清空。
        activeNodeName = UserDefaults.standard.string(forKey: Self.activeNodeNameKey)
    }

    func start(
        mode: HubTunnelMode, node: HubNode?, dns: HubTunnelDNS, rules: String,
        filter: HubDNSFilter, automaticNodes: [HubNode], directDNS: HubTunnelDNSProvider, proxyDNS: HubTunnelDNSProvider,
        ruleSources: String, fingerprint: String = ""
    ) async {
        guard !busy else {
            error = hubText("正在处理上一次连接操作,本次连接未执行,请稍后再试。",
                            "A connection operation is already in progress, so this connect was not run. Try again shortly.")
            return
        }
        // 上次尝试若还没等到连接成功就被新连接取代,其待应用
        // 状态作废并回滚显示,不能等这次连上后误提交旧的。
        if let stale = pendingApplied { rollbackPendingApplied(token: stale.token) }
        guard let identifier = Self.providerIdentifier else {
            error = hubText("隧道扩展不在包里，无法连接。请确认企业签保留了扩展。", "The tunnel extension is missing from the bundle. Keep it when re-signing.")
            return
        }
        busy = true
        error = nil
        defer { busy = false }
        let configuration: Data
        do {
            let feeds = mode == .rules ? try await NetworkHubRequests.ruleFeeds(ruleSources) : []
            // 国外 AI 强制走代理、国内 AI/国内服务强制直连:规则注入
            // 在用户自定义规则之前,FINAL,DIRECT 也不会把国外 AI
            // 打回直连。DNS 由核心按同表分流(国外代理 DNS、国内直连)。
            let effectiveRules = mode == .rules ? HubRoutingRules.merged(userRules: rules) : rules
            configuration = try HubTunnelConfiguration.make(
                mode: mode, node: node, dns: dns, customRules: effectiveRules, filter: filter,
                automaticNodes: automaticNodes, directResolver: directDNS, proxyResolver: proxyDNS, ruleFeeds: feeds
            )
        }
        catch {
            if case let HubTunnelConfigurationError.invalidRule(index) = error {
                // 报错行号减去注入的强制规则数,指回用户自己的规则行。
                let own = max(1, index - HubRoutingRules.prependedCount)
                self.error = hubText("自定义规则第 \(own) 条无效。", "Invalid custom rule at entry \(own).")
            } else {
                self.error = (error as? HubTunnelConfigurationError)?.localizedDescription ??
                    (error as? HubError)?.localizedDescription ??
                    hubText("无法读取规则来源或配置。", "Could not read the rule source or configuration.")
            }
            return
        }

        do {
            let manager = self.manager ?? NETunnelProviderManager()
            let proto = NETunnelProviderProtocol()
            proto.providerBundleIdentifier = identifier
            proto.serverAddress = "LilaShift Network Hub"
            // 配置持久化进 providerConfiguration:系统设置里手动开、
            // 按需自动重连、扩展被系统拉起时都没有 start options,
            // 扩展改读这里。无 App Group entitlement(企业签/自签
            // 不能加新权限),这是唯一能落地的持久化位置;每次
            // start() 都整份覆盖,换节点/规则重连后系统重连
            // 用的就是新配置。
            proto.providerConfiguration = ["LilaShift.configuration": configuration]
            proto.disconnectOnSleep = false
            manager.protocolConfiguration = proto
            manager.localizedDescription = "LilaShift Network Hub"
            manager.isEnabled = true
            // 按需自动重连:只在访问国外 AI 域名时系统才拉起
            // (读上面持久化的配置),不一直挂着耗流量。手动
            // 断开时 stop() 会先关掉它,不跟用户作对。
            // 域名级按需只能走 EvaluateConnection:
            // NEOnDemandRuleConnect 没有 dnsDomainMatch 成员
            // (只有 dnsSearchDomainMatch,那是当前网络的 DNS
            // 搜索域,不是访问目标域名)。connectIfNeeded 的
            // 系统语义是目标域名解析不通时拉起隧道;真机触发
            // 时机未验证。
            let onDemand = NEOnDemandRuleEvaluateConnection()
            onDemand.interfaceTypeMatch = .any
            onDemand.connectionRules = [
                NEEvaluateConnectionRule(
                    matchDomains: HubRoutingRules.onDemandDomains,
                    andAction: .connectIfNeeded)
            ]
            manager.onDemandRules = [onDemand]
            manager.isOnDemandEnabled = true
            try await manager.saveToPreferences()
            try await manager.loadFromPreferences()
            guard let session = manager.connection as? NETunnelProviderSession else {
                throw HubError.unavailable
            }
            self.manager = manager
            let appliedName = mode == .direct
                ? hubText("全局直连", "Global direct")
                : automaticNodes.isEmpty
                    ? (node?.displayName ?? hubText("未选节点", "No node selected"))
                    : hubText("自动优选（\(automaticNodes.count) 个候选）",
                              "Automatic (\(automaticNodes.count) candidates)")
            let appliedToken = UUID()
            pendingApplied = PendingAppliedState(
                token: appliedToken, nodeName: appliedName,
                fingerprint: fingerprint.isEmpty ? nil : fingerprint)
            // 连接中先显示本次选择,但不落盘;连接成功才提交
            // (见 updateStatus 与下方盯守),失败回滚显示。
            activeNodeName = appliedName
            do {
                try session.startTunnel(options: ["LilaShift.configuration": configuration as NSData])
            } catch {
                rollbackPendingApplied(token: appliedToken)
                throw error
            }
            updateStatus()
            // 启动后盯 20 秒:扩展没起来/被系统拒/核心启动失败时
            // 状态会停在连接中或掉回断开,必须明说哪一步断,
            // 不能让用户对着空白页猜。节点不通则状态已连接但
            // 代理出口检测无结果,文案指向换节点。
            Task { @MainActor [weak self] in
                for _ in 0..<20 {
                    try? await Task.sleep(for: .seconds(1))
                    guard let self else { return }
                    self.updateStatus()
                    if self.status == .connected {
                        self.commitPendingApplied(token: appliedToken)
                        // 已连接不等于节点通:实测代理出口,确认真不通
                        // 才自动断开恢复直连。防误杀:智能分流下国内
                        // 直连不被死节点拖死,多给几次机会(间隔16秒
                        // 避开扩展15秒测量节流,共约1分钟4次);全局
                        // 代理全流量走节点,死节点即黑洞,只给2次。
                        // 节点慢/出口站抖动一次失败不再直接断。
                        if mode != .direct {
                            let sessionStart = self.connectedAt
                            let attempts = mode == .proxy ? 2 : 4
                            for attempt in 0..<attempts {
                                if attempt > 0 {
                                    try? await Task.sleep(for: .seconds(16))
                                }
                                guard self.status == .connected,
                                      self.connectedAt == sessionStart else { return }
                                await self.runProxyMeasurement()
                                if self.measurement != nil {
                                    await self.verifyEgress()
                                    return
                                }
                            }
                            guard self.status == .connected,
                                  self.connectedAt == sessionStart else { return }
                            self.stop(reason: .antiBlackhole)
                            self.error = hubText("所选节点多次检测出口都不通，已自动断开恢复直连。可能是订阅节点失效或当前网络封了节点端口，更新订阅或换网络后再连。",
                                                 "The selected node failed repeated checks and was disconnected to restore direct access. Try another node.")
                        }
                        return
                    }
                    if self.status == .disconnected || self.status == .invalid { break }
                }
                guard let self, self.status != .connected else { return }
                // 启动失败:待应用状态不落盘,显示回滚到上一状态。
                self.rollbackPendingApplied(token: appliedToken)
                self.error = hubText("隧道没能启动（状态：\(self.statusText)）。多半是签名没保留网络扩展权限，或节点配置被核心拒绝；换个节点再连，或检查企业签是否保留扩展。",
                                     "The tunnel did not start. Check the Network Extension entitlement in the signing profile, or try another node.")
            }
        } catch {
            self.error = hubText("iOS 未能启动 VPN。请检查描述文件中获授权的网络扩展权限。",
                                 "iOS could not start the VPN. Check the Network Extension entitlement in the provisioning profiles.")
        }
    }

    /// 手动断开:必须先关按需自动重连并落盘,再断隧道,
    /// 否则系统会立刻按 onDemandRules 把隧道重新拉起,
    /// 跟用户作对。防黑洞自动断开也走这里,同样关按需,
    /// 不自动重连死节点。重新连接走 start(),会重新打开按需。
    /// reason=nil 表示中间动作(如按当前选择重连),不记断开原因。
    func stop(reason: HubDisconnectReason? = .manual) {
        pendingDisconnectReason = reason
        suppressDisconnectRecord = reason == nil
        guard let manager, !stopping else { updateStatus(); return }
        stopping = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.stopping = false }
            if manager.isOnDemandEnabled {
                manager.isOnDemandEnabled = false
                try? await manager.saveToPreferences()
                try? await manager.loadFromPreferences()
            }
            manager.connection.stopVPNTunnel()
            self.updateStatus()
        }
    }

    /// 清除全部数据时:持久化配置含节点凭据,必须连同系统
    /// VPN 配置一起删,否则清完数据设置里开关还能连旧节点。
    func stopAndEraseConfiguration() {
        pendingDisconnectReason = nil
        suppressDisconnectRecord = true
        pendingApplied = nil
        activeNodeName = nil
        lastDisconnectReason = nil
        lastDisconnectAt = nil
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: Self.appliedFingerprintKey)
        defaults.removeObject(forKey: Self.activeNodeNameKey)
        defaults.removeObject(forKey: Self.lastDisconnectReasonKey)
        defaults.removeObject(forKey: Self.lastDisconnectAtKey)
        guard let manager, !stopping else { updateStatus(); return }
        stopping = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.stopping = false }
            if manager.isOnDemandEnabled {
                manager.isOnDemandEnabled = false
                try? await manager.saveToPreferences()
                try? await manager.loadFromPreferences()
            }
            manager.connection.stopVPNTunnel()
            try? await manager.removeFromPreferences()
            if self.manager === manager { self.manager = nil }
            self.updateStatus()
        }
    }

    func readTraffic() async {
        guard status == .connected, let sessionStart = connectedAt else { return }
        let data = await message(1)
        guard status == .connected, connectedAt == sessionStart, let data,
              let snapshot = try? JSONDecoder().decode(HubPacketTraffic.self, from: data) else { return }
        let now = ContinuousClock.now
        if let last = lastSample, let uploaded, let downloaded {
            if snapshot.uploaded < uploaded || snapshot.downloaded < downloaded {
                samples = []
            } else {
                let delta = last.duration(to: now).components
                let seconds = Double(delta.seconds) + Double(delta.attoseconds) / 1e18
                if seconds > 0 {
                    samples.append(HubTrafficSample(date: Date(), uploadPerSecond: Double(snapshot.uploaded - uploaded) / seconds,
                                                    downloadPerSecond: Double(snapshot.downloaded - downloaded) / seconds))
                    if samples.count > 60 { samples.removeFirst() }
                }
            }
        }
        uploaded = snapshot.uploaded
        downloaded = snapshot.downloaded
        residentMemory = snapshot.residentMemory
        routeTraffic = snapshot.routes
        lastSample = now
    }
    func runProxyMeasurement() async {
        guard status == .connected, let sessionStart = connectedAt, !measuring else { return }
        measuring = true
        hasMeasurementError = false
        defer { measuring = false }
        guard let data = await message(2), let result = try? JSONDecoder().decode(HubProxyMeasurement.self, from: data),
              result.milliseconds.isFinite, result.milliseconds >= 0 else {
            if status == .connected, connectedAt == sessionStart { hasMeasurementError = true }
            return
        }
        if status == .connected, connectedAt == sessionStart { measurement = result }
    }

    nonisolated static let appliedFingerprintKey = "idhub.tunnelAppliedFingerprint.v1"
    nonisolated static let activeNodeNameKey = "idhub.tunnelActiveNodeName.v1"
    nonisolated static let lastDisconnectReasonKey = "idhub.tunnelLastDisconnectReason.v1"
    nonisolated static let lastDisconnectAtKey = "idhub.tunnelLastDisconnectAt.v1"

    var appliedFingerprint: String? {
        UserDefaults.standard.string(forKey: Self.appliedFingerprintKey)
    }

    /// 出口验证:先由扩展经代理出口测 IP,再从 App 路径查出口
    /// IP/国家。两者一致才证明 App 流量真的走了节点;不一致
    /// 如实提示分流可能直连,不假装已代理。
    func verifyEgress() async {
        guard status == .connected, let sessionStart = connectedAt else { return }
        if measurement == nil { await runProxyMeasurement() }
        guard status == .connected, connectedAt == sessionStart else { return }
        guard let url = URL(string: "https://ipinfo.io/json") else { return }
        do {
            let info = try await NetworkHubRequests.publicIP(url, version: 4)
            guard status == .connected, connectedAt == sessionStart else { return }
            egress = HubEgressInfo(
                address: info.address,
                countryCode: info.region,
                organization: info.network,
                matchesProxy: measurement.map { $0.address == info.address },
                checkedAt: Date())
            hasEgressError = false
            verifiedSession = sessionStart
        } catch {
            if status == .connected, connectedAt == sessionStart { hasEgressError = true }
        }
    }

    private func message(_ kind: UInt8) async -> Data? {
        guard let session = manager?.connection as? NETunnelProviderSession else { return nil }
        return await withCheckedContinuation { continuation in
            do { try session.sendProviderMessage(Data([kind])) { continuation.resume(returning: $0) } }
            catch { continuation.resume(returning: nil) }
        }
    }

}

enum NetworkHubLocalSettings {
    static let rules = "LilaShift.NetworkHub.CustomRules.v1"
    static let dnsFilterEnabled = "LilaShift.NetworkHub.DNSFilterEnabled"
    static let dnsFilterAllow = "LilaShift.NetworkHub.DNSFilterAllow"
    static let dnsFilterDeny = "LilaShift.NetworkHub.DNSFilterDeny"

    static func eraseRoutingSettings() {
        let defaults = UserDefaults.standard
        for key in [rules, dnsFilterEnabled, dnsFilterAllow, dnsFilterDeny] {
            defaults.removeObject(forKey: key)
        }
    }
}

struct NetworkHubTunnelView: View {
    let model: NetworkHubModel
    @Environment(\.scenePhase) private var scenePhase
    let tunnel: NetworkHubTunnelController
    @State private var mode = HubTunnelMode.rules
    @State private var nodeID: UUID?
    @State private var dns = HubTunnelDNS.https
    @State private var directDNS = HubTunnelDNSProvider.cloudflare
    @State private var proxyDNS = HubTunnelDNSProvider.cloudflare
    @State private var automatic = false
    @State private var candidateIDs: Set<UUID> = []
    @State private var choosingNodes = false
    @State private var ruleSources = ""
    @State private var selectionReady = false
    @State private var applyingStoredSelection = false
    @State private var selectionNotice: String?
    @AppStorage(NetworkHubLocalSettings.rules) private var rules = ""
    @AppStorage(NetworkHubLocalSettings.dnsFilterEnabled) private var filterEnabled = false
    @AppStorage(NetworkHubLocalSettings.dnsFilterAllow) private var allow = ""
    @AppStorage(NetworkHubLocalSettings.dnsFilterDeny) private var deny = ""

    var body: some View {
        Form {
            connectionSection
            priorityRulesSection
            filterSection
            trafficSection
            measurementSection
            Text(hubText("完整模式需要获授权的网络扩展描述文件。加密解析器可看到查询域名。用于建立连接的 DNS 查询可能联系 Cloudflare，智能分流使用可识别的域名和地址。",
                         "Full mode requires authorized Network Extension provisioning. The selected resolvers see DNS names, and bootstrap queries can contact Cloudflare. Rules use observable domains and addresses."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .navigationTitle(hubText("代理连接", "Proxy connection"))
        .sheet(isPresented: $choosingNodes) {
            HubTunnelNodePicker(nodes: model.nodes, multiple: automatic, selected: $nodeID, candidates: $candidateIDs)
        }
        .task(id: model.nodeLibraryRevision) { reconcileSelection() }
        .onChange(of: nodeID) { _, _ in persistSelection() }
        .onChange(of: candidateIDs) { _, _ in persistSelection() }
        .onChange(of: automatic) { _, _ in persistSelection() }
        .onChange(of: mode) { _, _ in persistSelection() }
        .onChange(of: dns) { _, _ in persistSelection() }
        .onChange(of: directDNS) { _, _ in persistSelection() }
        .onChange(of: proxyDNS) { _, _ in persistSelection() }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                await tunnel.readTraffic()
                do { try await Task.sleep(for: .seconds(2)) }
                catch { return }
            }
        }
    }

    @ViewBuilder private var connectionSection: some View {
        Section(hubText("系统 VPN", "System VPN")) {
            LabeledContent(hubText("状态", "Status"), value: tunnel.statusText)
            if tunnel.status == .connected || tunnel.status == .connecting
                || tunnel.status == .reasserting {
                if let name = tunnel.activeNodeName {
                    LabeledContent(hubText("节点", "Node"), value: name).privacySensitive()
                }
                if tunnel.status == .connected {
                    LabeledContent(hubText("出口", "Egress"), value: tunnel.egressText)
                        .privacySensitive()
                    if let since = tunnel.connectedAt {
                        LabeledContent(hubText("已连接时长", "Connected for")) {
                            Text(since, style: .timer).monospacedDigit()
                        }
                    }
                }
            } else if let last = tunnel.lastDisconnectText {
                LabeledContent(hubText("最近断开", "Last disconnect"), value: last)
            }
            LabeledContent(hubText("可用节点", "Available nodes"), value: "\(model.nodes.count)")
            if model.nodes.isEmpty {
                Text(hubText("节点为 0 个:订阅尚未拉取/解析成功,或订阅被停用。更新后节点会自动出现在这里。",
                             "No nodes: the subscription has not been fetched or parsed yet, or it is disabled."))
                    .font(.footnote).foregroundStyle(.secondary)
                Button(hubText("立即更新订阅", "Refresh subscriptions now"), systemImage: "arrow.clockwise") {
                    model.open()
                    if model.loaded && !model.busy { model.updateAll(dueOnly: false) }
                }.disabled(model.busy)
            }
            if let selectionNotice {
                Text(selectionNotice).font(.footnote).foregroundStyle(.orange)
            }
            if !canConnect, let applied = tunnel.appliedFingerprint,
               applied != currentFingerprint {
                Text(hubText("正在运行的隧道用的是之前的节点/规则设置,当前选择尚未生效。重新连接后才会应用。",
                             "The running tunnel still uses the previous node or rules. Reconnect to apply the current selection."))
                    .font(.footnote).foregroundStyle(.orange)
                Button(hubText("按当前选择重新连接", "Reconnect with current selection"),
                       systemImage: "arrow.triangle.2.circlepath") {
                    reconnect()
                }.disabled(tunnel.busy || (mode != .direct && (automatic ? candidateIDs.count < 2 : nodeID == nil)))
            }
            if canConnect {
                Picker(hubText("模式", "Mode"), selection: $mode) {
                    Text(hubText("智能分流", "Rules")).tag(HubTunnelMode.rules)
                    Text(hubText("全局代理", "Global proxy")).tag(HubTunnelMode.proxy)
                    Text(hubText("全局直连", "Global direct")).tag(HubTunnelMode.direct)
                }
                Picker(hubText("加密 DNS", "Encrypted DNS"), selection: $dns) {
                    ForEach(HubTunnelDNS.allCases) { transport in Text(transport.label).tag(transport) }
                }
                if mode != .proxy {
                    dnsPicker(hubText("直连 DNS", "Direct DNS"), selection: $directDNS)
                }
                if mode != .direct {
                    dnsPicker(hubText("代理 DNS", "Proxy DNS"), selection: $proxyDNS)
                    Toggle(hubText("自动优选与故障切换", "Automatic selection and failover"), isOn: $automatic)
                    // 节点区直接点选,不再进二级页。
                    ForEach(model.nodes) { node in
                        let chosen = automatic ? candidateIDs.contains(node.id) : nodeID == node.id
                        Button {
                            if automatic {
                                if chosen { candidateIDs.remove(node.id) }
                                else if candidateIDs.count < 8 { candidateIDs.insert(node.id) }
                            } else { nodeID = node.id }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(node.displayName)
                                    Text(node.schemeDisplay + " · " + node.host)
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if chosen { Image(systemName: "checkmark") }
                            }
                        }.privacySensitive()
                    }
                    if automatic {
                        Text(hubText("已选", "Selected") + " \(candidateIDs.count) / 8")
                        Text(hubText("自动模式通过候选代理访问 gstatic.com 做 HTTPS 可达性检测，比较延迟并使用 100 毫秒容差。",
                                     "Automatic mode tests HTTPS reachability through your candidate proxies at gstatic.com. It compares latency with a 100 ms tolerance."))
                            .font(.footnote).foregroundStyle(.secondary)
                    } else if let selected = model.nodes.first(where: { $0.id == nodeID }) {
                        Text(selected.displayName).privacySensitive()
                    }
                }
                Button(hubText("连接", "Connect"), systemImage: "power") {
                    Task { await startCurrent() }
                }.disabled(tunnel.busy || (mode != .direct && (automatic ? candidateIDs.count < 2 : nodeID == nil)))
            } else {
                Button(hubText("断开", "Disconnect"), systemImage: "stop.circle") { tunnel.stop() }
                    .disabled(tunnel.status == .disconnecting)
            }
            if tunnel.busy { ProgressView() }
            if let error = tunnel.error { Text(error).foregroundStyle(.secondary) }
        }
    }

    @ViewBuilder private var priorityRulesSection: some View {
        if mode == .rules, canConnect {
            Section(hubText("优先规则", "Priority rules")) {
                TextEditor(text: $rules).frame(minHeight: 110)
                    .font(.body.monospaced()).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .accessibilityLabel(hubText("自定义规则", "Custom rules"))
                Text("DOMAIN-SUFFIX, example.net, DIRECT\nIP-CIDR6, fd00::/8, DIRECT")
                    .font(.caption).foregroundStyle(.secondary)
                Text(hubText("按行匹配域名、关键词、CIDR 和规则集。用 DIRECT、PROXY 或 REJECT，FINAL 位于末尾。",
                             "Match domains, keywords, CIDRs and rule sets in order. Use DIRECT, PROXY or REJECT. FINAL goes last."))
                    .font(.footnote).foregroundStyle(.secondary)
                domainEditor(hubText("HTTPS 规则集来源", "HTTPS rule-set sources"), value: $ruleSources)
                    .privacySensitive()
                Text("feed=https://example.net/rules.json\nRULE-SET, feed, DIRECT")
                    .font(.caption.monospaced()).foregroundStyle(.secondary)
                Text(hubText("连接时从来源下载 sing-box JSON 规则集。GEOIP 引用 CIDR 规则集，GEOSITE 引用域名规则集。来源可看到本次请求的出口 IP。",
                             "Connect downloads these sing-box JSON rule sets. GEOIP references CIDRs and GEOSITE references domains. The source can see the request’s egress IP."))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var filterSection: some View {
        if canConnect {
            Section(hubText("DNS 域名过滤", "DNS domain filtering")) {
                Toggle(hubText("启用自定义过滤", "Use custom filtering"), isOn: $filterEnabled)
                if filterEnabled {
                    domainEditor(hubText("白名单", "Allow list"), value: $allow)
                    domainEditor(hubText("黑名单", "Block list"), value: $deny)
                    Text(hubText("每行一个域名。规则匹配该域名及其子域名，白名单和关键服务优先。",
                                 "Use one domain per line. Entries match the domain and its subdomains. Allow-listed and critical services take priority."))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private var trafficSection: some View {
        if tunnel.status == .connected {
            Section(hubText("本次连接的隧道流量", "Tunnel traffic this session")) {
                if let bytes = tunnel.uploaded { LabeledContent(hubText("上传", "Upload"), value: formatted(bytes)) }
                if let bytes = tunnel.downloaded { LabeledContent(hubText("下载", "Download"), value: formatted(bytes)) }
                if let bytes = tunnel.residentMemory {
                    LabeledContent(hubText("扩展驻留内存", "Extension resident memory"), value: formatted(bytes))
                }
                if let routes = tunnel.routeTraffic {
                    LabeledContent(hubText("直连载荷 ↑ / ↓", "Direct payload ↑ / ↓"),
                                   value: formatted(routes.directUpload) + " / " + formatted(routes.directDownload))
                    LabeledContent(hubText("代理载荷 ↑ / ↓", "Proxy payload ↑ / ↓"),
                                   value: formatted(routes.proxyUpload) + " / " + formatted(routes.proxyDownload))
                    LabeledContent(hubText("已放行的规则命中", "Accepted rule matches"), value: routes.routeMatches.formatted())
                }
                if let since = tunnel.connectedAt {
                    LabeledContent(hubText("已连接", "Connected for")) {
                        Text(since, style: .timer).monospacedDigit()
                    }
                }
                if let latest = tunnel.samples.last {
                    LabeledContent(hubText("实时上传", "Upload rate"), value: rate(latest.uploadPerSecond))
                    LabeledContent(hubText("实时下载", "Download rate"), value: rate(latest.downloadPerSecond))
                    Chart(tunnel.samples) { point in
                        LineMark(x: .value("Time", point.date), y: .value("Bytes per second", point.uploadPerSecond))
                            .foregroundStyle(by: .value("Direction", hubText("上传", "Upload")))
                        LineMark(x: .value("Time", point.date), y: .value("Bytes per second", point.downloadPerSecond))
                            .foregroundStyle(by: .value("Direction", hubText("下载", "Download")))
                    }
                    .frame(minHeight: 150)
                    .accessibilityLabel(hubText("本次隧道流量速率图", "Tunnel traffic rates for this session"))
                }
            }
        }
    }

    @ViewBuilder private var measurementSection: some View {
        if tunnel.status == .connected {
            Section(hubText("真实代理路径", "Proxy outbound")) {
                Text(hubText("测量会通过所选代理请求 ipify.org,并从 App 路径向 ipinfo.io 查询出口国家。两者可看到出口 IP。",
                             "The measurement contacts ipify.org through the selected proxy and ipinfo.io from the app path for the egress country. Both can see the egress IP."))
                    .font(.footnote).foregroundStyle(.secondary)
                Button(hubText("检测代理出口与耗时", "Measure proxy egress and latency")) {
                    Task { await tunnel.verifyEgress() }
                }.disabled(tunnel.measuring)
                if tunnel.measuring { ProgressView() }
                if let result = tunnel.measurement {
                    LabeledContent(hubText("代理出口 IP", "Proxy egress IP"), value: result.address).privacySensitive()
                    LabeledContent(hubText("HTTPS 耗时", "HTTPS latency"), value: hubMilliseconds(result.milliseconds))
                }
                if let egress = tunnel.egress {
                    LabeledContent(hubText("App 路径出口 IP", "App-path egress IP"), value: egress.address)
                        .privacySensitive()
                    if let country = egress.countryName {
                        LabeledContent(hubText("出口国家或地区", "Egress country or region"), value: country)
                    }
                    if let organization = egress.organization {
                        LabeledContent(hubText("出口网络", "Egress network"), value: organization)
                            .privacySensitive()
                    }
                    if egress.matchesProxy == true {
                        Text(hubText("App 流量出口与代理出口一致,已确认走节点。",
                                     "App traffic egress matches the proxy egress."))
                            .font(.footnote).foregroundStyle(.secondary)
                    } else if egress.matchesProxy == false {
                        Text(hubText("App 流量出口与代理出口不一致:当前分流可能让 App 流量直连,请检查模式与规则。",
                                     "App traffic egress differs from the proxy egress. Current routing may send app traffic direct."))
                            .font(.footnote).foregroundStyle(.orange)
                    }
                }
                if tunnel.hasEgressError {
                    Text(hubText("出口国家查询未取得结果,代理出口测量结果仍以上方为准。",
                                 "The egress country lookup returned no result."))
                        .font(.footnote)
                }
                if tunnel.hasMeasurementError {
                    Text(hubText("检测未取得结果。请确认已使用代理并间隔至少 15 秒重试。",
                                 "No measurement was returned. Confirm a proxy is active and wait at least 15 seconds between checks."))
                        .font(.footnote)
                }
            }
        }
    }

    private var currentFingerprint: String {
        let manual = model.nodes.first { $0.id == nodeID }.map(HubNodeIdentity.hash(for:)) ?? ""
        // 手动模式实际只用所选节点,残留候选不进指纹,免得
        // 误报当前选择尚未生效。
        let candidates = automatic
            ? model.nodes.filter { candidateIDs.contains($0.id) }
                .map(HubNodeIdentity.hash(for:)).sorted().joined(separator: ",")
            : ""
        let material = [mode.rawValue, dns.rawValue, directDNS.rawValue, proxyDNS.rawValue,
                        automatic ? "auto" : "manual", manual, candidates, rules,
                        filterEnabled ? allow + "|" + deny : ""].joined(separator: "\u{0}")
        return SHA256.hash(data: Data(material.utf8))
            .map { String(format: "%02x", $0) }.joined()
    }

    private func startCurrent() async {
        let filter = HubDNSFilter(enabled: filterEnabled, allowedDomains: allow, blockedDomains: deny)
        // 手动选节点就只用选的那个:automaticNodes 传空走单
        // 节点出站,不再静默补成多候选自动优选。只有用户打开
        // 自动优选且选了至少 2 个候选时才多候选故障切换。
        let candidates = automatic && candidateIDs.count >= 2
            ? model.nodes.filter { candidateIDs.contains($0.id) }
            : []
        await tunnel.start(mode: mode, node: model.nodes.first { $0.id == nodeID }, dns: dns,
                           rules: rules, filter: filter, automaticNodes: candidates,
                           directDNS: directDNS, proxyDNS: proxyDNS,
                           ruleSources: ruleSources, fingerprint: currentFingerprint)
    }

    private func reconnect() {
        Task {
            tunnel.stop(reason: nil)
            // stop() 先关按需落盘再断,比以前慢,多等一会儿。
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(500))
                tunnel.updateStatus()
                if tunnel.status == .disconnected || tunnel.status == .invalid { break }
            }
            guard tunnel.status == .disconnected || tunnel.status == .invalid else {
                tunnel.error = hubText("上一次连接还没完全断开,本次重新连接未执行,请稍后再试。",
                                       "The previous connection has not fully disconnected yet, so reconnect was not run. Try again shortly.")
                return
            }
            await startCurrent()
        }
    }

    /// 选中恢复:手动/自动模式、手动节点、候选节点都按稳定身份
    /// 哈希恢复,重启/刷新/重连不丢;节点真被删才清除并明说,
    /// 订阅停用或尚未拉取时保留存量不误清。自动模式不覆盖手动
    /// 选择,手动选择也不被延迟优选改写。
    private func reconcileSelection() {
        guard model.loaded else { return }
        applyingStoredSelection = true
        defer { applyingStoredSelection = false }
        var snapshot = HubNodeSelectionStore.load()
        let allNodes = model.library.subscriptions.flatMap(\.nodes)
        let enabled = model.nodes
        if snapshot.manualHash == nil,
           let legacy = UserDefaults.standard.string(forKey: "idhub.selectedNode.v1"),
           let legacyID = UUID(uuidString: legacy),
           let node = allNodes.first(where: { $0.id == legacyID }) {
            snapshot.manualHash = HubNodeIdentity.hash(for: node)
            snapshot.manualID = node.id
            UserDefaults.standard.removeObject(forKey: "idhub.selectedNode.v1")
            HubNodeSelectionStore.save(snapshot)
        }
        if !selectionReady {
            automatic = snapshot.automatic
            if let value = snapshot.mode.flatMap(HubTunnelMode.init(rawValue:)) { mode = value }
            if let value = snapshot.dns.flatMap(HubTunnelDNS.init(rawValue:)) { dns = value }
            if let value = snapshot.directDNS.flatMap(HubTunnelDNSProvider.init(rawValue:)) {
                directDNS = value
            }
            if let value = snapshot.proxyDNS.flatMap(HubTunnelDNSProvider.init(rawValue:)) {
                proxyDNS = value
            }
        }
        let librarySettled = !allNodes.isEmpty
            || model.library.subscriptions.contains { $0.updated != nil }
        var changed = false
        if snapshot.manualHash != nil || snapshot.manualID != nil {
            if let node = findNode(hash: snapshot.manualHash, id: snapshot.manualID, in: enabled) {
                nodeID = node.id
                let hash = HubNodeIdentity.hash(for: node)
                if snapshot.manualHash != hash || snapshot.manualID != node.id {
                    snapshot.manualHash = hash
                    snapshot.manualID = node.id
                    changed = true
                }
            } else if findNode(hash: snapshot.manualHash, id: snapshot.manualID, in: allNodes) != nil {
                nodeID = nil
                selectionNotice = hubText("已选节点所在订阅已停用,启用后会自动恢复选择。",
                                          "The selected node's subscription is disabled. The selection returns when it is enabled.")
            } else if librarySettled {
                snapshot.manualHash = nil
                snapshot.manualID = nil
                nodeID = nil
                changed = true
                selectionNotice = hubText("之前选择的节点已不存在,已清除选择,请重新选择节点。",
                                          "The previously selected node no longer exists. Please choose another node.")
            }
        }
        if !snapshot.candidateHashes.isEmpty || !snapshot.candidateIDs.isEmpty {
            var restored: Set<UUID> = []
            var keptHashes: [String] = []
            var keptIDs: [String] = []
            let pairs = zip(snapshot.candidateHashes + Array(
                                repeating: "", count: max(0, snapshot.candidateIDs.count - snapshot.candidateHashes.count)),
                            snapshot.candidateIDs + Array(
                                repeating: "", count: max(0, snapshot.candidateHashes.count - snapshot.candidateIDs.count)))
            for (hash, idText) in pairs {
                let id = UUID(uuidString: idText)
                if let node = findNode(hash: hash.isEmpty ? nil : hash, id: id, in: enabled) {
                    restored.insert(node.id)
                    keptHashes.append(HubNodeIdentity.hash(for: node))
                    keptIDs.append(node.id.uuidString)
                } else if findNode(hash: hash.isEmpty ? nil : hash, id: id, in: allNodes) != nil
                            || !librarySettled {
                    keptHashes.append(hash)
                    keptIDs.append(idText)
                }
            }
            candidateIDs = restored
            if keptHashes != snapshot.candidateHashes || keptIDs != snapshot.candidateIDs {
                if keptHashes.count < snapshot.candidateHashes.count, librarySettled {
                    selectionNotice = hubText("部分自动候选节点已不存在,已从候选中移除。",
                                              "Some automatic candidates no longer exist and were removed.")
                }
                snapshot.candidateHashes = keptHashes
                snapshot.candidateIDs = keptIDs
                changed = true
            }
        }
        if changed { HubNodeSelectionStore.save(snapshot) }
        selectionReady = true
    }

    private func findNode(hash: String?, id: UUID?, in nodes: [HubNode]) -> HubNode? {
        if let id, let node = nodes.first(where: { $0.id == id }) { return node }
        guard let hash else { return nil }
        return nodes.first { HubNodeIdentity.hash(for: $0) == hash }
    }

    private func persistSelection() {
        guard selectionReady, !applyingStoredSelection else { return }
        var snapshot = HubNodeSelectionStore.load()
        snapshot.automatic = automatic
        snapshot.mode = mode.rawValue
        snapshot.dns = dns.rawValue
        snapshot.directDNS = directDNS.rawValue
        snapshot.proxyDNS = proxyDNS.rawValue
        if let node = model.nodes.first(where: { $0.id == nodeID }) {
            snapshot.manualHash = HubNodeIdentity.hash(for: node)
            snapshot.manualID = node.id
        }
        let candidates = model.nodes.filter { candidateIDs.contains($0.id) }
        if !candidates.isEmpty || candidateIDs.isEmpty {
            var hashes = candidates.map(HubNodeIdentity.hash(for:))
            var ids = candidates.map { $0.id.uuidString }
            // 停用订阅里的候选不在当前列表中,持久化时保留存量,
            // 启用后自动恢复,不被一次无关的设置变更清掉。
            let allNodes = model.library.subscriptions.flatMap(\.nodes)
            for (hash, id) in zip(snapshot.candidateHashes, snapshot.candidateIDs)
            where !ids.contains(id) {
                if let node = findNode(hash: hash, id: UUID(uuidString: id), in: allNodes),
                   !model.nodes.contains(where: { $0.id == node.id }) {
                    hashes.append(hash)
                    ids.append(id)
                }
            }
            snapshot.candidateHashes = hashes
            snapshot.candidateIDs = ids
        }
        HubNodeSelectionStore.save(snapshot)
    }

    private func dnsPicker(_ label: String, selection: Binding<HubTunnelDNSProvider>) -> some View {
        Picker(label, selection: selection) {
            ForEach(HubTunnelDNSProvider.allCases) { provider in Text(provider.rawValue).tag(provider) }
        }
    }

    private func domainEditor(_ label: String, value: Binding<String>) -> some View {
        VStack(alignment: .leading) {
            Text(label).font(.subheadline)
            TextEditor(text: value).frame(minHeight: 76)
                .font(.body.monospaced()).textInputAutocapitalization(.never).autocorrectionDisabled()
                .accessibilityLabel(label)
        }
    }

    static var providerIsEmbedded: Bool { NetworkHubTunnelController.providerIdentifier != nil }

    private var canConnect: Bool { tunnel.status == .invalid || tunnel.status == .disconnected }

    private func rate(_ value: Double) -> String {
        let bounded = min(max(0, value), Double(Int64.max).nextDown)
        return formatted(UInt64(bounded)) + "/s"
    }

    private func formatted(_ value: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: value), countStyle: .binary)
    }
}


private struct HubTunnelNodePicker: View {
    let nodes: [HubNode]
    let multiple: Bool
    @Binding var selected: UUID?
    @Binding var candidates: Set<UUID>
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(nodes.filter { query.isEmpty || $0.displayName.localizedCaseInsensitiveContains(query) }) { node in
                    let chosen = multiple ? candidates.contains(node.id) : selected == node.id
                    Button {
                        if multiple {
                            if chosen { candidates.remove(node.id) }
                            else { candidates.insert(node.id) }
                        } else {
                            selected = node.id
                            dismiss()
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(node.displayName)
                                Text(node.schemeDisplay + " · " + node.host)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if chosen { Image(systemName: "checkmark").accessibilityHidden(true) }
                        }
                    }
                    .accessibilityAddTraits(chosen ? [.isSelected] : [])
                    .disabled(multiple && !chosen && candidates.count >= 8)
                    .privacySensitive()
                }
            }
            .searchable(text: $query)
            .navigationTitle(multiple ? hubText("候选节点", "Candidate nodes") : hubText("选择节点", "Choose a node"))
            .toolbar {
                Button(hubText("完成", "Done")) { dismiss() }
            }
        }
    }
}

// MARK: - 节点选择持久化

/// 只存稳定身份哈希与节点 UUID,不存凭据明文。手动/自动模式、
/// 手动节点、自动候选、模式与 DNS 选择一起持久化,重启、订阅
/// 刷新、节点重解析、隧道重连后按身份恢复。
enum HubNodeSelectionStore {
    struct Snapshot {
        var automatic = false
        var manualHash: String?
        var manualID: UUID?
        var candidateHashes: [String] = []
        var candidateIDs: [String] = []
        var mode: String?
        var dns: String?
        var directDNS: String?
        var proxyDNS: String?
    }

    private static let prefix = "idhub.selection.v2."

    static func load() -> Snapshot {
        let defaults = UserDefaults.standard
        var snapshot = Snapshot()
        snapshot.automatic = defaults.bool(forKey: prefix + "automatic")
        snapshot.manualHash = defaults.string(forKey: prefix + "manualHash")
        snapshot.manualID = defaults.string(forKey: prefix + "manualID")
            .flatMap(UUID.init(uuidString:))
        snapshot.candidateHashes = defaults.stringArray(forKey: prefix + "candidateHashes") ?? []
        snapshot.candidateIDs = defaults.stringArray(forKey: prefix + "candidateIDs") ?? []
        snapshot.mode = defaults.string(forKey: prefix + "mode")
        snapshot.dns = defaults.string(forKey: prefix + "dns")
        snapshot.directDNS = defaults.string(forKey: prefix + "directDNS")
        snapshot.proxyDNS = defaults.string(forKey: prefix + "proxyDNS")
        return snapshot
    }

    static func save(_ snapshot: Snapshot) {
        let defaults = UserDefaults.standard
        defaults.set(snapshot.automatic, forKey: prefix + "automatic")
        set(snapshot.manualHash, forKey: prefix + "manualHash", in: defaults)
        set(snapshot.manualID?.uuidString, forKey: prefix + "manualID", in: defaults)
        defaults.set(snapshot.candidateHashes, forKey: prefix + "candidateHashes")
        defaults.set(snapshot.candidateIDs, forKey: prefix + "candidateIDs")
        set(snapshot.mode, forKey: prefix + "mode", in: defaults)
        set(snapshot.dns, forKey: prefix + "dns", in: defaults)
        set(snapshot.directDNS, forKey: prefix + "directDNS", in: defaults)
        set(snapshot.proxyDNS, forKey: prefix + "proxyDNS", in: defaults)
    }

    private static func set(_ value: String?, forKey key: String, in defaults: UserDefaults) {
        if let value { defaults.set(value, forKey: key) }
        else { defaults.removeObject(forKey: key) }
    }

    static func erase() {
        let defaults = UserDefaults.standard
        for key in ["automatic", "manualHash", "manualID", "candidateHashes",
                    "candidateIDs", "mode", "dns", "directDNS", "proxyDNS"] {
            defaults.removeObject(forKey: prefix + key)
        }
        defaults.removeObject(forKey: "idhub.selectedNode.v1")
        defaults.removeObject(forKey: NetworkHubTunnelController.appliedFingerprintKey)
    }

    /// 已选节点被编辑(改凭据/配置)时身份跟随新配置。
    static func followEditedNode(_ node: HubNode) {
        var snapshot = load()
        var changed = false
        if snapshot.manualID == node.id {
            snapshot.manualHash = HubNodeIdentity.hash(for: node)
            changed = true
        }
        if let index = snapshot.candidateIDs.firstIndex(of: node.id.uuidString),
           index < snapshot.candidateHashes.count {
            snapshot.candidateHashes[index] = HubNodeIdentity.hash(for: node)
            changed = true
        }
        if changed { save(snapshot) }
    }
}

// MARK: - 强制分流规则

/// 注入在用户规则之前:国外 AI 与 Google 登录/图片域名走代理,
/// 国内 AI 与国内服务直连。核心同表做 DNS 分流(国外代理 DNS、
/// 国内直连 DNS),这里补齐核心表缺的 google.com 等后缀,并保证
/// 用户 FINAL,DIRECT 时国外 AI 仍走节点。
enum HubRoutingRules {
    static let foreignProxyDomains = [
        "gemini.google.com", "aistudio.google.com", "ai.google.dev",
        "generativelanguage.googleapis.com", "notebooklm.google.com",
        "googleapis.com", "gstatic.com", "googleusercontent.com", "ggpht.com",
        "accounts.google.com", "myaccount.google.com", "google.com",
        "chatgpt.com", "openai.com", "oaistatic.com", "oaiusercontent.com",
        "claude.ai", "claude.com", "anthropic.com", "perplexity.ai"
    ]

    static let domesticDirectDomains = [
        "doubao.com", "bytedance.com", "volcengine.com", "volces.com",
        "deepseek.com", "kimi.com", "moonshot.cn", "moonshot.ai",
        "qianwen.com", "tongyi.aliyun.com", "aliyun.com",
        "baidu.com", "bdstatic.com", "qq.com", "tencent.com",
        "bilibili.com", "hdslb.com", "aliyuncs.com", "alicdn.com", "cn"
    ]

    /// 按需触发域名:访问这些域名时系统才拉起隧道,不一直
    /// 挂着。取现有国外分流清单,再加 Muse 本体 muse.ai
    /// (现在能直连也保留,直连不通时靠它拉起作备用)。
    static var onDemandDomains: [String] { foreignProxyDomains + ["muse.ai"] }

    static var prependedCount: Int { foreignProxyDomains.count + domesticDirectDomains.count }

    static func merged(userRules: String) -> String {
        let mandatory = foreignProxyDomains.map { "DOMAIN-SUFFIX,\($0),PROXY" }
            + domesticDirectDomains.map { "DOMAIN-SUFFIX,\($0),DIRECT" }
        let user = userRules.trimmingCharacters(in: .whitespacesAndNewlines)
        return (mandatory + (user.isEmpty ? [] : [user])).joined(separator: "\n")
    }
}
