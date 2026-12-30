//
//  BoardViewModel.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import AppKit
import Observation
import SwiftUI

/// サイドバーとカンバンの表示に使うデータを持ち、利用者の操作をユースケースに伝える。
///
/// 表示に使うデータ（プロジェクト、Issue など）は、ユースケースから読み込んだものを手元に持つ。
/// データを変える操作はすべてユースケースを通し、成功したら手元のデータを結果で置き換える。
/// View はこの型のプロパティとメソッドだけを使う。
@Observable
final class BoardViewModel {
    @ObservationIgnored private let useCases: UseCases

    private(set) var projects: [Project] = []
    private(set) var statusList: StatusList
    private(set) var issues: [Issue] = []

    /// ラベルの一覧。名前順に並べて持つ。
    private(set) var labels: [IssueLabel] = []

    /// すべての Issue のコメント。
    private(set) var comments: [IssueComment] = []

    /// 取り組みの一覧。作った順に並べて持つ。
    private(set) var initiatives: [Initiative] = []

    /// 保存や読み込みに失敗したときのメッセージ。画面に知らせたら `nil` に戻す。
    var errorMessage: String?

    /// サイドバーで選択中の項目。切り替えると、Issue の選択は解除する。
    var selectedItem: SidebarItem? = .allIssues {
        didSet {
            if selectedItem != oldValue {
                selectedIssueID = nil
            }
        }
    }

    /// カンバンで選択中の Issue。選択中は詳細パネルを開く。
    var selectedIssueID: Issue.ID?

    /// Issue の追加画面を表示しているか。
    var isAddingIssue = false

    /// 新規 Issue の画面で、新しく作るか、リモートから取り込むか。画面を閉じると、新しく作るに戻る。
    var newIssueMode: NewIssueMode = .create

    /// 列の見出しの追加のボタンから開いたときの、作る先のステータス。
    /// ⌘N やメニューから開いたときは `nil` で、一番左の列にする。画面を閉じると `nil` に戻す。
    var newIssueStatusID: Status.ID?

    /// プロジェクトの追加画面を表示しているか。
    var isAddingProject = false

    /// 編集画面で編集中のプロジェクト。`nil` なら編集画面を表示しない。
    var editingProject: Project?

    /// 削除の確認を表示しているプロジェクト。`nil` なら確認を表示しない。
    var projectPendingDeletion: Project?

    /// 削除の確認を表示している Issue。`nil` なら確認を表示しない。
    var issuePendingDeletion: Issue?

    /// 別のプロジェクトへ移してよいかを確認中の移動。課題キーが変わるため、移す前に確認する。
    var pendingProjectChange: PendingProjectChange?

    /// 画面の下に短く出す知らせ。`nil` なら出さない。出してから少し経つと `nil` に戻す。
    private(set) var toastMessage: String?

    /// 最後に出した知らせの番号。続けて出したとき、前の知らせを消す処理が新しい知らせを消さないようにする。
    @ObservationIgnored private var toastSerial = 0

    /// 取り組みの追加画面を表示しているか。
    var isAddingInitiative = false

    /// 編集画面で編集中の取り組み。`nil` なら編集画面を表示しない。
    var editingInitiative: Initiative?

    /// 削除の確認を表示している取り組み。`nil` なら確認を表示しない。
    var initiativePendingDeletion: Initiative?

    /// 完了理由を選ぶ画面を表示している移動。`nil` なら表示しない。
    var pendingResolutionMove: PendingResolutionMove?

    /// 編集画面を開いているラベル。`nil` なら編集画面を表示しない。
    var editingLabel: IssueLabel?

    /// 削除の確認を表示しているラベル。`nil` なら確認を表示しない。
    var labelPendingDeletion: IssueLabel?

    /// 編集画面を開いているステータス。`nil` なら編集画面を表示しない。
    var editingStatus: Status?

    /// 削除の確認を表示しているステータス。`nil` なら確認を表示しない。
    var statusPendingDeletion: Status?

    /// ドラッグ中の Issue。ドロップ先が受け付けるかの判定に使う。
    var draggingIssueID: Issue.ID?

    /// ドロップしたときに Issue が入る位置。カードのあいだに線を表示するために使う。
    var dropIndicator: DropIndicator?

    /// 最後に始めた変更の処理。次の変更は、これが終わってから始める。
    @ObservationIgnored private var lastOperation: Task<Void, Never>?

    /// - Parameter snapshot: 初めから表示するデータ。プレビューで、読み込みを待たずに表示するために渡す。
    init(useCases: UseCases, snapshot: Snapshot? = nil) {
        self.useCases = useCases
        self.statusList = snapshot?.statusList ?? .defaults()
        if let snapshot {
            projects = snapshot.projects
            issues = snapshot.issues
            labels = snapshot.labels
            comments = snapshot.comments
            initiatives = snapshot.initiatives
        }
    }

    /// 初めから表示するデータ。
    struct Snapshot {
        var projects: [Project]
        var statusList: StatusList
        var issues: [Issue]
        var labels: [IssueLabel]
        var comments: [IssueComment]
        var initiatives: [Initiative] = []
    }

    /// すべてのデータを読み込む。アプリの起動時に呼ぶ。
    func load() async {
        do {
            statusList = try await useCases.statuses.load()
            projects = try await useCases.projects.list()
            issues = try await useCases.issues.list()
            labels = try await useCases.labels.list()
            comments = try await useCases.comments.list()
            initiatives = try await useCases.initiatives.list()
        } catch {
            report(error)
        }
    }

    // MARK: - 表示

    /// 選択中の項目の表示名。ウィンドウのタイトルに使う。何も選択されていなければ `nil`。
    var selectedItemTitle: String? {
        switch selectedItem {
        case .allIssues:
            "すべての Issue"
        case .flagged:
            "すぐやる"
        case .project(let id):
            projects.first { $0.id == id }?.name
        case .initiatives:
            "取り組み"
        case .timeline:
            "タイムライン"
        case .report:
            "レポート"
        case .statuses:
            "ステータス"
        case .labels:
            "ラベル"
        case nil:
            nil
        }
    }

    /// 「すべて」に表示する Issue の件数。アーカイブしたプロジェクトの Issue は数えない。
    var allIssuesCount: Int {
        let activeIDs = Set(activeProjects.map(\.id))
        return issues.count { activeIDs.contains($0.projectID) }
    }

