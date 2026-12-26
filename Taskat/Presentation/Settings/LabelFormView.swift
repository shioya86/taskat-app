//
//  LabelFormView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// ラベルの追加と編集の画面。シートとして表示する。
///
/// `label` を渡すと編集、渡さなければ追加の画面になる。
struct LabelFormView: View {
    let viewModel: BoardViewModel

    /// 編集するラベル。`nil` なら新しく追加する。
    let label: IssueLabel?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var color: PaletteColor
    @State private var errorMessage: String?

    init(viewModel: BoardViewModel, label: IssueLabel? = nil) {
        self.viewModel = viewModel
        self.label = label
        _name = State(initialValue: label?.name ?? "")
        _color = State(initialValue: label?.color ?? .gray)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text(label == nil ? "新規ラベル" : "ラベルを編集")
                    .font(.title2.bold())
                Text(label == nil
                     ? "Issue を分類するラベルを追加します。ラベルはすべてのプロジェクトで共通です。"
                     : "名前と色の変更は、このラベルが付いているすべての Issue に反映されます。")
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
                TextField("名前", text: $name, prompt: Text("例：調べもの"))
                    .labelsHidden()
                Text("\(nameLength) / \(IssueLabel.nameLimit)")
                    .font(.caption)
                    .foregroundStyle(nameLength > IssueLabel.nameLimit ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } header: {
                Text("名前")
            }

            Section("色") {
                PaletteColorPicker(selection: $color)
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
                Button(label == nil ? "作成" : "保存") {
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
                if let label {
                    try await viewModel.updateLabel(label.id, name: name, color: color)
                } else {
                    try await viewModel.addLabel(name: name, color: color)
                }
                dismiss()
            } catch let error as DomainError {
                errorMessage = error.message
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    LabelFormView(viewModel: .sample())
}
