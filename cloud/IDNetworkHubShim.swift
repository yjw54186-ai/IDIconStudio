// SPDX-License-Identifier: GPL-3.0-only
// 紫序 NetworkHub AppLayer 全量接入的宿主垫片:DawnUI 设计。
// 原 AppLayer 14 文件原样编译;此处只补宿主 App 的设计令牌/品牌/共享收件箱。
import Combine
import CryptoKit
import Foundation
import SwiftUI
import os

// 以下三件是紫序宿主 App 里的原符号,AppLayer 原代码直接引用,
// 之前垫片漏补导致云编译报 CorePerformanceTrace 缺失(build421)。
// 一次性全扫 AppLayer 引用 vs 上游定义,缺失只有这三件,原样补齐。

/// 固定标签性能打点(原 GestaltX/CorePerformanceTrace.swift 原样)。
/// Fixed labels only: never interpolate URLs, IPs, paths, document keys or user data.
enum CorePerformanceTrace {
    static let signposter = OSSignposter(subsystem: "com.lilashift.performance", category: "Core")
}

/// SHA-256 唯一实现(原 GestaltX/BackupEngine.swift 的摘要部分原样;
/// createPreWriteBackup 依赖宿主文件库,不搬,AppLayer 也未引用)。
enum BackupEngine {
    static func sha256Hex(of data: Data) -> String {
        hex(sha256Digest(of: data))
    }
    static func sha256Digest(of data: Data) -> SHA256.Digest {
        SHA256.hash(data: data)
    }
    static func sha256Hex(readChunk: () throws -> Data) rethrows -> String {
        var hasher = SHA256()
        while true {
            let chunk = try readChunk()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hex(hasher.finalize())
    }
    private static func hex(_ digest: SHA256.Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }
}

/// 搜索防抖(原 GestaltX/SearchDebouncer.swift 原样,200ms)。
@MainActor
final class SearchDebouncer: ObservableObject {
    nonisolated static let defaultDelayNanoseconds: UInt64 = 200_000_000

    @Published private(set) var debounced: String = ""
    private var task: Task<Void, Never>?
    private var pending: (text: String, delay: UInt64)?

    deinit { task?.cancel() }

    func submit(_ text: String, delayNanoseconds: UInt64 = defaultDelayNanoseconds) {
        if let pending, pending.text == text && pending.delay == delayNanoseconds { return }
        task?.cancel()
        task = nil
        pending = nil
        guard text != debounced else { return }
        pending = (text, delayNanoseconds)
        task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            guard !Task.isCancelled, let self else { return }
            self.task = nil
            self.pending = nil
            self.debounced = text
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        pending = nil
    }
}

func AL(_ key: String) -> String { key == "Network Tools Catalog" ? "网络工具" : key }

enum GestaltBrand {
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    static let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "431"
}

enum LilaSpacing { static let large: CGFloat = 24 }
enum ExternalNetworkRoute { static let featureID = "network-hub" }
enum LilaUsageStore {
    static let recentKey = "idstudio.network.recent"
    static func recordingUse(of id: String, in raw: String) -> String {
        var items = raw.split(separator: ",").map(String.init).filter { $0 != id }
        items.insert(id, at: 0)
        return items.prefix(12).joined(separator: ",")
    }
}

/// DawnUI 动效令牌(与网页层 --dawn-spring 同语言):网络中心所有
/// 条件内容/反馈条/锁定切换统一弹簧,禁止瞬间硬切。
enum DawnMotion {
    static let spring = Animation.spring(response: 0.38, dampingFraction: 0.86)
    static let squash = Animation.spring(response: 0.32, dampingFraction: 0.62)
    static let tide = Animation.spring(response: 0.45, dampingFraction: 0.92)
}
struct DawnPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.94 : 1))
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : DawnMotion.squash,
                       value: configuration.isPressed)
    }
}

