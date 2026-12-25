//
//  BearToolsWrapper.swift
//  BearTools
//
//  Created by issuser on 2026/11/4.
//

import CoreServices
import Security
import UniformTypeIdentifiers
import Network

public struct BearToolsWrapper<Base> {
    public let base: Base
    public init(_ base: Base) {
        self.base = base
    }
}

public protocol BearToolsCompatible {}
extension BearToolsCompatible {
    public var bear: BearToolsWrapper<Self> {
        BearToolsWrapper(self)
    }
    public static var bear: BearToolsWrapper<Self>.Type {
        BearToolsWrapper<Self>.self
    }
}

public enum BearToolsError: Error {
    case insufficientBits
}

public enum BearImageErr: Error {
    case noImage
    case sourceFailed
    case thumbnailFailed
    case destinationFailed
    case finalizeFailed
}

extension DispatchQueue: BearToolsCompatible {}
extension BearToolsWrapper where Base: DispatchQueue {
    
    public func run(work: @escaping @convention(block) () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            base.async(execute: work)
        }
    }
    
}

extension HTTPCookieStorage: BearToolsCompatible {}
extension BearToolsWrapper where Base: HTTPCookieStorage {
    
    public func cookie(for url: URL, name: String) -> HTTPCookie? {
        let cookies = base.cookies(for: url) ?? []
        for cookie in cookies {
            if cookie.name == name {
                return cookie
            }
        }
        return nil;
    }
    
}

extension FileManager: BearToolsCompatible {}
extension BearToolsWrapper where Base: FileManager {
    
    // 先删除再复制
    public func copyItem(at srcURL: URL, to dstURL: URL) throws {
        if base.fileExists(atPath: dstURL.path) {
            try base.removeItem(at: dstURL)
        }
        try base.copyItem(at: srcURL, to: dstURL)
    }
    
    // 先删除再移动
    public func moveItem(at srcURL: URL, to dstURL: URL) throws {
        if base.fileExists(atPath: dstURL.path) {
            try base.removeItem(at: dstURL)
        }
        try base.moveItem(at: srcURL, to: dstURL)
    }
    
    public func valueOfItem(at path: String, key: FileAttributeKey) -> Any? {
        do {
            let attributes = try base.attributesOfItem(atPath: path)
            return attributes[key]
        } catch {
            return nil
        }
    }
    
}

extension String: BearToolsCompatible {}
extension BearToolsWrapper where Base == String {

    /// 从可打印 ASCII 字符集（空格到 ~）中随机取 count 个字符
    public static func randomASCIIString(count: Int) -> String {
        guard count > 0 else { return "" }
        let printableASCII: [Character] = (32...126)
            .compactMap { UnicodeScalar($0) }
            .map(Character.init)
        return String((0..<count).map { _ in printableASCII.randomElement()! })
    }

    /// 从指定的字符集中随机取 count 个字符
    public static func randomString(count: Int, from characters: [Character]) -> String {
        guard count > 0, !characters.isEmpty else { return "" }
        return String((0..<count).map { _ in characters.randomElement()! })
    }
    
    public func boolValue(default: Bool = false) -> Bool {
        switch base.lowercased() {
        case "true", "yes", "y", "1":
            return true
        case "false", "no", "n", "0":
            return false
        default:
            return `default`
        }
    }
    
    public func extToMIME() -> String {
        switch base.lowercased() {
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "pdf": return "application/pdf"
        case "txt": return "text/plain"
        case "mov": return "video/quicktime"
        default: return "application/octet-stream"
        }
    }
    
}

extension Data: BearToolsCompatible {}
extension BearToolsWrapper where Base == Data {
    
    /// 生成指定长度的随机字节数据
    /// - Parameter count: 字节数，比如 AES-256 就是 32
    /// - Returns: 随机的 Data
    public static func generateAESKey(count: Int = 32) -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        let status = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        if status == errSecSuccess {
            return Data(bytes)
        } else {
            fatalError("generateAESKey error")
        }
    }
    
    // kSecAttrKeyClassPublic kSecAttrKeyClassPrivate
    public func rsaKey(class: CFString) -> SecKey? {
        // 定义公钥的 SecExternalFormat 和 SecItemType
        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass as String: `class`,
        ]
        var error: Unmanaged<CFError>?
        // 将 DER 公钥数据转换为 SecKey
        let secKey = SecKeyCreateWithData(base as CFData, attributes as CFDictionary, &error)
        if let error = error?.takeRetainedValue() {
            ToolsConfig.debugPrint("Error: \(error)")
        }
        return secKey
    }
    
}

