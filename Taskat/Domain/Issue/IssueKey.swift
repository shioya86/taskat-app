//
//  IssueKey.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 課題キー（例：`PROJ-12`）。人間と AI エージェントが Issue を指す主な手段である。
///
/// プロジェクトのキーと、プロジェクト内の 1 から始まる番号からなる。
nonisolated struct IssueKey: Hashable, Sendable, CustomStringConvertible {
    /// プロジェクトのキー。
    let projectKey: ProjectKey

    /// プロジェクト内の番号。1 以上。
    let number: Int

    /// - Throws: 番号が 1 未満なら `DomainError.invalidIssueNumber`。
    init(projectKey: ProjectKey, number: Int) throws {
        guard number >= 1 else {
            throw DomainError.invalidIssueNumber(number)
        }
        self.projectKey = projectKey
        self.number = number
    }

    /// `PROJ-12` のような文字列から課題キーを読み取る。
    ///
    /// 番号の先頭に 0 を付けた形（`PROJ-012`）や、小文字を含む形（`proj-12`）は受け付けない。
    ///
    /// - Throws: 形式が正しくなければ `DomainError.invalidIssueKey`。
    init(parsing text: String) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let match = trimmed.wholeMatch(of: /([A-Z][A-Z0-9]{1,9})-([1-9][0-9]{0,8})/),
              let number = Int(match.2)
        else {
            throw DomainError.invalidIssueKey(text)
        }
        try self.init(projectKey: ProjectKey(String(match.1)), number: number)
    }

    var description: String {
        "\(projectKey)-\(number)"
    }
}
