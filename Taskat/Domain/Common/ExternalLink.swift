//
//  ExternalLink.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue やプロジェクトに関係する URL（資料、プルリクエスト、外部のチケット、リポジトリなど）。複数持てる。
///
/// 1 つのリンクだけで判断できる規則（URL の形式、表示名の長さ）は、この型が守る。
/// 同じ Issue やプロジェクトの中での URL の重複の禁止は、リンクを持つ側（`Issue`、`Project`）が守る。
nonisolated struct ExternalLink: Identifiable, Equatable, Sendable {
    /// 表示名の最大文字数。
    static let titleLimit = 50

    /// 内部の識別子。
    let id: UUID

    /// リンク先。`http` か `https` の URL に限る。
    let url: URL

    /// 表示名。前後の空白を取り除いた値を保持する。空なら `nil` とし、画面には URL をそのまま表示する。
    let title: String?

    /// - Throws: URL が `http` か `https` の形式でなければ `DomainError.invalidLinkURL`。
    ///   表示名が長すぎれば `DomainError.linkTitleTooLong`。
    init(id: UUID = UUID(), url: String, title: String? = nil) throws {
        self.id = id
        self.url = try Self.validatedURL(url)
        self.title = try Self.validatedTitle(title)
    }

    /// 同じ URL のリンクが含まれていないか確かめる。リンクを持つ側（`Issue`、`Project`）が使う。
    ///
    /// - Throws: 同じ URL のリンクがあれば `DomainError.duplicateLink`。
    static func checkNoDuplicates(_ links: [ExternalLink]) throws {
        var seen: Set<URL> = []
        for link in links {
            guard seen.insert(link.url).inserted else {
                throw DomainError.duplicateLink(link.url)
            }
        }
    }

    /// URL の形式を確かめる。`http` か `https` で、ホスト名を持つ URL に限る。取り込み元の URL にも使う。
    ///
    /// - Throws: 形式が正しくなければ `DomainError.invalidLinkURL`。
    static func validatedURL(_ text: String) throws -> URL {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host(), !host.isEmpty else {
            throw DomainError.invalidLinkURL(trimmed)
        }
        return url
    }

    private static func validatedTitle(_ title: String?) throws -> String? {
        // 表示名は省略できる。空なら持たない。
        let validated = try title?.validatedText(limit: titleLimit, ifEmpty: nil, ifTooLong: DomainError.linkTitleTooLong)
        return validated?.isEmpty == false ? validated : nil
    }
}
