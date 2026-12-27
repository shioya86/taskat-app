//
//  InMemoryRepositories.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// メモリ上にデータを持つリポジトリ。アプリを終了するとデータは消える。
// Xcode のプレビューと、SwiftData を使わずに動きを確かめるときに使う。
// 複数の画面や入口から同時に呼ばれても安全なよう、それぞれアクターにする。

actor InMemoryProjectRepository: ProjectRepository {
    /// サイドバーの並び順に並べたプロジェクト。
    private var projects: [Project]

    /// プロジェクトごとに最後に振った Issue の番号。
    private var lastIssueNumbers: [Project.ID: Int]

    /// - Parameter lastIssueNumbers: すでにある Issue の番号の最大値。仮データを入れるときに渡す。
    init(projects: [Project] = [], lastIssueNumbers: [Project.ID: Int] = [:]) {
        self.projects = projects
        self.lastIssueNumbers = lastIssueNumbers
    }

    func fetchAll() -> [Project] {
        projects
    }

    func save(_ project: Project) {
        if let index = projects.firstIndex(where: { $0.id == project.id }) {
            projects[index] = project
        } else {
            projects.append(project)
        }
    }

    func saveOrder(_ projectIDs: [Project.ID]) {
        projects = projects.reordered(by: projectIDs, id: \.id)
    }

    func delete(id: Project.ID) {
        projects.removeAll { $0.id == id }
        lastIssueNumbers[id] = nil
    }

    func nextIssueNumber(for projectID: Project.ID) -> Int {
        let number = (lastIssueNumbers[projectID] ?? 0) + 1
        lastIssueNumbers[projectID] = number
        return number
    }
}

actor InMemoryIssueRepository: IssueRepository {
    private var issues: [Issue.ID: Issue]

    init(issues: [Issue] = []) {
        self.issues = Dictionary(uniqueKeysWithValues: issues.map { ($0.id, $0) })
    }

    func fetchAll() -> [Issue] {
        Array(issues.values)
    }

    func fetchAll(projectID: Project.ID) -> [Issue] {
        issues.values.filter { $0.projectID == projectID }
    }

    func fetchAll(labelID: IssueLabel.ID) -> [Issue] {
        Array(issues.values.filter { $0.labelIDs.contains(labelID) })
    }

    func fetch(id: Issue.ID) -> Issue? {
        issues[id]
    }

    func save(_ issues: [Issue]) {
        for issue in issues {
            self.issues[issue.id] = issue
        }
    }

    func delete(id: Issue.ID) {
        issues[id] = nil
    }

    func deleteAll(projectID: Project.ID) {
        issues = issues.filter { $0.value.projectID != projectID }
    }
}

actor InMemoryCommentRepository: CommentRepository {
    private var comments: [IssueComment.ID: IssueComment]

    init(comments: [IssueComment] = []) {
        self.comments = Dictionary(uniqueKeysWithValues: comments.map { ($0.id, $0) })
    }

    func fetchAll() -> [IssueComment] {
        Array(comments.values)
    }

    func fetchAll(issueID: Issue.ID) -> [IssueComment] {
        Array(comments.values.filter { $0.issueID == issueID })
    }

    func count(issueID: Issue.ID) -> Int {
        comments.values.count { $0.issueID == issueID }
    }

    func save(_ comment: IssueComment) {
        comments[comment.id] = comment
    }

    func delete(id: IssueComment.ID) {
        comments[id] = nil
    }

    func deleteAll(issueIDs: Set<Issue.ID>) {
        comments = comments.filter { !issueIDs.contains($0.value.issueID) }
    }
}

actor InMemoryStatusRepository: StatusRepository {
    private var statusList: StatusList?

    init(statusList: StatusList? = nil) {
        self.statusList = statusList
    }

    func fetch() -> StatusList? {
        statusList
    }

    func save(_ statusList: StatusList) {
        self.statusList = statusList
    }
}

actor InMemoryLabelRepository: LabelRepository {
    private var labels: [IssueLabel.ID: IssueLabel]

    init(labels: [IssueLabel] = []) {
        self.labels = Dictionary(uniqueKeysWithValues: labels.map { ($0.id, $0) })
    }

    func fetchAll() -> [IssueLabel] {
        Array(labels.values)
    }

    func save(_ label: IssueLabel) {
        labels[label.id] = label
    }

    func delete(id: IssueLabel.ID) {
        labels[id] = nil
    }
}

actor InMemoryInitiativeRepository: InitiativeRepository {
    private var initiatives: [Initiative.ID: Initiative]

    init(initiatives: [Initiative] = []) {
        self.initiatives = Dictionary(uniqueKeysWithValues: initiatives.map { ($0.id, $0) })
    }

    func fetchAll() -> [Initiative] {
        Array(initiatives.values)
    }

    func fetchAll(projectID: Project.ID) -> [Initiative] {
        initiatives.values.filter { $0.projectID == projectID }
    }

    func save(_ initiative: Initiative) {
        initiatives[initiative.id] = initiative
    }

    func delete(id: Initiative.ID) {
        initiatives[id] = nil
    }

    func deleteAll(projectID: Project.ID) {
        initiatives = initiatives.filter { $0.value.projectID != projectID }
    }
}

extension UseCases {
    /// メモリ上のリポジトリで組み立てたユースケース。渡したデータを初めから持つ。
    static func inMemory(
        projects: [Project] = [],
        issues: [Issue] = [],
        comments: [IssueComment] = [],
        statusList: StatusList? = nil,
        labels: [IssueLabel] = [],
        initiatives: [Initiative] = []
    ) -> UseCases {
        let lastIssueNumbers = Dictionary(issues.map { ($0.projectID, $0.key.number) }, uniquingKeysWith: max)
        return UseCases(
            projects: InMemoryProjectRepository(projects: projects, lastIssueNumbers: lastIssueNumbers),
            issues: InMemoryIssueRepository(issues: issues),
            comments: InMemoryCommentRepository(comments: comments),
            statuses: InMemoryStatusRepository(statusList: statusList),
            labels: InMemoryLabelRepository(labels: labels),
            initiatives: InMemoryInitiativeRepository(initiatives: initiatives)
        )
    }
}