    /// 「すぐやる」に表示する Issue の件数。アーカイブしたプロジェクトの Issue は数えない。
    var flaggedIssuesCount: Int {
        let activeIDs = Set(activeProjects.map(\.id))
        return issues.count { $0.isFlagged && activeIDs.contains($0.projectID) }
    }

    /// 開いているカンバンに並ぶ Issue。ページの見出しの件数に使う。
    var boardIssues: [Issue] {
        let projectIDs = Set(visibleProjects.map(\.id))
        return issues.filter { projectIDs.contains($0.projectID) && (selectedItem != .flagged || $0.isFlagged) }
    }

    /// アーカイブしていないプロジェクト。サイドバーの「プロジェクト」の一覧に、この順で並べる。
    var activeProjects: [Project] {
        projects.filter { !$0.isArchived }
    }

    /// アーカイブしたプロジェクト。サイドバーの「アーカイブ済み」に並べる。
    var archivedProjects: [Project] {
        projects.filter(\.isArchived)
    }

    /// サイドバーで選んでいるプロジェクトがアーカイブ済みか。
    /// サイドバーで選んでいるプロジェクト。プロジェクト以外を選んでいれば `nil`。
    var selectedProject: Project? {
        guard case .project(let id) = selectedItem else {
            return nil
        }
        return projects.first { $0.id == id }
    }

    /// 選択中の Issue。選択されていなければ `nil`。
    var selectedIssue: Issue? {
        issues.first { $0.id == selectedIssueID }
    }

    /// 詳細パネルを開いているか。`false` を設定すると、Issue の選択を解除して閉じる。
    var isDetailPresented: Bool {
        get { selectedIssueID != nil }
        set {
            if !newValue {
                selectedIssueID = nil
            }
        }
    }

    /// カンバンの列。左から右の順。
    var statuses: [Status] {
        statusList.statuses
    }

    /// カンバンの列の中を、プロジェクトごとの見出しで区切って表示するか。「すべて」と「すぐやる」を選んでいるときに区切る。
    var isGroupedByProject: Bool {
        selectedItem == .allIssues || selectedItem == .flagged
    }

    /// カンバンの代わりに、タイムラインを表示しているか。
    var isShowingTimeline: Bool {
        selectedItem == .timeline
    }

    /// カンバンの代わりに、取り組みの一覧を表示しているか。
    var isShowingInitiatives: Bool {
        selectedItem == .initiatives
    }

    /// カンバンの代わりに、レポートを表示しているか。
    var isShowingReport: Bool {
        selectedItem == .report
    }

    /// カンバンの代わりに、すべてのプロジェクトに共通の項目（ステータス、ラベル）の一覧を表示しているか。
    var isShowingSharedSettings: Bool {
        selectedItem == .statuses || selectedItem == .labels
    }

    /// 指定されたステータスの列に表示する Issue を、プロジェクトごとにまとめたもの。
    ///
    /// サイドバーの選択に合うプロジェクトを、サイドバーの並び順で返す。
    /// Issue が 1 件もないプロジェクトも含める（見出しだけを表示する）。各まとまりの Issue は列内の順序で並べる。
    func issueGroups(in status: Status) -> [IssueGroup] {
        visibleProjects.map { project in
            IssueGroup(project: project, status: status, issues: cellIssues(projectID: project.id, statusID: status.id))
        }
    }

    /// 指定されたプロジェクトとステータスの組み合わせの Issue を、列内の順序で返す。
    /// 「すぐやる」を選んでいるときは、印のある Issue だけを返す。
    private func cellIssues(projectID: Project.ID, statusID: Status.ID) -> [Issue] {
        issues
            .filter { $0.projectID == projectID && $0.statusID == statusID }
            .filter { selectedItem != .flagged || $0.isFlagged }
            .sorted { $0.position < $1.position }
    }

    /// サイドバーの選択に合うプロジェクト。
    private var visibleProjects: [Project] {
        switch selectedItem {
        case .allIssues:
            activeProjects
        case .flagged:
            // 印のある Issue がないプロジェクトは、見出しも出さない。
            activeProjects.filter { project in issues.contains { $0.projectID == project.id && $0.isFlagged } }
        case .project(let id):
            // アーカイブしたプロジェクトも、サイドバーの「アーカイブ済み」から選べば表示する。
            projects.filter { $0.id == id }
        case .timeline, .initiatives, .report, .statuses, .labels, nil:
            []
        }
    }

    /// Issue が属するステータス。
    func status(of issue: Issue) -> Status? {
        statusList.status(id: issue.statusID)
    }

    /// Issue が完了のカテゴリのステータスにあるかどうか。
    func isDone(_ issue: Issue) -> Bool {
        status(of: issue)?.category == .done
    }

    /// Issue が期限切れかどうか。ステータスが見つからない場合は期限切れとしない。
    func isOverdue(_ issue: Issue) -> Bool {
        guard let status = status(of: issue) else {
            return false
        }
        return issue.isOverdue(statusCategory: status.category)
    }

    // MARK: - Issue の追加

    /// Issue を追加できるか。アーカイブしていないプロジェクトが 1 つもなければ追加できない。
    var canAddIssue: Bool {
        !activeProjects.isEmpty
    }

    /// Issue の追加画面で、初めから選んでおくプロジェクト。
    ///
    /// サイドバーでアーカイブしていないプロジェクトを選んでいればそのプロジェクト、それ以外は一番上のプロジェクト。
    var defaultProjectIDForNewIssue: Project.ID? {
        if case .project(let id) = selectedItem, activeProjects.contains(where: { $0.id == id }) {
            return id
        }
        return activeProjects.first?.id
    }

    /// Issue の件数を、カテゴリごとと期限切れに分けて、見出しに並べる形で返す。期限切れが 0 件なら、その項目は入れない。
    func countItems(of issues: [Issue]) -> [CountList.Item] {
        var todo = 0, inProgress = 0, done = 0, overdue = 0
        for issue in issues {
            guard let category = status(of: issue)?.category else {
                continue
            }
            switch category {
            case .todo: todo += 1
            case .inProgress: inProgress += 1
            case .done: done += 1
            }
            if issue.isOverdue(statusCategory: category) {
                overdue += 1
            }
        }
        var items: [CountList.Item] = [
            .init(title: "未着手", count: todo, systemImage: "circle"),
            .init(title: "進行中", count: inProgress, systemImage: "circle.lefthalf.filled"),
            .init(title: "完了", count: done, systemImage: "checkmark.circle"),
        ]
        if overdue > 0 {
            items.append(.init(title: "期限切れ", count: overdue, systemImage: "exclamationmark.triangle", isWarning: true))
        }
        return items
    }