extension URLComponents: BearToolsCompatible {}
extension BearToolsWrapper where Base == URLComponents {
    
    /**
     创建URL拆解实例
     
     支持#在?前面的情况
     */
    public static func components(urlString: String) -> URLComponents? {
        var components = URLComponents(string: urlString)
        if let fragment = components?.fragment,
            var idx = fragment.firstIndex(of: "?") {
            components?.fragment = String(fragment[..<idx])
            idx = fragment.index(after: idx)
            components?.query = String(fragment[idx...])
        }
        return components;
    }
    
    public func addQuery(_ dict: [String: String]) -> URLComponents {
        var items = base.queryItems ?? []
        for (k, v) in dict {
            items.append(URLQueryItem(name: k, value: v))
        }
        var components = base
        components.queryItems = items
        return components
    }
    
    public func queryValue(for key: String) -> String? {
        guard let items = base.queryItems else {
            return nil
        }
        for item in items where item.name == key {
            return item.value
        }
        return nil
    }
    
    public func queryDict() -> [String: String] {
        guard let items = base.queryItems else {
            return [:]
        }
        var result: [String: String] = [:]
        for item in items {
            if !item.name.isEmpty {
                result[item.name] = item.value
            }
        }
        return result
    }
    
    /**
     判断当前URL的参数是否符合匹配URL的参数
     
     @param pattern 匹配URL
     
     /payment?xxx&=aaa&a=hello+word=my&
     
     上面URL的参数会被拆分成以下4个Item：
     
     {name = xxx, value = (null)}
     
     {name = , value = aaa},
     
     {name = a, value = hello+word=my},
     
     {name = , value = (null)}
     
     @note pattern没有的参数会被忽略，没有key的参数也会被忽略。
     */
    public func queryConfirms(to pattern: URLComponents) -> Bool {
        guard let patternItems = pattern.queryItems else {
            return true
        }
        let targetMap = base.bear.queryDict()
        for patternItem in patternItems { // 只处理匹配URL有的参数
            if patternItem.name.isEmpty {
                continue // 没有key的参数会被忽略
            }
            let targetValue = targetMap[patternItem.name]
            if targetValue != nil && patternItem.value != nil {
                if targetValue != patternItem.value {
                    return false
                }
            } else if targetValue == nil && patternItem.value == nil {
                
            } else {
                return false
            }
        }
        return true
    }
    
}

extension SecKey: BearToolsCompatible {}
extension BearToolsWrapper where Base == SecKey {
    
    public var base64String: String {
        var error: Unmanaged<CFError>?
        // 1. 获取密钥的外部表示（CFData）
        guard let keyData = SecKeyCopyExternalRepresentation(base, &error) as Data? else {
            return "\(self)"
        }
        // 2. 转换为Base64字符串
        let base64String = keyData.base64EncodedString()
        return base64String
    }
    
}

extension Task: BearToolsCompatible {}
extension BearToolsWrapper where Base == Task<Never, Never> {
    
    public static func sleep(ms: UInt64) async {
        try? await Task.sleep(nanoseconds: ms * 1_000_000)
    }
    
}

extension Bundle: BearToolsCompatible {}
extension BearToolsWrapper where Base: Bundle {
    
    public var displayName: String {
        infoValue(for: .displayName)
    }
    
    public var versionString: String {
        infoValue(for: .versionString)
    }
    
    public func infoValue(for key: Key) -> String {
        if let infoDict = base.infoDictionary,
            let value = infoDict[key.rawValue] as? String {
            return value
        }
        return ""
    }
    
    public enum Key: String {
        case name = "CFBundleName"
        case displayName = "CFBundleDisplayName"
        case versionString = "CFBundleShortVersionString"
        case identifier = "CFBundleIdentifier"
        case orientations = "UISupportedInterfaceOrientations"
    }
    
    public func path(forResource name: String?,
                     ofType ext: String?,
                     inBundle bundleName: String) -> String? {
        if let path = base.path(forResource: bundleName, ofType: "bundle"),
            let bundle = Bundle(path: path) {
            return bundle.path(forResource: name, ofType: ext)
        }
        return nil
    }
    
}

