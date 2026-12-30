//
//  StatusFormView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// ステータスの追加と編集の画面。シートとして表示する。
///
/// `status` を渡すと編集、渡さなければ追加の画面になる。
struct StatusFormView: View {
    let viewModel: BoardViewModel
    let projectID: Project.ID

    /// 編集するステータス。`nil` なら新しく追加する。
    let status: Status?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var category: StatusCategory
    @State private var errorMessage: String?

    init(viewModel: BoardViewModel, projectID: Project.ID, status: Status? = nil) {
        self.viewModel = viewModel
        self.projectID = projectID
        self.status = status
        _name = State(initialValue: status?.name ?? "")
        _category = State(initialValue: status?.category ?? .inProgress)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text(status == nil ? "新規ステータス" : "ステータスを編集")
                    .font(.title2.bold())
                Text(status == nil
                     ? "カンバンの一番右に列を追加します。"
                     : "変更は、このステータスのすべての Issue に反映されます。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            form
        }
    }

    private var form: some View {
        Form {
            // グループ表示のフォームでは、項目名を付けると入力欄が右寄せになる。
            // 項目名は見出しに出し、入力欄は行の幅いっぱいの左寄せにする。
            Section {
                TextField("名前", text: $name, prompt: Text("例：レビュー待ち"))
                    .labelsHidden()
                Text("\(nameLength) / \(Status.nameLimit)")
                    .font(.caption)
                    .foregroundStyle(nameLength > Status.nameLimit ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } header: {
                Text("名前")
            }

            Section {
                Picker("カテゴリ", selection: $category) {
                    ForEach(StatusCategory.allCases, id: \.self) { category in
                        Text(category.displayName).tag(category)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            } header: {
                Text("カテゴリ")
            } footer: {
                Text("完了かどうかの判断に使います。「完了」の列にある Issue は、期限を過ぎても期限切れとして表示しません。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("キャンセル") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(status == nil ? "作成" : "保存") {
                    save()
                }
            }
        }
    }

    /// 入力中の名前の文字数。前後の空白は数えない（保存するときに取り除くため）。
    private var nameLength: Int {
        name.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    private func save() {
        Task {
            do {
                if let status {
                    try await viewModel.updateStatus(status.id, in: projectID, name: name, category: category)
                } else {
                    try await viewModel.addStatus(to: projectID, name: name, category: category)
                }
                dismiss()
            } catch {
                errorMessage = error.displayMessage
            }
        }
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    return StatusFormView(viewModel: viewModel, projectID: viewModel.projects[0].id)
}
