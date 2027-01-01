// IDSignBridge.swift — build433 软件源原生抓取 / 证书导入 / IPA 签名安装 / 自定义头像
//
// 网页桥契约(38-webui-shell 分发,回调 JSON 经 __onNativeSource/__onNativeCert/
// __onNativeSign/__onNativeAvatar 回网页):
//   sourceFetch{url,reqId}        NSURLSession 直连抓取,绕开 WKWebView CORS
//   certImport{kind}              p12 / mobileprovision 系统文件选择+校验+落盘
//   certInfo / certDelete{kind?}  证书状态查询 / 删除(kind 缺省/both/all
//                                 =p12+provision+Keychain 密码全删;
//                                 p12/provision 只删单个)
//   downloadList/downloadCancel   进行中下载(软件源抓取/签名安装下载)
//                                 列表+取消,经 38 合并回 __onNativeDownloads
//   signInstall{url,name,bundleId,version}
//                                 下载 IPA -> 解包 -> Zsign 签名 -> 重打包 ->
//                                 本地 HTTP 服务 + plistserver 中转清单 -> itms-services 安装
//   avatarPick/avatarGet/avatarClear  相册选图方形裁剪,存 Documents/avatar.jpg
//
// 签名引擎:Zsign-Package(https://github.com/khcrysalis/Zsign-Package,branch package)
//   Copyright (c) khcrysalis and contributors. MIT License.
//   Permission is hereby granted, free of charge, to any person obtaining a copy
//   of this software and associated documentation files (the "Software"), to deal
//   in the Software without restriction, including without limitation the rights
//   to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//   copies of the Software, subject to the following conditions: the above
//   copyright notice and this permission notice shall be included in all copies
//   or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS",
//   WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED.
//   (其上游 zsign 核心为 zhlynn/zsign,随包许可证以该仓库 LICENSE 为准。)
//
// 安全口径:p12 密码只存 Keychain(WhenUnlockedThisDeviceOnly),不落盘明文、
// 不进日志、不回网页;证书文件 NSFileProtectionComplete。

import CommonCrypto
import Foundation
import UIKit
import UniformTypeIdentifiers
import Security
import Network
import zlib
#if canImport(ZsignSwift)
import ZsignSwift
#elseif canImport(Zsign)
import Zsign
#endif

@objc(IDSignBridge)
public final class IDSignBridge: NSObject {
    fileprivate nonisolated(unsafe) static var certPickerDelegate: IDCertPickerDelegate?
    fileprivate nonisolated(unsafe) static var avatarPickerDelegate: IDAvatarPickerDelegate?
    fileprivate nonisolated(unsafe) static var signBusy = false
    // 进行中下载注册表:sourceFetch/signInstall 的 URLSessionTask 在此登记,
    // 供 downloadList/downloadCancel 枚举与取消(38 合并附件/后台下载)。
    fileprivate nonisolated(unsafe) static var dlTasks: [String: URLSessionTask] = [:]
    fileprivate nonisolated(unsafe) static var dlKinds: [String: String] = [:]
    fileprivate nonisolated(unsafe) static var dlNames: [String: String] = [:]
    fileprivate static let dlLock = NSLock()
    fileprivate nonisolated(unsafe) static var installServer: IDLocalInstallServer?

    // MARK: - 通用

    private static func emit(_ completion: @escaping (NSString) -> Void,
                             _ dict: [String: Any]) {
        let data = (try? JSONSerialization.data(withJSONObject: dict)) ?? Data("{}".utf8)
        let json = String(decoding: data, as: UTF8.self) as NSString
        DispatchQueue.main.async { completion(json) }
    }

    fileprivate static func dlRegister(task: URLSessionTask, kind: String,
                                       name: String) -> String {
        let id = kind + "-" + String(UUID().uuidString.prefix(8)).lowercased()
        dlLock.lock()
        dlTasks[id] = task
        dlKinds[id] = kind
        dlNames[id] = name
        dlLock.unlock()
        return id
    }

    fileprivate static func dlUnregister(_ id: String) {
        guard !id.isEmpty else { return }
        dlLock.lock()
        dlTasks.removeValue(forKey: id)
        dlKinds.removeValue(forKey: id)
        dlNames.removeValue(forKey: id)
        dlLock.unlock()
    }

    /// 进行中下载列表 JSON 数组字符串,条目与 38 原生侧同构:
    /// {id:"swift:<id>",source:"swift",kind:"source"|"sign",name,
    ///  got,total,percent,state:"downloading"};total/percent 未知=-1。
    /// name 只给主机名/应用名,不回带 token 的完整链接。
    @objc(downloadsJSONWithCompletion:) public static func downloadsJSON(
            completion: @escaping (NSString) -> Void) {
        dlLock.lock()
        var items: [[String: Any]] = []
        var stale: [String] = []
        for (id, task) in dlTasks {
            guard task.state == .running || task.state == .suspended else {
                stale.append(id)
                continue
            }
            let got = task.countOfBytesReceived
            let total = task.countOfBytesExpectedToReceive
            items.append([
                "id": "swift:" + id,
                "source": "swift",
                "kind": dlKinds[id] ?? "swift",
                "name": dlNames[id] ?? "下载中",
                "got": got,
                "total": total > 0 ? total : -1,
                "percent": total > 0 ? Int(got * 100 / total) : -1,
                "state": "downloading",
            ])
        }
        for id in stale {
            dlTasks.removeValue(forKey: id)
            dlKinds.removeValue(forKey: id)
            dlNames.removeValue(forKey: id)
        }
        dlLock.unlock()
        let data = (try? JSONSerialization.data(withJSONObject: items))
            ?? Data("[]".utf8)
        let json = String(decoding: data, as: UTF8.self) as NSString
        DispatchQueue.main.async { completion(json) }
    }

    /// 取消进行中下载(id 不带 swift: 前缀)。取消后原任务 completion
    /// 以 -999 错误收尾(sourceFetch 回 ok:false,signInstall 回
    /// stage:error),不假报成功。
    @objc(downloadCancelWithId:completion:) public static func downloadCancel(
            id: NSString, completion: @escaping (NSString) -> Void) {
        let key = id as String
        dlLock.lock()
        let task = dlTasks.removeValue(forKey: key)
        dlKinds.removeValue(forKey: key)
        dlNames.removeValue(forKey: key)
        dlLock.unlock()
        task?.cancel()
        emit(completion, ["ok": task != nil, "id": "swift:" + key,
                          "error": task != nil ? "" : "这个下载已不在进行中"])
    }

    private static var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private static var certsURL: URL { documentsURL.appendingPathComponent("certs", isDirectory: true) }
    private static var p12URL: URL { certsURL.appendingPathComponent("cert.p12") }
    private static var provisionURL: URL { certsURL.appendingPathComponent("cert.mobileprovision") }
    private static var signingURL: URL { documentsURL.appendingPathComponent("signing", isDirectory: true) }
    private static var avatarURL: URL { documentsURL.appendingPathComponent("avatar.jpg") }