extension HTTPCookie: BearToolsCompatible {}
extension BearToolsWrapper where Base: HTTPCookie {
    
    public func isMatch(url: URL) -> Bool {
        guard let host = url.host else {
            return false
        }
        return isMatch(domain: host) && isMatch(path: url.path)
    }
    
    // 域名匹配检查（支持通配符 .example.com）
    public func isMatch(domain: String) -> Bool {
        domain.hasSuffix(base.domain)
    }
    
    // RFC 6265: 路径匹配要求 urlPath 以 cookiePath 开头
    public func isMatch(path: String) -> Bool {
        // 特殊情况：根路径匹配所有
        if base.path == "/" {
            return true
        }
        // 标准化路径（去除末尾多余的 /）
        let cookiePath = base.path.hasSuffix("/") ? String(base.path.dropLast()) : base.path
        let urlPath = path.hasSuffix("/") ? String(path.dropLast()) : path
        return urlPath.hasPrefix(cookiePath)
    }
    
}

extension HTTPURLResponse: BearToolsCompatible {}
extension BearToolsWrapper where Base: HTTPURLResponse {
    
    public func fileName(default: String = "") -> String {
        let name = dispositionFileName()
        if !name.isEmpty {
            return name
        }
        if let typeStr = base.value(forHTTPHeaderField: "Content-Type"),
            let ext = MIME(typeStr)?.toExt() {
            return "\(`default`).\(ext)"
        }
        return `default`
    }
    
    public func dispositionFileName() -> String {
        guard let disposition = base.value(forHTTPHeaderField: "Content-Disposition") else {
            return ""
        }
        let items = disposition.components(separatedBy: ";")
        for item in items {
            var components = item.components(separatedBy: "=")
            let key = components.removeFirst().lowercased()
            if key == "filename" {
                return components.joined(separator: "=")
            }
        }
        return ""
    }
    
    public func isPDF() -> Bool {
        if let typeStr = base.value(forHTTPHeaderField: "Content-Type"),
            typeStr == "application/pdf" {
            return true
        }
        return false
    }
    
}

extension NWPath: BearToolsCompatible {}
extension BearToolsWrapper where Base == NWPath {
    
    public var interfaceType: NWInterface.InterfaceType {
        if base.usesInterfaceType(.wifi) {
            return .wifi
        } else if base.usesInterfaceType(.cellular) {
            return .cellular
        } else if base.usesInterfaceType(.wiredEthernet) {
            return .wiredEthernet
        }
        return .other
    }
    
}

extension Array: BearToolsCompatible where Element == UInt8 {}
extension BearToolsWrapper where Base == Array<UInt8> {
    
    /// 从当前 bit 偏移处按 MSB 优先读取 `count` 个比特，并返回其无符号整数值。
    ///
    /// 读取后 `bitOffset` 前进 `count` 位，可跨字节边界连续读取。
    /// 例如字节为 `0b1011_0100`、`bitOffset = 0` 时：
    /// `readBits(3)` 依次取最高 3 位 `1、0、1`，拼成 `0b101 = 5`。
    ///
    /// - Parameter count: 读取位数，合法范围 `0...64`（64 位可完整装入 `UInt64`）
    /// - Throws: `BearToolsError.insufficientBits`：`count` 越界或剩余比特不足
    /// - Returns: 读出的 `count` 位按高位在前拼成的值
    public func readValueByBits(count: UInt, offset: inout UInt) throws -> UInt64 {
        let remaining = UInt(base.count) * 8 - offset
        // 一次最多读 64 位（UInt64 位宽）；剩余位数不足时直接报错，避免读越界
        guard count >= 0, count <= 64, count <= remaining else {
            throw BearToolsError.insufficientBits
        }
        var value: UInt64 = 0
        for _ in 0..<count {
            // bitOffset 是全局比特下标：字节下标 = bitOffset / 8，字节内位下标（从 MSB 数）= bitOffset % 8
            let byteIndex = Int(offset >> 3)
            let bitIndex = 7 - (offset & 7)
            // 取出该字节中目标位的值（0 或 1），拼到 value 的最低位：value 左移一位腾出低位
            value = (value << 1) | UInt64((base[byteIndex] >> bitIndex) & 1)
            offset += 1
        }
        return value
    }
    
}
