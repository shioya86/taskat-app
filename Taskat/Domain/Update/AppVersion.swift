//
//  AppVersion.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// アプリの版番号（例：`1.2.3`）。数字を `.` でつないだもので、前から順に比べる。
///
/// GitHub の Release のタグ（例：`v1.2.3`）からも読めるよう、先頭の `v` は読み飛ばす。
/// 桁の数が違うときは、足りない桁を 0 として比べる（`1.2` と `1.2.0` は同じ）。
nonisolated struct AppVersion: Comparable, Sendable, CustomStringConvertible {
    let components: [Int]

    /// - Returns: 版番号の形でなければ `nil`。
    init?(_ text: String) {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.first == "v" || trimmed.first == "V" {
            trimmed.removeFirst()
        }
        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { part in part.allSatisfy(\.isNumber) ? Int(part) : nil }
        guard !parts.isEmpty, numbers.count == parts.count else {
            return nil
        }
        components = numbers
    }

    var description: String {
        components.map(String.init).joined(separator: ".")
    }

    static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        for index in 0..<count {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right {
                return left < right
            }
        }
        return false
    }

    static func == (lhs: AppVersion, rhs: AppVersion) -> Bool {
        !(lhs < rhs) && !(rhs < lhs)
    }
}
