//
//  NewProjectView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// プロジェクトの追加画面。シートとして表示する。
///
/// キーに入力された小文字は、その場で大文字に変換する。
struct NewProjectView: View {
    let viewModel: BoardViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var key = ""
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text("新規プロジェクト")
                    .font(.title2.bold())
                Text("Issue をまとめるプロジェクトを追加します。")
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
            Section("名前") {
                TextField("名前", text: $name, prompt: Text("例：仕事"))
                    .labelsHidden()
            }

            Section {
                TextField("キー", text: $key, prompt: Text("例：WORK"))
                    .labelsHidden()
                    .onChange(of: key) { _, newValue in
                        let uppercased = newValue.uppercased()
                        if uppercased != newValue {
                            key = uppercased
                        }
                    }
            } header: {
                Text("キー")
            } footer: {
                Text("キーは課題キー（例：WORK-12）の先頭に付きます。英大文字で始まる英大文字と数字、2〜10 文字。作成後は変更できません。")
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
                Button("作成") {
                    create()
                }
            }
        }
    }

    private func create() {
        do {
            try viewModel.addProject(name: name, key: key)
            dismiss()
        } catch let error as DomainError {
            errorMessage = error.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    NewProjectView(viewModel: .sample())
}
