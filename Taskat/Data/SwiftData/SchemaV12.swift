//
//  SchemaV12.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// SwiftData に保存するデータの形（版 12）。
// 版 11 から、Issue に開始日を足した。
// Issue と結び付く型（プロジェクト、ラベル、リンク、チェックリストの項目、取り組み）は、結び付く先の型が変わるため、版 11 と同じ中身で書き直す。
// コメントは版 4、ステータスは版 1、取り込み元は版 7 と同じものを使う。

nonisolated enum SchemaV12: VersionedSchema {
    static let versionIdentifier = Schema.Version(12, 0, 0)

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
        /// この取り組みに属する Issue。
        var issues: [IssueRecord] = []

        init(id: UUID, name: String, body: String, createdAt: Date, targetDate: Date?) {
            self.id = id
            self.name = name
            self.body = body
            self.createdAt = createdAt
            self.targetDate = targetDate
        }
    }
}
