// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum HubTunnelMode: String, CaseIterable, Identifiable, Sendable {
    case rules, proxy, direct
    public var id: Self { self }
}

public enum HubTunnelConfigurationError: Error, LocalizedError {
    case unsupportedNode, unrecognizedParameter, unsafeTLS, missingNode, invalidRule(Int), invalidDomain(Int), invalidCandidates, invalidRuleFeed

    public var errorDescription: String? {
        switch self {
        case .unsupportedNode: "This node format cannot be connected by the current tunnel build."
        case .unrecognizedParameter: "The node uses connection options that cannot be safely converted. Import its sing-box JSON outbound."
        case .unsafeTLS: "The node attempts to disable verification or override the tunnel’s trust and routing settings."
        case .missingNode: "Select a node for this proxy mode."
        case .invalidRule(let index): "Invalid custom rule at entry \(index)."
        case .invalidDomain(let index): "Invalid DNS filtering domain at entry \(index)."
        case .invalidCandidates: "Select two to eight distinct nodes for automatic routing."
        case .invalidRuleFeed: "A rule feed is missing, has the wrong rule type, or uses unsupported source fields."
        }
    }
}

public enum HubTunnelConfiguration {
    public static let ip4Address = "172.19.0.1"
    public static let ip6Address = "fdfe:dcba:9876::1"
    public static let dns4Address = "172.19.0.2"
    public static let dns6Address = "fdfe:dcba:9876::2"
    public static let mtu = 1500

    /// sing-box durations need a unit; URI/Clash fields often carry bare
    /// seconds. Normalize numeric values, pass unit strings through.
    static func duration(_ value: String) -> String {
        Int(value) != nil ? value + "s" : value
    }

    // 六家 AI 中需走线路的三家域名:智能分流下显式 PROXY,排在
    // 自定义 FINAL 之前,用户改 FINAL,DIRECT 也不会把 Muse/
    // ChatGPT/Gemini 打回直连(直连即空白)。DNS 同走代理解析。
    private static let aiProxyDomains = [
        "claude.ai", "anthropic.com", "chatgpt.com", "openai.com", "oaistatic.com",
        "gemini.google.com", "aistudio.google.com", "generativelanguage.googleapis.com",
        "googleapis.com", "gstatic.com",
        // build431 Gemini 登录/图片/API 域名补齐:旧表只有 gemini
        // 本体,登录跳 accounts.google.com、账号页、reCAPTCHA
        // (www.google.com)、前端 API(clients6.google.com)、
        // 头像/生成图(googleusercontent.com)全落 FINAL,智能分流
        // FINAL=DIRECT 时登录与图片直连即断。只加确需域名,不整
        // 个 google.com 一刀切代理。
        "accounts.google.com", "myaccount.google.com", "www.google.com", "google.com", "googleapis.com", "gstatic.com", "googleusercontent.com", "ggpht.com",
        "clients6.google.com", "ogs.google.com", "play.google.com",
        "googleusercontent.com"
    ]
    // 国内 AI 与国内服务必须直连:智能分流默认 FINAL 是代理,
    // 不显式直连的话豆包/DeepSeek/Kimi 全被送进节点,国内站
    // 拒绝境外出口/绕远超时,表现为「网络异常回复没回来」。
    // DNS 同走直连解析,避免代理解析回境外 CDN 地址。
    private static let domesticDirectDomains = [
        "doubao.com", "bytedance.com", "volcengine.com", "volces.com",
        "snssdk.com", "byteimg.com", "bytecdn.cn", "pstatp.com", "toutiao.com",
        "deepseek.com", "kimi.com", "moonshot.cn", "moonshot.ai",
        "qq.com", "tencent.com", "163.com", "126.net", "netease.com",
        "kugou.com", "kuwo.cn", "migu.cn", "bilibili.com", "hdslb.com",
        "baidu.com", "bdstatic.com", "aliyuncs.com", "alicdn.com",
        "cn", "com.cn", "net.cn", "org.cn"
    ]
    private static let criticalDomains = [
        "apple.com", "icloud.com", "icloud-content.com", "mzstatic.com", "wechat.com", "weixin.qq.com",
        "alipay.com", "tenpay.com", "unionpay.com", "icbc.com.cn", "boc.cn", "ccb.com", "abchina.com", "cmbchina.com"
    ]

