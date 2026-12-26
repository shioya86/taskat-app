//
//  LinkListEditor.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// リンクの一覧と、追加の入力欄。Issue の追加画面と詳細パネルで使う。
///
/// フォームの `Section` の中に置く。リンクは押すとブラウザで開く。
struct LinkListEditor: View {
    let links: [ExternalLink]

    /// 「追加」が押されたときに呼ばれる。規則に違反していれば `DomainError` を投げる。
    let onAdd: (_ url: String, _ title: String) async throws -> Void

    /// 削除のボタンが押されたときに呼ばれる。
    let onRemove: (ExternalLink.ID) -> Void

    @State private var url = ""
    @State private var title = ""
    @State private var errorMessage: String?

    var body: some View {
        ForEach(links) { link in
            HStack {
                Link(destination: link.url) {
                    Label(link.title ?? link.url.absoluteString, systemImage: "link")
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .help(link.url.absoluteString)
                Spacer()
                Button {
                    onRemove(link.id)
                } label: {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("リンクを外す")
                .accessibilityLabel("リンクを外す")
            }
        }

        VStack(alignment: .leading, spacing: 6) {
            TextField("URL", text: $url, prompt: Text("https://…"))
                .labelsHidden()
                .onSubmit(add)
            HStack {
                TextField("表示名", text: $title, prompt: Text("表示名（任意）"))
                    .labelsHidden()
                    .onSubmit(add)
                Button("追加", action: add)
                    .disabled(url.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private func add() {
        guard !url.trimmingCharacters(in: .whitespaces).isEmpty else {
            return
        }
        Task {
            do {
                try await onAdd(url, title)
                url = ""
                title = ""
                errorMessage = nil
            } catch let error as DomainError {
                errorMessage = error.message
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
