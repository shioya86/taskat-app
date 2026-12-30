//
//  UrgentSection.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// 「すべて」の一番上に置く、急ぎの欄。期限が近いか過ぎたものを、プロジェクトをまたいで期限の早い順にすべて並べる。
///
/// プロジェクトを畳んでいたり、下の方にあって画面の外に出ていたりしても、見落とさないようにするためのもの。
struct UrgentSection: View {
    let deadlines: [UrgentDeadline]
    let viewModel: BoardViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("急ぎ（期限切れと 3 日以内）", systemImage: "exclamationmark.triangle")
                .font(.headline)
                .padding(.horizontal, 8)
                .padding(.bottom, 2)
            ForEach(deadlines) { deadline in
                row(deadline)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(.separator)
        }
    }

    private func row(_ deadline: UrgentDeadline) -> some View {
        Button {
            viewModel.toggleSelection(of: deadline.issue)
        } label: {
            HStack(spacing: 10) {
                RemainingDaysText(dueDate: deadline.dueDate)
                    .font(.callout.bold().monospacedDigit())
                    .frame(width: 72, alignment: .leading)
                Text(deadline.issue.key.description)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .frame(width: 92, alignment: .leading)
                Text(deadline.issue.title)
                    .lineLimit(1)
                if let item = deadline.item {
                    Label(item.text, systemImage: "checklist")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .background(
                deadline.issue.id == viewModel.selectedIssueID ? AnyShapeStyle(.tint.opacity(0.12)) : AnyShapeStyle(.clear),
                in: RoundedRectangle(cornerRadius: 6)
            )
        }
        .buttonStyle(.plain)
        .help(deadline.dueDate.dueDateText)
    }
}
