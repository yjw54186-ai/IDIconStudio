// IDIconStudio 自有音乐插件宿主(不用 Coda):插件源/安装/能力调用。
// 协议按 meizi 插件源 index.json 与插件格式 1(plugin.json +
// module.exports.activate(coda))实现,插件源内置自动拉取。
import CryptoKit
import Foundation
import JavaScriptCore

typealias IDMJSON = [String: Any]

struct IDMIndexEntry: Codable, Identifiable {
    var id: String; var name: String; var version: String
    var description: String?; var author: String?
    var url: String; var sha256: String?
}
struct IDMIndex: Codable { var name: String?; var plugins: [IDMIndexEntry] }

struct IDMLocalized: Codable {
    var text: String
    init(from decoder: Decoder) throws {
        if let s = try? decoder.singleValueContainer().decode(String.self) {
            text = s; return
        }
        let dict = try decoder.singleValueContainer()
            .decode([String: String].self)
        text = dict["zh-Hans"] ?? dict["zh"] ?? dict.values.first ?? ""
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer(); try c.encode(text)
    }
}
struct IDMSourceDecl: Codable {
    var id: String; var name: IDMLocalized
    var shortName: IDMLocalized?; var requires: [String]
}
struct IDMManifest: Codable {
    var coda: Int; var id: String; var name: IDMLocalized
    var version: String; var author: String?
    var description: IDMLocalized?; var main: String
    var host: String?; var permissions: [String]?
    var hosts: [String]?; var secrets: [String]?
    var sources: [IDMSourceDecl]
}

enum IDMError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        if case .message(let s) = self { return s }; return nil
    }
}

@MainActor
final class IDMusicHost {
    static let shared = IDMusicHost()
    static let builtinSources = [
        "https://raw.githubusercontent.com/meizijiu-18/coda-plugins/main/index.json",
        "https://gh-proxy.org/raw.githubusercontent.com/meizijiu-18/coda-plugins/main/index-ghproxy.json",
    ]
    private(set) var indexes: [String: IDMIndex] = [:]
    private(set) var installed: [String: IDMManifest] = [:]
    private var runtimes: [String: IDMPluginRuntime] = [:]
    private var bootstrapped = false

    var root: URL {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("IDMusicHost", isDirectory: true)
    }
    func pluginDir(_ id: String) -> URL {
        root.appendingPathComponent("plugins/\(id)", isDirectory: true)
    }

    func bootstrap() async {
        guard !bootstrapped else { return }
        bootstrapped = true
        try? FileManager.default.createDirectory(
            at: root.appendingPathComponent("plugins"),
            withIntermediateDirectories: true)
        // 已安装插件:扫目录读 plugin.json,不运行脚本。
        let dirs = (try? FileManager.default.contentsOfDirectory(
            at: root.appendingPathComponent("plugins"),
            includingPropertiesForKeys: nil)) ?? []
        for dir in dirs {
            let file = dir.appendingPathComponent("plugin.json")
            if let data = try? Data(contentsOf: file),
               let m = try? JSONDecoder().decode(IDMManifest.self, from: data) {
                installed[m.id] = m
            }
        }
        // 内置插件源自动添加(与旧链同源),拉取失败不阻塞。
        for address in Self.builtinSources where indexes[address] == nil {
            _ = try? await addSource(address)
        }
        NSLog("[IDMusicHost] bootstrap installed=%d indexes=%d",
              installed.count, indexes.count)
    }

    @discardableResult
    func addSource(_ address: String) async throws -> IDMIndex {
        guard let url = URL(string: address) else {
            throw IDMError.message("插件源地址无效")
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 20
        req.setValue("IDIconStudio/1.0", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw IDMError.message("插件源拉取失败")
        }
        let index = try JSONDecoder().decode(IDMIndex.self, from: data)
        indexes[address] = index
        return index
    }

    func install(_ entry: IDMIndexEntry) async throws {
        guard let url = URL(string: entry.url) else {
            throw IDMError.message("插件下载地址无效")
        }
        var req = URLRequest(url: url); req.timeoutInterval = 60
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw IDMError.message("插件下载失败")
        }
        if let expected = entry.sha256?.lowercased(), !expected.isEmpty {
            let digest = SHA256.hash(data: data)
                .map { String(format: "%02x", $0) }.joined()
            guard digest == expected else {
                throw IDMError.message("插件校验失败(sha256 不符)")
            }
        }
        let files = try IDMZipReader.unzip(data)
        guard let manifestData = files["plugin.json"],
              let manifest = try? JSONDecoder().decode(
                IDMManifest.self, from: manifestData),
              manifest.coda == 1,
              files[manifest.main] != nil else {
            throw IDMError.message("插件包格式不对")
        }
        let dir = pluginDir(manifest.id)
        try? FileManager.default.removeItem(at: dir)
        for (path, bytes) in files {
            // 防路径穿越:只写插件目录内相对路径。
            guard !path.hasPrefix("/"), !path.contains("..") else { continue }
            let dest = dir.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: dest.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try bytes.write(to: dest)
        }
        installed[manifest.id] = manifest
        runtimes[manifest.id] = nil
        NSLog("[IDMusicHost] installed %@ %@", manifest.id, manifest.version)
    }

