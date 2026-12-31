// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Yams

extension HubTunnelConfiguration {
    static func vmessJSONOutbound(_ node: HubNode, data: Data) throws -> [String: Any] {
        guard let values = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = values["id"] as? String,
              ["", "1", "2"].contains(try vmessField("v", in: values)),
              ["", "false", "0"].contains(try vmessField("allowInsecure", in: values)),
              ["", "false", "0"].contains(try vmessField("insecure", in: values)) else {
            throw HubTunnelConfigurationError.unrecognizedParameter
        }
        let alterID = try vmessField("aid", in: values)
        guard let alter = Int(alterID.isEmpty ? "0" : alterID), (0...65_535).contains(alter) else {
            throw HubTunnelConfigurationError.unrecognizedParameter
        }
        let cipher = try vmessField("scy", in: values)
        let network = try vmessField("net", in: values).lowercased()
        let header = try vmessField("type", in: values)
        let path = try vmessField("path", in: values)
        let host = try vmessField("host", in: values)
        var transportOptions: [String: String] = ["type": network.isEmpty ? "tcp" : network]
        if !header.isEmpty && header != "none" { transportOptions["headertype"] = header }
        if !host.isEmpty { transportOptions["host"] = host }
        if !path.isEmpty { transportOptions[network == "grpc" ? "servicename" : "path"] = path }
        var result: [String: Any] = [
            "type": "vmess", "server": node.host, "server_port": Int(node.port), "uuid": id,
            "alter_id": alter, "security": cipher.isEmpty ? "auto" : cipher
        ]
        result["transport"] = try transport(&transportOptions)
        var tlsOptions: [String: String] = [:]
        for (key, target) in [("tls", "security"), ("sni", "sni"), ("alpn", "alpn"), ("fp", "fp")] {
            let value = try vmessField(key, in: values)
            if !value.isEmpty { tlsOptions[target] = value }
        }
        result["tls"] = try tls(&tlsOptions, defaultEnabled: false)
        guard transportOptions.isEmpty, tlsOptions.isEmpty else {
            throw HubTunnelConfigurationError.unrecognizedParameter
        }
        return result
    }

    private static func vmessField(_ key: String, in values: [String: Any]) throws -> String {
        guard let value = values[key] else { return "" }
        if let text = value as? String { return text }
        if key == "allowInsecure", let flag = value as? Bool { return flag ? "true" : "false" }
        if let number = value as? NSNumber, String(cString: number.objCType) != "c" { return number.stringValue }
        throw HubTunnelConfigurationError.unrecognizedParameter
    }

