// IDIconStudio 自有音乐插件宿主(不用 Coda):插件源/安装/能力调用。
// 协议按 meizi 插件源 index.json 与插件格式 1(plugin.json +
// module.exports.activate(coda))实现,插件源内置自动拉取。
import CryptoKit
import Foundation
import JavaScriptCore
import Security

typealias IDMJSON = [String: Any]

/// 音乐宿主日志落盘:直连 ObjC 侧 ceLog(02 模块 ceLogCStr),
/// 进 app-log.txt + 内存环,日志导出可见;旧版只 NSLog,用户导出
/// 日志里歌词成败无从定位。只记平台/计数/阶段,不记歌词正文。
@_silgen_name("ceLogCStr")
private func ceLogCStr(_ level: CChar, _ msg: UnsafePointer<CChar>?)
enum IDMHostLog {
    static func log(_ level: CChar, _ message: String) {
        message.withCString { ceLogCStr(level, $0) }
    }
    static func info(_ message: String) { log(73, message) }   // 'I'
    static func warn(_ message: String) { log(87, message) }   // 'W'
    static func error(_ message: String) { log(69, message) }  // 'E'
}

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
    nonisolated static let builtinSources = [
        "https://raw.githubusercontent.com/meizijiu-18/coda-plugins/main/index.json",
        "https://gh-proxy.org/raw.githubusercontent.com/meizijiu-18/coda-plugins/main/index-ghproxy.json",
    ]
    private(set) var indexes: [String: IDMIndex] = [:]
    private(set) var installed: [String: IDMManifest] = [:]
    private var runtimes: [String: IDMPluginRuntime] = [:]
    private var bootstrapped = false
    private var bootstrapTask: Task<Void, Never>?
    private var lastBootstrapAttempt = Date.distantPast
    private var authKindCache: [String: IDMAuthKind] = [:]
    private var activeQrKeys: [String: String] = [:]
    private var restoringSources: Set<String> = []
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
        if let task = bootstrapTask { await task.value; return }
        // 源全拉失败不永久标记完成:30 秒后可重试(bootstrap 重试)。
        if bootstrapped, !indexes.isEmpty { return }
        if bootstrapped,
           Date().timeIntervalSince(lastBootstrapAttempt) < 30 { return }
        let task = Task { @MainActor in await self.bootstrapNow() }
        bootstrapTask = task
        await task.value
        bootstrapTask = nil
    }
    private func bootstrapNow() async {
        lastBootstrapAttempt = Date()
        bootstrapped = true
        try? FileManager.default.createDirectory(
            at: root.appendingPathComponent("plugins"),
            withIntermediateDirectories: true)
        // 已安装插件:扫目录读 plugin.json,不运行脚本;
        // manifest id 非法/与目录名不符的损坏插件跳过并记日志。
        let dirs = (try? FileManager.default.contentsOfDirectory(
            at: root.appendingPathComponent("plugins"),
            includingPropertiesForKeys: nil)) ?? []
        for dir in dirs {
            let file = dir.appendingPathComponent("plugin.json")
            if let data = try? Data(contentsOf: file),
               let m = try? JSONDecoder().decode(IDMManifest.self, from: data) {
                if Self.isValidPluginID(m.id),
                   dir.lastPathComponent == m.id {
                    installed[m.id] = m
                } else {
                    NSLog("[IDMusicHost] 损坏插件跳过 %@ 目录 %@",
                          m.id, dir.lastPathComponent)
                }
            }
        }
        // 内置插件源自动添加(主源+备用源同 19 插件,列表去重见
        // allEntries);用户自加源持久化后一并恢复。
        var addresses = Self.builtinSources
        for extra in UserDefaults.standard.stringArray(
            forKey: "id.music.customSources.v1") ?? []
        where !addresses.contains(extra) { addresses.append(extra) }
        for address in addresses where indexes[address] == nil {
            _ = try? await addSource(address, persist: false)
        }
        NSLog("[IDMusicHost] bootstrap installed=%d indexes=%d",
              installed.count, indexes.count)
    }
    nonisolated static func isValidPluginID(_ id: String) -> Bool {
        !id.isEmpty && id.count <= 80 && !id.contains("..")
            && id.allSatisfy {
                $0.isLetter || $0.isNumber || "._-".contains($0)
            }
    }
    /// 主备两源去重后的插件条目(19 个不翻倍),同 id 取高版本。
    var allEntries: [IDMIndexEntry] {
        var byID: [String: IDMIndexEntry] = [:]
        for entry in indexes.values.flatMap(\.plugins) {
            if let old = byID[entry.id] {
                if Self.compareVersion(entry.version, old.version) > 0 {
                    byID[entry.id] = entry
                }
            } else { byID[entry.id] = entry }
        }
        return Array(byID.values)
    }
    /// 版本比较:数字段逐段比,非数字段按字符串;返回 -1/0/1。
    nonisolated static func compareVersion(_ a: String, _ b: String) -> Int {
        let pa = a.split(separator: ".").map(String.init)
        let pb = b.split(separator: ".").map(String.init)
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : "0"
            let y = i < pb.count ? pb[i] : "0"
            if let xi = Int(x), let yi = Int(y) {
                if xi != yi { return xi < yi ? -1 : 1 }
            } else if x != y { return x < y ? -1 : 1 }
        }
        return 0
    }

    @discardableResult
    func addSource(_ address: String, persist: Bool = true)
        async throws -> IDMIndex {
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
        if persist, !Self.builtinSources.contains(address) {
            var saved = UserDefaults.standard.stringArray(
                forKey: "id.music.customSources.v1") ?? []
            if !saved.contains(address) {
                saved.append(address)
                UserDefaults.standard.set(
                    saved, forKey: "id.music.customSources.v1")
            }
        }
        return index
    }

    func removeSource(_ address: String) {
        indexes[address] = nil
        var saved = UserDefaults.standard.stringArray(
            forKey: "id.music.customSources.v1") ?? []
        saved.removeAll { $0 == address }
        UserDefaults.standard.set(
            saved, forKey: "id.music.customSources.v1")
    }
    var customSources: [String] {
        UserDefaults.standard.stringArray(
            forKey: "id.music.customSources.v1") ?? []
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
        guard files.count <= 2000,
              files.values.reduce(0, { $0 + $1.count }) <= 64_000_000
        else { throw IDMError.message("插件包过大") }
        guard let manifestData = files["plugin.json"],
              let manifest = try? JSONDecoder().decode(
                IDMManifest.self, from: manifestData),
              manifest.coda == 1 else {
            throw IDMError.message("插件包格式不对")
        }
        // id/main 路径穿越校验:manifest id 必须与条目一致且合法,
        // main 必须是包内相对路径且文件存在。
        guard Self.isValidPluginID(manifest.id) else {
            throw IDMError.message("插件 id 不合法")
        }
        guard manifest.id == entry.id else {
            throw IDMError.message(
                "插件 id 与插件源条目不一致(\(manifest.id) ≠ \(entry.id))")
        }
        guard Self.isSafeRelativePath(manifest.main),
              files[manifest.main] != nil else {
            throw IDMError.message("插件入口文件不合法:\(manifest.main)")
        }
        if let old = installed[manifest.id],
           Self.compareVersion(manifest.version, old.version) < 0 {
            throw IDMError.message(
                "插件版本 \(manifest.version) 低于已装 \(old.version),不降级")
        }
        // 原子安装:先写临时目录全校验,成功才换入,失败保留旧版。
        let dir = pluginDir(manifest.id)
        let tmp = root.appendingPathComponent(
            "plugins/.tmp-\(manifest.id)-\(UUID().uuidString)",
            isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        for (path, bytes) in files {
            guard Self.isSafeRelativePath(path) else {
                throw IDMError.message("插件包含非法路径:\(path)")
            }
            let dest = tmp.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: dest.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try bytes.write(to: dest)
        }
        let backup = root.appendingPathComponent(
            "plugins/.bak-\(manifest.id)", isDirectory: true)
        try? FileManager.default.removeItem(at: backup)
        let hadOld = FileManager.default.fileExists(atPath: dir.path)
        if hadOld {
            try FileManager.default.moveItem(at: dir, to: backup)
        }
        do {
            try FileManager.default.moveItem(at: tmp, to: dir)
        } catch {
            if hadOld {
                try? FileManager.default.moveItem(at: backup, to: dir)
            }
            throw error
        }
        try? FileManager.default.removeItem(at: backup)
        installed[manifest.id] = manifest
        runtimes[manifest.id] = nil
        restoredSources.subtract(manifest.sources.map(\.id))
        for src in manifest.sources { authKindCache[src.id] = nil }
        NSLog("[IDMusicHost] installed %@ %@", manifest.id, manifest.version)
    }
    nonisolated static func isSafeRelativePath(_ path: String) -> Bool {
        guard !path.isEmpty, !path.hasPrefix("/"),
              !path.contains("\\"), !path.contains("\0") else {
            return false
        }
        return path.split(separator: "/").allSatisfy {
            $0 != ".." && $0 != "."
        }
    }
    /// 卸载插件:删目录/runtime/登录凭据/存储/Cookie/secrets。
    func uninstall(pluginID: String) async {
        guard let manifest = installed[pluginID] else { return }
        for src in manifest.sources {
            await logout(sourceID: src.id)
            authKindCache[src.id] = nil
        }
        runtimes[pluginID]?.clearAllData()
        runtimes[pluginID] = nil
        installed[pluginID] = nil
        try? FileManager.default.removeItem(at: pluginDir(pluginID))
        NSLog("[IDMusicHost] uninstalled %@", pluginID)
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
        Array(Set(installed.values.flatMap { $0.sources.map(\.id) }))
            .sorted()
    }
    /// 重复 sourceID(两插件声明同一平台):后装覆盖提示用。
    var duplicateSourceIDs: [String] {
        var seen = Set<String>(), dup = Set<String>()
        for m in installed.values {
            for src in m.sources {
                if !seen.insert(src.id).inserted { dup.insert(src.id) }
            }
        }
        return Array(dup).sorted()
    }
    /// 插件能力降级提示:该平台实际注册了哪些能力。
    func capabilities(sourceID: String) -> [String: Bool] {
        guard let pid = pluginID(forSource: sourceID),
              let runtime = try? runtime(for: pid) else { return [:] }
        return [
            "search": runtime.hasMethod(
                sourceID: sourceID, capability: "search@1",
                method: "searchSongs"),
            "playlists": runtime.hasMethod(
                sourceID: sourceID, capability: "library@1",
                method: "getUserPlaylists"),
            "playlistDetail": runtime.hasMethod(
                sourceID: sourceID, capability: "catalog@1",
                method: "getPlaylistDetail"),
            "lyrics": runtime.hasMethod(
                sourceID: sourceID, capability: "lyrics@1",
                method: "getLyrics"),
            "playback": runtime.hasMethod(
                sourceID: sourceID, capability: "playback.audio@1",
                method: "getAudioSource"),
        ]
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

    /// 错误分类:超时/未登录/不支持/网络/其他,中文提示分开。
    nonisolated static func classify(_ error: Error, sourceName: String) -> String {
        let raw = error.localizedDescription
        let low = raw.lowercased()
        if low.contains("timeout") || raw.contains("超时") {
            return "\(sourceName)搜索超时"
        }
        if low.contains("unsupported") || raw.contains("不支持") {
            return "\(sourceName)不支持搜索"
        }
        if low.contains("unauthorized") || low.contains("not logged")
            || low.contains("login") || raw.contains("未登录")
            || raw.contains("登录") || raw.contains("401")
            || raw.contains("403") {
            return "\(sourceName)未登录或登录已过期"
        }
        if low.contains("network") || low.contains("offline")
            || raw.contains("网络") {
            return "\(sourceName)网络异常"
        }
        return "\(sourceName):\(raw)"
    }
    /// 歌曲字段兼容归一:name/picUrl/dt/ar/al 等别名补齐标准字段。
    nonisolated static func normalizeSong(_ song: IDMJSON, sourceID: String)
        -> IDMJSON {
        var s = song
        if s["source"] == nil { s["source"] = sourceID }
        if s["title"] == nil {
            s["title"] = s["name"] as? String ?? ""
        }
        if s["coverUrl"] == nil {
            s["coverUrl"] = (s["cover"] as? String)
                ?? (s["picUrl"] as? String)
                ?? ((s["album"] as? IDMJSON)?["picUrl"] as? String)
                ?? ((s["al"] as? IDMJSON)?["picUrl"] as? String) ?? ""
        }
        if s["durationMs"] == nil {
            if let dt = (s["dt"] as? NSNumber)?.doubleValue {
                s["durationMs"] = dt
            } else if let d = (s["duration"] as? NSNumber)?.doubleValue {
                s["durationMs"] = d > 3600 ? d : d * 1000
            }
        }
        if s["artists"] == nil, let ar = s["ar"] { s["artists"] = ar }
        if s["album"] == nil, let al = s["al"] { s["album"] = al }
        return s
    }
    nonisolated static func dedupeSongs(_ rows: [IDMJSON]) -> [IDMJSON] {
        var seen = Set<String>()
        return rows.filter { song in
            let key = IDMusicPlayer.songKey(song)
            return seen.insert(key).inserted
        }
    }
    /// 全平台搜索:增量回调(先到先显)、可取消(新搜索取消旧的)、
    /// 单平台失败不拖垮全场且错误分类收集。
    func searchAll(_ keyword: String, limit: Int = 20,
                   offset: Int = 0,
                   onPartial: (([IDMJSON]) -> Void)? = nil)
        async -> [IDMJSON] {
        await searchDetailed(keyword, limit: limit, offset: offset,
                             onPartial: onPartial).rows
    }
    func searchDetailed(_ keyword: String, limit: Int = 20,
                        offset: Int = 0,
                        onPartial: (([IDMJSON]) -> Void)? = nil)
        async -> (rows: [IDMJSON], errors: [String]) {
        await bootstrap()
        let sources = sourceIDs
        var bySource: [String: [IDMJSON]] = [:]
        var errors: [String] = []
        await withTaskGroup(
            of: (String, [IDMJSON], String?).self) { group in
            for sourceID in sources {
                group.addTask { @MainActor in
                    do {
                        let raw = try await self.call(
                            sourceID: sourceID, capability: "search@1",
                            method: "searchSongs",
                            args: [keyword, limit, offset])
                        let items = Self.extractSongs(raw) ?? []
                        return (sourceID, items.map {
                            Self.normalizeSong($0, sourceID: sourceID)
                        }, nil)
                    } catch {
                        return (sourceID, [], Self.classify(
                            error, sourceName: self.sourceName(sourceID)))
                    }
                }
            }
            for await (sourceID, part, error) in group {
                if Task.isCancelled { group.cancelAll(); break }
                bySource[sourceID] = part
                if let error { errors.append(error) }
                if let onPartial {
                    // 按平台固定顺序合并,增量结果不跳位。
                    onPartial(Self.dedupeSongs(
                        sources.flatMap { bySource[$0] ?? [] }))
                }
            }
        }
        return (Self.dedupeSongs(sources.flatMap { bySource[$0] ?? [] }),
                errors)
    }

    func audioSource(song: IDMJSON, quality: String = "exhigh")
        async throws -> IDMJSON {
        guard let sourceID = song["source"] as? String else {
            throw IDMError.message("歌曲缺平台")
        }
        // 音质回退:所选音质取流失败逐档降,都失败才报错。
        var lastError: Error = IDMError.message("取流失败")
        for q in Array(NSOrderedSet(array: [quality, "higher", "standard"])) as! [String] {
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
        guard let sourceID = song["source"] as? String else {
            IDMHostLog.error(
                "music.lyric 失败 stage=no-source 平台缺失 webui.music")
            return nil
        }
        do {
            let raw = try await call(
                sourceID: sourceID, capability: "lyrics@1",
                method: "getLyrics", args: [song], timeout: 30)
            let norm = Self.normalizeLyrics(raw)
            if let norm {
                let lrc = norm["lrc"] as? String ?? ""
                let trans = norm["tlyric"] as? String ?? ""
                IDMHostLog.info(
                    "music.lyric 成功 source=\(sourceID) "
                    + "lrcBytes=\(lrc.utf8.count) "
                    + "tlyricBytes=\(trans.utf8.count) "
                    + "instrumental=\((norm["instrumental"] as? Bool) == true ? 1 : 0) "
                    + "webui.music")
            } else {
                IDMHostLog.warn(
                    "music.lyric 空结果 source=\(sourceID) "
                    + "shape=\(String(describing: type(of: raw as Any))) "
                    + "webui.music")
            }
            return norm
        } catch {
            IDMHostLog.error(
                "music.lyric 失败 source=\(sourceID) "
                + "err=\(error.localizedDescription) webui.music")
            return nil
        }
    }
    /// 插件歌词返回形状不一:纯字符串/{lrc}/{data:{...}}/
    /// {lines:[{time,text}]}/逐字字段 yrc/qrc/krc,统一成 lrc+tlyric。
    nonisolated static func normalizeLyrics(_ raw: Any?) -> IDMJSON? {
        if let str = raw as? String {
            return str.isEmpty ? nil : ["lrc": str]
        }
        if let arr = raw as? [IDMJSON] {
            let lrc = linesToLRC(arr)
            return lrc.isEmpty ? nil : ["lrc": lrc]
        }
        guard let dict = raw as? IDMJSON else { return nil }
        for key in ["data", "result", "lyrics", "lyricInfo"] {
            if let nested = normalizeLyrics(dict[key]) { return nested }
        }
        var out: IDMJSON = [:]
        // Coda 协议形状 {main:{format,text},lrc?,translation?}:
        // 波点只有 main(lrcx),QQ main(qrc)+lrc 兜底,网易 lrc+main(yrc)。
        // 旧版漏 main,波点/QQ 无兜底时必空。优先明文 lrc,其次 main。
        if (dict["instrumental"] as? Bool) == true {
            return ["instrumental": true]
        }
        for key in ["lrc", "lyric", "text", "content", "words",
                    "yrc", "qrc", "krc", "lrcx"] {
            if let v = dict[key] as? String, !v.isEmpty {
                out["lrc"] = v; break
            }
        }
        if out["lrc"] == nil,
           let main = dict["main"] as? IDMJSON,
           let text = main["text"] as? String, !text.isEmpty {
            out["lrc"] = Self.unwrapLyricXML(text)
        }
        for key in ["tlyric", "translation", "lyricTranslation",
                    "trans", "translated"] {
            if let v = dict[key] as? String, !v.isEmpty {
                out["tlyric"] = v; break
            }
        }
        if out["lrc"] == nil {
            for key in ["lines", "list", "items"] {
                if let arr = dict[key] as? [IDMJSON] {
                    let lrc = linesToLRC(arr)
                    if !lrc.isEmpty { out["lrc"] = lrc; break }
                }
            }
        }
        return out.isEmpty ? nil : out
    }
    /// QRC 有时是 XML 包裹 <Lyric_1 LyricContent="..."/>,抽正文。
    nonisolated static func unwrapLyricXML(_ text: String) -> String {
        guard text.contains("LyricContent=") else { return text }
        for quote in ["\"", "'"] {
            let marker = "LyricContent=" + quote
            if let start = text.range(of: marker)?.upperBound,
               let end = text.range(of: quote,
                                    range: start..<text.endIndex)?.lowerBound {
                return String(text[start..<end])
                    .replacingOccurrences(of: "&#10;", with: "\n")
                    .replacingOccurrences(of: "&quot;", with: "\"")
                    .replacingOccurrences(of: "&amp;", with: "&")
            }
        }
        return text
    }
    nonisolated static func linesToLRC(_ arr: [IDMJSON]) -> String {
        arr.compactMap { row -> String? in
            let text = (row["text"] as? String)
                ?? (row["lyric"] as? String)
                ?? (row["content"] as? String) ?? ""
            var t = (row["time"] as? NSNumber)?.doubleValue
                ?? (row["start"] as? NSNumber)?.doubleValue
                ?? (row["timestamp"] as? NSNumber)?.doubleValue ?? 0
            if let ms = (row["startMs"] as? NSNumber)?.doubleValue
                ?? (row["timeMs"] as? NSNumber)?.doubleValue {
                t = ms / 1000
            } else if t > 36000 { t /= 1000 }
            let m = Int(t) / 60, sec = t - Double(m * 60)
            return String(format: "[%02d:%05.2f]%@", m, sec, text)
        }.joined(separator: "\n")
    }

    func userPlaylists(sourceID: String) async throws -> [IDMJSON] {
        let raw: Any?
        do {
            raw = try await call(
                sourceID: sourceID, capability: "library@1",
                method: "getUserPlaylists", args: [])
        } catch {
            throw IDMError.message(Self.classify(
                error, sourceName: sourceName(sourceID)))
        }
        if let arr = Self.extractPlaylists(raw) { return arr }
        throw IDMError.message(
            "\(sourceName(sourceID))歌单返回格式不对,请重试或重新登录")
    }
    nonisolated static func extractPlaylists(_ raw: Any?) -> [IDMJSON]? {
        if let arr = raw as? [IDMJSON] { return arr }
        guard let dict = raw as? IDMJSON else { return nil }
        for key in ["items", "playlists", "list", "data", "result"] {
            if let arr = dict[key] as? [IDMJSON] { return arr }
            if let nested = extractPlaylists(dict[key]) { return nested }
        }
        return nil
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
        var all: [IDMJSON] = []
        var seen = Set<String>()
        // 分页:带 offset 续拉,插件忽略参数返回同页时去重即停。
        for page in 0..<10 {
            let args: [Any] = page == 0
                ? [playlist] : [playlist, all.count, 100]
            let raw = try await call(
                sourceID: sourceID, capability: "catalog@1",
                method: "getPlaylistDetail", args: args, timeout: 60)
            guard let songs = Self.extractSongs(raw) else {
                if page == 0 {
                    throw IDMError.message(
                        "\(sourceName(sourceID))歌单返回格式不对,请重试或重新登录")
                }
                break
            }
            var added = 0
            for song in songs {
                let norm = Self.normalizeSong(song, sourceID: sourceID)
                if seen.insert(IDMusicPlayer.songKey(norm)).inserted {
                    all.append(norm); added += 1
                }
            }
            let total = ((raw as? IDMJSON)?["total"] as? NSNumber)?
                .intValue ?? 0
            if added == 0 || songs.count < 20
                || (total > 0 && all.count >= total) { break }
        }
        return all
    }

    nonisolated static func extractSongs(_ raw: Any?) -> [IDMJSON]? {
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
        allEntries.filter { hasUpdate($0) }
    }
    func hasUpdate(_ entry: IDMIndexEntry) -> Bool {
        guard let m = installed[entry.id] else { return false }
        return Self.compareVersion(entry.version, m.version) > 0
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
        if let cached = authKindCache[sourceID] { return cached }
        let kind = computeAuthKind(sourceID: sourceID)
        authKindCache[sourceID] = kind
        return kind
    }
    private func computeAuthKind(sourceID: String) -> IDMAuthKind {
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
    @discardableResult
    private func saveAuth(sourceID: String, credentials: Any,
                          nickname: String?) -> Bool {
        let payload: IDMJSON = ["credentials": credentials,
                                "nickname": nickname ?? ""]
        guard let data = IDMJSONSafe.data(wrapping: payload) else {
            return false
        }
        SecItemDelete(authKeychain(sourceID) as CFDictionary)
        var add = authKeychain(sourceID)
        add[kSecValueData as String] = data
        let status = SecItemAdd(add as CFDictionary, nil)
        if status != errSecSuccess {
            NSLog("[IDMusicHost] Keychain 保存失败 %@ %d",
                  sourceID, Int(status))
        }
        return status == errSecSuccess
    }
    func loggedInNickname(sourceID: String) -> String? {
        guard let saved = savedAuth(sourceID: sourceID),
              saved["credentials"] != nil else { return nil }
        let name = saved["nickname"] as? String ?? ""
        return name.isEmpty ? "已登录" : name
    }

    /// 调用前把保存的凭据恢复进插件 runtime(每 runtime 一次)。
    func ensureRestored(sourceID: String) async {
        // 并发调用只 restore 一次,其余等它完成。
        while restoringSources.contains(sourceID) {
            try? await Task.sleep(nanoseconds: 100_000_000)
            if Task.isCancelled { return }
        }
        guard !restoredSources.contains(sourceID),
              let saved = savedAuth(sourceID: sourceID),
              let credentials = saved["credentials"],
              let pid = pluginID(forSource: sourceID),
              let runtime = try? runtime(for: pid),
              runtime.hasMethod(sourceID: sourceID, capability: "auth@1",
                                method: "restoreSession") else { return }
        restoringSources.insert(sourceID)
        defer { restoringSources.remove(sourceID) }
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
              let key = dict["key"] as? String, !key.isEmpty,
              let url = dict["url"] as? String, !url.isEmpty else {
            throw IDMError.message("二维码生成失败,请重试")
        }
        activeQrKeys[sourceID] = key
        return dict
    }
    /// 返回 status:waiting/scanned/confirmed/expired。
    func checkLogin(sourceID: String, key: String) async throws -> String {
        let raw = try await call(sourceID: sourceID, capability: "auth@1",
                                 method: "checkLogin", args: [key],
                                 timeout: 30)
        guard let dict = raw as? IDMJSON,
              let rawStatus = dict["status"] as? String else {
            throw IDMError.message("登录状态识别失败,请重试")
        }
        let status = rawStatus.lowercased()
        if status == "confirmed" {
            // 强验证:confirmed 却没凭据=假成功,不报登录成功。
            guard let credentials = dict["credentials"],
                  !(credentials is NSNull) else {
                throw IDMError.message("登录未完成(未拿到凭据),请重新扫码")
            }
            guard saveAuth(sourceID: sourceID,
                           credentials: credentials,
                           nickname: dict["nickname"] as? String) else {
                throw IDMError.message("登录凭据保存失败,请重试")
            }
            activeQrKeys[sourceID] = nil
            restoredSources.remove(sourceID)
            await ensureRestored(sourceID: sourceID)
        } else if status == "expired" || status == "cancelled"
                    || status == "canceled" {
            activeQrKeys[sourceID] = nil
        }
        return status
    }
    func cancelQr(sourceID: String, key: String) async {
        // 只取消当前活跃二维码:登录成功/刷新后的旧 key 不误发 cancel。
        guard activeQrKeys[sourceID] == key else { return }
        activeQrKeys[sourceID] = nil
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
        if let dict = raw as? IDMJSON {
            if let status = (dict["status"] as? String)?.lowercased(),
               ["cancelled", "canceled", "error", "failed"]
                .contains(status) {
                throw IDMError.message("登录未完成,请重试")
            }
            if let credentials = dict["credentials"],
               !(credentials is NSNull) {
                guard saveAuth(sourceID: sourceID,
                               credentials: credentials,
                               nickname: dict["nickname"] as? String)
                else {
                    throw IDMError.message("登录凭据保存失败,请重试")
                }
                restoredSources.remove(sourceID)
                await ensureRestored(sourceID: sourceID)
                return
            }
        }
        // 无凭据回传:插件可能已把会话存进自身 storage/cookie。
        // 强验证:能拉到个人歌单才认登录成功,否则提示重试,
        // 不报假成功。
        if runtime.hasMethod(sourceID: sourceID, capability: "library@1",
                             method: "getUserPlaylists") {
            do {
                _ = try await userPlaylists(sourceID: sourceID)
                saveAuth(sourceID: sourceID,
                         credentials: ["webSession": true],
                         nickname: nil)
                return
            } catch {
                throw IDMError.message(
                    "登录未完成或已过期,请重新登录")
            }
        }
        throw IDMError.message("登录未完成(未拿到凭据),请重试")
    }

    func logout(sourceID: String) async {
        _ = try? await call(sourceID: sourceID, capability: "auth@1",
                            method: "logout", args: [], timeout: 15)
        SecItemDelete(authKeychain(sourceID) as CFDictionary)
        restoredSources.remove(sourceID)
        activeQrKeys[sourceID] = nil
        // Cookie/storage/secrets 一并清,不留半登录态。
        if let pid = pluginID(forSource: sourceID),
           let runtime = runtimes[pid] {
            runtime.clearAllData()
        }
    }
}
