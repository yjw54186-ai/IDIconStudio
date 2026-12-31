// SPDX-License-Identifier: GPL-3.0-only
import CryptoKit
import Foundation
import ImageIO
import NetworkHubCore
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import Vision
import VisionKit

struct NetworkHubImportView: View {
    let model: NetworkHubModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var text = ""
    @State private var remote = true
    @State private var filePicker = false
    @State private var camera = false
    @State private var photo: PhotosPickerItem?
    @State private var submitted = false

    var body: some View {
        NavigationStack {
            Form {
                TextField(hubText("订阅名称（可选）", "Subscription name (optional)"), text: $name)
                Picker(hubText("导入类型", "Import type"), selection: $remote) {
                    Text("HTTPS / sub://").tag(true)
                    Text(hubText("节点与配置文本", "Nodes and configuration")).tag(false)
                }
                NavigationLink {
                    NetworkHubManualNodeView(model: model)
                } label: {
                    Label(hubText("手动填写节点", "Enter node details"), systemImage: "slider.horizontal.3")
                }.disabled(model.busy)
                if remote {
                    SecureField("https://", text: $text)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                } else {
                    TextEditor(text: $text)
                        .frame(minHeight: 120)
                        .font(.body.monospaced())
                        .accessibilityLabel(hubText("节点或订阅内容", "Node or subscription text"))
                        .textInputAutocapitalization(.never).autocorrectionDisabled().privacySensitive()
                }
                Section {
                    Button(hubText("从剪贴板粘贴", "Paste from clipboard"), systemImage: "clipboard") {
                        if let value = UIPasteboard.general.string { accept(value) }
                    }
                    Button(hubText("从文件导入", "Import from Files"), systemImage: "document") { filePicker = true }
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label(hubText("识别相册二维码", "Read QR code from Photos"), systemImage: "photo")
                    }
                    if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                        Button(hubText("扫描二维码", "Scan QR code"), systemImage: "qrcode.viewfinder") { camera = true }
                    }
                }.disabled(model.busy)
                if remote {
                    Text(hubText("导入时会连接你提供的订阅服务器。订阅地址和节点凭据仅保存在本机。", "Import contacts the subscription server you provide. LilaShift stores the URL and node credentials on this device."))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(hubText("导入", "Import"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(hubText("关闭", "Close")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(hubText("导入", "Import")) {
                        submitted = true
                        model.importText(text, remote: remote, name: name)
                    }.disabled(model.busy || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .fileImporter(isPresented: $filePicker, allowedContentTypes: [.data]) { result in
                if let url = try? result.get() {
                    submitted = true
                    model.importFile(url)
                }
            }
            .onChange(of: model.changeToken) { _, _ in if submitted { dismiss() } }
            .task(id: photo) { if let photo { await readPhoto(photo) } }
            .sheet(isPresented: $camera) {
                NavigationStack {
                    HubQRScanner { value in
                        camera = false
                        accept(value)
                    }
                    .navigationTitle(hubText("扫描二维码", "Scan QR code"))
                    .toolbar { Button(hubText("关闭", "Close")) { camera = false } }
                }
            }
            .modifier(HubFeedback(model: model))
        }
    }

    private func accept(_ value: String) {
        guard value.utf8.count <= HubSubscriptionParser.byteLimit else {
            model.error = HubError.tooLarge.userFacingMessage
            return
        }
        text = value
        remote = (try? HubSubscriptionParser.subscriptionURL(value)) != nil
    }

    private func readPhoto(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self), data.count <= 24 * 1024 * 1024 else {
                throw HubError.tooLarge
            }
            let matches = try await Task.detached(priority: .userInitiated) {
                guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                          kCGImageSourceCreateThumbnailFromImageAlways: true,
                          kCGImageSourceCreateThumbnailWithTransform: true,
                          kCGImageSourceThumbnailMaxPixelSize: 3072
                      ] as CFDictionary) else { throw HubError.invalidFormat }
                let request = VNDetectBarcodesRequest()
                request.symbologies = [.qr]
                try VNImageRequestHandler(cgImage: image).perform([request])
                return Set((request.results ?? []).compactMap(\.payloadStringValue))
            }.value
            try Task.checkCancellation()
            guard matches.count == 1, let value = matches.first else {
                model.error = hubText("请选取只含一个可读二维码的照片。", "Choose a photo with one readable QR code.")
                return
            }
            accept(value)
        } catch is CancellationError {} catch {
            model.error = hubText("无法读取照片中的二维码。", "The QR code could not be read from the photo.")
        }
    }
}

private struct HubQRScanner: UIViewControllerRepresentable {
    let onScan: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onScan) }
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                                   qualityLevel: .balanced, recognizesMultipleItems: false,
                                                   isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: true)
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        if !controller.isScanning { try? controller.startScanning() }
    }
    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onScan: (String) -> Void
        init(_ onScan: @escaping (String) -> Void) { self.onScan = onScan }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case let .barcode(code) = item, let value = code.payloadStringValue { onScan(value) }
        }
    }
}

// MARK: - 稳定节点身份与订阅导入扩展层
//
// 核心解析器(NetworkHubCore)不在本层可改范围内,这里做三件事:
// 1. 稳定身份:协议别名归一 + 服务器 + 端口 + 去掉名称后的配置。
//    订阅刷新改名/改参数顺序不再换节点身份,选中与本地元数据可恢复。
// 2. 导入规范化:核心能跑的协议全部可解析;核心跑不了的
//    (ssr/wireguard/naive/mieru/juicity,以及需要 detour 内层节点
//    的 shadowtls)如实计入跳过数,不生成连不上的假节点。
// 3. 格式救援:HTML 错误页、首行垃圾的 URI 列表、Clash JSON、
//    SIP008 plugin、JSONL、混合数组、UTF-16、嵌套 Base64 等。

