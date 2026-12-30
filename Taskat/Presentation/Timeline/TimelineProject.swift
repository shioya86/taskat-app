//
//  TimelineProject.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

/// タイムラインに並べる、1 つのプロジェクト。
struct TimelineProject: Identifiable {
    let project: Project

    /// 日付（開始日、期限、未完了のチェックリストの項目の期限）のある Issue。始まりの早い順に並べる。
    let entries: [TimelineIssue]

    /// 日付のない Issue。終わっていないものを先に、課題キーの番号の順に並べる。
    let undated: [TimelineIssue]

    var id: Project.ID {
        project.id
    }

    /// Issue が 1 つもないか。
    var isEmpty: Bool {
        entries.isEmpty && undated.isEmpty
    }

    init(project: Project, issues: [Issue], now: Date = .now) {
        self.project = project
        let entries = issues.map { TimelineIssue(issue: $0, now: now) }
        self.entries = entries.filter(\.isDated).sorted { lhs, rhs in
            lhs.firstDay != rhs.firstDay ? lhs.firstDay < rhs.firstDay : lhs.issue.key.number < rhs.issue.key.number
        }
        undated = entries.filter { !$0.isDated }.sorted { lhs, rhs in
            let isLhsDone = lhs.issue.completedAt != nil
            let isRhsDone = rhs.issue.completedAt != nil
            return isLhsDone != isRhsDone ? isRhsDone : lhs.issue.key.number < rhs.issue.key.number
        }
    }

    /// プロジェクトの帯。属する Issue の、いちばん早い始まりから、いちばん遅い終わりまで。帯のある Issue がなければ `nil`。
    var span: TimelineSpan? {
        let spans = entries.compactMap(\.span)
        guard let start = spans.map(\.start).min(), let last = spans.max(by: { $0.end < $1.end }) else {
            return nil
        }
        // 終わりが同じ日の帯の中に期限の決まったものがあれば、終わりは決まっているものとする。
        let isOpenEnded = spans.filter { $0.end == last.end }.allSatisfy(\.isOpenEnded)
        return TimelineSpan(start: start, end: last.end, isOpenEnded: isOpenEnded)
    }
}

/// タイムラインに並べる、1 つの Issue。
struct TimelineIssue {
    let issue: Issue

    /// 帯の期間。開始日も期限もなければ `nil`。
    ///
    /// 期限だけなら、期限の日の 1 マスにする。開始日だけなら、終わった Issue は完了日まで、
    /// 終わっていない Issue は今日までの、終わりの決まっていない帯にする。
    let span: TimelineSpan?

    /// 未完了のチェックリストの項目の期限。同じ日のものはまとめる。終わった Issue では空にする。
    let checklistDues: [(day: Date, texts: [String])]

    init(issue: Issue, now: Date = .now) {
        self.issue = issue
        if let dueDate = issue.dueDate {
            span = TimelineSpan(start: issue.startDate ?? dueDate, end: dueDate, isOpenEnded: false)
        } else if let startDate = issue.startDate {
            // 開始日がまだ来ていなければ、開始日の 1 マスにする。
            span = TimelineSpan(start: startDate, end: max(startDate, issue.completedAt ?? now), isOpenEnded: issue.completedAt == nil)
        } else {
            span = nil
        }
        let openItems = issue.completedAt == nil ? issue.checklist.filter { $0.isOpen && $0.dueDate != nil } : []
        checklistDues = Dictionary(grouping: openItems) { Calendar.current.startOfDay(for: $0.dueDate ?? now) }
            .map { (day: $0.key, texts: $0.value.map(\.text)) }
            .sorted { $0.day < $1.day }
    }

    /// 帯か点のどちらかがあるか。
    var isDated: Bool {
        span != nil || !checklistDues.isEmpty
    }

    /// 並べる順に使う、いちばん早い日。
    var firstDay: Date {
        [span?.start, checklistDues.first?.day].compactMap(\.self).min() ?? .distantFuture
    }
}
