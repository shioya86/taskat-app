//
//  IssueTable.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

// Issue の表の読み書きと、Domain のエンティティとの変換。
//
// 意味を持つ値（カテゴリ、優先度など）が読めないときは、別の値に置き換えず `StoredDataError` を投げる。
// 書き込みは、呼ぶ側がトランザクションの中で行う。

nonisolated extension SQLiteConnection {
    func issues() throws -> [Issue] {
        try issues(where: "TRUE", [])
    }

    func issues(projectID: UUID) throws -> [Issue] {
        try issues(where: "project_id = ?", [.id(projectID)])
    }

    func issues(labelID: UUID) throws -> [Issue] {
        try issues(where: "id IN (SELECT issue_id FROM issue_labels WHERE label_id = ?)", [.id(labelID)])
    }

    func issue(id: UUID) throws -> Issue? {
        try issues(where: "id = ?", [.id(id)]).first
    }

    /// 条件に合う Issue を読む。結び付いた値は、表ごとに 1 回でまとめて読む。
    private func issues(where condition: String, _ values: [SQLiteValue]) throws -> [Issue] {
        let scope = "issue_id IN (SELECT id FROM issues WHERE \(condition))"
        let links = try links(table: "issue_links", owner: "issue_id", where: scope, values)
        let labelIDs = try labelIDs(where: scope, values)
        let checklists = try checklists(where: scope, values)
        let remotes = try remotes(where: scope, values)

        return try query("SELECT * FROM issues WHERE \(condition)", values) { row in
            let id = try row.id("id")
            return try Issue(
                id: id,
                projectID: row.id("project_id"),
                key: IssueKey(projectKey: ProjectKey(row.text("project_key")), number: row.integer("number")),
                title: row.text("title"),
                body: row.text("body"),
                statusID: row.id("status_id"),
                startDate: row.optionalDay("start_date"),
                dueDate: row.optionalDay("due_date"),
                priority: StoredDataError.decode(row.optionalText("priority"), as: IssuePriority.self, field: "Issue の優先度"),
                isFlagged: row.bool("is_flagged"),
                resolution: StoredDataError.decode(row.optionalText("resolution"), as: IssueResolution.self, field: "Issue の完了理由"),
                completedAt: row.optionalDateTime("completed_at"),
                remote: remotes[id]?.first,
                position: row.integer("position"),
                labelIDs: Set(labelIDs[id] ?? []),
                initiativeID: row.optionalID("initiative_id"),
                links: links[id] ?? [],
                checklist: checklists[id] ?? [],
                createdAt: row.dateTime("created_at"),
                createdBy: StoredDataError.decode(row.optionalText("created_by"), as: Creator.self, field: "Issue の作成元"),
                updatedAt: row.dateTime("updated_at")
            )
        }
    }

    /// Issue を保存する。存在しない取り組みとラベルは、付いていないものとして扱う。
    func saveIssue(_ issue: Issue) throws {
        try execute(
            """
            INSERT INTO issues (
                id, project_id, project_key, number, title, body, status_id, initiative_id, priority, is_flagged,
                start_date, due_date, resolution, completed_at, position, created_at, created_by, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, (SELECT id FROM initiatives WHERE id = ?), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                project_id = excluded.project_id, project_key = excluded.project_key, number = excluded.number,
                title = excluded.title, body = excluded.body, status_id = excluded.status_id,
                initiative_id = excluded.initiative_id, priority = excluded.priority, is_flagged = excluded.is_flagged,
                start_date = excluded.start_date, due_date = excluded.due_date, resolution = excluded.resolution,
                completed_at = excluded.completed_at, position = excluded.position, created_at = excluded.created_at,
                created_by = excluded.created_by, updated_at = excluded.updated_at
            """,
            [
                .id(issue.id), .id(issue.projectID), .text(issue.key.projectKey.rawValue), .integer(issue.key.number),
                .text(issue.title), .text(issue.body), .id(issue.statusID), .id(issue.initiativeID),
                .text(issue.priority?.rawValue), .bool(issue.isFlagged), .day(issue.startDate), .day(issue.dueDate),
                .text(issue.resolution?.rawValue), .dateTime(issue.completedAt), .integer(issue.position),
                .dateTime(issue.createdAt), .text(issue.createdBy?.rawValue), .dateTime(issue.updatedAt),
            ]
        )
        try saveLinks(issue.links, table: "issue_links", owner: "issue_id", ownerID: issue.id)
        try saveLabelIDs(issue.labelIDs, issueID: issue.id)
        try saveChecklist(issue.checklist, issueID: issue.id)
        try saveRemote(issue.remote, issueID: issue.id)
    }

    func deleteIssue(id: UUID) throws {
        try execute("DELETE FROM issues WHERE id = ?", [.id(id)])
    }

    func deleteIssues(projectID: UUID) throws {
        try execute("DELETE FROM issues WHERE project_id = ?", [.id(projectID)])
    }
}

