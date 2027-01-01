// IDIconStudio 自有音乐插件宿主(不用 Coda):插件源/安装/能力调用。
// 协议按 meizi 插件源 index.json 与插件格式 1(plugin.json +
// module.exports.activate(coda))实现,插件源内置自动拉取。
import CryptoKit
import Foundation
import JavaScriptCore
import Security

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
    /// 已把保存的登录凭据 restoreSession 进当前 runtime 的平台。
    private var restoredSources: Set<String> = []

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
        restoredSources.subtract(manifest.sources.map(\.id))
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
        if capability != "auth@1" {
            await ensureRestored(sourceID: sourceID)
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

    /// 歌单详情:19 插件实查,详情统一在 catalog@1.getPlaylistDetail
    /// (映匣无歌单;其余 18 个含波点/汽水/网易/QQ 都是这个方法,
    /// 入参歌单对象,返回 {songs:[...]} 或分页 {items:[...]})。
    /// 之前误调 library@1 的同名方法,全部 unsupported。
    func playlistSongs(sourceID: String, playlist: IDMJSON)
        async throws -> [IDMJSON] {
        guard let pid = pluginID(forSource: sourceID),
              let runtime = try? runtime(for: pid) else {
            throw IDMError.message("平台未安装:\(sourceID)")
        }
        guard runtime.hasMethod(sourceID: sourceID,
                                capability: "catalog@1",
                                method: "getPlaylistDetail") else {
            throw IDMError.message(
                "\(sourceName(sourceID))插件不支持打开歌单")
        }
        let raw = try await call(
            sourceID: sourceID, capability: "catalog@1",
            method: "getPlaylistDetail", args: [playlist], timeout: 60)
        if let songs = Self.extractSongs(raw) { return songs }
        throw IDMError.message(
            "\(sourceName(sourceID))歌单返回格式不对,请重试或重新登录")
    }

    static func extractSongs(_ raw: Any?) -> [IDMJSON]? {
        if let arr = raw as? [IDMJSON] { return arr }
        guard let dict = raw as? IDMJSON else { return nil }
        for key in ["songs", "items", "tracks", "list", "data"] {
            if let arr = dict[key] as? [IDMJSON] { return arr }
            if let nested = extractSongs(dict[key]) { return nested }
        }
        return nil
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

// MARK: 宿主统一登录(auth@1)
// 插件源实查:17/19 插件声明 auth@1——扫码型(createQr/checkLogin:
// 波点/网易/酷狗/QQ/汽水/酷我/咪咕/B站/华为/播客)与网页型
// (webLogin:Apple/Spotify/YouTube/YouTube Music/Emby/我的服务器/
// WebDAV,走 ui.openWebSession)。映匣/ASMR 无歌单不需登录。
// 宿主负责:二维码展示与轮询、凭据 Keychain 保存、启动/调用前
// restoreSession、退出。插件只提供协议方法。
enum IDMAuthKind { case qr, web, none }

extension IDMusicHost {
    func sourceName(_ sourceID: String) -> String {
        for m in installed.values {
            if let s = m.sources.first(where: { $0.id == sourceID }) {
                return s.shortName?.text ?? s.name.text
            }
        }
        return sourceID
    }

    /// 按插件实际注册的方法判断,不靠名字猜。
    func authKind(sourceID: String) -> IDMAuthKind {
        guard let pid = pluginID(forSource: sourceID),
              let manifest = installed[pid],
              manifest.sources.first(where: { $0.id == sourceID })?
                .requires.contains("auth@1") == true,
              let runtime = try? runtime(for: pid) else { return .none }
        if runtime.hasMethod(sourceID: sourceID, capability: "auth@1",
                             method: "createQr"),
           runtime.hasMethod(sourceID: sourceID, capability: "auth@1",
                             method: "checkLogin") { return .qr }
        if runtime.hasMethod(sourceID: sourceID, capability: "auth@1",
                             method: "webLogin")
            || runtime.hasMethod(sourceID: sourceID, capability: "auth@1",
                                 method: "login") { return .web }
        return .none
    }

    // 凭据存宿主 Keychain,按平台隔离。
    private func authKeychain(_ sourceID: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "idmusic.host.auth",
         kSecAttrAccount as String: sourceID]
    }
    func savedAuth(sourceID: String) -> IDMJSON? {
        var query = authKeychain(sourceID)
        query[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item)
                == errSecSuccess,
              let data = item as? Data,
              let obj = try? JSONSerialization.jsonObject(with: data),
              let dict = obj as? IDMJSON else { return nil }
        return dict
    }
    private func saveAuth(sourceID: String, credentials: Any,
                          nickname: String?) {
        let payload: IDMJSON = ["credentials": credentials,
                                "nickname": nickname ?? ""]
        guard let data = IDMJSONSafe.data(wrapping: payload) else { return }
        SecItemDelete(authKeychain(sourceID) as CFDictionary)
        var add = authKeychain(sourceID)
        add[kSecValueData as String] = data
        SecItemAdd(add as CFDictionary, nil)
    }
    func loggedInNickname(sourceID: String) -> String? {
        guard let saved = savedAuth(sourceID: sourceID),
              saved["credentials"] != nil else { return nil }
        let name = saved["nickname"] as? String ?? ""
        return name.isEmpty ? "已登录" : name
    }

    /// 调用前把保存的凭据恢复进插件 runtime(每 runtime 一次)。
    func ensureRestored(sourceID: String) async {
        guard !restoredSources.contains(sourceID),
              let saved = savedAuth(sourceID: sourceID),
              let credentials = saved["credentials"],
              let pid = pluginID(forSource: sourceID),
              let runtime = try? runtime(for: pid),
              runtime.hasMethod(sourceID: sourceID, capability: "auth@1",
                                method: "restoreSession") else { return }
        do {
            _ = try await runtime.call(
                sourceID: sourceID, capability: "auth@1",
                method: "restoreSession", args: [credentials], timeout: 30)
            restoredSources.insert(sourceID)
            NSLog("[IDMusicHost] auth restored %@", sourceID)
        } catch {
            NSLog("[IDMusicHost] auth restore failed %@: %@",
                  sourceID, error.localizedDescription)
        }
    }

    // 扫码型:createQr -> {key,url,prompt};checkLogin 轮询。
    func createQr(sourceID: String) async throws -> IDMJSON {
        let raw = try await call(sourceID: sourceID, capability: "auth@1",
                                 method: "createQr", args: [], timeout: 30)
        guard let dict = raw as? IDMJSON,
              dict["key"] is String, dict["url"] is String else {
            throw IDMError.message("二维码生成失败,请重试")
        }
        return dict
    }
    /// 返回 status:waiting/scanned/confirmed/expired。
    func checkLogin(sourceID: String, key: String) async throws -> String {
        let raw = try await call(sourceID: sourceID, capability: "auth@1",
                                 method: "checkLogin", args: [key],
                                 timeout: 30)
        guard let dict = raw as? IDMJSON,
              let status = dict["status"] as? String else {
            throw IDMError.message("登录状态识别失败")
        }
        if status == "confirmed" {
            if let credentials = dict["credentials"] {
                saveAuth(sourceID: sourceID, credentials: credentials,
                         nickname: dict["nickname"] as? String)
            }
            restoredSources.remove(sourceID)
            await ensureRestored(sourceID: sourceID)
        }
        return status
    }
    func cancelQr(sourceID: String, key: String) async {
        _ = try? await call(sourceID: sourceID, capability: "auth@1",
                            method: "cancelQr", args: [key], timeout: 10)
    }

    // 网页型:webLogin/login 内部走 ui.openWebSession 弹登录页。
    func webLogin(sourceID: String) async throws {
        guard let pid = pluginID(forSource: sourceID),
              let runtime = try? runtime(for: pid) else {
            throw IDMError.message("平台未安装:\(sourceID)")
        }
        let method = runtime.hasMethod(sourceID: sourceID,
                                       capability: "auth@1",
                                       method: "webLogin")
            ? "webLogin" : "login"
        let raw = try await call(sourceID: sourceID, capability: "auth@1",
                                 method: method, args: [], timeout: 300)
        if let dict = raw as? IDMJSON, let credentials = dict["credentials"] {
            saveAuth(sourceID: sourceID, credentials: credentials,
                     nickname: dict["nickname"] as? String)
            restoredSources.remove(sourceID)
            await ensureRestored(sourceID: sourceID)
        }
    }

    func logout(sourceID: String) async {
        _ = try? await call(sourceID: sourceID, capability: "auth@1",
                            method: "logout", args: [], timeout: 15)
        SecItemDelete(authKeychain(sourceID) as CFDictionary)
        restoredSources.remove(sourceID)
    }
}
