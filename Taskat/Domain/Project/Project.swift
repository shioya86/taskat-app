//
//  Project.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue をまとめる単位。仕事、私用、趣味のように分けるために使う。
///
/// 説明とリンクで、プロジェクトの目的や関係する資料を書き残せる。
/// AI エージェントが「この Issue をどのプロジェクトに入れるか」を判断する手がかりにもなる。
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

    /// 説明。プレーンテキストで、空でもよい。
    private(set) var body: String

    /// 関連リンク。並び順は利用者が決めた順。同じ URL は 1 回だけ持てる。
    private(set) var links: [ExternalLink]

    /// 表示に使う色。
    var color: PaletteColor

    /// 表示に使うアイコン。
    var icon: ProjectIcon

    /// アーカイブした日時。`nil` ならアーカイブしていない。
    ///
    /// アーカイブしたプロジェクトは、サイドバーの一覧と「すべて」の表示から隠し、Issue を追加できなくする。
    /// 削除と違い、Issue もコメントも残り、元に戻せる。
    private(set) var archivedAt: Date?

    /// アーカイブしているか。
    var isArchived: Bool {
        archivedAt != nil
    }

    /// 作成日時。
    let createdAt: Date

    /// - Throws: 名前が空（前後の空白を除いて 0 文字）なら `DomainError.emptyProjectName`。
    ///   同じ URL のリンクが含まれていれば `DomainError.duplicateLink`。
    init(
        id: UUID = UUID(),
        key: ProjectKey,
        name: String,
        body: String = "",
        links: [ExternalLink] = [],
        color: PaletteColor = .blue,
        icon: ProjectIcon = .folder,
        archivedAt: Date? = nil,
        createdAt: Date = .now
    ) throws {
        try ExternalLink.checkNoDuplicates(links)
        self.id = id
        self.key = key
        self.name = try Self.validatedName(name)
        self.body = body
        self.links = links
        self.color = color
        self.icon = icon
        self.archivedAt = archivedAt
        self.createdAt = createdAt
    }

    /// 名前を変更する。
    ///
    /// - Throws: 新しい名前が空（前後の空白を除いて 0 文字）なら `DomainError.emptyProjectName`。
    mutating func rename(to newName: String) throws {
        name = try Self.validatedName(newName)
    }

    /// アーカイブする。すでにアーカイブしていれば何もしない。
    mutating func archive(at date: Date = .now) {
        guard archivedAt == nil else {
            return
        }
        archivedAt = date
    }

    /// アーカイブを解除する。
    mutating func unarchive() {
        archivedAt = nil
    }

    /// 説明を変更する。
    mutating func updateBody(_ newBody: String) {
        body = newBody
    }

    /// リンクを、渡した一覧で置き換える。
    ///
    /// - Throws: 同じ URL のリンクが含まれていれば `DomainError.duplicateLink`。
    mutating func replaceLinks(with newLinks: [ExternalLink]) throws {
        try ExternalLink.checkNoDuplicates(newLinks)
        links = newLinks
    }

    private static func validatedName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw DomainError.emptyProjectName
        }
        return trimmed
    }
}
