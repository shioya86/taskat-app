//
//  NewIssueView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// Issue の追加画面。シートとして表示する。
///
/// ステータスは、選んだプロジェクトのものから選ぶ。
struct NewIssueView: View {
    let viewModel: BoardViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var projectID: Project.ID?
    @State private var statusID: Status.ID?
    @State private var title = ""
    @State private var bodyText = ""
    @State private var hasDueDate = false
    @State private var dueDate = Date.now
    @State private var selectedLabelIDs: Set<IssueLabel.ID> = []
    @State private var isAddingLabel = false
    @State private var priority: IssuePriority? = .default
    @State private var isFlagged = false
    @State private var links: [ExternalLink] = []
    @State private var checklist: [ChecklistItem] = []
    @State private var errorMessage: String?

    /// タイトルの文字数。Domain と同じく、前後の空白を除いて数える。
    private var titleLength: Int {
        title.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    /// 選んでいるプロジェクトの Issue に付けられるラベル。
    private var usableLabels: [IssueLabel] {
        projectID.map(viewModel.labels(usableIn:)) ?? []
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.newIssueMode == .create ? "新規 Issue" : "リモートの Issue を取り込む")
                        .font(.title2.bold())
                    Text(viewModel.newIssueMode == .create
                         ? "プロジェクトの、選んだステータスの列の末尾に Issue を追加します。"
                         : "GitHub Issues や Jira などの Issue を、同期の Issue として作ります。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                // 新しく作るか、リモートから取り込むかを切り替える。取り込めることに気付けるよう、画面の一番上に置く。
                Picker("作り方", selection: $viewModel.newIssueMode) {
                    ForEach(NewIssueMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            switch viewModel.newIssueMode {
            case .create:
                form
            case .importRemote:
                RemoteIssueImportForm(viewModel: viewModel)
            }
        }
        .onDisappear {
            viewModel.newIssueMode = .create
            viewModel.newIssueStatusID = nil
            viewModel.newIssueProjectID = nil
        }
    }

    private var form: some View {
        Form {
            Section {
                Picker("プロジェクト", selection: $projectID) {
                    ForEach(viewModel.activeProjects) { project in
                        Text("\(project.name) (\(project.key.rawValue))")
                            .tag(Optional(project.id))
                    }
                }
                Picker("ステータス", selection: $statusID) {
                    ForEach(projectID.map(viewModel.statuses(in:)) ?? []) { status in
                        Text(status.name)
                            .tag(Optional(status.id))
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
                PriorityPicker(selection: $priority)
                Toggle("すぐやる", isOn: $isFlagged)
            }

            Section("ラベル") {
                LabelPicker(labels: usableLabels, selection: $selectedLabelIDs) {
                    isAddingLabel = true
                }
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
        .sheet(isPresented: $isAddingLabel) {
            LabelFormView(viewModel: viewModel, addingTo: projectID) { label in
                selectedLabelIDs.insert(label.id)
            }
        }
        // プロジェクトを選び直したら、選んでいたステータスとラベルを、そのプロジェクトのものに替える。
        .onChange(of: projectID) { _, newProjectID in
            if let newProjectID {
                statusID = viewModel.statusID(matching: statusID, in: newProjectID)
                selectedLabelIDs = viewModel.labels.carriedOver(selectedLabelIDs, to: newProjectID)
            }
        }
        .onAppear {
            projectID = viewModel.defaultProjectIDForNewIssue
            statusID = viewModel.defaultStatusIDForNewIssue
            isFlagged = viewModel.defaultFlagForNewIssue
        }
    }

    /// 作成前のリンクの一覧に加える。規則は Issue に保存するときと同じものを、ここで先に確かめる。
    private func addLink(url: String, title: String) throws {
        let link = try ExternalLink(url: url, title: title)
        guard !links.contains(where: { $0.url == link.url }) else {
            throw DomainError.duplicateLink(link.url)
        }
        links.append(link)
    }

    private func create() {
        guard let projectID else {
            return
        }
        Task {
            do {
                try await viewModel.addIssue(
                    projectID: projectID,
                    title: title,
                    statusID: statusID,
                    body: bodyText,
                    dueDate: hasDueDate ? dueDate : nil,
                    priority: priority,
                    isFlagged: isFlagged,
                    labelIDs: selectedLabelIDs,
                    links: links,
                    checklist: checklist
                )
                dismiss()
            } catch {
                errorMessage = error.displayMessage
            }
        }
    }
}

/// 新規 Issue の画面の作り方。
enum NewIssueMode: CaseIterable, Identifiable {
    /// Taskat で新しく作る。
    case create

    /// リモートの Issue を、同期の Issue として取り込む。
    case importRemote

    var id: Self { self }

    var title: String {
        switch self {
        case .create: "新しく作る"
        case .importRemote: "リモートから取り込む"
        }
    }
}

#Preview {
    NewIssueView(viewModel: .sample())
}
