//
//  SettingTables.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

// ステータス、ラベルの表の読み書きと、Domain のエンティティとの変換。
//
// 意味を持つ値（カテゴリ、優先度など）が読めないときは、別の値に置き換えず `StoredDataError` を投げる。
// 色とアイコンは見た目だけに使うため、読めなければ初期値で表示する。
// 書き込みは、呼ぶ側がトランザクションの中で行う。

// MARK: - ステータス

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
}

// MARK: - ラベル

nonisolated extension SQLiteConnection {
    func labels() throws -> [IssueLabel] {
        try query("SELECT * FROM labels") { row in
            try IssueLabel(
                id: row.id("id"),
                name: row.text("name"),
                body: row.text("body"),
                color: PaletteColor(rawValue: row.text("color")) ?? .gray,
                projectID: row.optionalID("project_id")
            )
        }
    }

    func saveLabel(_ label: IssueLabel) throws {
        try execute(
            """
            INSERT INTO labels (id, name, body, color, project_id) VALUES (?, ?, ?, ?, ?)
            ON CONFLICT (id) DO UPDATE SET
                name = excluded.name, body = excluded.body, color = excluded.color, project_id = excluded.project_id
            """,
            [.id(label.id), .text(label.name), .text(label.body), .text(label.color.rawValue), .id(label.projectID)]
        )
    }

    /// ラベルを消す。Issue との結び付きも消える。
    func deleteLabel(id: UUID) throws {
        try execute("DELETE FROM labels WHERE id = ?", [.id(id)])
    }
}
