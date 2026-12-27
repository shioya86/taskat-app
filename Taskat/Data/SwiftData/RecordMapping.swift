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

/// JSON に変換して保存するリンク。
nonisolated struct StoredLink: Codable {
    var id: UUID
    var url: String
    var title: String?
}

/// JSON に変換して保存するチェックリストの項目。
nonisolated struct StoredChecklistItem: Codable {
    var id: UUID
    var text: String
    /// 完了したかどうか。状態を持つ前に保存した項目は、これだけで状態を表す。
    var isDone: Bool
    /// 状態（ChecklistItemState の rawValue）。状態を持つ前に保存した項目にはないため、省略できるようにする。
    var state: String?
    /// やることの詳細。詳細を持つ前に保存した項目にはないため、省略できるようにする。
    var note: String?
    /// 先に終わらせること。これを持つ前に保存した項目にはないため、省略できるようにする。
    var prerequisite: String?
}

nonisolated enum RecordCoding {
    static func encode<T: Encodable>(_ value: T) throws -> Data {
        try JSONEncoder().encode(value)
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try JSONDecoder().decode(type, from: data)
    }

    static func encodeLinks(_ links: [ExternalLink]) throws -> Data {
        try encode(links.map { StoredLink(id: $0.id, url: $0.url.absoluteString, title: $0.title) })
    }

    static func decodeLinks(_ data: Data) throws -> [ExternalLink] {
        try decode([StoredLink].self, from: data).map { try ExternalLink(id: $0.id, url: $0.url, title: $0.title) }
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
            links: RecordCoding.decodeLinks(linksJSON),
            color: PaletteColor(rawValue: color) ?? .blue,
            icon: ProjectIcon(rawValue: icon) ?? .folder,
            archivedAt: archivedAt,
            createdAt: createdAt
        )
    }

    /// Domain のプロジェクトの内容を書き写す。並び順と番号のカウンターは変えない。
    func update(from project: Project) throws {
        key = project.key.rawValue
        name = project.name
        body = project.body
        linksJSON = try RecordCoding.encodeLinks(project.links)
        color = project.color.rawValue
        icon = project.icon.rawValue
        archivedAt = project.archivedAt
        createdAt = project.createdAt
    }
}

// MARK: - Issue

nonisolated extension IssueRecord {
    func toDomain() throws -> Issue {
        let checklist = try RecordCoding.decode([StoredChecklistItem].self, from: checklistJSON)
            .map {
                try ChecklistItem(
                    id: $0.id,
                    text: $0.text,
                    state: $0.state.flatMap(ChecklistItemState.init(rawValue:)) ?? ($0.isDone ? .done : .open),
                    note: $0.note ?? "",
                    prerequisite: $0.prerequisite ?? ""
                )
            }
        return try Issue(
            id: id,
            projectID: projectID,
            key: IssueKey(projectKey: ProjectKey(projectKey), number: number),
            title: title,
            body: body,
            statusID: statusID,
            dueDate: dueDate,
            priority: priority.flatMap(IssuePriority.init(rawValue:)),
            isFlagged: isFlagged,
            resolution: resolution.flatMap(IssueResolution.init(rawValue:)),
            position: position,
            labelIDs: Set(RecordCoding.decode([UUID].self, from: labelIDsJSON)),
            links: RecordCoding.decodeLinks(linksJSON),
            checklist: checklist,
            createdAt: createdAt,
            createdBy: createdBy.flatMap(Creator.init(rawValue:)),
            updatedAt: updatedAt
        )
    }

    /// Domain の Issue の内容を書き写す。
    func update(from issue: Issue) throws {
        projectID = issue.projectID
        projectKey = issue.key.projectKey.rawValue
        number = issue.key.number
        title = issue.title
        body = issue.body
        statusID = issue.statusID
        dueDate = issue.dueDate
        priority = issue.priority?.rawValue
        isFlagged = issue.isFlagged
        resolution = issue.resolution?.rawValue
        position = issue.position
        // 並び順が毎回変わらないよう、ラベルの id は並べてから保存する。
        labelIDsJSON = try RecordCoding.encode(issue.labelIDs.sorted { $0.uuidString < $1.uuidString })
        linksJSON = try RecordCoding.encodeLinks(issue.links)
        checklistJSON = try RecordCoding.encode(
            issue.checklist.map {
                StoredChecklistItem(
                    id: $0.id,
                    text: $0.text,
                    isDone: $0.isDone,
                    state: $0.state.rawValue,
                    note: $0.note,
                    prerequisite: $0.prerequisite
                )
            }
        )
        createdAt = issue.createdAt
        createdBy = issue.createdBy?.rawValue
        updatedAt = issue.updatedAt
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
            createdBy: createdBy.flatMap(Creator.init(rawValue:))
        )
    }
}

nonisolated extension StatusRecord {
    func toDomain() throws -> Status {
        try Status(id: id, name: name, category: StatusCategory(rawValue: category) ?? .todo)
    }
}

nonisolated extension LabelRecord {
    func toDomain() throws -> IssueLabel {
        try IssueLabel(id: id, name: name, color: PaletteColor(rawValue: color) ?? .gray)
    }
}