    @discardableResult
    private static func ensureDir(_ url: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
            return true
        } catch { return false }
    }

    private static func writeProtected(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: [.atomic, .completeFileProtection])
    }

    @MainActor
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        var vc = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
        while let presented = vc?.presentedViewController { vc = presented }
        return vc
    }

    // MARK: - sourceFetch:软件源原生抓取(无 CORS)

    @objc(sourceFetchWithUrl:reqId:completion:) public static func sourceFetch(url urlString: NSString,
                                         reqId: NSObject?,
                                         completion: @escaping (NSString) -> Void) {
        let reqIdValue: Any
        if let number = reqId as? NSNumber {
            reqIdValue = number
        } else if let string = reqId as? NSString {
            reqIdValue = string
        } else {
            reqIdValue = ""
        }
        guard let url = URL(string: urlString as String),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            emit(completion, ["reqId": reqIdValue, "ok": false, "status": 0,
                              "body": "", "error": "链接不对，要 http/https 地址",
                              "finalUrl": urlString as String])
            return
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 60)
        request.httpMethod = "GET"
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) "
                         + "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 "
                         + "Mobile/15E148 Safari/604.1",
                         forHTTPHeaderField: "User-Agent")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 90
        let session = URLSession(configuration: config)
        var dlId = ""
        let task = session.dataTask(with: request) { data, response, error in
            dlUnregister(dlId)
            session.finishTasksAndInvalidate()
            let http = response as? HTTPURLResponse
            let status = http?.statusCode ?? 0
            let finalUrl = response?.url?.absoluteString ?? (urlString as String)
            if let error {
                let cancelled = (error as NSError).code == NSURLErrorCancelled
                emit(completion, ["reqId": reqIdValue, "ok": false, "status": status,
                                  "body": "",
                                  "error": cancelled ? "已取消"
                                      : error.localizedDescription,
                                  "finalUrl": finalUrl])
                return
            }
            var bodyData = data ?? Data()
            let cap = 32 * 1024 * 1024
            if bodyData.count > cap { bodyData = bodyData.prefix(cap) }
            // UTF-8 有损解码:非法字节替换为 U+FFFD,不因个别字节整源失败
            let body = String(decoding: bodyData, as: UTF8.self)
            emit(completion, ["reqId": reqIdValue,
                              "ok": status >= 200 && status < 400,
                              "status": status, "body": body,
                              "error": status >= 200 && status < 400
                                  ? "" : "HTTP \(status)",
                              "finalUrl": finalUrl])
        }
        dlId = dlRegister(task: task, kind: "source",
                          name: url.host ?? "软件源抓取")
        task.resume()
    }

    // MARK: - Keychain(p12 密码唯一存放处)

    private static let keychainService = "com.bsngss.JW1.certs"
    private static let keychainAccount = "p12-password"

    private static func keychainSavePassword(_ password: String) -> Bool {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
        ]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData as String] = Data(password.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    private static func keychainLoadPassword() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    private static func keychainDeletePassword() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
        ]
        SecItemDelete(query as CFDictionary)
    }

    // MARK: - 证书解析

    fileprivate struct ProvisionInfo {
        var name = ""
        var teamId = ""
        var expiry = ""
        var bundleId = ""
    }

    private static func iso8601(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: date)
    }

    /// mobileprovision 是 CMS 签名包裹的 plist:截取内嵌 XML plist 段解析。
    private static func parseProvision(_ data: Data) -> ProvisionInfo? {
        guard let text = String(data: data, encoding: .isoLatin1),
              let start = text.range(of: "<?xml"),
              let end = text.range(of: "</plist>") else { return nil }
        let xml = String(text[start.lowerBound..<end.upperBound])
        guard let xmlData = xml.data(using: .isoLatin1),
              let obj = try? PropertyListSerialization.propertyList(
                  from: xmlData, options: [], format: nil),
              let dict = obj as? [String: Any] else { return nil }
        var info = ProvisionInfo()
        info.name = dict["Name"] as? String ?? ""
        if let teams = dict["TeamIdentifier"] as? [String], let first = teams.first {
            info.teamId = first
        } else if let team = dict["TeamIdentifier"] as? String {
            info.teamId = team
        }
        if let expiry = dict["ExpirationDate"] as? Date {
            info.expiry = iso8601(expiry)
        }
        if let ent = dict["Entitlements"] as? [String: Any] {
            if info.teamId.isEmpty,
               let team = ent["com.apple.developer.team-identifier"] as? String {
                info.teamId = team
            }
            if let appId = ent["application-identifier"] as? String {
                // 形如 TEAMID.com.example.app,剥掉团队前缀剩 Bundle ID(可含通配 *)
                if !info.teamId.isEmpty, appId.hasPrefix(info.teamId + ".") {
                    info.bundleId = String(appId.dropFirst(info.teamId.count + 1))
                } else if let dot = appId.firstIndex(of: ".") {
                    info.bundleId = String(appId[appId.index(after: dot)...])
                } else {
                    info.bundleId = appId
                }
            }
        }
        return info
    }

    fileprivate struct P12Info {
        var name = ""
        var expiry = ""
    }

    fileprivate struct P12Result {
        var info: P12Info?
        var usedPassword = ""
        var status: OSStatus = errSecSuccess
        var message = ""
        /// 系统导入不了但 App 内解析成功时,重包后的兼容 p12。
        /// 导入落盘与签名都用它,不把旧式加密原文件留给 Zsign。
        var normalizedData: Data?
    }

    /// 校验 p12 + 密码。先试 SecPKCS12Import;系统拒绝时再走 App 内
    /// PKCS#12 解析(旧式 RC2/3DES/RC4、PBES2/AES 等),解出证书与私钥后
    /// 重包成 PBES2/AES-256 + SHA-256 MAC 的兼容 p12 落盘,不让用户去
    /// 电脑上转换。依次试原样/去首尾空白/空密码,哪个成功就用哪个落
    /// 钥匙串,签名时传同一个密码。日志只记状态码/算法 OID,不记密码。
    private static func validateP12Full(_ data: Data, password: String) -> P12Result {
        var result = P12Result()
        // 文件类型嗅探:选错文件直接明说,别让用户怀疑密码
        if let head = String(data: data.prefix(64), encoding: .utf8) {
            if head.contains("-----BEGIN") {
                result.status = errSecDecode
                result.message = "这是 PEM 文本证书，不是 .p12。需要把证书和私钥打包成 .p12 再导入。"
                NSLog("[cert] p12 import rejected: PEM text")
                return result
            }
            if head.contains("<?xml") || head.contains("<plist") {
                result.status = errSecDecode
                result.message = "这看起来是描述文件（.mobileprovision），不是 .p12 证书，别选错了。"
                NSLog("[cert] p12 import rejected: provision-like")
                return result
            }
        }
        var candidates: [String] = []
        for cand in [password,
                     password.trimmingCharacters(in: .whitespacesAndNewlines),
                     ""] where !candidates.contains(cand) {
            candidates.append(cand)
        }
        var lastStatus: OSStatus = errSecAuthFailed
        for (idx, cand) in candidates.enumerated() {
            let options: [String: Any] = [kSecImportExportPassphrase as String: cand]
            var items: CFArray?
            let status = SecPKCS12Import(data as CFData, options as CFDictionary, &items)
            NSLog("[cert] p12 import attempt=%d status=%d", idx, Int(status))
            lastStatus = status
            guard status == errSecSuccess else { continue }
            guard let array = items as? [[String: Any]],
                  let first = array.first,
                  let identityRef = first[kSecImportItemIdentity as String],
                  CFGetTypeID(identityRef as AnyObject) == SecIdentityGetTypeID() else {
                result.status = errSecDecode
                result.message = "文件能打开，但里面没有私钥（只有证书），签不了名。换带私钥的 .p12。"
                return result
            }
            let identity = unsafeBitCast(identityRef as AnyObject, to: SecIdentity.self)
            var info = P12Info()
            var certRef: SecCertificate?
            if SecIdentityCopyCertificate(identity, &certRef) == errSecSuccess,
               let cert = certRef,
               let summary = SecCertificateCopySubjectSummary(cert) {
                info.name = (summary as NSString) as String
            }
            // SecCertificateCopyValues/kSecOID* 是 macOS-only,iOS 无此 API;
            // p12 到期日留空,界面到期日以描述文件 ExpirationDate 为准。
            result.info = info
            result.usedPassword = cand
            result.status = errSecSuccess
            return result
        }
        // 系统导入拒绝不等于密码错:旧式 RC2/3DES 与部分 PBES2 容器都会
        // 被 SecPKCS12Import 笼统拒绝。App 内自己解析/解密/重包兼容。
        var unsupportedOID = ""
        var sawInvalid = false
        for cand in candidates {
            do {
                let parsed = try IDP12Compat.parse(data, password: cand)
                guard parsed.bags.contains(where: { $0.kind == .certificate }) else {
                    result.status = errSecDecode
                    result.message = "文件能打开，但里面没有证书，签不了名。换带证书和私钥的 .p12。"
                    return result
                }
                guard parsed.bags.contains(where: { $0.kind == .privateKey }) else {
                    result.status = errSecDecode
                    result.message = "文件能打开，但里面没有私钥（只有证书），签不了名。换带私钥的 .p12。"
                    return result
                }
                let normalized = parsed.needsNormalization
                    ? try IDP12Compat.normalize(parsed, password: cand) : data
                var info = P12Info()
                if let certData = parsed.bags.first(where: { $0.kind == .certificate })?.value,
                   let cert = SecCertificateCreateWithData(nil, certData as CFData),
                   let summary = SecCertificateCopySubjectSummary(cert) {
                    info.name = (summary as NSString) as String
                }
                NSLog("[cert] p12 compat parsed algorithms=%@ normalized=%d",
                      parsed.algorithms.joined(separator: ","),
                      parsed.needsNormalization ? 1 : 0)
                result.info = info
                result.usedPassword = cand
                result.status = errSecSuccess
                result.normalizedData = normalized
                return result
            } catch IDP12Compat.Failure.unsupported(let oid) {
                unsupportedOID = oid
                break
            } catch IDP12Compat.Failure.invalid {
                sawInvalid = true
                break
            } catch {
                // 密码不对(MAC/填充/明文结构校验不过):换下一个候选密码
                continue
            }
        }
        result.status = lastStatus
        if !unsupportedOID.isEmpty {
            result.message = "这个 .p12 用了暂不支持的加密算法（\(unsupportedOID)），换个证书文件再试。"
        } else if sawInvalid || lastStatus == errSecDecode {
            result.message = "这不是有效的 .p12 文件（可能选错成 .cer，或文件损坏/下载不完整），重新下载再导入。"
        } else {
            result.message = "密码不对，确认密码后重新导入。"
        }
        return result
    }

    private static func validateP12(_ data: Data, password: String) -> P12Info? {
        validateP12Full(data, password: password).info
    }

    private static func deviceIDFV() -> String {
        let read = { UIDevice.current.identifierForVendor?.uuidString ?? "" }
        return Thread.isMainThread ? read() : DispatchQueue.main.sync(execute: read)
    }

    private static func certStateDict(ok: Bool, kind: String, error: String) -> [String: Any] {
        let fm = FileManager.default
        let hasP12 = fm.fileExists(atPath: p12URL.path)
        let hasProvision = fm.fileExists(atPath: provisionURL.path)
        var p12Name = "", p12Expiry = ""
        if hasP12, let data = try? Data(contentsOf: p12URL),
           let password = keychainLoadPassword(),
           let info = validateP12(data, password: password) {
            p12Name = info.name
            p12Expiry = info.expiry
        }
        var prov = ProvisionInfo()
        if hasProvision, let data = try? Data(contentsOf: provisionURL),
           let parsed = parseProvision(data) {
            prov = parsed
        }
        return [
            "ok": ok,
            "kind": kind,
            "name": !prov.name.isEmpty ? prov.name : p12Name,
            "p12Name": p12Name,
            "provName": prov.name,
            "expiry": !prov.expiry.isEmpty ? prov.expiry : p12Expiry,
            "p12Expiry": p12Expiry,
            "provExpiry": prov.expiry,
            "teamId": prov.teamId,
            "bundleId": prov.bundleId,
            "error": error,
            "hasP12": hasP12,
            "hasProvision": hasProvision,
            // IDFV 不是 UDID:iOS App 内读不到真 UDID,界面必须明说,别冒充。
            "idfv": deviceIDFV(),
        ]
    }

    @objc(certInfoWithCompletion:) public static func certInfo(completion: @escaping (NSString) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            emit(completion, certStateDict(ok: true, kind: "both", error: ""))
        }
    }

    @objc(certDeleteWithKind:completion:) public static func certDelete(kind: NSString,
                                        completion: @escaping (NSString) -> Void) {
        // 网页 certDelete 不带 kind:缺省/both/all = 全删(p12+
        // provision+Keychain 密码);mobileprovision/prov 是别名。
        let raw = (kind as String).lowercased()
        let k: String
        switch raw {
        case "", "both", "all": k = "both"
        case "mobileprovision", "prov", "provision": k = "provision"
        case "p12": k = "p12"
        default: k = raw
        }
        DispatchQueue.global(qos: .userInitiated).async {
            var error = ""
            if k == "p12" || k == "both" {
                try? FileManager.default.removeItem(at: p12URL)
                keychainDeletePassword()
            }
            if k == "provision" || k == "both" {
                try? FileManager.default.removeItem(at: provisionURL)
            }
            if k != "p12" && k != "provision" && k != "both" {
                error = "kind 不对，要 p12、provision 或 both（缺省 both）"
            }
            // 回最新 certStateDict(hasP12/hasProvision 已刷新),
            // 网页 __onNativeCert 据此刷新,不用再发 certInfo。
            emit(completion, certStateDict(ok: error.isEmpty, kind: k, error: error))
        }
    }
}

// MARK: - PKCS#12 App 内兼容解析(旧式 RC2/3DES/RC4 + PBES2)
//
// SecPKCS12Import 对旧式加密(RC2/3DES)与部分现代容器一律笼统拒绝,
// 旧逻辑只能让用户去电脑上转换。这里自己做 DER 解析、MAC 校验、
// PBE/PBES2 解密,解出证书与私钥后重包成 PBES2/AES-256 + SHA-256 MAC
// 的兼容 p12,导入落盘与 Zsign 签名都用重包文件。密码不进日志。

private enum IDP12Compat {
    enum Failure: Error {
        case invalid
        case wrongPassword
        case unsupported(String)
    }

    struct Bag {
        enum Kind { case certificate, privateKey, raw }
        var kind: Kind
        /// certificate: 证书 DER;privateKey: PrivateKeyInfo DER;raw: 整包 DER
        var value: Data
        /// 原 SafeBag 属性(localKeyId/friendlyName)DER,原样保留保证配对
        var attributes: Data
    }

    struct Parsed {
        var bags: [Bag] = []
        var algorithms: [String] = []
        var needsNormalization = false
    }

    // MARK: ASN.1 DER

    struct Node {
        var tagClass: UInt8
        var constructed: Bool
        var tag: Int
        var start: Int
        var contentStart: Int
        var contentEnd: Int
        var end: Int
    }

    struct DER {
        let bytes: [UInt8]

        func parse(at offset: Int, limit: Int) throws -> Node {
            guard offset >= 0, offset + 2 <= limit, limit <= bytes.count else {
                throw Failure.invalid
            }
            var p = offset
            let first = bytes[p]; p += 1
            var tag = Int(first & 0x1f)
            if tag == 0x1f {
                tag = 0
                var count = 0
                while true {
                    guard p < limit, count < 5 else { throw Failure.invalid }
                    let b = bytes[p]; p += 1; count += 1
                    tag = (tag << 7) | Int(b & 0x7f)
                    if b & 0x80 == 0 { break }
                }
            }
            guard p < limit else { throw Failure.invalid }
            let lengthByte = bytes[p]; p += 1
            var length = 0
            if lengthByte & 0x80 != 0 {
                let count = Int(lengthByte & 0x7f)
                guard count > 0, count <= 4, p + count <= limit else {
                    throw Failure.invalid
                }
                for _ in 0..<count {
                    length = (length << 8) | Int(bytes[p]); p += 1
                }
            } else {
                length = Int(lengthByte)
            }
            guard length >= 0, p + length <= limit else { throw Failure.invalid }
            return Node(tagClass: first & 0xc0,
                        constructed: first & 0x20 != 0,
                        tag: tag, start: offset, contentStart: p,
                        contentEnd: p + length, end: p + length)
        }

        func root(_ data: Data) throws -> Node {
            let node = try parse(at: 0, limit: bytes.count)
            guard node.end == bytes.count, data.count == bytes.count else {
                throw Failure.invalid
            }
            return node
        }

        func children(_ node: Node) throws -> [Node] {
            var out: [Node] = []
            var p = node.contentStart
            while p < node.contentEnd {
                let child = try parse(at: p, limit: node.contentEnd)
                out.append(child)
                p = child.end
            }
            guard p == node.contentEnd else { throw Failure.invalid }
            return out
        }

        func content(_ node: Node) -> Data {
            Data(bytes[node.contentStart..<node.contentEnd])
        }

        func full(_ node: Node) -> Data {
            Data(bytes[node.start..<node.end])
        }

        func oid(_ node: Node) throws -> [Int] {
            guard node.tagClass == 0, node.tag == 6,
                  node.contentEnd > node.contentStart else { throw Failure.invalid }
            let body = [UInt8](content(node))
            var arcs = [Int(body[0]) / 40, Int(body[0]) % 40]
            var value = 0
            var pending = false
            for b in body.dropFirst() {
                value = (value << 7) | Int(b & 0x7f)
                pending = true
                if b & 0x80 == 0 {
                    arcs.append(value); value = 0; pending = false
                }
            }
            guard !pending else { throw Failure.invalid }
            return arcs
        }

