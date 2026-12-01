//
//  BaseModel.swift
//  BearTools
//
//  Created by issuser on 2026/12/1.
//

import UIKit

@objc(BTBaseModel) @objcMembers
open class BaseModel: NSObject {
    
    let dict: [String: Any]
    
    public init(dict: [String: Any]) {
        self.dict = dict
        super.init()
        setValuesForKeys(dict)
    }
    
    public override func setNilValueForKey(_ key: String) {
        
    }
    
    public override func setValue(_ value: Any?, forUndefinedKey key: String) {
        
    }
    
}
