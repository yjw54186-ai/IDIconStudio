// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import CYaml
import Yams

extension HubSubscriptionParser {
    static func parseURI(_ uri: String) throws -> HubNode {
        guard uri.utf8.count <= uriLimit, let separator = uri.range(of: "://") else { throw HubError.invalidNode }
        let scheme = uri[..<separator.lowerBound].lowercased()
        let payload = String(uri[separator.upperBound...])
        if scheme == "vmess", !payload.contains("@"),
           let decoded = base64(String(payload.prefix(while: { $0 != "#" }))) {
            try validateJSONDepth(decoded)
            try validateJSONKeys(decoded)
            guard let info = try JSONSerialization.jsonObject(with: decoded) as? [String: Any],
                  let uuid = info["id"] as? String, UUID(uuidString: uuid) != nil else { throw HubError.invalidNode }
            return try makeNode(info["ps"] as? String, scheme, info["add"] as? String,
                                port(info["port"]), .uri, uri)
        }
        let url: URLComponents?
        if ["ss", "shadowsocks"].contains(scheme), !payload.prefix(while: { $0 != "#" }).contains("@") {
            let parts = payload.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
            guard let decoded = base64(String(parts[0])), let authority = String(data: decoded, encoding: .utf8),
                  let at = authority.lastIndex(of: "@"), authority[..<at].contains(":") else { throw HubError.invalidNode }
            var normalized = URLComponents(string: "ss://placeholder@" + authority[authority.index(after: at)...])
            if parts.count == 2 { normalized?.fragment = String(parts[1]).removingPercentEncoding }
            url = normalized
        } else {
            url = URLComponents(string: uri)
        }
        guard let url else { throw HubError.invalidNode }
        var query: [String: String] = [:]
        for option in url.queryItems ?? [] {
            let key = option.name.lowercased()
            query[key] = option.value ?? ""
        }
        if scheme == "vless" || scheme == "vmess" {
            guard let user = url.user, UUID(uuidString: user) != nil, url.password == nil else { throw HubError.invalidNode }
        }
        if ["trojan", "hysteria2", "hy2", "tuic", "ss", "shadowsocks", "anytls", "snell"].contains(scheme) {
            guard let user = url.user, !user.isEmpty else { throw HubError.invalidNode }
        }
        if scheme == "vless" {
            let security = query["security"]?.lowercased()
            let flow = query["flow"]
            let transport = query["type"]?.lowercased()
            if security == "reality" {
                guard !["1", "true"].contains(query["allowinsecure"]?.lowercased() ?? ""),
                      let fingerprint = query["fp"], !fingerprint.isEmpty else { throw HubError.invalidReality }
                try validateReality(key: query["pbk"], shortID: query["sid"], name: query["sni"], flow: flow, transport: transport)
            } else if query["pbk"] != nil || query["sid"] != nil {
                throw HubError.invalidReality
            } else if let flow, !flow.isEmpty {
                guard flow == "xtls-rprx-vision", security == "tls",
                      transport == nil || transport == "tcp" || transport == "raw" else { throw HubError.invalidReality }
            }
        }
        let implicitPort: Int? = ["https", "trojan", "hysteria", "hy", "hysteria2", "hy2", "tuic", "anytls"].contains(scheme) ? 443
            : scheme == "http" ? 80 : nil
        return try makeNode(url.fragment, scheme, url.host, url.port ?? implicitPort, .uri, uri)
    }

    static func validateJSONDepth(_ data: Data) throws {
        var depth = 0
        var quoted = false
        var escaped = false
        for byte in data {
            if quoted {
                if escaped { escaped = false }
                else if byte == 92 { escaped = true }
                else if byte == 34 { quoted = false }
            } else {
                switch byte {
                case 34: quoted = true
                case 91, 123:
                    depth += 1
                    guard depth <= depthLimit else { throw HubError.tooDeep }
                case 93, 125:
                    depth -= 1
                    guard depth >= 0 else { throw HubError.invalidFormat }
                default: break
                }
            }
        }
        guard depth == 0, !quoted else { throw HubError.invalidFormat }
    }

