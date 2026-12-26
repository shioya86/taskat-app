//
//  StatusSettingsView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 設定ウィンドウの「ステータス」タブ。カンバンの列の一覧を表示し、追加、編集、並べ替え、削除をする。
///
/// ラベルのタブと同じく、各行の右端に編集と削除のボタンを置く。行をドラッグすると並べ替えられる。
///
/// macOS では、グループ表示の `Form` の中ではドラッグによる並べ替えが効かない。そのため、一覧は `List` で作る。
struct StatusSettingsView: View {
    @Bindable var viewModel: BoardViewModel

    @State private var isAddingStatus = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ステータス")
                .font(.headline)
            List {
                ForEach(viewModel.statuses) { status in
                    row(of: status)
                }
                .onMove { source, destination in
                    viewModel.moveStatuses(fromOffsets: source, toOffset: destination)
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            HStack(alignment: .top) {
                Text("カンバンの列です。上から順に、左から右へ並びます。行をドラッグすると並べ替えられます。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("ステータスを追加…") {
                    isAddingStatus = true
                }
            }
        }
        .padding(20)
        .sheet(isPresented: $isAddingStatus) {
            StatusFormView(viewModel: viewModel)
        }
        .sheet(item: $viewModel.editingStatus) { status in
            StatusFormView(viewModel: viewModel, status: status)
        }
        // Issue が残っていれば、移動先を選ぶシートを出す。
        .sheet(item: pendingDeletionWithIssues) { status in
            StatusDeletionView(viewModel: viewModel, status: status)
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
            .disabled(viewModel.statuses.count <= 1)
            .help(viewModel.statuses.count <= 1 ? "ステータスは最低 1 つ必要です" : "ステータスを削除")
        }
        .padding(.vertical, 2)
    }

    private func delete(_ status: Status) {
        Task {
            do {
                try await viewModel.deleteStatus(status.id, movingIssuesTo: nil)
            } catch let error as DomainError {
                viewModel.errorMessage = error.message
            } catch {
                viewModel.errorMessage = error.localizedDescription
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
        Binding(
            get: { viewModel.statusPendingDeletion.map { !hasIssues($0) } ?? false },
            set: { isPresented in
                if !isPresented {
                    viewModel.statusPendingDeletion = nil
                }
            }
        )
    }

    private var emptyDeletionTitle: String {
        guard let status = viewModel.statusPendingDeletion else {
            return ""
        }
        return "ステータス「\(status.name)」を削除しますか？"
    }
}

#Preview {
    StatusSettingsView(viewModel: .sample())
        .frame(width: 480, height: 360)
}
