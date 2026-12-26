//
//  Issue.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// カンバン上の 1 枚のカードにあたる作業の単位。
///
/// 1 つの Issue だけで判断できる規則（タイトルは空にできず、50 文字以内）は、この型が守る。
/// ほかとの比較が必要な規則（番号の採番、移動先のステータスが存在するか）は、リポジトリとユースケースが守る。
nonisolated struct Issue: Identifiable, Equatable, Sendable {
    /// タイトルの最大文字数。Git のコミットメッセージの 1 行目を 50 文字以内に収める慣習にならう。
    static let titleLimit = 50

    /// 内部の識別子。
    let id: UUID

    /// 所属するプロジェクト。
    let projectID: UUID

    /// 課題キー。番号はリポジトリが保存時に振る。
    let key: IssueKey

    /// タイトル。前後の空白を取り除いた値を保持する。
    private(set) var title: String

    /// 説明。プレーンテキストで、空でもよい。
    private(set) var body: String

    /// 現在のステータス。
    private(set) var statusID: UUID

    /// 作成日時。
    let createdAt: Date

    /// 最終更新日時。タイトル、説明、ステータスを変更すると更新される。
    private(set) var updatedAt: Date

    /// - Throws: タイトルが空なら `DomainError.emptyIssueTitle`。
    ///   50 文字を超えていれば `DomainError.issueTitleTooLong`。
    init(
        id: UUID = UUID(),
        projectID: UUID,
        key: IssueKey,
        title: String,
        body: String = "",
        statusID: UUID,
        createdAt: Date = .now,
        updatedAt: Date? = nil
    ) throws {
        self.id = id
        self.projectID = projectID
        self.key = key
        self.title = try Self.validatedTitle(title)
        self.body = body
        self.statusID = statusID
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }

    /// タイトルを変更する。
    ///
    /// - Throws: タイトルが空なら `DomainError.emptyIssueTitle`。
    ///   50 文字を超えていれば `DomainError.issueTitleTooLong`。
    mutating func retitle(to newTitle: String) throws {
        title = try Self.validatedTitle(newTitle)
        updatedAt = .now
    }

    /// 説明を変更する。
    mutating func updateBody(_ newBody: String) {
        body = newBody
        updatedAt = .now
    }

    /// ステータスを変更する。移動先のステータスが存在するかは、呼び出す側が確認する。
    mutating func changeStatus(to newStatusID: UUID) {
        statusID = newStatusID
        updatedAt = .now
    }

    private static func validatedTitle(_ title: String) throws -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw DomainError.emptyIssueTitle
        }
        guard trimmed.count <= titleLimit else {
            throw DomainError.issueTitleTooLong(length: trimmed.count, limit: titleLimit)
        }
        return trimmed
    }
}
