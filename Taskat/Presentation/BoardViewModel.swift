//
//  BoardViewModel.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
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

    /// プロジェクトごとに最後に振った Issue の番号。
    ///
    /// 本来はリポジトリ（Data 層）が持つカウンター。リポジトリができるまでの代わり。
    private var lastIssueNumbers: [Project.ID: Int]

    init(projects: [Project], statusList: StatusList, issues: [Issue]) {
        self.projects = projects
        self.statusList = statusList
        self.issues = issues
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
    /// Issue が 1 件もないプロジェクトも含める（見出しだけを表示する）。
    func issueGroups(in status: Status) -> [IssueGroup] {
        let issuesInStatus = issues(in: status)
        return visibleProjects.map { project in
            IssueGroup(project: project, issues: issuesInStatus.filter { $0.projectID == project.id })
        }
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

    /// サイドバーの選択に合う Issue のうち、指定されたステータスにある Issue。
    ///
    /// 列内の順序はまだ持たないため、当面はプロジェクトの並び順、その中では番号の順に並べる。
    func issues(in status: Status) -> [Issue] {
        visibleIssues.filter { $0.statusID == status.id }
    }

    /// サイドバーの選択に合う Issue。
    private var visibleIssues: [Issue] {
        switch selectedItem {
        case .allIssues:
            issues
        case .project(let id):
            issues.filter { $0.projectID == id }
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
    func addIssue(projectID: Project.ID, title: String, body: String, dueDate: Date?) throws {
        guard let project = projects.first(where: { $0.id == projectID }) else {
            throw DomainError.projectNotFound(id: projectID)
        }
        let number = (lastIssueNumbers[projectID] ?? 0) + 1
        let issue = try Issue(
            projectID: projectID,
            key: IssueKey(projectKey: project.key, number: number),
            title: title,
            body: body,
            statusID: statusList.first.id,
            dueDate: dueDate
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
    let issues: [Issue]

    var id: Project.ID {
        project.id
    }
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

        var projects: [Project] = []
        var issues: [Issue] = []
        for sample in samples {
            let key = try! ProjectKey(sample.key)
            let project = try! Project(key: key, name: sample.name)
            projects.append(project)
            for (index, issue) in sample.issues.enumerated() {
                issues.append(try! Issue(
                    projectID: project.id,
                    key: IssueKey(projectKey: key, number: index + 1),
                    title: issue.title,
                    body: issue.body,
                    statusID: issue.statusID,
                    dueDate: issue.dueInDays.map { Calendar.current.date(byAdding: .day, value: $0, to: .now)! }
                ))
            }
        }
        return BoardViewModel(projects: projects, statusList: statusList, issues: issues)
    }
}
