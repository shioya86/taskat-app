//
//  IssueLabel.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue の分類に使うラベル。1 つの Issue に複数付けられる。
///
/// ラベルはプロジェクトの持ち物で、そのプロジェクトの Issue にだけ付けられる。
/// プロジェクトをまたいで使うものだけ、どのプロジェクトにも属さない「共通」のラベルにする。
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

    /// 説明。どんな Issue に付けるかを書く。AI エージェントがラベルを選ぶときの手がかりにもなる。空でもよい。
    var body: String

    /// 属するプロジェクト。`nil` なら、すべてのプロジェクトで使う共通のラベル。
    var projectID: UUID?

    /// 共通のラベルか。
    var isShared: Bool {
        projectID == nil
    }

    /// - Throws: 名前が空なら `DomainError.emptyLabelName`、長すぎれば `DomainError.labelNameTooLong`。
    init(id: UUID = UUID(), name: String, body: String = "", color: PaletteColor = .gray, projectID: UUID? = nil) throws {
        self.id = id
        self.name = try Self.validatedName(name)
        self.body = body
        self.color = color
        self.projectID = projectID
    }

    /// 指定されたプロジェクトの Issue に付けられるか。
    func isUsable(in projectID: UUID) -> Bool {
        isShared || self.projectID == projectID
    }

    /// 名前を変更する。
    ///
    /// - Throws: 名前が空なら `DomainError.emptyLabelName`、長すぎれば `DomainError.labelNameTooLong`。
    mutating func rename(to newName: String) throws {
        name = try Self.validatedName(newName)
    }

    private static func validatedName(_ name: String) throws -> String {
        try name.validatedText(limit: nameLimit, ifEmpty: .emptyLabelName, ifTooLong: DomainError.labelNameTooLong)
    }
}

nonisolated extension [IssueLabel] {
    /// Issue を別のプロジェクトへ移すときに、移動先で付けるラベル。
    ///
    /// 共通のラベルはそのまま引き継ぐ。移す前のプロジェクトのラベルは、移動先に同じ名前のラベルがあればそれに替え、なければ外す。
    func carriedOver(_ labelIDs: Set<IssueLabel.ID>, to projectID: UUID) -> Set<IssueLabel.ID> {
        let usable = filter { $0.isUsable(in: projectID) }
        return Set(filter { labelIDs.contains($0.id) }.compactMap { label in
            usable.first { $0.id == label.id || $0.name.isSameName(as: label.name) }?.id
        })
    }
}