    public static func make(
        mode: HubTunnelMode, node: HubNode?, dns: HubTunnelDNS = .https, customRules: String = "",
        filter: HubDNSFilter = HubDNSFilter(), automaticNodes: [HubNode] = [],
        directResolver: HubTunnelDNSProvider = .cloudflare, proxyResolver: HubTunnelDNSProvider = .cloudflare,
        ruleFeeds: [HubTunnelRuleFeed] = []
    ) throws -> Data {
        var outbounds: [[String: Any]] = [["type": "direct", "tag": "direct"]]
        if mode != .direct {
            if automaticNodes.isEmpty {
                guard let node else { throw HubTunnelConfigurationError.missingNode }
                outbounds.append(try outbound(node))
            } else {
                let candidates = Set(automaticNodes.map(\.id))
                guard (2...8).contains(automaticNodes.count), candidates.count == automaticNodes.count else {
                    throw HubTunnelConfigurationError.invalidCandidates
                }
                // 候选里混着转换不了的节点格式时跳过它,不让一个坏
                // 节点拖死整组(订阅 90 个节点格式参差是常态)。
                var tags: [String] = []
                for candidate in automaticNodes {
                    guard var configured = try? outbound(candidate) else { continue }
                    let tag = "node-" + candidate.id.uuidString.lowercased()
                    configured["tag"] = tag
                    outbounds.append(configured)
                    tags.append(tag)
                }
                guard !tags.isEmpty else { throw HubTunnelConfigurationError.unsupportedNode }
                if tags.count == 1 {
                    // 只剩一个能用的:直接当 proxy,不套 urltest。
                    outbounds[outbounds.count - 1]["tag"] = "proxy"
                } else {
                    outbounds.append([
                        "type": "urltest", "tag": "proxy", "outbounds": tags,
                        "url": "https://www.gstatic.com/generate_204", "interval": "1m",
                        "idle_timeout": "30m", "tolerance": 100, "interrupt_exist_connections": true
                    ])
                }
            }
        }
        let throughProxy = mode != .direct
        let bootstrap = resolver("bootstrap", protocol: .https, provider: .ali, detour: nil)
        let directDNS = resolver("direct-dns", protocol: dns, provider: directResolver, detour: nil)
        let resolverName = throughProxy ? "proxy-dns" : "direct-dns"
        var servers = [bootstrap, directDNS]
        if throughProxy {
            servers.append(resolver("proxy-dns", protocol: dns, provider: proxyResolver, detour: "proxy"))
        }
        var rules: [[String: Any]] = [
            ["action": "sniff"],
            ["protocol": "dns", "action": "hijack-dns"],
            ["ip_cidr": [dns4Address + "/32", dns6Address + "/128"], "port": 53, "action": "hijack-dns"]
        ]
        var finalOutbound = throughProxy ? "proxy" : "direct"
        var inlineRules: [[String: Any]] = []
        if mode == .rules {
            guard ruleFeeds.count <= 4, Set(ruleFeeds.map(\.name)).count == ruleFeeds.count else {
                throw HubTunnelConfigurationError.invalidRuleFeed
            }
            let custom = try HubTunnelCustomRule.parse(customRules)
            for rule in custom {
                if let type = rule.referenceType,
                   !ruleFeeds.contains(where: { $0.name == rule.value && $0.supports(type) }) {
                    throw HubTunnelConfigurationError.invalidRuleFeed
                }
            }
            inlineRules = ruleFeeds.map(\.coreConfiguration)
            rules += custom.filter { !$0.isFinal }.map(\.route)
            rules.append(["domain_suffix": domesticDirectDomains, "outbound": "direct"])
            rules.append(["domain_suffix": aiProxyDomains, "outbound": "proxy"])
            rules += [
                ["ip_is_private": true, "outbound": "direct"],
                [
                    "domain_suffix": criticalDomains + ["taobao.com", "tmall.com", "jd.com", "pinduoduo.com"],
                    "outbound": "direct"
                ]
            ]
            if let final = custom.last, final.isFinal {
                if final.policy == "reject" {
                    rules.append(["inbound": ["packet-flow"], "action": "reject"])
                } else {
                    finalOutbound = final.policy
                }
            }
        }
        var dnsRules = try filter.rules(resolver: resolverName, protected: criticalDomains)
        if mode == .rules {
            let directRule: [String: Any] = ["domain_suffix": criticalDomains, "action": "route", "server": "direct-dns"]
            dnsRules.insert(directRule, at: 0)
            dnsRules.insert(["domain_suffix": aiProxyDomains, "action": "route", "server": "proxy-dns"], at: 0)
            dnsRules.insert(["domain_suffix": domesticDirectDomains, "action": "route", "server": "direct-dns"], at: 0)
        }
        let root: [String: Any] = [
            "inbounds": [[
                "type": "tun", "tag": "packet-flow", "mtu": mtu, "stack": "gvisor",
                "address": [ip4Address + "/30", ip6Address + "/126"],
                "auto_route": true, "dns_mode": "hijack",
                "dns_address": [dns4Address, dns6Address]
            ]],
            "outbounds": outbounds,
            "dns": ["servers": servers, "final": resolverName, "rules": dnsRules, "cache_capacity": 1024],
            "route": ["rules": rules, "final": finalOutbound, "rule_set": inlineRules,
                      "default_domain_resolver": "bootstrap"]
        ]
        let data = try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
        guard data.count <= 262_144 else { throw HubError.tooLarge }
        return data
    }

