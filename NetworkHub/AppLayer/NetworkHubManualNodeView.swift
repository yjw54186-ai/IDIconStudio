// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import NetworkHubCore
import SwiftUI

/// 核心注册表能跑的协议全部可手动添加:原表单的 8 种走核心
/// HubManualNode,另补 hysteria / anytls / snell(核心枚举缺失,
/// 在本层组 sing-box 记录后走同一导入解析校验)。
/// shadowtls 需 detour 内层节点、wireguard/ssr/naive/mieru/juicity
/// 核心未注册,不提供假入口。
private enum HubManualKind: Hashable, Identifiable {
    case core(HubManualProtocol)
    case hysteria
    case anytls
    case snell

    var id: String {
        switch self {
        case .core(let kind): return kind.rawValue
        case .hysteria: return "hysteria"
        case .anytls: return "anytls"
        case .snell: return "snell"
        }
    }

    var label: String {
        switch self {
        case .core(let kind): return kind == .http ? "HTTP / HTTPS" : kind.label
        case .hysteria: return "HYSTERIA"
        case .anytls: return "ANYTLS"
        case .snell: return "SNELL"
        }
    }

    var coreKind: HubManualProtocol? {
        if case .core(let kind) = self { return kind }
        return nil
    }
}

struct NetworkHubManualNodeView: View {
    let model: NetworkHubModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft = HubManualNode()
    @State private var kind: HubManualKind = .core(.vless)
    @State private var snellVersion = "4"
    @State private var obfsMode = ""
    @State private var obfsHost = ""
    @State private var upMbps = ""
    @State private var downMbps = ""
    @State private var hysteriaObfs = ""
    @State private var submitted = false

