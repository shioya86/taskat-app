//
//  Report.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// レポートの Issue を、何ごとにまとめるか。
nonisolated enum ReportGrouping: String, CaseIterable, Sendable {
    case project
    case label
}

/// 期間内に完了した Issue を、プロジェクトかラベルごとにまとめたもの。期末や週ごとの報告の材料にする。
nonisolated struct Report: Sendable {
    /// 期間の最初の日（その日の始まりの時刻）。
    let firstDay: Date

    /// 期間の最後の日（その日の始まりの時刻）。この日も期間に含める。
    let lastDay: Date

    /// 「修正しない」で終えた Issue を含めているか。
    let includesWontDo: Bool

    /// 何ごとにまとめたか。
    let grouping: ReportGrouping

    /// まとまり。Issue のないまとまりは含めない。
    ///
    /// プロジェクトごとなら、プロジェクトの並び順に並べる。
    /// ラベルごとなら、渡されたラベルの順に並べ、ラベルのない Issue のまとまりを最後に置く。
    /// 複数のラベルが付いた Issue は、それぞれのまとまりに入れる。
    let groups: [ReportGroup]

    /// 含めた Issue の数。複数のまとまりに入った Issue も 1 件と数える。
    let issueCount: Int

    /// 期間内に完了した Issue をまとめる。
    ///
    /// 完了日時が期間の最初の日の始まりから、最後の日の終わりまでにある Issue を集める。
    /// `includeWontDo` が `false` なら、「修正しない」で終えた Issue を外す。
    ///
    /// - Throws: 期間の指定が規則に違反しているときは `DomainError`。
    init(
        period: ReportPeriod,
        grouping: ReportGrouping = .project,
        issues: [Issue],
        projects: [Project],
        labels: [IssueLabel],
        includeWontDo: Bool = true,
        now: Date = .now
    ) throws {
        let (firstDay, lastDay) = try period.days(now: now)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: lastDay)!

        let completed = issues
            .filter { issue in
                guard let completedAt = issue.completedAt, completedAt >= firstDay, completedAt < end else {
                    return false
                }
                return includeWontDo || issue.resolution != .wontDo
            }
            .sorted { ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast) }

        let groups = switch grouping {
        case .project:
            projects.map { project in
                ReportGroup(heading: .project(project), issues: completed.filter { $0.projectID == project.id })
            }
        case .label:
            labels.map { label in
                ReportGroup(heading: .label(label), issues: completed.filter { $0.labelIDs.contains(label.id) })
            } + [ReportGroup(heading: .unlabeled, issues: completed.filter(\.labelIDs.isEmpty))]
        }
        self.firstDay = firstDay
        self.lastDay = lastDay
        self.includesWontDo = includeWontDo
        self.grouping = grouping
        self.groups = groups.filter { !$0.issues.isEmpty }
        self.issueCount = completed.count
    }
}

/// レポートの中の、1 つのまとまり。
nonisolated struct ReportGroup: Sendable {
    enum Heading: Sendable {
        case project(Project)
        case label(IssueLabel)
        /// ラベルのない Issue のまとまり。
        case unlabeled
    }

    let heading: Heading

    /// 完了した Issue。完了した順に並べる。
    let issues: [Issue]
}