        func integer(_ node: Node) throws -> Int {
            guard node.tagClass == 0, node.tag == 2,
                  node.contentEnd > node.contentStart,
                  node.contentEnd - node.contentStart <= 5 else {
                throw Failure.invalid
            }
            var value = 0
            for b in bytes[node.contentStart..<node.contentEnd] {
                value = (value << 8) | Int(b)
            }
            return value
        }

        func expectSequence(_ node: Node) throws -> [Node] {
            guard node.tagClass == 0, node.tag == 16, node.constructed else {
                throw Failure.invalid
            }
            return try children(node)
        }

        /// [0] EXPLICIT 包裹的唯一子节点
        func explicitChild(_ node: Node) throws -> Node {
            guard node.tagClass == 0x80, node.tag == 0, node.constructed else {
                throw Failure.invalid
            }
            let kids = try children(node)
            guard kids.count == 1 else { throw Failure.invalid }
            return kids[0]
        }

        /// OCTET STRING 内容;构造式分段时拼回
        func octetContent(_ node: Node) throws -> Data {
            guard node.tagClass == 0, node.tag == 4 else { throw Failure.invalid }
            if !node.constructed { return content(node) }
            var out = Data()
            for child in try children(node) {
                out.append(try octetContent(child))
            }
            return out
        }
    }

    static func oidString(_ arcs: [Int]) -> String {
        arcs.map(String.init).joined(separator: ".")
    }

    // MARK: 摘要 / HMAC / KDF

    enum Digest {
        case md5, sha1, sha224, sha256, sha384, sha512
        var length: Int {
            switch self {
            case .md5: return 16
            case .sha1: return 20
            case .sha224: return 28
            case .sha256: return 32
            case .sha384: return 48
            case .sha512: return 64
            }
        }
        var blockSize: Int {
            switch self {
            case .sha384, .sha512: return 128
            default: return 64
            }
        }
        var hmacAlgorithm: CCHmacAlgorithm {
            switch self {
            case .md5: return CCHmacAlgorithm(kCCHmacAlgMD5)
            case .sha1: return CCHmacAlgorithm(kCCHmacAlgSHA1)
            case .sha224: return CCHmacAlgorithm(kCCHmacAlgSHA224)
            case .sha256: return CCHmacAlgorithm(kCCHmacAlgSHA256)
            case .sha384: return CCHmacAlgorithm(kCCHmacAlgSHA384)
            case .sha512: return CCHmacAlgorithm(kCCHmacAlgSHA512)
            }
        }
        static func fromOID(_ arcs: [Int]) -> Digest? {
            switch arcs {
            case [1, 2, 840, 113549, 2, 5]: return .md5
            case [1, 3, 14, 3, 2, 26]: return .sha1
            case [2, 16, 840, 1, 101, 3, 4, 2, 4]: return .sha224
            case [2, 16, 840, 1, 101, 3, 4, 2, 1]: return .sha256
            case [2, 16, 840, 1, 101, 3, 4, 2, 2]: return .sha384
            case [2, 16, 840, 1, 101, 3, 4, 2, 3]: return .sha512
            default: return nil
            }
        }
        static func fromPRFOID(_ arcs: [Int]) -> Digest? {
            switch arcs {
            case [1, 2, 840, 113549, 2, 6]: return .md5
            case [1, 2, 840, 113549, 2, 7]: return .sha1
            case [1, 2, 840, 113549, 2, 8]: return .sha224
            case [1, 2, 840, 113549, 2, 9]: return .sha256
            case [1, 2, 840, 113549, 2, 10]: return .sha384
            case [1, 2, 840, 113549, 2, 11]: return .sha512
            default: return nil
            }
        }
    }

    static func hash(_ digest: Digest, _ data: Data) -> Data {
        var out = [UInt8](repeating: 0, count: digest.length)
        data.withUnsafeBytes { input in
            out.withUnsafeMutableBufferPointer { output in
                let ptr = input.baseAddress
                let len = CC_LONG(data.count)
                switch digest {
                case .md5: _ = CC_MD5(ptr, len, output.baseAddress)
                case .sha1: _ = CC_SHA1(ptr, len, output.baseAddress)
                case .sha224: _ = CC_SHA224(ptr, len, output.baseAddress)
                case .sha256: _ = CC_SHA256(ptr, len, output.baseAddress)
                case .sha384: _ = CC_SHA384(ptr, len, output.baseAddress)
                case .sha512: _ = CC_SHA512(ptr, len, output.baseAddress)
                }
            }
        }
        return Data(out)
    }

    static func hmac(_ digest: Digest, key: Data, data: Data) -> Data {
        var out = [UInt8](repeating: 0, count: digest.length)
        key.withUnsafeBytes { keyBytes in
            data.withUnsafeBytes { dataBytes in
                out.withUnsafeMutableBufferPointer { output in
                    CCHmac(digest.hmacAlgorithm,
                           keyBytes.baseAddress, key.count,
                           dataBytes.baseAddress, data.count,
                           output.baseAddress)
                }
            }
        }
        return Data(out)
    }

    /// PKCS#12 口令编码:BMPString(UTF-16BE)+ 双零结尾;空口令即双零
    static func bmpPassword(_ password: String) -> Data {
        var out = Data()
        for unit in password.utf16 {
            out.append(UInt8(unit >> 8))
            out.append(UInt8(unit & 0xff))
        }
        out.append(contentsOf: [0, 0])
        return out
    }

    /// RFC 7292 附录 B 的 PKCS#12 KDF(id:1=密钥 2=IV 3=MAC)
    static func pkcs12KDF(password: Data, salt: Data, iterations: Int,
                          keyLength: Int, id: UInt8, digest: Digest) -> Data {
        let v = digest.blockSize
        let d = Data(repeating: id, count: v)
        func repeated(_ data: Data) -> Data {
            guard !data.isEmpty else { return Data() }
            let total = ((data.count + v - 1) / v) * v
            var out = Data()
            while out.count < total { out.append(data) }
            return out.prefix(total)
        }
        var material = repeated(salt) + repeated(password)
        var out = Data()
        while out.count < keyLength {
            var block = hash(digest, d + material)
            for _ in 1..<max(1, iterations) {
                block = hash(digest, block)
            }
            out.append(block)
            if out.count >= keyLength { break }
            var b = Data()
            while b.count < v { b.append(block) }
            b = b.prefix(v)
            var next = Data()
            var offset = 0
            while offset < material.count {
                let chunk = [UInt8](material[offset..<offset + v])
                var carry = 1
                var sum = [UInt8](repeating: 0, count: v)
                var i = v - 1
                while i >= 0 {
                    let total = Int(chunk[i]) + Int(b[i]) + carry
                    sum[i] = UInt8(total & 0xff)
                    carry = total >> 8
                    i -= 1
                }
                next.append(contentsOf: sum)
                offset += v
            }
            material = next
        }
        return out.prefix(keyLength)
    }

    static func pbkdf2(password: Data, salt: Data, iterations: Int,
                       keyLength: Int, digest: Digest) -> Data {
        var out = Data()
        var index: UInt32 = 1
        while out.count < keyLength {
            var block = salt
            block.append(UInt8((index >> 24) & 0xff))
            block.append(UInt8((index >> 16) & 0xff))
            block.append(UInt8((index >> 8) & 0xff))
            block.append(UInt8(index & 0xff))
            var u = hmac(digest, key: password, data: block)
            var t = [UInt8](u)
            for _ in 1..<max(1, iterations) {
                u = hmac(digest, key: password, data: u)
                for i in t.indices { t[i] ^= u[i] }
            }
            out.append(contentsOf: t)
            index += 1
        }
        return out.prefix(keyLength)
    }

    static func crypt(algorithm: CCAlgorithm, encrypt: Bool, key: Data,
                      iv: Data?, data: Data, padding: Bool) throws -> Data {
        guard !data.isEmpty, !key.isEmpty else { throw Failure.wrongPassword }
        let capacity = data.count + 64
        var output = Data(count: capacity)
        var moved = 0
        let options = CCOptions(padding ? kCCOptionPKCS7Padding : 0)
        let status = output.withUnsafeMutableBytes { outBytes in
            key.withUnsafeBytes { keyBytes in
                data.withUnsafeBytes { dataBytes in
                    if let iv, !iv.isEmpty {
                        return iv.withUnsafeBytes { ivBytes in
                            CCCrypt(CCOperation(encrypt ? kCCEncrypt : kCCDecrypt),
                                    algorithm, options,
                                    keyBytes.baseAddress, key.count,
                                    ivBytes.baseAddress,
                                    dataBytes.baseAddress, data.count,
                                    outBytes.baseAddress, capacity, &moved)
                        }
                    }
                    return CCCrypt(CCOperation(encrypt ? kCCEncrypt : kCCDecrypt),
                                   algorithm, options,
                                   keyBytes.baseAddress, key.count, nil,
                                   dataBytes.baseAddress, data.count,
                                   outBytes.baseAddress, capacity, &moved)
                }
            }
        }
        guard status == kCCSuccess, moved >= 0, moved <= capacity else {
            throw Failure.wrongPassword
        }
        return output.prefix(moved)
    }

    // MARK: 算法解密

