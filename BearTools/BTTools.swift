//
//  BTTools.swift
//  BearTools
//
//  Created by issuser on 2026/10/9.
//

import UIKit

@objc @objcMembers
public class BTTools: NSObject {
    
    public static func dismissKeyboard() {
        let sel = #selector(UIResponder.resignFirstResponder)
        UIApplication.shared.sendAction(sel, to: nil, from: nil, for: nil)
    }
    
    public static func pushView(controller: UIViewController) {
        let window = UIApplication.shared.bt.window
        let navCtl = window?.bt.visiableController?.navigationController
        navCtl?.pushViewController(controller, animated: true)
    }
    
    public static func debugPrint(_ items: Any...,
                                  separator: String = " ",
                                  terminator: String = "\n") {
        if ToolsConfig.shared.environment != .prod {
            print(items,
                  separator: separator,
                  terminator: terminator)
        }
    }

}

public enum OptionalBool: String, CaseIterable, Identifiable {
    case empty, yes, no
    
    public var id: String { rawValue }
    
    public var number: NSNumber? {
        switch self {
        case .yes: return NSNumber(value: true)
        case .no: return NSNumber(value: false)
        default: return nil
        }
    }
}
