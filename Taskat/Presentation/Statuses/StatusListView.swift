//
//  StatusListView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// プロジェクトのカンバンの列（ステータス）を編集する画面。プロジェクトのページの「列を編集」で、シートとして開く。
/// 列の一覧を表示し、追加、編集、並べ替え、削除をする。
///
/// ラベルの一覧と同じく、各行の右端に編集と削除のボタンを置く。行をドラッグすると並べ替えられる。
///
/// macOS では、グループ表示の `Form` の中ではドラッグによる並べ替えが効かない。そのため、一覧は `List` で作る。
struct StatusListView: View {
    @Bindable var viewModel: BoardViewModel
    let project: Project

    @Environment(\.dismiss) private var dismiss

    @State private var isAddingStatus = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text("「\(project.name)」の列を編集")
                    .font(.title2.bold())
                Text("上から順に、カンバンの左から右へ並びます。行をドラッグすると並べ替えられます。ほかのプロジェクトの列は変わりません。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 8)
            List {
                ForEach(statuses) { status in
                    row(of: status)
                }
                .onMove { source, destination in
                    viewModel.moveStatuses(in: project.id, fromOffsets: source, toOffset: destination)
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            Button("ステータスを追加") {
                isAddingStatus = true
            }
        }
        .padding(20)
        .frame(width: 520, height: 420)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("完了") {
                    dismiss()
                }
            }
        }
        .sheet(isPresented: $isAddingStatus) {
            StatusFormView(viewModel: viewModel, projectID: project.id)
        }
        .sheet(item: $viewModel.editingStatus) { status in
            StatusFormView(viewModel: viewModel, projectID: project.id, status: status)
        }
        // Issue が残っていれば、移動先を選ぶシートを出す。
        .sheet(item: pendingDeletionWithIssues) { status in
            StatusDeletionView(viewModel: viewModel, projectID: project.id, status: status)
        }
        // Issue がなければ、確認だけを出す。
        .alert(
            emptyDeletionTitle,
            isPresented: isConfirmingEmptyDeletion,
            presenting: viewModel.statusPendingDeletion
        ) { status in
            Button("削除", role: .destructive) {
                delete(status)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { _ in
            Text("このステータスには Issue がありません。この操作は取り消せません。")
        }
    }

    private var statuses: [Status] {
        viewModel.statuses(in: project.id)
    }

    private func row(of status: Status) -> some View {
        HStack {
            Text(status.name)
            Spacer()
            Text(status.category.displayName)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.quaternary, in: Capsule())
            Text("\(viewModel.issueCount(inStatus: status.id)) 件")
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(minWidth: 36, alignment: .trailing)
            Button {
                viewModel.editingStatus = status
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            .help("ステータスを編集")
            Button {
                viewModel.statusPendingDeletion = status
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .disabled(statuses.count <= 1)
            .help(statuses.count <= 1 ? "ステータスは最低 1 つ必要です" : "ステータスを削除")
        }
        .padding(.vertical, 2)
    }

    private func delete(_ status: Status) {
        Task {
            do {
                try await viewModel.deleteStatus(status.id, in: project.id, movingIssuesTo: nil)
            } catch {
                viewModel.errorMessage = error.displayMessage
            }
        }
    }

    private func hasIssues(_ status: Status) -> Bool {
        viewModel.issueCount(inStatus: status.id) > 0
    }

    /// 削除しようとしているステータスのうち、Issue が残っているもの。
    private var pendingDeletionWithIssues: Binding<Status?> {
        Binding(
            get: { viewModel.statusPendingDeletion.flatMap { hasIssues($0) ? $0 : nil } },
            set: { viewModel.statusPendingDeletion = $0 }
        )
    }

    /// Issue のないステータスの削除の確認を表示しているか。閉じたら、削除の対象を外す。
    private var isConfirmingEmptyDeletion: Binding<Bool> {
        Binding(isPresented: { viewModel.statusPendingDeletion.map { !hasIssues($0) } ?? false }, onDismiss: { viewModel.statusPendingDeletion = nil })
    }

    private var emptyDeletionTitle: String {
        guard let status = viewModel.statusPendingDeletion else {
            return ""
        }
        return "ステータス「\(status.name)」を削除しますか？"
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    return StatusListView(viewModel: viewModel, project: viewModel.projects[0])
}
