//
//  CommentTable.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

// コメントの表の読み書きと、Domain のエンティティとの変換。
//
// 意味を持つ値（カテゴリ、優先度など）が読めないときは、別の値に置き換えず `StoredDataError` を投げる。
// 書き込みは、呼ぶ側がトランザクションの中で行う。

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
