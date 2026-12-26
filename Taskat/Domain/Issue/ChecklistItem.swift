//
//  ChecklistItem.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue の中のチェックリストの 1 項目。完了したかどうかの印を持つ。
///
/// サブタスクと違い、ステータスや期限は持たない。Issue の中の小さな手順を並べるために使う。
nonisolated struct ChecklistItem: Identifiable, Equatable, Sendable {
    /// 項目の文の最大文字数。
    static let textLimit = 100

    /// 内部の識別子。
    let id: UUID

    /// 項目の文。前後の空白を取り除いた値を保持する。
    let text: String

    /// 完了したかどうか。
    var isDone: Bool

    /// - Throws: 文が空なら `DomainError.emptyChecklistItem`、長すぎれば `DomainError.checklistItemTooLong`。
    init(id: UUID = UUID(), text: String, isDone: Bool = false) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw DomainError.emptyChecklistItem
        }
        guard trimmed.count <= Self.textLimit else {
            throw DomainError.checklistItemTooLong(length: trimmed.count, limit: Self.textLimit)
        }
        self.id = id
        self.text = trimmed
        self.isDone = isDone
    }
}