    /// 返回(明文, 是否已是重包目标格式 PBES2/AES-256/SHA-256)
    static func decrypt(der: DER, algorithmNode: Node, encrypted: Data,
                        password: String) throws -> (Data, Bool) {
        let parts = try der.expectSequence(algorithmNode)
        guard let first = parts.first else { throw Failure.invalid }
        let arcs = try der.oid(first)
        let params = parts.count > 1 ? parts[1] : nil

        // PKCS#12 旧式 PBE(SHA1 + RC4/3DES/RC2)
        let legacy: [String: (CCAlgorithm, Int, Int, Bool)] = [
            "1.2.840.113549.1.12.1.1": (CCAlgorithm(kCCAlgorithmRC4), 16, 0, false),
            "1.2.840.113549.1.12.1.2": (CCAlgorithm(kCCAlgorithmRC4), 5, 0, false),
            "1.2.840.113549.1.12.1.3": (CCAlgorithm(kCCAlgorithm3DES), 24, 8, true),
            "1.2.840.113549.1.12.1.4": (CCAlgorithm(kCCAlgorithm3DES), 16, 8, true),
            "1.2.840.113549.1.12.1.5": (CCAlgorithm(kCCAlgorithmRC2), 16, 8, true),
            "1.2.840.113549.1.12.1.6": (CCAlgorithm(kCCAlgorithmRC2), 5, 8, true),
        ]
        if let spec = legacy[oidString(arcs)] {
            guard let params else { throw Failure.invalid }
            let p = try der.expectSequence(params)
            guard p.count == 2 else { throw Failure.invalid }
            let salt = try der.octetContent(p[0])
            let iterations = try der.integer(p[1])
            guard iterations > 0, iterations <= 2_000_000 else {
                throw Failure.invalid
            }
            let bmp = bmpPassword(password)
            var key = pkcs12KDF(password: bmp, salt: salt, iterations: iterations,
                                keyLength: spec.1, id: 1, digest: .sha1)
            // 2-Key TripleDES:K1K2 展开成 K1K2K1,CommonCrypto 只收 24 字节
            if spec.0 == CCAlgorithm(kCCAlgorithm3DES), key.count == 16 {
                key.append(key.prefix(8))
            }
            let iv = spec.2 > 0
                ? pkcs12KDF(password: bmp, salt: salt, iterations: iterations,
                            keyLength: spec.2, id: 2, digest: .sha1) : nil
            let plain = try crypt(algorithm: spec.0, encrypt: false, key: key,
                                  iv: iv, data: encrypted, padding: spec.3)
            return (plain, false)
        }

        // PKCS#5 v1.5 PBE(MD5/SHA1 + DES/RC2-64,PBKDF1)
        let pkcs5: [String: (Digest, CCAlgorithm)] = [
            "1.2.840.113549.1.5.3": (.md5, CCAlgorithm(kCCAlgorithmDES)),
            "1.2.840.113549.1.5.6": (.md5, CCAlgorithm(kCCAlgorithmRC2)),
            "1.2.840.113549.1.5.10": (.sha1, CCAlgorithm(kCCAlgorithmDES)),
            "1.2.840.113549.1.5.11": (.sha1, CCAlgorithm(kCCAlgorithmRC2)),
        ]
        if let spec = pkcs5[oidString(arcs)] {
            let digest = spec.0
            guard let params else { throw Failure.invalid }
            let p = try der.expectSequence(params)
            guard p.count == 2 else { throw Failure.invalid }
            let salt = try der.octetContent(p[0])
            let iterations = try der.integer(p[1])
            guard iterations > 0, iterations <= 2_000_000 else {
                throw Failure.invalid
            }
            var derived = hash(digest, Data(password.utf8) + salt)
            for _ in 1..<iterations { derived = hash(digest, derived) }
            guard derived.count >= 16 else { throw Failure.invalid }
            let plain = try crypt(algorithm: spec.1,
                                  encrypt: false, key: derived.prefix(8),
                                  iv: derived.dropFirst(8).prefix(8),
                                  data: encrypted, padding: true)
            return (plain, false)
        }

        // PBES2(PBKDF2 + AES/DES/3DES/RC2-CBC)
        if arcs == [1, 2, 840, 113549, 1, 5, 13] {
            guard let params else { throw Failure.invalid }
            let p = try der.expectSequence(params)
            guard p.count == 2 else { throw Failure.invalid }
            let kdfParts = try der.expectSequence(p[0])
            guard kdfParts.count == 2,
                  try der.oid(kdfParts[0]) == [1, 2, 840, 113549, 1, 5, 12]
            else { throw Failure.unsupported(oidString(arcs)) }
            let kp = try der.expectSequence(kdfParts[1])
            guard kp.count >= 2 else { throw Failure.invalid }
            let salt = try der.octetContent(kp[0])
            let iterations = try der.integer(kp[1])
            guard iterations > 0, iterations <= 2_000_000 else {
                throw Failure.invalid
            }
            var index = 2
            var keyLength: Int?
            if index < kp.count, kp[index].tagClass == 0, kp[index].tag == 2 {
                keyLength = try der.integer(kp[index]); index += 1
            }
            var prf = Digest.sha1
            if index < kp.count {
                let prfParts = try der.expectSequence(kp[index])
                guard let prfFirst = prfParts.first,
                      let parsed = Digest.fromPRFOID(try der.oid(prfFirst))
                else { throw Failure.unsupported(oidString(arcs)) }
                prf = parsed
            }
            let encParts = try der.expectSequence(p[1])
            guard encParts.count == 2 else { throw Failure.invalid }
            let encOID = try der.oid(encParts[0])
            let cipher: (CCAlgorithm, Int)
            var iv: Data
            switch oidString(encOID) {
            case "2.16.840.1.101.3.4.1.2":
                cipher = (CCAlgorithm(kCCAlgorithmAES), 16)
                iv = try der.octetContent(encParts[1])
            case "2.16.840.1.101.3.4.1.22":
                cipher = (CCAlgorithm(kCCAlgorithmAES), 24)
                iv = try der.octetContent(encParts[1])
            case "2.16.840.1.101.3.4.1.42":
                cipher = (CCAlgorithm(kCCAlgorithmAES), 32)
                iv = try der.octetContent(encParts[1])
            case "1.2.840.113549.3.7":
                cipher = (CCAlgorithm(kCCAlgorithm3DES), 24)
                iv = try der.octetContent(encParts[1])
            case "1.3.14.3.2.7":
                cipher = (CCAlgorithm(kCCAlgorithmDES), 8)
                iv = try der.octetContent(encParts[1])
            case "1.2.840.113549.3.2":
                // RC2-CBC 参数:SEQUENCE { version INTEGER OPTIONAL, iv OCTET }
                let rp = try der.expectSequence(encParts[1])
                guard let last = rp.last else { throw Failure.invalid }
                iv = try der.octetContent(last)
                cipher = (CCAlgorithm(kCCAlgorithmRC2), keyLength ?? 16)
            default:
                throw Failure.unsupported(oidString(encOID))
            }
            let derivedLength = keyLength ?? cipher.1
            guard derivedLength > 0, derivedLength <= 64 else {
                throw Failure.invalid
            }
            var key = pbkdf2(password: Data(password.utf8), salt: salt,
                             iterations: iterations, keyLength: derivedLength,
                             digest: prf)
            if cipher.0 == CCAlgorithm(kCCAlgorithm3DES), key.count == 16 {
                key.append(key.prefix(8))
            }
            let plain = try crypt(algorithm: cipher.0, encrypt: false, key: key,
                                  iv: iv, data: encrypted, padding: true)
            let canonical = encOID == [2, 16, 840, 1, 101, 3, 4, 1, 42]
                && prf == .sha256
            return (plain, canonical)
        }

        throw Failure.unsupported(oidString(arcs))
    }

    // MARK: 容器解析

    static func parse(_ data: Data, password: String) throws -> Parsed {
        let der = DER(bytes: [UInt8](data))
        let root = try der.root(data)
        let top = try der.expectSequence(root)
        guard top.count == 2 || top.count == 3 else { throw Failure.invalid }
        _ = try der.integer(top[0])

        let authParts = try der.expectSequence(top[1])
        guard authParts.count == 2,
              try der.oid(authParts[0]) == [1, 2, 840, 113549, 1, 7, 1]
        else { throw Failure.invalid }
        let authOctet = try der.explicitChild(authParts[1])
        let authSafe = try der.octetContent(authOctet)

        var parsed = Parsed()
        if top.count == 3 {
            let macParts = try der.expectSequence(top[2])
            guard macParts.count == 2 || macParts.count == 3 else {
                throw Failure.invalid
            }
            let digestParts = try der.expectSequence(macParts[0])
            guard digestParts.count == 2,
                  let algFirst = try der.expectSequence(digestParts[0]).first,
                  let digest = Digest.fromOID(try der.oid(algFirst))
            else { throw Failure.unsupported("mac") }
            let expected = try der.octetContent(digestParts[1])
            let salt = try der.octetContent(macParts[1])
            let iterations = macParts.count == 3 ? try der.integer(macParts[2]) : 1
            guard iterations > 0, iterations <= 2_000_000,
                  expected.count == digest.length else { throw Failure.invalid }
            let macKey = pkcs12KDF(password: bmpPassword(password), salt: salt,
                                   iterations: iterations,
                                   keyLength: expected.count, id: 3,
                                   digest: digest)
            let actual = hmac(digest, key: macKey, data: authSafe)
            var diff: UInt8 = 0
            for i in expected.indices { diff |= expected[i] ^ actual[i] }
            guard diff == 0 else { throw Failure.wrongPassword }
            if digest != .sha256 { parsed.needsNormalization = true }
        } else {
            parsed.needsNormalization = true
        }

        let authDER = DER(bytes: [UInt8](authSafe))
        let authRoot: Node
        do {
            authRoot = try authDER.root(authSafe)
        } catch { throw Failure.wrongPassword }
        let contentInfos: [Node]
        do {
            contentInfos = try authDER.expectSequence(authRoot)
        } catch { throw Failure.wrongPassword }

        for info in contentInfos {
            let parts: [Node]
            do { parts = try authDER.expectSequence(info) }
            catch { throw Failure.wrongPassword }
            guard parts.count == 2 else { throw Failure.wrongPassword }
            let typeOID = try authDER.oid(parts[0])
            let content = try authDER.explicitChild(parts[1])
            switch oidString(typeOID) {
            case "1.2.840.113549.1.7.1": // data:明文 SafeContents
                let safe = try authDER.octetContent(content)
                try parseSafeContents(safe, password: password,
                                      depth: 0, into: &parsed)
                parsed.needsNormalization = true
            case "1.2.840.113549.1.7.6": // encryptedData
                let encryptedParts = try authDER.expectSequence(content)
                guard encryptedParts.count == 2 else { throw Failure.invalid }
                let eci = try authDER.expectSequence(encryptedParts[1])
                guard eci.count == 3,
                      try authDER.oid(eci[0]) == [1, 2, 840, 113549, 1, 7, 1]
                else { throw Failure.invalid }
                let algOID = try authDER.oid(
                    try authDER.expectSequence(eci[1]).first ?? eci[1])
                parsed.algorithms.append(oidString(algOID))
                guard eci[2].tagClass == 0x80, eci[2].tag == 0 else {
                    throw Failure.invalid
                }
                var ciphertext = authDER.content(eci[2])
                if eci[2].constructed {
                    ciphertext = Data()
                    for child in try authDER.children(eci[2]) {
                        ciphertext.append(try authDER.octetContent(child))
                    }
                }
                let (plain, canonical) = try decrypt(
                    der: authDER, algorithmNode: eci[1],
                    encrypted: ciphertext, password: password)
                if !canonical { parsed.needsNormalization = true }
                try parseSafeContents(plain, password: password,
                                      depth: 0, into: &parsed)
            default:
                throw Failure.unsupported(oidString(typeOID))
            }
        }
        return parsed
    }

    static func parseSafeContents(_ data: Data, password: String,
                                  depth: Int, into parsed: inout Parsed) throws {
        guard depth <= 4 else { throw Failure.invalid }
        let der = DER(bytes: [UInt8](data))
        let root: Node
        let bags: [Node]
        do {
            root = try der.root(data)
            bags = try der.expectSequence(root)
        } catch { throw Failure.wrongPassword }
        for bag in bags {
            let parts: [Node]
            do { parts = try der.expectSequence(bag) }
            catch { throw Failure.wrongPassword }
            guard parts.count == 2 || parts.count == 3 else {
                throw Failure.wrongPassword
            }
            let bagOID = try der.oid(parts[0])
            let value = try der.explicitChild(parts[1])
            let attributes = parts.count == 3 ? der.full(parts[2]) : Data()
            switch oidString(bagOID) {
            case "1.2.840.113549.1.12.10.1.1": // keyBag
                try validatePrivateKeyInfo(der: der, node: value)
                parsed.bags.append(Bag(kind: .privateKey,
                                       value: der.full(value),
                                       attributes: attributes))
            case "1.2.840.113549.1.12.10.1.2": // pkcs8ShroudedKeyBag
                let shrouded = try der.expectSequence(value)
                guard shrouded.count == 2 else { throw Failure.wrongPassword }
                let algOID = try der.oid(
                    try der.expectSequence(shrouded[0]).first ?? shrouded[0])
                parsed.algorithms.append(oidString(algOID))
                let encrypted = try der.octetContent(shrouded[1])
                let (plain, canonical) = try decrypt(
                    der: der, algorithmNode: shrouded[0],
                    encrypted: encrypted, password: password)
                if !canonical { parsed.needsNormalization = true }
                let keyDER = DER(bytes: [UInt8](plain))
                let keyRoot: Node
                do { keyRoot = try keyDER.root(plain) }
                catch { throw Failure.wrongPassword }
                try validatePrivateKeyInfo(der: keyDER, node: keyRoot)
                parsed.bags.append(Bag(kind: .privateKey, value: plain,
                                       attributes: attributes))
            case "1.2.840.113549.1.12.10.1.3": // certBag
                let certParts = try der.expectSequence(value)
                guard certParts.count == 2 else { throw Failure.wrongPassword }
                let certType = try der.oid(certParts[0])
                guard certType == [1, 2, 840, 113549, 1, 9, 22, 1] else {
                    throw Failure.unsupported(oidString(certType))
                }
                let certOctet = try der.explicitChild(certParts[1])
                let cert = try der.octetContent(certOctet)
                let certDER = DER(bytes: [UInt8](cert))
                do {
                    let certRoot = try certDER.root(cert)
                    _ = try certDER.expectSequence(certRoot)
                } catch { throw Failure.wrongPassword }
                parsed.bags.append(Bag(kind: .certificate, value: cert,
                                       attributes: attributes))
            case "1.2.840.113549.1.12.10.1.6": // safeContentsBag
                try parseSafeContents(der.full(value), password: password,
                                      depth: depth + 1, into: &parsed)
            default:
                parsed.bags.append(Bag(kind: .raw, value: der.full(bag),
                                       attributes: Data()))
                parsed.needsNormalization = true
            }
        }
    }

    static func validatePrivateKeyInfo(der: DER, node: Node) throws {
        let parts: [Node]
        do { parts = try der.expectSequence(node) }
        catch { throw Failure.wrongPassword }
        guard parts.count >= 3 else { throw Failure.wrongPassword }
        _ = try der.integer(parts[0])
        _ = try der.expectSequence(parts[1])
        _ = try der.octetContent(parts[2])
    }

    // MARK: DER 编码 / 重包

    static func derLength(_ count: Int) -> Data {
        if count < 128 { return Data([UInt8(count)]) }
        var bytes: [UInt8] = []
        var value = count
        while value > 0 {
            bytes.insert(UInt8(value & 0xff), at: 0)
            value >>= 8
        }
        return Data([UInt8(0x80 | bytes.count)] + bytes)
    }

    static func tlv(_ tag: UInt8, _ content: Data) -> Data {
        Data([tag]) + derLength(content.count) + content
    }

    static func sequence(_ parts: [Data]) -> Data {
        tlv(0x30, parts.reduce(Data(), +))
    }

