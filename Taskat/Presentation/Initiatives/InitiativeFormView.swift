//
//  InitiativeFormView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 取り組みの追加と編集の画面。シートとして表示する。
///
/// `initiative` に `nil` を渡すと追加、取り組みを渡すとその編集の画面になる。
struct InitiativeFormView: View {
    let viewModel: BoardViewModel

    /// 編集する取り組み。`nil` なら新しく追加する。
    let initiative: Initiative?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var bodyText: String
    @State private var hasTargetDate: Bool
    @State private var targetDate: Date
    @State private var errorMessage: String?

    init(viewModel: BoardViewModel, initiative: Initiative? = nil) {
        self.viewModel = viewModel
        self.initiative = initiative
        _name = State(initialValue: initiative?.name ?? "")
        _bodyText = State(initialValue: initiative?.body ?? "")
        _hasTargetDate = State(initialValue: initiative?.targetDate != nil)
        _targetDate = State(initialValue: initiative?.targetDate ?? .now)
    }

    private var isEditing: Bool {
        initiative != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text(isEditing ? "取り組みを編集" : "新しい取り組み")
                    .font(.title2.bold())
                Text(isEditing ? "取り組みの名前、説明、目標の日付を変更します。" : "Issue がつながる成果をまとめる取り組みを追加します。")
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
            // 項目名は見出しに出し、入力欄は行の幅いっぱいの左寄せにする。
            Section("名前") {
                TextField("名前", text: $name, prompt: Text("例：問い合わせ対応の自動化"))
                    .labelsHidden()
            }

            Section("目標の日付") {
                Toggle("目標の日付を設定", isOn: $hasTargetDate)
                if hasTargetDate {
                    DatePicker("目標の日付", selection: $targetDate, displayedComponents: .date)
                }
            }

            Section("説明") {
                TextField("説明", text: $bodyText, prompt: Text("目指す成果や、入れる Issue の範囲など"), axis: .vertical)
                    .lineLimit(3...8)
                    .labelsHidden()
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("キャンセル") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(isEditing ? "保存" : "作成") {
                    save()
                }
            }
        }
    }

    private func save() {
        Task {
            do {
                let date = hasTargetDate ? targetDate : nil
                if let initiative {
                    try await viewModel.updateInitiative(initiative.id, name: name, body: bodyText, targetDate: date)
                } else {
                    try await viewModel.addInitiative(name: name, body: bodyText, targetDate: date)
                }
                dismiss()
            } catch {
                errorMessage = error.displayMessage
            }
        }
    }
}

#Preview {
    InitiativeFormView(viewModel: .sample())
}
