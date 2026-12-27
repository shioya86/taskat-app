//
//  SchemaV6.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// SwiftData に保存するデータの形（版 6）。
// 版 5 まで JSON で持っていたラベル、リンク、チェックリストを、それぞれ別のデータとして持つ。
// - ラベル：Issue とラベルの結び付き（多対多）。ラベルを消すと、結び付きも消える。
// - リンク：Issue かプロジェクトに属するデータ。持ち主を消すと、一緒に消える。
// - チェックリストの項目：Issue に属するデータ。Issue を消すと、一緒に消える。
// リンクとチェックリストの項目は、結び付きに順番がないため、並び順（sortOrder）を持つ。
// コメントは版 4、ステータスは版 1 と同じものを使う。

nonisolated enum SchemaV6: VersionedSchema {
    static let versionIdentifier = Schema.Version(6, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            ProjectRecord.self, IssueRecord.self, SchemaV4.CommentRecord.self, SchemaV1.StatusRecord.self,
            LabelRecord.self, LinkRecord.self, ChecklistItemRecord.self,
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
            dueDate: Date?, priority: String?, isFlagged: Bool, resolution: String?, position: Int,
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

/// 版の移し替えの手順。
nonisolated enum TaskatMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self, SchemaV3.self, SchemaV4.self, SchemaV5.self, SchemaV6.self]
    }

    /// 版 5 までは項目を足しただけなので、SwiftData が自動で移す。
    /// 版 5 から版 6 は、JSON の中身を別のデータへ移すため、手順を書く（`JSONToRecordsMigration`）。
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
        ]
    }
}

/// 版 5 から版 6 への移し替え。
///
/// 版 6 には JSON の項目がないため、移し替えの前（版 5 の形で開いている間）に JSON を読んで手元に取っておき、
/// 移し替えの後（版 6 の形）に、取っておいた中身から別のデータを作る。
nonisolated enum JSONToRecordsMigration {
    /// 版 5 の JSON に入っていたリンク。
    private struct StoredLink: Decodable {
        var id: UUID
        var url: String
        var title: String?
    }

    /// 版 5 の JSON に入っていたチェックリストの項目。
    /// 後から足した項目は、足す前に保存したデータにはないため、省略できる。
    private struct StoredChecklistItem: Decodable {
        var id: UUID
        var text: String
        var isDone: Bool
        var state: String?
        var note: String?
        var prerequisite: String?
    }

    private struct IssueContents {
        var labelIDs: [UUID]
        var links: [StoredLink]
        var checklist: [StoredChecklistItem]
    }

    /// 移し替えの前に読んだ JSON の中身。移し替えは起動時に 1 回だけ、1 つのスレッドで行う。
    nonisolated(unsafe) private static var issueContents: [UUID: IssueContents] = [:]
    nonisolated(unsafe) private static var projectLinks: [UUID: [StoredLink]] = [:]

    /// 版 5 の形で開いている間に、JSON を読んで取っておく。
    static func readJSON(_ context: ModelContext) throws {
        let decoder = JSONDecoder()
        issueContents = [:]
        for record in try context.fetch(FetchDescriptor<SchemaV5.IssueRecord>()) {
            issueContents[record.id] = IssueContents(
                labelIDs: try decoder.decode([UUID].self, from: record.labelIDsJSON),
                links: try decoder.decode([StoredLink].self, from: record.linksJSON),
                checklist: try decoder.decode([StoredChecklistItem].self, from: record.checklistJSON)
            )
        }
        projectLinks = [:]
        for record in try context.fetch(FetchDescriptor<SchemaV1.ProjectRecord>()) {
            projectLinks[record.id] = try decoder.decode([StoredLink].self, from: record.linksJSON)
        }
    }

    /// 版 6 の形に移した後に、取っておいた中身から、ラベルの結び付き、リンク、チェックリストの項目を作る。
    static func writeRecords(_ context: ModelContext) throws {
        let labels = Dictionary(
            try context.fetch(FetchDescriptor<SchemaV6.LabelRecord>()).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for issue in try context.fetch(FetchDescriptor<SchemaV6.IssueRecord>()) {
            guard let contents = issueContents[issue.id] else {
                continue
            }
            // 消えたラベルを指していた id は、結び付けずに捨てる。
            issue.labels = contents.labelIDs.compactMap { labels[$0] }
            issue.links = contents.links.enumerated().map { order, link in
                insertLink(link, sortOrder: order, into: context)
            }
            issue.checklistItems = contents.checklist.enumerated().map { order, item in
                let record = SchemaV6.ChecklistItemRecord(
                    id: item.id,
                    text: item.text,
                    // 状態を持つ前に保存した項目は、完了の印から状態を決める。
                    state: item.state ?? (item.isDone ? ChecklistItemState.done : .open).rawValue,
                    note: item.note ?? "",
                    prerequisite: item.prerequisite ?? "",
                    sortOrder: order
                )
                context.insert(record)
                return record
            }
        }
        for project in try context.fetch(FetchDescriptor<SchemaV6.ProjectRecord>()) {
            project.links = (projectLinks[project.id] ?? []).enumerated().map { order, link in
                insertLink(link, sortOrder: order, into: context)
            }
        }
        try context.save()
        issueContents = [:]
        projectLinks = [:]
    }

    private static func insertLink(_ link: StoredLink, sortOrder: Int, into context: ModelContext) -> SchemaV6.LinkRecord {
        let record = SchemaV6.LinkRecord(id: link.id, url: link.url, title: link.title, sortOrder: sortOrder)
        context.insert(record)
        return record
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
