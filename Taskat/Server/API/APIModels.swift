//
//  APIModels.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// API で返す JSON の形（DTO）。REST と MCP で共有する。
// 項目名は Swift の書き方（camelCase）で書き、JSON にするときにスネークケースへ変換する。
// 形を変えたときは、openapi.yaml も同じ PR で更新する。

nonisolated struct ProjectDTO: Encodable, Sendable {
    let id: UUID
    let key: String
    let name: String
    let body: String
    let links: [LinkDTO]
    let color: String
    let icon: String
    let isArchived: Bool
    let issueCount: Int
    let createdAt: Date

    init(_ project: Project, issueCount: Int) {
        id = project.id
        key = project.key.rawValue
        name = project.name
        body = project.body
        links = project.links.map(LinkDTO.init)
        color = project.color.rawValue
        icon = project.icon.rawValue
        isArchived = project.isArchived
        self.issueCount = issueCount
        createdAt = project.createdAt
    }
}

nonisolated struct ProjectRefDTO: Encodable, Sendable {
    let key: String
    let name: String
}

nonisolated struct StatusDTO: Encodable, Sendable {
    let id: UUID
    let name: String
    let category: String

    init(_ status: Status) {
        id = status.id
        name = status.name
        category = status.category.rawValue
    }
}

/// Issue に付いたラベル。Issue の一覧が長くならないよう、説明などは省く。
nonisolated struct LabelRefDTO: Encodable, Sendable {
    let id: UUID
    let name: String
    let color: String

    init(_ label: IssueLabel) {
        id = label.id
        name = label.name
        color = label.color.rawValue
    }
}

nonisolated struct LabelDTO: Encodable, Sendable {
    let id: UUID
    let name: String
    let body: String
    let color: String
    /// 属するプロジェクトのキー。すべてのプロジェクトで使う共通のラベルなら null。
    let project: String?

    init(_ label: IssueLabel, projects: [Project.ID: Project]) {
        id = label.id
        name = label.name
        body = label.body
        color = label.color.rawValue
        project = label.projectID.flatMap { projects[$0]?.key.rawValue }
    }

    // 共通のラベルでも項目を省かず、null を書き出す。
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(body, forKey: .body)
        try container.encode(color, forKey: .color)
        try container.encode(project, forKey: .project)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, body, color, project
    }
}

nonisolated struct InitiativeDTO: Encodable, Sendable {
    let id: UUID
    let name: String
    let body: String
    /// 目標の日付（YYYY-MM-DD）。決めていなければ null。
    let targetDate: String?
    /// 属する Issue の数。
    let issueCount: Int
    /// 属する Issue のうち、完了のカテゴリのステータスにあるものの数。
    let completedIssueCount: Int
    /// 目標の日付を過ぎていて、終わっていない Issue が残っているか。
    let isOverdue: Bool
    /// アーカイブした日時。アーカイブしていなければ null。
    let archivedAt: Date?
    let createdAt: Date

    init(_ initiative: Initiative, progress: InitiativeProgress?) {
        let progress = progress ?? InitiativeProgress(issueCount: 0, completedCount: 0)
        id = initiative.id
        name = initiative.name
        body = initiative.body
        targetDate = initiative.targetDate.map(IssueContext.formatDate)
        issueCount = progress.issueCount
        completedIssueCount = progress.completedCount
        isOverdue = initiative.isOverdue(progress: progress)
        archivedAt = initiative.archivedAt
        createdAt = initiative.createdAt
    }

    // 目標の日付がないときも項目を省かず、null を書き出す。
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(body, forKey: .body)
        try container.encode(targetDate, forKey: .targetDate)
        try container.encode(issueCount, forKey: .issueCount)
        try container.encode(completedIssueCount, forKey: .completedIssueCount)
        try container.encode(isOverdue, forKey: .isOverdue)
        try container.encode(archivedAt, forKey: .archivedAt)
        try container.encode(createdAt, forKey: .createdAt)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, body, targetDate, issueCount, completedIssueCount, isOverdue, archivedAt, createdAt
    }
}

/// Issue の中で示す取り組み。
nonisolated struct InitiativeRefDTO: Encodable, Sendable {
    let id: UUID
    let name: String
}

