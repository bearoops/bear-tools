//
//  QRCodeParseTests.swift
//  BearToolsTests
//

import Foundation
import CoreImage
import Testing
@testable import BearTools

struct QRCodeParseTests {

    /// 把空格分隔的二进制串拼成 Data，末尾补 0 到字节边界。
    private func makePayload(_ bitString: String) -> Data {
        let bits = bitString.components(separatedBy: .whitespacesAndNewlines).joined()
        var padded = bits
        while padded.count % 8 != 0 {
            padded.append("0")
        }
        var data = Data()
        var index = padded.startIndex
        while index < padded.endIndex {
            let next = padded.index(index, offsetBy: 8)
            let byte = UInt8(padded[index..<next], radix: 2) ?? 0
            data.append(byte)
            index = next
        }
        return data
    }

    private func descriptor(_ bitString: String, version: Int = 1) -> CIQRCodeDescriptor {
        CIQRCodeDescriptor(
            payload: makePayload(bitString),
            symbolVersion: version,
            maskPattern: 0,
            errorCorrectionLevel: .levelQ
        )!
    }

    // MARK: - Numeric

    @Test func numericThreeDigitGroups() throws {
        // 计数 6，按 3+3 分组：123→0001111011, 456→0111001000
        let bits = "0001 0000000110 0001111011 0111001000 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .ascii) == "123456")
    }

    @Test func numericTwoDigitRemainder() throws {
        // 计数 2 → 7 bit：45 → 0101101
        let bits = "0001 0000000010 0101101 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .ascii) == "45")
    }

    @Test func numericSingleDigitRemainder() throws {
        // 计数 1 → 4 bit：6 → 0110
        let bits = "0001 0000000001 0110 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .ascii) == "6")
    }

    @Test func numericInvalidGroupThrows() {
        // 单个数字用 4 bit 最大合法为 9 (1001)，1111 = 15 非法
        let bits = "0001 0000000001 1111 0000"
        #expect(throws: QRCodeParser.Error.invalidNumericValue(15)) {
            var parser = try QRCodeParser(descriptor: descriptor(bits))
            let _ = try parser.parseResult()
        }
    }

    // MARK: - Alphanumeric

    @Test func alphanumericHelloWorld() throws {
        // Thonky 教程标准向量：HELLO WORLD, version 1-Q
        let bits = """
        0010 000001011
        01100001011 01111000110 10001011100 10110111000 10011010100 001101
        0000
        """
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .ascii) == "HELLO WORLD")
    }

    @Test func alphanumericSingleRemainder() throws {
        // "AC-" : A=10, C=12 → 45*10+12=462 (11bit)；'-'=41 (6bit)
        let bits = "0010 000000011 00111001110 101001 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .ascii) == "AC-")
    }

    // MARK: - Byte

    @Test func byteModePreservesRawBytes() throws {
        // 模式 0100 · 计数 3 (8 bit) · 0x41 0x42 0x00 · 终止
        let bits = "0100 00000011 01000001 01000010 00000000 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(result == Data([0x41, 0x42, 0x00]))
    }

    @Test func byteModeWithVersion10Uses16BitCount() throws {
        // v10 byte 模式计数为 16 bit
        let bits = "0100 0000000000000010 01000001 01000010 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits, version: 10))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .ascii) == "AB")
    }

    @Test func byteModeGBKBytesRemainUntouched() throws {
        // "中文" 的 GBK 编码 0xD6D0 0xCEC4，原样输出供调用方按 GBK 解码
        let bits = "0100 00000100 11010110 11010000 11001110 11000100 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(result == Data([0xD6, 0xD0, 0xCE, 0xC4]))
        let gb18030 = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        ))
        #expect(String(data: result, encoding: gb18030) == "中文")
    }

    // MARK: - Kanji

    @Test func kanjiModeDecodesShiftJISToUTF8() throws {
        // Thonky 教程向量：茗荷 → 0x1AAA (13bit) + 0x0697 (13bit)
        let bits = "1000 00000010 1101010101010 0011010010111 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .utf8) == "茗荷")
    }

    // MARK: - 多段与控制模式

    @Test func multipleSegmentsAreConcatenated() throws {
        // Byte("A") + Numeric("23") + 终止
        let bits = "0100 00000001 01000001 0001 0000000010 0010111 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .ascii) == "A23")
    }

    @Test func eciAndFNC1SegmentsAreSkipped() throws {
        // ECI 000026 (UTF-8, 8bit) + FNC1首位 + Byte("A") + 终止
        let bits = "0111 00011010 0101 0100 00000001 01000001 0000"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .ascii) == "A")
    }

    // MARK: - 边界与错误

    @Test func terminatorStopsBeforePadBytes() throws {
        // Byte("A") + 0000 终止 + 0xEC 0x11 填充
        let bits = "0100 00000001 01000001 0000 11101100 00010001"
        var parser = try QRCodeParser(descriptor: descriptor(bits))
        let result = try parser.parseResult()
        #expect(String(data: result, encoding: .ascii) == "A")
    }

    @Test func emptyPayloadThrows() {
        let d = CIQRCodeDescriptor(
            payload: Data(),
            symbolVersion: 1,
            maskPattern: 0,
            errorCorrectionLevel: .levelQ
        )!
        #expect(throws: QRCodeParser.Error.emptyPayload) {
            var parser = try QRCodeParser(descriptor: d)
            let _ = try parser.parseResult()
        }
    }

    /// CIQRCodeDescriptor 对非法 symbolVersion 会返回 nil，用子类构造越界版本以覆盖防御分支。
    private final class OutOfRangeDescriptor: CIQRCodeDescriptor {
        private let fakeVersion: Int
        init(payload: Data, version: Int) {
            self.fakeVersion = version
            super.init(
                payload: payload,
                symbolVersion: 1,
                maskPattern: 0,
                errorCorrectionLevel: .levelQ
            )!
        }
        override var symbolVersion: Int { fakeVersion }
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    }

    @Test func invalidVersionThrows() {
        let d = OutOfRangeDescriptor(
            payload: makePayload("0100 00000001 01000001 0000"),
            version: 41
        )
        #expect(throws: QRCodeParser.Error.invalidVersion(41)) {
            var parser = try QRCodeParser(descriptor: d)
            let _ = try parser.parseResult()
        }
    }

    @Test func truncatedPayloadThrows() {
        // 声明 5 字节但只有 1 字节数据
        let bits = "0100 00000101 01000001"
        #expect(throws: QRCodeParser.Error.insufficientBits) {
            var parser = try QRCodeParser(descriptor: descriptor(bits))
            let _ = try parser.parseResult()
        }
    }
}
