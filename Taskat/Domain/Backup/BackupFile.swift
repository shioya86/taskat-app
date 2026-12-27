//
//  BackupFile.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 書き出しのファイルの形式（JSON）。画面からの書き出しと REST の `GET /api/export` で、同じ形を使う。
///
/// ファイルには形式の版（`format_version`）を持たせる。形を変えるときは版を上げ、古い版のファイルも取り込めるようにする。
/// 項目名はスネークケース、日時は ISO 8601（ミリ秒まで）で書く。REST の応答と同じ書き方にそろえるため。
/// 参照（Issue のプロジェクト、ステータス、ラベル、取り組み、コメントの Issue）は id で持つ。
nonisolated struct BackupFile: Codable, Sendable {
    /// 今の形式の版。
    static let currentFormatVersion = 1

    /// ファイルの種類を表す値。Taskat の書き出しのファイルかを見分けるために使う。
    static let formatName = "taskat-backup"

    let format: String
    let formatVersion: Int
    let exportedAt: Date
    /// 書き出したアプリの版。
    let appVersion: String
    let statuses: [StatusDTO]
    let labels: [LabelDTO]
    let initiatives: [InitiativeDTO]
    let projects: [ProjectDTO]
    let issues: [IssueDTO]
    let comments: [CommentDTO]

    init(_ data: BackupData, appVersion: String, exportedAt: Date = .now) {
        format = Self.formatName
        formatVersion = Self.currentFormatVersion
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        statuses = data.statusList.statuses.map(StatusDTO.init)
        labels = data.labels.map(LabelDTO.init)
        initiatives = data.initiatives.map(InitiativeDTO.init)
        projects = data.projects.map { ProjectDTO($0, lastIssueNumber: data.lastIssueNumbers[$0.id] ?? 0) }
        issues = data.issues.map(IssueDTO.init)
        comments = data.comments.map(CommentDTO.init)
    }

    /// JSON にする。
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            var container = encoder.singleValueContainer()
            try container.encode(formatter.string(from: date))
        }
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return try encoder.encode(self)
    }

    struct StatusDTO: Codable, Sendable {
        let id: UUID
        let name: String
        let category: String

        init(_ status: Status) {
            id = status.id
            name = status.name
            category = status.category.rawValue
        }
    }

    struct LabelDTO: Codable, Sendable {
        let id: UUID
        let name: String
        let color: String

        init(_ label: IssueLabel) {
            id = label.id
            name = label.name
            color = label.color.rawValue
        }
    }

    struct InitiativeDTO: Codable, Sendable {
        let id: UUID
        let name: String
        let body: String
        let targetDate: Date?
        /// アーカイブした日時。形式の版 1 の途中で足したため、古いファイルにはない（ないときはアーカイブしていない）。
        let archivedAt: Date?
        let createdAt: Date

        init(_ initiative: Initiative) {
            id = initiative.id
            name = initiative.name
            body = initiative.body
            targetDate = initiative.targetDate
            archivedAt = initiative.archivedAt
            createdAt = initiative.createdAt
        }
    }

    struct LinkDTO: Codable, Sendable {
        let id: UUID
        let url: String
        let title: String?

        init(_ link: ExternalLink) {
            id = link.id
            url = link.url.absoluteString
            title = link.title
        }
    }

    struct ProjectDTO: Codable, Sendable {
        let id: UUID
        let key: String
        let name: String
        let body: String
        let links: [LinkDTO]
        let color: String
        let icon: String
        let archivedAt: Date?
        let createdAt: Date
        let lastIssueNumber: Int

        init(_ project: Project, lastIssueNumber: Int) {
            id = project.id
            key = project.key.rawValue
            name = project.name
            body = project.body
            links = project.links.map(LinkDTO.init)
            color = project.color.rawValue
            icon = project.icon.rawValue
            archivedAt = project.archivedAt
            createdAt = project.createdAt
            self.lastIssueNumber = lastIssueNumber
        }
    }

    struct ChecklistItemDTO: Codable, Sendable {
        let id: UUID
        let text: String
        let state: String
        let note: String
        let prerequisite: String

        init(_ item: ChecklistItem) {
            id = item.id
            text = item.text
            state = item.state.rawValue
            note = item.note
            prerequisite = item.prerequisite
        }
    }

    struct RemoteDTO: Codable, Sendable {
        let service: String
        let externalId: String
        let url: String
        let status: String
        let category: String
        let title: String
        let syncedAt: Date

        init(_ remote: RemoteSource) {
            service = remote.service
            externalId = remote.externalID
            url = remote.url.absoluteString
            status = remote.status
            category = remote.category.rawValue
            title = remote.title
            syncedAt = remote.syncedAt
        }
    }

    struct IssueDTO: Codable, Sendable {
        let id: UUID
        let projectId: UUID
        /// 課題の番号。課題キーは、プロジェクトのキーとこの番号からなる。
        let number: Int
        let title: String
        let body: String
        let statusId: UUID
        let startDate: Date?
        let dueDate: Date?
        let priority: String?
        let isFlagged: Bool
        let resolution: String?
        let completedAt: Date?
        let remote: RemoteDTO?
        let position: Int
        let labelIds: [UUID]
        let initiativeId: UUID?
        let links: [LinkDTO]
        let checklist: [ChecklistItemDTO]
        let createdAt: Date
        let createdBy: String?
        let updatedAt: Date

        init(_ issue: Issue) {
            id = issue.id
            projectId = issue.projectID
            number = issue.key.number
            title = issue.title
            body = issue.body
            statusId = issue.statusID
            startDate = issue.startDate
            dueDate = issue.dueDate
            priority = issue.priority?.rawValue
            isFlagged = issue.isFlagged
            resolution = issue.resolution?.rawValue
            completedAt = issue.completedAt
            remote = issue.remote.map(RemoteDTO.init)
            position = issue.position
            // 書き出すたびに順序が変わらないよう、並べてから書く。
            labelIds = issue.labelIDs.sorted { $0.uuidString < $1.uuidString }
            initiativeId = issue.initiativeID
            links = issue.links.map(LinkDTO.init)
            checklist = issue.checklist.map(ChecklistItemDTO.init)
            createdAt = issue.createdAt
            createdBy = issue.createdBy?.rawValue
            updatedAt = issue.updatedAt
        }
    }

    struct CommentDTO: Codable, Sendable {
        let id: UUID
        let issueId: UUID
        let body: String
        let createdAt: Date
        let createdBy: String?

        init(_ comment: IssueComment) {
            id = comment.id
            issueId = comment.issueID
            body = comment.body
            createdAt = comment.createdAt
            createdBy = comment.createdBy?.rawValue
        }
    }
}
