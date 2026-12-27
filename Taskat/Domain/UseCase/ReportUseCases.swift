//
//  ReportUseCases.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// レポートを作る操作。
nonisolated struct ReportUseCases: Sendable {
    let issues: any IssueRepository
    let initiatives: any InitiativeRepository

    /// 期間内に完了した Issue を、取り組みごとにまとめる。
    ///
    /// 完了日時が期間の最初の日の始まりから、最後の日の終わりまでにある Issue を集める。アーカイブしたプロジェクトの Issue も含める。
    /// `includeWontDo` が `false` なら、「修正しない」で終えた Issue を外す。
    ///
    /// - Throws: 期間の指定が規則に違反しているときは `DomainError`。
    func report(for period: ReportPeriod, includeWontDo: Bool = true, now: Date = .now) async throws -> Report {
        try Report(
            period: period,
            issues: try await issues.fetchAll(),
            initiatives: try await initiatives.fetchAll(),
            includeWontDo: includeWontDo,
            now: now
        )
    }
}
