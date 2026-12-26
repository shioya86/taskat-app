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
    @State private var selectedLabelIDs: Set<IssueLabel.ID> = []
    @State private var priority: IssuePriority? = .default
    @State private var links: [IssueLink] = []
    @State private var checklist: [ChecklistItem] = []
    @State private var errorMessage: String?

    /// タイトルの文字数。Domain と同じく、前後の空白を除いて数える。
    private var titleLength: Int {
        title.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text("新規 Issue")
                    .font(.title2.bold())
                Text("プロジェクトに Issue を追加します。作成した Issue は一番左の列に入ります。")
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
            Section {
                Picker("プロジェクト", selection: $projectID) {
                    ForEach(viewModel.projects) { project in
                        Text("\(project.name) (\(project.key.rawValue))")
                            .tag(Optional(project.id))
                    }
                }
            }

            // グループ表示のフォームでは、項目名を付けると入力欄が右寄せになる。
            // 項目名は見出しに出し、入力欄は行の幅いっぱいの左寄せにする。
            Section("タイトル") {
                TextField("タイトル", text: $title, prompt: Text("簡潔に（例：ログイン画面の不具合を直す）"))
                    .labelsHidden()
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
                Picker("優先度", selection: $priority) {
                    Text(IssuePriority?.none.title).tag(IssuePriority?.none)
                    ForEach(IssuePriority.allCases, id: \.self) { option in
                        Text(option.title).tag(Optional(option))
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("ラベル") {
                labelPicker
            }

            Section("チェックリスト") {
                ChecklistEditor(
                    items: checklist,
                    onAdd: { text in checklist.append(try ChecklistItem(text: text)) },
                    onToggle: { id in
                        if let index = checklist.firstIndex(where: { $0.id == id }) {
                            checklist[index].isDone.toggle()
                        }
                    },
                    onRemove: { id in checklist.removeAll { $0.id == id } }
                )
            }

            Section("リンク") {
                LinkListEditor(
                    links: links,
                    onAdd: addLink,
                    onRemove: { id in links.removeAll { $0.id == id } }
                )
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
        // 欄が多く縦に長くなるため、高さを決めて、収まらない分はスクロールで見せる。
        .frame(width: 480, height: 600)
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

    /// ラベルの札を並べ、押すたびに付け外しする。付けたラベルには印を付けて濃く表示する。
    @ViewBuilder
    private var labelPicker: some View {
        if viewModel.labels.isEmpty {
            Text("ラベルはまだありません。設定（⌘,）の「ラベル」で追加できます。")
                .font(.callout)
                .foregroundStyle(.secondary)
        } else {
            FlowLayout(spacing: 6) {
                ForEach(viewModel.labels) { label in
                    let isSelected = selectedLabelIDs.contains(label.id)
                    Button {
                        if isSelected {
                            selectedLabelIDs.remove(label.id)
                        } else {
                            selectedLabelIDs.insert(label.id)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(label.color.color)
                            Text(label.name)
                        }
                        .font(.callout)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(label.color.color.opacity(isSelected ? 0.25 : 0.08), in: Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 作成前のリンクの一覧に加える。規則は Issue に保存するときと同じものを、ここで先に確かめる。
    private func addLink(url: String, title: String) throws {
        let link = try IssueLink(url: url, title: title)
        guard !links.contains(where: { $0.url == link.url }) else {
            throw DomainError.duplicateLink(link.url)
        }
        links.append(link)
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
                dueDate: hasDueDate ? dueDate : nil,
                priority: priority,
                labelIDs: selectedLabelIDs,
                links: links,
                checklist: checklist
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