    private static func resolver(
        _ tag: String, protocol proto: HubTunnelDNS, provider: HubTunnelDNSProvider, detour: String?
    ) -> [String: Any] {
        let host = provider.hostname(for: proto)
        let directAddress = tag == "bootstrap" ? "223.5.5.5" : (provider == .cloudflare && detour == nil ? "1.1.1.1" : nil)
        var result: [String: Any] = [
            "type": proto.rawValue, "tag": tag, "server": directAddress ?? host,
            "server_port": proto == .https ? 443 : 853, "tls": ["server_name": host]
        ]
        if proto == .https { result["path"] = "/dns-query" }
        if directAddress == nil { result["domain_resolver"] = "bootstrap" }
        result["detour"] = detour
        return result
    }

    private static func outbound(_ node: HubNode) throws -> [String: Any] {
        let allowed = ["vless", "vmess", "trojan", "shadowsocks", "hysteria", "hysteria2", "tuic", "socks", "http", "anytls", "snell", "shadowtls"]
        var result: [String: Any]
        switch node.format {
        case .singBox:
            guard let raw = try JSONSerialization.jsonObject(with: Data(node.configuration.utf8)) as? [String: Any],
                  let type = raw["type"] as? String, allowed.contains(type),
                  let server = raw["server"] as? String,
                  HubSubscriptionParser.port(raw["server_port"]) == Int(node.port) else {
                throw HubTunnelConfigurationError.unsupportedNode
            }
            // The stored node identity must match the outbound it connects
            // to (host compared case-insensitively, IPv6 brackets ignored;
            // https is the TLS form of the http outbound type).
            let bareServer = server.hasPrefix("[") && server.hasSuffix("]")
                ? String(server.dropFirst().dropLast()) : server
            let expectedType = node.scheme == "https" ? "http" : node.scheme
            guard bareServer.lowercased() == node.host.lowercased(), type == expectedType else {
                throw HubTunnelConfigurationError.unsupportedNode
            }
            result = raw
        case .uri:
            result = try uriOutbound(node)
        case .clash:
            result = try clashOutbound(node)
        }
        let blocked = ["detour", "domain_resolver", "bind_interface", "inet4_bind_address", "inet6_bind_address",
                       "routing_mark", "network_namespace", "netns"]
        if blocked.contains(where: { result[$0] != nil }) { throw HubTunnelConfigurationError.unsafeTLS }
        if let options = result["tls"] {
            guard let tls = options as? [String: Any] else { throw HubTunnelConfigurationError.unrecognizedParameter }
            let untrusted = ["certificate", "certificate_path", "certificate_provider", "certificate_public_key_sha256",
                             "client_certificate", "client_certificate_path", "client_key", "client_key_path",
                             "spoof", "spoof_method", "kernel_rx", "kernel_tx"]
            // Hysteria2 订阅普遍以 insecure=1 / skip-cert-verify 下发
            // (节点证书与 SNI 不匹配),按服务商配置放行;其余协议仍拦截。
            guard tls["insecure"] as? Bool != true || result["type"] as? String == "hysteria2",
                  !untrusted.contains(where: { tls[$0] != nil }),
                  (tls["ech"] as? [String: Any])?["config_path"] == nil else {
                throw HubTunnelConfigurationError.unsafeTLS
            }
        }
        result["tag"] = "proxy"
        return result
    }

