//
//  IssueLabel.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue の分類に使うラベル。1 つの Issue に複数付けられる。
///
/// ラベルの一覧はアプリ全体で 1 組だけ持ち、すべてのプロジェクトで共有する。
/// SwiftUI の `Label` と名前が衝突するため、型名は `IssueLabel` とする。
///
/// 1 つのラベルだけで判断できる規則（名前は空にできない、長さの上限）は、この型が守る。
/// ほかのラベルとの比較が必要な規則（名前の重複の禁止）は、ユースケースが守る。
nonisolated struct IssueLabel: Identifiable, Equatable, Sendable {
    /// 名前の最大文字数。ラベルはカードの上に小さな札として並べるため、短い語にする。
    static let nameLimit = 20

    /// 内部の識別子。名前を変えても変わらない。
    let id: UUID

    /// 表示名。前後の空白を取り除いた値を保持する。
    private(set) var name: String

    /// 表示に使う色。
    var color: PaletteColor

    /// - Throws: 名前が空なら `DomainError.emptyLabelName`、長すぎれば `DomainError.labelNameTooLong`。
    init(id: UUID = UUID(), name: String, color: PaletteColor = .gray) throws {
        self.id = id
        self.name = try Self.validatedName(name)
        self.color = color
    }

    /// 名前を変更する。
    ///
    /// - Throws: 名前が空なら `DomainError.emptyLabelName`、長すぎれば `DomainError.labelNameTooLong`。
    mutating func rename(to newName: String) throws {
        name = try Self.validatedName(newName)
    }

    private static func validatedName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw DomainError.emptyLabelName
        }
        guard trimmed.count <= nameLimit else {
            throw DomainError.labelNameTooLong(length: trimmed.count, limit: nameLimit)
        }
        return trimmed
    }
}
