//
//  SQLiteRepositories.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

/// SQLite への読み書きをまとめて受け持つアクター。
///
/// リポジトリは、すべてこのアクターを通して読み書きする。
/// アクターなので、メインスレッドを止めずに読み書きでき、同時に呼ばれても順番に処理する。
actor SQLiteStore {
    private let connection: SQLiteConnection

    init(connection: sending SQLiteConnection) {
        self.connection = connection
    }

    /// `body` を 1 つのトランザクションで実行する。途中で失敗したら、変更をすべて取り消す。
    func run<T: Sendable>(_ body: @Sendable (SQLiteConnection) throws -> T) throws -> T {
        try connection.transaction { try body(connection) }
    }
}

// Domain のリポジトリのプロトコルを、SQLiteStore を呼んで実装する。

nonisolated struct SQLiteProjectRepository: ProjectRepository {
    let store: SQLiteStore

    func fetchAll() async throws -> [Project] { try await store.run { try $0.projects() } }
    func save(_ project: Project) async throws { try await store.run { try $0.saveProject(project) } }
    func saveOrder(_ projectIDs: [Project.ID]) async throws { try await store.run { try $0.saveProjectOrder(projectIDs) } }
    func delete(id: Project.ID) async throws { try await store.run { try $0.deleteProject(id: id) } }
    func nextIssueNumber(for projectID: Project.ID) async throws -> Int { try await store.run { try $0.nextIssueNumber(projectID: projectID) } }
    func lastIssueNumbers() async throws -> [Project.ID: Int] { try await store.run { try $0.lastIssueNumbers() } }
}

nonisolated struct SQLiteIssueRepository: IssueRepository {
    let store: SQLiteStore

    func fetchAll() async throws -> [Issue] { try await store.run { try $0.issues() } }
    func fetchAll(projectID: Project.ID) async throws -> [Issue] { try await store.run { try $0.issues(projectID: projectID) } }
    func fetchAll(labelID: IssueLabel.ID) async throws -> [Issue] { try await store.run { try $0.issues(labelID: labelID) } }
    func fetch(id: Issue.ID) async throws -> Issue? { try await store.run { try $0.issue(id: id) } }
    func save(_ issues: [Issue]) async throws { try await store.run { try issues.forEach($0.saveIssue) } }
    func delete(id: Issue.ID) async throws { try await store.run { try $0.deleteIssue(id: id) } }
    func deleteAll(projectID: Project.ID) async throws { try await store.run { try $0.deleteIssues(projectID: projectID) } }
}

nonisolated struct SQLiteCommentRepository: CommentRepository {
    let store: SQLiteStore

    func fetchAll() async throws -> [IssueComment] { try await store.run { try $0.comments() } }
    func fetchAll(issueID: Issue.ID) async throws -> [IssueComment] { try await store.run { try $0.comments(issueID: issueID) } }
    func count(issueID: Issue.ID) async throws -> Int { try await store.run { try $0.commentCount(issueID: issueID) } }
    func save(_ comment: IssueComment) async throws { try await store.run { try $0.saveComment(comment) } }
    func delete(id: IssueComment.ID) async throws { try await store.run { try $0.deleteComment(id: id) } }
    func deleteAll(issueIDs: Set<Issue.ID>) async throws { try await store.run { try $0.deleteComments(issueIDs: issueIDs) } }
}

nonisolated struct SQLiteStatusRepository: StatusRepository {
    let store: SQLiteStore

    func fetch() async throws -> StatusList? { try await store.run { try $0.statusList() } }
    func save(_ statusList: StatusList) async throws { try await store.run { try $0.saveStatusList(statusList) } }
}

nonisolated struct SQLiteLabelRepository: LabelRepository {
    let store: SQLiteStore

    func fetchAll() async throws -> [IssueLabel] { try await store.run { try $0.labels() } }
    func save(_ label: IssueLabel) async throws { try await store.run { try $0.saveLabel(label) } }
    func delete(id: IssueLabel.ID) async throws { try await store.run { try $0.deleteLabel(id: id) } }
}

nonisolated struct SQLiteInitiativeRepository: InitiativeRepository {
    let store: SQLiteStore

    func fetchAll() async throws -> [Initiative] { try await store.run { try $0.initiatives() } }
    func save(_ initiative: Initiative) async throws { try await store.run { try $0.saveInitiative(initiative) } }
    func delete(id: Initiative.ID) async throws { try await store.run { try $0.deleteInitiative(id: id) } }
}

nonisolated struct SQLiteReplacementRepository: DataReplacementRepository {
    let store: SQLiteStore

    func replaceAll(with data: BackupData) async throws { try await store.run { try $0.replaceAll(with: data) } }
}

extension UseCases {
    /// SQLite に保存するユースケースを組み立てる。
    ///
    /// 前の版が SwiftData で保存したデータがあれば、初めて開くときに移す。
    ///
    /// - Parameter directory: 保存先のフォルダ。アプリでは、サンドボックスの中の Application Support。
    /// - Throws: 保存先を開けない、データを移せないとき。
    static func persistent(directory: URL = .applicationSupportDirectory) throws -> UseCases {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "Taskat.sqlite")
        try SwiftDataMigration.runIfNeeded(directory: directory, destination: url)

        let connection = try SQLiteConnection(url: url)
        // ほかの道具が読んでいる間も書けるようにする。
        try connection.executeScript("PRAGMA journal_mode = WAL")
        try SQLiteSchema.prepare(connection)

        let store = SQLiteStore(connection: connection)
        return UseCases(
            projects: SQLiteProjectRepository(store: store),
            issues: SQLiteIssueRepository(store: store),
            comments: SQLiteCommentRepository(store: store),
            statuses: SQLiteStatusRepository(store: store),
            labels: SQLiteLabelRepository(store: store),
            initiatives: SQLiteInitiativeRepository(store: store),
            dataStore: SQLiteReplacementRepository(store: store)
        )
    }
}