    static func octetString(_ data: Data) -> Data { tlv(0x04, data) }

    static func integerDER(_ value: Int) -> Data {
        var bytes: [UInt8] = []
        var remaining = value
        repeat {
            bytes.insert(UInt8(remaining & 0xff), at: 0)
            remaining >>= 8
        } while remaining > 0
        if bytes[0] & 0x80 != 0 { bytes.insert(0, at: 0) }
        return tlv(0x02, Data(bytes))
    }

    static func oidDER(_ arcs: [Int]) -> Data {
        var body = Data([UInt8(arcs[0] * 40 + arcs[1])])
        for arc in arcs.dropFirst(2) {
            var stack: [UInt8] = [UInt8(arc & 0x7f)]
            var value = arc >> 7
            while value > 0 {
                stack.append(UInt8(0x80 | (value & 0x7f)))
                value >>= 7
            }
            body.append(contentsOf: stack.reversed())
        }
        return tlv(0x06, body)
    }

    static func randomBytes(_ count: Int) throws -> Data {
        var data = Data(count: count)
        let status = data.withUnsafeMutableBytes { bytes in
            SecRandomCopyBytes(kSecRandomDefault, count, bytes.baseAddress!)
        }
        guard status == errSecSuccess else { throw Failure.invalid }
        return data
    }

    /// 重包为 PBES2/PBKDF2-HMAC-SHA256/AES-256-CBC + SHA-256 MAC。
    /// 证书与私钥同放一个加密 SafeContents,属性原样保留;重包后立即
    /// 用同一解析器回读校验,证书/私钥字节一致才算成功。
    static func normalize(_ parsed: Parsed, password: String) throws -> Data {
        var bagDERs: [Data] = []
        for bag in parsed.bags {
            switch bag.kind {
            case .privateKey:
                bagDERs.append(sequence([
                    oidDER([1, 2, 840, 113549, 1, 12, 10, 1, 1]),
                    tlv(0xa0, bag.value),
                    bag.attributes,
                ]))
            case .certificate:
                bagDERs.append(sequence([
                    oidDER([1, 2, 840, 113549, 1, 12, 10, 1, 3]),
                    tlv(0xa0, sequence([
                        oidDER([1, 2, 840, 113549, 1, 9, 22, 1]),
                        tlv(0xa0, octetString(bag.value)),
                    ])),
                    bag.attributes,
                ]))
            case .raw:
                bagDERs.append(bag.value)
            }
        }
        let safeContents = sequence(bagDERs)
        let salt = try randomBytes(16)
        let iv = try randomBytes(16)
        let iterations = 10000
        let key = pbkdf2(password: Data(password.utf8), salt: salt,
                         iterations: iterations, keyLength: 32, digest: .sha256)
        let encrypted = try crypt(algorithm: CCAlgorithm(kCCAlgorithmAES),
                                  encrypt: true, key: key, iv: iv,
                                  data: safeContents, padding: true)
        let algorithm = sequence([
            oidDER([1, 2, 840, 113549, 1, 5, 13]),
            sequence([
                sequence([
                    oidDER([1, 2, 840, 113549, 1, 5, 12]),
                    sequence([
                        octetString(salt),
                        integerDER(iterations),
                        integerDER(32),
                        sequence([oidDER([1, 2, 840, 113549, 2, 9]),
                                  tlv(0x05, Data())]),
                    ]),
                ]),
                sequence([
                    oidDER([2, 16, 840, 1, 101, 3, 4, 1, 42]),
                    octetString(iv),
                ]),
            ]),
        ])
        let encryptedContentInfo = sequence([
            oidDER([1, 2, 840, 113549, 1, 7, 1]),
            algorithm,
            tlv(0x80, encrypted),
        ])
        let contentInfo = sequence([
            oidDER([1, 2, 840, 113549, 1, 7, 6]),
            tlv(0xa0, sequence([integerDER(0), encryptedContentInfo])),
        ])
        let authSafe = sequence([contentInfo])
        let authContentInfo = sequence([
            oidDER([1, 2, 840, 113549, 1, 7, 1]),
            tlv(0xa0, octetString(authSafe)),
        ])
        let macSalt = try randomBytes(16)
        let macKey = pkcs12KDF(password: bmpPassword(password), salt: macSalt,
                               iterations: iterations, keyLength: 32, id: 3,
                               digest: .sha256)
        let mac = hmac(.sha256, key: macKey, data: authSafe)
        let macData = sequence([
            sequence([
                sequence([oidDER([2, 16, 840, 1, 101, 3, 4, 2, 1]),
                          tlv(0x05, Data())]),
                octetString(mac),
            ]),
            octetString(macSalt),
            integerDER(iterations),
        ])
        let pfx = sequence([integerDER(3), authContentInfo, macData])

        let reparsed = try parse(pfx, password: password)
        let before = parsed.bags.map { "\($0.kind):\($0.value.count)" }
        let after = reparsed.bags.map { "\($0.kind):\($0.value.count)" }
        guard before == after,
              zip(parsed.bags, reparsed.bags).allSatisfy({ $0.value == $1.value })
        else { throw Failure.invalid }
        return pfx
    }
}


// MARK: - 证书导入(系统文件选择)

fileprivate final class IDCertPickerDelegate: NSObject, UIDocumentPickerDelegate {
    var kind = ""
    var completion: ((NSString) -> Void)?
    var onFinish: (() -> Void)?

    func documentPicker(_ controller: UIDocumentPickerViewController,
                        didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first, let completion else { finish(); return }
        let kind = self.kind
        let scoped = url.startAccessingSecurityScopedResource()
        let data = try? Data(contentsOf: url)
        if scoped { url.stopAccessingSecurityScopedResource() }
        guard let data, !data.isEmpty else {
            IDSignBridge.emitCert(completion, ok: false, kind: kind,
                                  error: "文件读不出来，换个文件再试")
            finish()
            return
        }
        if kind == "provision" {
            guard IDSignBridge.parseProvisionPublic(data) != nil else {
                IDSignBridge.emitCert(completion, ok: false, kind: kind,
                                      error: "这不是有效的描述文件（.mobileprovision）")
                finish()
                return
            }
            IDSignBridge.storeProvision(data, completion: completion)
            finish()
        } else {
            // p12:先弹密码框校验,通过才落盘+存 Keychain,取消/错密码不覆盖旧证书
            Task { @MainActor in
            IDSignBridge.promptP12Password { password in
                guard let password else {
                    IDSignBridge.emitCert(completion, ok: false, kind: kind,
                                          error: "已取消")
                    self.finish()
                    return
                }
                DispatchQueue.global(qos: .userInitiated).async {
                    let checked = IDSignBridge.validateP12FullPublic(data, password: password)
                    guard checked.info != nil else {
                        IDSignBridge.emitCert(completion, ok: false, kind: kind,
                                              error: checked.message)
                        self.finish()
                        return
                    }
                    // 存真正校验通过的那个密码(可能已去首尾空白/为空),
                    // 签名时 Zsign 拿到的与校验一致。旧式加密已在 App 内
                    // 重包兼容格式,落盘重包后的文件,不留原文件给签名引擎。
                    IDSignBridge.storeP12(checked.normalizedData ?? data,
                                          password: checked.usedPassword,
                                          completion: completion)
                    self.finish()
                }
            }
            }
        }
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        if let completion {
            IDSignBridge.emitCert(completion, ok: false, kind: kind, error: "已取消")
        }
        finish()
    }

    private func finish() {
        let cb = onFinish
        onFinish = nil
        completion = nil
        DispatchQueue.main.async { cb?() }
    }
}

extension IDSignBridge {

    fileprivate static func emitCert(_ completion: @escaping (NSString) -> Void,
                                     ok: Bool, kind: String, error: String) {
        emit(completion, certStateDict(ok: ok, kind: kind, error: error))
    }
    fileprivate static func parseProvisionPublic(_ data: Data) -> ProvisionInfo? {
        parseProvision(data)
    }
    fileprivate static func validateP12FullPublic(_ data: Data, password: String) -> P12Result {
        validateP12Full(data, password: password)
    }

    fileprivate static func storeProvision(_ data: Data,
                                           completion: @escaping (NSString) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            _ = ensureDir(certsURL)
            do {
                try writeProtected(data, to: provisionURL)
                emitCert(completion, ok: true, kind: "provision", error: "")
            } catch {
                emitCert(completion, ok: false, kind: "provision",
                         error: "保存描述文件失败：\(error.localizedDescription)")
            }
        }
    }

    fileprivate static func storeP12(_ data: Data, password: String,
                                     completion: @escaping (NSString) -> Void) {
        _ = ensureDir(certsURL)
        do {
            try writeProtected(data, to: p12URL)
        } catch {
            emitCert(completion, ok: false, kind: "p12",
                     error: "保存证书失败：\(error.localizedDescription)")
            return
        }
        guard keychainSavePassword(password) else {
            try? FileManager.default.removeItem(at: p12URL)
            emitCert(completion, ok: false, kind: "p12",
                     error: "密码存钥匙串失败，证书未保存")
            return
        }
        emitCert(completion, ok: true, kind: "p12", error: "")
    }

    @MainActor
    fileprivate static func promptP12Password(_ done: @escaping (String?) -> Void) {
        guard let top = topViewController() else { done(nil); return }
        let alert = UIAlertController(
            title: "证书密码",
            message: "输入这个 .p12 证书的密码（没有密码就留空）。密码只存在本机钥匙串。",
            preferredStyle: .alert)
        alert.addTextField { field in
            field.placeholder = "p12 密码（可留空）"
            field.isSecureTextEntry = true
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in done(nil) })
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
            done(alert.textFields?.first?.text ?? "")
        })
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            top.present(alert, animated: true)
        }
    }

    @objc(certImportWithKind:completion:) public static func certImport(kind: NSString,
                                        completion: @escaping (NSString) -> Void) {
        let k = kind as String
        guard k == "p12" || k == "provision" else {
            emitCert(completion, ok: false, kind: k,
                     error: "kind 不对，要 p12 或 provision")
            return
        }
        Task { @MainActor in
            guard certPickerDelegate == nil, let top = topViewController() else {
                emitCert(completion, ok: false, kind: k,
                         error: "界面还没就绪，稍后再试")
                return
            }
            let ext = k == "p12" ? "p12" : "mobileprovision"
            let types = [UTType(filenameExtension: ext)].compactMap { $0 }
            let picker = UIDocumentPickerViewController(
                forOpeningContentTypes: types.isEmpty ? [.data] : types,
                asCopy: true)
            let delegate = IDCertPickerDelegate()
            delegate.kind = k
            delegate.completion = completion
            delegate.onFinish = { certPickerDelegate = nil }
            certPickerDelegate = delegate
            picker.delegate = delegate
            picker.allowsMultipleSelection = false
            top.present(picker, animated: true)
        }
    }
}

// MARK: - 自定义头像(相册选图 + 方形裁剪)

fileprivate final class IDAvatarPickerDelegate: NSObject,
    UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    var completion: ((NSString) -> Void)?
    var onFinish: (() -> Void)?

    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        let image = (info[.editedImage] as? UIImage) ?? (info[.originalImage] as? UIImage)
        guard let image, let completion else { finish(); return }
        IDSignBridge.storeAvatar(image, completion: completion)
        finish()
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
        if let completion {
            IDSignBridge.emitAvatar(completion, ok: false, dataUrl: "")
        }
        finish()
    }

    private func finish() {
        let cb = onFinish
        onFinish = nil
        completion = nil
        DispatchQueue.main.async { cb?() }
    }
}

extension IDSignBridge {

    fileprivate static func emitAvatar(_ completion: @escaping (NSString) -> Void,
                                       ok: Bool, dataUrl: String) {
        emit(completion, ["ok": ok, "dataUrl": dataUrl])
    }

