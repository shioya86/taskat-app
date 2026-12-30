//
//  IssueDetailView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// Issue の詳細。カンバンの右側の詳細パネルに表示する。
///
/// 表示と編集を分けず、各項目をその場で変更できる。変更は ViewModel を通して行う。
/// ステータス、優先度、期限、ラベルは選んだ時点で反映する。
/// タイトルは Return を押したときか入力欄から離れたとき、説明は入力欄から離れたときに反映する。
struct IssueDetailView: View {
    let issue: Issue
    let viewModel: BoardViewModel

    /// 閉じるボタンか Esc キーが押されたときに呼ばれる。
    let onClose: () -> Void

    /// 入力中のタイトル。反映するまでは Issue のタイトルとは別に持つ。
    /// ラベルの追加の画面を開いているか。
    @State private var isAddingLabel = false
    @State private var titleDraft: String

    /// チェックリストの並べ替えの画面を開いているか。
    @State private var isReorderingChecklist = false

    /// 編集の画面で編集しているチェックリストの項目。`nil` なら編集の画面を閉じている。
    @State private var editingChecklistItem: ChecklistItem?

    /// 入力中の説明。反映するまでは Issue の説明とは別に持つ。
    @State private var bodyDraft: String

    /// タイトルが規則に違反していたときのメッセージ。
    @State private var titleError: String?

    /// タイトルを書き換えている最中か。誤って書き換えないよう、ふだんはタイトルを文字として表示し、
    /// 鉛筆のボタンかダブルクリックで書き換えを始める。
    @State private var isEditingTitle = false

    @FocusState private var focusedField: Field?

    private enum Field {
        case title
        case body
    }

    /// 表示中のタブ。
    @State private var selectedTab: DetailTab = .details

    /// 詳細パネルのタブ。数が増えていく項目（チェックリスト、コメント）を、それぞれのタブに分ける。
    /// リンクは数が多くならないため、「詳細」タブに含める。
    private enum DetailTab: Hashable, CaseIterable {
        case details
        case checklist
        case comments
    }

