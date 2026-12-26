//
//  Status.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// カンバンの列にあたるステータス。
///
/// 1 つのステータスだけで判断できる規則（名前は空にできず、20 文字以内）は、この型が守る。
/// ほかのステータスとの比較が必要な規則（名前の重複の禁止、最低 1 つ残すこと、並び順）は、ユースケースが守る。
nonisolated struct Status: Identifiable, Equatable, Sendable {
    /// 名前の最大の文字数。列の見出しに収まる短い語にするため。
    static let nameLimit = 20

    /// 内部の識別子。名前を変えても変わらない。
    let id: UUID

    /// 表示名。前後の空白を取り除いた値を保持する。
    private(set) var name: String

    /// 未着手、進行中、完了のどれにあたるか。
    var category: StatusCategory

    /// - Throws: 名前が空（前後の空白を除いて 0 文字）なら `DomainError.emptyStatusName`、
    ///   長すぎれば `DomainError.statusNameTooLong`。
    init(id: UUID = UUID(), name: String, category: StatusCategory) throws {
        self.id = id
        self.name = try Self.validatedName(name)
        self.category = category
    }

    /// 名前を変更する。
    ///
    /// - Throws: 新しい名前が空（前後の空白を除いて 0 文字）なら `DomainError.emptyStatusName`、
    ///   長すぎれば `DomainError.statusNameTooLong`。
    mutating func rename(to newName: String) throws {
        name = try Self.validatedName(newName)
    }

    private static func validatedName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw DomainError.emptyStatusName
        }
        guard trimmed.count <= nameLimit else {
            throw DomainError.statusNameTooLong(length: trimmed.count, limit: nameLimit)
        }
        return trimmed
    }
}