nonisolated struct LinkDTO: Encodable, Sendable {
    let id: UUID
    let url: String
    let title: String?

    init(_ link: ExternalLink) {
        id = link.id
        url = link.url.absoluteString
        title = link.title
    }

    // 値がないときも項目を省かず、null を書き出す。AI やスクリプトが、項目の有無で迷わないようにするため。
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(url, forKey: .url)
        try container.encode(title, forKey: .title)
    }

    private enum CodingKeys: String, CodingKey {
        case id, url, title
    }
}

nonisolated struct ChecklistItemDTO: Encodable, Sendable {
    let id: UUID
    let text: String
    let isDone: Bool
    /// 状態（open、done、cancelled）。
    let state: String
    let note: String
    let prerequisite: String
    /// 期限（`YYYY-MM-DD`）。
    let dueDate: String?

    init(_ item: ChecklistItem) {
        id = item.id
        text = item.text
        isDone = item.isDone
        state = item.state.rawValue
        note = item.note
        prerequisite = item.prerequisite
        dueDate = item.dueDate.map(IssueContext.formatDate)
    }

    // 期限がないときも項目を省かず、null を書き出す。
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(text, forKey: .text)
        try container.encode(isDone, forKey: .isDone)
        try container.encode(state, forKey: .state)
        try container.encode(note, forKey: .note)
        try container.encode(prerequisite, forKey: .prerequisite)
        try container.encode(dueDate, forKey: .dueDate)
    }

    private enum CodingKeys: String, CodingKey {
        case id, text, isDone, state, note, prerequisite, dueDate
    }
}

/// 同期の Issue の取り込み元と、最後に同期したときのリモートの状態。
nonisolated struct RemoteDTO: Encodable, Sendable {
    let service: String
    let externalID: String
    let url: String
    let status: String
    let category: String
    let title: String
    let syncedAt: Date
    /// Taskat の値とリモートの値が食い違っている項目（今は status だけ）。
    let mismatches: [String]

    init(_ remote: RemoteSource, mismatches: Set<RemoteMismatch>) {
        service = remote.service
        externalID = remote.externalID
        url = remote.url.absoluteString
        status = remote.status
        category = remote.category.rawValue
        title = remote.title
        syncedAt = remote.syncedAt
        self.mismatches = RemoteMismatch.allCases.filter(mismatches.contains).map(\.rawValue)
    }
}

nonisolated struct IssueDTO: Encodable, Sendable {
    let id: UUID
    let key: String
    let title: String
    let body: String
    let project: ProjectRefDTO
    let status: StatusDTO
    let priority: String?
    let isFlagged: Bool
    /// 完了理由（done、wont_do）。完了のカテゴリのステータスでなければ null。
    let resolution: String?
    /// 完了日時（完了のカテゴリのステータスに入った日時）。完了のカテゴリのステータスでなければ null。
    let completedAt: Date?
    /// 同期の Issue の取り込み元。通常の Issue は null。
    let remote: RemoteDTO?
    /// 要確認（完了かどうかが Taskat とリモートで食い違っている）か。
    let needsReview: Bool
    /// 期限。日付だけを `YYYY-MM-DD` の形で返す。
    /// 開始日（YYYY-MM-DD）。なければ null。
    let startDate: String?
    let dueDate: String?
    let isOverdue: Bool
    let position: Int
    let labels: [LabelRefDTO]
    /// 属する取り組み。取り組みに属さなければ null。
    let initiative: InitiativeRefDTO?
    let links: [LinkDTO]
    let checklist: [ChecklistItemDTO]
    let commentCount: Int
    let createdAt: Date
    /// どこから作ったか（app、rest、mcp）。記録を始める前に作った Issue は null。
    let createdBy: String?
    let updatedAt: Date

    // 値がないとき（優先度なし、期限なし、作成元なし）も項目を省かず、null を書き出す。
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(key, forKey: .key)
        try container.encode(title, forKey: .title)
        try container.encode(body, forKey: .body)
        try container.encode(project, forKey: .project)
        try container.encode(status, forKey: .status)
        try container.encode(priority, forKey: .priority)
        try container.encode(isFlagged, forKey: .isFlagged)
        try container.encode(resolution, forKey: .resolution)
        try container.encode(completedAt, forKey: .completedAt)
        try container.encode(remote, forKey: .remote)
        try container.encode(needsReview, forKey: .needsReview)
        try container.encode(startDate, forKey: .startDate)
        try container.encode(dueDate, forKey: .dueDate)
        try container.encode(isOverdue, forKey: .isOverdue)
        try container.encode(position, forKey: .position)
        try container.encode(labels, forKey: .labels)
        try container.encode(initiative, forKey: .initiative)
        try container.encode(links, forKey: .links)
        try container.encode(checklist, forKey: .checklist)
        try container.encode(commentCount, forKey: .commentCount)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(createdBy, forKey: .createdBy)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    private enum CodingKeys: String, CodingKey {
        case id, key, title, body, project, status, priority, isFlagged, resolution, completedAt, remote, needsReview, startDate, dueDate, isOverdue, position
        case labels, initiative, links, checklist, commentCount, createdAt, createdBy, updatedAt
    }
}

