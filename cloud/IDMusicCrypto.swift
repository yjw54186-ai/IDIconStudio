// coda.crypto / coda.codec 原生实现(CommonCrypto + Compression)。
import CommonCrypto
import Compression
import Foundation
import JavaScriptCore
import Security

enum IDMCrypto {
    static func hexEncode(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }
    static func hexDecode(_ hex: String) -> [UInt8] {
        var out: [UInt8] = []
        var chars = Array(hex)
        if chars.count % 2 == 1 { chars.insert("0", at: 0) }
        var i = 0
        while i < chars.count {
            out.append(UInt8(String(chars[i...i + 1]), radix: 16) ?? 0)
            i += 2
        }
        return out
    }

    static func digest(_ algo: String, _ data: [UInt8]) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: 64)
        var length: Int32 = CC_SHA256_DIGEST_LENGTH
        data.withUnsafeBytes { raw in
            let p = raw.baseAddress
            switch algo.lowercased() {
            case "md5": CC_MD5(p, CC_LONG(data.count), &out); length = CC_MD5_DIGEST_LENGTH
            case "sha1": CC_SHA1(p, CC_LONG(data.count), &out); length = CC_SHA1_DIGEST_LENGTH
            case "sha384": CC_SHA384(p, CC_LONG(data.count), &out); length = CC_SHA384_DIGEST_LENGTH
            case "sha512": CC_SHA512(p, CC_LONG(data.count), &out); length = CC_SHA512_DIGEST_LENGTH
            default: CC_SHA256(p, CC_LONG(data.count), &out); length = CC_SHA256_DIGEST_LENGTH
            }
        }
        return Array(out.prefix(Int(length)))
    }

    static func hmac(_ algo: String, key: [UInt8], data: [UInt8]) -> [UInt8] {
        let ccAlgo: CCHmacAlgorithm
        let length: Int
        switch algo.lowercased() {
        case "md5": ccAlgo = CCHmacAlgorithm(kCCHmacAlgMD5); length = Int(CC_MD5_DIGEST_LENGTH)
        case "sha1": ccAlgo = CCHmacAlgorithm(kCCHmacAlgSHA1); length = Int(CC_SHA1_DIGEST_LENGTH)
        case "sha384": ccAlgo = CCHmacAlgorithm(kCCHmacAlgSHA384); length = Int(CC_SHA384_DIGEST_LENGTH)
        case "sha512": ccAlgo = CCHmacAlgorithm(kCCHmacAlgSHA512); length = Int(CC_SHA512_DIGEST_LENGTH)
        default: ccAlgo = CCHmacAlgorithm(kCCHmacAlgSHA256); length = Int(CC_SHA256_DIGEST_LENGTH)
        }
        var out = [UInt8](repeating: 0, count: length)
        key.withUnsafeBytes { k in
            data.withUnsafeBytes { d in
                CCHmac(ccAlgo, k.baseAddress, key.count,
                       d.baseAddress, data.count, &out)
            }
        }
        return out
    }

    /// AES/DES/3DES:mode ecb/cbc,padding pkcs7/none。
    static func cipher(encrypt: Bool, algorithm: CCAlgorithm,
                       key: [UInt8], data: [UInt8],
                       options: IDMJSON) -> [UInt8] {
        let mode = (options["mode"] as? String) ?? "cbc"
        var ccOptions = CCOptions(0)
        if mode == "ecb" { ccOptions |= CCOptions(kCCOptionECBMode) }
        let padding = options["padding"]
        let noPad = (padding as? Bool) == false
            || (padding as? String) == "none"
        if !noPad { ccOptions |= CCOptions(kCCOptionPKCS7Padding) }
        var iv: [UInt8] = []
        if let ivValue = options["iv"] {
            if let s = ivValue as? String { iv = [UInt8](s.utf8) }
            else if let arr = ivValue as? [Any] {
                iv = arr.compactMap { ($0 as? NSNumber)?.uint8Value }
            } else if let dict = ivValue as? IDMJSON,
                      let b64 = dict["base64"] as? String {
                iv = [UInt8](Data(base64Encoded: b64) ?? Data())
            } else if let dict = ivValue as? IDMJSON,
                      let hex = dict["hex"] as? String {
                iv = hexDecode(hex)
            }
        }
        var out = [UInt8](repeating: 0, count: data.count + 64)
        var moved = 0
        let status = key.withUnsafeBytes { k in
            data.withUnsafeBytes { d in
                iv.withUnsafeBytes { v in
                    CCCrypt(encrypt ? CCOperation(kCCEncrypt)
                                    : CCOperation(kCCDecrypt),
                            algorithm, ccOptions,
                            k.baseAddress, key.count,
                            iv.isEmpty ? nil : v.baseAddress,
                            d.baseAddress, data.count,
                            &out, out.count, &moved)
                }
            }
        }
        guard status == kCCSuccess else { return [] }
        return Array(out.prefix(moved))
    }

    static func rsaEncrypt(data: [UInt8], publicKey: String,
                           options: IDMJSON) -> [UInt8] {
        // PEM 公钥(SecKey)pkcs1/oaep;裸模数 hex + none 暂不支持,
        // 返回空让插件走失败分支,不假装成功。
        let pem = publicKey
            .replacingOccurrences(of: "-----BEGIN PUBLIC KEY-----", with: "")
            .replacingOccurrences(of: "-----END PUBLIC KEY-----", with: "")
            .replacingOccurrences(of: "-----BEGIN RSA PUBLIC KEY-----", with: "")
            .replacingOccurrences(of: "-----END RSA PUBLIC KEY-----", with: "")
            .components(separatedBy: .whitespacesAndNewlines).joined()
        guard let keyData = Data(base64Encoded: pem) else { return [] }
        let attrs: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass as String: kSecAttrKeyClassPublic]
        guard let key = SecKeyCreateWithData(
            keyData as CFData, attrs as CFDictionary, nil) else { return [] }
        let padding = (options["padding"] as? String) ?? "pkcs1"
        let algo: SecKeyAlgorithm = padding.hasPrefix("oaep")
            ? .rsaEncryptionOAEPSHA256 : .rsaEncryptionPKCS1
        guard SecKeyIsAlgorithmSupported(key, .encrypt, algo),
              let out = SecKeyCreateEncryptedData(
                key, algo, Data(data) as CFData, nil) else { return [] }
        return [UInt8](out as Data)
    }

    @MainActor
    static func table(runtime: IDMPluginRuntime) -> IDMJSON {
        func hashFn(_ algo: String) -> @convention(block) (JSValue, JSValue) -> Any {
            { data, enc in
                runtime.encodeBytes(
                    digest(algo, runtime.bytes(from: data)),
                    encoding: enc.isUndefined ? "hex" : enc.toString())
            }
        }
        func cipherTable(_ algo: CCAlgorithm) -> IDMJSON {
            [
                "encrypt": { (data: JSValue, key: JSValue, opts: JSValue) -> Any in
                    let o = opts.isUndefined ? [:]
                        : (opts.toObject() as? IDMJSON ?? [:])
                    return runtime.encodeBytes(
                        cipher(encrypt: true, algorithm: algo,
                               key: runtime.bytes(from: key),
                               data: runtime.bytes(from: data), options: o),
                        encoding: o["output"] as? String)
                } as @convention(block) (JSValue, JSValue, JSValue) -> Any,
                "decrypt": { (data: JSValue, key: JSValue, opts: JSValue) -> Any in
                    let o = opts.isUndefined ? [:]
                        : (opts.toObject() as? IDMJSON ?? [:])
                    return runtime.encodeBytes(
                        cipher(encrypt: false, algorithm: algo,
                               key: runtime.bytes(from: key),
                               data: runtime.bytes(from: data), options: o),
                        encoding: o["output"] as? String)
                } as @convention(block) (JSValue, JSValue, JSValue) -> Any,
            ]
        }
        return [
            "md5": hashFn("md5"), "sha1": hashFn("sha1"),
            "sha256": hashFn("sha256"), "sha512": hashFn("sha512"),
            "hash": { (algo: String, data: JSValue, enc: JSValue) -> Any in
                runtime.encodeBytes(
                    digest(algo, runtime.bytes(from: data)),
                    encoding: enc.isUndefined ? "hex" : enc.toString())
            } as @convention(block) (String, JSValue, JSValue) -> Any,
            "hmac": { (algo: String, key: JSValue, data: JSValue, enc: JSValue) -> Any in
                runtime.encodeBytes(
                    hmac(algo, key: runtime.bytes(from: key),
                         data: runtime.bytes(from: data)),
                    encoding: enc.isUndefined ? "hex" : enc.toString())
            } as @convention(block) (String, JSValue, JSValue, JSValue) -> Any,
            "aes": cipherTable(CCAlgorithm(kCCAlgorithmAES)),
            "des": cipherTable(CCAlgorithm(kCCAlgorithmDES)),
            "tripleDes": cipherTable(CCAlgorithm(kCCAlgorithm3DES)),
            "rsa": [
                "encrypt": { (data: JSValue, key: String, opts: JSValue) -> Any in
                    let o = opts.isUndefined ? [:]
                        : (opts.toObject() as? IDMJSON ?? [:])
                    return runtime.encodeBytes(
                        rsaEncrypt(data: runtime.bytes(from: data),
                                   publicKey: key, options: o),
                        encoding: o["output"] as? String)
                } as @convention(block) (JSValue, String, JSValue) -> Any,
            ],
            "randomBytes": { (count: Int) -> JSValue in
                var bytes = [UInt8](repeating: 0, count: max(count, 0))
                _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
                return runtime.bytesValue(bytes)
            } as @convention(block) (Int) -> JSValue,
            "uuid": { UUID().uuidString.lowercased() }
                as @convention(block) () -> String,
        ]
    }
}

