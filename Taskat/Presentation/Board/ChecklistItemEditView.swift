//
//  ChecklistItemEditView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// チェックリストの項目の編集の画面。シートとして表示する。
///
/// 項目の文、やることの詳細、先に終わらせること、期限を変更する。完了の印は、この画面では変えない。
struct ChecklistItemEditView: View {
    let item: ChecklistItem

    /// Issue の期限。項目の期限は、これより後にできない。
    let issueDueDate: Date?

    /// 「保存」が押されたときに呼ばれる。規則に違反していれば `DomainError` を投げる。
    let onSave: (_ text: String, _ note: String, _ prerequisite: String, _ dueDate: Date?) async throws -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var text: String
    @State private var note: String
    @State private var prerequisite: String
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var errorMessage: String?

    init(
        item: ChecklistItem,
        issueDueDate: Date?,
        onSave: @escaping (_ text: String, _ note: String, _ prerequisite: String, _ dueDate: Date?) async throws -> Void
    ) {
        self.item = item
        self.issueDueDate = issueDueDate
        self.onSave = onSave
        _text = State(initialValue: item.text)
        _note = State(initialValue: item.note)
        _prerequisite = State(initialValue: item.prerequisite)
        _hasDueDate = State(initialValue: item.dueDate != nil)
        // 期限を付けるときの初めの日付は今日にする。Issue の期限が過ぎていれば、その日にする。
        _dueDate = State(initialValue: item.dueDate ?? min(.now, issueDueDate ?? .now))
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("項目") {
                    TextField("項目", text: $text)
                        .labelsHidden()
                }
                Section {
                    TextField("やること", text: $note, prompt: Text("何をするかの詳細を書く"), axis: .vertical)
                        .lineLimit(5...12)
                        .labelsHidden()
                } header: {
                    Text("やること")
                } footer: {
                    Text("項目の文は短くし、詳しい内容はここに書きます。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section {
                    TextField("先に終わらせること", text: $prerequisite, prompt: Text("例：#23 の後、API の形が決まってから"), axis: .vertical)
                        .lineLimit(1...4)
                        .labelsHidden()
                } header: {
                    Text("先に終わらせること")
                } footer: {
                    Text("項目どうしのつながりを文章で書きます。AI エージェントも読みます。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section {
                    Toggle("期限を設定", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("期限", selection: $dueDate, displayedComponents: .date)
                    }
                } footer: {
                    if let issueDueDate {
                        Text("Issue の期限（\(issueDueDate.dueDateText)）より後にはできません。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Spacer()
                Button("キャンセル") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("保存", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(20)
        }
        .frame(width: 480, height: 620)
    }

    private func save() {
        Task {
            do {
                try await onSave(text, note, prerequisite, hasDueDate ? dueDate : nil)
                dismiss()
            } catch {
                errorMessage = error.displayMessage
            }
        }
    }
}