    /// プロジェクトの削除の確認の本文。消える Issue の件数を示す。
    func projectDeletionMessage(for project: Project) -> String {
        let count = issueCount(in: project.id)
        let labelMessage = labels.contains { $0.projectID == project.id } ? "このプロジェクトのラベルも削除されます。" : ""
        if count == 0 {
            return "このプロジェクトには Issue がありません。\(labelMessage)この操作は取り消せません。"
        }
        return "所属する \(count) 件の Issue と、そのコメントもすべて削除されます。\(labelMessage)この操作は取り消せません。"
    }

    /// Issue の追加画面で、初めに選んでおくステータス。列の見出しの追加のボタンから開いたときはその列、それ以外は一番左の列。
    var defaultStatusIDForNewIssue: Status.ID {
        newIssueStatusID ?? statusList.first.id
    }

    /// 列の見出しの追加のボタンから、その列のステータスを選んだ状態で、Issue の追加画面を開く。
    func beginAddingIssue(statusID: Status.ID) {
        newIssueStatusID = statusID
        isAddingIssue = true
    }

    /// Issue の追加画面で、初めから「すぐやる」の印を付けておくか。サイドバーで「すぐやる」を選んでいるときに付ける。
    var defaultFlagForNewIssue: Bool {
        selectedItem == .flagged
    }

    /// Issue を追加し、追加した Issue を選択して詳細パネルを開く。
    ///
    /// - Throws: Domain の規則に違反したら `DomainError`。
    func addIssue(
        projectID: Project.ID,
        title: String,
        statusID: Status.ID? = nil,
        body: String,
        dueDate: Date?,
        priority: IssuePriority? = .default,
        isFlagged: Bool = false,
        labelIDs: Set<IssueLabel.ID> = [],
        links: [ExternalLink] = [],
        checklist: [ChecklistItem] = []
    ) async throws {
        let issue = try await serialized {
            try await self.useCases.issues.create(
                projectID: projectID,
                title: title,
                statusID: statusID,
                body: body,
                dueDate: dueDate,
                priority: priority,
                isFlagged: isFlagged,
                labelIDs: labelIDs,
                links: links,
                checklist: checklist,
                createdBy: .app
            )
        }
        issues.append(issue)

        // 別のプロジェクトを表示中なら、追加先のプロジェクトに切り替えてから選択する。
        if case .project(let id) = selectedItem, id != projectID {
            selectedItem = .project(projectID)
        }
        selectedIssueID = issue.id
    }

    /// リモートの Issue を、同期の Issue として取り込み、選択する。新しく作ったら `true` を返す。
    ///
    /// 同じサービスと外部の ID の同期の Issue がすでにあれば、新しく作らず、その取り込み元の状態だけを更新する（`false` を返す）。
    ///
    /// - Throws: 値が規則に違反している、プロジェクトがない、アーカイブ済みのときは `DomainError`。
    func importRemoteIssue(
        projectID: Project.ID,
        service: String,
        externalID: String,
        url: String,
        remoteStatus: String,
        category: StatusCategory,
        remoteTitle: String,
        title: String?,
        body: String
    ) async throws -> Bool {
        guard let project = projects.first(where: { $0.id == projectID }) else {
            throw DomainError.projectNotFound(id: projectID)
        }
        let result = try await serialized {
            let remote = try RemoteSource(
                service: service,
                externalID: externalID,
                url: url,
                status: remoteStatus,
                category: category,
                title: remoteTitle
            )
            return try await self.useCases.issues.importRemote(
                remote,
                intoProjectWithKey: project.key.rawValue,
                title: title,
                body: body,
                createdBy: .app
            )
        }
        // 取り込むと、ステータスの移動で同じプロジェクトの Issue の並びも変わりうるため、読み直す。
        issues = try await useCases.issues.list()

        if case .project(let id) = selectedItem, id != result.issue.projectID {
            selectedItem = .project(result.issue.projectID)
        }
        selectedIssueID = result.issue.id
        return result.isNew
    }

    // MARK: - AI に渡す

    /// AI エージェントに作業を頼む文をクリップボードに入れ、コピーしたことを知らせる。
    /// AI エージェントは Taskat の MCP サーバーにつながっている前提とし、課題キーから最新の内容を読ませる。
    func copyInstructionForAI(_ issue: Issue) {
        let text = "Taskat の \(issue.key.description)「\(issue.title)」を進めてください。"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast("\(issue.key.description) の指示をコピーしました")
    }

