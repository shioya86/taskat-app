//
//  ChecklistEditor.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// チェックリストの一覧と、項目を追加する入力欄。Issue の追加画面で使う。
///
/// フォームの `Section` の中に置く。丸を押すと完了の印が付け外しされる。
struct ChecklistEditor: View {
    let items: [ChecklistItem]

    /// 「追加」が押されたときに呼ばれる。規則に違反していれば `DomainError` を投げる。
    let onAdd: (_ text: String) async throws -> Void

    /// 完了の印が押されたときに呼ばれる。
    let onToggle: (ChecklistItem.ID) -> Void

    /// 削除のボタンが押されたときに呼ばれる。
    let onRemove: (ChecklistItem.ID) -> Void

    var body: some View {
        if !items.isEmpty {
            ChecklistProgressView(items: items)
        }

        ForEach(items) { item in
            HStack(alignment: .firstTextBaseline) {
                Button {
                    onToggle(item.id)
                } label: {
                    Image(systemName: item.state.symbolName)
                        .foregroundStyle(item.isDone ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(item.isDone ? "完了を取り消す" : "完了にする")

                Text(item.text)
                    .strikethrough(item.isDone)
                    .foregroundStyle(item.isDone ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    onRemove(item.id)
                } label: {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("項目を削除")
                .accessibilityLabel("項目を削除")
            }
        }

        ChecklistAddField(onAdd: onAdd)
    }
}

/// チェックリストの進み具合（例：2 / 4）と、進み具合の棒。
struct ChecklistProgressView: View {
    let items: [ChecklistItem]

    var body: some View {
        // 取りやめた項目も、完了と同じく終わった項目として数える。
        let finished = items.finishedCount
        HStack {
            ProgressView(value: Double(finished), total: Double(items.count))
            Text("\(finished) / \(items.count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

/// チェックリストに項目を加える入力欄と「追加」のボタン。規則に違反していれば、欄の下にエラーを表示する。
struct ChecklistAddField: View {
    /// 「追加」が押されたときに呼ばれる。規則に違反していれば `DomainError` を投げる。
    let onAdd: (_ text: String) async throws -> Void

    @State private var text = ""
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                TextField("項目", text: $text, prompt: Text("項目を追加"))
                    .labelsHidden()
                    .onSubmit(add)
                Button("追加", action: add)
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private func add() {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else {
            return
        }
        Task {
            do {
                try await onAdd(text)
                text = ""
                errorMessage = nil
            } catch {
                errorMessage = error.displayMessage
            }
        }
    }
}
