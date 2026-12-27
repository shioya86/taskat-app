//
//  SchemaV8.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// SwiftData に保存するデータの形（版 8）。
// 版 7 から、Issue に完了日時（completedAt）を足した。
// Issue と結び付く型（プロジェクト、ラベル、リンク、チェックリストの項目）は、結び付く先の型が変わるため、版 6 と同じ中身で書き直す。
// コメントは版 4、ステータスは版 1、取り込み元は版 7 と同じものを使う。

nonisolated enum SchemaV8: VersionedSchema {
    static let versionIdentifier = Schema.Version(8, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            ProjectRecord.self, IssueRecord.self, SchemaV4.CommentRecord.self, SchemaV1.StatusRecord.self,
            LabelRecord.self, LinkRecord.self, ChecklistItemRecord.self, SchemaV7.RemoteSourceRecord.self,
        ]
    }

    /// プロジェクト。
    @Model
    final class ProjectRecord {
        @Attribute(.unique) var id: UUID
        var key: String
        var name: String
        var body: String
        var color: String
        var icon: String
        var archivedAt: Date?
        var createdAt: Date
        /// サイドバーでの並び順（0 始まり）。
        var sortOrder: Int
        /// 最後に振った Issue の番号。Issue を削除しても減らさない。
        var lastIssueNumber: Int
        /// リンク。並び順は `LinkRecord.sortOrder` で決める。
        @Relationship(deleteRule: .cascade, inverse: \LinkRecord.project)
        var links: [LinkRecord] = []

        init(
            id: UUID, key: String, name: String, body: String, color: String, icon: String,
            archivedAt: Date?, createdAt: Date, sortOrder: Int, lastIssueNumber: Int
        ) {
            self.id = id
            self.key = key
            self.name = name
            self.body = body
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
        /// 「すぐやる」の印。
        var isFlagged: Bool = false
        /// 完了理由（IssueResolution の rawValue）。
        var resolution: String?
        /// 完了日時。完了のカテゴリのステータスにある間だけ値を持つ。
        var completedAt: Date?
        var position: Int
        var createdAt: Date
        /// どこから作ったか（Creator の rawValue）。
        var createdBy: String?
        var updatedAt: Date
        /// 付いているラベル。
        @Relationship(deleteRule: .nullify, inverse: \LabelRecord.issues)
        var labels: [LabelRecord] = []
        /// リンク。並び順は `LinkRecord.sortOrder` で決める。
        @Relationship(deleteRule: .cascade, inverse: \LinkRecord.issue)
        var links: [LinkRecord] = []
        /// チェックリストの項目。並び順は `ChecklistItemRecord.sortOrder` で決める。
        @Relationship(deleteRule: .cascade, inverse: \ChecklistItemRecord.issue)
        var checklistItems: [ChecklistItemRecord] = []

        init(
            id: UUID, projectID: UUID, projectKey: String, number: Int, title: String, body: String, statusID: UUID,
            dueDate: Date?, priority: String?, isFlagged: Bool, resolution: String?, completedAt: Date?, position: Int,
            createdAt: Date, createdBy: String?, updatedAt: Date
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
            self.completedAt = completedAt
            self.position = position
            self.createdAt = createdAt
            self.createdBy = createdBy
            self.updatedAt = updatedAt
        }
    }

    /// ラベル。
    @Model
    final class LabelRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var color: String
        /// このラベルが付いている Issue。
        var issues: [IssueRecord] = []

        init(id: UUID, name: String, color: String) {
            self.id = id
            self.name = name
            self.color = color
        }
    }

    /// Issue かプロジェクトのリンク。どちらか一方に属する。
    @Model
    final class LinkRecord {
        @Attribute(.unique) var id: UUID
        var url: String
        var title: String?
        /// 持ち主のリンクの中での並び順（0 始まり）。
        var sortOrder: Int
        var issue: IssueRecord?
        var project: ProjectRecord?

        init(id: UUID, url: String, title: String?, sortOrder: Int) {
            self.id = id
            self.url = url
            self.title = title
            self.sortOrder = sortOrder
        }
    }

    /// チェックリストの項目。
    @Model
    final class ChecklistItemRecord {
        @Attribute(.unique) var id: UUID
        var text: String
        /// 状態（ChecklistItemState の rawValue）。
        var state: String
        var note: String
        var prerequisite: String
        /// チェックリストの中での並び順（0 始まり）。
        var sortOrder: Int
        var issue: IssueRecord?

        init(id: UUID, text: String, state: String, note: String, prerequisite: String, sortOrder: Int) {
            self.id = id
            self.text = text
            self.state = state
            self.note = note
            self.prerequisite = prerequisite
            self.sortOrder = sortOrder
        }
    }
}

/// 版 7 から版 8 への移し替え。
///
/// 移し替えの時点で完了のカテゴリのステータスにある Issue は、完了した日時がわからないため、移し替えた日時を完了日時にする。
nonisolated enum CompletedAtMigration {
    static func fillCompletedAt(_ context: ModelContext) throws {
        let doneStatusIDs = Set(
            try context.fetch(FetchDescriptor<SchemaV1.StatusRecord>())
                .filter { $0.category == StatusCategory.done.rawValue }
                .map(\.id)
        )
        let now = Date.now
        for issue in try context.fetch(FetchDescriptor<SchemaV8.IssueRecord>()) where doneStatusIDs.contains(issue.statusID) {
            issue.completedAt = now
        }
        try context.save()
    }
}

/// 版の移し替えの手順。
nonisolated enum TaskatMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self, SchemaV3.self, SchemaV4.self, SchemaV5.self, SchemaV6.self, SchemaV7.self, SchemaV8.self]
    }

    /// 版 5 までは項目を足しただけなので、SwiftData が自動で移す。
    /// 版 5 から版 6 は、JSON の中身を別のデータへ移すため、手順を書く（`JSONToRecordsMigration`）。
    /// 版 6 から版 7 は、取り込み元のデータを足しただけなので、SwiftData が自動で移す。
    /// 版 7 から版 8 は、完了日時を足したうえで、完了している Issue に値を入れる（`CompletedAtMigration`）。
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
            .custom(
                fromVersion: SchemaV7.self,
                toVersion: SchemaV8.self,
                willMigrate: nil,
                didMigrate: CompletedAtMigration.fillCompletedAt
            ),
        ]
    }
}

// 今の版の型を、版を書かずに使えるようにする。
typealias ProjectRecord = SchemaV8.ProjectRecord
typealias IssueRecord = SchemaV8.IssueRecord
typealias CommentRecord = SchemaV4.CommentRecord
typealias StatusRecord = SchemaV1.StatusRecord
typealias LabelRecord = SchemaV8.LabelRecord
typealias LinkRecord = SchemaV8.LinkRecord
typealias ChecklistItemRecord = SchemaV8.ChecklistItemRecord
typealias RemoteSourceRecord = SchemaV7.RemoteSourceRecord