enum HubNodeIdentity {
    static func canonicalScheme(_ scheme: String) -> String {
        switch scheme.lowercased() {
        case "hy2", "hysteria2": return "hysteria2"
        case "hy", "hysteria": return "hysteria"
        case "ss", "shadowsocks": return "shadowsocks"
        case "socks", "socks5", "socks5h": return "socks"
        default: return scheme.lowercased()
        }
    }

    static func key(for node: HubNode) -> String {
        let configuration: String
        switch node.format {
        case .uri: configuration = normalizedURI(node.configuration)
        case .singBox: configuration = normalizedJSON(node.configuration)
        case .clash: configuration = normalizedClash(node.configuration)
        }
        return [canonicalScheme(node.scheme), node.host.lowercased(),
                String(node.port), configuration].joined(separator: "\u{0}")
    }

    /// 只存哈希:身份原文含凭据,不能进 UserDefaults 明文。
    static func hash(for node: HubNode) -> String {
        SHA256.hash(data: Data(key(for: node).utf8))
            .map { String(format: "%02x", $0) }.joined()
    }

    private static func normalizedURI(_ uri: String) -> String {
        let base = String(uri.prefix(while: { $0 != "#" }))
        guard let separator = base.range(of: "://") else { return base }
        let scheme = canonicalScheme(String(base[..<separator.lowerBound]))
        let payload = String(base[separator.upperBound...])
        // VMess Base64-JSON:去掉 ps 名称后按排序键序列化。
        if scheme == "vmess", !payload.contains("@"),
           let decoded = HubSubscriptionImport.base64Data(payload),
           var info = (try? JSONSerialization.jsonObject(with: decoded)) as? [String: Any] {
            info.removeValue(forKey: "ps")
            if let data = try? JSONSerialization.data(withJSONObject: info, options: [.sortedKeys]) {
                return scheme + "://" + String(decoding: data, as: UTF8.self)
            }
        }
        // SS legacy:整体 Base64(method:password@host:port)。
        if scheme == "shadowsocks", !payload.contains("@"),
           let decoded = HubSubscriptionImport.base64Data(payload),
           let authority = String(data: decoded, encoding: .utf8) {
            return scheme + "://" + authority
        }
        guard let parts = URLComponents(string: base) else { return scheme + "://" + payload }
        let query = (parts.queryItems ?? [])
            .map { $0.name.lowercased() + "=" + ($0.value ?? "") }
            .sorted().joined(separator: "&")
        var identity = scheme + "://"
        if let user = parts.user { identity += user }
        if let password = parts.password { identity += ":" + password }
        if parts.user != nil { identity += "@" }
        identity += (parts.host ?? "").lowercased()
        if let port = parts.port { identity += ":\(port)" }
        identity += parts.path
        if !query.isEmpty { identity += "?" + query }
        return identity
    }

    private static func normalizedJSON(_ configuration: String) -> String {
        guard var record = (try? JSONSerialization.jsonObject(
            with: Data(configuration.utf8))) as? [String: Any] else { return configuration }
        record.removeValue(forKey: "tag")
        if let type = record["type"] as? String {
            record["type"] = canonicalScheme(type)
        }
        guard let data = try? JSONSerialization.data(
            withJSONObject: record, options: [.sortedKeys, .withoutEscapingSlashes])
        else { return configuration }
        return String(decoding: data, as: UTF8.self)
    }

    private static func normalizedClash(_ configuration: String) -> String {
        var text = configuration.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { line in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                return !trimmed.hasPrefix("name:") && !trimmed.hasPrefix("- name:")
            }
            .joined(separator: "\n")
        for (alias, canonical) in [("hy2", "hysteria2"), ("hy", "hysteria"),
                                   ("ss", "shadowsocks"), ("socks5", "socks")] {
            text = text.replacingOccurrences(of: "type: \(alias)\n", with: "type: \(canonical)\n")
                .replacingOccurrences(of: "type: \(alias),", with: "type: \(canonical),")
                .replacingOccurrences(of: "type: \(alias)}", with: "type: \(canonical)}")
        }
        return text
    }
}

extension HubNode {
    var schemeDisplay: String {
        switch HubNodeIdentity.canonicalScheme(scheme) {
        case "shadowsocks": return "Shadowsocks"
        case "hysteria2": return "Hysteria2"
        case "hysteria": return "Hysteria"
        case "socks": return "SOCKS"
        case "anytls": return "AnyTLS"
        case "shadowtls": return "ShadowTLS"
        default: return scheme.uppercased()
        }
    }
}

struct HubImportResult: Sendable {
    var nodes: [HubNode]
    var rejected: Int
    var invalidReality: Int

    init(_ parsed: HubParsedSubscription) {
        nodes = parsed.nodes
        rejected = parsed.rejected
        invalidReality = parsed.invalidReality
    }

    init(nodes: [HubNode], rejected: Int, invalidReality: Int) {
        self.nodes = nodes
        self.rejected = rejected
        self.invalidReality = invalidReality
    }
}

enum HubSubscriptionImport {
    static func parse(_ data: Data) throws -> HubImportResult {
        try parse(data, depth: 0)
    }

    private static func parse(_ data: Data, depth: Int) throws -> HubImportResult {
        try Task.checkCancellation()
        guard data.count <= HubSubscriptionParser.byteLimit else { throw HubError.tooLarge }
        guard let decoded = decodeText(data) else { throw HubError.invalidFormat }
        let text = decoded.trimmingCharacters(
            in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))
        guard !text.isEmpty else { throw HubError.invalidFormat }

