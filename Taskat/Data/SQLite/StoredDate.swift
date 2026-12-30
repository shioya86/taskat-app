//
//  StoredDate.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

/// 日時と日付を、ほかの道具から読んでもわかる文字列で保存するための変換。
nonisolated enum StoredDate {
    /// 日時。UTC で、ミリ秒まで書く（例：`2026-12-30T05:54:26.377Z`）。
    static func dateTimeText(_ date: Date) -> String {
        // 小数の誤差で 1 ミリ秒前に切り捨てられないよう、少しだけ足してから書く。
        Date(timeIntervalSince1970: (Double(milliseconds(date)) + 0.2) / 1000).formatted(dateTimeStyle)
    }

    static func dateTime(_ text: String) -> Date? {
        guard let date = try? dateTimeStyle.parse(text) else {
            return nil
        }
        return rounded(date)
    }

    /// ミリ秒にそろえた日時。
    static func rounded(_ date: Date) -> Date {
        Date(timeIntervalSince1970: Double(milliseconds(date)) / 1000)
    }

    /// 1970 年からのミリ秒。保存するときに落ちる、ミリ秒より細かい部分を丸める。
    private static func milliseconds(_ date: Date) -> Int {
        Int((date.timeIntervalSince1970 * 1000).rounded())
    }

    /// 時刻のない日付。この Mac の時間帯での日にちを書く（例：`2026-12-31`）。
    static func dayText(_ date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }

    /// 日付を、この Mac の時間帯での、その日の始まりの時刻にする。
    static func day(_ text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else {
            return nil
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        guard let date = calendar.date(from: components), dayText(date) == text else {
            return nil
        }
        return calendar.startOfDay(for: date)
    }

    private static let dateTimeStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
}
