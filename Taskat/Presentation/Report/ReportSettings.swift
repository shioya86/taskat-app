//
//  ReportSettings.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// レポートの画面で選んでいる条件。
struct ReportSettings: Equatable {
    /// 期間の種類。
    enum Kind: String, CaseIterable, Identifiable {
        case thisWeek, lastWeek, thisMonth, lastMonth, quarter, half, custom

        var id: Self { self }

        var title: String {
            switch self {
            case .thisWeek: "今週"
            case .lastWeek: "先週"
            case .thisMonth: "今月"
            case .lastMonth: "先月"
            case .quarter: "四半期"
            case .half: "半期"
            case .custom: "任意"
            }
        }
    }

    var kind: Kind = .thisWeek

    /// 四半期と半期の年度。初めは今日が属する年度。
    var fiscalYear = ReportPeriod.fiscalYear(of: .now)

    /// 四半期（1〜4）。初めは今日が属する四半期。
    var quarter = ReportPeriod.fiscalQuarter(of: .now)

    /// 半期（1 は上期、2 は下期）。初めは今日が属する半期。
    var half = ReportPeriod.fiscalHalf(of: .now)

    /// 任意の期間の最初の日と最後の日。初めは今月の 1 日から今日まで。
    var from = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
    var to = Date.now

    /// 何ごとにまとめるか。
    var grouping: ReportGrouping = .project

    /// 「修正しない」で終えた Issue を含めるか。
    var includesWontDo = true

    var period: ReportPeriod {
        switch kind {
        case .thisWeek: .thisWeek
        case .lastWeek: .lastWeek
        case .thisMonth: .thisMonth
        case .lastMonth: .lastMonth
        case .quarter: .quarter(fiscalYear: fiscalYear, quarter: quarter)
        case .half: .half(fiscalYear: fiscalYear, half: half)
        case .custom: .custom(from: from, to: to)
        }
    }

    /// 年度の選択肢。今の年度から 5 年前まで。
    static var fiscalYearChoices: [Int] {
        let current = ReportPeriod.fiscalYear(of: .now)
        return Array((current - 5...current).reversed())
    }

    static func quarterTitle(_ quarter: Int) -> String {
        let months = ["4〜6 月", "7〜9 月", "10〜12 月", "1〜3 月"]
        return "第\(quarter)四半期（\(months[(quarter - 1) % 4])）"
    }
}
