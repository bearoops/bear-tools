//
//  Extension.swift
//  BearTools
//
//  Created by issuser on 2026/12/24.
//

import Foundation
import UIKit

extension UISegmentedControl {
    
    public var selectedTitle: String {
        titleForSegment(at: selectedSegmentIndex) ?? ""
    }
    
}

extension UITableView {
    
    public func dequeueOrCreateCell<Cell>(
        style: UITableViewCell.CellStyle = .default,
        identifier: String
    ) -> Cell where Cell: UITableViewCell {
        let cell = dequeueReusableCell(withIdentifier: identifier)
        if let cell = cell as? Cell {
            return cell
        }
        return Cell(style: .default, reuseIdentifier: identifier)
    }
    
}
