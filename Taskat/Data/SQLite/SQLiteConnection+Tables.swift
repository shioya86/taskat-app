//
//  SQLiteConnection+Tables.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

// 表の読み書き。Domain のエンティティとの変換も、ここで行う。
//
// 意味を持つ値（カテゴリ、優先度など）が読めないときは、別の値に置き換えず `StoredDataError` を投げる。
// 色とアイコンは見た目だけに使うため、読めなければ初期値で表示する。
// 書き込みは、呼ぶ側がトランザクションの中で行う。

// MARK: - Project

nonisolated extension SQLiteConnection {
    func projects() throws -> [Project] {
        let links = try links(table: "project_links", owner: "project_id")
        return try query("SELECT * FROM projects ORDER BY sort_order") { row in
            let id = try row.id("id")
            return try Project(
                id: id,
                key: ProjectKey(row.text("key")),
                name: row.text("name"),
                body: row.text("body"),
                links: links[id] ?? [],
                color: PaletteColor(rawValue: row.text("color")) ?? .blue,
                icon: ProjectIcon(rawValue: row.text("icon")) ?? .folder,
                archivedAt: row.optionalDateTime("archived_at"),
                createdAt: row.dateTime("created_at")
            )
        }
    }

    /// プロジェクトを保存する。新しいものは並び順の末尾に加える。並び順と番号のカウンターは、すでにあれば変えない。
    func saveProject(_ project: Project) throws {
        try execute(
            """
            INSERT INTO projects (id, key, name, body, color, icon, archived_at, created_at, sort_order)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, (SELECT COALESCE(MAX(sort_order), -1) + 1 FROM projects))
            ON CONFLICT (id) DO UPDATE SET
                key = excluded.key, name = excluded.name, body = excluded.body, color = excluded.color, icon = excluded.icon,
                archived_at = excluded.archived_at, created_at = excluded.created_at
            """,
            [
                .id(project.id), .text(project.key.rawValue), .text(project.name), .text(project.body),
                .text(project.color.rawValue), .text(project.icon.rawValue),
                .dateTime(project.archivedAt), .dateTime(project.createdAt),
            ]
        )
        try saveLinks(project.links, table: "project_links", owner: "project_id", ownerID: project.id)
    }

    func saveProjectOrder(_ projectIDs: [UUID]) throws {
        let current = try query("SELECT id FROM projects ORDER BY sort_order") { try $0.id("id") }
        for (order, id) in current.reordered(by: projectIDs, id: \.self).enumerated() {
            try execute("UPDATE projects SET sort_order = ? WHERE id = ?", [.integer(order), .id(id)])
        }
    }

    func deleteProject(id: UUID) throws {
        try execute("DELETE FROM projects WHERE id = ?", [.id(id)])
    }

    func nextIssueNumber(projectID: UUID) throws -> Int {
        let numbers = try query(
            "UPDATE projects SET last_issue_number = last_issue_number + 1 WHERE id = ? RETURNING last_issue_number",
            [.id(projectID)]
        ) { try $0.integer("last_issue_number") }
        guard let number = numbers.first else {
            throw DomainError.projectNotFound(id: projectID)
        }
        return number
    }

    func lastIssueNumbers() throws -> [UUID: Int] {
        let numbers = try query("SELECT id, last_issue_number FROM projects") { try ($0.id("id"), $0.integer("last_issue_number")) }
        return Dictionary(uniqueKeysWithValues: numbers)
    }
}

