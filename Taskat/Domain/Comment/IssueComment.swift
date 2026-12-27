//
//  IssueComment.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue に付けるコメント。作業の途中経過や、AI エージェントからの報告を書き残すために使う。
///
/// コメントは Issue の中に持たず、Issue の id で結び付けて別に持つ。
/// コメントは使ううちに増えていくため、カンバンを表示するたびに全部を読み込まずに済むようにするためである。
/// また、コメントの追加は Issue の内容の変更ではないため、Issue の更新日時を変えない。
nonisolated struct IssueComment: Identifiable, Equatable, Sendable {
    /// 本文の最大文字数。
    static let bodyLimit = 2000

    /// 内部の識別子。
    let id: UUID

    /// コメントを付けた Issue。
    let issueID: UUID

    /// 本文。プレーンテキスト。前後の空白と改行を取り除いた値を保持する。
    let body: String

    /// 作成日時。
    let createdAt: Date

    /// どこから書いたか。記録を始める前に書いたコメントは `nil`。
    let createdBy: Creator?

    /// - Throws: 本文が空なら `DomainError.emptyCommentBody`、長すぎれば `DomainError.commentBodyTooLong`。
    init(id: UUID = UUID(), issueID: UUID, body: String, createdAt: Date = .now, createdBy: Creator? = nil) throws {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw DomainError.emptyCommentBody
        }
        guard trimmed.count <= Self.bodyLimit else {
            throw DomainError.commentBodyTooLong(length: trimmed.count, limit: Self.bodyLimit)
        }
        self.id = id
        self.issueID = issueID
        self.body = trimmed
        self.createdAt = createdAt
        self.createdBy = createdBy
    }
}
