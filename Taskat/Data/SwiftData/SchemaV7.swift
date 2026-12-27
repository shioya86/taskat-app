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
