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
    private var issueNumbers: [Project.ID: Int]

    /// - Parameter lastIssueNumbers: すでにある Issue の番号の最大値。仮データを入れるときに渡す。
    init(projects: [Project] = [], lastIssueNumbers: [Project.ID: Int] = [:]) {
        self.projects = projects
        self.issueNumbers = lastIssueNumbers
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
        issueNumbers[id] = nil
    }

    func nextIssueNumber(for projectID: Project.ID) -> Int {
        let number = (issueNumbers[projectID] ?? 0) + 1
        issueNumbers[projectID] = number
        return number
    }

    func lastIssueNumbers() -> [Project.ID: Int] {
        Dictionary(uniqueKeysWithValues: projects.map { ($0.id, issueNumbers[$0.id] ?? 0) })
    }

    /// データの取り込みで、すべてを置き換える。
    func replaceAll(_ projects: [Project], lastIssueNumbers: [Project.ID: Int]) {
        self.projects = projects
        issueNumbers = lastIssueNumbers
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

    /// データの取り込みで、すべてを置き換える。
    func replaceAll(_ issues: [Issue]) {
        self.issues = Dictionary(uniqueKeysWithValues: issues.map { ($0.id, $0) })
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

    /// データの取り込みで、すべてを置き換える。
    func replaceAll(_ comments: [IssueComment]) {
        self.comments = Dictionary(uniqueKeysWithValues: comments.map { ($0.id, $0) })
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

    /// データの取り込みで、すべてを置き換える。
    func replaceAll(_ statusList: StatusList) {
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

    /// データの取り込みで、すべてを置き換える。
    func replaceAll(_ labels: [IssueLabel]) {
        self.labels = Dictionary(uniqueKeysWithValues: labels.map { ($0.id, $0) })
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

    func save(_ initiative: Initiative) {
        initiatives[initiative.id] = initiative
    }

    func delete(id: Initiative.ID) {
        initiatives[id] = nil
    }

    /// データの取り込みで、すべてを置き換える。
    func replaceAll(_ initiatives: [Initiative]) {
        self.initiatives = Dictionary(uniqueKeysWithValues: initiatives.map { ($0.id, $0) })
    }
}

/// メモリ上のデータ全体の置き換え。各リポジトリの中身を順に入れ替える（プレビュー用のため、まとめての取り消しはしない）。
nonisolated struct InMemoryDataReplacementRepository: DataReplacementRepository {
    let projects: InMemoryProjectRepository
    let issues: InMemoryIssueRepository
    let comments: InMemoryCommentRepository
    let statuses: InMemoryStatusRepository
    let labels: InMemoryLabelRepository
    let initiatives: InMemoryInitiativeRepository

    func replaceAll(with data: BackupData) async throws {
        await projects.replaceAll(data.projects, lastIssueNumbers: data.lastIssueNumbers)
        await issues.replaceAll(data.issues)
        await comments.replaceAll(data.comments)
        await statuses.replaceAll(data.statusList)
        await labels.replaceAll(data.labels)
        await initiatives.replaceAll(data.initiatives)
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
        let projectRepository = InMemoryProjectRepository(projects: projects, lastIssueNumbers: lastIssueNumbers)
        let issueRepository = InMemoryIssueRepository(issues: issues)
        let commentRepository = InMemoryCommentRepository(comments: comments)
        let statusRepository = InMemoryStatusRepository(statusList: statusList)
        let labelRepository = InMemoryLabelRepository(labels: labels)
        let initiativeRepository = InMemoryInitiativeRepository(initiatives: initiatives)
        return UseCases(
            projects: projectRepository,
            issues: issueRepository,
            comments: commentRepository,
            statuses: statusRepository,
            labels: labelRepository,
            initiatives: initiativeRepository,
            dataStore: InMemoryDataReplacementRepository(
                projects: projectRepository, issues: issueRepository, comments: commentRepository,
                statuses: statusRepository, labels: labelRepository, initiatives: initiativeRepository
            )
        )
    }
}