// MARK: - Issue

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
        let labelIDs = try grouped(query("SELECT * FROM issue_labels WHERE \(scope)", values) { row in
            try (row.id("issue_id"), row.id("label_id"))
        })
        let checklists = try grouped(query("SELECT * FROM checklist_items WHERE \(scope) ORDER BY sort_order", values) { row in
            try (row.id("issue_id"), ChecklistItem(
                id: row.id("id"),
                text: row.text("text"),
                state: StoredDataError.decode(row.text("state"), as: ChecklistItemState.self, field: "チェックリストの項目の状態"),
                note: row.text("note"),
                prerequisite: row.text("prerequisite")
            ))
        })
        let remotes = try grouped(query("SELECT * FROM issue_remotes WHERE \(scope)", values) { row in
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

        try execute("DELETE FROM issue_labels WHERE issue_id = ?", [.id(issue.id)])
        for labelID in issue.labelIDs {
            try execute(
                "INSERT INTO issue_labels (issue_id, label_id) SELECT ?, id FROM labels WHERE id = ?",
                [.id(issue.id), .id(labelID)]
            )
        }

        try execute("DELETE FROM checklist_items WHERE issue_id = ?", [.id(issue.id)])
        for (order, item) in issue.checklist.enumerated() {
            try execute(
                "INSERT INTO checklist_items (issue_id, sort_order, id, text, state, note, prerequisite) VALUES (?, ?, ?, ?, ?, ?, ?)",
                [
                    .id(issue.id), .integer(order), .id(item.id), .text(item.text), .text(item.state.rawValue),
                    .text(item.note), .text(item.prerequisite),
                ]
            )
        }

        try execute("DELETE FROM issue_remotes WHERE issue_id = ?", [.id(issue.id)])
        if let remote = issue.remote {
            try execute(
                """
                INSERT INTO issue_remotes (issue_id, service, external_id, url, status, category, title, synced_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """,
                [
                    .id(issue.id), .text(remote.service), .text(remote.externalID), .text(remote.url.absoluteString),
                    .text(remote.status), .text(remote.category.rawValue), .text(remote.title), .dateTime(remote.syncedAt),
                ]
            )
        }
    }

    func deleteIssue(id: UUID) throws {
        try execute("DELETE FROM issues WHERE id = ?", [.id(id)])
    }

    func deleteIssues(projectID: UUID) throws {
        try execute("DELETE FROM issues WHERE project_id = ?", [.id(projectID)])
    }
}

// MARK: - Comment

nonisolated extension SQLiteConnection {
    func comments() throws -> [IssueComment] {
        try query("SELECT * FROM comments", [], comment)
    }

    func comments(issueID: UUID) throws -> [IssueComment] {
        try query("SELECT * FROM comments WHERE issue_id = ?", [.id(issueID)], comment)
    }

    func commentCount(issueID: UUID) throws -> Int {
        try query("SELECT COUNT(*) AS count FROM comments WHERE issue_id = ?", [.id(issueID)]) { try $0.integer("count") }.first ?? 0
    }

    private func comment(from row: SQLiteRow) throws -> IssueComment {
        try IssueComment(
            id: row.id("id"),
            issueID: row.id("issue_id"),
            body: row.text("body"),
            createdAt: row.dateTime("created_at"),
            createdBy: StoredDataError.decode(row.optionalText("created_by"), as: Creator.self, field: "コメントの作成元")
        )
    }

    func saveComment(_ comment: IssueComment) throws {
        try execute(
            """
            INSERT INTO comments (id, issue_id, body, created_at, created_by) VALUES (?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET body = excluded.body
            """,
            [
                .id(comment.id), .id(comment.issueID), .text(comment.body), .dateTime(comment.createdAt),
                .text(comment.createdBy?.rawValue),
            ]
        )
    }

    func deleteComment(id: UUID) throws {
        try execute("DELETE FROM comments WHERE id = ?", [.id(id)])
    }

    func deleteComments(issueIDs: Set<UUID>) throws {
        for issueID in issueIDs {
            try execute("DELETE FROM comments WHERE issue_id = ?", [.id(issueID)])
        }
    }
}

// MARK: - Status, Label, Initiative