    static func clashOutbound(_ node: HubNode) throws -> [String: Any] {
        let parsed = try HubSubscriptionParser.parse(Data(node.configuration.utf8))
        guard let verified = parsed.nodes.first, parsed.nodes.count == 1, verified.host == node.host,
              verified.port == node.port,
              let map = try Yams.compose(yaml: node.configuration)?.sequence?.first?.mapping else {
            throw HubTunnelConfigurationError.unsupportedNode
        }
        var fields: [String: Node] = [:]
        for (key, value) in map {
            guard let name = key.string else { throw HubTunnelConfigurationError.unrecognizedParameter }
            fields[name] = value
        }
        // Expand `<<:` merge keys (anchor-shared Clash fields); explicit
        // keys win, earlier merge sources win over later ones.
        var mergeDepth = 0
        while let merged = fields.removeValue(forKey: "<<") {
            mergeDepth += 1
            guard mergeDepth <= 8 else { throw HubTunnelConfigurationError.unrecognizedParameter }
            let sources: [Node] = merged.sequence.map { Array($0) } ?? [merged]
            for source in sources {
                guard let pairs = source.mapping else {
                    throw HubTunnelConfigurationError.unrecognizedParameter
                }
                for (key, value) in pairs {
                    guard let name = key.string else {
                        throw HubTunnelConfigurationError.unrecognizedParameter
                    }
                    if fields[name] == nil { fields[name] = value }
                }
            }
        }
        guard let rawType = try clashString("type", fields: &fields) else {
            throw HubTunnelConfigurationError.unsupportedNode
        }
        let type = ["hy2": "hysteria2", "shadowsocks": "ss", "socks": "socks5"][rawType] ?? rawType
        for key in ["name", "server", "port"] { fields.removeValue(forKey: key) }
        // Anchor-shared configs may carry an empty flow on non-VLESS nodes.
        if type != "vless", let flow = try clashString("flow", fields: &fields), !flow.isEmpty {
            throw HubTunnelConfigurationError.unrecognizedParameter
        }
        var result: [String: Any] = ["server": node.host, "server_port": Int(node.port)]
        if let udp = try clashFlag("udp", fields: &fields), !udp { result["network"] = "tcp" }
        switch type {
        case "vless", "vmess":
            result["type"] = type
            result["uuid"] = try clashString("uuid", fields: &fields)
            if type == "vless" {
                result["flow"] = try clashString("flow", fields: &fields)
                if let enc = try clashString("encryption", fields: &fields), enc != "none" {
                    throw HubTunnelConfigurationError.unrecognizedParameter
                }
            } else {
                result["security"] = try clashString("cipher", fields: &fields) ?? "auto"
                if let alterID = try clashString("alterId", fields: &fields) ?? clashString("alter-id", fields: &fields) {
                    guard let value = Int(alterID), (0...65_535).contains(value) else {
                        throw HubTunnelConfigurationError.unrecognizedParameter
                    }
                    result["alter_id"] = value
                }
            }
        case "ss":
            result["type"] = "shadowsocks"
            result["method"] = try clashString("cipher", fields: &fields)
            result["password"] = try clashString("password", fields: &fields)
            if let plugin = try clashString("plugin", fields: &fields) {
                guard ["obfs", "obfs-local", "simple-obfs", "v2ray-plugin", "xray-plugin"].contains(plugin) else {
                    throw HubTunnelConfigurationError.unrecognizedParameter
                }
                result["plugin"] = plugin == "obfs" || plugin == "simple-obfs" ? "obfs-local" : plugin
                if let opts = fields.removeValue(forKey: "plugin-opts")?.mapping {
                    var pairs: [String] = []
                    for (k, v) in opts {
                        guard let key = k.string else { continue }
                        if let value = v.string { pairs.append("\(key)=\(value)") }
                        else if let flag = v.bool, flag { pairs.append(key) }
                        else if let number = v.int { pairs.append("\(key)=\(number)") }
                    }
                    if !pairs.isEmpty { result["plugin_opts"] = pairs.joined(separator: ";") }
                }
            } else { fields.removeValue(forKey: "plugin-opts") }
            if let v = try clashFlag("udp-over-tcp", fields: &fields) { result["udp_over_tcp"] = v }
        case "trojan", "anytls":
            result["type"] = type
            result["password"] = try clashString("password", fields: &fields)
            if type == "anytls" {
                if let v = try clashString("idle-session-check-interval", fields: &fields) { result["idle_session_check_interval"] = duration(v) }
                if let v = try clashString("idle-session-timeout", fields: &fields) { result["idle_session_timeout"] = duration(v) }
                if let v = fields.removeValue(forKey: "min-idle-session")?.int { result["min_idle_session"] = v }
            }
        case "hysteria2":
            result["type"] = "hysteria2"
            result["password"] = try clashString("password", fields: &fields)
            if let obfs = try clashString("obfs", fields: &fields) {
                result["obfs"] = ["type": obfs, "password": try clashString("obfs-password", fields: &fields) ?? ""]
            } else { fields.removeValue(forKey: "obfs-password") }
            if let v = try clashString("up", fields: &fields), let n = Int(v.filter(\.isNumber)) { result["up_mbps"] = n }
            if let v = try clashString("down", fields: &fields), let n = Int(v.filter(\.isNumber)) { result["down_mbps"] = n }
            if let ports = try clashString("ports", fields: &fields) {
                result["server_ports"] = ports.split(separator: ",").map { String($0).replacingOccurrences(of: "-", with: ":") }
            }
            if let v = try clashString("hop-interval", fields: &fields) { result["hop_interval"] = duration(v) }
        case "hysteria":
            result["type"] = "hysteria"
            result["auth_str"] = try clashString("auth-str", fields: &fields) ?? clashString("auth_str", fields: &fields)
            if let v = try clashString("up", fields: &fields), let n = Int(v.filter(\.isNumber)) { result["up_mbps"] = n }
            if let v = try clashString("down", fields: &fields), let n = Int(v.filter(\.isNumber)) { result["down_mbps"] = n }
            result["obfs"] = try clashString("obfs", fields: &fields)
            fields.removeValue(forKey: "protocol"); fields.removeValue(forKey: "recv-window")
            fields.removeValue(forKey: "recv-window-conn"); fields.removeValue(forKey: "disable-mtu-discovery")
        case "tuic":
            result["type"] = "tuic"
            result["uuid"] = try clashString("uuid", fields: &fields)
            result["password"] = try clashString("password", fields: &fields)
            result["congestion_control"] = try clashString("congestion-controller", fields: &fields)
                ?? clashString("congestion-control", fields: &fields)
            result["udp_relay_mode"] = try clashString("udp-relay-mode", fields: &fields)
            if let v = try clashFlag("disable-sni", fields: &fields) { result["disable_sni"] = v }
            if let v = try clashFlag("reduce-rtt", fields: &fields) { result["zero_rtt_handshake"] = v }
            if let v = try clashString("heartbeat-interval", fields: &fields) {
                // mihomo expresses this in milliseconds, sing-box as duration.
                result["heartbeat"] = Int(v) != nil ? v + "ms" : v
            }
            if let v = fields.removeValue(forKey: "max-udp-relay-packet-size")?.int { result["max_udp_relay_packet_size"] = v }
        case "snell":
            result["type"] = "snell"
            result["psk"] = try clashString("psk", fields: &fields)
            if let v = fields.removeValue(forKey: "version")?.int { result["version"] = v }
            if let opts = fields.removeValue(forKey: "obfs-opts")?.mapping {
                var o: [String: Any] = [:]
                for (k, v) in opts { if let key = k.string, let value = v.string { o[key] = value } }
                if !o.isEmpty { result["obfs"] = o }
            }
        case "socks5", "http":
            result["type"] = type == "socks5" ? "socks" : "http"
            if type == "socks5" { result["version"] = "5" }
            result["username"] = try clashString("username", fields: &fields)
            result["password"] = try clashString("password", fields: &fields)
            if type == "http", let headers = fields.removeValue(forKey: "headers")?.mapping {
                var h: [String: String] = [:]
                for (k, v) in headers { if let key = k.string, let value = v.string { h[key] = value } }
                if !h.isEmpty { result["headers"] = h }
            }
        default:
            throw HubTunnelConfigurationError.unsupportedNode
        }
        if !["ss", "snell"].contains(type) {
            result["tls"] = try clashTLS(type: type, fields: &fields)
            result["transport"] = try clashTransport(fields: &fields)
        }
        // Empty-string fields became absent above; a node whose required
        // credential is missing/empty must fail here, not in the core.
        let credential: String? = switch type {
        case "vless", "vmess": result["uuid"] as? String
        case "tuic": (result["uuid"] as? String) != nil ? result["password"] as? String : nil
        case "snell": result["psk"] as? String
        case "ss": (result["method"] as? String) != nil ? result["password"] as? String : nil
        case "trojan", "anytls", "hysteria2": result["password"] as? String
        default: "present"
        }
        guard let credential, !credential.isEmpty else {
            throw HubTunnelConfigurationError.unrecognizedParameter
        }
        // 无害兼容字段忽略,不因多余字段整节点失败
        let harmless: Set<String> = ["tfo", "mptcp", "ip-version", "dialer-proxy", "interface-name",
                                     "routing-mark", "smux", "ech-opts", "fingerprint", "certificate",
                                     "private-key", "packet-encoding", "xudp", "global-padding",
                                     "authenticated-length", "fast-open", "keep-alive", "reuse"]
        fields = fields.filter { !harmless.contains($0.key) }
        guard fields.isEmpty else { throw HubTunnelConfigurationError.unrecognizedParameter }
        return result
    }

