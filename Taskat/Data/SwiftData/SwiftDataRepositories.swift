//
//  SwiftDataRepositories.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// Domain のリポジトリのプロトコルを、SwiftDataStore を呼んで実装する。

nonisolated struct SwiftDataProjectRepository: ProjectRepository {
    let store: SwiftDataStore

    func fetchAll() async throws -> [Project] { try await store.fetchProjects() }
    func save(_ project: Project) async throws { try await store.saveProject(project) }
    func saveOrder(_ projectIDs: [Project.ID]) async throws { try await store.saveProjectOrder(projectIDs) }
    func delete(id: Project.ID) async throws { try await store.deleteProject(id: id) }
    func nextIssueNumber(for projectID: Project.ID) async throws -> Int { try await store.nextIssueNumber(projectID: projectID) }
    func lastIssueNumbers() async throws -> [Project.ID: Int] { try await store.lastIssueNumbers() }
}

nonisolated struct SwiftDataIssueRepository: IssueRepository {
    let store: SwiftDataStore

    func fetchAll() async throws -> [Issue] { try await store.fetchIssues() }
    func fetchAll(projectID: Project.ID) async throws -> [Issue] { try await store.fetchIssues(projectID: projectID) }
    func fetchAll(labelID: IssueLabel.ID) async throws -> [Issue] { try await store.fetchIssues(labelID: labelID) }
    func fetch(id: Issue.ID) async throws -> Issue? { try await store.fetchIssue(id: id) }
    func save(_ issues: [Issue]) async throws { try await store.saveIssues(issues) }
    func delete(id: Issue.ID) async throws { try await store.deleteIssue(id: id) }
    func deleteAll(projectID: Project.ID) async throws { try await store.deleteIssues(projectID: projectID) }
}

nonisolated struct SwiftDataCommentRepository: CommentRepository {
    let store: SwiftDataStore

    func fetchAll() async throws -> [IssueComment] { try await store.fetchComments() }
    func fetchAll(issueID: Issue.ID) async throws -> [IssueComment] { try await store.fetchComments(issueID: issueID) }
    func count(issueID: Issue.ID) async throws -> Int { try await store.countComments(issueID: issueID) }
    func save(_ comment: IssueComment) async throws { try await store.saveComment(comment) }
    func delete(id: IssueComment.ID) async throws { try await store.deleteComment(id: id) }
    func deleteAll(issueIDs: Set<Issue.ID>) async throws { try await store.deleteComments(issueIDs: Array(issueIDs)) }
}

nonisolated struct SwiftDataStatusRepository: StatusRepository {
    let store: SwiftDataStore

    func fetch() async throws -> StatusList? { try await store.fetchStatusList() }
    func save(_ statusList: StatusList) async throws { try await store.saveStatusList(statusList) }
}

nonisolated struct SwiftDataLabelRepository: LabelRepository {
    let store: SwiftDataStore

    func fetchAll() async throws -> [IssueLabel] { try await store.fetchLabels() }
    func save(_ label: IssueLabel) async throws { try await store.saveLabel(label) }
    func delete(id: IssueLabel.ID) async throws { try await store.deleteLabel(id: id) }
}

nonisolated struct SwiftDataInitiativeRepository: InitiativeRepository {
    let store: SwiftDataStore

    func fetchAll() async throws -> [Initiative] { try await store.fetchInitiatives() }
    func save(_ initiative: Initiative) async throws { try await store.saveInitiative(initiative) }
    func delete(id: Initiative.ID) async throws { try await store.deleteInitiative(id: id) }
}

nonisolated struct SwiftDataReplacementRepository: DataReplacementRepository {
    let store: SwiftDataStore

    func replaceAll(with data: BackupData) async throws { try await store.replaceAll(with: data) }
}

extension UseCases {
    /// SwiftData に保存するユースケースを組み立てる。保存先は、アプリのサンドボックスの中の Application Support。
    ///
    /// - Throws: 保存先を開けない、データの形を移し替えられないときは SwiftData のエラー。
    static func persistent() throws -> UseCases {
        let schema = Schema(versionedSchema: SchemaV13.self)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: TaskatMigrationPlan.self,
            configurations: ModelConfiguration("Taskat", schema: schema)
        )
        let store = SwiftDataStore(modelContainer: container)
        return UseCases(
            projects: SwiftDataProjectRepository(store: store),
            issues: SwiftDataIssueRepository(store: store),
            comments: SwiftDataCommentRepository(store: store),
            statuses: SwiftDataStatusRepository(store: store),
            labels: SwiftDataLabelRepository(store: store),
            initiatives: SwiftDataInitiativeRepository(store: store),
            dataStore: SwiftDataReplacementRepository(store: store)
        )
    }
}
