//
//  SchemaV13.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// SwiftData に保存するデータの形（版 13）。
// 版 12 から、取り組みにアーカイブした日時を足した。
// Issue と結び付く型（プロジェクト、ラベル、リンク、チェックリストの項目、取り組み）は、結び付く先の型が変わるため、版 12 と同じ中身で書き直す。
// コメントは版 4、ステータスは版 1、取り込み元は版 7 と同じものを使う。

nonisolated enum SchemaV13: VersionedSchema {
    static let versionIdentifier = Schema.Version(13, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            ProjectRecord.self, IssueRecord.self, SchemaV4.CommentRecord.self, SchemaV1.StatusRecord.self,
            LabelRecord.self, LinkRecord.self, ChecklistItemRecord.self, SchemaV7.RemoteSourceRecord.self, InitiativeRecord.self,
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
        /// 開始日。
        var startDate: Date?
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
        /// 属する取り組み。取り組みを消すと、結び付きも外れる。
        @Relationship(deleteRule: .nullify, inverse: \InitiativeRecord.issues)
        var initiative: InitiativeRecord?
        /// リンク。並び順は `LinkRecord.sortOrder` で決める。
        @Relationship(deleteRule: .cascade, inverse: \LinkRecord.issue)
        var links: [LinkRecord] = []
        /// チェックリストの項目。並び順は `ChecklistItemRecord.sortOrder` で決める。
        @Relationship(deleteRule: .cascade, inverse: \ChecklistItemRecord.issue)
        var checklistItems: [ChecklistItemRecord] = []

        init(
            id: UUID, projectID: UUID, projectKey: String, number: Int, title: String, body: String, statusID: UUID,
            startDate: Date?, dueDate: Date?, priority: String?, isFlagged: Bool, resolution: String?, completedAt: Date?,
            position: Int, createdAt: Date, createdBy: String?, updatedAt: Date
        ) {
            self.id = id
            self.projectID = projectID
            self.projectKey = projectKey
            self.number = number
            self.title = title
            self.body = body
            self.statusID = statusID
            self.startDate = startDate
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

    /// 取り組み。アプリ全体で 1 組だけ持ち、プロジェクトには属さない。
    @Model
    final class InitiativeRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var body: String
        var createdAt: Date
        /// 目標の日付。その日の始まりの時刻で持つ。決めていなければ `nil`。
        var targetDate: Date?
        /// アーカイブした日時。アーカイブしていなければ `nil`。
        var archivedAt: Date?
        /// この取り組みに属する Issue。
        var issues: [IssueRecord] = []

        init(id: UUID, name: String, body: String, createdAt: Date, targetDate: Date?, archivedAt: Date? = nil) {
            self.id = id
            self.name = name
            self.body = body
            self.createdAt = createdAt
            self.targetDate = targetDate
            self.archivedAt = archivedAt
        }
    }
}

/// 版の移し替えの手順。
nonisolated enum TaskatMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self, SchemaV3.self, SchemaV4.self, SchemaV5.self, SchemaV6.self, SchemaV7.self, SchemaV8.self, SchemaV9.self, SchemaV10.self, SchemaV11.self, SchemaV12.self, SchemaV13.self]
    }

    /// 版 5 までは項目を足しただけなので、SwiftData が自動で移す。
    /// 版 5 から版 6 は、JSON の中身を別のデータへ移すため、手順を書く（`JSONToRecordsMigration`）。
    /// 版 6 から版 7 は、取り込み元のデータを足しただけなので、SwiftData が自動で移す。
    /// 版 7 から版 8 は、完了日時を足したうえで、完了している Issue に値を入れる（`CompletedAtMigration`）。
    /// 版 8 から版 9 は、取り組みのデータと、Issue と取り組みの結び付きを足しただけなので、SwiftData が自動で移す。
    /// 版 9 から版 10 は、取り組みからプロジェクトの id を外しただけなので、SwiftData が自動で移す。
    /// 版 10 から版 11 は、取り組みに目標の日付を足しただけなので、SwiftData が自動で移す。
    /// 版 11 から版 12 は、Issue に開始日を足しただけなので、SwiftData が自動で移す。
    /// 版 12 から版 13 は、取り組みにアーカイブした日時を足しただけなので、SwiftData が自動で移す。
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
            .lightweight(fromVersion: SchemaV8.self, toVersion: SchemaV9.self),
            .lightweight(fromVersion: SchemaV9.self, toVersion: SchemaV10.self),
            .lightweight(fromVersion: SchemaV10.self, toVersion: SchemaV11.self),
            .lightweight(fromVersion: SchemaV11.self, toVersion: SchemaV12.self),
            .lightweight(fromVersion: SchemaV12.self, toVersion: SchemaV13.self),
        ]
    }
}

// 今の版の型を、版を書かずに使えるようにする。
typealias ProjectRecord = SchemaV13.ProjectRecord
typealias IssueRecord = SchemaV13.IssueRecord
typealias CommentRecord = SchemaV4.CommentRecord
typealias StatusRecord = SchemaV1.StatusRecord
typealias LabelRecord = SchemaV13.LabelRecord
typealias LinkRecord = SchemaV13.LinkRecord
typealias ChecklistItemRecord = SchemaV13.ChecklistItemRecord
typealias RemoteSourceRecord = SchemaV7.RemoteSourceRecord
typealias InitiativeRecord = SchemaV13.InitiativeRecord