enum IDMCodec {
    @MainActor
    static func table(runtime: IDMPluginRuntime) -> IDMJSON {
        [
            "utf8": [
                "encode": { (s: String) -> JSValue in
                    runtime.bytesValue([UInt8](s.utf8))
                } as @convention(block) (String) -> JSValue,
                "decode": { (v: JSValue) -> String in
                    String(bytes: runtime.bytes(from: v),
                           encoding: .utf8) ?? ""
                } as @convention(block) (JSValue) -> String,
            ],
            "base64": [
                "encode": { (v: JSValue) -> String in
                    Data(runtime.bytes(from: v)).base64EncodedString()
                } as @convention(block) (JSValue) -> String,
                "decode": { (s: String) -> JSValue in
                    runtime.bytesValue(
                        [UInt8](Data(base64Encoded: s) ?? Data()))
                } as @convention(block) (String) -> JSValue,
            ],
            "hex": [
                "encode": { (v: JSValue) -> String in
                    IDMCrypto.hexEncode(runtime.bytes(from: v))
                } as @convention(block) (JSValue) -> String,
                "decode": { (s: String) -> JSValue in
                    runtime.bytesValue(IDMCrypto.hexDecode(s))
                } as @convention(block) (String) -> JSValue,
            ],
            "latin1": [
                "encode": { (s: String) -> JSValue in
                    runtime.bytesValue(s.unicodeScalars.map {
                        UInt8($0.value & 0xff)
                    })
                } as @convention(block) (String) -> JSValue,
                "decode": { (v: JSValue) -> String in
                    String(bytes: runtime.bytes(from: v),
                           encoding: .isoLatin1) ?? ""
                } as @convention(block) (JSValue) -> String,
            ],
            "zlib": [
                "inflate": { (v: JSValue) -> JSValue in
                    let data = Data(runtime.bytes(from: v))
                    // zlib 头 2 字节跳过后 raw deflate;裸流直接解。
                    let raw = data.count > 2
                        ? IDMZipReader.inflate(data.dropFirst(2))
                        : nil
                    return runtime.bytesValue(
                        [UInt8](raw ?? IDMZipReader.inflate(data) ?? Data()))
                } as @convention(block) (JSValue) -> JSValue,
                "deflate": { (v: JSValue) -> JSValue in
                    runtime.bytesValue(deflate(runtime.bytes(from: v)))
                } as @convention(block) (JSValue) -> JSValue,
            ],
            "gzip": [
                "decompress": { (v: JSValue) -> JSValue in
                    let data = Data(runtime.bytes(from: v))
                    // gzip 头至少 10 字节,尾 8 字节 CRC+长度。
                    guard data.count > 18 else {
                        return runtime.bytesValue([])
                    }
                    let body = data.dropFirst(10).dropLast(8)
                    return runtime.bytesValue(
                        [UInt8](IDMZipReader.inflate(Data(body)) ?? Data()))
                } as @convention(block) (JSValue) -> JSValue,
                "compress": { (v: JSValue) -> JSValue in
                    runtime.bytesValue(deflate(runtime.bytes(from: v)))
                } as @convention(block) (JSValue) -> JSValue,
            ],
            "concat": { (parts: JSValue) -> JSValue in
                var out: [UInt8] = []
                if let arr = parts.toArray() {
                    for part in arr {
                        if let s = part as? String {
                            out += [UInt8](s.utf8)
                        } else if let nums = part as? [Any] {
                            out += nums.compactMap {
                                ($0 as? NSNumber)?.uint8Value
                            }
                        }
                    }
                }
                return runtime.bytesValue(out)
            } as @convention(block) (JSValue) -> JSValue,
        ]
    }

