//
//  QRCodeParser.swift
//  BearTools
//
//  Created by issuser on 2026/12/24.
//

import Foundation
import CoreImage

public enum QRCodeDecodeError: Error, Equatable {
    case emptyPayload
    case invalidVersion(Int)
    case invalidMode(UInt64)
    case insufficientBits
    case invalidNumericValue(UInt64)
    case invalidAlphanumericValue(UInt64)
}

/// 从任意 bit 偏移按 MSB 优先读取任意长度比特。
private struct QRBitReader {
    private let bytes: [UInt8]
    private var bitOffset = 0

    init(_ data: Data) {
        self.bytes = [UInt8](data)
    }

    var remaining: Int {
        bytes.count * 8 - bitOffset
    }

    mutating func readBits(_ count: Int) throws -> UInt64 {
        guard count >= 0, count <= 64, count <= remaining else {
            throw QRCodeDecodeError.insufficientBits
        }
        var value: UInt64 = 0
        for _ in 0..<count {
            let byteIndex = bitOffset >> 3
            let bitIndex = 7 - (bitOffset & 7)
            value = (value << 1) | UInt64((bytes[byteIndex] >> bitIndex) & 1)
            bitOffset += 1
        }
        return value
    }
}

extension CIQRCodeDescriptor: BearToolsCompatible {}
extension BearToolsWrapper where Base: CIQRCodeDescriptor {

    /// 从 `errorCorrectedPayload` 还原二维码的内容数据。
    ///
    /// Core Image 的 `errorCorrectedPayload` 已完成去交织，回到 ISO/IEC 18004
    /// 「Bitstream to codeword conversion」之后的字节序列，因此可直接按比特流解析：
    /// 4 bit 模式指示符 → 字符计数指示符（位数由 `symbolVersion` 决定）→ 模式数据，
    /// 循环至终止符 `0000` 或比特耗尽。编码规则参考
    /// https://www.thonky.com/qr-code-tutorial/data-encoding
    ///
    /// - Note: Byte 模式原样输出原始字节，便于调用方按 GBK / GB18030 / UTF-8 重新解码；
    ///   Numeric / Alphanumeric 输出 ASCII，Kanji 由 13 bit 还原 Shift-JIS 后转 UTF-8。
    public func parseResult() throws -> Data {
        let payload = base.errorCorrectedPayload
        guard !payload.isEmpty else {
            throw QRCodeDecodeError.emptyPayload
        }
        let version = base.symbolVersion
        guard (1...40).contains(version) else {
            throw QRCodeDecodeError.invalidVersion(version)
        }

        var reader = QRBitReader(payload)
        var result = Data()

        while reader.remaining >= 4 {
            let mode = try reader.readBits(4)
            switch mode {
            case 0: // 终止符
                return result
            case 1: // Numeric
                let count = try reader.readBits(Self.characterCountBits(version: version, mode: mode))
                try Self.decodeNumeric(count: Int(count), reader: &reader, into: &result)
            case 2: // Alphanumeric
                let count = try reader.readBits(Self.characterCountBits(version: version, mode: mode))
                try Self.decodeAlphanumeric(count: Int(count), reader: &reader, into: &result)
            case 4: // Byte
                let count = try reader.readBits(Self.characterCountBits(version: version, mode: mode))
                guard count <= UInt64(reader.remaining / 8) else {
                    throw QRCodeDecodeError.insufficientBits
                }
                for _ in 0..<count {
                    result.append(UInt8(try reader.readBits(8)))
                }
            case 8: // Kanji
                let count = try reader.readBits(Self.characterCountBits(version: version, mode: mode))
                try Self.decodeKanji(count: Int(count), reader: &reader, into: &result)
            case 7: // ECI：8 / 16 / 24 bit 字符集标识，跳过（Byte 模式仍返回原始字节）
                let first = try reader.readBits(1)
                if first == 0 {
                    _ = try reader.readBits(7)
                } else if try reader.readBits(1) == 0 {
                    _ = try reader.readBits(14)
                } else {
                    _ = try reader.readBits(21)
                }
            case 5: // FNC1 首位，无附加字段
                break
            case 9: // FNC1 次位 + 8 bit 应用标识
                _ = try reader.readBits(8)
            case 3: // 结构化追加：序号 4 + 校验 4 + 总数 4
                _ = try reader.readBits(12)
            default:
                throw QRCodeDecodeError.invalidMode(mode)
            }
        }
        return result
    }

