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
/// Issue の画面から開くときは、Issue のプロジェクトを `addingTo` で渡し、そのプロジェクトか共通のどちらかだけを選ばせる。
struct LabelFormView: View {
    let viewModel: BoardViewModel

    /// 編集するラベル。`nil` なら新しく追加する。
    let label: IssueLabel?

    /// ラベルを付ける Issue のプロジェクト。`nil` なら、プロジェクトも選ばせる。
    private let fixedProjectID: Project.ID?

    /// 追加したときに、追加したラベルを渡して呼ぶ。
    private let onAdd: (IssueLabel) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var bodyText: String
    @State private var color: PaletteColor
    @State private var isShared: Bool
    @State private var projectID: Project.ID?
    /// 保存するとラベルが外れる Issue の件数。確認を出している間だけ値を持つ。
    @State private var losingIssueCount: Int?
    @State private var errorMessage: String?

    init(
        viewModel: BoardViewModel,
        label: IssueLabel? = nil,
        addingTo fixedProjectID: Project.ID? = nil,
        onAdd: @escaping (IssueLabel) -> Void = { _ in }
    ) {
        self.viewModel = viewModel
        self.label = label
        _name = State(initialValue: label?.name ?? "")
        _bodyText = State(initialValue: label?.body ?? "")
        _color = State(initialValue: label?.color ?? .gray)
        self.fixedProjectID = fixedProjectID
        self.onAdd = onAdd
        _isShared = State(initialValue: label?.isShared ?? viewModel.projects.isEmpty)
        _projectID = State(initialValue: label?.projectID ?? fixedProjectID ?? viewModel.defaultProjectIDForNewIssue ?? viewModel.projects.first?.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text(label == nil ? "新規ラベル" : "ラベルを編集")
                    .font(.title2.bold())
                Text(label == nil
                     ? "Issue を分類するラベルを追加します。"
                     : "名前、説明、色の変更は、このラベルが付いているすべての Issue に反映されます。")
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

            Section {
                TextField("説明", text: $bodyText, prompt: Text("例：期待どおりに動かないものを直すときに付ける"), axis: .vertical)
                    .lineLimit(2...5)
                    .labelsHidden()
            } header: {
                Text("説明（省略可）")
            } footer: {
                Text("AI エージェントが、どのラベルを付けるかを選ぶときの参考にします。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("色") {
                PaletteColorPicker(selection: $color)
            }

            Section("使うプロジェクト") {
                if !isShared {
                    if let fixedProjectID {
                        LabeledContent("プロジェクト", value: viewModel.projects.first { $0.id == fixedProjectID }?.name ?? "")
                    } else {
                        Picker("プロジェクト", selection: $projectID) {
                            ForEach(viewModel.projects.filter { !$0.isArchived || $0.id == projectID }) { project in
                                Text(project.name).tag(Optional(project.id))
                            }
                        }
                    }
                }
                Toggle("すべてのプロジェクトで使う", isOn: $isShared)
                    .disabled(viewModel.projects.isEmpty)
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .alert(
            "ラベルが外れる Issue があります",
            isPresented: Binding(isPresented: { losingIssueCount != nil }, onDismiss: { losingIssueCount = nil }),
            presenting: losingIssueCount
        ) { _ in
            Button("保存", role: .destructive) {
                save()
            }
            Button("キャンセル", role: .cancel) {}
        } message: { count in
            Text("ほかのプロジェクトの \(count) 件の Issue から、このラベルが外れます。設定を戻しても、外れたラベルは付け直されません。")
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("キャンセル") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(label == nil ? "作成" : "保存") {
                    confirmAndSave()
                }
            }
        }
    }

    /// 入力中の名前の文字数。前後の空白は数えない（保存するときに取り除くため）。
    private var nameLength: Int {
        name.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    /// ラベルが外れる Issue があれば、保存する前に確認する。
    private func confirmAndSave() {
        if let label, !isShared, let projectID {
            let count = viewModel.issueCount(withLabel: label.id, outside: projectID)
            if count > 0 {
                losingIssueCount = count
                return
            }
        }
        save()
    }

    private func save() {
        let owner = isShared ? nil : projectID
        Task {
            do {
                if let label {
                    try await viewModel.updateLabel(label.id, name: name, body: bodyText, color: color, projectID: owner)
                } else {
                    onAdd(try await viewModel.addLabel(name: name, body: bodyText, color: color, projectID: owner))
                }
                dismiss()
            } catch {
                errorMessage = error.displayMessage
            }
        }
    }
}

#Preview {
    LabelFormView(viewModel: .sample())
}
