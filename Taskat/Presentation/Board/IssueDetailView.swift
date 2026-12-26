//
//  IssueDetailView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// Issue の詳細。カンバンの右側の詳細パネルに表示する。
///
/// リンクなどの追加や削除は、ここから ViewModel を通して行う。
struct IssueDetailView: View {
    let issue: Issue
    let viewModel: BoardViewModel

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
                LabeledContent("ステータス", value: viewModel.status(of: issue)?.name ?? "不明")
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

            Section("チェックリスト") {
                ChecklistEditor(
                    items: issue.checklist,
                    onAdd: { text in try viewModel.addChecklistItem(to: issue.id, text: text) },
                    onToggle: { viewModel.toggleChecklistItem($0, in: issue.id) },
                    onRemove: { viewModel.removeChecklistItem($0, from: issue.id) }
                )
            }

            Section("リンク") {
                LinkListEditor(
                    links: issue.links,
                    onAdd: { url, title in try viewModel.addLink(to: issue.id, url: url, title: title) },
                    onRemove: { viewModel.removeLink($0, from: issue.id) }
                )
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

            commentSection
        }
        .formStyle(.grouped)
    }

    /// コメントの欄。説明の後ろ、詳細パネルの一番下に置く。
    private var commentSection: some View {
        Section("コメント") {
            CommentSection(
                comments: viewModel.comments(of: issue),
                onAdd: { body in try viewModel.addComment(to: issue.id, body: body) },
                onRemove: { viewModel.removeComment($0) }
            )
        }
    }

    private var labels: [IssueLabel] {
        viewModel.labels(of: issue)
    }

    private var isOverdue: Bool {
        viewModel.isOverdue(issue)
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    IssueDetailView(
        issue: viewModel.issues[3],
        viewModel: viewModel,
        onClose: {}
    )
        .frame(width: 320, height: 500)
}