// MARK: - Issue の中に入る値

// 読むときは、持ち主の Issue の id ごとにまとめる。書くときは、全体を置き換える。

nonisolated extension SQLiteConnection {
    private func labelIDs(where condition: String, _ values: [SQLiteValue]) throws -> [UUID: [UUID]] {
        try grouped(query("SELECT * FROM issue_labels WHERE \(condition)", values) { row in
            try (row.id("issue_id"), row.id("label_id"))
        })
    }

    private func saveLabelIDs(_ labelIDs: Set<UUID>, issueID: UUID) throws {
        try execute("DELETE FROM issue_labels WHERE issue_id = ?", [.id(issueID)])
        for labelID in labelIDs {
            try execute(
                "INSERT INTO issue_labels (issue_id, label_id) SELECT ?, id FROM labels WHERE id = ?",
                [.id(issueID), .id(labelID)]
            )
        }
    }

    private func checklists(where condition: String, _ values: [SQLiteValue]) throws -> [UUID: [ChecklistItem]] {
        try grouped(query("SELECT * FROM checklist_items WHERE \(condition) ORDER BY sort_order", values) { row in
            try (row.id("issue_id"), ChecklistItem(
                id: row.id("id"),
                text: row.text("text"),
                state: StoredDataError.decode(row.text("state"), as: ChecklistItemState.self, field: "チェックリストの項目の状態"),
                note: row.text("note"),
                prerequisite: row.text("prerequisite"),
                dueDate: row.optionalDay("due_date")
            ))
        })
    }

    private func saveChecklist(_ checklist: [ChecklistItem], issueID: UUID) throws {
        try execute("DELETE FROM checklist_items WHERE issue_id = ?", [.id(issueID)])
        for (order, item) in checklist.enumerated() {
            try execute(
                "INSERT INTO checklist_items (issue_id, sort_order, id, text, state, note, prerequisite, due_date) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                [
                    .id(issueID), .integer(order), .id(item.id), .text(item.text), .text(item.state.rawValue),
                    .text(item.note), .text(item.prerequisite), .day(item.dueDate),
                ]
            )
        }
    }

    private func remotes(where condition: String, _ values: [SQLiteValue]) throws -> [UUID: [RemoteSource]] {
        try grouped(query("SELECT * FROM issue_remotes WHERE \(condition)", values) { row in
            try (row.id("issue_id"), RemoteSource(
                service: row.text("service"),
                externalID: row.text("external_id"),
                url: row.text("url"),
                status: row.text("status"),
                category: StoredDataError.decode(row.text("category"), as: StatusCategory.self, field: "取り込み元のカテゴリ"),
                title: row.text("title"),
                syncedAt: row.dateTime("synced_at")
            ))
        })
    }

    private func saveRemote(_ remote: RemoteSource?, issueID: UUID) throws {
        try execute("DELETE FROM issue_remotes WHERE issue_id = ?", [.id(issueID)])
        if let remote {
            try execute(
                """
                INSERT INTO issue_remotes (issue_id, service, external_id, url, status, category, title, synced_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """,
                [
                    .id(issueID), .text(remote.service), .text(remote.externalID), .text(remote.url.absoluteString),
                    .text(remote.status), .text(remote.category.rawValue), .text(remote.title), .dateTime(remote.syncedAt),
                ]
            )
        }
    }
}
