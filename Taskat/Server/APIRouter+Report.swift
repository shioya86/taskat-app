//
//  APIRouter+Report.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// レポートの API。
extension APIRouter {
    func getReport(_ request: HTTPRequest) async throws -> HTTPResponse {
        let period = try reportPeriod(request)
        // 指定がなければ「修正しない」も含める。
        let includeWontDo = request.query["include_wont_do"] == nil ? true : try boolQuery(request, "include_wont_do")
        let groupBy = request.query["group_by"] ?? ReportGrouping.project.rawValue
        guard let grouping = ReportGrouping(rawValue: groupBy) else {
            throw RequestError("group_by には project か label を指定してください。")
        }
        let report = try await useCases.reports.report(for: period, grouping: grouping, includeWontDo: includeWontDo)
        let projects = Dictionary(uniqueKeysWithValues: try await useCases.projects.list().map { ($0.id, $0) })
        return .json(200, ReportDTO(report, projects: projects))
    }

    /// クエリから期間を読み取る。四半期と半期は、年度や番号を省くと今日が属するものにする。
    private func reportPeriod(_ request: HTTPRequest) throws -> ReportPeriod {
        let now = Date.now
        switch request.query["period"] ?? "this_week" {
        case "this_week": return .thisWeek
        case "last_week": return .lastWeek
        case "this_month": return .thisMonth
        case "last_month": return .lastMonth
        case "quarter":
            return .quarter(
                fiscalYear: try intQuery(request, "fiscal_year") ?? ReportPeriod.fiscalYear(of: now),
                quarter: try intQuery(request, "quarter") ?? ReportPeriod.fiscalQuarter(of: now)
            )
        case "half":
            return .half(
                fiscalYear: try intQuery(request, "fiscal_year") ?? ReportPeriod.fiscalYear(of: now),
                half: try intQuery(request, "half") ?? ReportPeriod.fiscalHalf(of: now)
            )
        case "custom":
            guard let from = request.query["from"], let to = request.query["to"] else {
                throw RequestError("period が custom のときは、from と to に日付（例：2026-12-01）を指定してください。")
            }
            return .custom(from: try RequestBody.parseDate(from, key: "from"), to: try RequestBody.parseDate(to, key: "to"))
        default:
            throw RequestError("period には this_week、last_week、this_month、last_month、quarter、half、custom のどれかを指定してください。")
        }
    }

    private func intQuery(_ request: HTTPRequest, _ name: String) throws -> Int? {
        guard let text = request.query[name] else {
            return nil
        }
        guard let value = Int(text) else {
            throw RequestError("\(name) には整数を指定してください。")
        }
        return value
    }
}

nonisolated struct ReportDTO: Encodable, Sendable {
    /// 期間の最初の日と最後の日（YYYY-MM-DD）。どちらの日も含める。
    let from: String
    let to: String
    let includeWontDo: Bool
    /// 何ごとにまとめたか（project か label）。
    let groupBy: String
    /// 含めた Issue の数。複数のまとまりに入った Issue も 1 件と数える。
    let issueCount: Int
    let groups: [ReportGroupDTO]

    init(_ report: Report, projects: [Project.ID: Project]) {
        from = IssueContext.formatDate(report.firstDay)
        to = IssueContext.formatDate(report.lastDay)
        includeWontDo = report.includesWontDo
        groupBy = report.grouping.rawValue
        issueCount = report.issueCount
        groups = report.groups.map { ReportGroupDTO($0, projects: projects) }
    }
}

nonisolated struct ReportGroupDTO: Encodable, Sendable {
    /// プロジェクトごとのまとまりなら、そのプロジェクト。ラベルごとなら null。
    let project: ProjectRefDTO?
    /// ラベルごとのまとまりなら、そのラベル。プロジェクトごとのときと、ラベルのない Issue のまとまりでは null。
    let label: ReportLabelDTO?
    let issues: [ReportIssueDTO]

    init(_ group: ReportGroup, projects: [Project.ID: Project]) {
        switch group.heading {
        case .project(let heading):
            project = ProjectRefDTO(key: heading.key.rawValue, name: heading.name)
            label = nil
        case .label(let heading):
            project = nil
            label = ReportLabelDTO(id: heading.id, name: heading.name, project: heading.projectID.flatMap { projects[$0]?.key.rawValue })
        case .unlabeled:
            project = nil
            label = nil
        }
        issues = group.issues.map { ReportIssueDTO($0, project: projects[$0.projectID]) }
    }

    // 値がないときも項目を省かず、null を書き出す。
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(project, forKey: .project)
        try container.encode(label, forKey: .label)
        try container.encode(issues, forKey: .issues)
    }

    private enum CodingKeys: String, CodingKey {
        case project, label, issues
    }
}

nonisolated struct ReportLabelDTO: Encodable, Sendable {
    let id: UUID
    let name: String
    /// 属するプロジェクトのキー。すべてのプロジェクトで使うラベルなら null。
    let project: String?

    // 共通のラベルでも項目を省かず、null を書き出す。
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(project, forKey: .project)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, project
    }
}

nonisolated struct ReportIssueDTO: Encodable, Sendable {
    let key: String
    let title: String
    let project: ProjectRefDTO?
    let completedAt: Date?
    /// 完了理由（done か wont_do）。
    let resolution: String

    init(_ issue: Issue, project: Project?) {
        key = issue.key.description
        title = issue.title
        self.project = project.map { ProjectRefDTO(key: $0.key.rawValue, name: $0.name) }
        completedAt = issue.completedAt
        // 完了理由を記録する前に完了した Issue は、「完了」として扱う。
        resolution = (issue.resolution ?? .done).rawValue
    }
}
