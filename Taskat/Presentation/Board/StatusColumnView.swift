//
//  StatusColumnView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// カンバンの 1 列。見出し（ステータス名と件数）と、Issue のカードを縦に並べる。
struct StatusColumnView: View {
    let status: Status
    let issues: [Issue]
    let selectedIssueID: Issue.ID?

    /// カードがクリックされたときに呼ばれる。
    let onSelect: (Issue) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(status.name)
                    .font(.headline)
                Text("\(issues.count)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 4)

            ScrollView(.vertical) {
                LazyVStack(spacing: 8) {
                    ForEach(issues) { issue in
                        Button {
                            onSelect(issue)
                        } label: {
                            IssueCardView(
                                issue: issue,
                                isSelected: issue.id == selectedIssueID,
                                isOverdue: issue.isOverdue(statusCategory: status.category)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(8)
        .frame(width: 260)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    let status = viewModel.statuses[0]
    StatusColumnView(
        status: status,
        issues: viewModel.issues(in: status),
        selectedIssueID: nil,
        onSelect: { _ in }
    )
        .frame(height: 400)
        .padding()
}
