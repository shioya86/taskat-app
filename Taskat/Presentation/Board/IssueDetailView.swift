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
    @State private var titleDraft: String

    /// チェックリストの並べ替えの画面を開いているか。
    @State private var isReorderingChecklist = false

    /// 入力中の説明。反映するまでは Issue の説明とは別に持つ。
    @State private var bodyDraft: String

    /// タイトルが規則に違反していたときのメッセージ。
    @State private var titleError: String?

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
                .keyboardShortcut(.cancelAction)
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
        // 入力欄から離れたら、入力中のタイトルと説明を反映する。
        .onChange(of: focusedField) { oldValue, _ in
            switch oldValue {
            case .title: commitTitle()
            case .body: commitBody()
            case nil: break
            }
        }
        // 入力中のまま詳細パネルを閉じたり、別の Issue を選んだりしたときも、入力を失わないよう反映する。
        .onDisappear {
            commitTitle()
            commitBody()
        }
    }

    /// タイトルの入力欄。タブを切り替えても常に表示する。
    private var titleField: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField("タイトル", text: $titleDraft, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.title3.bold())
                .labelsHidden()
                .focused($focusedField, equals: .title)
                // 長いタイトルを折り返して見せるため複数行の入力欄にしているが、タイトルは 1 行の文なので、
                // Return では改行を入れずに確定する。
                .onKeyPress(.return) {
                    commitTitle()
                    return .handled
                }
            if let titleError {
                Text(titleError)
                    .font(.caption)
                    .foregroundStyle(.red)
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

        Section("情報") {
            Picker("ステータス", selection: statusBinding) {
                ForEach(viewModel.statuses) { status in
                    Text(status.name).tag(status.id)
                }
            }
            LabeledContent("優先度") {
                PriorityPicker(selection: priorityBinding)
                    .labelsHidden()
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
        }

        Section("ラベル") {
            LabelPicker(labels: viewModel.labels, selection: labelsBinding)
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
                onToggle: { viewModel.toggleChecklistItem($0, in: issue.id) },
                onAdd: { text in try await viewModel.addChecklistItem(to: issue.id, text: text) },
                onRemove: { viewModel.removeChecklistItem($0, from: issue.id) }
            )
        } header: {
            HStack {
                Text("チェックリスト")
                Spacer()
                Button("並べ替え…", systemImage: "arrow.up.arrow.down") {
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

    /// 入力中のタイトルを反映する。規則に違反していれば反映せず、理由を表示する。
    private func commitTitle() {
        Task {
            do {
                try await viewModel.retitleIssue(issue.id, to: titleDraft)
                titleError = nil
            } catch let error as DomainError {
                titleError = error.message
            } catch {
                titleError = error.localizedDescription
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

    /// 期限の有無。オンにしたときは今日を期限にする。
    private var hasDueDateBinding: Binding<Bool> {
        Binding(
            get: { issue.dueDate != nil },
            set: { viewModel.changeIssueDueDate(issue.id, to: $0 ? .now : nil) }
        )
    }

    private var dueDateBinding: Binding<Date> {
        Binding(
            get: { issue.dueDate ?? .now },
            set: { viewModel.changeIssueDueDate(issue.id, to: $0) }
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

private extension IssueCreator {
    /// 詳細パネルに表示する名前。
    var displayName: String {
        switch self {
        case .app: "ユーザー（手動）"
        case .rest: "REST API"
        case .mcp: "AI（MCP）"
        }
    }
}
