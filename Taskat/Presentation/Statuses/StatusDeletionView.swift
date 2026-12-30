//
//  StatusDeletionView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// Issue が残っているステータスを削除する画面。Issue の移動先を選ばせる。シートとして表示する。
struct StatusDeletionView: View {
    let viewModel: BoardViewModel
    let projectID: Project.ID
    let status: Status

    @Environment(\.dismiss) private var dismiss
    @State private var destinationID: Status.ID?
    @State private var errorMessage: String?

    init(viewModel: BoardViewModel, projectID: Project.ID, status: Status) {
        self.viewModel = viewModel
        self.projectID = projectID
        self.status = status
        // 初期値は、削除するステータスの左隣。一番左なら右隣。
        let others = viewModel.statuses(in: projectID)
        let index = others.firstIndex { $0.id == status.id } ?? 0
        let neighbor = index > 0 ? others[index - 1] : others.dropFirst().first
        _destinationID = State(initialValue: neighbor?.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("ステータス「\(status.name)」を削除")
                    .font(.title2.bold())
                Text("このステータスには \(viewModel.issueCount(inStatus: status.id)) 件の Issue があります。移動先を選んでください。この操作は取り消せません。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            Form {
                Section("移動先") {
                    Picker("移動先", selection: $destinationID) {
                        ForEach(destinations) { destination in
                            Text(destination.name).tag(Optional(destination.id))
                        }
                    }
                    .labelsHidden()
                }

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 420)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("キャンセル") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .destructiveAction) {
                Button("削除", role: .destructive) {
                    delete()
                }
                .disabled(destinationID == nil)
            }
        }
    }

    /// 移動先の候補。削除するステータス以外のすべて。
    private var destinations: [Status] {
        viewModel.statuses(in: projectID).filter { $0.id != status.id }
    }

    private func delete() {
        Task {
            do {
                try await viewModel.deleteStatus(status.id, in: projectID, movingIssuesTo: destinationID)
                dismiss()
            } catch {
                errorMessage = error.displayMessage
            }
        }
    }
}