    private static func clashTLS(type: String, fields: inout [String: Node]) throws -> [String: Any]? {
        let skipVerify = try clashFlag("skip-cert-verify", fields: &fields) == true
        // Hysteria2 按订阅原样保留 skip-cert-verify,其余协议拦截。
        if skipVerify, type != "hysteria2" { throw HubTunnelConfigurationError.unsafeTLS }
        let defaultTLS = ["trojan", "hysteria2", "hysteria", "tuic", "anytls"].contains(type)
        let usesTLS = try clashFlag("tls", fields: &fields) ?? defaultTLS
        if defaultTLS && !usesTLS { throw HubTunnelConfigurationError.unsafeTLS }
        var options: [String: String] = [:]
        if usesTLS { options["security"] = "tls" }
        if skipVerify { options["insecure"] = "1" }
        let serverName = try clashString("servername", fields: &fields)
        let sni = try clashString("sni", fields: &fields)
        guard serverName == nil || sni == nil || serverName == sni else {
            throw HubTunnelConfigurationError.unrecognizedParameter
        }
        options["sni"] = serverName ?? sni
        options["fp"] = try clashString("client-fingerprint", fields: &fields)
        if let alpn = fields.removeValue(forKey: "alpn") {
            if let entries = alpn.sequence {
                options["alpn"] = entries.compactMap(\.string).joined(separator: ",")
            } else if let value = alpn.string {
                options["alpn"] = value
            }
        }
        if let reality = fields.removeValue(forKey: "reality-opts") {
            guard usesTLS, let map = reality.mapping,
                  map.allSatisfy({ ["public-key", "short-id", "support-x25519mlkem768"].contains($0.key.string ?? "") }) else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            options["security"] = "reality"
            options["pbk"] = reality["public-key"]?.string
            if let shortID = reality["short-id"] {
                guard let value = shortID.string ?? shortID.int.map(String.init) else {
                    throw HubTunnelConfigurationError.unrecognizedParameter
                }
                options["sid"] = value
            }
        }
        let value = try tls(&options, defaultEnabled: false)
        guard options.isEmpty else { throw HubTunnelConfigurationError.unrecognizedParameter }
        return value
    }

