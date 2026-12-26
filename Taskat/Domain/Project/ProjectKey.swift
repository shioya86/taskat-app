//
//  ProjectKey.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// プロジェクトのキー（例：`PROJ`）。課題キー（例：`PROJ-12`）の接頭辞になる。
///
/// 英大文字で始まり、英大文字と数字だけからなる 2 文字以上 10 文字以下の文字列である。
/// 小文字を含むキーは、大文字に変換せずに拒否する。
nonisolated struct ProjectKey: Hashable, Sendable, CustomStringConvertible {
    /// キーの文字列。
    let rawValue: String

    /// - Throws: 形式が正しくなければ `DomainError.invalidProjectKey`。
    init(_ rawValue: String) throws {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.wholeMatch(of: /[A-Z][A-Z0-9]{1,9}/) != nil else {
            throw DomainError.invalidProjectKey(rawValue)
        }
        self.rawValue = trimmed
    }

    var description: String {
        rawValue
    }
}
