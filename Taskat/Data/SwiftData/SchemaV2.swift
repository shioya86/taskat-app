//
//  SchemaV2.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// SwiftData に保存するデータの形（版 2）。
// 版 1 から、Issue に「すぐやる」の印（isFlagged）を足した。ほかの型は版 1 と同じものを使う。

nonisolated enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [SchemaV1.ProjectRecord.self, IssueRecord.self, SchemaV1.CommentRecord.self, SchemaV1.StatusRecord.self, SchemaV1.LabelRecord.self]
    }

    /// Issue。
    @Model
    final class IssueRecord {
        @Attribute(.unique) var id: UUID
        var projectID: UUID
        /// 課題キーの接頭辞。プロジェクトのキーは変更できないため、Issue の側にも写しを持つ。
        var projectKey: String
        var number: Int
        var title: String
        var body: String
        var statusID: UUID
        var dueDate: Date?
        var priority: String?
        /// 「すぐやる」の印。版 1 から移したデータは、印なしになる。
        var isFlagged: Bool = false
        var position: Int
        /// 付いているラベルの id の一覧を JSON にしたもの。
        var labelIDsJSON: Data
        /// リンクの一覧を JSON にしたもの。
        var linksJSON: Data
        /// チェックリストを JSON にしたもの。
        var checklistJSON: Data
        var createdAt: Date
        var updatedAt: Date

        init(
            id: UUID, projectID: UUID, projectKey: String, number: Int, title: String, body: String, statusID: UUID,
            dueDate: Date?, priority: String?, isFlagged: Bool, position: Int, labelIDsJSON: Data, linksJSON: Data,
            checklistJSON: Data, createdAt: Date, updatedAt: Date
        ) {
            self.id = id
            self.projectID = projectID
            self.projectKey = projectKey
            self.number = number
            self.title = title
            self.body = body
            self.statusID = statusID
            self.dueDate = dueDate
            self.priority = priority
            self.isFlagged = isFlagged
            self.position = position
            self.labelIDsJSON = labelIDsJSON
            self.linksJSON = linksJSON
            self.checklistJSON = checklistJSON
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }
    }
}
