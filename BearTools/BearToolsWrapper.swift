//
//  BearToolsWrapper.swift
//  BearTools
//
//  Created by issuser on 2026/11/4.
//

import UIKit
import CoreServices
import Security

public struct BearToolsWrapper<Base> {
    public let base: Base
    public init(_ base: Base) {
        self.base = base
    }
}

public protocol BearToolsCompatible {}
extension BearToolsCompatible {
    public var bt: BearToolsWrapper<Self> {
        BearToolsWrapper(self)
    }
    public static var bt: BearToolsWrapper<Self>.Type {
        BearToolsWrapper<Self>.self
    }
}

public enum ImageErr: Error {
    case noImage
    case sourceFailed
    case thumbnailFailed
    case destinationFailed
    case finalizeFailed
}

extension UISegmentedControl: BearToolsCompatible {}
extension BearToolsWrapper where Base: UISegmentedControl {
    
    public var selectedTitle: String {
        base.titleForSegment(at: base.selectedSegmentIndex) ?? ""
    }
    
}

extension UIWindow: BearToolsCompatible {}
extension BearToolsWrapper where Base: UIWindow {
    
    public var visiableController: UIViewController? {
        var viewCtr = UIApplication.shared.bt.window?.rootViewController
        while (true) {
            if let controller = viewCtr?.presentedViewController {
                viewCtr = controller
            } else if let navCtl = viewCtr as? UINavigationController {
                viewCtr = navCtl.topViewController
            } else if let tabCtl = viewCtr as? UITabBarController {
                viewCtr = tabCtl.selectedViewController;
            } else {
                break;
            }
        }
        return viewCtr
    }
    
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

extension UITableView: BearToolsCompatible {}
extension BearToolsWrapper where Base: UITableView {
    
    public func dequeueOrCreateCell<Cell>(
        style: UITableViewCell.CellStyle = .default,
        identifier: String
    ) -> Cell where Cell: UITableViewCell {
        let cell = base.dequeueReusableCell(withIdentifier: identifier)
        if let cell = cell as? Cell {
            return cell
        }
        return Cell(style: .default, reuseIdentifier: identifier)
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

extension UIApplication: BearToolsCompatible {}
extension BearToolsWrapper where Base: UIApplication {
    
    public var activeWindowScene: UIWindowScene? {
        for scene in base.connectedScenes {
            if let windowScene = scene as? UIWindowScene,
                windowScene.activationState == .foregroundActive {
                return windowScene
            }
        }
        return nil
    }
    public var windowScene: UIWindowScene? {
        base.connectedScenes.first as? UIWindowScene
    }
    
    public var keyWindow: UIWindow? {
        if let window = activeWindowScene?.bt.keyWindow {
            return window
        }
        for scene in base.connectedScenes {
            if let windowScene = scene as? UIWindowScene,
                let window = windowScene.bt.keyWindow {
                return window
            }
        }
        return nil
    }
        
    public var window: UIWindow? {
        if let window = keyWindow {
            return window
        }
        if let window = activeWindowScene?.windows.first {
            return window
        }
        for scene in base.connectedScenes {
            if let windowScene = scene as? UIWindowScene,
                let window = windowScene.windows.first {
                return window
            }
        }
        return nil
    }
    
    public func present(_ viewCtr: UIViewController, animated flag: Bool,
                 completion: (() -> Void)? = nil) {
        var fromCtr = window?.rootViewController
        while let ctr = fromCtr?.presentedViewController {
            fromCtr = ctr
        }
        fromCtr?.present(viewCtr, animated: flag, completion: completion)
    }

}

extension UIWindowScene: BearToolsCompatible {}
extension BearToolsWrapper where Base: UIWindowScene {
    
    public var keyWindow: UIWindow? {
        if #available(iOS 15.0, *) {
            if let window = base.keyWindow {
                return window
            }
        }
        for window in base.windows {
            if window.isKeyWindow {
                return window
            }
        }
        return nil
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

extension UIImage: BearToolsCompatible {}
extension BearToolsWrapper where Base: UIImage {
    
    // 在其它线程压缩
    public func downsampleAndCompress(
        max pixel: Int? = nil,
        size mb: Float,
        type: CFString = kUTTypeJPEG
    ) async throws -> Data {
        return try await withCheckedThrowingContinuation { conti in
            Task.detached {
                do {
                    let data = try downsampleAndCompress(max: pixel, size: mb, type: type)
                    conti.resume(returning: data)
                } catch {
                    conti.resume(throwing: error)
                }
            }
        }
    }

    /**
     压缩尺寸大小与数据大小
     
     长度为nil时，跳过尺寸压缩。
     */
    public func downsampleAndCompress(
        max pixel: Int? = nil,
        size mb: Float,
        type: CFString = kUTTypeJPEG
    ) throws -> Data {
        let cgImage: CGImage
        if let pixel,
           let data = base.jpegData(compressionQuality: 1) {
            cgImage = try data.bt.downsampleImage(max: pixel)
        } else {
            cgImage = try toCGImage()
        }
        var quality = 1.0
        var data = Data()
        var smb: Float = 0
        repeat {
            data = try cgImage.bt.compress(quality: quality, type: type)
            smb = Float(data.count) / 1024 / 1024
            //            print(String(format: "quality: %.2f, data: %.2f", quality, smb))
            quality -= 0.1
        } while quality > 0.1 && smb > mb
        return data
    }
    
    public func toCGImage() throws -> CGImage {
        var cgImage: CGImage?
        if let cgimage = base.cgImage {
            cgImage = cgimage
        } else if let ciimage = base.ciImage {
            let context = CIContext(options: nil)
            cgImage = context.createCGImage(ciimage, from: ciimage.extent)
        }
        if let cgImage {
            return cgImage
        }
        throw ImageErr.noImage
    }
    
    public static func image(base64: String) -> UIImage? {
        guard let content = base64.components(separatedBy: ",").last,
            !content.isEmpty else {
            return nil
        }
        let data = Data(base64Encoded: content,
                        options: [.ignoreUnknownCharacters])
        if let data {
            return UIImage(data: data)
        }
        return nil
    }
    
}

extension CGImage: BearToolsCompatible {}
extension BearToolsWrapper where Base: CGImage {
    
    // 在其它线程压缩
    public func compress(quality: CGFloat) async throws -> Data {
        return try await withCheckedThrowingContinuation { conti in
            Task.detached {
                do {
                    let cgImage = try compress(quality: quality)
                    conti.resume(returning: cgImage)
                } catch {
                    conti.resume(throwing: error)
                }
            }
        }
    }
    
    /**
     压缩图片数据大小
     
     @param type 图片类型
     @param quality 压缩比例
     
     比如：kUTTypeJPEG
     */
    public func compress(quality: CGFloat, type: CFString = kUTTypeJPEG) throws -> Data {
//        let date = Date()
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type, 1, nil) else {
            throw ImageErr.destinationFailed
        }
        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: quality,
            kCGImagePropertyOrientation: CGImagePropertyOrientation.up.rawValue
        ]
        CGImageDestinationAddImage(destination, base, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw ImageErr.finalizeFailed
        }
//        let interval = Date().timeIntervalSince(date)
//        print("interval: \(interval) - quality")
        return data as Data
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
//            Tools.debugPrint("Error: \(error)")
        }
        return secKey
    }
    
