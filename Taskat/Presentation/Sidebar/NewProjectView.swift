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
        Form {
            Section {
                TextField("名前", text: $name)
                TextField("キー", text: $key)
                    .onChange(of: key) { _, newValue in
                        let uppercased = newValue.uppercased()
                        if uppercased != newValue {
                            key = uppercased
                        }
                    }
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
        .navigationTitle("新規プロジェクト")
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
