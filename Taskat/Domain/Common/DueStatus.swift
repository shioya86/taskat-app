//
//  DueStatus.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

/// 期限までの近さ。Issue とチェックリストの項目の期限で、同じ基準を使う。
nonisolated enum DueStatus: Sendable {
    /// 期限が近いとみなす日数。期限の 3 日前から、当日まで。
    static let soonDays = 3

    /// 期限を過ぎた。当日はまだ過ぎていない。
    case overdue
    /// 期限が近い。
    case soon
    /// 期限まで余裕がある。
    case later

    init(dueDate: Date, now: Date = .now) {
        let days = Self.days(until: dueDate, now: now)
        if days < 0 {
            self = .overdue
        } else if days <= Self.soonDays {
            self = .soon
        } else {
            self = .later
        }
    }

    /// 期限までの日数。当日は 0、過ぎていれば負の数。
    static func days(until dueDate: Date, now: Date = .now) -> Int {
        let calendar = Calendar.current
        let from = calendar.startOfDay(for: now)
        return calendar.dateComponents([.day], from: from, to: calendar.startOfDay(for: dueDate)).day ?? 0
    }
}