    var body: some View {
        Form {
            Section {
                Picker(hubText("代理协议", "Protocol", localizationKey: "Network Protocol Label"), selection: $kind) {
                    ForEach(HubManualProtocol.allCases) { core in
                        Text(HubManualKind.core(core).label).tag(HubManualKind.core(core))
                    }
                    Text(HubManualKind.hysteria.label).tag(HubManualKind.hysteria)
                    Text(HubManualKind.anytls.label).tag(HubManualKind.anytls)
                    Text(HubManualKind.snell.label).tag(HubManualKind.snell)
                }
                TextField(hubText("名称", "Name"), text: $draft.name)
                TextField(hubText("服务器地址", "Server address"), text: $draft.server)
                    .keyboardType(.URL).autocorrectionDisabled().textInputAutocapitalization(.never)
                TextField(hubText("端口", "Port"), text: $draft.port).keyboardType(.numberPad)
            }
            Section(hubText("身份验证", "Authentication")) {
                if draft.kind.requiresUUID && kind.coreKind != nil {
                    SecureField("UUID", text: $draft.uuid)
                }
                if kind.coreKind == .http || kind.coreKind == .socks {
                    TextField(hubText("用户名（可选）", "Username (optional)"), text: $draft.username)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                }
                if kind.coreKind == nil || (draft.kind != .vless && draft.kind != .vmess) {
                    SecureField(passwordLabel, text: $draft.password)
                }
                if kind.coreKind == .shadowsocks {
                    Picker(hubText("加密方式", "Cipher"), selection: $draft.cipher) {
                        ForEach(["aes-128-gcm", "aes-256-gcm", "chacha20-ietf-poly1305",
                                 "2022-blake3-aes-128-gcm", "2022-blake3-aes-256-gcm", "2022-blake3-chacha20-poly1305"],
                                id: \.self) { Text($0).tag($0) }
                    }
                }
            }
            if kind == .hysteria {
                Section("Hysteria") {
                    TextField(hubText("上行 Mbps（可选）", "Upload Mbps (optional)"), text: $upMbps)
                        .keyboardType(.numberPad)
                    TextField(hubText("下行 Mbps（可选）", "Download Mbps (optional)"), text: $downMbps)
                        .keyboardType(.numberPad)
                    TextField(hubText("混淆字符串（可选）", "Obfuscation string (optional)"), text: $hysteriaObfs)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                }
            }
            if kind == .snell {
                Section("Snell") {
                    TextField(hubText("版本", "Version"), text: $snellVersion)
                        .keyboardType(.numberPad)
                    TextField(hubText("混淆模式（可选，如 http/tls）", "Obfuscation mode (optional)"), text: $obfsMode)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    if !obfsMode.isEmpty {
                        TextField(hubText("混淆 Host（可选）", "Obfuscation host (optional)"), text: $obfsHost)
                            .autocorrectionDisabled().textInputAutocapitalization(.never)
                    }
                }
            }
            if kind.coreKind?.supportsTransport == true {
                Section(hubText("传输", "Transport")) {
                    Picker(hubText("类型", "Type", localizationKey: "Network Type Label"), selection: $draft.transport) {
                        Text("TCP").tag("tcp")
                        Text("WebSocket").tag("ws")
                        Text("gRPC").tag("grpc")
                        Text("HTTP/2").tag("http")
                    }
                    if draft.transport != "tcp" {
                        TextField(draft.transport == "grpc" ? "gRPC Service Name" : "Path", text: $draft.transportPath)
                        if draft.transport != "grpc" { TextField("Host", text: $draft.transportHost) }
                    }
                }
            }
            if showsTLS {
                Section("TLS") {
                    if let core = kind.coreKind, !core.requiresTLS {
                        Toggle(hubText("使用 TLS", "Use TLS"), isOn: $draft.tlsEnabled)
                    }
                    if draft.tlsEnabled || kind.coreKind?.requiresTLS == true || kind.coreKind == nil {
                        TextField("SNI", text: $draft.sni)
                        TextField("ALPN", text: $draft.alpn)
                        TextField("uTLS Fingerprint", text: $draft.fingerprint)
                        Text(hubText("启用服务器身份验证。", "Server identity verification is enabled."))
                            .foregroundStyle(.secondary)
                        if kind.coreKind == .vless {
                            TextField("Reality Public Key", text: $draft.realityKey)
                            TextField("Reality Short ID", text: $draft.shortID)
                            Toggle("XTLS Vision", isOn: $draft.vision)
                        }
                    }
                }.textInputAutocapitalization(.never).autocorrectionDisabled()
            }
        }
        .navigationTitle(hubText("手动添加节点", "Add node manually"))
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(hubText("保存", "Save")) { save() }.disabled(model.busy || draft.server.isEmpty)
            }
        }
        .onChange(of: kind) { _, newKind in
            if let core = newKind.coreKind { draft.kind = core }
        }
        .onChange(of: model.changeToken) { _, _ in if submitted { dismiss() } }
        .modifier(HubFeedback(model: model))
    }

    private var passwordLabel: String {
        switch kind {
        case .snell: return "PSK"
        case .hysteria: return hubText("认证字符串", "Auth string")
        default: return hubText("密码", "Password")
        }
    }

    private var showsTLS: Bool {
        switch kind {
        case .core(let core): return core != .socks && core != .shadowsocks
        case .hysteria, .anytls: return true
        case .snell: return false
        }
    }

    private func save() {
        do {
            let data: Data
            if kind.coreKind != nil { data = try draft.encoded() }
            else { data = try extraEncoded() }
            submitted = true
            model.importText(String(decoding: data, as: UTF8.self), remote: false, name: draft.name)
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func extraEncoded() throws -> Data {
        let server = draft.server.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !server.isEmpty, !draft.password.isEmpty,
              let port = Int(draft.port), (1...65535).contains(port) else {
            throw HubError.invalidNode
        }
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        var record: [String: Any] = [
            "tag": name.isEmpty ? server : name,
            "server": server, "server_port": port
        ]
        switch kind {
        case .hysteria:
            record["type"] = "hysteria"
            record["auth_str"] = draft.password
            if let up = Int(upMbps) { record["up_mbps"] = up }
            if let down = Int(downMbps) { record["down_mbps"] = down }
            if !hysteriaObfs.isEmpty { record["obfs"] = hysteriaObfs }
            record["tls"] = tlsRecord()
        case .anytls:
            record["type"] = "anytls"
            record["password"] = draft.password
            record["tls"] = tlsRecord()
        case .snell:
            record["type"] = "snell"
            record["psk"] = draft.password
            if let version = Int(snellVersion) { record["version"] = version }
            if !obfsMode.isEmpty {
                var obfs: [String: Any] = ["mode": obfsMode]
                if !obfsHost.isEmpty { obfs["host"] = obfsHost }
                record["obfs"] = obfs
            }
        case .core:
            throw HubError.invalidNode
        }
        let data = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
        // 与订阅导入同一解析校验,不生成连不上的假节点。
        let parsed = try HubSubscriptionImport.parse(data)
        guard parsed.nodes.count == 1 else { throw HubError.invalidNode }
        return data
    }

    private func tlsRecord() -> [String: Any] {
        var tls: [String: Any] = ["enabled": true]
        if !draft.sni.isEmpty { tls["server_name"] = draft.sni }
        if !draft.alpn.isEmpty {
            tls["alpn"] = draft.alpn.split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
        }
        if !draft.fingerprint.isEmpty {
            tls["utls"] = ["enabled": true, "fingerprint": draft.fingerprint]
        }
        return tls
    }
}
