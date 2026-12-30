//
//  SwiftDataMigration.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation
import SwiftData

/// 版 1.1 までが SwiftData で保存したデータを、SQLite のファイルに移す。1.x の間は残す。
///
/// 一時ファイルに書いて中身を確かめ、元と同じときだけ正式な名前にする。元のファイルは消さずに残す。
nonisolated enum SwiftDataMigration {
    static func runIfNeeded(directory: URL, destination: URL) throws {
        let source = directory.appending(path: "Taskat.store")
        guard !exists(destination), exists(source) else {
            return
        }
        let original = try readAll(from: source)

        // 前に途中で終わった一時ファイルがあれば、作り直す。
        let temporary = directory.appending(path: "Taskat.sqlite.migrating")
        for url in [temporary, directory.appending(path: "Taskat.sqlite.migrating-journal")] where exists(url) {
            try FileManager.default.removeItem(at: url)
        }
        try write(original, to: temporary)
        try FileManager.default.moveItem(at: temporary, to: destination)
    }

    /// データを書き、読み直して、元と同じことを確かめる。戻るときには、ファイルを閉じている。
    private static func write(_ original: MigrationData, to url: URL) throws {
        let connection = try SQLiteConnection(url: url)
        try SQLiteSchema.prepare(connection)
        try connection.transaction { try original.insert(into: connection) }
        guard try MigrationData(readingFrom: connection) == original else {
            throw MigrationMismatchError()
        }
    }

    private static func readAll(from url: URL) throws -> MigrationData {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration("Taskat", schema: schema, url: url)
        )
        let context = ModelContext(container)

        let projects = try context.fetch(FetchDescriptor<ProjectRecord>(sortBy: [SortDescriptor(\.sortOrder)]))
        let statuses = try context.fetch(FetchDescriptor<StatusRecord>(sortBy: [SortDescriptor(\.sortOrder)]))
        let remotes = Dictionary(
            try context.fetch(FetchDescriptor<RemoteSourceRecord>()).map { ($0.issueID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return try MigrationData(
            projects: projects.map { try $0.toDomain() },
            lastIssueNumbers: Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0.lastIssueNumber) }),
            statusList: statuses.isEmpty ? .defaults() : StatusList(statuses.map { try $0.toDomain() }),
            labels: MigrationData.byID(context.fetch(FetchDescriptor<LabelRecord>()).map { try $0.toDomain() }),
            initiatives: MigrationData.byID(context.fetch(FetchDescriptor<InitiativeRecord>()).map { try $0.toDomain() }),
            issues: MigrationData.byID(context.fetch(FetchDescriptor<IssueRecord>()).map { try $0.toDomain(remote: remotes[$0.id]) }),
            comments: MigrationData.byID(context.fetch(FetchDescriptor<CommentRecord>()).map { try $0.toDomain() })
        )
    }

    private static func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }
}

/// 移すデータの全体。元と移した先を、そのまま比べられる。
///
/// 並び順のないもの（ラベル、取り組み、Issue、コメント）は、id の順にそろえて持つ。
nonisolated private struct MigrationData: Equatable {
    /// プロジェクト。サイドバーの並び順。
    let projects: [Project]

    /// プロジェクトごとの、これまでに振った課題の番号の最大値。消した Issue の番号を使い回さないために移す。
    let lastIssueNumbers: [Project.ID: Int]

    let statusList: StatusList
    let labels: [IssueLabel]
    let initiatives: [Initiative]
    let issues: [Issue]
    let comments: [IssueComment]

    static func byID<T: Identifiable>(_ values: [T]) -> [T] where T.ID == UUID {
        values.sorted { $0.id.uuidString < $1.id.uuidString }
    }
}

nonisolated extension MigrationData {
    init(readingFrom connection: SQLiteConnection) throws {
        let numbers = try connection.query("SELECT id, last_issue_number FROM projects") {
            try ($0.id("id"), $0.integer("last_issue_number"))
        }
        try self.init(
            projects: connection.projects(),
            lastIssueNumbers: Dictionary(uniqueKeysWithValues: numbers),
            statusList: connection.statusList() ?? .defaults(),
            labels: Self.byID(connection.labels()),
            initiatives: Self.byID(connection.initiatives()),
            issues: Self.byID(connection.issues()),
            comments: Self.byID(connection.comments())
        )
    }

    /// 空のデータベースに、すべてを書く。
    func insert(into connection: SQLiteConnection) throws {
        try connection.saveStatusList(statusList)
        try labels.forEach(connection.saveLabel)
        try initiatives.forEach(connection.saveInitiative)
        for project in projects {
            try connection.saveProject(project)
            try connection.execute(
                "UPDATE projects SET last_issue_number = ? WHERE id = ?",
                [.integer(lastIssueNumbers[project.id] ?? 0), .id(project.id)]
            )
        }
        try issues.forEach(connection.saveIssue)
        try comments.forEach(connection.saveComment)
    }
}

/// 移したデータが、元のデータと同じにならなかった。
nonisolated struct MigrationMismatchError: LocalizedError {
    var errorDescription: String? {
        "データを新しい保存先に移しましたが、元のデータと一致しませんでした。元のデータはそのまま残っています。"
    }
}
