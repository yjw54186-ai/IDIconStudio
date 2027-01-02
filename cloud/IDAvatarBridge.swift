// IDAvatarBridge.swift — 自定义头像原生桥
//
// 网页桥契约(38-webui-shell 分发,回调 JSON 经 __onNativeAvatar 回网页):
//   avatarPick   相册选图(系统方形裁剪),存 Documents/avatar.jpg,
//                回 {ok,dataUrl}
//   avatarGet    读已存头像,回 {ok,dataUrl}(无头像 ok:false)
//   avatarClear  删除已存头像,回 {ok:true,dataUrl:""}
//
// 软件源/证书/签名安装已删除。purgeLegacySignData 在启动时
// (38 的 wuiStart)幂等清理旧版遗留:Documents/certs、
// Documents/signing、钥匙串里的 p12 密码、停用源名单。
//
// build484 小豆 API 配置改存 Keychain:WebUI 是 file:// 页面,
// localStorage 随重装/重签换容器路径丢失,用户每装一版都要
// 重填密钥。Keychain 同签名身份下删 App 重装仍保留;网页启动
// 回填,旧 localStorage 配置首次自动迁移。密钥不进日志。

import Foundation
import UIKit
import Security

@objc(IDAvatarBridge)
public final class IDAvatarBridge: NSObject {
    fileprivate nonisolated(unsafe) static var avatarPickerDelegate: IDAvatarPickerDelegate?

    private static func emit(_ completion: @escaping (NSString) -> Void,
                             _ dict: [String: Any]) {
        let data = (try? JSONSerialization.data(withJSONObject: dict)) ?? Data("{}".utf8)
        let json = String(decoding: data, as: UTF8.self) as NSString
        DispatchQueue.main.async { completion(json) }
    }

    private static var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private static var avatarURL: URL {
        documentsURL.appendingPathComponent("avatar.jpg")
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

    // MARK: - 小豆 API 配置 Keychain(build484)

    private static var apiConfigQuery484: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.bsngss.JW1.xiaodou-api",
         kSecAttrAccount as String: "doubao"]
    }

    private static func apiConfigJSON484(
        _ dict: [String: Any]) -> NSString {
        let data = (try? JSONSerialization.data(
            withJSONObject: dict)) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self) as NSString
    }

    @objc(apiConfigGet484)
    public static func apiConfigGet484() -> NSString {
        var query = apiConfigQuery484
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return apiConfigJSON484(
                ["ok": true, "found": false, "config": NSNull()])
        }
        guard status == errSecSuccess,
              let data = item as? Data,
              let obj = try? JSONSerialization.jsonObject(with: data),
              let config = obj as? [String: Any] else {
            return apiConfigJSON484(
                ["ok": false, "found": false, "config": NSNull(),
                 "error": "keychain-read-\(Int(status))"])
        }
        return apiConfigJSON484(
            ["ok": true, "found": true, "config": config])
    }

    @objc(apiConfigSet484:)
    public static func apiConfigSet484(_ json: NSString) -> NSString {
        let raw = Data((json as String).utf8)
        guard raw.count <= 16_384,
              let obj = try? JSONSerialization.jsonObject(with: raw),
              let config = obj as? [String: Any],
              let data = try? JSONSerialization.data(
                withJSONObject: config) else {
            return apiConfigJSON484(
                ["ok": false, "found": false,
                 "error": "invalid-config"])
        }
        let attrs: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String:
                kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(apiConfigQuery484 as CFDictionary,
                                   attrs as CFDictionary)
        if status == errSecItemNotFound {
            var add = apiConfigQuery484
            for (k, v) in attrs { add[k] = v }
            status = SecItemAdd(add as CFDictionary, nil)
            if status == errSecDuplicateItem {
                SecItemDelete(apiConfigQuery484 as CFDictionary)
                status = SecItemAdd(add as CFDictionary, nil)
            }
        }
        return apiConfigJSON484(
            ["ok": status == errSecSuccess,
             "found": status == errSecSuccess,
             "error": status == errSecSuccess
                ? "" : "keychain-write-\(Int(status))"])
    }

    @objc(apiConfigClear484)
    public static func apiConfigClear484() -> NSString {
        let status = SecItemDelete(apiConfigQuery484 as CFDictionary)
        let ok = status == errSecSuccess || status == errSecItemNotFound
        return apiConfigJSON484(
            ["ok": ok, "found": false,
             "error": ok ? "" : "keychain-clear-\(Int(status))"])
    }

    /// 清理旧版软件源/证书/签名遗留数据(幂等,每次启动可跑)。
    @objc(purgeLegacySignData) public static func purgeLegacySignData() {
        DispatchQueue.global(qos: .utility).async {
            let fm = FileManager.default
            for name in ["certs", "signing"] {
                try? fm.removeItem(at: documentsURL.appendingPathComponent(
                    name, isDirectory: true))
            }
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: "com.bsngss.JW1.certs",
                kSecAttrAccount as String: "p12-password",
            ]
            SecItemDelete(query as CFDictionary)
            let ud = UserDefaults.standard
            ud.removeObject(forKey: "ce.disabledSourceHosts")
            ud.removeObject(forKey: "ce.lastSignSourceHost")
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
        IDAvatarBridge.storeAvatar(image, completion: completion)
        finish()
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
        if let completion {
            IDAvatarBridge.emitAvatar(completion, ok: false, dataUrl: "")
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

extension IDAvatarBridge {

    fileprivate static func emitAvatar(_ completion: @escaping (NSString) -> Void,
                                       ok: Bool, dataUrl: String) {
        emit(completion, ["ok": ok, "dataUrl": dataUrl])
    }

    fileprivate static func storeAvatar(_ image: UIImage,
                                        completion: @escaping (NSString) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            // 完整保留原图 -> 512x512 方形画布 -> JPEG 压到 ~200KB 内。
            // 系统方形裁剪选出的图本就是方形,原样铺满;未裁的非方形图
            // 不再中心裁切丢主体:同图铺满垫底压暗,原图等比完整居中,
            // 显示端圆形只裁边角。
            var dimension: CGFloat = 512
            var jpeg: Data?
            for _ in 0..<5 {
                let size = CGSize(width: dimension, height: dimension)
                let renderer = UIGraphicsImageRenderer(size: size)
                let resized = renderer.image { ctx in
                    let iw = max(image.size.width, 1)
                    let ih = max(image.size.height, 1)
                    let fillScale = max(dimension / iw, dimension / ih)
                    let fillSize = CGSize(width: iw * fillScale,
                                          height: ih * fillScale)
                    image.draw(in: CGRect(
                        x: (dimension - fillSize.width) / 2,
                        y: (dimension - fillSize.height) / 2,
                        width: fillSize.width, height: fillSize.height))
                    if iw != ih {
                        UIColor.black.withAlphaComponent(0.22).setFill()
                        ctx.fill(CGRect(origin: .zero, size: size))
                        let fitScale = min(dimension / iw, dimension / ih)
                        let fitSize = CGSize(width: iw * fitScale,
                                             height: ih * fitScale)
                        image.draw(in: CGRect(
                            x: (dimension - fitSize.width) / 2,
                            y: (dimension - fitSize.height) / 2,
                            width: fitSize.width, height: fitSize.height))
                    }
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
