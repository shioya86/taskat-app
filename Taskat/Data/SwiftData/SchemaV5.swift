//
//  SchemaV5.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// SwiftData に保存するデータの形（版 5）。
// 版 4 から、Issue に完了理由（resolution）を足した。コメントは版 4、ほかの型は版 1 と同じものを使う。

nonisolated enum SchemaV5: VersionedSchema {
    static let versionIdentifier = Schema.Version(5, 0, 0)

    static var models: [any PersistentModel.Type] {
        [SchemaV1.ProjectRecord.self, IssueRecord.self, SchemaV4.CommentRecord.self, SchemaV1.StatusRecord.self, SchemaV1.LabelRecord.self]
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
        /// 完了理由（IssueResolution の rawValue）。版 4 から移したデータは nil になる。
        var resolution: String?
        var position: Int
        /// 付いているラベルの id の一覧を JSON にしたもの。
        var labelIDsJSON: Data
        /// リンクの一覧を JSON にしたもの。
        var linksJSON: Data
        /// チェックリストを JSON にしたもの。
        var checklistJSON: Data
        var createdAt: Date
        /// どこから作ったか（Creator の rawValue）。
        var createdBy: String?
        var updatedAt: Date

        init(
            id: UUID, projectID: UUID, projectKey: String, number: Int, title: String, body: String, statusID: UUID,
            dueDate: Date?, priority: String?, isFlagged: Bool, resolution: String?, position: Int, labelIDsJSON: Data, linksJSON: Data,
            checklistJSON: Data, createdAt: Date, createdBy: String?, updatedAt: Date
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
            self.resolution = resolution
            self.position = position
            self.labelIDsJSON = labelIDsJSON
            self.linksJSON = linksJSON
            self.checklistJSON = checklistJSON
            self.createdAt = createdAt
            self.createdBy = createdBy
            self.updatedAt = updatedAt
        }
    }
}
