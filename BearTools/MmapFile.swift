//
//  MmapFile.swift
//  BearTools
//

import Foundation
import Darwin

/// 基于 mmap 的固定上限日志文件写入器。
///
/// 写入退化为 `memcpy` + 偏移量推进，按页累积后以 `MS_ASYNC` 批量回写；
/// 文件写满即返回实际写入字节数，由调用方决定滚动新建文件。
/// 上传前应调用 `close(sync: true)` 强制落盘。
///
/// 注意：本类不依赖 UIKit，也不监听 App 生命周期通知，
/// 由调用方在合适时机（如上传前、App 终止前）显式关闭。
/// 类内部用锁保证线程安全，不要求外部串行队列。
public final class MmapFile {

    public enum Error: Swift.Error, Equatable {
        case invalidPath
        case createDirectoryFailed
        case openFailed(Int32)
        case statFailed(Int32)
        case fileTooLarge
        case mmapFailed(Int32)
        case truncateFailed(Int32)
        case alreadyClosed
    }

    /// 文件路径
    public let filePath: String
    /// 映射总长度，亦即单文件上限（字节）
    public let maxSize: Int
    /// 系统页大小
    public let pageSize: Int

    /// 当前已写入字节数，等于文件逻辑长度
    public var dataOffset: Int {
        lock.lock()
        defer { lock.unlock() }
        return _dataOffset
    }

    private let lock = NSLock()
    private var _buffer: UnsafeMutableRawPointer?
    private var _dataOffset: Int = 0
    private var _syncedPages: Int = 0
    private var _fd: Int32 = -1

    /// - Parameters:
    ///   - filePath: 日志文件路径，父目录不存在时自动创建
    ///   - maxSize: 单文件上限，默认 1MB
    public init(filePath: String, maxSize: Int = 1024 * 1024) throws {
        guard !filePath.isEmpty, maxSize > 0 else {
            throw Error.invalidPath
        }
        self.filePath = filePath
        self.maxSize = maxSize
        self.pageSize = Int(sysconf(_SC_PAGESIZE))

        let parent = (filePath as NSString).deletingLastPathComponent
        if !parent.isEmpty {
            do {
                try FileManager.default.createDirectory(
                    atPath: parent,
                    withIntermediateDirectories: true
                )
            } catch {
                throw Error.createDirectoryFailed
            }
        }

        let fd = filePath.withCString { open($0, O_RDWR | O_CREAT, mode_t(0o660)) }
        guard fd != -1 else { throw Error.openFailed(errno) }

        var statBuf = stat()
        guard fstat(fd, &statBuf) == 0 else {
            let code = errno
            _ = Darwin.close(fd)
            throw Error.statFailed(code)
        }

        let currentSize = Int(statBuf.st_size)
        guard currentSize < maxSize else {
            _ = Darwin.close(fd)
            throw Error.fileTooLarge
        }

        let ptr = mmap(nil, maxSize, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0)
        // mmap 失败返回 MAP_FAILED，即 (void *)-1，Swift 中不是 nil
        guard let ptr, Int(bitPattern: ptr) != -1 else {
            let code = errno
            _ = Darwin.close(fd)
            throw Error.mmapFailed(code)
        }

        _fd = fd
        _buffer = ptr
        // 续写已有文件
        _dataOffset = currentSize
        _syncedPages = 0
    }

    deinit {
        close(sync: false)
    }

    /// 追加写入数据。
    /// - Returns: 实际写入字节数；小于 `data.count` 表示文件已写满，
    ///            调用方应关闭当前文件并滚动新建后继续写入剩余部分。
    @discardableResult
    public func write(data: Data) throws -> Int {
        lock.lock()
        defer { lock.unlock() }

        guard let buffer = _buffer else { throw Error.alreadyClosed }
        guard !data.isEmpty else { return 0 }

        let targetSize = min(_dataOffset + data.count, maxSize)
        let writeSize = min(data.count, maxSize - _dataOffset)
        guard writeSize > 0 else { return 0 }

        // 先扩展文件再写入映射区：访问超出文件末尾的映射页会触发 SIGBUS
        guard ftruncate(_fd, off_t(targetSize)) == 0 else {
            throw Error.truncateFailed(errno)
        }

        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            buffer.advanced(by: _dataOffset).copyMemory(from: base, byteCount: writeSize)
        }
        _dataOffset += writeSize

        // 累积超过一页才发起一次 MS_ASYNC，摊薄回写调用且不阻塞写入线程
        let syncedBytes = _syncedPages * pageSize
        let unsyncedBytes = _dataOffset - syncedBytes
        if unsyncedBytes > pageSize {
            let addr = buffer.advanced(by: syncedBytes)
            if msync(addr, unsyncedBytes, MS_ASYNC) == 0 {
                _syncedPages = _dataOffset / pageSize
            }
        }
        return writeSize
    }

    /// 读取已写入内容。用 `_dataOffset` 限定长度，避免 C 字符串无界扫描。
    public func readContent() -> String? {
        lock.lock()
        defer { lock.unlock() }

        guard let buffer = _buffer, _dataOffset > 0 else { return nil }
        let bytes = UnsafeRawBufferPointer(start: buffer, count: _dataOffset)
        return String(bytes: bytes, encoding: .utf8)
    }

    /// 同步未落盘的尾部页并解除映射。
    /// - Parameter sync: `true` 用 `MS_SYNC` 阻塞至落盘（上传前使用）；
    ///                   `false` 用 `MS_ASYNC` 仅排队回写（滚动 / 退出路径使用）。
    public func close(sync: Bool = true) {
        lock.lock()
        defer { lock.unlock() }
        guard let buffer = _buffer else { return }

        let syncedBytes = _syncedPages * pageSize
        let remaining = _dataOffset - syncedBytes
        if remaining > 0 {
            _ = msync(buffer.advanced(by: syncedBytes), remaining, sync ? MS_SYNC : MS_ASYNC)
        }
        _ = munmap(buffer, maxSize)
        _buffer = nil
        if _fd != -1 {
            _ = Darwin.close(_fd)
            _fd = -1
        }
    }
}