        if isHTML(text) {
            // 错误页/验证页:能抠出节点链接就救,抠不出如实报不支持,
            // 不把整页 HTML 当 YAML 吞掉装没事。
            let tokens = extractURITokens(from: text)
            guard !tokens.isEmpty else { throw HubError.unsupportedFormat }
            return try parseURITokens(tokens, garbage: 0)
        }
        if text.hasPrefix("{") || text.hasPrefix("[") {
            return try parseJSONText(text)
        }
        if isYAML(text) {
            do {
                return postProcess(HubImportResult(try HubSubscriptionParser.parse(Data(text.utf8))))
            } catch let error as HubError where error == .unsupportedFormat {
                let tokens = extractURITokens(from: text)
                guard !tokens.isEmpty else { throw error }
                return try parseURITokens(tokens, garbage: 0)
            }
        }
        if depth < 3, let inner = base64Payload(text) {
            return try parse(inner, depth: depth + 1)
        }
        let (tokens, garbage) = lineTokens(text)
        if !tokens.isEmpty {
            return try parseURITokens(tokens, garbage: garbage)
        }
        // 顶层 YAML 序列等其余形态交回核心。
        return postProcess(HubImportResult(try HubSubscriptionParser.parse(Data(text.utf8))))
    }

    private static func decodeText(_ data: Data) -> String? {
        if let text = String(data: data, encoding: .utf8) { return text }
        let bytes = [UInt8](data.prefix(4))
        if bytes.count >= 2, bytes[0] == 0xFF, bytes[1] == 0xFE {
            return String(data: data, encoding: .utf16LittleEndian)
        }
        if bytes.count >= 2, bytes[0] == 0xFE, bytes[1] == 0xFF {
            return String(data: data, encoding: .utf16BigEndian)
        }
        // 无 BOM 的 UTF-16:ASCII 字符一侧大量零字节。
        let sample = [UInt8](data.prefix(400))
        if sample.count >= 40 {
            let evenZeros = stride(from: 0, to: sample.count, by: 2).filter { sample[$0] == 0 }.count
            let oddZeros = stride(from: 1, to: sample.count, by: 2).filter { sample[$0] == 0 }.count
            if oddZeros > sample.count / 8 { return String(data: data, encoding: .utf16LittleEndian) }
            if evenZeros > sample.count / 8 { return String(data: data, encoding: .utf16BigEndian) }
        }
        return nil
    }

    private static func isHTML(_ text: String) -> Bool {
        let head = text.prefix(1024).lowercased()
        return head.hasPrefix("<!doctype html") || head.hasPrefix("<html")
            || head.contains("<html ") || head.contains("<html>")
            || head.hasPrefix("<head") || head.hasPrefix("<body")
    }

    private static func isYAML(_ text: String) -> Bool {
        text.hasPrefix("proxies:") || text.contains("\nproxies:")
            || text.hasPrefix("proxy-providers:") || text.contains("\nproxy-providers:")
    }

    static func base64Data(_ value: String) -> Data? {
        var normalized = value.filter { !$0.isWhitespace }
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = normalized.utf8.count % 4
        guard remainder != 1 else { return nil }
        if remainder != 0 { normalized.append(String(repeating: "=", count: 4 - remainder)) }
        return Data(base64Encoded: normalized)
    }

    /// 整段 Base64(标准/urlsafe/缺 padding/多层嵌套由递归处理)。
    /// 只有解码后像订阅内容才认,避免把普通文本误吞。
    private static func base64Payload(_ text: String) -> Data? {
        let compact = text.filter { !$0.isWhitespace }
        guard compact.count >= 16,
              compact.allSatisfy({ $0.isLetter || $0.isNumber || "+/=_-".contains($0) }),
              let decoded = base64Data(compact),
              let inner = String(data: decoded, encoding: .utf8) else { return nil }
        let trimmed = inner.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains("://") || trimmed.hasPrefix("{") || trimmed.hasPrefix("[")
            || trimmed.contains("proxies:") else { return nil }
        return decoded
    }

    /// 从任意文本抠 scheme:// 片段(HTML/混合文本救援)。
    private static func extractURITokens(from text: String) -> [String] {
        var tokens: [String] = []
        var search = text.startIndex
        while let separator = text.range(of: "://", range: search..<text.endIndex) {
            var start = separator.lowerBound
            while start > text.startIndex {
                let previous = text.index(before: start)
                let character = text[previous]
                guard character.isLetter || character.isNumber
                    || character == "+" || character == "-" || character == "." else { break }
                start = previous
            }
            var end = separator.upperBound
            while end < text.endIndex {
                let character = text[end]
                if character.isWhitespace || "<>\"'".contains(character) { break }
                end = text.index(after: end)
            }
            if start < separator.lowerBound {
                tokens.append(String(text[start..<end]))
            }
            search = end > separator.upperBound ? end : separator.upperBound
            if tokens.count > HubSubscriptionParser.nodeLimit { break }
        }
        return tokens
    }

    /// 逐行 URI 列表:首行垃圾/不支持协议打头也不整单失败;
    /// 非 URI 行按核心旧语义计入跳过数。
    private static func lineTokens(_ text: String) -> (tokens: [String], garbage: Int) {
        var tokens: [String] = []
        var garbage = 0
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("//") { continue }
            // 整行就是一条 URI 时保留全行(名称含空格不截断)。
            if line.components(separatedBy: "://").count == 2,
               let separator = line.range(of: "://"),
               line[..<separator.lowerBound].allSatisfy({
                   $0.isLetter || $0.isNumber || "+-.".contains($0)
               }) {
                tokens.append(line)
                continue
            }
            let found = extractURITokens(from: line)
            if found.isEmpty { garbage += 1 } else { tokens.append(contentsOf: found) }
        }
        return (tokens, garbage)
    }

    private enum URINormalization {
        case uri(String)
        case record([String: Any])
        case rejected
    }

    private static func parseURITokens(_ tokens: [String], garbage: Int) throws -> HubImportResult {
        guard tokens.count + garbage <= HubSubscriptionParser.nodeLimit else {
            throw HubError.tooLarge
        }
        var nodes: [HubNode] = []
        var rejected = garbage
        var invalidReality = 0
        for token in tokens {
            try Task.checkCancellation()
            switch normalizeURI(token) {
            case .rejected:
                rejected += 1
            case .uri(let uri):
                do {
                    let parsed = try HubSubscriptionParser.parse(Data(uri.utf8))
                    for node in parsed.nodes {
                        if let fixed = fixNode(node) { nodes.append(fixed) } else { rejected += 1 }
                    }
                    rejected += parsed.rejected
                    invalidReality += parsed.invalidReality
                } catch HubError.invalidReality {
                    invalidReality += 1
                } catch {
                    rejected += 1
                }
            case .record(let record):
                if let node = nodeFromRecord(record) { nodes.append(node) } else { rejected += 1 }
            }
        }
        let unique = dedupe(nodes)
        guard !unique.isEmpty else {
            throw invalidReality > 0 ? HubError.invalidReality : HubError.unsupportedFormat
        }
        return HubImportResult(nodes: unique, rejected: rejected, invalidReality: invalidReality)
    }

    private static func normalizeURI(_ rawToken: String) -> URINormalization {
        var token = rawToken.trimmingCharacters(in: .whitespaces)
        while token.hasPrefix("- ") { token = String(token.dropFirst(2)) }
        token = token.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        while token.hasSuffix(",") || token.hasSuffix(";") { token = String(token.dropLast()) }
        guard let separator = token.range(of: "://") else { return .rejected }
        var scheme = token[..<separator.lowerBound].lowercased()
        if scheme == "socks5h" { scheme = "socks5" }
        if scheme == "shadow-tls" { scheme = "shadowtls" }
        // ShadowTLS 在 sing-box 里是 detour 包装层,单独节点连不上,
        // 且隧道配置明确拦截 detour:如实跳过,不假解析。
        if scheme == "shadowtls" { return .rejected }
        token = scheme + String(token[separator.lowerBound...])
        // 名称/密码里的裸空格让 URLComponents 整行失败,先编码。
        token = token.replacingOccurrences(of: " ", with: "%20")

        if scheme == "socks4" || scheme == "socks4a" {
            guard let parts = URLComponents(string: token), let host = parts.host,
                  !host.isEmpty else { return .rejected }
            var record: [String: Any] = [
                "type": "socks", "version": scheme == "socks4a" ? "4a" : "4",
                "server": host, "server_port": parts.port ?? 1080,
                "tag": parts.fragment ?? host
            ]
            if let user = parts.user, !user.isEmpty { record["username"] = user }
            return .record(record)
        }
        guard let parts = URLComponents(string: token) else { return .uri(token) }
        let query = Dictionary((parts.queryItems ?? []).map { ($0.name.lowercased(), $0.value ?? "") },
                               uniquingKeysWith: { first, _ in first })
        // TUIC 必须 UUID+密码;token 形态核心连不上,提前如实跳过。
        if scheme == "tuic" {
            guard let user = parts.user, UUID(uuidString: user) != nil,
                  let password = parts.password, !password.isEmpty else { return .rejected }
        }
        // SOCKS 版本参数:核心 URI 转换写死版本 5,改走 JSON 记录。
        if ["socks", "socks5"].contains(scheme),
           let version = query["version"], ["4", "4a"].contains(version),
           let host = parts.host, !host.isEmpty {
            var record: [String: Any] = [
                "type": "socks", "version": version, "server": host,
                "server_port": parts.port ?? 1080, "tag": parts.fragment ?? host
            ]
            if let user = parts.user, !user.isEmpty { record["username"] = user }
            if let password = parts.password, !password.isEmpty { record["password"] = password }
            return .record(record)
        }
        var result = token
        // hy2/trojan/anytls/snell/hysteria 的 user:pass 形态:核心转换
        // 要求 password 组件为空,合并成单个凭据再解析。
        if ["hysteria2", "hy2", "trojan", "anytls", "snell", "hysteria", "hy"].contains(scheme),
           let user = parts.user, let password = parts.password, !password.isEmpty {
            var rebuilt = parts
            let combined = user + ":" + password
            rebuilt.percentEncodedUser = combined.addingPercentEncoding(
                withAllowedCharacters: CharacterSet.alphanumerics.union(
                    CharacterSet(charactersIn: "-._~"))) ?? combined
            rebuilt.password = nil
            if let value = rebuilt.string { result = value }
        }
        // Reality 缺 fp 时核心按无效 Reality 丢弃;fp=chrome 是各客户端
        // 的通用默认,补齐后节点可连。缺 sni 不猜,仍如实报错。
        if scheme == "vless", query["security"]?.lowercased() == "reality", query["fp"] == nil {
            if let fragment = result.firstIndex(of: "#") {
                result.insert(contentsOf: result.contains("?") ? "&fp=chrome" : "?fp=chrome",
                              at: fragment)
            } else {
                result += result.contains("?") ? "&fp=chrome" : "?fp=chrome"
            }
        }
        return .uri(result)
    }

    private static func dedupe(_ nodes: [HubNode]) -> [HubNode] {
        var seen = Set<String>()
        return nodes.filter { seen.insert(HubNodeIdentity.key(for: $0)).inserted }
    }

    private static func postProcess(_ result: HubImportResult) -> HubImportResult {
        var nodes: [HubNode] = []
        var rejected = result.rejected
        for node in result.nodes {
            if let fixed = fixNode(node) { nodes.append(fixed) } else { rejected += 1 }
        }
        return HubImportResult(nodes: dedupe(nodes), rejected: rejected,
                               invalidReality: result.invalidReality)
    }

    /// 核心能解析但连不上的节点在这里修正或如实剔除:
    /// 别名 type(ss/hy2/hy/socks5/https 的 JSON、hy/https 的 Clash)、
    /// shadowtls、缺凭据的 JSON 记录。
    private static func fixNode(_ node: HubNode) -> HubNode? {
        if HubNodeIdentity.canonicalScheme(node.scheme) == "shadowtls" { return nil }
        switch node.format {
        case .uri:
            switch normalizeURI(node.configuration) {
            case .rejected: return nil
            case .record(let record): return nodeFromRecord(record)
            case .uri(let uri):
                if uri == node.configuration { return node }
                return (try? HubSubscriptionParser.parse(Data(uri.utf8)))?.nodes.first
            }
        case .singBox:
            guard var record = (try? JSONSerialization.jsonObject(
                with: Data(node.configuration.utf8))) as? [String: Any],
                let type = (record["type"] as? String)?.lowercased() else { return nil }
            var changed = false
            switch type {
            case "ss": record["type"] = "shadowsocks"; changed = true
            case "hy2": record["type"] = "hysteria2"; changed = true
            case "hy": record["type"] = "hysteria"; changed = true
            case "socks5":
                record["type"] = "socks"
                if record["version"] == nil { record["version"] = "5" }
                changed = true
            case "https":
                record["type"] = "http"
                var tls = record["tls"] as? [String: Any] ?? [:]
                tls["enabled"] = true
                record["tls"] = tls
                changed = true
            default: break
            }
            guard credentialsPresent(record) else { return nil }
            if !changed { return node }
            return nodeFromRecord(record)
        case .clash:
            let scheme = node.scheme.lowercased()
            guard scheme == "hy" || scheme == "https" else { return node }
            var configuration = node.configuration
            if scheme == "hy" {
                configuration = configuration
                    .replacingOccurrences(of: "type: hy\n", with: "type: hysteria\n")
                    .replacingOccurrences(of: "type: hy,", with: "type: hysteria,")
                    .replacingOccurrences(of: "type: hy}", with: "type: hysteria}")
            } else {
                configuration = configuration
                    .replacingOccurrences(of: "type: https\n", with: "type: http\n")
                    .replacingOccurrences(of: "type: https,", with: "type: http,")
                    .replacingOccurrences(of: "type: https}", with: "type: http}")
                if !configuration.contains("tls:") {
                    if let closing = configuration.lastIndex(of: "}") {
                        configuration.insert(contentsOf: ", tls: true", at: closing)
                    } else {
                        configuration += "  tls: true\n"
                    }
                }
            }
            guard configuration != node.configuration,
                  let reparsed = try? HubSubscriptionParser.parse(Data(configuration.utf8)),
                  let fixed = reparsed.nodes.first,
                  HubNodeIdentity.canonicalScheme(fixed.scheme)
                    == HubNodeIdentity.canonicalScheme(node.scheme) || scheme == "https"
            else { return nil }
            return fixed
        }
    }

    private static func credentialsPresent(_ record: [String: Any]) -> Bool {
        func present(_ key: String) -> Bool {
            (record[key] as? String).map { !$0.isEmpty } ?? false
        }
        switch HubNodeIdentity.canonicalScheme((record["type"] as? String) ?? "") {
        case "vless", "vmess": return present("uuid")
        case "tuic": return present("uuid") && present("password")
        case "trojan", "anytls", "hysteria2": return present("password")
        case "shadowsocks": return present("method") && present("password")
        case "snell": return present("psk")
        default: return true
        }
    }

    private static func nodeFromRecord(_ record: [String: Any]) -> HubNode? {
        guard credentialsPresent(record),
              let data = try? JSONSerialization.data(
                withJSONObject: ["outbounds": [record]], options: [.sortedKeys]),
              let parsed = try? HubSubscriptionParser.parse(data),
              let node = parsed.nodes.first else { return nil }
        return fixNodeShallow(node)
    }

    /// nodeFromRecord 的结果已是规范 type,只再挡 shadowtls,防递归。
    private static func fixNodeShallow(_ node: HubNode) -> HubNode? {
        HubNodeIdentity.canonicalScheme(node.scheme) == "shadowtls" ? nil : node
    }

    // MARK: JSON 变体

    private static func parseJSONText(_ text: String) throws -> HubImportResult {
        let data = Data(text.utf8)
        // SIP008 带 plugin 时核心解析会丢 plugin 生成假节点:先让核心
        // 校验(重复键/深度等安全检查不绕过),再用转换结果。
        if let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
           let servers = root["servers"] as? [[String: Any]],
           servers.contains(where: { $0["plugin"] != nil }) {
            let validated = try HubSubscriptionParser.parse(data)
            if let rescued = try? jsonRescue(text), rescued.nodes.count >= validated.nodes.count {
                return rescued
            }
            return postProcess(HubImportResult(validated))
        }
        do {
            return postProcess(HubImportResult(try HubSubscriptionParser.parse(data)))
        } catch let error as HubError where error == .unsupportedFormat {
            // Clash JSON / 通用 proxies|nodes|data 包装 / 混合数组。
            if let rescued = try? jsonRescue(text) { return rescued }
            throw error
        } catch let error as HubError where error == .invalidFormat {
            // JSONL:每行一个 outbound 对象。重复安全键不救援。
            if let rescued = try? jsonLinesRescue(text) { return rescued }
            throw error
        }
    }

    private enum RecordConversion {
        case record([String: Any])
        case skip
        case rejected
    }

    private static func jsonRescue(_ text: String) throws -> HubImportResult {
        guard let root = try? JSONSerialization.jsonObject(with: Data(text.utf8)) else {
            throw HubError.invalidFormat
        }
        var records: [[String: Any]] = []
        var uriTokens: [String] = []
        if let object = root as? [String: Any] {
            for key in ["proxies", "nodes", "data", "list", "items", "servers"] {
                if let list = object[key] as? [[String: Any]] { records = list; break }
                if let list = object[key] as? [String] { uriTokens = list; break }
            }
            if records.isEmpty && uriTokens.isEmpty {
                if object["protocol"] != nil {
                    // 单个 V2Ray/Xray outbound:包成 outbounds 交核心转换。
                    let wrapped = try JSONSerialization.data(
                        withJSONObject: ["outbounds": [object]], options: [.sortedKeys])
                    return postProcess(HubImportResult(try HubSubscriptionParser.parse(wrapped)))
                }
                throw HubError.unsupportedFormat
            }
        } else if let list = root as? [Any] {
            for entry in list {
                if let record = entry as? [String: Any] { records.append(record) }
                else if let token = entry as? String, token.contains("://") { uriTokens.append(token) }
            }
            guard !records.isEmpty || !uriTokens.isEmpty else { throw HubError.unsupportedFormat }
        } else {
            throw HubError.unsupportedFormat
        }
        return try collectRecords(records, uriTokens: uriTokens)
    }

    private static func jsonLinesRescue(_ text: String) throws -> HubImportResult {
        var records: [[String: Any]] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            guard trimmed.hasPrefix("{"), trimmed.hasSuffix("}"),
                  let record = (try? JSONSerialization.jsonObject(
                    with: Data(trimmed.utf8))) as? [String: Any] else {
                throw HubError.invalidFormat
            }
            for key in ["\"enabled\"", "\"insecure\"", "\"type\"", "\"server\""] {
                guard trimmed.components(separatedBy: key).count <= 2 else {
                    throw HubError.invalidFormat
                }
            }
            records.append(record)
        }
        guard records.count > 1 else { throw HubError.invalidFormat }
        return try collectRecords(records, uriTokens: [])
    }

    private static func collectRecords(
        _ records: [[String: Any]], uriTokens: [String]
    ) throws -> HubImportResult {
        guard records.count + uriTokens.count <= HubSubscriptionParser.nodeLimit else {
            throw HubError.tooLarge
        }
        var nodes: [HubNode] = []
        var rejected = 0
        var invalidReality = 0
        var converted: [[String: Any]] = []
        for record in records {
            if record["protocol"] != nil && record["type"] == nil {
                // V2Ray/Xray 记录逐条交核心转换,失败如实计数。
                if let data = try? JSONSerialization.data(
                    withJSONObject: ["outbounds": [record]], options: [.sortedKeys]),
                   let parsed = try? HubSubscriptionParser.parse(data) {
                    nodes.append(contentsOf: parsed.nodes)
                    rejected += parsed.rejected
                    invalidReality += parsed.invalidReality
                } else { rejected += 1 }
                continue
            }
            switch convertRecord(record) {
            case .record(let value): converted.append(value)
            case .skip: break
            case .rejected: rejected += 1
            }
        }
        if !converted.isEmpty {
            let data = try JSONSerialization.data(
                withJSONObject: ["outbounds": converted], options: [.sortedKeys])
            do {
                let parsed = try HubSubscriptionParser.parse(data)
                nodes.append(contentsOf: parsed.nodes)
                rejected += parsed.rejected
                invalidReality += parsed.invalidReality
            } catch HubError.invalidReality {
                invalidReality += converted.count
            } catch {
                rejected += converted.count
            }
        }
        if !uriTokens.isEmpty {
            do {
                let parsed = try parseURITokens(uriTokens, garbage: 0)
                nodes.append(contentsOf: parsed.nodes)
                rejected += parsed.rejected
                invalidReality += parsed.invalidReality
            } catch HubError.invalidReality {
                invalidReality += uriTokens.count
            } catch {
                rejected += uriTokens.count
            }
        }
        var fixed: [HubNode] = []
        for node in nodes {
            if let value = fixNode(node) { fixed.append(value) } else { rejected += 1 }
        }
        let unique = dedupe(fixed)
        guard !unique.isEmpty else {
            throw invalidReality > 0 ? HubError.invalidReality : HubError.unsupportedFormat
        }
        return HubImportResult(nodes: unique, rejected: rejected, invalidReality: invalidReality)
    }

    private static func stringField(_ record: [String: Any], _ keys: [String]) -> String? {
        for key in keys {
            if let value = record[key] as? String, !value.isEmpty { return value }
            if let value = record[key] as? NSNumber,
               String(cString: value.objCType) != "c" { return value.stringValue }
        }
        return nil
    }

    private static func intField(_ record: [String: Any], _ keys: [String]) -> Int? {
        for key in keys {
            if let value = record[key] as? String, let number = Int(value) { return number }
            if let value = record[key] as? NSNumber,
               String(cString: value.objCType) != "c",
               value.doubleValue.rounded() == value.doubleValue {
                return Int(exactly: value.doubleValue)
            }
        }
        return nil
    }

    private static func boolField(_ record: [String: Any], _ keys: [String]) -> Bool? {
        for key in keys {
            if let value = record[key] as? Bool { return value }
            if let value = record[key] as? String {
                if ["true", "1", "yes"].contains(value.lowercased()) { return true }
                if ["false", "0", "no"].contains(value.lowercased()) { return false }
            }
        }
        return nil
    }

    /// Clash JSON / SIP008 / 通用 JSON 记录 -> sing-box outbound。
    /// 核心注册表没有的协议一律 rejected,不假解析。
    private static func convertRecord(_ record: [String: Any]) -> RecordConversion {
        var rawType = (stringField(record, ["type", "scheme"]) ?? "").lowercased()
        if rawType.isEmpty {
            // SIP008 servers[] 与部分通用记录不带 type,按凭据字段推断。
            if record["method"] != nil { rawType = "shadowsocks" }
            else if record["psk"] != nil { rawType = "snell" }
            else if record["auth_str"] != nil || record["auth-str"] != nil { rawType = "hysteria" }
        }
        if ["selector", "urltest", "direct", "block", "dns"].contains(rawType) { return .skip }
        let type = HubNodeIdentity.canonicalScheme(rawType == "https" ? "http" : rawType)
        let supported: Set<String> = ["vless", "vmess", "trojan", "shadowsocks", "hysteria",
                                      "hysteria2", "tuic", "socks", "http", "anytls", "snell"]
        guard supported.contains(type) else { return .rejected }
        guard let server = stringField(record, ["server", "address", "host", "add"]),
              let port = intField(record, ["server_port", "port"]), (1...65535).contains(port)
        else { return .rejected }
        let clashKeys: Set<String> = ["cipher", "network", "ws-opts", "grpc-opts", "h2-opts",
                                      "http-opts", "xhttp-opts", "httpupgrade-opts", "reality-opts",
                                      "servername", "skip-cert-verify", "client-fingerprint",
                                      "alterId", "alter-id", "plugin-opts", "obfs-password",
                                      "congestion-controller", "udp-relay-mode", "auth-str",
                                      "remarks", "plugin", "dialer-proxy"]
        let isClash = rawType != type || rawType == "https"
            || !clashKeys.isDisjoint(with: record.keys)
        if !isClash {
            // 已是 sing-box 形态:原样保留(含 tls/transport),只补别名字段。
            var value = record
            value["type"] = type
            value["server"] = server
            value["server_port"] = port
            if value["tag"] == nil {
                value["tag"] = stringField(record, ["name", "remarks", "ps"]) ?? server
            }
            return credentialsPresent(value) ? .record(value) : .rejected
        }
        var value: [String: Any] = [
            "type": type, "server": server, "server_port": port,
            "tag": stringField(record, ["name", "tag", "remarks", "ps"]) ?? server
        ]
        switch type {
        case "vless", "vmess":
            guard let uuid = stringField(record, ["uuid", "id"]),
                  UUID(uuidString: uuid) != nil else { return .rejected }
            value["uuid"] = uuid
            if type == "vless" {
                if let flow = stringField(record, ["flow"]) { value["flow"] = flow }
            } else {
                value["security"] = stringField(record, ["cipher", "security"]) ?? "auto"
                if let alter = intField(record, ["alterId", "alter-id", "aid"]) {
                    value["alter_id"] = alter
                }
            }
        case "shadowsocks":
            guard let method = stringField(record, ["cipher", "method"]),
                  let password = stringField(record, ["password"]) else { return .rejected }
            value["method"] = method
            value["password"] = password
            if let plugin = stringField(record, ["plugin"]) {
                value["plugin"] = plugin == "obfs" || plugin == "simple-obfs" ? "obfs-local" : plugin
                if let opts = record["plugin-opts"] as? [String: Any] {
                    let pairs = opts.keys.sorted().compactMap { key -> String? in
                        if let text = opts[key] as? String { return "\(key)=\(text)" }
                        if let flag = opts[key] as? Bool { return flag ? key : nil }
                        if let number = opts[key] as? NSNumber { return "\(key)=\(number.stringValue)" }
                        return nil
                    }
                    if !pairs.isEmpty { value["plugin_opts"] = pairs.joined(separator: ";") }
                } else if let opts = stringField(record, ["plugin_opts", "plugin-opts"]) {
                    value["plugin_opts"] = opts
                }
            }
            if let flag = boolField(record, ["udp-over-tcp", "udp_over_tcp"]) {
                value["udp_over_tcp"] = flag
            }
        case "trojan", "anytls":
            guard let password = stringField(record, ["password"]) else { return .rejected }
            value["password"] = password
        case "hysteria2":
            guard let password = stringField(record, ["password", "auth"]) else { return .rejected }
            value["password"] = password
            if let obfs = stringField(record, ["obfs"]) {
                value["obfs"] = ["type": obfs,
                                 "password": stringField(record, ["obfs-password", "obfs_password"]) ?? ""]
            }
            if let up = intField(record, ["up", "up_mbps"]) { value["up_mbps"] = up }
            if let down = intField(record, ["down", "down_mbps"]) { value["down_mbps"] = down }
            if let ports = stringField(record, ["ports", "mport"]) {
                value["server_ports"] = ports.split(separator: ",")
                    .map { String($0).replacingOccurrences(of: "-", with: ":") }
            }
            if let hop = stringField(record, ["hop-interval", "hop_interval"]) {
                value["hop_interval"] = Int(hop) != nil ? hop + "s" : hop
            }
        case "hysteria":
            if let auth = stringField(record, ["auth-str", "auth_str", "auth", "password"]) {
                value["auth_str"] = auth
            }
            if let up = intField(record, ["up", "up_mbps"]) { value["up_mbps"] = up }
            if let down = intField(record, ["down", "down_mbps"]) { value["down_mbps"] = down }
            if let obfs = stringField(record, ["obfs"]) { value["obfs"] = obfs }
        case "tuic":
            guard let uuid = stringField(record, ["uuid", "id"]),
                  UUID(uuidString: uuid) != nil,
                  let password = stringField(record, ["password"]) else { return .rejected }
            value["uuid"] = uuid
            value["password"] = password
            if let congestion = stringField(record, ["congestion-controller", "congestion-control", "congestion_control"]) {
                value["congestion_control"] = congestion
            }
            if let mode = stringField(record, ["udp-relay-mode", "udp_relay_mode"]) {
                value["udp_relay_mode"] = mode
            }
            if let flag = boolField(record, ["disable-sni", "disable_sni"]) {
                value["disable_sni"] = flag
            }
            if let flag = boolField(record, ["reduce-rtt", "zero-rtt-handshake"]) {
                value["zero_rtt_handshake"] = flag
            }
        case "snell":
            guard let psk = stringField(record, ["psk", "password"]) else { return .rejected }
            value["psk"] = psk
            if let version = intField(record, ["version"]) { value["version"] = version }
            if let opts = record["obfs-opts"] as? [String: Any] {
                var obfs: [String: Any] = [:]
                if let mode = opts["mode"] as? String { obfs["mode"] = mode }
                if let host = opts["host"] as? String { obfs["host"] = host }
                if !obfs.isEmpty { value["obfs"] = obfs }
            }
        case "socks":
            value["version"] = stringField(record, ["version"]) ?? "5"
            if let user = stringField(record, ["username", "user"]) { value["username"] = user }
            if let password = stringField(record, ["password", "pass"]) { value["password"] = password }
        case "http":
            if let user = stringField(record, ["username", "user"]) { value["username"] = user }
            if let password = stringField(record, ["password", "pass"]) { value["password"] = password }
            if let headers = record["headers"] as? [String: Any] {
                let text = headers.compactMapValues { $0 as? String }
                if !text.isEmpty { value["headers"] = text }
            }
        default:
            return .rejected
        }
        if boolField(record, ["udp"]) == false { value["network"] = "tcp" }
        if !["shadowsocks", "snell"].contains(type) {
            if let tls = clashTLS(record, type: type, forceTLS: rawType == "https") {
                value["tls"] = tls
            }
            if let transport = clashTransport(record) {
                value["transport"] = transport
            }
        }
        return credentialsPresent(value) ? .record(value) : .rejected
    }

    private static func clashTLS(
        _ record: [String: Any], type: String, forceTLS: Bool
    ) -> [String: Any]? {
        let defaultTLS = ["trojan", "hysteria2", "hysteria", "tuic", "anytls"].contains(type)
        let enabled = forceTLS || (boolField(record, ["tls"]) ?? defaultTLS)
        guard enabled else { return nil }
        var tls: [String: Any] = ["enabled": true]
        if let name = stringField(record, ["servername", "sni"]) { tls["server_name"] = name }
        if boolField(record, ["skip-cert-verify", "insecure"]) == true {
            tls["insecure"] = true
        }
        if let alpn = record["alpn"] as? [String] { tls["alpn"] = alpn }
        else if let alpn = stringField(record, ["alpn"]) {
            tls["alpn"] = alpn.split(separator: ",").map {
                $0.trimmingCharacters(in: .whitespaces)
            }
        }
        if let fingerprint = stringField(record, ["client-fingerprint", "fingerprint"]) {
            tls["utls"] = ["enabled": true, "fingerprint": fingerprint]
        }
        if let reality = record["reality-opts"] as? [String: Any],
           let key = reality["public-key"] as? String {
            var options: [String: Any] = ["enabled": true, "public_key": key]
            if let shortID = reality["short-id"] as? String { options["short_id"] = shortID }
            else if let shortID = reality["short-id"] as? NSNumber {
                options["short_id"] = shortID.stringValue
            }
            tls["reality"] = options
            if tls["utls"] == nil { tls["utls"] = ["enabled": true, "fingerprint": "chrome"] }
        }
        return tls
    }

    private static func clashTransport(_ record: [String: Any]) -> [String: Any]? {
        let network = (stringField(record, ["network"]) ?? "tcp").lowercased()
        func opts(_ key: String) -> [String: Any] { record[key] as? [String: Any] ?? [:] }
        func listFirst(_ value: Any?) -> String? {
            if let text = value as? String { return text }
            if let list = value as? [String] { return list.first }
            return nil
        }
        func hostList(_ value: Any?) -> [String]? {
            if let text = value as? String { return [text] }
            if let list = value as? [String], !list.isEmpty { return list }
            return nil
        }
        switch network {
        case "ws", "websocket":
            let ws = opts("ws-opts")
            var transport: [String: Any] = ["type": "ws", "path": listFirst(ws["path"]) ?? "/"]
            if let headers = ws["headers"] as? [String: Any] {
                let text = headers.compactMapValues { $0 as? String }
                if !text.isEmpty { transport["headers"] = text }
            }
            if let early = intField(ws, ["max-early-data"]) { transport["max_early_data"] = early }
            if let name = ws["early-data-header-name"] as? String {
                transport["early_data_header_name"] = name
            }
            return transport
        case "grpc":
            let grpc = opts("grpc-opts")
            return ["type": "grpc",
                    "service_name": grpc["grpc-service-name"] as? String ?? ""]
        case "http", "h2":
            let http = record["http-opts"] != nil ? opts("http-opts") : opts("h2-opts")
            var transport: [String: Any] = ["type": "http", "path": listFirst(http["path"]) ?? "/"]
            if let hosts = hostList(http["host"]) { transport["host"] = hosts }
            if let headers = http["headers"] as? [String: Any],
               let host = headers["Host"] as? String {
                transport["host"] = [host]
            }
            return transport
        case "httpupgrade":
            let upgrade = opts("httpupgrade-opts")
            var transport: [String: Any] = ["type": "httpupgrade",
                                            "path": listFirst(upgrade["path"]) ?? "/"]
            if let host = upgrade["host"] as? String { transport["host"] = host }
            return transport
        case "xhttp", "splithttp":
            let xhttp = opts("xhttp-opts")
            var transport: [String: Any] = ["type": "httpupgrade",
                                            "path": listFirst(xhttp["path"]) ?? "/"]
            if let host = xhttp["host"] as? String { transport["host"] = host }
            return transport
        default:
            return nil
        }
    }
}
