//
//  ChecklistSummaryView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// カードに出す、チェックリストのまとめ。見出し、終わった項目の数、次にやる項目を 1 つの枠に入れる。
///
/// 項目の期限は日付では出さない。カードに出す期限を Issue のものだけにして、どちらの期限か迷わないようにするため。
/// 代わりに、「あと2日」「1日遅れ」のように残りの日数を書き、急ぐものだけに色を付ける。
struct ChecklistSummaryView: View {
    let items: [ChecklistItem]

    /// 完了した Issue か。完了していれば、残りの日数を出さない。
    let isIssueDone: Bool

    var body: some View {
        // 取りやめた項目も、完了と同じく終わった項目として数える。
        let finished = items.finishedCount
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label("チェックリスト", systemImage: "checklist")
                Spacer()
                Text("\(finished)/\(items.count)")
                    .monospacedDigit()
            }
            .foregroundStyle(.secondary)
            if let item = isIssueDone ? items.currentItem : items.itemForCard() {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Label(item.text, systemImage: item.state.symbolName)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .help("次の項目：\(item.text)")
                    if !isIssueDone, let dueDate = item.dueDate {
                        remainingDays(until: dueDate)
                    }
                }
            }
        }
        .font(.caption)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
        .accessibilityElement(children: .combine)
    }

    /// 期限までの残りの日数。近ければ橙、過ぎていれば赤、余裕があれば灰色にする。
    private func remainingDays(until dueDate: Date) -> some View {
        let days = DueStatus.days(until: dueDate)
        let style = switch DueStatus(dueDate: dueDate) {
        case .overdue: AnyShapeStyle(.red)
        case .soon: AnyShapeStyle(.orange)
        case .later: AnyShapeStyle(.secondary)
        }
        return Text(days < 0 ? "\(-days)日遅れ" : "あと\(days)日")
            .foregroundStyle(style)
            .fixedSize()
    }
}

#Preview {
    ChecklistSummaryView(
        items: [
            try! ChecklistItem(text: "要件を整理する", isDone: true),
            try! ChecklistItem(text: "画面の案を作る", dueDate: .now),
        ],
        isIssueDone: false
    )
    .frame(width: 240)
    .padding()
}