    // 在其它线程压缩
    public func downsampleImage(max pixel: Int) async throws -> CGImage {
        return try await withCheckedThrowingContinuation { conti in
            Task.detached {
                do {
                    let cgImage = try downsampleImage(max: pixel)
                    conti.resume(returning: cgImage)
                } catch {
                    conti.resume(throwing: error)
                }
            }
        }
    }
    
    /**
     压缩尺寸大小
     
     @param pixel 最长边最大像素值
     
     图片强制转换成jpg格式
     */
    public func downsampleImage(max pixel: Int) throws -> CGImage {
//        let date = Date()
        guard let source = CGImageSourceCreateWithData(base as CFData, nil) else {
            throw ImageErr.sourceFailed
        }
        // 设置降采样选项
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true, // 自动修正方向
            kCGImageSourceThumbnailMaxPixelSize: pixel
        ]
        // 创建缩略图（真正的降采样）
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw ImageErr.thumbnailFailed
        }
//        let interval = Date().timeIntervalSince(date)
//        print("interval: \(interval) - pixel")
//        print("with: \(cgImage.width), height: \(cgImage.height)")
        return cgImage
    }
    
    public func toGifImage() -> UIImage? {
        guard let source = CGImageSourceCreateWithData(base as CFData, nil) else {
            return nil
        }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else {
            return nil
        }
        var images: [UIImage] = []
        var duration: Double = 0
        for i in 0..<count {
            guard let cgImage = CGImageSourceCreateImageAtIndex(source, i, nil) else { continue }
            images.append(UIImage(cgImage: cgImage))
            // 读取每一帧的延时
            if let properties = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [String: Any],
               let gifDict = properties[kCGImagePropertyGIFDictionary as String] as? [String: Any] {
                let delay = (gifDict[kCGImagePropertyGIFUnclampedDelayTime as String] as? Double)
                         ?? (gifDict[kCGImagePropertyGIFDelayTime as String] as? Double)
                         ?? 0.1
                duration += delay
            }
        }
        // 单帧时长 = 总时长 / 帧数
        return UIImage.animatedImage(with: images, duration: duration)
    }
    
}

extension UIColor: BearToolsCompatible {}
extension BearToolsWrapper where Base == UIColor {
    
    public static func color(hex: UInt32, alpha: CGFloat = 1) -> UIColor {
        let b = CGFloat(hex & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: alpha)
    }
    
