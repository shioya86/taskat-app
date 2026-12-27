//
//  CommentSection.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 詳細パネルの「コメント」の欄の中身。コメントを古い順に並べ、下に入力欄を置く。
///
/// フォームの `Section` の中に置く。
struct CommentSection: View {
    let comments: [IssueComment]

    /// 「コメントする」が押されたときに呼ばれる。規則に違反していれば `DomainError` を投げる。
    let onAdd: (_ body: String) async throws -> Void

    /// 削除のボタンが押されたときに呼ばれる。
    let onRemove: (IssueComment.ID) -> Void

    @State private var text = ""
    @State private var errorMessage: String?

    var body: some View {
        ForEach(comments) { comment in
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(comment.createdAt.formatted(date: .numeric, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let createdBy = comment.createdBy {
                        Text(createdBy.displayName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        onRemove(comment.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("コメントを削除")
                    .accessibilityLabel("コメントを削除")
                }
                Text(comment.body)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }

        VStack(alignment: .leading, spacing: 6) {
            // 複数行のコメントを書けるよう、Return では送らず、ボタンか ⌘Return で送る。
            TextField("コメント", text: $text, prompt: Text("コメントを書く"), axis: .vertical)
                .lineLimit(2...6)
                .labelsHidden()
            HStack {
                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Spacer()
                Button("コメントする", action: add)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .help("コメントする（⌘Return）")
            }
        }
    }

    private func add() {
        Task {
            do {
                try await onAdd(text)
                text = ""
                errorMessage = nil
            } catch let error as DomainError {
                errorMessage = error.message
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