    fileprivate static func storeAvatar(_ image: UIImage,
                                        completion: @escaping (NSString) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            // 中心方形裁剪 -> 512x512 -> JPEG 压到 ~200KB 内
            let side = min(image.size.width, image.size.height)
            var square = image
            if side > 0, image.size.width != image.size.height,
               let cg = image.cgImage {
                let scale = image.scale
                let pxSide = side * scale
                let rect = CGRect(x: (CGFloat(cg.width) - pxSide) / 2,
                                  y: (CGFloat(cg.height) - pxSide) / 2,
                                  width: pxSide, height: pxSide)
                if let cropped = cg.cropping(to: rect) {
                    square = UIImage(cgImage: cropped, scale: scale,
                                     orientation: image.imageOrientation)
                }
            }
            var dimension: CGFloat = 512
            var jpeg: Data?
            for _ in 0..<5 {
                let size = CGSize(width: dimension, height: dimension)
                let renderer = UIGraphicsImageRenderer(size: size)
                let resized = renderer.image { _ in
                    square.draw(in: CGRect(origin: .zero, size: size))
                }
                var quality: CGFloat = 0.82
                jpeg = resized.jpegData(compressionQuality: quality)
                while let data = jpeg, data.count > 200 * 1024, quality > 0.3 {
                    quality -= 0.15
                    jpeg = resized.jpegData(compressionQuality: quality)
                }
                if let data = jpeg, data.count <= 200 * 1024 { break }
                dimension *= 0.7
            }
            guard let jpeg else {
                emitAvatar(completion, ok: false, dataUrl: "")
                return
            }
            do {
                try writeProtected(jpeg, to: avatarURL)
            } catch {
                emitAvatar(completion, ok: false, dataUrl: "")
                return
            }
            emitAvatar(completion, ok: true,
                       dataUrl: "data:image/jpeg;base64,"
                           + jpeg.base64EncodedString())
        }
    }

    @objc(avatarPickWithCompletion:) public static func avatarPick(completion: @escaping (NSString) -> Void) {
        Task { @MainActor in
            guard avatarPickerDelegate == nil, let top = topViewController(),
                  UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else {
                emitAvatar(completion, ok: false, dataUrl: "")
                return
            }
            let picker = UIImagePickerController()
            picker.sourceType = .photoLibrary
            picker.allowsEditing = true   // 系统方形裁剪框
            picker.mediaTypes = ["public.image"]
            let delegate = IDAvatarPickerDelegate()
            delegate.completion = completion
            delegate.onFinish = { avatarPickerDelegate = nil }
            avatarPickerDelegate = delegate
            picker.delegate = delegate
            top.present(picker, animated: true)
        }
    }

    @objc(avatarGetWithCompletion:) public static func avatarGet(completion: @escaping (NSString) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            if let data = try? Data(contentsOf: avatarURL), !data.isEmpty {
                emitAvatar(completion, ok: true,
                           dataUrl: "data:image/jpeg;base64,"
                               + data.base64EncodedString())
            } else {
                emitAvatar(completion, ok: false, dataUrl: "")
            }
        }
    }

    @objc(avatarClearWithCompletion:) public static func avatarClear(completion: @escaping (NSString) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            try? FileManager.default.removeItem(at: avatarURL)
            emitAvatar(completion, ok: true, dataUrl: "")
        }
    }
}

// MARK: - 最小 ZIP 读写(zlib raw deflate/inflate,流式,不整包进内存)

private enum IDZipError: Error, LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let m): return m }
    }
}

private let idCRC32Table: [UInt32] = (0..<256).map { i in
    var c = UInt32(i)
    for _ in 0..<8 { c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1) }
    return c
}

private func idCRC32(_ data: UnsafeRawBufferPointer, seed: UInt32) -> UInt32 {
    var crc = seed ^ 0xFFFF_FFFF
    for byte in data {
        crc = idCRC32Table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
    }
    return crc ^ 0xFFFF_FFFF
}

private struct IDZipEntry {
    var name = ""
    var method: UInt16 = 0
    var crc: UInt32 = 0
    var compressedSize: UInt64 = 0
    var uncompressedSize: UInt64 = 0
    var localOffset: UInt64 = 0
    var externalAttrs: UInt32 = 0
}

private func idReadU16(_ d: Data, _ off: Int) -> UInt16 {
    UInt16(d[off]) | (UInt16(d[off + 1]) << 8)
}
private func idReadU32(_ d: Data, _ off: Int) -> UInt32 {
    UInt32(d[off]) | (UInt32(d[off + 1]) << 8)
        | (UInt32(d[off + 2]) << 16) | (UInt32(d[off + 3]) << 24)
}

private func idZipEntries(_ file: FileHandle, fileSize: UInt64) throws -> [IDZipEntry] {
    // 尾部找 EOCD(注释最长 64K)
    let tailLen = min(fileSize, 65_557)
    try file.seek(toOffset: fileSize - tailLen)
    let tail = file.readData(ofLength: Int(tailLen))
    var eocd = -1
    if tail.count >= 22 {
        for i in stride(from: tail.count - 22, through: 0, by: -1) {
            if idReadU32(tail, i) == 0x0605_4B50 { eocd = i; break }
        }
    }
    guard eocd >= 0 else { throw IDZipError.message("IPA 不是有效的 zip 包") }
    let count = Int(idReadU16(tail, eocd + 10))
    let cdSize = UInt64(idReadU32(tail, eocd + 12))
    let cdOffset = UInt64(idReadU32(tail, eocd + 16))
    guard count <= 20_000, cdOffset + cdSize <= fileSize else {
        throw IDZipError.message("IPA 目录损坏或文件过多")
    }
    try file.seek(toOffset: cdOffset)
    let cd = file.readData(ofLength: Int(cdSize))
    var entries: [IDZipEntry] = []
    var off = 0
    for _ in 0..<count {
        guard off + 46 <= cd.count, idReadU32(cd, off) == 0x0201_4B50 else {
            throw IDZipError.message("IPA 目录损坏")
        }
        var e = IDZipEntry()
        e.method = idReadU16(cd, off + 10)
        e.crc = idReadU32(cd, off + 16)
        e.compressedSize = UInt64(idReadU32(cd, off + 20))
        e.uncompressedSize = UInt64(idReadU32(cd, off + 24))
        let nameLen = Int(idReadU16(cd, off + 28))
        let extraLen = Int(idReadU16(cd, off + 30))
        let commentLen = Int(idReadU16(cd, off + 32))
        e.externalAttrs = idReadU32(cd, off + 38)
        e.localOffset = UInt64(idReadU32(cd, off + 42))
        guard off + 46 + nameLen <= cd.count else {
            throw IDZipError.message("IPA 目录损坏")
        }
        e.name = String(decoding: cd[(off + 46)..<(off + 46 + nameLen)], as: UTF8.self)
        // zip64 extra(0x0001):尺寸/偏移为 0xFFFFFFFF 时从 extra 读
        var xoff = off + 46 + nameLen
        let xend = min(xoff + extraLen, cd.count)
        while xoff + 4 <= xend {
            let tag = idReadU16(cd, xoff)
            let len = Int(idReadU16(cd, xoff + 2))
            if tag == 0x0001 {
                var p = xoff + 4
                func next64() -> UInt64 {
                    defer { p += 8 }
                    guard p + 8 <= cd.count else { return 0 }
                    var v: UInt64 = 0
                    for i in 0..<8 { v |= UInt64(cd[p + i]) << (8 * i) }
                    return v
                }
                if e.uncompressedSize == 0xFFFF_FFFF { e.uncompressedSize = next64() }
                if e.compressedSize == 0xFFFF_FFFF { e.compressedSize = next64() }
                if e.localOffset == 0xFFFF_FFFF { e.localOffset = next64() }
            }
            xoff += 4 + len
        }
        entries.append(e)
        off += 46 + nameLen + extraLen + commentLen
    }
    return entries
}

/// 流式 inflate 一个条目到目标文件,返回 CRC。method 0=store,8=deflate。
private func idZipExtract(_ file: FileHandle, entry: IDZipEntry,
                          to dest: URL) throws {
    try file.seek(toOffset: entry.localOffset)
    let head = file.readData(ofLength: 30)
    guard head.count == 30, idReadU32(head, 0) == 0x0403_4B50 else {
        throw IDZipError.message("IPA 条目损坏：\(entry.name)")
    }
    let nameLen = Int(idReadU16(head, 26))
    let extraLen = Int(idReadU16(head, 28))
    try file.seek(toOffset: entry.localOffset + 30 + UInt64(nameLen + extraLen))
    FileManager.default.createFile(atPath: dest.path, contents: nil)
    let out = try FileHandle(forWritingTo: dest)
    defer { try? out.close() }
    var crc: UInt32 = 0
    var remaining = entry.compressedSize
    if entry.method == 0 {
        while remaining > 0 {
            let chunk = file.readData(ofLength: Int(min(remaining, 262_144)))
            if chunk.isEmpty { break }
            remaining -= UInt64(chunk.count)
            crc = chunk.withUnsafeBytes { idCRC32($0, seed: crc) }
            out.write(chunk)
        }
    } else if entry.method == 8 {
        var stream = z_stream()
        let initStatus = inflateInit2_(&stream, -15, zlibVersion(),
                                       Int32(MemoryLayout<z_stream>.size))
        guard initStatus == Z_OK else {
            throw IDZipError.message("解压初始化失败")
        }
        defer { inflateEnd(&stream) }
        var inBuf = [UInt8](repeating: 0, count: 262_144)
        var outBuf = [UInt8](repeating: 0, count: 262_144)
        var done = false
        var inOffset = 0
        while !done {
            if stream.avail_in == 0, remaining > 0 {
                let chunk = file.readData(ofLength: Int(min(remaining, 262_144)))
                if chunk.isEmpty { break }
                remaining -= UInt64(chunk.count)
                inBuf.replaceSubrange(0..<chunk.count, with: chunk)
                inOffset = 0
                stream.avail_in = uInt(chunk.count)
            }
            let availInBefore = stream.avail_in
            let status: Int32 = inBuf.withUnsafeMutableBufferPointer { inPtr in
                outBuf.withUnsafeMutableBufferPointer { outPtr in
                    stream.next_in = inPtr.baseAddress?.advanced(by: inOffset)
                    stream.next_out = outPtr.baseAddress
                    stream.avail_out = uInt(outPtr.count)
                    return inflate(&stream, Z_NO_FLUSH)
                }
            }
            let produced = outBuf.count - Int(stream.avail_out)
            inOffset += Int(availInBefore - stream.avail_in)
            if produced > 0 {
                let slice = Data(outBuf[0..<produced])
                crc = slice.withUnsafeBytes { idCRC32($0, seed: crc) }
                out.write(slice)
            }
            if status == Z_STREAM_END { done = true }
            else if status != Z_OK {
                throw IDZipError.message("解压失败：\(entry.name)")
            } else if produced == 0, remaining == 0, stream.avail_in == 0 {
                throw IDZipError.message("解压不完整：\(entry.name)")
            }
        }
    } else {
        throw IDZipError.message("IPA 用了不支持的压缩方式（\(entry.method)）")
    }
    guard crc == entry.crc else {
        throw IDZipError.message("IPA 校验失败：\(entry.name)")
    }
}

private func idZipUnzip(ipa: URL, to destDir: URL) throws {
    let fm = FileManager.default
    try fm.createDirectory(at: destDir, withIntermediateDirectories: true)
    let file = try FileHandle(forReadingFrom: ipa)
    defer { try? file.close() }
    let attrs = try fm.attributesOfItem(atPath: ipa.path)
    let fileSize = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
    let entries = try idZipEntries(file, fileSize: fileSize)
    let destBase = destDir.standardizedFileURL.path
    for entry in entries {
        // 路径穿越防护:拒绝对路径与 ..
        let name = entry.name
        if name.isEmpty || name.hasPrefix("/") || name.split(separator: "/").contains("..") {
            continue
        }
        let dest = destDir.appendingPathComponent(name)
        guard dest.standardizedFileURL.path.hasPrefix(destBase) else { continue }
        let mode = entry.externalAttrs >> 16
        if name.hasSuffix("/") {
            try fm.createDirectory(at: dest, withIntermediateDirectories: true)
            continue
        }
        try fm.createDirectory(at: dest.deletingLastPathComponent(),
                               withIntermediateDirectories: true)
        if (mode & 0o170000) == 0o120000 {
            // 符号链接:内容即目标路径
            let tmp = destDir.appendingPathComponent(".linktmp-\(UUID().uuidString)")
            try idZipExtract(file, entry: entry, to: tmp)
            let target = (try? String(contentsOf: tmp, encoding: .utf8)) ?? ""
            try? fm.removeItem(at: tmp)
            try? fm.removeItem(at: dest)
            if !target.isEmpty {
                try? fm.createSymbolicLink(atPath: dest.path,
                                           withDestinationPath: target)
            }
            continue
        }
        try idZipExtract(file, entry: entry, to: dest)
        if mode != 0 {
            try? fm.setAttributes([.posixPermissions: NSNumber(value: mode & 0o7777)],
                                  ofItemAtPath: dest.path)
        }
    }
}