    public static func color(hexStr: String, alpha: CGFloat = 1,
                             placeholder: UIColor = .white) -> UIColor {
        var hs = hexStr
        if hs.count == 7 { // #
            hs.remove(at: hs.startIndex)
        }
        if hs.count == 6 {
            var hex: UInt64 = 0
            Scanner(string: hs).scanHexInt64(&hex)
            return color(hex: UInt32(hex), alpha: alpha)
        }
        return placeholder
    }
    
    public static private(set) var gray3 = #colorLiteral(red: 0.2, green: 0.2, blue: 0.2, alpha: 1)
    public static private(set) var gray6 = #colorLiteral(red: 0.4, green: 0.4, blue: 0.4, alpha: 1)
    public static private(set) var gray9 = #colorLiteral(red: 0.6, green: 0.6, blue: 0.6, alpha: 1)
    public static private(set) var grayc = #colorLiteral(red: 0.8, green: 0.8, blue: 0.8, alpha: 1)
    public static private(set) var graye = #colorLiteral(red: 0.9333333333, green: 0.9333333333, blue: 0.9333333333, alpha: 1)
    
    public func image(length: CGFloat) -> UIImage {
        let size = CGSize(width: length, height: length)
        UIGraphicsBeginImageContextWithOptions(size, false, 0)
        let ctx = UIGraphicsGetCurrentContext()!
        ctx.setFillColor(base.cgColor)
        let rect = CGRect(origin: .zero, size: size)
        ctx.fill([rect])
        let image = UIGraphicsGetImageFromCurrentImageContext()!
        UIGraphicsEndImageContext();
        return image
    }
    
    public func toHexString() -> String {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        if base.getRed(&r, green: &g, blue: &b, alpha: &a) {
            return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        }
        return ""
    }
    
}

//extension UITableView: BearToolsCompatible {}
extension BearToolsWrapper where Base: UITableView {
    
    public func dequeueOrCreateCell<Cell>(
        identifier: String = "Cell",
        style: UITableViewCell.CellStyle = .default,
        type: Cell.Type = UITableViewCell.self
    ) -> Cell where Cell: UITableViewCell {
        let cell = base.dequeueReusableCell(withIdentifier: identifier)
        if let cell = cell as? Cell {
            return cell
        }
        return type.init(style: style, reuseIdentifier: identifier)
    }
    
}

extension UIView: BearToolsCompatible {}
extension BearToolsWrapper where Base: UIView {
    
    /**
     用Nib创建视图
     
     @param bundle nib在哪个bundle中
     
     Nib的名称要与视图类名相同
     */
    public static func viewFromNib(bundle: Bundle = .main, owner: Any? = nil) -> Base? {
        let name = NSStringFromClass(Base.self)
        let components = name.components(separatedBy: ".")
        if let nn = components.last { // Swift有命名空间
            let nib = UINib(nibName: nn, bundle: bundle)
            let view = nib.instantiate(withOwner: owner).first
            return view as? Base
        }
        return nil
    }
    
    public func constraint(edge: UIRectEdge, to view: UIView, insets: UIEdgeInsets = .zero) {
        base.translatesAutoresizingMaskIntoConstraints = false
        var constraints = [NSLayoutConstraint]()
        if (edge.contains(.top)) {
            let constraint = base.topAnchor.constraint(equalTo: view.topAnchor, constant: insets.top)
            constraints.append(constraint)
        }
        if (edge.contains(.bottom)) {
            let constraint = base.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: insets.bottom)
            constraints.append(constraint)
        }
        if (edge.contains(.left)) {
            let constraint = base.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: insets.left)
            constraints.append(constraint)
        }
        if (edge.contains(.right)) {
            let constraint = base.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: insets.right)
            constraints.append(constraint)
        }
        NSLayoutConstraint.activate(constraints)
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
        let targetMap = base.bt.queryDict()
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

extension UIDevice: BearToolsCompatible {}
extension BearToolsWrapper where Base: UIDevice {
    
    public func orientationMask() -> UIInterfaceOrientationMask {
        switch base.orientation {
        case .portrait: return .portrait
        case .landscapeLeft: return .landscapeLeft
        case .landscapeRight: return .landscapeRight
        case .portraitUpsideDown: return .portraitUpsideDown
        default: return .all
        }
    }
    
    public func setOrientation(mask: UIInterfaceOrientationMask) {
        var orientation: UIDeviceOrientation = .portrait
        if mask.contains(.landscapeRight) {
            orientation = .landscapeRight
        } else if mask.contains(.landscapeLeft) {
            orientation = .landscapeLeft
        } else if mask.contains(.portraitUpsideDown) {
            orientation = .portraitUpsideDown
        }
        let value = NSNumber(value: orientation.rawValue)
        UIDevice.current.setValue(value, forKey: "orientation")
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
