//
//  ToolsDefine.swift
//  BearTools
//
//  Created by issuser on 2026/12/28.
//

import Foundation

/**
 语言类型
 */
@objc(BTLanguageType)
public enum LanguageType: Int {
    case zh_HK, zh_CN, en_US
    
    public var hyphenString: String {
        switch self {
        case .zh_HK: return "zh-HK"
        case .zh_CN: return "zh-CN"
        case .en_US: return "en-US"
        }
    }
    
    public var underscoreString: String {
        switch self {
        case .zh_HK: return "zh_HK"
        case .zh_CN: return "zh_CN"
        case .en_US: return "en_US"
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

import SwiftUI
#if os(iOS)
import UIKit
public typealias BTViewRepresentable = UIViewRepresentable
#elseif os(macOS)
import AppKit
public typealias BTViewRepresentable = NSViewRepresentable
#endif
