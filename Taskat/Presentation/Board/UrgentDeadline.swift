//
//  UrgentDeadline.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// 終わっていない Issue の、近いか過ぎた期限。Issue の期限と、未完了のチェックリストの項目の期限を、1 つずつ別に扱う。
struct UrgentDeadline: Identifiable {
    let issue: Issue

    /// 期限を持つチェックリストの項目。Issue の期限なら `nil`。
    let item: ChecklistItem?

    let dueDate: Date

    var id: UUID {
        item?.id ?? issue.id
    }

    /// Issue の持つ、近いか過ぎた期限をすべて返す。終わっていない Issue だけを渡す。
    static func all(in issue: Issue, now: Date = .now) -> [UrgentDeadline] {
        let ofIssue = issue.dueDate.map { [UrgentDeadline(issue: issue, item: nil, dueDate: $0)] } ?? []
        let ofItems = issue.checklist.filter(\.isOpen).compactMap { item in
            item.dueDate.map { UrgentDeadline(issue: issue, item: item, dueDate: $0) }
        }
        return (ofIssue + ofItems).filter { DueStatus(dueDate: $0.dueDate, now: now) != .later }
    }
}

/// 期限切れと 3 日以内の件数。どちらも 0 件なら何も出さない。
struct UrgentCountText: View {
    let deadlines: [UrgentDeadline]

    var body: some View {
        let overdueCount = deadlines.count { DueStatus(dueDate: $0.dueDate) == .overdue }
        let soonCount = deadlines.count - overdueCount
        if overdueCount > 0 {
            Text("期限切れ \(overdueCount) 件")
                .bold()
                .foregroundStyle(.red)
        }
        if soonCount > 0 {
            Text("3 日以内 \(soonCount) 件")
                .bold()
                .foregroundStyle(.orange)
        }
    }
}
