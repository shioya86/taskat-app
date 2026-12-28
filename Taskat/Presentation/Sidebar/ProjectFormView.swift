//
//  ProjectFormView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// プロジェクトの追加と編集の画面。シートとして表示する。
///
/// `project` に `nil` を渡すと追加、プロジェクトを渡すとその編集の画面になる。
/// キーは作成後に変更できないため、編集の画面では表示だけにする。
/// キーに入力された小文字は、その場で大文字に変換する。
struct ProjectFormView: View {
    let viewModel: BoardViewModel

    /// 編集するプロジェクト。`nil` なら新しく追加する。
    let project: Project?

    @Environment(\.dismiss) private var dismiss

    /// 削除の確認を出しているか。
    @State private var isConfirmingDeletion = false
    @State private var name: String
    @State private var key: String
    @State private var bodyText: String
    @State private var links: [ExternalLink]
    @State private var color: PaletteColor
    @State private var icon: ProjectIcon
    @State private var errorMessage: String?

    init(viewModel: BoardViewModel, project: Project? = nil) {
        self.viewModel = viewModel
        self.project = project
        _name = State(initialValue: project?.name ?? "")
        _key = State(initialValue: project?.key.rawValue ?? "")
        _bodyText = State(initialValue: project?.body ?? "")
        _links = State(initialValue: project?.links ?? [])
        _color = State(initialValue: project?.color ?? .blue)
        _icon = State(initialValue: project?.icon ?? .folder)
    }

    private var isEditing: Bool {
        project != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text(isEditing ? "プロジェクトを編集" : "新規プロジェクト")
                    .font(.title2.bold())
                Text(isEditing ? "プロジェクトの情報を変更します。" : "Issue をまとめるプロジェクトを追加します。")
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
                    .disabled(isEditing)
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

            Section("色とアイコン") {
                PaletteColorPicker(selection: $color)
                ProjectIconPicker(selection: $icon, color: color)
            }

            Section("説明") {
                TextField("説明", text: $bodyText, prompt: Text("プロジェクトの目的や、入れる Issue の範囲など"), axis: .vertical)
                    .lineLimit(3...8)
                    .labelsHidden()
            }

            Section("リンク") {
                LinkListEditor(
                    links: links,
                    onAdd: addLink,
                    onRemove: { id in links.removeAll { $0.id == id } }
                )
            }

            if let project {
                manageSection(project)
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        // 欄が多く縦に長くなるため、高さを決めて、収まらない分はスクロールで見せる。
        .frame(width: 420, height: 560)
        .alert(
            "プロジェクト「\(project?.name ?? "")」を削除しますか？",
            isPresented: $isConfirmingDeletion
        ) {
            Button("削除", role: .destructive) {
                if let project {
                    viewModel.deleteProject(project.id)
                }
                dismiss()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            if let project {
                Text(viewModel.projectDeletionMessage(for: project))
            }
        }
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

    /// 編集のときだけ、フォームの最後に置く、アーカイブと削除。入力中の変更は保存しない。
    private func manageSection(_ project: Project) -> some View {
        Section {
            if project.isArchived {
                Button("アーカイブを解除") {
                    viewModel.unarchiveProject(project.id)
                    dismiss()
                }
            } else {
                Button("アーカイブ") {
                    viewModel.archiveProject(project.id)
                    dismiss()
                }
            }
            Button("プロジェクトを削除", role: .destructive) {
                isConfirmingDeletion = true
            }
        } header: {
            Text("管理")
        } footer: {
            Text(project.isArchived
                 ? "アーカイブを解除すると、サイドバーの一覧の末尾に戻ります。"
                 : "アーカイブすると、サイドバーの一覧と「すべて」から隠れます。Issue は残ります。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// 保存前のリンクの一覧に加える。規則はプロジェクトに保存するときと同じものを、ここで先に確かめる。
    private func addLink(url: String, title: String) throws {
        let link = try ExternalLink(url: url, title: title)
        try ExternalLink.checkNoDuplicates(links + [link])
        links.append(link)
    }

    private func save() {
        Task {
            do {
                if let project {
                    try await viewModel.updateProject(project.id, name: name, body: bodyText, links: links, color: color, icon: icon)
                } else {
                    try await viewModel.addProject(name: name, key: key, body: bodyText, links: links, color: color, icon: icon)
                }
                dismiss()
            } catch {
                errorMessage = error.displayMessage
            }
        }
    }
}

#Preview {
    ProjectFormView(viewModel: .sample())
}