    /// 課題キー（例：WORK-12）をコピーする。
    func copyKey(of issue: Issue) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(issue.key.description, forType: .string)
        showToast("\(issue.key.description) をコピーしました")
    }

    /// 画面の下に知らせを出し、2 秒後に消す。
    private func showToast(_ message: String) {
        toastSerial += 1
        let serial = toastSerial
        toastMessage = message
        // VoiceOver でも、知らせが出たことがわかるようにする。
        AccessibilityNotification.Announcement(message).post()
        Task {
            try? await Task.sleep(for: .seconds(2))
            if toastSerial == serial {
                toastMessage = nil
            }
        }
    }

    // MARK: - プロジェクト

    /// プロジェクトを追加し、サイドバーで選択する。
    ///
    /// - Throws: Domain の規則に違反したら `DomainError`。
    func addProject(
        name: String,
        key: String,
        body: String = "",
        links: [ExternalLink] = [],
        color: PaletteColor = .blue,
        icon: ProjectIcon = .folder
    ) async throws {
        let project = try await serialized {
            try await self.useCases.projects.create(name: name, key: key, body: body, links: links, color: color, icon: icon)
        }
        projects = try await useCases.projects.list()
        selectedItem = .project(project.id)
    }

    /// プロジェクトの名前、説明、リンク、色、アイコンをまとめて変更する。どれかが規則に違反していれば、どれも変更しない。
    ///
    /// - Throws: 名前が空、同じ URL のリンクがあるときは `DomainError`。
    func updateProject(
        _ projectID: Project.ID,
        name: String,
        body: String,
        links: [ExternalLink],
        color: PaletteColor,
        icon: ProjectIcon
    ) async throws {
        let project = try await serialized {
            try await self.useCases.projects.update(projectID, name: name, body: body, links: links, color: color, icon: icon)
        }
        if let index = projects.firstIndex(where: { $0.id == projectID }) {
            projects[index] = project
        }
    }

    /// プロジェクトを削除する。所属する Issue と、その Issue のコメントもまとめて削除する。
    func deleteProject(_ projectID: Project.ID) {
        perform {
            try await self.useCases.projects.delete(projectID)
            let removedIssueIDs = Set(self.issues.filter { $0.projectID == projectID }.map(\.id))
            self.comments.removeAll { removedIssueIDs.contains($0.issueID) }
            self.issues.removeAll { $0.projectID == projectID }
            self.projects.removeAll { $0.id == projectID }
            self.labels.removeAll { $0.projectID == projectID }

            if self.selectedItem == .project(projectID) {
                self.selectedItem = .allIssues
            }
            if let selectedIssueID = self.selectedIssueID, removedIssueIDs.contains(selectedIssueID) {
                self.selectedIssueID = nil
            }
        }
    }

    /// サイドバーの「プロジェクト」の一覧で、並び順を変える。「すべて」の表示の区切りも、この順番に並ぶ。
    ///
    /// 引数の意味は SwiftUI の `onMove` と同じで、番号はアーカイブしていないプロジェクトの一覧での位置。
    /// `destination` は、移す前の一覧での挿入位置。
    /// ドラッグした行がすぐに動くよう、手元の並び順を先に変えてから保存する。
    func moveProjects(fromOffsets source: IndexSet, toOffset destination: Int) {
        var active = activeProjects
        active.move(fromOffsets: source, toOffset: destination)
        projects = active + archivedProjects

        let order = active.map(\.id)
        perform {
            try await self.useCases.projects.reorder(order)
        }
    }

    /// プロジェクトをアーカイブする。サイドバーの「アーカイブ済み」に移り、「すべて」の表示から消える。
    func archiveProject(_ projectID: Project.ID) {
        perform {
            try await self.useCases.projects.archive(projectID)
            self.projects = try await self.useCases.projects.list()
        }
    }

    /// プロジェクトのアーカイブを解除する。サイドバーの「プロジェクト」の一覧の末尾に戻る。
    func unarchiveProject(_ projectID: Project.ID) {
        perform {
            try await self.useCases.projects.unarchive(projectID)
            self.projects = try await self.useCases.projects.list()
        }
    }

    /// プロジェクトに所属する Issue の件数。
    func issueCount(in projectID: Project.ID) -> Int {
        issues.count { $0.projectID == projectID }
    }

    // MARK: - 取り組み

    /// 取り組みを追加する。
    ///
    /// - Throws: 名前が空、長すぎる、ほかの取り組みと同じ名前のときは `DomainError`。
    func addInitiative(name: String, body: String, targetDate: Date?) async throws {
        _ = try await serialized {
            try await self.useCases.initiatives.create(name: name, body: body, targetDate: targetDate)
        }
        initiatives = try await useCases.initiatives.list()
    }

    /// 取り組みの名前、説明、目標の日付をまとめて変更する。`targetDate` に `nil` を渡すと、目標の日付を外す。
    ///
    /// - Throws: 名前が空、長すぎる、ほかの取り組みと同じ名前のときは `DomainError`。
    func updateInitiative(_ initiativeID: Initiative.ID, name: String, body: String, targetDate: Date?) async throws {
        let initiative = try await serialized {
            try await self.useCases.initiatives.update(initiativeID, name: name, body: body, targetDate: .some(targetDate))
        }
        if let index = initiatives.firstIndex(where: { $0.id == initiativeID }) {
            initiatives[index] = initiative
        }
    }

    /// 取り組みを削除する。属していた Issue は、取り組みなしになる。
    func deleteInitiative(_ initiativeID: Initiative.ID) {
        perform {
            let changed = try await self.useCases.initiatives.delete(initiativeID)
            self.apply(changed)
            self.initiatives.removeAll { $0.id == initiativeID }
        }
    }

    /// 取り組みをアーカイブする。属する Issue はそのまま残す。
    func archiveInitiative(_ initiativeID: Initiative.ID) {
        changeInitiative(initiativeID) { try await $0.archive(initiativeID) }
    }

    /// 取り組みのアーカイブを解除する。
    func unarchiveInitiative(_ initiativeID: Initiative.ID) {
        changeInitiative(initiativeID) { try await $0.unarchive(initiativeID) }
    }

    private func changeInitiative(_ initiativeID: Initiative.ID, _ change: @escaping (InitiativeUseCases) async throws -> Initiative) {
        perform {
            let initiative = try await change(self.useCases.initiatives)
            if let index = self.initiatives.firstIndex(where: { $0.id == initiativeID }) {
                self.initiatives[index] = initiative
            }
        }
    }

    /// アーカイブしていない取り組みを、一覧に並べる順で返す。目標の日付の近い順に並べ、日付のないものは最後に作った順で並べる。
    var sortedInitiatives: [Initiative] {
        initiatives.filter { !$0.isArchived }.sorted(by: Initiative.isOrderedBefore)
    }

    /// アーカイブした取り組みを、一覧に並べる順で返す。
    var archivedInitiatives: [Initiative] {
        initiatives.filter(\.isArchived).sorted(by: Initiative.isOrderedBefore)
    }

    /// Issue の取り組みの選択肢。アーカイブしていない取り組みに加え、その Issue がアーカイブした取り組みに入っていれば、それも含める。
    func initiativeChoices(for issue: Issue) -> [Initiative] {
        let current = initiatives.filter { $0.isArchived && $0.id == issue.initiativeID }
        return sortedInitiatives + current
    }

    /// 取り組みの進み具合。アーカイブしたプロジェクトの Issue も数える。
    func progress(of initiative: Initiative) -> InitiativeProgress {
        initiative.progress(of: issues)
    }

    /// ガントチャートに描く、取り組みの帯。
    ///
    /// 属する Issue のいちばん早い開始日（開始日がなければ作成日）から、いちばん遅い期限まで。
    /// 期限のある Issue が 1 つもなければ、今日までの終わりの決まっていない帯にする。Issue がなければ、取り組みを作った日から描く。
    func timelineSpan(of initiative: Initiative) -> TimelineSpan {
        let own = issues.filter { $0.initiativeID == initiative.id }
        let start = own.map { $0.startDate ?? $0.createdAt }.min() ?? initiative.createdAt
        if let end = own.compactMap(\.dueDate).max() {
            return TimelineSpan(start: start, end: end, isOpenEnded: false)
        }
        return TimelineSpan(start: start, end: .now, isOpenEnded: true)
    }

    /// ガントチャートに描く、Issue の帯。
    ///
    /// 開始日（なければ作成日）から期限まで。期限がなければ、終わった Issue は完了日まで、終わっていない Issue は今日までの終わりの決まっていない帯にする。
    func timelineSpan(of issue: Issue) -> TimelineSpan {
        let start = issue.startDate ?? issue.createdAt
        if let dueDate = issue.dueDate {
            return TimelineSpan(start: start, end: dueDate, isOpenEnded: false)
        }
        if let completedAt = issue.completedAt {
            return TimelineSpan(start: start, end: completedAt, isOpenEnded: false)
        }
        return TimelineSpan(start: start, end: .now, isOpenEnded: true)
    }

    /// 取り組みに属する、終わっていない Issue。カンバンの列の順（左から右）、列の中の順に並べる。
    func remainingIssues(in initiative: Initiative) -> [Issue] {
        let order = Dictionary(uniqueKeysWithValues: statuses.enumerated().map { ($1.id, $0) })
        return issues
            .filter { $0.initiativeID == initiative.id && $0.completedAt == nil }
            .sorted { lhs, rhs in
                let l = order[lhs.statusID] ?? .max
                let r = order[rhs.statusID] ?? .max
                return l != r ? l < r : lhs.position < rhs.position
            }
    }

    /// 取り組みに属する、終わった Issue。新しく終わった順に並べる。
    func completedIssues(in initiative: Initiative) -> [Issue] {
        issues
            .filter { $0.initiativeID == initiative.id && $0.completedAt != nil }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    /// 取り組みに属する Issue の件数。アーカイブしたプロジェクトの Issue も数える。
    func issueCount(inInitiative initiativeID: Initiative.ID) -> Int {
        issues.count { $0.initiativeID == initiativeID }
    }

    /// Issue が属する取り組み。属していなければ `nil`。
    func initiative(of issue: Issue) -> Initiative? {
        issue.initiativeID.flatMap { id in initiatives.first { $0.id == id } }
    }

    // MARK: - タイムライン

    /// タイムラインに並べるプロジェクト。アーカイブしたものは含めない。
    var timelineProjects: [TimelineProject] {
        activeProjects.map { project in
            TimelineProject(project: project, issues: issues.filter { $0.projectID == project.id })
        }
    }

    // MARK: - レポート

    /// レポートの画面で選んでいる条件。
    var reportSettings = ReportSettings()

    /// 選んでいる条件のレポート。手元に読み込んである Issue から作るため、Issue を変えるとすぐに反映される。
    /// 期間の指定が規則に違反していれば、そのエラー。
    var currentReport: Result<Report, any Error> {
        Result {
            try Report(
                period: reportSettings.period,
                grouping: reportSettings.grouping,
                issues: issues,
                projects: projects,
                labels: labels,
                includeWontDo: reportSettings.includesWontDo
            )
        }
    }

    // MARK: - ラベル

    /// ラベルを追加し、追加したラベルを返す。`projectID` が `nil` なら、すべてのプロジェクトで使う共通のラベルにする。
    ///
    /// - Throws: Domain の規則に違反したら `DomainError`。
    func addLabel(name: String, body: String, color: PaletteColor, projectID: Project.ID?) async throws -> IssueLabel {
        let label = try await serialized {
            try await self.useCases.labels.create(name: name, body: body, color: color, projectID: projectID)
        }
        labels = try await useCases.labels.list()
        return label
    }

    /// ラベルの名前、説明、色、属するプロジェクトをまとめて変更する。使えなくなった Issue からは、ラベルを外す。
    ///
    /// - Throws: 名前が空、長すぎる、ほかのラベルと同じ名前のときは `DomainError`。
    func updateLabel(_ labelID: IssueLabel.ID, name: String, body: String, color: PaletteColor, projectID: Project.ID?) async throws {
        let result = try await serialized {
            try await self.useCases.labels.update(labelID, name: name, body: body, color: color, projectID: projectID)
        }
        apply(result.changedIssues)
        labels = try await useCases.labels.list()
    }

    /// ラベルの名前。別々のプロジェクトに同じ名前のラベルがあれば、プロジェクトの名前を添える（例：「バグ修正（開発）」）。
    func distinctName(of label: IssueLabel) -> String {
        guard labels.contains(where: { $0.id != label.id && $0.name.isSameName(as: label.name) }),
              let project = projects.first(where: { $0.id == label.projectID }) else {
            return label.name
        }
        return "\(label.name)（\(project.name)）"
    }

    /// 指定されたプロジェクトの Issue に付けられるラベル。
    func labels(usableIn projectID: Project.ID) -> [IssueLabel] {
        labels.filter { $0.isUsable(in: projectID) }
    }

    /// ラベルを指定されたプロジェクトのものにすると、ラベルが外れる Issue の件数。
    func issueCount(withLabel labelID: IssueLabel.ID, outside projectID: Project.ID) -> Int {
        issues.count { $0.labelIDs.contains(labelID) && $0.projectID != projectID }
    }

    /// ラベルを削除する。付いていた Issue からも外す。
    func deleteLabel(_ labelID: IssueLabel.ID) {
        perform {
            let changed = try await self.useCases.labels.delete(labelID)
            self.apply(changed)
            self.labels.removeAll { $0.id == labelID }
        }
    }

    /// ラベルが付いている Issue の件数。
    func issueCount(withLabel labelID: IssueLabel.ID) -> Int {
        issues.count { $0.labelIDs.contains(labelID) }
    }

    // MARK: - ステータス

    /// ステータスを一番右に追加する。
    ///
    /// - Throws: 名前が空、長すぎる、ほかのステータスと同じ名前のときは `DomainError`。
    func addStatus(name: String, category: StatusCategory) async throws {
        statusList = try await serialized {
            try await self.useCases.statuses.add(name: name, category: category)
        }
    }

    /// ステータスの名前とカテゴリをまとめて変更する。完了のカテゴリから変えたときは、Issue の完了理由が外れる。
    ///
    /// - Throws: 名前が空、長すぎる、ほかのステータスと同じ名前のときは `DomainError`。
    func updateStatus(_ statusID: Status.ID, name: String, category: StatusCategory) async throws {
        let result = try await serialized {
            try await self.useCases.statuses.update(statusID, name: name, category: category)
        }
        statusList = result.statusList
        apply(result.changedIssues)
    }

    /// ステータスの一覧で、並び順を変える。カンバンの列も同じ順に並ぶ。
    ///
    /// 引数の意味は SwiftUI の `onMove` と同じ。ドラッグした行がすぐに動くよう、手元の並び順を先に変えてから保存する。
    func moveStatuses(fromOffsets source: IndexSet, toOffset destination: Int) {
        var ordered = statusList.statuses
        ordered.move(fromOffsets: source, toOffset: destination)
        if let reordered = try? StatusList(ordered) {
            statusList = reordered
        }

        let order = ordered.map(\.id)
        perform {
            self.statusList = try await self.useCases.statuses.reorder(order)
        }
    }

    /// ステータスを削除する。Issue が残っていれば、`destinationID` のステータスの列へ移す。
    ///
    /// - Throws: 最後の 1 つ、Issue が残っているのに移動先がないときは `DomainError`。
    func deleteStatus(_ statusID: Status.ID, movingIssuesTo destinationID: Status.ID?) async throws {
        let result = try await serialized {
            try await self.useCases.statuses.delete(statusID, movingIssuesTo: destinationID)
        }
        withAnimation {
            statusList = result.statusList
            apply(result.movedIssues)
        }
    }

    /// ステータスにある Issue の件数。アーカイブしたプロジェクトの Issue も数える。
    func issueCount(inStatus statusID: Status.ID) -> Int {
        issues.count { $0.statusID == statusID }
    }

    /// Issue に付いているラベル。ラベルの一覧と同じ名前順に並べる。
    func labels(of issue: Issue) -> [IssueLabel] {
        labels.filter { issue.labelIDs.contains($0.id) }
    }

    // MARK: - ドラッグによる移動

    /// ドラッグ中の Issue を、指定されたまとまりに落とせるか。Issue は別のプロジェクトへは移せない。
    func canDrop(into group: IssueGroup) -> Bool {
        guard let draggingIssueID, let issue = issues.first(where: { $0.id == draggingIssueID }) else {
            return false
        }
        return issue.projectID == group.project.id
    }

    /// ドラッグを始めたときに呼ぶ。ドラッグ中の Issue を記録し、終わったら記録と強調表示を消す。
    ///
    /// SwiftUI の従来のドラッグの仕組みには、ドラッグの終了を知らせる手段がない。
    /// そこで、マウスのボタンが離されるのを 0.1 秒ごとに確かめて終了とみなす。
    /// 落とした場合も、取り消した場合も、ウィンドウの外で離した場合も、同じように検知できる。
    func beginDragging(_ issueID: Issue.ID) {
        draggingIssueID = issueID
        dragEndWatcher?.cancel()
        dragEndWatcher = Task { [weak self] in
            while NSEvent.pressedMouseButtons & 1 != 0 {
                try? await Task.sleep(for: .milliseconds(100))
            }
            // ドロップの処理（moveIssue）が先に終わるよう、少し待ってから消す。
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, let self, self.draggingIssueID == issueID else {
                return
            }
            self.draggingIssueID = nil
            self.dropIndicator = nil
        }
    }

    /// ドラッグの終了を見張るタスク。
    @ObservationIgnored private var dragEndWatcher: Task<Void, Never>?

    /// ドラッグ中に、指定されたまとまりをどう見せるか。ドラッグしていなければ `nil`。
    func dropState(for group: IssueGroup) -> DropState? {
        guard draggingIssueID != nil else {
            return nil
        }
        return canDrop(into: group) ? .allowed : .disallowed
    }

    /// Issue を指定されたステータスへ移し、`targetID` の Issue の前に入れる。`targetID` が `nil` なら末尾に入れる。
    ///
    /// 完了のカテゴリ以外から完了のカテゴリへ移すときは、すぐには移さず、完了理由を選ぶ画面を出す。
    func moveIssue(id: Issue.ID, toStatus statusID: Status.ID, before targetID: Issue.ID?) {
        if needsResolution(id, toStatus: statusID) {
            pendingResolutionMove = PendingResolutionMove(issueID: id, statusID: statusID, targetID: targetID)
            return
        }
        perform {
            let changed = try await self.useCases.issues.move(id, toStatus: statusID, before: targetID)
            withAnimation {
                self.apply(changed)
            }
        }
    }

    /// Issue の移動先に選べるプロジェクト。アーカイブしたものは、今そこに属しているときだけ含める。
    func projectChoices(for issue: Issue) -> [Project] {
        projects.filter { !$0.isArchived || $0.id == issue.projectID }
    }

    /// Issue を別のプロジェクトへ移してよいかの確認を始める。
    func requestProjectChange(of issue: Issue, to projectID: Project.ID) {
        guard projectID != issue.projectID, let project = projects.first(where: { $0.id == projectID }) else {
            return
        }
        let carriedOver = labels.carriedOver(issue.labelIDs, to: projectID)
        let keptNames = labels.filter { carriedOver.contains($0.id) }.map(\.name)
        pendingProjectChange = PendingProjectChange(
            issue: issue,
            project: project,
            removedLabels: labels(of: issue).filter { label in !keptNames.contains { $0.isSameName(as: label.name) } }
        )
    }

    /// Issue を別のプロジェクトへ移し、新しい課題キーを知らせる。
    ///
    /// 元のプロジェクトのカンバンを開いていれば、Issue が見えなくなるため、詳細パネルを閉じる。
    func changeProject(_ change: PendingProjectChange) {
        perform {
            let changed = try await self.useCases.issues.changeProject(of: change.issue.id, to: change.project.id)
            withAnimation {
                self.apply(changed)
            }
            guard let moved = changed.first(where: { $0.id == change.issue.id }) else {
                return
            }
            if case .project(let id) = self.selectedItem, id != moved.projectID, self.selectedIssueID == moved.id {
                self.selectedIssueID = nil
            }
            self.showToast("\(change.issue.key) を \(moved.key) に移しました")
        }
    }

    // MARK: - Issue の編集

    /// Issue のタイトルを変更する。
    ///
    /// - Throws: タイトルが空、または長すぎるときは `DomainError`。
    func retitleIssue(_ issueID: Issue.ID, to title: String) async throws {
        var changes = IssueChanges()
        changes.title = title
        let issue = try await serialized {
            try await self.useCases.issues.update(issueID, with: changes)
        }
        apply([issue])
    }

    /// Issue の説明を変更する。
    func updateIssueBody(_ issueID: Issue.ID, to body: String) {
        updateIssue(issueID) { $0.body = body }
    }

    /// Issue のステータスを変更する。ドラッグで別の列へ移したときと同じく、移動先の列の末尾に入れる。
    ///
    /// 完了のカテゴリ以外から完了のカテゴリへ移すときは、すぐには移さず、完了理由を選ぶ画面を出す。
    func changeIssueStatus(_ issueID: Issue.ID, to statusID: Status.ID) {
        if needsResolution(issueID, toStatus: statusID) {
            pendingResolutionMove = PendingResolutionMove(issueID: issueID, statusID: statusID, targetID: nil)
            return
        }
        perform {
            let changed = try await self.useCases.issues.changeStatus(issueID, to: statusID)
            self.apply(changed)
        }
    }

    /// 完了理由を選ぶ画面で選ばれた完了理由で、Issue を移す。
    func confirmPendingResolutionMove(_ resolution: IssueResolution) {
        guard let move = pendingResolutionMove else {
            return
        }
        pendingResolutionMove = nil
        perform {
            let changed = try await self.useCases.issues.move(
                move.issueID,
                toStatus: move.statusID,
                before: move.targetID,
                resolution: resolution
            )
            withAnimation {
                self.apply(changed)
            }
        }
    }

    /// 完了理由を選ぶ画面を閉じ、Issue を移さない。
    func cancelPendingResolutionMove() {
        pendingResolutionMove = nil
    }

    /// Issue の完了理由を変更する。
    func changeIssueResolution(_ issueID: Issue.ID, to resolution: IssueResolution) {
        updateIssue(issueID) { $0.resolution = resolution }
    }

    /// 画面に表示する完了理由。完了のカテゴリのステータスでなければ `nil`。
    func resolution(of issue: Issue) -> IssueResolution? {
        status(of: issue).flatMap { issue.resolution(in: $0.category) }
    }

    /// 同期の Issue で、Taskat の値とリモートの値が食い違っている項目。空なら要確認ではない。
    func remoteMismatches(of issue: Issue) -> Set<RemoteMismatch> {
        status(of: issue).map { issue.remoteMismatches(statusCategory: $0.category) } ?? []
    }

    /// 完了のカテゴリ以外から完了のカテゴリへ移すか。移すなら、完了理由を選んでもらう。
    private func needsResolution(_ issueID: Issue.ID, toStatus statusID: Status.ID) -> Bool {
        guard let issue = issues.first(where: { $0.id == issueID }),
              let destination = statuses.first(where: { $0.id == statusID }) else {
            return false
        }
        return destination.category == .done && status(of: issue)?.category != .done
    }

    /// Issue の開始日を変更する。`nil` を渡すと開始日を外す。期限より後にすると、エラーを知らせて変えない。
    func changeIssueStartDate(_ issueID: Issue.ID, to startDate: Date?) {
        updateIssue(issueID) { $0.startDate = .some(startDate) }
    }

    /// Issue の期限を変更する。`nil` を渡すと期限を外す。
    func changeIssueDueDate(_ issueID: Issue.ID, to dueDate: Date?) {
        updateIssue(issueID) { $0.dueDate = .some(dueDate) }
    }

    /// Issue の優先度を変更する。`nil` を渡すと優先度なしにする。
    func changeIssuePriority(_ issueID: Issue.ID, to priority: IssuePriority?) {
        updateIssue(issueID) { $0.priority = .some(priority) }
    }

    /// Issue の「すぐやる」の印を付ける、または外す。
    func setIssueFlagged(_ issueID: Issue.ID, _ flagged: Bool) {
        updateIssue(issueID) { $0.isFlagged = flagged }
    }

    /// Issue が属する取り組みを変更する。`nil` を渡すと取り組みなしにする。
    func changeIssueInitiative(_ issueID: Issue.ID, to initiativeID: Initiative.ID?) {
        updateIssue(issueID) { $0.initiativeID = .some(initiativeID) }
    }

    /// Issue に付けるラベルを変更する。存在しないラベルの id は外す。
    func changeIssueLabels(_ issueID: Issue.ID, to labelIDs: Set<IssueLabel.ID>) {
        updateIssue(issueID) { $0.labelIDs = labelIDs }
    }

    /// Issue の項目を 1 つ変える。変える項目を `edit` で `IssueChanges` に書き込む。
    private func updateIssue(_ issueID: Issue.ID, _ edit: (inout IssueChanges) -> Void) {
        var changes = IssueChanges()
        edit(&changes)
        performOnIssue { [changes] in try await $0.update(issueID, with: changes) }
    }

    /// Issue を削除する。その Issue のコメントもまとめて削除する。削除した Issue を選択していたら、詳細パネルを閉じる。
    func deleteIssue(_ issueID: Issue.ID) {
        perform {
            let changed = try await self.useCases.issues.delete(issueID)
            if self.selectedIssueID == issueID {
                self.selectedIssueID = nil
            }
            withAnimation {
                self.comments.removeAll { $0.issueID == issueID }
                self.issues.removeAll { $0.id == issueID }
                self.apply(changed)
            }
        }
    }

    // MARK: - リンク

    /// Issue にリンクを追加する。
    ///
    /// - Throws: URL の形式が正しくない、表示名が長すぎる、同じ URL がすでにあるときは `DomainError`。
    func addLink(to issueID: Issue.ID, url: String, title: String) async throws {
        let issue = try await serialized {
            try await self.useCases.issues.addLink(to: issueID, url: url, title: title)
        }
        apply([issue])
    }

    /// Issue からリンクを外す。
    func removeLink(_ linkID: ExternalLink.ID, from issueID: Issue.ID) {
        performOnIssue { try await $0.removeLink(linkID, from: issueID) }
    }

    // MARK: - チェックリスト

    /// Issue のチェックリストに項目を加える。
    ///
    /// - Throws: 文が空、または長すぎるときは `DomainError`。
    func addChecklistItem(to issueID: Issue.ID, text: String) async throws {
        let issue = try await serialized {
            try await self.useCases.issues.addChecklistItem(to: issueID, text: text)
        }
        apply([issue])
    }

    /// チェックリストの項目の状態（未完了、完了、取りやめ）を変える。
    func setChecklistItemState(_ itemID: ChecklistItem.ID, in issueID: Issue.ID, to state: ChecklistItemState) {
        performOnIssue { try await $0.updateChecklistItem(itemID, in: issueID, state: state) }
    }

    /// チェックリストの項目を並べ替える。並べ替えの画面の `List` の `onMove` から呼ぶ。
    func moveChecklistItems(in issueID: Issue.ID, fromOffsets offsets: IndexSet, toOffset destination: Int) {
        guard let issue = issues.first(where: { $0.id == issueID }) else {
            return
        }
        var ids = issue.checklist.map(\.id)
        ids.move(fromOffsets: offsets, toOffset: destination)
        performOnIssue { try await $0.reorderChecklist(ids, in: issueID) }
    }

    /// チェックリストの項目の文、やることの詳細、先に終わらせること、期限を変更する。規則に違反していれば `DomainError` を投げる。
    func editChecklistItem(
        _ itemID: ChecklistItem.ID,
        in issueID: Issue.ID,
        text: String,
        note: String,
        prerequisite: String,
        dueDate: Date?
    ) async throws {
        let issue = try await serialized {
            try await self.useCases.issues.updateChecklistItem(
                itemID,
                in: issueID,
                text: text,
                note: note,
                prerequisite: prerequisite,
                dueDate: .some(dueDate)
            )
        }
        apply([issue])
    }

    /// チェックリストの項目を削除する。
    func removeChecklistItem(_ itemID: ChecklistItem.ID, from issueID: Issue.ID) {
        performOnIssue { try await $0.removeChecklistItem(itemID, from: issueID) }
    }

    // MARK: - コメント

    /// Issue のコメント。古い順に並べる。
    func comments(of issue: Issue) -> [IssueComment] {
        comments
            .filter { $0.issueID == issue.id }
            .sorted { $0.createdAt < $1.createdAt }
    }

    /// Issue のコメントの件数。
    func commentCount(of issue: Issue) -> Int {
        comments.count { $0.issueID == issue.id }
    }

    /// Issue にコメントを付ける。コメントは Issue の内容の変更ではないため、Issue の更新日時は変えない。
    ///
    /// - Throws: 本文が空、または長すぎるときは `DomainError`。
    func addComment(to issueID: Issue.ID, body: String) async throws {
        let comment = try await serialized {
            try await self.useCases.comments.add(to: issueID, body: body, createdBy: .app)
        }
        comments.append(comment)
    }

    /// コメントを削除する。
    func removeComment(_ commentID: IssueComment.ID) {
        perform {
            try await self.useCases.comments.remove(commentID)
            self.comments.removeAll { $0.id == commentID }
        }
    }

    // MARK: - 変更の実行

    /// 変更の処理を、前の変更が終わってから実行する。
    ///
    /// ユースケースは「読み込んで、変えて、保存する」を非同期に行うため、2 つの変更を同時に始めると、
    /// 後から保存した変更が先の変更を上書きして消すおそれがある。そのため、変更は 1 つずつ順番に実行する。
    private func serialized<T: Sendable>(_ operation: @escaping @MainActor () async throws -> T) async throws -> T {
        let previous = lastOperation
        let task = Task { @MainActor in
            await previous?.value
            return try await operation()
        }
        lastOperation = Task { _ = await task.result }
        return try await task.value
    }

    /// 変更の処理を順番に実行し、失敗したら画面に知らせる。結果を待たない操作（選択やドラッグ）に使う。
    private func perform(_ operation: @escaping @MainActor () async throws -> Void) {
        Task {
            do {
                try await serialized(operation)
            } catch {
                report(error)
            }
        }
    }

    /// Issue を 1 つ変える処理を順番に実行し、結果で手元の Issue を置き換える。
    private func performOnIssue(_ operation: @escaping @MainActor (IssueUseCases) async throws -> Issue) {
        perform {
            let issue = try await operation(self.useCases.issues)
            self.apply([issue])
        }
    }

    /// 手元の Issue を、ユースケースが返した Issue で置き換える。
    private func apply(_ updated: [Issue]) {
        for issue in updated {
            if let index = issues.firstIndex(where: { $0.id == issue.id }) {
                issues[index] = issue
            } else {
                issues.append(issue)
            }
        }
    }

    /// 失敗を画面に知らせる。Domain の規則の違反なら、その説明を出す。
    private func report(_ error: any Error) {
        if error is DomainError {
            errorMessage = error.displayMessage
        } else {
            errorMessage = "保存または読み込みに失敗しました。（\(error.localizedDescription)）"
        }
    }

    // MARK: - 選択

    /// カードがクリックされたときに呼ぶ。選択中のカードをもう一度クリックすると、選択を解除する。
    func toggleSelection(of issue: Issue) {
        selectedIssueID = (selectedIssueID == issue.id) ? nil : issue.id
    }
}

