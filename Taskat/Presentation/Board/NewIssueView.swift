//
//  NewIssueView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// Issue の追加画面。シートとして表示する。
///
/// ステータスは選ばせない。新しい Issue は一番左の列に入る。
struct NewIssueView: View {
    let viewModel: BoardViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var projectID: Project.ID?
    @State private var title = ""
    @State private var bodyText = ""
    @State private var hasDueDate = false
    @State private var dueDate = Date.now
    @State private var errorMessage: String?

    /// タイトルの文字数。Domain と同じく、前後の空白を除いて数える。
    private var titleLength: Int {
        title.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    var body: some View {
        Form {
            Section {
                Picker("プロジェクト", selection: $projectID) {
                    ForEach(viewModel.projects) { project in
                        Text("\(project.name) (\(project.key.rawValue))")
                            .tag(Optional(project.id))
                    }
                }
            }

            Section {
                TextField("タイトル", text: $title)
                Text("\(titleLength) / \(Issue.titleLimit)")
                    .font(.caption)
                    .foregroundStyle(titleLength > Issue.titleLimit ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            Section("説明") {
                TextField("説明", text: $bodyText, axis: .vertical)
                    .lineLimit(4...10)
                    .labelsHidden()
            }

            Section {
                Toggle("期限を設定", isOn: $hasDueDate)
                if hasDueDate {
                    DatePicker("期限", selection: $dueDate, displayedComponents: .date)
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .navigationTitle("新規 Issue")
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
                .disabled(projectID == nil)
            }
        }
        .onAppear {
            projectID = viewModel.defaultProjectIDForNewIssue
        }
    }

    private func create() {
        guard let projectID else {
            return
        }
        do {
            try viewModel.addIssue(
                projectID: projectID,
                title: title,
                body: bodyText,
                dueDate: hasDueDate ? dueDate : nil
            )
            dismiss()
        } catch let error as DomainError {
            errorMessage = error.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    NewIssueView(viewModel: .sample())
}
