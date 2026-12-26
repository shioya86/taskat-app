//
//  NewLabelView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// ラベルの追加画面。シートとして表示する。
struct NewLabelView: View {
    let viewModel: BoardViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var color: LabelColor = .gray
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text("新規ラベル")
                    .font(.title2.bold())
                Text("Issue を分類するラベルを追加します。ラベルはすべてのプロジェクトで共通です。")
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
                colorPicker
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
                Button("作成") {
                    create()
                }
            }
        }
    }

    /// 8 色の丸を横に並べ、選んだ色を枠で囲む。
    private var colorPicker: some View {
        HStack(spacing: 10) {
            ForEach(LabelColor.allCases, id: \.self) { option in
                Button {
                    color = option
                } label: {
                    Circle()
                        .fill(option.color)
                        .frame(width: 20, height: 20)
                        .padding(3)
                        .overlay {
                            if option == color {
                                Circle().strokeBorder(.primary, lineWidth: 2)
                            }
                        }
                }
                .buttonStyle(.plain)
                .help(option.title)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(option == color ? .isSelected : [])
            }
        }
    }

    /// 入力中の名前の文字数。前後の空白は数えない（保存するときに取り除くため）。
    private var nameLength: Int {
        name.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    private func create() {
        do {
            try viewModel.addLabel(name: name, color: color)
            dismiss()
        } catch let error as DomainError {
            errorMessage = error.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    NewLabelView(viewModel: .sample())
}
