//
//  Initiative.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 取り組み。Issue がどの成果につながるかを表す入れ物で、プロジェクトの中に作る。
///
/// Issue は、同じプロジェクトの取り組みに 1 つだけ属せる（属さなくてもよい）。
/// 取り組みは、期間ごとの報告で Issue をまとめるために使い、ステータスや期日は持たない。
///
/// 1 つの取り組みだけで判断できる規則（名前は空にできない、長さの上限）は、この型が守る。
/// ほかの取り組みとの比較が必要な規則（同じプロジェクトの中での名前の重複の禁止）は、ユースケースが守る。
nonisolated struct Initiative: Identifiable, Equatable, Sendable {
    /// 名前の最大文字数。カードの上にも出すため、Issue のタイトルと同じ長さまでにする。
    static let nameLimit = 50

    /// 内部の識別子。名前を変えても変わらない。
    let id: UUID

    /// 属するプロジェクトの id。あとから変えられない。
    let projectID: UUID

    /// 表示名。前後の空白を取り除いた値を保持する。
    private(set) var name: String

    /// 説明。空でもよい。
    var body: String

    let createdAt: Date

    /// - Throws: 名前が空なら `DomainError.emptyInitiativeName`、長すぎれば `DomainError.initiativeNameTooLong`。
    init(id: UUID = UUID(), projectID: UUID, name: String, body: String = "", createdAt: Date = .now) throws {
        self.id = id
        self.projectID = projectID
        self.name = try Self.validatedName(name)
        self.body = body
        self.createdAt = createdAt
    }

    /// 名前を変更する。
    ///
    /// - Throws: 名前が空なら `DomainError.emptyInitiativeName`、長すぎれば `DomainError.initiativeNameTooLong`。
    mutating func rename(to newName: String) throws {
        name = try Self.validatedName(newName)
    }

    private static func validatedName(_ name: String) throws -> String {
        try name.validatedText(limit: nameLimit, ifEmpty: .emptyInitiativeName, ifTooLong: DomainError.initiativeNameTooLong)
    }
}