nonisolated extension SQLiteConnection {
    /// ステータスの一覧。まだ一度も保存していなければ `nil`。
    func statusList() throws -> StatusList? {
        let statuses = try query("SELECT * FROM statuses ORDER BY sort_order") { row in
            try Status(
                id: row.id("id"),
                name: row.text("name"),
                category: StoredDataError.decode(row.text("category"), as: StatusCategory.self, field: "ステータスのカテゴリ")
            )
        }
        return statuses.isEmpty ? nil : try StatusList(statuses)
    }

    /// ステータスの一覧の全体を置き換える。
    func saveStatusList(_ statusList: StatusList) throws {
        try execute("DELETE FROM statuses")
        for (order, status) in statusList.statuses.enumerated() {
            try execute(
                "INSERT INTO statuses (id, name, category, sort_order) VALUES (?, ?, ?, ?)",
                [.id(status.id), .text(status.name), .text(status.category.rawValue), .integer(order)]
            )
        }
    }

    func labels() throws -> [IssueLabel] {
        try query("SELECT * FROM labels") { row in
            try IssueLabel(id: row.id("id"), name: row.text("name"), color: PaletteColor(rawValue: row.text("color")) ?? .gray)
        }
    }

    func saveLabel(_ label: IssueLabel) throws {
        try execute(
            """
            INSERT INTO labels (id, name, color) VALUES (?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET name = excluded.name, color = excluded.color
            """,
            [.id(label.id), .text(label.name), .text(label.color.rawValue)]
        )
    }

    /// ラベルを消す。Issue との結び付きも消える。
    func deleteLabel(id: UUID) throws {
        try execute("DELETE FROM labels WHERE id = ?", [.id(id)])
    }

    func initiatives() throws -> [Initiative] {
        try query("SELECT * FROM initiatives") { row in
            try Initiative(
                id: row.id("id"),
                name: row.text("name"),
                body: row.text("body"),
                targetDate: row.optionalDay("target_date"),
                archivedAt: row.optionalDateTime("archived_at"),
                createdAt: row.dateTime("created_at")
            )
        }
    }

    func saveInitiative(_ initiative: Initiative) throws {
        try execute(
            """
            INSERT INTO initiatives (id, name, body, target_date, archived_at, created_at) VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                name = excluded.name, body = excluded.body, target_date = excluded.target_date, archived_at = excluded.archived_at
            """,
            [
                .id(initiative.id), .text(initiative.name), .text(initiative.body), .day(initiative.targetDate),
                .dateTime(initiative.archivedAt), .dateTime(initiative.createdAt),
            ]
        )
    }

    /// 取り組みを消す。属していた Issue は残り、結び付きだけが外れる。
    func deleteInitiative(id: UUID) throws {
        try execute("DELETE FROM initiatives WHERE id = ?", [.id(id)])
    }
}

// MARK: - データ全体

nonisolated extension SQLiteConnection {
    /// 保存しているデータをすべて読む。
    func allData() throws -> BackupData {
        try BackupData(
            projects: projects(),
            lastIssueNumbers: lastIssueNumbers(),
            statusList: statusList() ?? .defaults(),
            labels: labels(),
            initiatives: initiatives(),
            issues: issues(),
            comments: comments()
        )
    }

    /// 保存しているデータを、すべて `data` で置き換える。
    func replaceAll(with data: BackupData) throws {
        // Issue やプロジェクトの中に入る値は、持ち主と一緒に消える。
        for table in ["comments", "issues", "projects", "labels", "initiatives"] {
            try execute("DELETE FROM \(table)")
        }
        try saveStatusList(data.statusList)
        try data.labels.forEach(saveLabel)
        try data.initiatives.forEach(saveInitiative)
        for project in data.projects {
            try saveProject(project)
            try execute(
                "UPDATE projects SET last_issue_number = ? WHERE id = ?",
                [.integer(data.lastIssueNumbers[project.id] ?? 0), .id(project.id)]
            )
        }
        try data.issues.forEach(saveIssue)
        try data.comments.forEach(saveComment)
    }
}

// MARK: - リンク

nonisolated extension SQLiteConnection {
    private func links(
        table: String, owner: String, where condition: String = "TRUE", _ values: [SQLiteValue] = []
    ) throws -> [UUID: [ExternalLink]] {
        try grouped(query("SELECT * FROM \(table) WHERE \(condition) ORDER BY sort_order", values) { row in
            try (row.id(owner), ExternalLink(id: row.id("id"), url: row.text("url"), title: row.optionalText("title")))
        })
    }

    private func saveLinks(_ links: [ExternalLink], table: String, owner: String, ownerID: UUID) throws {
        try execute("DELETE FROM \(table) WHERE \(owner) = ?", [.id(ownerID)])
        for (order, link) in links.enumerated() {
            try execute(
                "INSERT INTO \(table) (\(owner), sort_order, id, url, title) VALUES (?, ?, ?, ?, ?)",
                [.id(ownerID), .integer(order), .id(link.id), .text(link.url.absoluteString), .text(link.title)]
            )
        }
    }

    /// 持ち主の id ごとにまとめる。まとまりの中の順は変えない。
    private func grouped<Value>(_ pairs: [(UUID, Value)]) -> [UUID: [Value]] {
        Dictionary(grouping: pairs, by: \.0).mapValues { $0.map(\.1) }
    }
}
