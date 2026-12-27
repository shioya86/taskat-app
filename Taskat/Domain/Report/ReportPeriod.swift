//
//  ReportPeriod.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// レポートの期間の指定。
///
/// 週は月曜に始まる。年度は 4 月に始まり、2026 年度は 2026 年 4 月から 2027 年 3 月まで。
/// 四半期は、第 1 四半期が 4〜6 月、第 4 四半期が翌年 1〜3 月。半期は、上期（1）が 4〜9 月、下期（2）が 10〜翌年 3 月。
nonisolated enum ReportPeriod: Equatable, Sendable {
    case thisWeek
    case lastWeek
    case thisMonth
    case lastMonth
    /// 年度の四半期。`quarter` は 1〜4。
    case quarter(fiscalYear: Int, quarter: Int)
    /// 年度の半期。`half` は 1（上期）か 2（下期）。
    case half(fiscalYear: Int, half: Int)
    /// 任意の期間。`from` の日から `to` の日までで、両端の日を含める。
    case custom(from: Date, to: Date)

    /// 年度が始まる月。
    static let fiscalYearStartMonth = 4

    /// 期間の最初の日と最後の日（どちらもその日の始まりの時刻）。
    ///
    /// - Throws: 四半期や半期の番号が範囲の外、任意の期間で開始の日が終了の日より後のときは `DomainError`。
    func days(now: Date = .now, calendar: Calendar = .current) throws -> (first: Date, last: Date) {
        var calendar = calendar
        calendar.firstWeekday = 2  // 月曜
        let today = calendar.startOfDay(for: now)

        switch self {
        case .thisWeek, .lastWeek:
            let base = self == .thisWeek ? today : calendar.date(byAdding: .weekOfYear, value: -1, to: today)!
            let week = calendar.dateInterval(of: .weekOfYear, for: base)!
            return (week.start, Self.lastDay(of: week, calendar: calendar))
        case .thisMonth, .lastMonth:
            let base = self == .thisMonth ? today : calendar.date(byAdding: .month, value: -1, to: today)!
            let month = calendar.dateInterval(of: .month, for: base)!
            return (month.start, Self.lastDay(of: month, calendar: calendar))
        case .quarter(let fiscalYear, let quarter):
            guard (1...4).contains(quarter) else {
                throw DomainError.invalidFiscalQuarter(quarter)
            }
            return Self.fiscalMonths(fiscalYear: fiscalYear, firstMonthOffset: (quarter - 1) * 3, count: 3, calendar: calendar)
        case .half(let fiscalYear, let half):
            guard (1...2).contains(half) else {
                throw DomainError.invalidFiscalHalf(half)
            }
            return Self.fiscalMonths(fiscalYear: fiscalYear, firstMonthOffset: (half - 1) * 6, count: 6, calendar: calendar)
        case .custom(let from, let to):
            let first = calendar.startOfDay(for: from)
            let last = calendar.startOfDay(for: to)
            guard first <= last else {
                throw DomainError.reportStartAfterEnd
            }
            return (first, last)
        }
    }

    /// 日付が属する年度。4 月より前なら前の年の年度。
    static func fiscalYear(of date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.year, .month], from: date)
        let year = parts.year ?? 0
        return (parts.month ?? 1) >= fiscalYearStartMonth ? year : year - 1
    }

    /// 日付が属する四半期（1〜4）。
    static func fiscalQuarter(of date: Date, calendar: Calendar = .current) -> Int {
        fiscalMonthIndex(of: date, calendar: calendar) / 3 + 1
    }

    /// 日付が属する半期（1 は上期、2 は下期）。
    static func fiscalHalf(of date: Date, calendar: Calendar = .current) -> Int {
        fiscalMonthIndex(of: date, calendar: calendar) / 6 + 1
    }

    /// 年度の中で何か月目か（4 月が 0、翌年 3 月が 11）。
    private static func fiscalMonthIndex(of date: Date, calendar: Calendar) -> Int {
        let month = calendar.component(.month, from: date)
        return (month - fiscalYearStartMonth + 12) % 12
    }

    /// 年度の初めから `firstMonthOffset` か月目に始まる、`count` か月の期間。
    private static func fiscalMonths(fiscalYear: Int, firstMonthOffset: Int, count: Int, calendar: Calendar) -> (first: Date, last: Date) {
        let yearStart = calendar.date(from: DateComponents(year: fiscalYear, month: fiscalYearStartMonth, day: 1))!
        let first = calendar.date(byAdding: .month, value: firstMonthOffset, to: yearStart)!
        let next = calendar.date(byAdding: .month, value: count, to: first)!
        return (first, calendar.date(byAdding: .day, value: -1, to: next)!)
    }

    /// 期間の最後の日。`DateInterval` の終わりは次の期間の始まりなので、1 日戻す。
    private static func lastDay(of interval: DateInterval, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: -1, to: interval.end)!
    }
}
