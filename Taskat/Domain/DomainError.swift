//
//  DomainError.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

/// Domain の規則に違反したときに投げるエラー。
///
/// 呼び出し側（画面、REST、MCP）は、このエラーをそれぞれの表現に変換して利用者や AI エージェントに返す。
nonisolated enum DomainError: Error, Equatable, Sendable {
    /// ステータスの名前が空（前後の空白を除いて 0 文字）だった。
    case emptyStatusName
}