// MARK: - PendingProjectChange

/// 確認中の、別のプロジェクトへの Issue の移動。
struct PendingProjectChange {
    let issue: Issue
    let project: Project

    /// 移動先に同じ名前のラベルがなく、外れるラベル。
    let removedLabels: [IssueLabel]

    /// 確認の本文。
    var message: String {
        let keyMessage = "課題キーが新しくなり、\(issue.key) では開けなくなります。"
        guard !removedLabels.isEmpty else {
            return keyMessage
        }
        return keyMessage + "移動先にないラベル（\(removedLabels.map(\.name).joined(separator: "、"))）は外れます。"
    }
}

// MARK: - IssueGroup

/// カンバンの 1 列の中で、同じプロジェクトに属する Issue のまとまり。
struct IssueGroup: Identifiable {
    let project: Project
    let status: Status
    let issues: [Issue]

    var id: Project.ID {
        project.id
    }
}

// MARK: - DropState

/// ドラッグ中のまとまりの状態。
enum DropState: Equatable {
    /// ドラッグ中の Issue を落とせる（同じプロジェクト）。
    case allowed

    /// ドラッグ中の Issue を落とせない（別のプロジェクト）。
    case disallowed
}

// MARK: - DropIndicator

/// ドロップしたときに Issue が入る位置。
enum DropIndicator: Equatable {
    /// 指定された Issue のカードの前。
    case before(Issue.ID)

    /// 指定されたまとまり（プロジェクトとステータスの組み合わせ）の末尾。
    case end(projectID: Project.ID, statusID: Status.ID)
}

/// ガントチャートの 1 本の帯の期間。日付は、その日の始まりにそろえて持つ。終わりの日も帯に含める。
struct TimelineSpan: Equatable {
    let start: Date
    let end: Date

    /// 終わりが決まっておらず、今日までを仮に描いているか。
    let isOpenEnded: Bool

    /// 始まりが終わりより後になる（期限より後に作った Issue など）ときは、終わりの日の 1 日だけの帯にする。
    init(start: Date, end: Date, isOpenEnded: Bool) {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: end)
        self.start = min(calendar.startOfDay(for: start), end)
        self.end = end
        self.isOpenEnded = isOpenEnded
    }
}

/// 完了理由を選んでから行う、Issue の移動。
struct PendingResolutionMove: Equatable {
    let issueID: Issue.ID
    let statusID: Status.ID
    /// この Issue の直前に入れる。`nil` なら列の末尾に入れる。
    let targetID: Issue.ID?
}
