//
//  ProjectTable.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

// プロジェクトの表の読み書きと、Domain のエンティティとの変換。
//
// 色とアイコンは見た目だけに使うため、読めなければ初期値で表示する。
// 書き込みは、呼ぶ側がトランザクションの中で行う。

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
