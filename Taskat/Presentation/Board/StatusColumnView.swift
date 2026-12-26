//
//  StatusColumnView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// カンバンの 1 列。見出し（ステータス名と件数）と、Issue のカードを縦に並べる。
///
/// `showsGroupHeaders` が `true` なら、カードをプロジェクトごとの見出しで区切る。
struct StatusColumnView: View {
    let status: Status
    let groups: [IssueGroup]
    let showsGroupHeaders: Bool
    let selectedIssueID: Issue.ID?

    /// カードがクリックされたときに呼ばれる。
    let onSelect: (Issue) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(status.name)
                    .font(.headline)
                Text("\(issueCount)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 4)

            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(groups) { group in
                        if showsGroupHeaders {
                            groupHeader(group.project)
                        }
                        cards(group.issues)
                    }
                }
            }
        }
        .padding(8)
        .frame(width: 260)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    private var issueCount: Int {
        groups.reduce(0) { $0 + $1.issues.count }
    }

    private func groupHeader(_ project: Project) -> some View {
        HStack(spacing: 6) {
            Text(project.name)
                .font(.caption.bold())
            Text(project.key.rawValue)
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
            Rectangle()
                .fill(.separator)
                .frame(height: 1)
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
    }

    private func cards(_ issues: [Issue]) -> some View {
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

#Preview {
    let viewModel = BoardViewModel.sample()
    let status = viewModel.statuses[0]
    StatusColumnView(
        status: status,
        groups: viewModel.issueGroups(in: status),
        showsGroupHeaders: true,
        selectedIssueID: nil,
        onSelect: { _ in }
    )
    .frame(height: 400)
    .padding()
}
