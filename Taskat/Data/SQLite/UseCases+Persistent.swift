//
//  UseCases+Persistent.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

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
