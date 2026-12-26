//
//  BoardViewModel.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import AppKit
import Observation

/// サイドバーとカンバンの表示に使うデータを持つ。
///
/// 試作の間は、仮データを自分で持つ。
/// ユースケースとリポジトリができたら、それらを呼ぶ形に置き換える。
/// View はこの型のプロパティとメソッドだけを使い、置き換えの影響を受けないようにする。
@Observable
final class BoardViewModel {
    private(set) var projects: [Project]
    private(set) var statusList: StatusList
    private(set) var issues: [Issue]

    /// ラベルの一覧。名前順に並べて持つ。
    private(set) var labels: [IssueLabel]

    /// サイドバーで選択中の項目。切り替えると、Issue の選択は解除する。
    var selectedItem: SidebarItem? {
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

    /// プロジェクトの追加画面を表示しているか。
    var isAddingProject = false

    /// ドラッグ中の Issue。ドロップ先が受け付けるかの判定に使う。
    var draggingIssueID: Issue.ID?

    /// ドロップしたときに Issue が入る位置。カードのあいだに線を表示するために使う。
    var dropIndicator: DropIndicator?

    /// プロジェクトごとに最後に振った Issue の番号。
    ///
    /// 本来はリポジトリ（Data 層）が持つカウンター。リポジトリができるまでの代わり。
    private var lastIssueNumbers: [Project.ID: Int]

    init(projects: [Project], statusList: StatusList, issues: [Issue], labels: [IssueLabel] = []) {
        self.projects = projects
        self.statusList = statusList
        self.issues = issues
        self.labels = labels.sorted(by: Self.labelOrder)
        self.lastIssueNumbers = Dictionary(
            issues.map { ($0.projectID, $0.key.number) },
            uniquingKeysWith: max
        )
        self.selectedItem = .allIssues
    }

    /// 選択中の項目の表示名。ウィンドウのタイトルに使う。何も選択されていなければ `nil`。
    var selectedItemTitle: String? {
        switch selectedItem {
        case .allIssues:
            "すべての Issue"
        case .project(let id):
            projects.first { $0.id == id }?.name
        case nil:
            nil
        }
    }

    /// すべての Issue の件数。
    var allIssuesCount: Int {
        issues.count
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

    /// カンバンの列の中を、プロジェクトごとの見出しで区切って表示するか。「すべて」を選んでいるときに区切る。
    var isGroupedByProject: Bool {
        selectedItem == .allIssues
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
    private func cellIssues(projectID: Project.ID, statusID: Status.ID) -> [Issue] {
        issues
            .filter { $0.projectID == projectID && $0.statusID == statusID }
            .sorted { $0.position < $1.position }
    }

    /// サイドバーの選択に合うプロジェクト。
    private var visibleProjects: [Project] {
        switch selectedItem {
        case .allIssues:
            projects
        case .project(let id):
            projects.filter { $0.id == id }
        case nil:
            []
        }
    }

    /// Issue が属するステータス。
    func status(of issue: Issue) -> Status? {
        statusList.status(id: issue.statusID)
    }

    /// Issue が期限切れかどうか。ステータスが見つからない場合は期限切れとしない。
    func isOverdue(_ issue: Issue) -> Bool {
        guard let status = status(of: issue) else {
            return false
        }
        return issue.isOverdue(statusCategory: status.category)
    }

    // MARK: - 追加

    /// Issue を追加できるか。プロジェクトが 1 つもなければ追加できない。
    var canAddIssue: Bool {
        !projects.isEmpty
    }

    /// Issue の追加画面で、初めから選んでおくプロジェクト。
    ///
    /// サイドバーでプロジェクトを選んでいればそのプロジェクト、それ以外は一番上のプロジェクト。
    var defaultProjectIDForNewIssue: Project.ID? {
        if case .project(let id) = selectedItem {
            return id
        }
        return projects.first?.id
    }

    /// Issue を追加し、追加した Issue を選択して詳細パネルを開く。
    ///
    /// 番号の採番は、本来はリポジトリの仕事。リポジトリができるまでの代わりにここで行う。
    ///
    /// - Throws: Domain の規則に違反したら `DomainError`。
    func addIssue(
        projectID: Project.ID,
        title: String,
        body: String,
        dueDate: Date?,
        priority: IssuePriority? = .default,
        labelIDs: Set<IssueLabel.ID> = []
    ) throws {
        guard let project = projects.first(where: { $0.id == projectID }) else {
            throw DomainError.projectNotFound(id: projectID)
        }
        // ラベルが存在するかの確認は、本来はユースケースの仕事。ユースケースができるまでの代わりにここで行う。
        let knownLabelIDs = Set(labels.map(\.id))
        if let unknown = labelIDs.first(where: { !knownLabelIDs.contains($0) }) {
            throw DomainError.labelNotFound(id: unknown)
        }
        let number = (lastIssueNumbers[projectID] ?? 0) + 1
        let statusID = statusList.first.id
        let issue = try Issue(
            projectID: projectID,
            key: IssueKey(projectKey: project.key, number: number),
            title: title,
            body: body,
            statusID: statusID,
            dueDate: dueDate,
            priority: priority,
            position: cellIssues(projectID: projectID, statusID: statusID).count,
            labelIDs: labelIDs
        )
        issues.append(issue)
        lastIssueNumbers[projectID] = number

        // 別のプロジェクトを表示中なら、追加先のプロジェクトに切り替えてから選択する。
        if case .project(let id) = selectedItem, id != projectID {
            selectedItem = .project(projectID)
        }
        selectedIssueID = issue.id
    }

    /// プロジェクトを追加し、サイドバーで選択する。
    ///
    /// キーの重複の確認は、本来はユースケースの仕事。ユースケースができるまでの代わりにここで行う。
    ///
    /// - Throws: Domain の規則に違反したら `DomainError`。
    func addProject(name: String, key: String) throws {
        let projectKey = try ProjectKey(key)
        guard !projects.contains(where: { $0.key == projectKey }) else {
            throw DomainError.duplicateProjectKey(projectKey.rawValue)
        }
        let project = try Project(key: projectKey, name: name)
        projects.append(project)
        selectedItem = .project(project.id)
    }

    /// ラベルを追加する。
    ///
    /// 名前の重複の確認は、本来はユースケースの仕事。ユースケースができるまでの代わりにここで行う。
    ///
    /// - Throws: Domain の規則に違反したら `DomainError`。
    func addLabel(name: String, color: LabelColor) throws {
        let label = try IssueLabel(name: name, color: color)
        guard !labels.contains(where: { $0.name.caseInsensitiveCompare(label.name) == .orderedSame }) else {
            throw DomainError.duplicateLabelName(label.name)
        }
        labels.append(label)
        labels.sort(by: Self.labelOrder)
    }

    /// Issue に付いているラベル。ラベルの一覧と同じ名前順に並べる。
    func labels(of issue: Issue) -> [IssueLabel] {
        labels.filter { issue.labelIDs.contains($0.id) }
    }

    /// ラベルの並び順。名前順で、数字は数の大きさで比べる（例：「v2」は「v10」より前）。
    private static func labelOrder(_ a: IssueLabel, _ b: IssueLabel) -> Bool {
        a.name.localizedStandardCompare(b.name) == .orderedAscending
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
    /// 移動元と移動先の組み合わせの列内の順序を、0 からの連番に振り直す。
    /// 本来はユースケースの仕事。ユースケースができるまでの代わりにここで行う。
    func moveIssue(id: Issue.ID, toStatus statusID: Status.ID, before targetID: Issue.ID?) {
        guard targetID != id,
              let moving = issues.first(where: { $0.id == id }),
              statusList.status(id: statusID) != nil
        else {
            return
        }
        let sourceStatusID = moving.statusID

        var destination = cellIssues(projectID: moving.projectID, statusID: statusID).filter { $0.id != id }
        let insertIndex = targetID.flatMap { target in destination.firstIndex { $0.id == target } } ?? destination.count
        destination.insert(moving, at: insertIndex)

        if sourceStatusID != statusID {
            updateIssue(id: id) { $0.changeStatus(to: statusID) }
            renumber(cellIssues(projectID: moving.projectID, statusID: sourceStatusID))
        }
        renumber(destination)
    }

    /// 並び順のとおりに、列内の順序を 0 からの連番に振り直す。
    private func renumber(_ orderedIssues: [Issue]) {
        for (position, issue) in orderedIssues.enumerated() {
            updateIssue(id: issue.id) { $0.updatePosition(position) }
        }
    }

    private func updateIssue(id: Issue.ID, _ update: (inout Issue) -> Void) {
        guard let index = issues.firstIndex(where: { $0.id == id }) else {
            return
        }
        update(&issues[index])
    }

    // MARK: - 選択

    /// カードがクリックされたときに呼ぶ。選択中のカードをもう一度クリックすると、選択を解除する。
    func toggleSelection(of issue: Issue) {
        selectedIssueID = (selectedIssueID == issue.id) ? nil : issue.id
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

// MARK: - 仮データ

extension BoardViewModel {
    /// 試作用の仮データ。値はすべて固定で規則を満たすので、`try!` で作る。
    ///
    /// 期限は今日からの日数で指定する（負の値は過去の日付）。いつ起動しても期限切れの例が含まれるようにするため。
    static func sample() -> BoardViewModel {
        let statusList = StatusList.defaults()
        let todo = statusList.statuses[0].id
        let inProgress = statusList.statuses[1].id
        let done = statusList.statuses[2].id

        let samples: [(key: String, name: String, issues: [(title: String, body: String, statusID: UUID, dueInDays: Int?)])] = [
            ("WORK", "仕事", [
                ("見積書を送る", "先方の担当者に PDF で送る。\n金額は先週の打ち合わせで合意した内容に合わせる。", todo, -2),
                ("定例会議の議事録をまとめる", "", todo, nil),
                ("来期の予算案を確認する", "", todo, 10),
                ("提案資料を作る", "来週の打ち合わせまでに初版を作る。\n- 現状の課題\n- 改善案と効果\n- スケジュール", inProgress, 3),
                ("経費精算を提出する", "", done, -5),
                ("新メンバーのアカウントを申請する", "", done, nil),
            ]),
            ("HOME", "私用", [
                ("粗大ごみの回収を申し込む", "", todo, 7),
                ("確定申告の書類をそろえる", "源泉徴収票、医療費の領収書、ふるさと納税の受領証明書をそろえる。", inProgress, 30),
                ("エアコンのフィルターを掃除する", "", done, nil),
            ]),
            ("HOBBY", "趣味", [
                ("読みかけの本を読み終える", "", todo, nil),
                ("写真を整理してアルバムを作る", "", todo, 0),
                ("自転車のタイヤを交換する", "前輪のみ。サイズは 700x28C。", inProgress, nil),
            ]),
        ]

        let contact = try! IssueLabel(name: "連絡", color: .blue)
        let research = try! IssueLabel(name: "調べもの", color: .purple)
        let shopping = try! IssueLabel(name: "買い物", color: .orange)
        let labels = [contact, research, shopping]

        // 仮データの Issue の優先度。タイトルで指定し、どちらにもなければ中にする。
        let priorityByTitle: [String: IssuePriority] = [
            "見積書を送る": .high,
            "提案資料を作る": .high,
            "定例会議の議事録をまとめる": .low,
            "確定申告の書類をそろえる": .high,
            "エアコンのフィルターを掃除する": .low,
        ]
        let noPriorityTitles: Set<String> = ["読みかけの本を読み終える", "写真を整理してアルバムを作る"]

        // 仮データの Issue に付けるラベル。タイトルで指定する。
        let labelsByTitle: [String: Set<UUID>] = [
            "見積書を送る": [contact.id],
            "来期の予算案を確認する": [research.id],
            "新メンバーのアカウントを申請する": [contact.id],
            "粗大ごみの回収を申し込む": [contact.id],
            "確定申告の書類をそろえる": [research.id, contact.id],
            "自転車のタイヤを交換する": [shopping.id, research.id],
        ]

        var projects: [Project] = []
        var issues: [Issue] = []
        for sample in samples {
            let key = try! ProjectKey(sample.key)
            let project = try! Project(key: key, name: sample.name)
            projects.append(project)
            var positions: [UUID: Int] = [:]
            for (index, issue) in sample.issues.enumerated() {
                let position = positions[issue.statusID, default: 0]
                positions[issue.statusID] = position + 1
                issues.append(try! Issue(
                    projectID: project.id,
                    key: IssueKey(projectKey: key, number: index + 1),
                    title: issue.title,
                    body: issue.body,
                    statusID: issue.statusID,
                    dueDate: issue.dueInDays.map { Calendar.current.date(byAdding: .day, value: $0, to: .now)! },
                    priority: noPriorityTitles.contains(issue.title) ? nil : priorityByTitle[issue.title] ?? .default,
                    position: position,
                    labelIDs: labelsByTitle[issue.title] ?? []
                ))
            }
        }
        return BoardViewModel(projects: projects, statusList: statusList, issues: issues, labels: labels)
    }
}
