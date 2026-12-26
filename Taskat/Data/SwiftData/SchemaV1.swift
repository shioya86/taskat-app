//
//  SchemaV1.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// SwiftData に保存するデータの形（版 1）。
// 保存用の型は Data 層に閉じ込め、Domain のエンティティとはリポジトリの中で相互に変換する。
// 項目を変えるときは、この版を直接書き換えず、新しい版（SchemaV2）を作って移し替えの手順を書く。

nonisolated enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [ProjectRecord.self, IssueRecord.self, CommentRecord.self, StatusRecord.self, LabelRecord.self]
    }

    /// プロジェクト。
    @Model
    final class ProjectRecord {
        @Attribute(.unique) var id: UUID
        var key: String
        var name: String
        var body: String
        /// リンクの一覧を JSON にしたもの。
        var linksJSON: Data
        var color: String
        var icon: String
        var archivedAt: Date?
        var createdAt: Date
        /// サイドバーでの並び順（0 始まり）。
        var sortOrder: Int
        /// 最後に振った Issue の番号。Issue を削除しても減らさない。
        var lastIssueNumber: Int

        init(
            id: UUID, key: String, name: String, body: String, linksJSON: Data, color: String, icon: String,
            archivedAt: Date?, createdAt: Date, sortOrder: Int, lastIssueNumber: Int
        ) {
            self.id = id
            self.key = key
            self.name = name
            self.body = body
            self.linksJSON = linksJSON
            self.color = color
            self.icon = icon
            self.archivedAt = archivedAt
            self.createdAt = createdAt
            self.sortOrder = sortOrder
            self.lastIssueNumber = lastIssueNumber
        }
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
            dueDate: Date?, priority: String?, position: Int, labelIDsJSON: Data, linksJSON: Data,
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
            self.position = position
            self.labelIDsJSON = labelIDsJSON
            self.linksJSON = linksJSON
            self.checklistJSON = checklistJSON
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }
    }

    /// コメント。
    @Model
    final class CommentRecord {
        @Attribute(.unique) var id: UUID
        var issueID: UUID
        var body: String
        var createdAt: Date

        init(id: UUID, issueID: UUID, body: String, createdAt: Date) {
            self.id = id
            self.issueID = issueID
            self.body = body
            self.createdAt = createdAt
        }
    }

    /// ステータス。
    @Model
    final class StatusRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var category: String
        /// カンバンでの並び順（0 始まり、左から右）。
        var sortOrder: Int

        init(id: UUID, name: String, category: String, sortOrder: Int) {
            self.id = id
            self.name = name
            self.category = category
            self.sortOrder = sortOrder
        }
    }

    /// ラベル。
    @Model
    final class LabelRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var color: String

        init(id: UUID, name: String, color: String) {
            self.id = id
            self.name = name
            self.color = color
        }
    }
}

/// 版の移し替えの手順。版 1 だけなので、手順はまだない。
nonisolated enum TaskatMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}

// 今の版の型を、版を書かずに使えるようにする。
typealias ProjectRecord = SchemaV1.ProjectRecord
typealias IssueRecord = SchemaV1.IssueRecord
typealias CommentRecord = SchemaV1.CommentRecord
typealias StatusRecord = SchemaV1.StatusRecord
typealias LabelRecord = SchemaV1.LabelRecord
