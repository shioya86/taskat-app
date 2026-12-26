//
//  IssuePriority.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue の優先度。
///
/// 優先度を決めていない状態（なし）は、この型の値ではなく、`Issue.priority` の `nil` で表す。
/// `none` という値にすると、省略可能な値の「値がない」状態（`Optional.none`）と紛らわしいためである。
///
/// 優先度は列の中の並び順に影響しない。並び順は利用者がドラッグで決める。
nonisolated enum IssuePriority: String, CaseIterable, Comparable, Sendable {
    case low
    case medium
    case high

    /// 新しく作る Issue の優先度。
    static let `default`: IssuePriority = .medium

    /// 優先度の高さ。比較に使う。
    private var rank: Int {
        switch self {
        case .low: 0
        case .medium: 1
        case .high: 2
        }
    }

    static func < (lhs: IssuePriority, rhs: IssuePriority) -> Bool {
        lhs.rank < rhs.rank
    }
}
