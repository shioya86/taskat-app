//
//  LinkTable.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

// リンクの表の読み書き。プロジェクトと Issue で、同じ形の表を使う。

nonisolated extension SQLiteConnection {
    /// 持ち主の id ごとに、リンクを並び順で読む。
    func links(
        table: String, owner: String, where condition: String = "TRUE", _ values: [SQLiteValue] = []
    ) throws -> [UUID: [ExternalLink]] {
        try grouped(query("SELECT * FROM \(table) WHERE \(condition) ORDER BY sort_order", values) { row in
            try (row.id(owner), ExternalLink(id: row.id("id"), url: row.text("url"), title: row.optionalText("title")))
        })
    }

    /// 持ち主のリンクの全体を置き換える。
    func saveLinks(_ links: [ExternalLink], table: String, owner: String, ownerID: UUID) throws {
        try execute("DELETE FROM \(table) WHERE \(owner) = ?", [.id(ownerID)])
        for (order, link) in links.enumerated() {
            try execute(
                "INSERT INTO \(table) (\(owner), sort_order, id, url, title) VALUES (?, ?, ?, ?, ?)",
                [.id(ownerID), .integer(order), .id(link.id), .text(link.url.absoluteString), .text(link.title)]
            )
        }
    }

    /// 持ち主の id ごとにまとめる。まとまりの中の順は変えない。
    func grouped<Value>(_ pairs: [(UUID, Value)]) -> [UUID: [Value]] {
        Dictionary(grouping: pairs, by: \.0).mapValues { $0.map(\.1) }
    }
}
