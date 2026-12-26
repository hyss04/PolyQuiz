//
//  Extensions.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import Foundation

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension Double {
    var percentageText: String {
        let value = self <= 1.0 ? self * 100.0 : self
        return "\(Int(value.rounded()))%"
    }
}
