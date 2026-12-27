//
//  SchemaV7.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// SwiftData に保存するデータの形（版 7）。
// 版 6 から、同期の Issue の取り込み元（RemoteSourceRecord）を足した。ほかの型は版 6 などと同じものを使う。
// 取り込み元は Issue の id で Issue を指す。Issue を消すときは、SwiftDataStore が取り込み元も消す。

nonisolated enum SchemaV7: VersionedSchema {
    static let versionIdentifier = Schema.Version(7, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchemaV6.ProjectRecord.self, SchemaV6.IssueRecord.self, SchemaV4.CommentRecord.self, SchemaV1.StatusRecord.self,
            SchemaV6.LabelRecord.self, SchemaV6.LinkRecord.self, SchemaV6.ChecklistItemRecord.self, RemoteSourceRecord.self,
        ]
    }

    /// 同期の Issue の取り込み元と、最後に同期したときのリモートの状態。同期の Issue 1 件につき 1 つ。
    @Model
    final class RemoteSourceRecord {
        /// 取り込み元を持つ Issue の id。
        @Attribute(.unique) var issueID: UUID
        var service: String
        var externalID: String
        var url: String
        var status: String
        /// リモートのステータスのカテゴリ（StatusCategory の rawValue）。
        var category: String
        var title: String
        var syncedAt: Date

        init(
            issueID: UUID, service: String, externalID: String, url: String,
            status: String, category: String, title: String, syncedAt: Date
        ) {
            self.issueID = issueID
            self.service = service
            self.externalID = externalID
            self.url = url
            self.status = status
            self.category = category
            self.title = title
            self.syncedAt = syncedAt
        }
    }
}

/// 版の移し替えの手順。
nonisolated enum TaskatMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self, SchemaV3.self, SchemaV4.self, SchemaV5.self, SchemaV6.self, SchemaV7.self]
    }

    /// 版 5 までは項目を足しただけなので、SwiftData が自動で移す。
    /// 版 5 から版 6 は、JSON の中身を別のデータへ移すため、手順を書く（`JSONToRecordsMigration`）。
    /// 版 6 から版 7 は、取り込み元のデータを足しただけなので、SwiftData が自動で移す。
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self),
            .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self),
            .lightweight(fromVersion: SchemaV3.self, toVersion: SchemaV4.self),
            .lightweight(fromVersion: SchemaV4.self, toVersion: SchemaV5.self),
            .custom(
                fromVersion: SchemaV5.self,
                toVersion: SchemaV6.self,
                willMigrate: JSONToRecordsMigration.readJSON,
                didMigrate: JSONToRecordsMigration.writeRecords
            ),
            .lightweight(fromVersion: SchemaV6.self, toVersion: SchemaV7.self),
        ]
    }
}


// 今の版の型を、版を書かずに使えるようにする。
typealias ProjectRecord = SchemaV6.ProjectRecord
typealias IssueRecord = SchemaV6.IssueRecord
typealias CommentRecord = SchemaV4.CommentRecord
typealias StatusRecord = SchemaV1.StatusRecord
typealias LabelRecord = SchemaV6.LabelRecord
typealias LinkRecord = SchemaV6.LinkRecord
typealias ChecklistItemRecord = SchemaV6.ChecklistItemRecord
typealias RemoteSourceRecord = SchemaV7.RemoteSourceRecord
