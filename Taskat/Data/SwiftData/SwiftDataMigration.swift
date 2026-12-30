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
    private static func write(_ original: BackupData, to url: URL) throws {
        let connection = try SQLiteConnection(url: url)
        try SQLiteSchema.prepare(connection)
        try connection.transaction { try connection.replaceAll(with: original) }
        guard try contents(of: connection.allData()) == contents(of: original) else {
            throw MigrationMismatchError()
        }
    }

    private static func readAll(from url: URL) throws -> BackupData {
        let schema = Schema(versionedSchema: SchemaV13.self)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: TaskatMigrationPlan.self,
            configurations: ModelConfiguration("Taskat", schema: schema, url: url)
        )
        let context = ModelContext(container)

        let projects = try context.fetch(FetchDescriptor<ProjectRecord>(sortBy: [SortDescriptor(\.sortOrder)]))
        let statuses = try context.fetch(FetchDescriptor<StatusRecord>(sortBy: [SortDescriptor(\.sortOrder)]))
        let remotes = Dictionary(
            try context.fetch(FetchDescriptor<RemoteSourceRecord>()).map { ($0.issueID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return try BackupData(
            projects: projects.map { try $0.toDomain() },
            lastIssueNumbers: Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0.lastIssueNumber) }),
            statusList: statuses.isEmpty ? .defaults() : StatusList(statuses.map { try $0.toDomain() }),
            labels: context.fetch(FetchDescriptor<LabelRecord>()).map { try $0.toDomain() },
            initiatives: context.fetch(FetchDescriptor<InitiativeRecord>()).map { try $0.toDomain() },
            issues: context.fetch(FetchDescriptor<IssueRecord>()).map { try $0.toDomain(remote: remotes[$0.id]) },
            comments: context.fetch(FetchDescriptor<CommentRecord>()).map { try $0.toDomain() }
        )
    }

    /// 比べるための形にする。順番を決めていないものは id で並べ、日時は保存する細かさ（ミリ秒）にそろえる。
    private static func contents(of data: BackupData) throws -> Data {
        let sorted = BackupData(
            projects: data.projects,
            lastIssueNumbers: data.lastIssueNumbers,
            statusList: data.statusList,
            labels: data.labels.sorted { $0.id.uuidString < $1.id.uuidString },
            initiatives: data.initiatives.sorted { $0.id.uuidString < $1.id.uuidString },
            issues: data.issues.sorted { $0.id.uuidString < $1.id.uuidString },
            comments: data.comments.sorted { $0.id.uuidString < $1.id.uuidString }
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(StoredDate.milliseconds(date))
        }
        return try encoder.encode(BackupFile(sorted, appVersion: "", exportedAt: .distantPast))
    }

    private static func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }
}

/// 移したデータが、元のデータと同じにならなかった。
nonisolated struct MigrationMismatchError: LocalizedError {
    var errorDescription: String? {
        "データを新しい保存先に移しましたが、元のデータと一致しませんでした。元のデータはそのまま残っています。"
    }
}
