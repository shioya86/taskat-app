//
//  RemainingDaysText.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// 期限までの残りの日数（例：あと2日、1日遅れ）。近ければ橙、過ぎていれば赤、余裕があれば灰色にする。
struct RemainingDaysText: View {
    let dueDate: Date

    var body: some View {
        let days = DueStatus.days(until: dueDate)
        Text(days < 0 ? "\(-days)日遅れ" : "あと\(days)日")
            .foregroundStyle(style)
            .fixedSize()
    }

    private var style: AnyShapeStyle {
        switch DueStatus(dueDate: dueDate) {
        case .overdue: AnyShapeStyle(.red)
        case .soon: AnyShapeStyle(.orange)
        case .later: AnyShapeStyle(.secondary)
        }
    }
}