    static func parseJSON(_ text: String) throws -> HubParsedSubscription {
        let data = Data(text.utf8)
        try validateJSONDepth(data)
        guard let root = try? JSONSerialization.jsonObject(with: data) else { throw HubError.invalidFormat }
        try validateJSONKeys(data)
        // URI 字符串数组
        if let list = root as? [String], list.contains(where: { $0.contains("://") }) {
            return try collect(list.filter { $0.contains("://") }) { try parseURI($0) }
        }
        var records: [[String: Any]]
        if let object = root as? [String: Any], let outbounds = object["outbounds"] as? [[String: Any]] {
            // sing-box 分组/直连等非节点 outbound 直接跳过,不算解析失败
            let groups: Set<String> = ["selector", "urltest", "direct", "block", "dns"]
            records = outbounds.filter { !groups.contains(($0["type"] as? String)?.lowercased() ?? "") }
                .map { record in
                    // V2Ray/Xray 格式: protocol + settings + streamSettings
                    if record["type"] == nil, let proto = record["protocol"] as? String {
                        return convertV2Ray(record, protocol: proto.lowercased())
                    }
                    return record
                }
        } else if let object = root as? [String: Any], let servers = object["servers"] as? [[String: Any]] {
            // SIP008 Shadowsocks
            records = servers.map { server in
                ["type": "shadowsocks", "tag": server["remarks"] as? String ?? server["server"] as? String ?? "SS",
                 "server": server["server"] as? String ?? "", "server_port": server["server_port"] ?? 0,
                 "method": server["method"] as? String ?? "", "password": server["password"] as? String ?? ""]
            }
        } else if let object = root as? [String: Any], object["type"] != nil {
            records = [object]
        } else if let exported = root as? [[String: Any]] {
            records = exported
        } else {
            throw HubError.unsupportedFormat
        }
        return try collect(records) { record in
            guard let kind = (record["type"] as? String)?.lowercased() else { throw HubError.invalidNode }
            if ["vless", "vmess"].contains(kind) {
                guard let uuid = record["uuid"] as? String, UUID(uuidString: uuid) != nil else { throw HubError.invalidNode }
            }
            let tls = record["tls"] as? [String: Any]
            if kind == "vless", let reality = tls?["reality"] as? [String: Any], reality["enabled"] as? Bool == true {
                let utls = tls?["utls"] as? [String: Any]
                guard tls?["enabled"] as? Bool == true, tls?["insecure"] as? Bool != true,
                      utls?["enabled"] as? Bool == true else { throw HubError.invalidReality }
                try validateReality(key: reality["public_key"] as? String, shortID: reality["short_id"] as? String,
                                    name: tls?["server_name"] as? String, flow: record["flow"] as? String,
                                    transport: (record["transport"] as? [String: Any])?["type"] as? String)
            }
            let raw = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys, .withoutEscapingSlashes])
            let scheme = kind == "http" && tls?["enabled"] as? Bool == true ? "https" : kind
            return try makeNode(record["tag"] as? String, scheme, record["server"] as? String,
                                port(record["server_port"]), .singBox, String(decoding: raw, as: UTF8.self))
        }
    }

    /// V2Ray/Xray outbound -> sing-box outbound
    private static func convertV2Ray(_ record: [String: Any], protocol proto: String) -> [String: Any] {
        let settings = record["settings"] as? [String: Any] ?? [:]
        let stream = record["streamSettings"] as? [String: Any] ?? [:]
        var out: [String: Any] = ["tag": record["tag"] as? String ?? proto]
        func firstServer() -> [String: Any] {
            (settings["vnext"] as? [[String: Any]])?.first ?? (settings["servers"] as? [[String: Any]])?.first ?? settings
        }
        let server = firstServer()
        out["server"] = server["address"] as? String ?? ""
        out["server_port"] = server["port"] ?? 0
        switch proto {
        case "vless", "vmess":
            out["type"] = proto
            let user = (server["users"] as? [[String: Any]])?.first ?? [:]
            out["uuid"] = user["id"] as? String ?? ""
            if proto == "vless" { out["flow"] = user["flow"] as? String }
            else {
                out["security"] = user["security"] as? String ?? "auto"
                out["alter_id"] = user["alterId"] ?? 0
            }
        case "trojan":
            out["type"] = "trojan"
            out["password"] = server["password"] as? String ?? ""
        case "shadowsocks":
            out["type"] = "shadowsocks"
            out["method"] = server["method"] as? String ?? ""
            out["password"] = server["password"] as? String ?? ""
        case "socks", "http":
            out["type"] = proto
            if proto == "socks" { out["version"] = "5" }
            let user = (server["users"] as? [[String: Any]])?.first
            out["username"] = user?["user"] as? String
            out["password"] = user?["pass"] as? String
        default:
            out["type"] = proto
        }
        // 传输层
        let network = (stream["network"] as? String)?.lowercased() ?? "tcp"
        switch network {
        case "ws":
            let ws = stream["wsSettings"] as? [String: Any] ?? [:]
            var t: [String: Any] = ["type": "ws", "path": ws["path"] as? String ?? "/"]
            if let headers = ws["headers"] as? [String: Any], !headers.isEmpty { t["headers"] = headers }
            out["transport"] = t
        case "grpc":
            let grpc = stream["grpcSettings"] as? [String: Any] ?? [:]
            out["transport"] = ["type": "grpc", "service_name": grpc["serviceName"] as? String ?? ""]
        case "h2", "http":
            let h2 = stream["httpSettings"] as? [String: Any] ?? [:]
            var t: [String: Any] = ["type": "http", "path": h2["path"] as? String ?? "/"]
            if let host = h2["host"] { t["host"] = host }
            out["transport"] = t
        case "httpupgrade":
            let up = stream["httpupgradeSettings"] as? [String: Any] ?? [:]
            var t: [String: Any] = ["type": "httpupgrade", "path": up["path"] as? String ?? "/"]
            if let host = up["host"] as? String { t["host"] = host }
            out["transport"] = t
        case "xhttp", "splithttp":
            let x = stream["xhttpSettings"] as? [String: Any] ?? [:]
            var t: [String: Any] = ["type": "httpupgrade", "path": x["path"] as? String ?? "/"]
            if let host = x["host"] as? String { t["host"] = host }
            out["transport"] = t
        case "tcp":
            if let header = (stream["tcpSettings"] as? [String: Any])?["header"] as? [String: Any],
               (header["type"] as? String) == "http" {
                let request = header["request"] as? [String: Any] ?? [:]
                var t: [String: Any] = ["type": "http",
                                        "path": (request["path"] as? [String])?.first ?? "/"]
                if let host = ((request["headers"] as? [String: Any])?["Host"] as? [String]) {
                    t["host"] = host
                }
                out["transport"] = t
            }
        default:
            break
        }
        // TLS / Reality
        let security = (stream["security"] as? String)?.lowercased() ?? "none"
        if security == "tls" || security == "reality" {
            let tlsSettings = stream[security == "tls" ? "tlsSettings" : "realitySettings"] as? [String: Any] ?? [:]
            var tls: [String: Any] = ["enabled": true]
            tls["server_name"] = tlsSettings["serverName"] as? String
            if let alpn = tlsSettings["alpn"] { tls["alpn"] = alpn }
            let fingerprint = tlsSettings["fingerprint"] as? String ?? "chrome"
            tls["utls"] = ["enabled": true, "fingerprint": fingerprint]
            if security == "reality" {
                tls["reality"] = ["enabled": true,
                                  "public_key": tlsSettings["publicKey"] as? String ?? "",
                                  "short_id": tlsSettings["shortId"] as? String ?? ""]
            }
            out["tls"] = tls
        }
        return out
    }

    static func validateJSONKeys(_ data: Data) throws {
        do { try validateYAML(data) }
        catch HubError.unsafeYAML { throw HubError.invalidFormat }
    }

    static func parseYAML(_ text: String) throws -> HubParsedSubscription {
        try validateYAML(Data(text.utf8), allowAnchors: true)
        let document: Node?
        do { document = try Yams.compose(yaml: text, .default, .default, .utf8) }
        catch { throw HubError.invalidFormat }
        guard let document, let records = document["proxies"]?.sequence ?? document.sequence else {
            throw HubError.unsupportedFormat
        }
        return try collect(records) { record in
            // Clash configs commonly share fields via anchors + `<<:` merge
            // keys; Yams resolves aliases but leaves the merge key in place,
            // so look through it (explicit keys win over merged ones).
            func value(_ key: String) -> Node? { yamlValue(record, key) }
            guard let kind = value("type")?.string?.lowercased() else { throw HubError.invalidNode }
            if ["vless", "vmess"].contains(kind) {
                guard let uuid = value("uuid")?.string, UUID(uuidString: uuid) != nil else { throw HubError.invalidNode }
            }
            if kind == "vless", let reality = value("reality-opts") {
                guard value("tls")?.bool == true, value("skip-cert-verify")?.bool != true,
                      let fingerprint = value("client-fingerprint")?.string, !fingerprint.isEmpty else {
                    throw HubError.invalidReality
                }
                try validateReality(key: reality["public-key"]?.string, shortID: reality["short-id"]?.string,
                                    name: value("servername")?.string, flow: value("flow")?.string,
                                    transport: value("network")?.string)
            }
            let raw = try Yams.serialize(node: .sequence(.init([record])))
            let scheme = kind == "http" && value("tls")?.bool == true ? "https" : kind
            return try makeNode(value("name")?.string, scheme, value("server")?.string,
                                value("port")?.int ?? value("port")?.string.flatMap(Int.init), .clash, raw)
        }
    }

    /// Direct key lookup that also resolves YAML merge keys (`<<: *anchor`
    /// or `<<: [{...}, {...}]`); earlier merge sources win, explicit keys
    /// win over all merged ones. Depth-capped against merge cycles.
    static func yamlValue(_ node: Node, _ key: String, depth: Int = 0) -> Node? {
        if let direct = node[key] { return direct }
        guard depth < 8, let merged = node["<<"] else { return nil }
        if let sources = merged.sequence {
            for source in sources {
                if let found = yamlValue(source, key, depth: depth + 1) { return found }
            }
            return nil
        }
        return yamlValue(merged, key, depth: depth + 1)
    }

    /// Check the event stream before constructing a recursive YAML tree. Only
    /// scalar keys are allowed. Anchors/aliases are allowed for Clash
    /// configs, but the expanded node count is capped: Yams resolves each
    /// alias to a copy of its anchored subtree, so nested anchors could
    /// otherwise expand exponentially (billion-laughs) during compose.
    private static func validateYAML(_ data: Data, allowAnchors: Bool = false) throws {
        try data.withUnsafeBytes { buffer in
            var parser = yaml_parser_t()
            guard yaml_parser_initialize(&parser) == 1 else { throw HubError.invalidFormat }
            defer { yaml_parser_delete(&parser) }
            yaml_parser_set_input_string(&parser, buffer.baseAddress?.assumingMemoryBound(to: UInt8.self), buffer.count)
            var frames: [YAMLFrame] = []
            var events = 0
            // Expanded-size accounting: anchor name -> expanded node count of
            // the anchored subtree. Every scalar/alias/closed collection adds
            // its expanded size to its parent; anything over the cap is
            // rejected before Yams compose can materialize the expansion.
            var anchors: [String: Int] = [:]
            var rootExpanded = 0
            func anchorName(_ pointer: UnsafeMutablePointer<UInt8>?) -> String? {
                pointer.map { String(decodingCString: $0, as: UTF8.self) }
            }
            func addExpanded(_ count: Int) throws {
                if frames.isEmpty {
                    rootExpanded += count
                    guard rootExpanded <= 250_000 else { throw HubError.tooLarge }
                } else {
                    frames[frames.count - 1].expanded += count
                    guard frames[frames.count - 1].expanded <= 250_000 else { throw HubError.tooLarge }
                }
            }
            while true {
                var event = yaml_event_t()
                guard yaml_parser_parse(&parser, &event) == 1 else { throw HubError.invalidFormat }
                defer { yaml_event_delete(&event) }
                events += 1
                guard events <= 250_000 else { throw HubError.tooLarge }
                switch event.type {
                case YAML_STREAM_END_EVENT:
                    return
                case YAML_ALIAS_EVENT:
                    guard allowAnchors, let name = anchorName(event.data.alias.anchor),
                          let size = anchors[name] else { throw HubError.unsafeYAML }
                    try addExpanded(size)
                    try consume(nil, frames: &frames)
                case YAML_MAPPING_START_EVENT, YAML_SEQUENCE_START_EVENT:
                    let isMap = event.type == YAML_MAPPING_START_EVENT
                    let anchor: String?
                    if isMap {
                        guard (allowAnchors || event.data.mapping_start.anchor == nil),
                              event.data.mapping_start.tag == nil else { throw HubError.unsafeYAML }
                        anchor = anchorName(event.data.mapping_start.anchor)
                    } else {
                        guard (allowAnchors || event.data.sequence_start.anchor == nil),
                              event.data.sequence_start.tag == nil else { throw HubError.unsafeYAML }
                        anchor = anchorName(event.data.sequence_start.anchor)
                    }
                    try consume(nil, frames: &frames)
                    guard frames.count < depthLimit else { throw HubError.tooDeep }
                    frames.append(YAMLFrame(expectsKey: isMap, isMap: isMap, anchor: anchor))
                case YAML_MAPPING_END_EVENT, YAML_SEQUENCE_END_EVENT:
                    guard let frame = frames.popLast() else { throw HubError.invalidFormat }
                    if let anchor = frame.anchor { anchors[anchor] = frame.expanded + 1 }
                    try addExpanded(frame.expanded + 1)
                case YAML_SCALAR_EVENT:
                    let scalar = event.data.scalar
                    guard (allowAnchors || scalar.anchor == nil), scalar.tag == nil, let bytes = scalar.value else {
                        throw HubError.unsafeYAML
                    }
                    if let anchor = anchorName(scalar.anchor) { anchors[anchor] = 1 }
                    try addExpanded(1)
                    let value = String(decoding: UnsafeBufferPointer(start: bytes, count: scalar.length), as: UTF8.self)
                    try consume(value, frames: &frames)
                default:
                    break
                }
            }
        }
    }

    private struct YAMLFrame {
        var expectsKey: Bool
        let isMap: Bool
        var anchor: String?
        var expanded = 0
        var keys = Set<String>()
    }

    private static func consume(_ scalar: String?, frames: inout [YAMLFrame]) throws {
        guard let index = frames.indices.last, frames[index].isMap else { return }
        if frames[index].expectsKey {
            guard let scalar, scalar == "<<" || frames[index].keys.insert(scalar).inserted else {
                throw HubError.unsafeYAML
            }
        }
        frames[index].expectsKey.toggle()
    }
}