nonisolated struct CommentDTO: Encodable, Sendable {
    let id: UUID
    let body: String
    let createdAt: Date
    /// どこから書いたか（app、rest、mcp）。記録を始める前に書いたコメントは null。
    let createdBy: String?

    init(_ comment: IssueComment) {
        id = comment.id
        body = comment.body
        createdAt = comment.createdAt
        createdBy = comment.createdBy?.rawValue
    }

    // 作成元がないときも項目を省かず、null を書き出す。
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(body, forKey: .body)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(createdBy, forKey: .createdBy)
    }

    private enum CodingKeys: String, CodingKey {
        case id, body, createdAt, createdBy
    }
}

/// 一覧の応答。配列をそのまま返さず `items` に入れる。あとから件数などの項目を足せるようにするため。
nonisolated struct ListDTO<Item: Encodable & Sendable>: Encodable, Sendable {
    let items: [Item]
    let count: Int

    init(_ items: [Item]) {
        self.items = items
        count = items.count
    }
}

/// Issue を DTO に変えるための、関連するデータのまとまり。
nonisolated struct IssueContext: Sendable {
    let projects: [Project.ID: Project]
    let statusList: StatusList
    let labels: [IssueLabel.ID: IssueLabel]
    let initiatives: [Initiative.ID: Initiative]
    let commentCounts: [Issue.ID: Int]

    /// 日付（Issue の期限、取り組みの目標の日付）を `YYYY-MM-DD` にする。日付は利用者の Mac の暦で保存しているため、その暦で書き出す。
    static func formatDate(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    func dto(for issue: Issue) -> IssueDTO {
        let project = projects[issue.projectID]
        let status = statusList.status(id: issue.statusID) ?? statusList.first
        let mismatches = issue.remoteMismatches(statusCategory: status.category)
        return IssueDTO(
            id: issue.id,
            key: issue.key.description,
            title: issue.title,
            body: issue.body,
            project: ProjectRefDTO(key: issue.key.projectKey.rawValue, name: project?.name ?? ""),
            status: StatusDTO(status),
            priority: issue.priority?.rawValue,
            isFlagged: issue.isFlagged,
            resolution: issue.resolution(in: status.category)?.rawValue,
            completedAt: issue.completedAt,
            remote: issue.remote.map { RemoteDTO($0, mismatches: mismatches) },
            needsReview: !mismatches.isEmpty,
            startDate: issue.startDate.map(Self.formatDate),
            dueDate: issue.dueDate.map(Self.formatDate),
            isOverdue: issue.isOverdue(statusCategory: status.category),
            position: issue.position,
            labels: issue.labelIDs.compactMap { labels[$0] }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                .map(LabelRefDTO.init),
            initiative: issue.initiativeID.flatMap { initiatives[$0] }.map { InitiativeRefDTO(id: $0.id, name: $0.name) },
            links: issue.links.map(LinkDTO.init),
            checklist: issue.checklist.map(ChecklistItemDTO.init),
            commentCount: commentCounts[issue.id] ?? 0,
            createdAt: issue.createdAt,
            createdBy: issue.createdBy?.rawValue,
            updatedAt: issue.updatedAt
        )
    }
}
