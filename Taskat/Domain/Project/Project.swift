//
//  Project.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue をまとめる単位。仕事、私用、趣味のように分けるために使う。
///
/// 1 つのプロジェクトだけで判断できる規則（名前は空にできない）は、この型が守る。
/// ほかのプロジェクトとの比較が必要な規則（キーの重複の禁止）は、ユースケースが守る。
nonisolated struct Project: Identifiable, Equatable, Sendable {
    /// 内部の識別子。
    let id: UUID

    /// 課題キーの接頭辞。作成後は変更できない。
    let key: ProjectKey

    /// 表示名。前後の空白を取り除いた値を保持する。
    private(set) var name: String

    /// 作成日時。
    let createdAt: Date

    /// - Throws: 名前が空（前後の空白を除いて 0 文字）なら `DomainError.emptyProjectName`。
    init(id: UUID = UUID(), key: ProjectKey, name: String, createdAt: Date = .now) throws {
        self.id = id
        self.key = key
        self.name = try Self.validatedName(name)
        self.createdAt = createdAt
    }

    /// 名前を変更する。
    ///
    /// - Throws: 新しい名前が空（前後の空白を除いて 0 文字）なら `DomainError.emptyProjectName`。
    mutating func rename(to newName: String) throws {
        name = try Self.validatedName(newName)
    }

    private static func validatedName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw DomainError.emptyProjectName
        }
        return trimmed
    }
}
