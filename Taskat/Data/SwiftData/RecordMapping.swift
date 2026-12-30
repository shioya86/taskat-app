//
//  RecordMapping.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// SwiftData の保存用の型（Record）を、Domain のエンティティにする。SQLite への移行（SwiftDataMigration）だけで使う。
// 保存されているデータは、保存したときに Domain の規則を満たしていたため、読み込みで規則に違反することは通常ない。
// 違反していた場合（ファイルの破損など）は、Domain のエラーをそのまま投げる。
// 意味を持つ値（カテゴリ、優先度など）が読めないときは、別の値に置き換えず `StoredDataError` を投げる。
// 色とアイコンは見た目だけに使うため、読めなければ初期値で表示する。
// 日時は、SQLite に保存する細かさ（ミリ秒）にそろえる。移した後のデータと、そのまま比べられるようにするため。

// MARK: - Project

nonisolated extension ProjectRecord {
    func toDomain() throws -> Project {
        try Project(
            id: id,
            key: ProjectKey(key),
            name: name,
            body: body,
            links: links.sorted { $0.sortOrder < $1.sortOrder }.map { try $0.toDomain() },
            color: PaletteColor(rawValue: color) ?? .blue,
            icon: ProjectIcon(rawValue: icon) ?? .folder,
            archivedAt: archivedAt.map(StoredDate.rounded),
            createdAt: StoredDate.rounded(createdAt)
        )
    }
}

// MARK: - Issue

nonisolated extension IssueRecord {
    /// - Parameter remote: この Issue の取り込み元。通常の Issue は `nil`。
    func toDomain(remote: RemoteSourceRecord?) throws -> Issue {
        try Issue(
            id: id,
            projectID: projectID,
            key: IssueKey(projectKey: ProjectKey(projectKey), number: number),
            title: title,
            body: body,
            statusID: statusID,
            startDate: startDate,
            dueDate: dueDate,
            priority: StoredDataError.decode(priority, as: IssuePriority.self, field: "Issue の優先度"),
            isFlagged: isFlagged,
            resolution: StoredDataError.decode(resolution, as: IssueResolution.self, field: "Issue の完了理由"),
            completedAt: completedAt.map(StoredDate.rounded),
            remote: remote?.toDomain(),
            position: position,
            labelIDs: Set(labels.map(\.id)),
            initiativeID: initiative?.id,
            links: links.sorted { $0.sortOrder < $1.sortOrder }.map { try $0.toDomain() },
            checklist: checklistItems.sorted { $0.sortOrder < $1.sortOrder }.map { try $0.toDomain() },
            createdAt: StoredDate.rounded(createdAt),
            createdBy: StoredDataError.decode(createdBy, as: Creator.self, field: "Issue の作成元"),
            updatedAt: StoredDate.rounded(updatedAt)
        )
    }
}

// MARK: - RemoteSource

nonisolated extension RemoteSourceRecord {
    func toDomain() throws -> RemoteSource {
        try RemoteSource(
            service: service,
            externalID: externalID,
            url: url,
            status: status,
            category: StoredDataError.decode(category, as: StatusCategory.self, field: "取り込み元のカテゴリ"),
            title: title,
            syncedAt: StoredDate.rounded(syncedAt)
        )
    }
}

// MARK: - Link, ChecklistItem

nonisolated extension LinkRecord {
    func toDomain() throws -> ExternalLink {
        try ExternalLink(id: id, url: url, title: title)
    }
}

nonisolated extension ChecklistItemRecord {
    func toDomain() throws -> ChecklistItem {
        try ChecklistItem(
            id: id,
            text: text,
            state: StoredDataError.decode(state, as: ChecklistItemState.self, field: "チェックリストの項目の状態"),
            note: note,
            prerequisite: prerequisite
        )
    }
}

// MARK: - Comment, Status, Label

nonisolated extension CommentRecord {
    func toDomain() throws -> IssueComment {
        try IssueComment(
            id: id,
            issueID: issueID,
            body: body,
            createdAt: StoredDate.rounded(createdAt),
            createdBy: StoredDataError.decode(createdBy, as: Creator.self, field: "コメントの作成元")
        )
    }
}

nonisolated extension StatusRecord {
    func toDomain() throws -> Status {
        try Status(id: id, name: name, category: StoredDataError.decode(category, as: StatusCategory.self, field: "ステータスのカテゴリ"))
    }
}

nonisolated extension InitiativeRecord {
    func toDomain() throws -> Initiative {
        try Initiative(id: id, name: name, body: body, targetDate: targetDate, archivedAt: archivedAt.map(StoredDate.rounded), createdAt: StoredDate.rounded(createdAt))
    }
}

nonisolated extension LabelRecord {
    func toDomain() throws -> IssueLabel {
        try IssueLabel(id: id, name: name, color: PaletteColor(rawValue: color) ?? .gray)
    }
}
