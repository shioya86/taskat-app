//
//  Initiative.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 取り組み。Issue がどの成果につながるかを表す入れ物。
///
/// 取り組みの一覧はアプリ全体で 1 組だけ持ち、プロジェクトには属さない。Issue は、どのプロジェクトのものでも、取り組みに 1 つだけ属せる（属さなくてもよい）。
/// 取り組みは、期間ごとの報告で Issue をまとめるために使う。ステータスは持たず、目安として目標の日付を持てる。
/// 終わった取り組みはアーカイブして、選択肢から隠せる。アーカイブした取り組みには、新しく Issue を入れられない。
///
/// 1 つの取り組みだけで判断できる規則（名前は空にできない、長さの上限）は、この型が守る。
/// ほかの取り組みとの比較が必要な規則（名前の重複の禁止）は、ユースケースが守る。
nonisolated struct Initiative: Identifiable, Equatable, Sendable {
    /// 名前の最大文字数。カードの上にも出すため、Issue のタイトルと同じ長さまでにする。
    static let nameLimit = 50

    /// 内部の識別子。名前を変えても変わらない。
    let id: UUID

    /// 表示名。前後の空白を取り除いた値を保持する。
    private(set) var name: String

    /// 説明。空でもよい。
    var body: String

    /// 目標の日付。利用者の Mac の暦で、その日の始まりの時刻にそろえて持つ。決めていなければ `nil`。
    private(set) var targetDate: Date?

    /// アーカイブした日時。アーカイブしていなければ `nil`。
    private(set) var archivedAt: Date?

    /// アーカイブしているか。
    var isArchived: Bool {
        archivedAt != nil
    }

    let createdAt: Date

    /// - Throws: 名前が空なら `DomainError.emptyInitiativeName`、長すぎれば `DomainError.initiativeNameTooLong`。
    init(
        id: UUID = UUID(),
        name: String,
        body: String = "",
        targetDate: Date? = nil,
        archivedAt: Date? = nil,
        createdAt: Date = .now
    ) throws {
        self.id = id
        self.name = try Self.validatedName(name)
        self.body = body
        self.targetDate = targetDate.map(Self.startOfDay)
        self.archivedAt = archivedAt
        self.createdAt = createdAt
    }

    /// アーカイブする。すでにアーカイブしていれば、日時を変えない。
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

    /// 目標の日付を変える。`nil` を渡すと外す。時刻は捨て、その日の始まりにそろえる。
    mutating func changeTargetDate(_ newTargetDate: Date?) {
        targetDate = newTargetDate.map(Self.startOfDay)
    }

    /// 取り組みを並べるときの順。目標の日付の近い順に並べ、日付のないものは最後に作った順で並べる。
    static func isOrderedBefore(_ lhs: Initiative, _ rhs: Initiative) -> Bool {
        switch (lhs.targetDate, rhs.targetDate) {
        case let (l?, r?) where l != r: l < r
        case (_?, nil): true
        case (nil, _?): false
        default: lhs.createdAt < rhs.createdAt
        }
    }

    /// 属する Issue の進み具合を数える。`issues` には、どの取り組みの Issue を渡してもよい（この取り組みの Issue だけを数える）。
    func progress(of issues: [Issue]) -> InitiativeProgress {
        let own = issues.filter { $0.initiativeID == id }
        return InitiativeProgress(issueCount: own.count, completedCount: own.count { $0.completedAt != nil })
    }

    /// 目標の日付を過ぎていて、終わっていない Issue が残っているか。
    func isOverdue(progress: InitiativeProgress, now: Date = .now) -> Bool {
        guard let targetDate, progress.completedCount < progress.issueCount else {
            return false
        }
        return targetDate < Self.startOfDay(now)
    }

    private static func startOfDay(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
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