    func runtime(for pluginID: String) throws -> IDMPluginRuntime {
        if let r = runtimes[pluginID] { return r }
        guard let manifest = installed[pluginID] else {
            throw IDMError.message("插件未安装:\(pluginID)")
        }
        let r = try IDMPluginRuntime(host: self, manifest: manifest,
                                     dir: pluginDir(pluginID))
        runtimes[pluginID] = r
        return r
    }

    /// sourceID -> pluginID
    func pluginID(forSource sourceID: String) -> String? {
        installed.values.first {
            $0.sources.contains { $0.id == sourceID }
        }?.id
    }
    var sourceIDs: [String] {
        installed.values.flatMap { $0.sources.map(\.id) }.sorted()
    }

    /// 通用能力调用:capability 如 search@1,method 如 searchSongs。
    func call(sourceID: String, capability: String, method: String,
              args: [Any], timeout: TimeInterval = 20) async throws -> Any? {
        guard let pid = pluginID(forSource: sourceID) else {
            throw IDMError.message("平台未安装:\(sourceID)")
        }
        return try await runtime(for: pid).call(
            sourceID: sourceID, capability: capability,
            method: method, args: args, timeout: timeout)
    }

    func searchAll(_ keyword: String, limit: Int = 20,
                   offset: Int = 0) async -> [IDMJSON] {
        await bootstrap()
        var rows: [IDMJSON] = []
        await withTaskGroup(of: [IDMJSON].self) { group in
            for sourceID in sourceIDs {
                group.addTask { @MainActor in
                    guard let raw = try? await self.call(
                        sourceID: sourceID, capability: "search@1",
                        method: "searchSongs",
                        args: [keyword, limit, offset]),
                        let page = raw as? IDMJSON,
                        let items = page["items"] as? [IDMJSON]
                    else { return [] }
                    return items.map { song in
                        var s = song; s["source"] = sourceID; return s
                    }
                }
            }
            for await part in group { rows += part }
        }
        return rows
    }

    func audioSource(song: IDMJSON, quality: String = "exhigh")
        async throws -> IDMJSON {
        guard let sourceID = song["source"] as? String else {
            throw IDMError.message("歌曲缺平台")
        }
        // 音质回退:所选音质取流失败逐档降,都失败才报错。
        var lastError: Error = IDMError.message("取流失败")
        for q in [quality, "higher", "standard"] {
            do {
                let raw = try await call(
                    sourceID: sourceID, capability: "playback.audio@1",
                    method: "getAudioSource", args: [song, q], timeout: 30)
                if let dict = raw as? IDMJSON, dict["url"] is String {
                    return dict
                }
            } catch { lastError = error }
        }
        throw lastError
    }

    func lyrics(song: IDMJSON) async -> IDMJSON? {
        guard let sourceID = song["source"] as? String else { return nil }
        let raw = try? await call(
            sourceID: sourceID, capability: "lyrics@1",
            method: "getLyrics", args: [song])
        return raw as? IDMJSON
    }

    func userPlaylists(sourceID: String) async throws -> [IDMJSON] {
        let raw = try await call(
            sourceID: sourceID, capability: "library@1",
            method: "getUserPlaylists", args: [])
        if let arr = raw as? [IDMJSON] { return arr }
        if let dict = raw as? IDMJSON {
            for key in ["items", "playlists", "list", "data"] {
                if let arr = dict[key] as? [IDMJSON] { return arr }
            }
        }
        return []
    }
}

extension IDMusicHost {
    /// 插件更新:已装版本与插件源条目版本不同即有更新。
    var pluginUpdates: [IDMIndexEntry] {
        indexes.values.flatMap(\.plugins).filter { entry in
            guard let m = installed[entry.id] else { return false }
            return m.version != entry.version
        }
    }
    func hasUpdate(_ entry: IDMIndexEntry) -> Bool {
        guard let m = installed[entry.id] else { return false }
        return m.version != entry.version
    }
}
