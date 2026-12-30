//
//  LabelListView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// ラベルの一覧の画面。サイドバーの「共通」▸「ラベル」で開く。ラベルを共通とプロジェクトごとに区切って並べ、追加、編集、削除をする。
///
/// 各行の右端に、編集と削除のボタンを置く。慣れた人向けの近道として、右クリックのメニューとダブルクリックでも操作できる。
struct LabelListView: View {
    @Bindable var viewModel: BoardViewModel

    @State private var isAddingLabel = false

    var body: some View {
        Form {
            // 一覧が長くても見つけられるよう、追加のボタンは一番上に置く。
            HStack {
                Text(viewModel.labels.isEmpty ? "ラベルはまだありません。" : "\(viewModel.labels.count) 個のラベル")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("ラベルを追加") {
                    isAddingLabel = true
                }
            }
            section("共通（すべてのプロジェクト）", projectID: nil)
            ForEach(viewModel.activeProjects + viewModel.archivedProjects) { project in
                section(project.isArchived ? "\(project.name)（アーカイブ済み）" : project.name, projectID: project.id)
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $isAddingLabel) {
            LabelFormView(viewModel: viewModel)
        }
        .sheet(item: $viewModel.editingLabel) { label in
            LabelFormView(viewModel: viewModel, label: label)
        }
        .alert(
            deletionTitle,
            isPresented: isConfirmingDeletion,
            presenting: viewModel.labelPendingDeletion
        ) { label in
            Button("削除", role: .destructive) {
                viewModel.deleteLabel(label.id)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { label in
            Text(deletionMessage(for: label))
        }
    }

    /// 1 つのプロジェクトのラベル（`nil` なら共通のラベル）の区切り。ラベルがなければ出さない。
    @ViewBuilder
    private func section(_ title: String, projectID: Project.ID?) -> some View {
        let labels = viewModel.labels.filter { $0.projectID == projectID }
        if !labels.isEmpty {
            Section(title) {
                ForEach(labels) { label in
                    row(of: label)
                }
            }
        }
    }

    private func row(of label: IssueLabel) -> some View {
        HStack {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label.name)
                    if !label.body.isEmpty {
                        Text(label.body)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            } icon: {
                Circle()
                    .fill(label.color.color)
                    .frame(width: 10, height: 10)
            }
            Spacer()
            Text("\(viewModel.issueCount(withLabel: label.id)) 件")
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Button {
                viewModel.editingLabel = label
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            .help("ラベルを編集")
            Button {
                viewModel.labelPendingDeletion = label
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("ラベルを削除")
        }
        // 行の余白もクリックやダブルクリックの対象にする。
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            viewModel.editingLabel = label
        }
        .contextMenu {
            Button("編集…") {
                viewModel.editingLabel = label
            }
            Button("削除…", role: .destructive) {
                viewModel.labelPendingDeletion = label
            }
        }
    }

    /// 削除の確認を表示しているか。閉じたら、削除の対象を外す。
    private var isConfirmingDeletion: Binding<Bool> {
        Binding(isPresented: { viewModel.labelPendingDeletion != nil }, onDismiss: { viewModel.labelPendingDeletion = nil })
    }

    private var deletionTitle: String {
        guard let label = viewModel.labelPendingDeletion else {
            return ""
        }
        return "ラベル「\(label.name)」を削除しますか？"
    }

    /// 削除の確認の本文。ラベルが外れる Issue の件数を示す。
    private func deletionMessage(for label: IssueLabel) -> String {
        let count = viewModel.issueCount(withLabel: label.id)
        if count == 0 {
            return "このラベルが付いている Issue はありません。この操作は取り消せません。"
        }
        return "\(count) 件の Issue から外れます。この操作は取り消せません。"
    }
}

#Preview {
    LabelListView(viewModel: .sample())
        .frame(width: 480, height: 360)
}