    static func deflate(_ bytes: [UInt8]) -> [UInt8] {
        var dst = [UInt8](repeating: 0, count: bytes.count + 64)
        let dstCount = dst.count
        let srcCount = bytes.count
        let written = bytes.withUnsafeBufferPointer { src in
            dst.withUnsafeMutableBufferPointer { d in
                compression_encode_buffer(
                    d.baseAddress!, dstCount,
                    src.baseAddress!, srcCount,
                    nil, COMPRESSION_ZLIB)
            }
        }
        return written > 0 ? Array(dst.prefix(written)) : []
    }
}

/// 歌词解密:qrc/krc 暂未实现(需专用算法),明示空串让插件回退
/// 普通 LRC,不假装解出。后续按需补。
enum IDMLyricDecrypt {
    static func decrypt(scheme: String, payload: String) -> String {
        // KRC:base64 -> "krc1" 头 -> 固定密钥 XOR -> zlib 解压。
        // QRC 加密载荷不实现:返回空串,插件自带明文 LRC 兜底。
        guard scheme.lowercased() == "krc",
              let data = Data(base64Encoded: payload),
              data.count > 4,
              String(bytes: data.prefix(4), encoding: .ascii) == "krc1"
        else {
            IDMHostLog.warn(
                "music.lyric 解密不支持 scheme=\(scheme) "
                + "payloadBytes=\(payload.utf8.count) webui.music")
            return ""
        }
        let key: [UInt8] = [0x40, 0x47, 0x61, 0x77, 0x5e, 0x32, 0x74,
                            0x47, 0x51, 0x36, 0x31, 0x2d, 0xce, 0xd2,
                            0x6e, 0x69]
        let body = [UInt8](data.dropFirst(4)).enumerated().map {
            $0.element ^ key[$0.offset % key.count]
        }
        // XOR 后是 zlib 流(78 xx 头+adler 尾),裸 deflate 剥头。
        let stream = body.first == 0x78 ? Array(body.dropFirst(2)) : body
        guard let plain = IDMZipReader.inflate(Data(stream)) else {
            IDMHostLog.warn(
                "music.lyric 解密失败 scheme=krc stage=inflate "
                + "payloadBytes=\(payload.utf8.count) webui.music")
            return ""
        }
        let text = String(bytes: plain, encoding: .utf8) ?? ""
        if text.isEmpty {
            IDMHostLog.warn(
                "music.lyric 解密失败 scheme=krc stage=utf8 "
                + "plainBytes=\(plain.count) webui.music")
        } else {
            IDMHostLog.info(
                "music.lyric 解密成功 scheme=krc "
                + "chars=\(text.count) webui.music")
        }
        return text
    }
}