/// 把目录内容打成 zip(顶层条目原样),deflate 压缩,媒体文件 store。
private func idZipPack(root: URL, to dest: URL) throws {
    let fm = FileManager.default
    try? fm.removeItem(at: dest)
    fm.createFile(atPath: dest.path, contents: nil)
    let out = try FileHandle(forWritingTo: dest)
    defer { try? out.close() }
    var offset: UInt64 = 0
    struct Central { var entry: IDZipEntry; var nameData: Data }
    var centrals: [Central] = []

    func write(_ data: Data) {
        out.write(data)
        offset += UInt64(data.count)
    }
    func u16(_ v: UInt16) -> Data {
        Data([UInt8(v & 0xFF), UInt8(v >> 8)])
    }
    func u32(_ v: UInt32) -> Data {
        Data([UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF),
              UInt8((v >> 16) & 0xFF), UInt8(v >> 24)])
    }
    let storeExts: Set<String> = ["png", "jpg", "jpeg", "gif", "mp4", "mov",
                                  "m4v", "mp3", "aac", "zip", "ipa", "car",
                                  "heic", "webp", "woff", "woff2"]

    func addFile(_ fileURL: URL, arcName: String) throws {
        let attrs = try fm.attributesOfItem(atPath: fileURL.path)
        let size = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        guard size < 0xFFFF_FFFF, offset < 0xFFFF_FFFF else {
            throw IDZipError.message("文件太大（>4GB），暂不支持打包")
        }
        let perms = (attrs[.posixPermissions] as? NSNumber)?.uint32Value ?? 0o644
        let isLink = (try? fm.destinationOfSymbolicLink(atPath: fileURL.path)) != nil
        var entry = IDZipEntry()
        entry.name = arcName
        entry.localOffset = offset
        entry.externalAttrs = ((isLink ? 0o120000 : 0o100000) | perms) << 16
        let nameData = Data(arcName.utf8)

        // 先压缩到临时文件算 CRC/尺寸,再写本地头(避免 data descriptor)
        let tmp = dest.deletingLastPathComponent()
            .appendingPathComponent(".packtmp-\(UUID().uuidString)")
        fm.createFile(atPath: tmp.path, contents: nil)
        let tmpOut = try FileHandle(forWritingTo: tmp)
        var crc: UInt32 = 0
        var compSize: UInt64 = 0
        let ext = fileURL.pathExtension.lowercased()
        entry.method = (!isLink && !storeExts.contains(ext) && size > 0) ? 8 : 0
        if isLink {
            let target = (try? fm.destinationOfSymbolicLink(atPath: fileURL.path)) ?? ""
            let data = Data(target.utf8)
            crc = data.withUnsafeBytes { idCRC32($0, seed: 0) }
            tmpOut.write(data)
            compSize = UInt64(data.count)
            entry.uncompressedSize = compSize
        } else {
            let input = try FileHandle(forReadingFrom: fileURL)
            defer { try? input.close() }
            entry.uncompressedSize = size
            if entry.method == 0 {
                while true {
                    let chunk = input.readData(ofLength: 262_144)
                    if chunk.isEmpty { break }
                    crc = chunk.withUnsafeBytes { idCRC32($0, seed: crc) }
                    tmpOut.write(chunk)
                    compSize += UInt64(chunk.count)
                }
            } else {
                var stream = z_stream()
                let initStatus = deflateInit2_(&stream, 6, Z_DEFLATED, -15, 8,
                                               Z_DEFAULT_STRATEGY, zlibVersion(),
                                               Int32(MemoryLayout<z_stream>.size))
                guard initStatus == Z_OK else {
                    try? tmpOut.close()
                    throw IDZipError.message("压缩初始化失败")
                }
                var outBuf = [UInt8](repeating: 0, count: 262_144)
                var eof = false
                while !eof {
                    let chunk = input.readData(ofLength: 262_144)
                    if chunk.isEmpty { eof = true }
                    crc = chunk.withUnsafeBytes { idCRC32($0, seed: crc) }
                    var inBytes = [UInt8](chunk)
                    stream.avail_in = uInt(inBytes.count)
                    var consumed = 0
                    var finished = false
                    while !finished {
                        let availInBefore = stream.avail_in
                        let status: Int32 = inBytes.withUnsafeMutableBufferPointer { inPtr in
                            outBuf.withUnsafeMutableBufferPointer { outPtr in
                                stream.next_in = inPtr.count == 0
                                    ? nil
                                    : inPtr.baseAddress?.advanced(by: consumed)
                                stream.next_out = outPtr.baseAddress
                                stream.avail_out = uInt(outPtr.count)
                                return deflate(&stream, eof ? Z_FINISH : Z_NO_FLUSH)
                            }
                        }
                        consumed += Int(availInBefore - stream.avail_in)
                        let produced = outBuf.count - Int(stream.avail_out)
                        if produced > 0 {
                            tmpOut.write(Data(outBuf[0..<produced]))
                            compSize += UInt64(produced)
                        }
                        if eof, status == Z_STREAM_END { finished = true; break }
                        if status != Z_OK, status != Z_BUF_ERROR {
                            deflateEnd(&stream)
                            try? tmpOut.close()
                            throw IDZipError.message("压缩失败：\(arcName)")
                        }
                        if stream.avail_out != 0 { finished = true }
                    }
                }
                deflateEnd(&stream)
            }
        }
        try? tmpOut.close()
        entry.crc = crc
        entry.compressedSize = compSize

        write(u32(0x0403_4B50))
        write(u16(20)); write(u16(0x0800))          // version, UTF-8 flag
        write(u16(entry.method))
        write(u16(0)); write(u16(0x21))             // time, date(1980-01-01)
        write(u32(entry.crc))
        write(u32(UInt32(entry.compressedSize)))
        write(u32(UInt32(entry.uncompressedSize)))
        write(u16(UInt16(nameData.count))); write(u16(0))
        write(nameData)
        let tmpIn = try FileHandle(forReadingFrom: tmp)
        while true {
            let chunk = tmpIn.readData(ofLength: 262_144)
            if chunk.isEmpty { break }
            write(chunk)
        }
        try? tmpIn.close()
        try? fm.removeItem(at: tmp)
        centrals.append(Central(entry: entry, nameData: nameData))
    }

    func addDir(_ dir: URL, arcName: String) throws {
        var entry = IDZipEntry()
        entry.name = arcName
        entry.localOffset = offset
        entry.externalAttrs = (0o040755 as UInt32) << 16
        let nameData = Data(arcName.utf8)
        write(u32(0x0403_4B50))
        write(u16(20)); write(u16(0x0800)); write(u16(0))
        write(u16(0)); write(u16(0x21))
        write(u32(0)); write(u32(0)); write(u32(0))
        write(u16(UInt16(nameData.count))); write(u16(0))
        write(nameData)
        centrals.append(Central(entry: entry, nameData: nameData))
        _ = dir
    }

    func walk(_ dir: URL, prefix: String) throws {
        let items = try fm.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: []).sorted { $0.lastPathComponent < $1.lastPathComponent }
        for item in items {
            let arc = prefix + item.lastPathComponent
            let values = try item.resourceValues(
                forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            if values.isSymbolicLink == true {
                try addFile(item, arcName: arc)
            } else if values.isDirectory == true {
                try addDir(item, arcName: arc + "/")
                try walk(item, prefix: arc + "/")
            } else {
                try addFile(item, arcName: arc)
            }
        }
    }
    try walk(root, prefix: "")

    let cdStart = offset
    for central in centrals {
        let e = central.entry
        write(u32(0x0201_4B50))
        write(u16((3 << 8) | 20))                   // made by unix, version 20
        write(u16(20)); write(u16(0x0800))
        write(u16(e.method))
        write(u16(0)); write(u16(0x21))
        write(u32(e.crc))
        write(u32(UInt32(e.compressedSize)))
        write(u32(UInt32(e.uncompressedSize)))
        write(u16(UInt16(central.nameData.count)))
        write(u16(0)); write(u16(0)); write(u16(0)); write(u16(0))
        write(u32(e.externalAttrs))
        write(u32(UInt32(e.localOffset)))
        write(central.nameData)
    }
    let cdSize = offset - cdStart
    write(u32(0x0605_4B50))
    write(u16(0)); write(u16(0))
    write(u16(UInt16(min(centrals.count, 0xFFFF))))
    write(u16(UInt16(min(centrals.count, 0xFFFF))))
    write(u32(UInt32(cdSize)))
    write(u32(UInt32(cdStart)))
    write(u16(0))
}

// MARK: - 本地 HTTP 服务(半本地安装:清单走 HTTPS 中转,IPA 本机直供)

fileprivate final class IDLocalInstallServer {
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "idstudio.sign.install-server")
    private(set) var port: UInt16 = 0
    var ipaURL: URL?
    var manifestData: Data?

    func start(completion: @escaping (UInt16?) -> Void) {
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let listener = try NWListener(using: params, on: .any)
            self.listener = listener
            listener.newConnectionHandler = { [weak self] conn in
                self?.handle(conn)
            }
            listener.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:
                    self?.port = listener.port?.rawValue ?? 0
                    completion(self?.port)
                case .failed:
                    completion(nil)
                default:
                    break
                }
            }
            listener.start(queue: queue)
        } catch {
            completion(nil)
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    private func handle(_ conn: NWConnection) {
        conn.start(queue: queue)
        conn.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self, let data,
                  let request = String(data: data, encoding: .utf8) else {
                conn.cancel()
                return
            }
            let firstLine = request.split(separator: "\r\n").first.map(String.init) ?? ""
            let parts = firstLine.split(separator: " ")
            let path = parts.count >= 2 ? String(parts[1]) : "/"
            if path.hasPrefix("/app.ipa"), let ipa = self.ipaURL {
                self.sendFile(conn, file: ipa,
                              contentType: "application/octet-stream")
            } else if path.hasPrefix("/manifest.plist"), let manifest = self.manifestData {
                self.sendData(conn, data: manifest,
                              contentType: "application/x-plist")
            } else if path.hasPrefix("/install") || path == "/" {
                let html = "<!doctype html><meta name=viewport content='width=device-width,initial-scale=1'>"
                    + "<body style='font-family:-apple-system;text-align:center;padding:48px 24px'>"
                    + "<p>安装已发起，回到桌面查看安装进度。</p></body>"
                self.sendData(conn, data: Data(html.utf8),
                              contentType: "text/html; charset=utf-8")
            } else {
                self.sendData(conn, data: Data("not found".utf8),
                              contentType: "text/plain", status: "404 Not Found")
            }
        }
    }

    private func sendData(_ conn: NWConnection, data: Data,
                          contentType: String, status: String = "200 OK") {
        let head = "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\n"
            + "Content-Length: \(data.count)\r\nConnection: close\r\n\r\n"
        var payload = Data(head.utf8)
        payload.append(data)
        conn.send(content: payload, completion: .contentProcessed { _ in
            conn.cancel()
        })
    }

    private func sendFile(_ conn: NWConnection, file: URL, contentType: String) {
        guard let handle = try? FileHandle(forReadingFrom: file) else {
            sendData(conn, data: Data("not found".utf8),
                     contentType: "text/plain", status: "404 Not Found")
            return
        }
        let size = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.size]
            as? NSNumber
        let head = "HTTP/1.1 200 OK\r\nContent-Type: \(contentType)\r\n"
            + "Content-Length: \(size?.int64Value ?? 0)\r\nConnection: close\r\n\r\n"
        conn.send(content: Data(head.utf8), completion: .contentProcessed { _ in
            func pump() {
                let chunk = handle.readData(ofLength: 262_144)
                if chunk.isEmpty {
                    try? handle.close()
                    conn.cancel()
                    return
                }
                conn.send(content: chunk, completion: .contentProcessed { error in
                    if error != nil {
                        try? handle.close()
                        conn.cancel()
                    } else {
                        pump()
                    }
                })
            }
            pump()
        })
    }
}

// MARK: - signInstall:下载 -> 解包 -> 签名 -> 打包 -> 安装

extension IDSignBridge {

    fileprivate static func emitSign(_ completion: @escaping (NSString) -> Void,
                                     stage: String, ok: Bool, error: String) {
        emit(completion, ["stage": stage, "ok": ok, "error": error])
    }