    init(issue: Issue, viewModel: BoardViewModel, onClose: @escaping () -> Void) {
        self.issue = issue
        self.viewModel = viewModel
        self.onClose = onClose
        _titleDraft = State(initialValue: issue.title)
        _bodyDraft = State(initialValue: issue.body)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(issue.key.description)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    viewModel.copyInstructionForAI(issue)
                } label: {
                    Image(systemName: "doc.on.clipboard")
                }
                .buttonStyle(.borderless)
                .help("AI に渡す指示をコピー")
                Button {
                    viewModel.setIssueFlagged(issue.id, !issue.isFlagged)
                } label: {
                    Image(systemName: issue.isFlagged ? "flag.fill" : "flag")
                        .foregroundStyle(issue.isFlagged ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                }
                .buttonStyle(.borderless)
                .help(issue.isFlagged ? "「すぐやる」を外す" : "すぐやる")
                Button {
                    viewModel.issuePendingDeletion = issue
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .help("Issue を削除")
                Button(action: onClose) {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                // タイトルの書き換え中は、Esc を書き換えの取り消しに使うため、閉じるボタンには割り当てない。
                .keyboardShortcut(isEditingTitle ? nil : .cancelAction)
                .help("詳細を閉じる（Esc）")
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            titleField
                .padding(.horizontal, 20)
                .padding(.top, 8)

            Picker("表示", selection: $selectedTab) {
                ForEach(DetailTab.allCases, id: \.self) { tab in
                    Text(title(of: tab)).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 20)
            .padding(.top, 12)

            // タイトルとタブは上部に固定し、その下だけを切り替える。
            Form {
                switch selectedTab {
                case .details: detailsContent
                case .checklist: checklistSection
                case .comments: commentSection
                }
            }
            .formStyle(.grouped)
        }
        // 説明の入力欄から離れたら、入力中の説明を反映する。
        .onChange(of: focusedField) { oldValue, _ in
            switch oldValue {
            // タイトルは「保存」か Return で確定するため、入力欄から離れただけでは反映しない。
            // 離れたときに反映すると、「キャンセル」を押したときにも先に反映されてしまう。
            case .title: break
            case .body: commitBody()
            case nil: break
            }
        }
        // 入力中のまま詳細パネルを閉じたり、別の Issue を選んだりしたときも、入力を失わないよう反映する。
        .onDisappear {
            if isEditingTitle {
                commitTitle()
            }
            commitBody()
        }
    }

    /// タイトル。タブを切り替えても常に表示する。
    ///
    /// ふだんは文字として表示し、タイトルのすぐ後ろの鉛筆のボタンかダブルクリックで入力欄に切り替える。
    /// 入力欄では、「保存」か Return で確定し、「キャンセル」か Esc で取り消す。
    private var titleField: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isEditingTitle {
                // 書き換え中であることがひと目でわかるよう、枠のある入力欄にする。
                TextField("タイトル", text: $titleDraft, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .font(.title3.bold())
                    .labelsHidden()
                    .focused($focusedField, equals: .title)
                    // 長いタイトルを折り返して見せるため複数行の入力欄にしているが、タイトルは 1 行の文なので、
                    // Return では改行を入れずに確定する。
                    .onKeyPress(.return) {
                        commitTitle()
                        return .handled
                    }
                    .onExitCommand(perform: cancelTitleEditing)
                    .onAppear {
                        focusedField = .title
                    }
                HStack {
                    if let titleError {
                        Text(titleError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    } else {
                        Text("Return で保存、Esc でキャンセル")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("キャンセル", action: cancelTitleEditing)
                    Button("保存", action: commitTitle)
                        .buttonStyle(.borderedProminent)
                }
                .controlSize(.small)
            } else {
                // 鉛筆のボタンは、上の操作のボタン（すぐやる、削除、閉じる）から離し、タイトルのすぐ後ろに置く。
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(issue.title)
                        .font(.title3.bold())
                        .textSelection(.enabled)
                        .onTapGesture(count: 2, perform: startTitleEditing)
                    Button(action: startTitleEditing) {
                        Image(systemName: "pencil")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("タイトルを編集")
                    .accessibilityLabel("タイトルを編集")
                    Spacer(minLength: 0)
                }
            }
        }
    }

    /// タブに表示する名前。コメントのタブには件数を添える。
    private func title(of tab: DetailTab) -> String {
        switch tab {
        case .details: "詳細"
        case .checklist: issue.checklist.isEmpty ? "チェックリスト" : "チェックリスト (\(issue.checklist.count))"
        case .comments: commentCount == 0 ? "コメント" : "コメント (\(commentCount))"
        }
    }

    private var commentCount: Int {
        viewModel.commentCount(of: issue)
    }

    /// 「詳細」タブの中身。
    @ViewBuilder
    private var detailsContent: some View {
        // どんな Issue かをすぐ読めるよう、説明をいちばん上に置く。
        Section("説明") {
            TextField("説明", text: $bodyDraft, prompt: Text("説明を書く"), axis: .vertical)
                .lineLimit(3...12)
                .labelsHidden()
                .focused($focusedField, equals: .body)
        }

        if let remote = issue.remote {
            remoteSection(remote)
        }

        Section("情報") {
            Picker("プロジェクト", selection: Binding(
                get: { issue.projectID },
                set: { viewModel.requestProjectChange(of: issue, to: $0) }
            )) {
                ForEach(viewModel.projectChoices(for: issue)) { project in
                    Text(project.isArchived ? "\(project.name)（アーカイブ済み）" : project.name).tag(project.id)
                }
            }
            Picker("ステータス", selection: statusBinding) {
                ForEach(viewModel.statuses) { status in
                    Text(status.name).tag(status.id)
                }
            }
            // 完了のカテゴリのステータスのときだけ、終わり方を選べるようにする。
            if let resolution = viewModel.resolution(of: issue) {
                Picker("完了理由", selection: Binding(
                    get: { resolution },
                    set: { viewModel.changeIssueResolution(issue.id, to: $0) }
                )) {
                    ForEach(IssueResolution.allCases, id: \.self) { resolution in
                        Text(resolution.displayName).tag(resolution)
                    }
                }
            }
            LabeledContent("優先度") {
                PriorityPicker(selection: priorityBinding)
                    .labelsHidden()
            }
            Picker("取り組み", selection: initiativeBinding) {
                let choices = viewModel.initiativeChoices(for: issue)
                Text("なし").tag(Initiative.ID?.none)
                if !choices.isEmpty {
                    Divider()
                }
                ForEach(choices) { initiative in
                    Text(initiative.isArchived ? "\(initiative.name)（アーカイブ済み）" : initiative.name)
                        .tag(Initiative.ID?.some(initiative.id))
                }
            }
            Toggle("開始日を設定", isOn: hasStartDateBinding)
            if issue.startDate != nil {
                DatePicker("開始日", selection: startDateBinding, displayedComponents: .date)
            }
            Toggle("期限を設定", isOn: hasDueDateBinding)
            if issue.dueDate != nil {
                DatePicker("期限", selection: dueDateBinding, displayedComponents: .date)
                if viewModel.isOverdue(issue) {
                    Text("期限切れです")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            LabeledContent("作成日時", value: issue.createdAt.formatted(date: .numeric, time: .shortened))
            if let createdBy = issue.createdBy {
                LabeledContent("作成元", value: createdBy.displayName)
            }
            LabeledContent("更新日時", value: issue.updatedAt.formatted(date: .numeric, time: .shortened))
            if let completedAt = issue.completedAt {
                LabeledContent("完了日時", value: completedAt.formatted(date: .numeric, time: .shortened))
            }
        }

        Section("ラベル") {
            LabelPicker(labels: viewModel.labels(usableIn: issue.projectID), selection: labelsBinding) {
                isAddingLabel = true
            }
        }
        .sheet(isPresented: $isAddingLabel) {
            // 作ったラベルは、そのままこの Issue に付ける。
            LabelFormView(viewModel: viewModel, addingTo: issue.projectID) { label in
                viewModel.changeIssueLabels(issue.id, to: issue.labelIDs.union([label.id]))
            }
        }

        linksSection
    }

    /// 「チェックリスト」タブの中身。タイムラインで表示し、並べ替えは別の画面で行う。
    private var checklistSection: some View {
        Section {
            if !issue.checklist.isEmpty {
                ChecklistProgressView(items: issue.checklist)
            }
            ChecklistTimelineView(
                items: issue.checklist,
                emphasizesDueDates: !viewModel.isDone(issue),
                onSetState: { viewModel.setChecklistItemState($0, in: issue.id, to: $1) },
                onAdd: { text in try await viewModel.addChecklistItem(to: issue.id, text: text) },
                onRemove: { viewModel.removeChecklistItem($0, from: issue.id) },
                onEdit: { id in editingChecklistItem = issue.checklist.first { $0.id == id } }
            )
        } header: {
            HStack {
                Text("チェックリスト")
                Spacer()
                Button("並べ替え", systemImage: "arrow.up.arrow.down") {
                    isReorderingChecklist = true
                }
                .labelStyle(.titleAndIcon)
                .buttonStyle(.borderless)
                .disabled(issue.checklist.count < 2)
                .help("取りかかる順に並べ替える")
            }
        }
        .sheet(isPresented: $isReorderingChecklist) {
            ChecklistReorderView(viewModel: viewModel, issueID: issue.id)
        }
        .sheet(item: $editingChecklistItem) { item in
            ChecklistItemEditView(item: item, issueDueDate: issue.dueDate) { text, note, prerequisite, dueDate in
                try await viewModel.editChecklistItem(
                    item.id,
                    in: issue.id,
                    text: text,
                    note: note,
                    prerequisite: prerequisite,
                    dueDate: dueDate
                )
            }
        }
    }

    /// 同期の Issue の取り込み元と、最後に同期したときのリモートの状態。食い違いがあれば、いちばん上に要確認を出す。
    private func remoteSection(_ remote: RemoteSource) -> some View {
        let mismatches = viewModel.remoteMismatches(of: issue)
        return Section("リモート") {
            if !mismatches.isEmpty {
                Label(mismatchMessage(mismatches), systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            LabeledContent("サービス", value: remote.service)
            LabeledContent("外部の ID") {
                Link(remote.externalID, destination: remote.url)
            }
            LabeledContent("ステータス", value: "\(remote.status)（\(remote.category.displayName)）")
            LabeledContent("最後に同期", value: remote.syncedAt.formatted(date: .numeric, time: .shortened))
        }
    }

    private func mismatchMessage(_ mismatches: Set<RemoteMismatch>) -> String {
        let items = RemoteMismatch.allCases.filter(mismatches.contains).map { mismatch in
            switch mismatch {
            case .status: "完了かどうか"
            }
        }
        return "要確認：\(items.joined(separator: "と"))が、リモートと食い違っています。"
    }

    private var linksSection: some View {
        Section("リンク") {
            LinkListEditor(
                links: issue.links,
                onAdd: { url, title in try await viewModel.addLink(to: issue.id, url: url, title: title) },
                onRemove: { viewModel.removeLink($0, from: issue.id) }
            )
        }
    }

    /// 「コメント」タブの中身。
    private var commentSection: some View {
        Section("コメント") {
            CommentSection(
                comments: viewModel.comments(of: issue),
                onAdd: { body in try await viewModel.addComment(to: issue.id, body: body) },
                onRemove: { viewModel.removeComment($0) }
            )
        }
    }

    // MARK: - 反映

    /// タイトルの書き換えを始める。今のタイトルを入力欄に入れる。
    private func startTitleEditing() {
        titleDraft = issue.title
        titleError = nil
        isEditingTitle = true
    }

    /// タイトルの書き換えをやめ、入力した内容を捨てる。
    private func cancelTitleEditing() {
        titleDraft = issue.title
        titleError = nil
        isEditingTitle = false
    }

    /// 入力中のタイトルを反映し、書き換えを終える。規則に違反していれば書き換えを続け、理由を表示する。
    private func commitTitle() {
        Task {
            do {
                try await viewModel.retitleIssue(issue.id, to: titleDraft)
                titleError = nil
                isEditingTitle = false
            } catch {
                titleError = error.displayMessage
            }
        }
    }

    /// 入力中の説明を反映する。
    private func commitBody() {
        viewModel.updateIssueBody(issue.id, to: bodyDraft)
    }

    // MARK: - 選んだ時点で反映する項目

    private var statusBinding: Binding<Status.ID> {
        Binding(
            get: { issue.statusID },
            set: { viewModel.changeIssueStatus(issue.id, to: $0) }
        )
    }

    private var priorityBinding: Binding<IssuePriority?> {
        Binding(
            get: { issue.priority },
            set: { viewModel.changeIssuePriority(issue.id, to: $0) }
        )
    }

    /// 開始日の有無。オンにしたときは今日を開始日にする。ただし期限が今日より前なら、期限と同じ日にする。
    private var hasStartDateBinding: Binding<Bool> {
        Binding(
            get: { issue.startDate != nil },
            set: { isOn in
                let today = Date.now
                let start = issue.dueDate.map { min($0, today) } ?? today
                viewModel.changeIssueStartDate(issue.id, to: isOn ? start : nil)
            }
        )
    }

    private var startDateBinding: Binding<Date> {
        Binding(
            get: { issue.startDate ?? .now },
            set: { viewModel.changeIssueStartDate(issue.id, to: $0) }
        )
    }

    /// 期限の有無。オンにしたときは今日を期限にする。ただし開始日が今日より後なら、開始日と同じ日にする。
    private var hasDueDateBinding: Binding<Bool> {
        Binding(
            get: { issue.dueDate != nil },
            set: { isOn in
                let today = Date.now
                let due = issue.startDate.map { max($0, today) } ?? today
                viewModel.changeIssueDueDate(issue.id, to: isOn ? due : nil)
            }
        )
    }

    private var dueDateBinding: Binding<Date> {
        Binding(
            get: { issue.dueDate ?? .now },
            set: { viewModel.changeIssueDueDate(issue.id, to: $0) }
        )
    }

    private var initiativeBinding: Binding<Initiative.ID?> {
        Binding(
            get: { issue.initiativeID },
            set: { viewModel.changeIssueInitiative(issue.id, to: $0) }
        )
    }

    private var labelsBinding: Binding<Set<IssueLabel.ID>> {
        Binding(
            get: { issue.labelIDs },
            set: { viewModel.changeIssueLabels(issue.id, to: $0) }
        )
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    IssueDetailView(
        issue: viewModel.issues[3],
        viewModel: viewModel,
        onClose: {}
    )
        .frame(width: 420, height: 700)
}

extension IssueResolution {
    /// 画面に表示する名前。
    var displayName: String {
        switch self {
        case .done: "完了"
        case .wontDo: "修正しない"
        }
    }
}
