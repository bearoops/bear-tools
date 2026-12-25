//
//  BearViewsWrapper.swift
//  BearViews
//
//  Created by issuser on 2026/12/24.
//

import UIKit
import BearTools
import UniformTypeIdentifiers

extension UIApplication: @retroactive BearToolsCompatible {}
extension BearToolsWrapper where Base: UIApplication {
    
    public var visiableController: UIViewController? {
        var viewCtr = window?.rootViewController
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
        if let window = activeWindowScene?.bear.keyWindow {
            return window
        }
        for scene in base.connectedScenes {
            if let windowScene = scene as? UIWindowScene,
                let window = windowScene.bear.keyWindow {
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

extension UIWindowScene: @retroactive BearToolsCompatible {}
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

extension UIImage: @retroactive BearToolsCompatible {}
extension BearToolsWrapper where Base: UIImage {
    
    // 在其它线程压缩
    public func downsampleAndCompress(
        max pixel: Int? = nil,
        size mb: Float,
        type: UTType = .jpeg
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
        type: UTType = .jpeg
    ) throws -> Data {
        let cgImage: CGImage
        if let pixel,
           let data = base.jpegData(compressionQuality: 1) {
            cgImage = try data.bear.downsampleImage(max: pixel)
        } else {
            cgImage = try toCGImage()
        }
        var quality = 1.0
        var data = Data()
        var smb: Float = 0
        repeat {
            data = try cgImage.bear.compress(quality: quality, type: type)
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
        throw BearImageErr.noImage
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

extension CGImage: @retroactive BearToolsCompatible {}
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
    public func compress(quality: CGFloat, type: UTType = .jpeg) throws -> Data {
//        let date = Date()
        let data = NSMutableData()
        let typeStr = type.identifier as CFString
        guard let destination = CGImageDestinationCreateWithData(data, typeStr, 1, nil) else {
            throw BearImageErr.destinationFailed
        }
        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: quality,
            kCGImagePropertyOrientation: CGImagePropertyOrientation.up.rawValue
        ]
        CGImageDestinationAddImage(destination, base, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw BearImageErr.finalizeFailed
        }
//        let interval = Date().timeIntervalSince(date)
//        print("interval: \(interval) - quality")
        return data as Data
    }
    
}

extension BearToolsWrapper where Base == Data {
    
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
            throw BearImageErr.sourceFailed
        }
        // 设置降采样选项
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true, // 自动修正方向
            kCGImageSourceThumbnailMaxPixelSize: pixel
        ]
        // 创建缩略图（真正的降采样）
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw BearImageErr.thumbnailFailed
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

extension UIColor: @retroactive BearToolsCompatible {}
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

extension UIView: @retroactive BearToolsCompatible {}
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

extension UIDevice: @retroactive BearToolsCompatible {}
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
