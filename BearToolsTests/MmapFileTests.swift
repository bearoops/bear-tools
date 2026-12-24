//
//  MmapFileTests.swift
//  BearToolsTests
//

import Foundation
import Testing
@testable import BearTools

struct MmapFileTests {

    private func makeTempPath() -> String {
        NSTemporaryDirectory()
            + "BearToolsMmapTests_"
            + UUID().uuidString
            + ".log"
    }

    private func remove(_ path: String) {
        try? FileManager.default.removeItem(atPath: path)
    }

    // MARK: - 初始化

    @Test func initRejectsInvalidArguments() {
        #expect(throws: MmapFile.Error.invalidPath) {
            try MmapFile(filePath: "", maxSize: 100)
        }
        #expect(throws: MmapFile.Error.invalidPath) {
            try MmapFile(filePath: makeTempPath(), maxSize: 0)
        }
    }

    @Test func initCreatesParentDirectory() throws {
        let dir = NSTemporaryDirectory() + "BearToolsMmap_\(UUID().uuidString)/nested"
        let path = dir + "/test.log"
        defer { try? FileManager.default.removeItem(atPath: (dir as NSString).deletingLastPathComponent) }

        let file = try MmapFile(filePath: path, maxSize: 1024)
        #expect(FileManager.default.fileExists(atPath: dir))
        #expect(file.pageSize > 0)
        #expect(file.dataOffset == 0)
        file.close()
    }

    // MARK: - 读写

    @Test func appendAndReadContent() throws {
        let path = makeTempPath()
        defer { remove(path) }

        let file = try MmapFile(filePath: path, maxSize: 1024)
        let first = try file.write(data: Data("hello ".utf8))
        let second = try file.write(data: Data("world".utf8))
        #expect(first == 6)
        #expect(second == 5)
        #expect(file.dataOffset == 11)
        #expect(file.readContent() == "hello world")
        file.close(sync: true)
    }

    @Test func readUTF8ContentWithoutNullTerminator() throws {
        let path = makeTempPath()
        defer { remove(path) }

        let file = try MmapFile(filePath: path, maxSize: 1024)
        let text = "日志中文测试 🔍"
        _ = try file.write(data: Data(text.utf8))
        #expect(file.readContent() == text)
        file.close()
    }

    @Test func emptyDataWriteReturnsZero() throws {
        let path = makeTempPath()
        defer { remove(path) }

        let file = try MmapFile(filePath: path, maxSize: 1024)
        #expect(try file.write(data: Data()) == 0)
        #expect(file.dataOffset == 0)
        #expect(file.readContent() == nil)
        file.close()
    }

    // MARK: - 容量边界

    @Test func writeBeyondLimitReturnsRemainingCapacity() throws {
        let path = makeTempPath()
        defer { remove(path) }

        let file = try MmapFile(filePath: path, maxSize: 100)
        _ = try file.write(data: Data("abc".utf8))
        let written = try file.write(data: Data(repeating: UInt8(ascii: "x"), count: 200))
        #expect(written == 97)
        #expect(file.dataOffset == 100)
        #expect(file.readContent()?.count == 100)

        // 写满后再写返回 0
        #expect(try file.write(data: Data("z".utf8)) == 0)
        file.close(sync: true)
    }

    @Test func reopenFullFileThrowsFileTooLarge() throws {
        let path = makeTempPath()
        defer { remove(path) }

        let file = try MmapFile(filePath: path, maxSize: 64)
        _ = try file.write(data: Data(repeating: UInt8(ascii: "a"), count: 64))
        file.close(sync: true)

        #expect(throws: MmapFile.Error.fileTooLarge) {
            try MmapFile(filePath: path, maxSize: 64)
        }
    }

    // MARK: - 续写

    @Test func reopenPartialFileResumesFromExistingOffset() throws {
        let path = makeTempPath()
        defer { remove(path) }

        do {
            let file = try MmapFile(filePath: path, maxSize: 100)
            _ = try file.write(data: Data("abc".utf8))
            file.close(sync: true)
        }

        let resumed = try MmapFile(filePath: path, maxSize: 100)
        #expect(resumed.dataOffset == 3)
        _ = try resumed.write(data: Data("def".utf8))
        #expect(resumed.readContent() == "abcdef")
        resumed.close(sync: true)
    }

    // MARK: - 关闭状态

    @Test func writeAfterCloseThrows() throws {
        let path = makeTempPath()
        defer { remove(path) }

        let file = try MmapFile(filePath: path, maxSize: 100)
        file.close(sync: true)
        #expect(throws: MmapFile.Error.alreadyClosed) {
            try file.write(data: Data("x".utf8))
        }
        #expect(file.readContent() == nil)
        // 重复关闭安全
        file.close(sync: false)
    }

    @Test func deinitClosesMapping() throws {
        let path = makeTempPath()
        defer { remove(path) }

        do {
            let file = try MmapFile(filePath: path, maxSize: 100)
            _ = try file.write(data: Data("transient".utf8))
        }
        let reopened = try MmapFile(filePath: path, maxSize: 100)
        #expect(reopened.readContent() == "transient")
        reopened.close()
    }

    // MARK: - 并发

    @Test func concurrentWritesAreSerialized() throws {
        let path = makeTempPath()
        defer { remove(path) }

        let file = try MmapFile(filePath: path, maxSize: 4096)
        let chunk = Data(repeating: UInt8(ascii: "a"), count: 100)
        let iterations = 20

        DispatchQueue.concurrentPerform(iterations: iterations) { _ in
            _ = try? file.write(data: chunk)
        }

        #expect(file.dataOffset == chunk.count * iterations)
        #expect(file.readContent()?.count == chunk.count * iterations)
        file.close(sync: true)
    }
}
