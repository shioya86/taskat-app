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

    /// 付いているラベル。名前順に並べたものを渡す。
    let labels: [IssueLabel]

    let isOverdue: Bool

    /// 閉じるボタンか Esc キーが押されたときに呼ばれる。
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(issue.key.description)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .keyboardShortcut(.cancelAction)
                .help("詳細を閉じる（Esc）")
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            details
        }
    }

    private var details: some View {
        Form {
            Section {
                Text(issue.title)
                    .font(.title3.bold())
                    .textSelection(.enabled)
            }

            Section("情報") {
                LabeledContent("ステータス", value: status?.name ?? "不明")
                LabeledContent("優先度") {
                    HStack(spacing: 4) {
                        PriorityIcon(priority: issue.priority)
                        Text(issue.priority.title)
                            .foregroundStyle(issue.priority == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                    }
                }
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

            Section("ラベル") {
                if labels.isEmpty {
                    Text("ラベルはありません")
                        .foregroundStyle(.secondary)
                } else {
                    LabelChipList(labels: labels)
                }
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
    IssueDetailView(
        issue: issue,
        status: viewModel.status(of: issue),
        labels: viewModel.labels(of: issue),
        isOverdue: viewModel.isOverdue(issue),
        onClose: {}
    )
        .frame(width: 320, height: 500)
}
