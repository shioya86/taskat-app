//
//  RecordMapping.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// 保存用の型（Record）と Domain のエンティティの相互変換。
// 保存されているデータは、保存したときに Domain の規則を満たしていたため、読み込みで規則に違反することは通常ない。
// 違反していた場合（ファイルの破損など）は、Domain のエラーをそのまま投げる。
// 意味を持つ値（カテゴリ、優先度など）が読めないときは、別の値に置き換えず `StoredDataError` を投げる。
// 色とアイコンは見た目だけに使うため、読めなければ初期値で表示する。
//
// 結び付き（ラベル、リンク、チェックリストの項目）の書き込みは、ModelContext が要るため SwiftDataStore で行う。

/// 保存されているデータが読めなかった。ファイルが壊れているか、新しい版のアプリで保存したデータを読もうとした。
nonisolated struct StoredDataError: LocalizedError {
    let field: String
    let value: String

    var errorDescription: String? {
        "保存されているデータを読めませんでした。\(field) の値「\(value)」は、このアプリでは使えません。"
    }

    /// 保存されている文字列を、列挙型の値にする。
    ///
    /// - Throws: どの値にも当たらなければ `StoredDataError`。
    static func decode<T: RawRepresentable>(_ rawValue: String, as type: T.Type, field: String) throws -> T where T.RawValue == String {
        guard let value = T(rawValue: rawValue) else {
            throw StoredDataError(field: field, value: rawValue)
        }
        return value
    }

    /// 省略できる値を、列挙型の値にする。`nil` なら `nil` を返す。
    static func decode<T: RawRepresentable>(_ rawValue: String?, as type: T.Type, field: String) throws -> T? where T.RawValue == String {
        try rawValue.map { try decode($0, as: type, field: field) }
    }
}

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
            archivedAt: archivedAt,
            createdAt: createdAt
        )
    }

    /// Domain のプロジェクトの項目を書き写す。リンク、並び順、番号のカウンターは変えない。
    func update(from project: Project) {
        key = project.key.rawValue
        name = project.name
        body = project.body
        color = project.color.rawValue
        icon = project.icon.rawValue
        archivedAt = project.archivedAt
        createdAt = project.createdAt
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
            completedAt: completedAt,
            remote: remote?.toDomain(),
            position: position,
            labelIDs: Set(labels.map(\.id)),
            initiativeID: initiative?.id,
            links: links.sorted { $0.sortOrder < $1.sortOrder }.map { try $0.toDomain() },
            checklist: checklistItems.sorted { $0.sortOrder < $1.sortOrder }.map { try $0.toDomain() },
            createdAt: createdAt,
            createdBy: StoredDataError.decode(createdBy, as: Creator.self, field: "Issue の作成元"),
            updatedAt: updatedAt
        )
    }

    /// Domain の Issue の項目を書き写す。ラベル、取り組み、リンク、チェックリストの項目は変えない。
    func update(from issue: Issue) {
        projectID = issue.projectID
        projectKey = issue.key.projectKey.rawValue
        number = issue.key.number
        title = issue.title
        body = issue.body
        statusID = issue.statusID
        startDate = issue.startDate
        dueDate = issue.dueDate
        priority = issue.priority?.rawValue
        isFlagged = issue.isFlagged
        resolution = issue.resolution?.rawValue
        completedAt = issue.completedAt
        position = issue.position
        createdAt = issue.createdAt
        createdBy = issue.createdBy?.rawValue
        updatedAt = issue.updatedAt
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
            syncedAt: syncedAt
        )
    }

    /// Domain の取り込み元の項目を書き写す。
    func update(from remote: RemoteSource) {
        service = remote.service
        externalID = remote.externalID
        url = remote.url.absoluteString
        status = remote.status
        category = remote.category.rawValue
        title = remote.title
        syncedAt = remote.syncedAt
    }
}

// MARK: - Link, ChecklistItem

nonisolated extension LinkRecord {
    func toDomain() throws -> ExternalLink {
        try ExternalLink(id: id, url: url, title: title)
    }

    /// Domain のリンクの項目と、持ち主の中での並び順を書き写す。
    func update(from link: ExternalLink, sortOrder: Int) {
        url = link.url.absoluteString
        title = link.title
        self.sortOrder = sortOrder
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

    /// Domain のチェックリストの項目と、チェックリストの中での並び順を書き写す。
    func update(from item: ChecklistItem, sortOrder: Int) {
        text = item.text
        state = item.state.rawValue
        note = item.note
        prerequisite = item.prerequisite
        self.sortOrder = sortOrder
    }
}

// MARK: - Comment, Status, Label

nonisolated extension CommentRecord {
    func toDomain() throws -> IssueComment {
        try IssueComment(
            id: id,
            issueID: issueID,
            body: body,
            createdAt: createdAt,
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
        try Initiative(id: id, name: name, body: body, targetDate: targetDate, archivedAt: archivedAt, createdAt: createdAt)
    }
}

nonisolated extension LabelRecord {
    func toDomain() throws -> IssueLabel {
        try IssueLabel(id: id, name: name, color: PaletteColor(rawValue: color) ?? .gray)
    }
}