    // 字符计数指示符位数随版本分档（ISO/IEC 18004 Table 3）
    private static func characterCountBits(version: Int, mode: UInt64) throws -> Int {
        let group: Int
        switch version {
        case 1...9: group = 0
        case 10...26: group = 1
        case 27...40: group = 2
        default: throw QRCodeDecodeError.invalidVersion(version)
        }
        switch mode {
        case 1: return [10, 12, 14][group] // Numeric
        case 2: return [9, 11, 13][group]  // Alphanumeric
        case 4: return [8, 16, 16][group]  // Byte
        case 8: return [8, 10, 12][group]  // Kanji
        default: throw QRCodeDecodeError.invalidMode(mode)
        }
    }

    // 3 位 → 10 bit，2 位 → 7 bit，1 位 → 4 bit
    private static func decodeNumeric(
        count: Int,
        reader: inout QRBitReader,
        into result: inout Data
    ) throws {
        var handled = 0
        while handled < count {
            let group = min(3, count - handled)
            let bits = group == 3 ? 10 : (group == 2 ? 7 : 4)
            let limit: UInt64 = group == 3 ? 1000 : (group == 2 ? 100 : 10)
            let value = try reader.readBits(bits)
            guard value < limit else {
                throw QRCodeDecodeError.invalidNumericValue(value)
            }
            switch group {
            case 3:
                result.append(UInt8(48 + value / 100))
                result.append(UInt8(48 + (value / 10) % 10))
                result.append(UInt8(48 + value % 10))
            case 2:
                result.append(UInt8(48 + value / 10))
                result.append(UInt8(48 + value % 10))
            default:
                result.append(UInt8(48 + value))
            }
            handled += group
        }
    }

    // 2 字符 → 11 bit (45 * a + b)，1 字符 → 6 bit
    private static func decodeAlphanumeric(
        count: Int,
        reader: inout QRBitReader,
        into result: inout Data
    ) throws {
        let table = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:")
        var handled = 0
        while handled < count {
            if count - handled >= 2 {
                let value = try reader.readBits(11)
                guard value < 45 * 45 else {
                    throw QRCodeDecodeError.invalidAlphanumericValue(value)
                }
                result.append(UInt8(table[Int(value / 45)].asciiValue!))
                result.append(UInt8(table[Int(value % 45)].asciiValue!))
                handled += 2
            } else {
                let value = try reader.readBits(6)
                guard value < 45 else {
                    throw QRCodeDecodeError.invalidAlphanumericValue(value)
                }
                result.append(UInt8(table[Int(value)].asciiValue!))
                handled += 1
            }
        }
    }

    // 13 bit → Shift-JIS 双字节：msb = v / 0xC0, lsb = v % 0xC0
    private static func decodeKanji(
        count: Int,
        reader: inout QRBitReader,
        into result: inout Data
    ) throws {
        for _ in 0..<count {
            let value = try reader.readBits(13)
            let msb = value / 0xC0
            let lsb = value % 0xC0
            let base: UInt64 = msb < 0x1F ? 0x8140 : 0xC140
            let sjis = UInt16(base + (msb << 8) + lsb)
            let raw = Data([UInt8(sjis >> 8), UInt8(sjis & 0xFF)])
            if let text = String(data: raw, encoding: .shiftJIS),
               let utf8 = text.data(using: .utf8) {
                result.append(utf8)
            } else {
                result.append(raw)
            }
        }
    }

}