    private static func clashTransport(fields: inout [String: Node]) throws -> [String: Any]? {
        var options: [String: String] = [:]
        let network = (try clashString("network", fields: &fields) ?? "tcp").lowercased()
        options["type"] = network
        var extraHeaders: [String: String] = [:]
        func clashList(_ node: Node?) -> String? {
            guard let node else { return nil }
            if let value = node.string { return value }
            if let entries = node.sequence { return entries.compactMap(\.string).joined(separator: ",") }
            return nil
        }
        if let ws = fields.removeValue(forKey: "ws-opts") {
            guard ["ws", "websocket"].contains(network), let map = ws.mapping else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            for (k, v) in map {
                switch k.string {
                case "path": options["path"] = v.string
                case "headers":
                    if let headers = v.mapping {
                        for (hk, hv) in headers {
                            guard let name = hk.string else { continue }
                            if name.lowercased() == "host" { options["host"] = clashList(hv) }
                            else if let value = clashList(hv) { extraHeaders[name] = value }
                        }
                    }
                case "max-early-data": if let n = v.int { options["ed"] = String(n) }
                case "early-data-header-name": options["earlydataheadername"] = v.string
                default: break
                }
            }
        }
        if let http = fields.removeValue(forKey: "http-opts") {
            guard ["http", "tcp"].contains(network), let map = http.mapping else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            options["type"] = "http"
            for (k, v) in map {
                switch k.string {
                // Clash http-opts path/host are lists; sing-box takes one
                // path and a host list, so keep the first path only.
                case "path": options["path"] = v.sequence?.first?.string ?? v.string
                case "method": options["method"] = v.string
                case "headers":
                    if let headers = v.mapping {
                        for (hk, hv) in headers {
                            guard let name = hk.string else { continue }
                            if name.lowercased() == "host" { options["host"] = clashList(hv) }
                            else if let value = clashList(hv) { extraHeaders[name] = value }
                        }
                    }
                default: break
                }
            }
        }
        if let h2 = fields.removeValue(forKey: "h2-opts") {
            guard ["h2", "http"].contains(network), let map = h2.mapping else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            options["type"] = "http"
            for (k, v) in map {
                switch k.string {
                case "path": options["path"] = v.sequence?.first?.string ?? v.string
                case "host": options["host"] = clashList(v)
                default: break
                }
            }
        }
        if let grpc = fields.removeValue(forKey: "grpc-opts") {
            guard network == "grpc", let map = grpc.mapping else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            for (k, v) in map {
                switch k.string {
                case "grpc-service-name": options["servicename"] = v.string
                case "grpc-user-agent", "ping-interval", "max-connections", "min-streams", "max-streams": break
                default: break
                }
            }
        }
        if let xhttp = fields.removeValue(forKey: "xhttp-opts") {
            guard ["xhttp", "splithttp"].contains(network), let map = xhttp.mapping else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            for (k, v) in map {
                switch k.string {
                case "path": options["path"] = v.string
                case "host": options["host"] = v.string
                case "mode": options["mode"] = v.string
                default: break
                }
            }
        }
        if let upgrade = fields.removeValue(forKey: "httpupgrade-opts") {
            guard network == "httpupgrade", let map = upgrade.mapping else {
                throw HubTunnelConfigurationError.unrecognizedParameter
            }
            for (k, v) in map {
                switch k.string {
                case "path": options["path"] = v.string
                case "host": options["host"] = v.string
                default: break
                }
            }
        }
        var value = try transport(&options)
        guard options.isEmpty else { throw HubTunnelConfigurationError.unrecognizedParameter }
        if !extraHeaders.isEmpty, value != nil {
            var headers = value?["headers"] as? [String: String] ?? [:]
            for (name, headerValue) in extraHeaders where headers[name] == nil {
                headers[name] = headerValue
            }
            value?["headers"] = headers
        }
        return value
    }

    private static func clashString(_ key: String, fields: inout [String: Node]) throws -> String? {
        guard let entry = fields.removeValue(forKey: key) else { return nil }
        // Clash configs routinely carry empty strings (sni: '', flow: '');
        // treat them as absent instead of rejecting the whole node.
        // Required credentials are re-checked after conversion.
        if let value = entry.string { return value.isEmpty ? nil : value }
        if let number = entry.int { return String(number) }
        if let flag = entry.bool { return flag ? "true" : "false" }
        throw HubTunnelConfigurationError.unrecognizedParameter
    }

    private static func clashFlag(_ key: String, fields: inout [String: Node]) throws -> Bool? {
        guard let entry = fields.removeValue(forKey: key) else { return nil }
        if let value = entry.bool { return value }
        if let value = entry.string { return ["true", "1", "yes"].contains(value.lowercased()) }
        if let number = entry.int { return number != 0 }
        throw HubTunnelConfigurationError.unrecognizedParameter
    }
}