enum GlassTokens {
    static let heroTint = Color(red: 0.13, green: 0.72, blue: 0.42)
    static let cardPadding: CGFloat = 16
}

struct GlassCard<Content: View>: View {
    var tint: Color = GlassTokens.heroTint
    @ViewBuilder var content: Content
    var body: some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.82))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(tint.opacity(0.25), lineWidth: 1))
                    .shadow(color: tint.opacity(0.14), radius: 14, y: 6)
            )
    }
}

struct LilaAuroraBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.93, green: 0.98, blue: 0.95),
                                Color(red: 0.97, green: 0.97, blue: 0.93)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()
    }
}

enum AuroraCategory { case network, tools, studio }
struct AuroraCategoryView: View {
    let category: AuroraCategory
    var body: some View {
        List {
            Section("网络工具") {
                Label("VPN 连接", systemImage: "lock.shield")
                Label("我的订阅", systemImage: "tray.full")
                Label("节点", systemImage: "point.3.connected.trianglepath.dotted")
                Label("HTTPS 带宽测试", systemImage: "gauge.with.dots.needle.50percent")
                Label("DNS 解析检测", systemImage: "server.rack")
                Label("备份与隐私", systemImage: "lock.shield")
            }
        }
        .navigationTitle("网络工具")
        .scrollContentBackground(.hidden)
        .background(LilaAuroraBackground())
    }
}

// 共享配置收件箱(原 Shared/SharedNetworkInbox 的宿主版:App 沙盒目录,
// 密封格式与原版一致 Curve25519+AES.GCM,无 App Group 时仍可工作)
enum SharedNetworkInbox {
    static let notification = Notification.Name("LilaShift.NetworkHub.sharedConfiguration")
    static let maxBytes = 4 * 1024 * 1024
    private static let sealContext = Data("LilaShift sealed share v1".utf8)
    private static let publicKeyFile = "recipient-v1.pub"

    struct Entry: Sendable {
        let id: UUID
        let url: URL
        func remove() throws { try FileManager.default.removeItem(at: url) }
    }
    enum InboxError: Error { case invalidPayload, queueFull, unavailable }

    private static var directories: [URL] {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return [docs.appendingPathComponent("NetworkInbox", isDirectory: true)]
    }
    private static func pending(in folder: URL) -> [Entry] {
        let items = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return items.filter { $0.pathExtension == "hub" }.compactMap { url in
            UUID(uuidString: url.deletingPathExtension().lastPathComponent).map { Entry(id: $0, url: url) }
        }
    }
    static func publish(_ publicKey: Curve25519.KeyAgreement.PublicKey) throws {
        for folder in directories {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try publicKey.rawRepresentation.write(to: folder.appendingPathComponent(publicKeyFile), options: [.atomic])
        }
    }
    static func oldest() -> Entry? {
        directories.flatMap(pending(in:)).min {
            let a = (try? $0.url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? nil
            let b = (try? $1.url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? nil
            return (a ?? .distantFuture) < (b ?? .distantFuture)
        }
    }
    static func discardAll() {
        for folder in directories {
            for entry in pending(in: folder) { try? entry.remove() }
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(publicKeyFile))
        }
    }
    static func open(_ entry: Entry, with recipient: Curve25519.KeyAgreement.PrivateKey) throws -> Data {
        let envelope = try Data(contentsOf: entry.url)
        guard (62...(maxBytes + 61)).contains(envelope.count), envelope.first == 1 else { throw InboxError.invalidPayload }
        let sender = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: envelope.dropFirst().prefix(32))
        let shared = try recipient.sharedSecretFromKeyAgreement(with: sender)
        let key = shared.hkdfDerivedSymmetricKey(using: SHA256.self, salt: sealContext,
                                                  sharedInfo: Data(), outputByteCount: 32)
        let box = try AES.GCM.SealedBox(combined: envelope.dropFirst(33))
        return try AES.GCM.open(box, using: key, authenticating: sealContext)
    }
}
