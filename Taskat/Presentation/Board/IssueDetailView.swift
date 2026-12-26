//
//  IssueDetailView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// Issue の詳細。カンバンの右側の詳細パネルに表示する。
struct IssueDetailView: View {
    let issue: Issue
    let status: Status?
    let isOverdue: Bool

    var body: some View {
        Form {
            Section {
                Text(issue.title)
                    .font(.title3.bold())
                    .textSelection(.enabled)
            } header: {
                Text(issue.key.description)
                    .font(.caption.monospaced())
            }

            Section("情報") {
                LabeledContent("ステータス", value: status?.name ?? "不明")
                LabeledContent("期限") {
                    if let dueDate = issue.dueDate {
                        Text(isOverdue ? "\(dueDate.dueDateText)（期限切れ）" : dueDate.dueDateText)
                            .foregroundStyle(isOverdue ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                    } else {
                        Text("なし")
                            .foregroundStyle(.secondary)
                    }
                }
                LabeledContent("作成日時", value: issue.createdAt.formatted(date: .numeric, time: .shortened))
                LabeledContent("更新日時", value: issue.updatedAt.formatted(date: .numeric, time: .shortened))
            }

            Section("説明") {
                if issue.body.isEmpty {
                    Text("説明はありません")
                        .foregroundStyle(.secondary)
                } else {
                    Text(issue.body)
                        .textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    let issue = viewModel.issues[3]
    IssueDetailView(issue: issue, status: viewModel.status(of: issue), isOverdue: viewModel.isOverdue(issue))
        .frame(width: 320, height: 500)
}