    @objc(signInstallWithUrl:name:bundleId:version:completion:) public static func signInstall(url urlString: NSString,
                                         name: NSString,
                                         bundleId: NSString,
                                         version: NSString,
                                         completion: @escaping (NSString) -> Void) {
        let urlStr = urlString as String
        let appName = name as String
        let wantBundleId = bundleId as String
        let wantVersion = version as String
        DispatchQueue.global(qos: .userInitiated).async {
            guard !signBusy else {
                emitSign(completion, stage: "error", ok: false,
                         error: "上一个签名安装还在进行中，等它完成再试")
                return
            }
            signBusy = true
            defer { signBusy = false }
            do {
                try runSignInstall(urlStr: urlStr, name: appName,
                                   bundleId: wantBundleId, version: wantVersion,
                                   completion: completion)
            } catch {
                emitSign(completion, stage: "error", ok: false,
                         error: (error as? LocalizedError)?.errorDescription
                             ?? error.localizedDescription)
            }
        }
    }

    private static func runSignInstall(urlStr: String, name: String,
                                       bundleId: String, version: String,
                                       completion: @escaping (NSString) -> Void) throws {
        let fm = FileManager.default
        // 0) 证书先行校验,缺什么说清楚
        guard fm.fileExists(atPath: p12URL.path) else {
            throw IDZipError.message("还没导入证书（.p12），先在证书管理里导入")
        }
        guard fm.fileExists(atPath: provisionURL.path) else {
            throw IDZipError.message("还没导入描述文件（.mobileprovision），先在证书管理里导入")
        }
        guard let storedPassword = keychainLoadPassword() else {
            throw IDZipError.message("证书密码不在钥匙串里，重新导入一次 .p12")
        }
        // 签名前先用同一套校验过一遍:密码处理与导入一致,
        // 校验不过直接说真原因,不让 Zsign 笼统报"不匹配/过期"。
        guard let p12Data = try? Data(contentsOf: p12URL) else {
            throw IDZipError.message("证书文件读不出来，重新导入一次 .p12")
        }
        let checked = validateP12Full(p12Data, password: storedPassword)
        guard checked.info != nil else {
            throw IDZipError.message(checked.message)
        }
        let password = checked.usedPassword
        // 旧版本已落盘的旧式加密 p12 在此自愈:重包兼容格式覆盖原文件,
        // 下面 Zsign 读到的就是兼容文件。
        if let normalized = checked.normalizedData, normalized != p12Data {
            do { try writeProtected(normalized, to: p12URL) } catch {
                throw IDZipError.message("证书兼容转换后保存失败，重新导入一次 .p12")
            }
        }
        /* 本地已下载 IPA 传绝对路径(中文/空格路径不走 URL 编码) */
        let isLocalFile = urlStr.hasPrefix("/")
        guard let downloadURL = isLocalFile
                ? URL(fileURLWithPath: urlStr) : URL(string: urlStr),
              isLocalFile || ["http", "https"].contains(
                downloadURL.scheme?.lowercased() ?? "") else {
            throw IDZipError.message("下载链接不对，要 http/https 的 IPA 直链")
        }
        _ = ensureDir(signingURL)
        let originalIPA = signingURL.appendingPathComponent("original.ipa")
        let signedIPA = signingURL.appendingPathComponent("signed.ipa")
        let workDir = signingURL.appendingPathComponent("work", isDirectory: true)

        // 1) 下载(本地已下载 IPA 直接复制,不重新下载)
        if isLocalFile {
            emitSign(completion, stage: "downloading", ok: true, error: "")
            guard fm.fileExists(atPath: downloadURL.path) else {
                throw IDZipError.message("本地 IPA 文件已不在，重新下载后再安装")
            }
            try? fm.removeItem(at: originalIPA)
            try fm.copyItem(at: downloadURL, to: originalIPA)
        } else {
        emitSign(completion, stage: "downloading", ok: true, error: "")
        let semaphore = DispatchSemaphore(value: 0)
        var downloadError: Error?
        var downloadedTemp: URL?
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 3600
        let session = URLSession(configuration: config)
        var dlId = ""
        let task = session.downloadTask(with: downloadURL) { temp, response, error in
            dlUnregister(dlId)
            if let error {
                downloadError = (error as NSError).code == NSURLErrorCancelled
                    ? IDZipError.message("下载已取消")
                    : error
            } else if let http = response as? HTTPURLResponse,
                      !(200..<300).contains(http.statusCode) {
                downloadError = IDZipError.message("下载失败：HTTP \(http.statusCode)")
            } else if let temp {
                let keep = signingURL.appendingPathComponent(
                    "download-\(UUID().uuidString).ipa")
                do {
                    try fm.moveItem(at: temp, to: keep)
                    downloadedTemp = keep
                } catch {
                    downloadError = error
                }
            }
            semaphore.signal()
        }
        dlId = dlRegister(task: task, kind: "sign",
                          name: name.isEmpty ? "签名安装下载" : name)
        task.resume()
        semaphore.wait()
        session.finishTasksAndInvalidate()
        if let downloadError { throw downloadError }
        guard let downloadedTemp else {
            throw IDZipError.message("下载失败：没有拿到文件")
        }
        try? fm.removeItem(at: originalIPA)
        try fm.moveItem(at: downloadedTemp, to: originalIPA)
        }
        // zip 魔数校验,别把 HTML 错误页当 IPA 往下走
        if let head = try? FileHandle(forReadingFrom: originalIPA) {
            let magic = head.readData(ofLength: 2)
            try? head.close()
            guard magic == Data([0x50, 0x4B]) else {
                throw IDZipError.message("下载到的不是 IPA 文件（链接可能不是直链）")
            }
        }

        // 2) 解包
        emitSign(completion, stage: "unzipping", ok: true, error: "")
        try? fm.removeItem(at: workDir)
        try idZipUnzip(ipa: originalIPA, to: workDir)
        let payload = workDir.appendingPathComponent("Payload", isDirectory: true)
        let payloadItems = (try? fm.contentsOfDirectory(atPath: payload.path)) ?? []
        guard let appDirName = payloadItems.first(where: { $0.hasSuffix(".app") }) else {
            throw IDZipError.message("IPA 里没找到 Payload/*.app，不是有效的 IPA")
        }
        let appURL = payload.appendingPathComponent(appDirName, isDirectory: true)

        // Info.plist:取真值兜底,网页给了新值就改(签名在改之后做)
        let infoPlistURL = appURL.appendingPathComponent("Info.plist")
        var info: [String: Any] = [:]
        if let data = try? Data(contentsOf: infoPlistURL),
           let obj = try? PropertyListSerialization.propertyList(
               from: data, options: [], format: nil),
           let dict = obj as? [String: Any] {
            info = dict
        }
        var finalBundleId = (info["CFBundleIdentifier"] as? String) ?? ""
        var finalName = (info["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleName"] as? String) ?? appDirName
        var finalVersion = (info["CFBundleShortVersionString"] as? String) ?? "1.0"
        var infoChanged = false
        if !bundleId.isEmpty, bundleId != finalBundleId {
            info["CFBundleIdentifier"] = bundleId
            finalBundleId = bundleId
            infoChanged = true
        }
        if !name.isEmpty, name != finalName {
            info["CFBundleDisplayName"] = name
            finalName = name
            infoChanged = true
        }
        if !version.isEmpty, version != finalVersion {
            info["CFBundleShortVersionString"] = version
            finalVersion = version
            infoChanged = true
        }
        if infoChanged,
           let data = try? PropertyListSerialization.data(
               fromPropertyList: info, format: .binary, options: 0) {
            try? data.write(to: infoPlistURL)
        }
        guard !finalBundleId.isEmpty else {
            throw IDZipError.message("读不到应用 Bundle ID，无法生成安装清单")
        }

        // 3) Zsign 签名(原地签 .app)
        emitSign(completion, stage: "signing", ok: true, error: "")
        var signOK = false
        let signed = Zsign.sign(
            appPath: appURL.path,
            provisionPath: provisionURL.path,
            p12Path: p12URL.path,
            p12Password: password,
            entitlementsPath: "",
            removeProvision: false,
            completion: { ok in signOK = ok })
        guard signed && signOK else {
            throw IDZipError.message(
                "签名失败：证书与描述文件可能不匹配，或已过期")
        }

        // 4) 重打包
        emitSign(completion, stage: "packaging", ok: true, error: "")
        try idZipPack(root: workDir, to: signedIPA)
        try? fm.removeItem(at: workDir)
        try? fm.setAttributes([.protectionKey: FileProtectionType.complete],
                              ofItemAtPath: signedIPA.path)

        // 5) 本地服务 + 清单中转 + itms-services
        emitSign(completion, stage: "installing", ok: true, error: "")
        let server = IDLocalInstallServer()
        server.ipaURL = signedIPA
        let portSemaphore = DispatchSemaphore(value: 0)
        var port: UInt16?
        server.start { p in
            port = p
            portSemaphore.signal()
        }
        portSemaphore.wait()
        guard let port, port > 0 else {
            throw IDZipError.message("本地安装服务起不来，签名包已保留在 signing/signed.ipa")
        }
        installServer?.stop()
        installServer = server

        let manifest: [String: Any] = [
            "items": [[
                "assets": [[
                    "kind": "software-package",
                    "url": "http://127.0.0.1:\(port)/app.ipa",
                ]],
                "metadata": [
                    "bundle-identifier": finalBundleId,
                    "bundle-version": finalVersion,
                    "kind": "software",
                    "title": finalName,
                ],
            ]],
        ]
        let manifestData = try PropertyListSerialization.data(
            fromPropertyList: manifest, format: .xml, options: 0)
        server.manifestData = manifestData

        // plistserver 半本地中转(Feather 同款):清单 plist POST 给中转服务,
        // 换回 HTTPS 清单地址,itms-services 只认 HTTPS 清单。
        var relayRequest = URLRequest(
            url: URL(string: "https://api.palera.in/genPlist")!,
            timeoutInterval: 60)
        relayRequest.httpMethod = "POST"
        relayRequest.httpBody = manifestData
        relayRequest.setValue("application/x-plist",
                              forHTTPHeaderField: "Content-Type")
        let relaySemaphore = DispatchSemaphore(value: 0)
        var manifestURLString: String?
        var relayError: String?
        URLSession.shared.dataTask(with: relayRequest) { data, response, error in
            defer { relaySemaphore.signal() }
            if let error {
                relayError = error.localizedDescription
                return
            }
            if let http = response as? HTTPURLResponse,
               !(200..<300).contains(http.statusCode) {
                relayError = "HTTP \(http.statusCode)"
                return
            }
            guard let data,
                  let text = String(data: data, encoding: .utf8)?
                      .trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else {
                relayError = "中转服务没返回清单地址"
                return
            }
            if text.hasPrefix("https://") || text.hasPrefix("http://") {
                manifestURLString = text
            } else if let obj = try? JSONSerialization.jsonObject(with: data)
                        as? [String: Any],
                      let urlValue = (obj["url"] as? String)
                          ?? (obj["manifest"] as? String)
                          ?? (obj["plist"] as? String) {
                manifestURLString = urlValue
            } else {
                relayError = "中转服务返回看不懂：\(String(text.prefix(80)))"
            }
        }.resume()
        relaySemaphore.wait()

        guard let manifestURLString,
              let encoded = manifestURLString.addingPercentEncoding(
                  withAllowedCharacters: .alphanumerics),
              let installURL = URL(
                  string: "itms-services://?action=download-manifest&url=\(encoded)")
        else {
            // 中转失败:如实报错,签名包保留,弹分享面板兜底导出
            presentShareFallback(signedIPA)
            throw IDZipError.message(
                "签名成功，但安装清单中转失败（\(relayError ?? "未知原因")）。"
                + "签名包已保留，可用刚弹出的分享面板导出安装。")
        }

        let openSemaphore = DispatchSemaphore(value: 0)
        var opened = false
        DispatchQueue.main.async {
            UIApplication.shared.open(installURL, options: [:]) { success in
                opened = success
                openSemaphore.signal()
            }
        }
        openSemaphore.wait()
        guard opened else {
            presentShareFallback(signedIPA)
            throw IDZipError.message(
                "签名成功，但系统没接安装请求。签名包已保留，可用分享面板导出。")
        }
        emitSign(completion, stage: "done", ok: true, error: "")
    }

    private static func presentShareFallback(_ file: URL) {
        Task { @MainActor in
            guard let top = topViewController() else { return }
            let share = UIActivityViewController(activityItems: [file],
                                                 applicationActivities: nil)
            if let pop = share.popoverPresentationController {
                pop.sourceView = top.view
                pop.sourceRect = CGRect(x: top.view.bounds.midX,
                                        y: top.view.bounds.midY,
                                        width: 1, height: 1)
            }
            top.present(share, animated: true)
        }
    }
}
