//
//  ObjcWrapper.swift
//  BearTools
//
//  Created by 小熊 on 2025/10/21.
//

import UIKit
import CoreLocation

@objc(BTObjcWrapper) @objcMembers
public class ObjcWrapper: NSObject {
    
    public static func color(hex: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor.bt.color(hex: hex, alpha: alpha)
    }
    
    public static func color(hexStr: String, alpha: CGFloat = 1,
                             placeholder: UIColor = .white) -> UIColor {
        UIColor.bt.color(hexStr: hexStr, alpha: alpha, placeholder: placeholder)
    }
    public static func color(hexStr: String) -> UIColor {
        UIColor.bt.color(hexStr: hexStr, alpha: 1)
    }

    public static func viewFromNib(type: UIView.Type) -> AnyObject? {
        viewFromNib(type: type, bundle: .main)
    }
    public static func viewFromNib(type: UIView.Type, owner: Any? = nil) -> AnyObject? {
        viewFromNib(type: type, bundle: .main, owner: owner)
    }
    public static func viewFromNib(
        type: UIView.Type,
        bundle: Bundle = .main,
        owner: Any? = nil
    ) -> AnyObject? {
//        type.bt.viewFromNib(bundle: bundle, owner: owner)
        let name = NSStringFromClass(type)
        let components = name.components(separatedBy: ".")
        if let nn = components.last { // Swift有命名空间
            let nib = UINib(nibName: nn, bundle: bundle)
            let view = nib.instantiate(withOwner: owner).first
            return view as AnyObject
        }
        return nil
    }
    
    public static func queryOfComponents(
        _ components: URLComponents,
        confirmsTo pattern: URLComponents
    ) -> Bool {
        components.bt.queryConfirms(to: pattern)
    }
    
    public static func components(urlString: String) -> URLComponents? {
        URLComponents.bt.components(urlString: urlString)
    }
    
    public static func orientationMask() -> UIInterfaceOrientationMask {
        UIDevice.current.bt.orientationMask()
    }
    
    public static func setOrientation(mask: UIInterfaceOrientationMask) {
        UIDevice.current.bt.setOrientation(mask: mask)
    }
    
    public static var window: UIWindow? {
        UIApplication.shared.bt.window
    }
    
    public static func fileSizeOfItem(at path: String) -> UInt {
        let vaule = FileManager.default.bt.valueOfItem(at: path, key: .size)
        return vaule as? UInt ?? 0
    }
    
    public static func dequeueOrCreateCell(
        tableView: UITableView,
        style: UITableViewCell.CellStyle = .default,
        identifier: String
    ) -> UITableViewCell {
        tableView.bt.dequeueOrCreateCell(style: style, identifier: identifier)
    }
    
    public static func image(base64: String) -> UIImage? {
        UIImage.bt.image(base64: base64)
    }

}
