// .codaplugin 是 ZIP:最小读取器(stored + deflate),不引第三方库。
import Compression
import Foundation

enum IDMZipReader {
    static func unzip(_ data: Data) throws -> [String: Data] {
        let bytes = [UInt8](data)
        func u16(_ o: Int) -> Int {
            Int(bytes[o]) | Int(bytes[o + 1]) << 8
        }
        func u32(_ o: Int) -> Int {
            Int(bytes[o]) | Int(bytes[o + 1]) << 8
                | Int(bytes[o + 2]) << 16 | Int(bytes[o + 3]) << 24
        }
        // 找 End Of Central Directory(尾部注释最长 64K)。
        var eocd = -1
        var i = bytes.count - 22
        while i >= 0, bytes.count - i <= 65557 {
            if u32(i) == 0x06054b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw IDMError.message("插件包不是 zip") }
        let count = u16(eocd + 10)
        var offset = u32(eocd + 16)
        var out: [String: Data] = [:]
        for _ in 0..<count {
            guard offset + 46 <= bytes.count, u32(offset) == 0x02014b50
            else { break }
            let method = u16(offset + 10)
            let compSize = u32(offset + 20)
            let nameLen = u16(offset + 28)
            let extraLen = u16(offset + 30)
            let commentLen = u16(offset + 32)
            let localOffset = u32(offset + 42)
            guard offset + 46 + nameLen + extraLen + commentLen
                    <= bytes.count else { break }
            let name = String(bytes: bytes[(offset + 46)..<(offset + 46 + nameLen)],
                              encoding: .utf8) ?? ""
            // 本地头:数据偏移 = 头 + 名 + extra。
            guard localOffset + 30 <= bytes.count,
                  u32(localOffset) == 0x04034b50 else {
                offset += 46 + nameLen + extraLen + commentLen; continue
            }
            let dataStart = localOffset + 30
                + u16(localOffset + 26) + u16(localOffset + 28)
            let rawSize = u32(offset + 24)
            guard compSize >= 0, rawSize <= 64_000_000,
                  dataStart >= 0,
                  dataStart + compSize <= bytes.count else { break }
            let comp = Data(bytes[dataStart..<(dataStart + compSize)])
            if !name.hasSuffix("/") {
                switch method {
                case 0: out[name] = comp
                case 8:
                    if let raw = inflate(comp) { out[name] = raw }
                default: break
                }
            }
            offset += 46 + nameLen + extraLen + commentLen
        }
        guard !out.isEmpty else { throw IDMError.message("插件包为空") }
        return out
    }

    /// raw deflate 解压(Compression 框架 COMPRESSION_ZLIB 即裸 deflate)。
    static func inflate(_ data: Data) -> Data? {
        var capacity = max(data.count * 4, 65536)
        for _ in 0..<6 {
            guard capacity <= 64_000_000 else { return nil }
            var dst = Data(count: capacity)
            let written = dst.withUnsafeMutableBytes { dstPtr -> Int in
                data.withUnsafeBytes { srcPtr -> Int in
                    guard let d = dstPtr.baseAddress?
                            .assumingMemoryBound(to: UInt8.self),
                          let s = srcPtr.baseAddress?
                            .assumingMemoryBound(to: UInt8.self)
                    else { return 0 }
                    return compression_decode_buffer(
                        d, capacity, s, data.count, nil, COMPRESSION_ZLIB)
                }
            }
            if written > 0, written < capacity {
                dst.count = written; return dst
            }
            capacity *= 4
        }
        return nil
    }
}