    private static func uriOutbound(_ node: HubNode) throws -> [String: Any] {
        _ = try HubSubscriptionParser.parseURI(node.configuration)
        if node.scheme == "vmess", let separator = node.configuration.range(of: "://") {
            // Base64-JSON form, optionally with a #remark fragment (parseURI
            // accepts it, so conversion must strip it the same way).
            let payload = String(node.configuration[separator.upperBound...].prefix(while: { $0 != "#" }))
            if !payload.contains("@"), let data = HubSubscriptionParser.base64(payload) {
                return try vmessJSONOutbound(node, data: data)
            }
        }
        guard let url = URLComponents(string: node.configuration) else { throw HubTunnelConfigurationError.unsupportedNode }
        var options: [String: String] = [:]
        for option in url.queryItems ?? [] { options[option.name.lowercased()] = option.value ?? "" }
        for key in ["allowinsecure", "insecure", "skip-cert-verify", "skipcertverify"] {
            // Hysteria2 的 insecure=1 留给 tls() 转成 tls.insecure,
            // 其余协议跳过证书校验仍拦截。
            if ["hysteria2", "hy2"].contains(node.scheme) { continue }
            if let v = options.removeValue(forKey: key), !["0", "false", ""].contains(v.lowercased()) {
                throw HubTunnelConfigurationError.unsafeTLS
            }
        }
        var result: [String: Any] = ["server": node.host, "server_port": Int(node.port)]
        switch node.scheme {
        case "vless":
            guard let user = url.user, UUID(uuidString: user) != nil,
                  ["none", ""].contains(options.removeValue(forKey: "encryption") ?? "") else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            result["type"] = "vless"
            result["uuid"] = user
            result["flow"] = options.removeValue(forKey: "flow")
            result["tls"] = try tls(&options, defaultEnabled: false)
            result["transport"] = try transport(&options)
        case "vmess":
            guard let user = url.user, UUID(uuidString: user) != nil, url.password == nil else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            result["type"] = "vmess"
            result["uuid"] = user
            result["security"] = options.removeValue(forKey: "scy") ?? options.removeValue(forKey: "cipher") ?? "auto"
            if let aid = options.removeValue(forKey: "aid"), let value = Int(aid) { result["alter_id"] = value }
            result["tls"] = try tls(&options, defaultEnabled: false)
            result["transport"] = try transport(&options)
        case "anytls":
            guard let password = url.user, !password.isEmpty, url.password == nil else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            result["type"] = "anytls"
            result["password"] = password
            result["tls"] = try tls(&options, defaultEnabled: true)
            if let v = options.removeValue(forKey: "idle-session-check-interval") { result["idle_session_check_interval"] = duration(v) }
            if let v = options.removeValue(forKey: "idle-session-timeout") { result["idle_session_timeout"] = duration(v) }
            if let v = options.removeValue(forKey: "min-idle-session"), let n = Int(v) { result["min_idle_session"] = n }
        case "hysteria", "hy":
            if let proto = options.removeValue(forKey: "protocol"), proto.lowercased() != "udp" {
                // faketcp/wechat-video etc. have no sing-box equivalent;
                // fail explicitly instead of silently dialing UDP.
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            result["type"] = "hysteria"
            result["auth_str"] = options.removeValue(forKey: "auth") ?? url.user
            if let v = options.removeValue(forKey: "upmbps") ?? options.removeValue(forKey: "up"), let n = Int(v) { result["up_mbps"] = n }
            if let v = options.removeValue(forKey: "downmbps") ?? options.removeValue(forKey: "down"), let n = Int(v) { result["down_mbps"] = n }
            if let obfs = options.removeValue(forKey: "obfs") { result["obfs"] = obfs }
            result["tls"] = try tls(&options, defaultEnabled: true)
        case "snell":
            guard let password = url.user, !password.isEmpty else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            result["type"] = "snell"
            result["psk"] = password
            if let v = options.removeValue(forKey: "version"), let n = Int(v) { result["version"] = n }
            if let obfs = options.removeValue(forKey: "obfs-mode") ?? options.removeValue(forKey: "obfs") {
                var o: [String: Any] = ["mode": obfs]
                if let h = options.removeValue(forKey: "obfs-host") { o["host"] = h }
                result["obfs"] = o
            }
        case "trojan":
            guard let password = url.user, !password.isEmpty, url.password == nil else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            result["type"] = "trojan"
            result["password"] = password
            result["tls"] = try tls(&options, defaultEnabled: true)
            result["transport"] = try transport(&options)
        case "hysteria2", "hy2":
            guard let password = url.user, !password.isEmpty, url.password == nil else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            result["type"] = "hysteria2"
            result["password"] = password
            result["tls"] = try tls(&options, defaultEnabled: true)
            if let obfs = options.removeValue(forKey: "obfs") {
                // Never silently drop obfuscation: an unconverted obfs type
                // or a missing password would fail the handshake opaquely.
                guard ["salamander", "gecko"].contains(obfs),
                      let password = options.removeValue(forKey: "obfs-password"), !password.isEmpty else {
                    throw HubTunnelConfigurationError.unrecognizedParameter
                }
                result["obfs"] = ["type": obfs, "password": password]
            }
            if let v = options.removeValue(forKey: "up"), let n = Int(v.filter(\.isNumber)) { result["up_mbps"] = n }
            if let v = options.removeValue(forKey: "down"), let n = Int(v.filter(\.isNumber)) { result["down_mbps"] = n }
            if let ports = options.removeValue(forKey: "mport") ?? options.removeValue(forKey: "ports") {
                result["server_ports"] = ports.split(separator: ",").map { String($0).replacingOccurrences(of: "-", with: ":") }
            }
            if let v = options.removeValue(forKey: "hop-interval") ?? options.removeValue(forKey: "hop_interval") { result["hop_interval"] = duration(v) }
            options.removeValue(forKey: "pinsha256")
        case "tuic":
            guard let user = url.user, UUID(uuidString: user) != nil, let password = url.password, !password.isEmpty else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            result["type"] = "tuic"
            result["uuid"] = user
            result["password"] = password
            result["tls"] = try tls(&options, defaultEnabled: true)
            result["congestion_control"] = options.removeValue(forKey: "congestion_control") ?? options.removeValue(forKey: "congestion-control")
            result["udp_relay_mode"] = options.removeValue(forKey: "udp_relay_mode") ?? options.removeValue(forKey: "udp-relay-mode")
            if let v = options.removeValue(forKey: "disable-sni") { result["disable_sni"] = ["1", "true"].contains(v.lowercased()) }
            if let v = options.removeValue(forKey: "reduce-rtt") ?? options.removeValue(forKey: "zero-rtt-handshake") {
                result["zero_rtt_handshake"] = ["1", "true"].contains(v.lowercased())
            }
            if let v = options.removeValue(forKey: "heartbeat") { result["heartbeat"] = duration(v) }
            if let v = options.removeValue(forKey: "max-udp-relay-packet-size"), let n = Int(v) { result["max_udp_relay_packet_size"] = n }
        case "socks", "socks5", "http", "https":
            result["type"] = node.scheme.hasPrefix("socks") ? "socks" : "http"
            if node.scheme.hasPrefix("socks") { result["version"] = "5" }
            result["username"] = url.user
            result["password"] = url.password
            // https/http 节点常见参数:跳过校验类必须为关,其余无害提示参数忽略
            for key in ["insecure", "skip-cert-verify", "skipcertverify"] {
                if let v = options.removeValue(forKey: key), !["0", "false", ""].contains(v.lowercased()) {
                    throw HubTunnelConfigurationError.unsafeTLS
                }
            }
            for key in ["udp", "tfo", "fastopen", "fast-open", "mptcp", "tls"] { options.removeValue(forKey: key) }
            if options["sni"] == nil, let host = options.removeValue(forKey: "host") { options["sni"] = host }
            if node.scheme == "https" { result["tls"] = try tls(&options, defaultEnabled: true) }
            else { options.removeValue(forKey: "sni"); options.removeValue(forKey: "security") }
            // sing-box socks outbound has no path field; only http does.
            if !node.scheme.hasPrefix("socks"), !["", "/"].contains(url.path) { result["path"] = url.path }
        case "ss", "shadowsocks":
            result["type"] = "shadowsocks"
            let credentials = try shadowsocksCredentials(node.configuration)
            result["method"] = credentials.0
            result["password"] = credentials.1
            if let plugin = options.removeValue(forKey: "plugin"), !plugin.isEmpty {
                let parts = plugin.split(separator: ";", maxSplits: 1).map(String.init)
                guard let name = parts.first,
                      ["obfs-local", "simple-obfs", "v2ray-plugin", "xray-plugin"].contains(name) else {
                    throw HubTunnelConfigurationError.unrecognizedParameter
                }
                result["plugin"] = name == "simple-obfs" ? "obfs-local" : name
                if parts.count == 2 { result["plugin_opts"] = parts[1] }
            }
            if let v = options.removeValue(forKey: "udp-over-tcp") { result["udp_over_tcp"] = ["1", "true"].contains(v.lowercased()) }
        default:
            throw HubTunnelConfigurationError.unsupportedNode
        }
        // 无害的提示/兼容参数(udp/tfo/备注类)直接忽略,不因多余参数整节点失败;
        // 真正影响连接的参数已在上面逐项转换,跳过校验类已在前面拦截。
        let harmless: Set<String> = ["udp", "tfo", "fastopen", "fast-open", "mptcp", "remark", "group",
                                     "ps", "name", "spx", "pcs", "pcn", "pqv", "extra", "mode", "seed",
                                     "key", "mtu", "congestion", "downmbps", "upmbps", "recv-window",
                                     "recv-window-conn", "disable-mtu-discovery", "auth", "protocol",
                                     "obfs-param", "protocol-param", "remarks", "obfsparam", "protoparam"]
        options = options.filter { !harmless.contains($0.key) }
        guard options.isEmpty,
              ["", "/"].contains(url.path) || ["http", "https", "socks", "socks5"].contains(node.scheme)
        else { throw HubTunnelConfigurationError.unrecognizedParameter }
        return result
    }

    static func tls(_ options: inout [String: String], defaultEnabled: Bool) throws -> [String: Any]? {
        var security = options.removeValue(forKey: "security")?.lowercased() ?? (defaultEnabled ? "tls" : "none")
        if security == "xtls" { security = "tls" }
        if security.isEmpty { security = defaultEnabled ? "tls" : "none" }
        if security == "none", !defaultEnabled {
            // 无 TLS 时 sni/fp/alpn 只是残留提示(如 vmess tls:"" 带 fp),清掉不报错
            for key in ["sni", "fp", "alpn", "pbk", "sid", "ech"] { options.removeValue(forKey: key) }
            return nil
        }
        guard ["tls", "reality"].contains(security) else { throw HubTunnelConfigurationError.unsafeTLS }
        var value: [String: Any] = ["enabled": true]
        // servername 是 sni 的别名(部分订阅两者同时给),都消费掉,
        // 否则残留参数让整节点转换失败。
        let serverName = options.removeValue(forKey: "sni")
        let alias = options.removeValue(forKey: "servername")
        value["server_name"] = serverName ?? alias ?? options.removeValue(forKey: "peer")
        for key in ["allowinsecure", "insecure", "skip-cert-verify", "skipcertverify"] {
            if let v = options.removeValue(forKey: key), ["1", "true"].contains(v.lowercased()) {
                value["insecure"] = true
            }
        }
        if let fingerprint = options.removeValue(forKey: "fp"), !fingerprint.isEmpty {
            value["utls"] = ["enabled": true, "fingerprint": fingerprint]
        }
        if let alpn = options.removeValue(forKey: "alpn"), !alpn.isEmpty {
            value["alpn"] = alpn.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        if let ech = options.removeValue(forKey: "ech"), !ech.isEmpty {
            value["ech"] = ["enabled": true, "config": [ech]]
        }
        options.removeValue(forKey: "pinsha256")
        if security == "reality" {
            guard let publicKey = options.removeValue(forKey: "pbk"),
                  let keyBytes = HubSubscriptionParser.base64(publicKey), keyBytes.count == 32 else {
                throw HubTunnelConfigurationError.unsafeTLS
            }
            if value["utls"] == nil { value["utls"] = ["enabled": true, "fingerprint": "chrome"] }
            let key = keyBytes.base64EncodedString()
                .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
                .trimmingCharacters(in: CharacterSet(charactersIn: "="))
            value["reality"] = ["enabled": true, "public_key": key, "short_id": options.removeValue(forKey: "sid") ?? ""]
        }
        return value
    }

    static func transport(_ options: inout [String: String]) throws -> [String: Any]? {
        var kind = options.removeValue(forKey: "type")?.lowercased() ?? options.removeValue(forKey: "net")?.lowercased() ?? "tcp"
        if kind.isEmpty { kind = "tcp" }
        let header = options.removeValue(forKey: "headertype")?.lowercased() ?? ""
        switch kind {
        case "tcp", "raw", "none":
            if header == "http" {
                // VMess/VLESS TCP+HTTP 伪装 -> sing-box http 传输
                var value: [String: Any] = ["type": "http", "path": options.removeValue(forKey: "path") ?? "/"]
                if let host = options.removeValue(forKey: "host"), !host.isEmpty {
                    value["host"] = host.split(separator: ",").map(String.init)
                }
                options.removeValue(forKey: "method")
                return value
            }
            // srtp/utp/wechat-video/dtls/wireguard 等 UDP 头伪装 sing-box 无对应,按普通 TCP 处理
            options.removeValue(forKey: "host"); options.removeValue(forKey: "path")
            return nil
        case "ws", "websocket":
            var value: [String: Any] = ["type": "ws", "path": options.removeValue(forKey: "path") ?? "/"]
            if let host = options.removeValue(forKey: "host"), !host.isEmpty { value["headers"] = ["Host": host] }
            if let ed = options.removeValue(forKey: "ed") ?? options.removeValue(forKey: "maxearlydata"),
               let n = Int(ed) { value["max_early_data"] = n }
            if let h = options.removeValue(forKey: "earlydataheadername") { value["early_data_header_name"] = h }
            return value
        case "grpc", "gun":
            var value: [String: Any] = ["type": "grpc",
                                         "service_name": options.removeValue(forKey: "servicename") ?? options.removeValue(forKey: "path") ?? ""]
            options.removeValue(forKey: "host"); options.removeValue(forKey: "mode"); options.removeValue(forKey: "authority")
            return value
        case "http", "h2":
            var value: [String: Any] = ["type": "http", "path": options.removeValue(forKey: "path") ?? "/"]
            if let host = options.removeValue(forKey: "host"), !host.isEmpty {
                value["host"] = host.split(separator: ",").map(String.init)
            }
            options.removeValue(forKey: "method")
            return value
        case "httpupgrade":
            var value: [String: Any] = ["type": "httpupgrade", "path": options.removeValue(forKey: "path") ?? "/"]
            if let host = options.removeValue(forKey: "host"), !host.isEmpty { value["host"] = host }
            return value
        case "xhttp", "splithttp":
            // sing-box 无 xhttp 传输,按 httpupgrade 近似转换(mode/extra 为 xhttp 专有参数)
            var value: [String: Any] = ["type": "httpupgrade", "path": options.removeValue(forKey: "path") ?? "/"]
            if let host = options.removeValue(forKey: "host"), !host.isEmpty { value["host"] = host }
            options.removeValue(forKey: "mode"); options.removeValue(forKey: "extra")
            return value
        case "quic", "kcp", "mkcp":
            options.removeValue(forKey: "host"); options.removeValue(forKey: "path"); options.removeValue(forKey: "seed")
            return ["type": "quic"]
        default: throw HubTunnelConfigurationError.unrecognizedParameter
        }
    }

    private static func shadowsocksCredentials(_ raw: String) throws -> (String, String) {
        let payload = String(raw[(raw.range(of: "://")?.upperBound ?? raw.endIndex)...])
        let base = String(payload.prefix(while: { $0 != "#" }))
        let credentials: String?
        if base.contains("@"), let parts = URLComponents(string: raw), let user = parts.user {
            if let password = parts.password { credentials = user + ":" + password }
            else { credentials = HubSubscriptionParser.base64(user).flatMap { String(data: $0, encoding: .utf8) } }
        } else {
            let decoded = HubSubscriptionParser.base64(base).flatMap { String(data: $0, encoding: .utf8) }
            credentials = decoded?.lastIndex(of: "@").flatMap { at in decoded.map { String($0[..<at]) } }
        }
        guard let credentials, let colon = credentials.firstIndex(of: ":"), colon != credentials.startIndex,
              colon < credentials.index(before: credentials.endIndex) else {
            throw HubTunnelConfigurationError.unrecognizedParameter
        }
        return (String(credentials[..<colon]), String(credentials[credentials.index(after: colon)...]))
    }
}
