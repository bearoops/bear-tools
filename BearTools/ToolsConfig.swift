//
//  ToolsConfig.swift
//  BearTools
//
//  Created by 小熊 on 2025/10/21.
//

import Foundation
#if canImport(BearToolsObjC)
import BearToolsObjC
#endif

@objc(BTEnvironment)
public enum Environment: Int {
    case prod = 0, sit, uat
}

@objc(BTToolsConfig) @objcMembers
public class ToolsConfig: NSObject {
    
    public static let shared = ToolsConfig()
    private var isSetup = false
    
    public private(set) var environment: Environment = .prod
    
    public func setup(environment: Environment) {
        guard !isSetup else { return }
        isSetup = true
        self.environment = environment
        BTLogEnabled = environment != .prod
    }
    
    private var _machine = ""
    public var machine: String {
        if !_machine.isEmpty {
            return _machine
        }
        var info = utsname()
        uname(&info)
        _machine = withUnsafeBytes(of: &info.machine) { ptr in
            String(cString: ptr.baseAddress!.assumingMemoryBound(to: CChar.self))
        }
        return _machine
    }
    
    private var _machineMap: [String: String] = [:]
    public var deviceName: String {
        guard _machineMap.isEmpty else {
            return _machineMap[machine] ?? ""
        }
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle(for: ToolsConfig.self)
        #endif
        let url = bundle.url(
            forResource: "AppleDeviceMachines",
            withExtension: "json"
        )
        if let url, let data = try? Data(contentsOf: url),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: String] {
            _machineMap = json
        }
        return _machineMap[machine] ?? ""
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
