//
//  APIRouter.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 要求のメソッドとパスから、呼ぶユースケースを決める。
///
/// URL とクエリを読み取ってユースケースを呼び、結果を JSON に変えるだけにする。業務の規則はユースケースに任せる。
/// API を足したり変えたりしたときは、openapi.yaml も同じ PR で更新する。
nonisolated struct APIRouter: Sendable {
    let useCases: UseCases
    let onDataChange: @Sendable () -> Void

    func route(_ request: HTTPRequest) async -> HTTPResponse {
        let segments = request.path.split(separator: "/").map(String.init)
        guard segments.first == "api" else {
            return notFound(request)
        }
        let rest = Array(segments.dropFirst())
        do {
            switch (request.method, rest.count) {
            case ("GET", 0):
                return index()
            case ("GET", 1) where rest[0] == "health":
                return .json(200, ["status": "ok"])
            case ("GET", 1) where rest[0] == "openapi.yaml":
                return openAPIDocument()
            case ("GET", 1) where rest[0] == "projects":
                return try await listProjects(request)
            case ("GET", 2) where rest[0] == "projects":
                return try await getProject(key: rest[1])
            case ("GET", 1) where rest[0] == "statuses":
                return .json(200, ListDTO(try await useCases.statuses.load().statuses.map(StatusDTO.init)))
            case ("GET", 1) where rest[0] == "labels":
                return .json(200, ListDTO(try await useCases.labels.list().map(LabelDTO.init)))
            case ("GET", 1) where rest[0] == "issues":
                return try await listIssues(request)
            case ("GET", 2) where rest[0] == "issues":
                return try await getIssue(key: rest[1])
            case ("GET", 3) where rest[0] == "issues" && rest[2] == "comments":
                return try await listComments(issueKey: rest[1])
            default:
                return notFound(request)
            }
        } catch let error as QueryError {
            return .error(400, code: "invalid_query", message: error.message)
        } catch {
            return APIError.response(for: error)
        }
    }

    // MARK: - 入口

    /// API の入口。定義ファイルの場所と、使える API の一覧を返す。定義ファイルを知らない AI でもたどり着けるようにするため。
    private func index() -> HTTPResponse {
        struct Index: Encodable {
            let name: String
            let description: String
            let openapi: String
            let endpoints: [String]
        }
        return .json(200, Index(
            name: "Taskat API",
            description: "Taskat（ローカルのカンバン形式のタスク管理）のデータを読み書きする API。詳しい使い方は openapi の定義を読むこと。",
            openapi: "\(APIServer.baseURL)/api/openapi.yaml",
            endpoints: [
                "GET /api/health",
                "GET /api/openapi.yaml",
                "GET /api/projects",
                "GET /api/projects/{key}",
                "GET /api/statuses",
                "GET /api/labels",
                "GET /api/issues",
                "GET /api/issues/{key}",
                "GET /api/issues/{key}/comments",
            ]
        ))
    }

    /// OpenAPI の定義ファイルを返す。アプリに同梱したファイルを読む。
    ///
    /// 別に立ち上げた Swagger UI から読めるよう、ほかのアドレスのページからの読み込みを許す（CORS）。
    /// 定義ファイルには API の説明しか入っておらず、データは含まれないため、読まれても困らない。
    private func openAPIDocument() -> HTTPResponse {
        guard let url = Bundle.main.url(forResource: "openapi", withExtension: "yaml"),
              let data = try? Data(contentsOf: url) else {
            return .error(500, code: "internal_error", message: "OpenAPI の定義ファイルを読み込めませんでした。")
        }
        return HTTPResponse(status: 200, headers: [
            "Content-Type": "application/yaml; charset=utf-8",
            "Access-Control-Allow-Origin": "*",
        ], body: data)
    }

    // MARK: - プロジェクト

    private func listProjects(_ request: HTTPRequest) async throws -> HTTPResponse {
        let includeArchived = try boolQuery(request, "include_archived")
        let projects = try await useCases.projects.list().filter { includeArchived || !$0.isArchived }
        let counts = issueCounts(try await useCases.issues.list())
        return .json(200, ListDTO(projects.map { ProjectDTO($0, issueCount: counts[$0.id] ?? 0) }))
    }

    private func getProject(key: String) async throws -> HTTPResponse {
        let project = try await useCases.projects.find(key: key)
        let counts = issueCounts(try await useCases.issues.list())
        return .json(200, ProjectDTO(project, issueCount: counts[project.id] ?? 0))
    }

    private func issueCounts(_ issues: [Issue]) -> [Project.ID: Int] {
        Dictionary(issues.map { ($0.projectID, 1) }, uniquingKeysWith: +)
    }

    // MARK: - Issue

    private func listIssues(_ request: HTTPRequest) async throws -> HTTPResponse {
        var query = IssueQuery()
        query.projectKey = request.query["project"]
        query.statusName = request.query["status"]
        query.labelName = request.query["label"]
        if let category = request.query["category"] {
            guard let value = StatusCategory(rawValue: category) else {
                throw QueryError(message: "category には todo、inProgress、done のどれかを指定してください。")
            }
            query.category = value
        }
        query.includeArchived = try boolQuery(request, "include_archived")

        let issues = try await useCases.issues.list(matching: query)
        let context = try await issueContext()
        return .json(200, ListDTO(issues.map(context.dto(for:))))
    }

    private func getIssue(key: String) async throws -> HTTPResponse {
        let issue = try await useCases.issues.find(key: key)
        return .json(200, try await issueContext().dto(for: issue))
    }

    private func listComments(issueKey: String) async throws -> HTTPResponse {
        let issue = try await useCases.issues.find(key: issueKey)
        return .json(200, ListDTO(try await useCases.comments.list(of: issue.id).map(CommentDTO.init)))
    }

    private func issueContext() async throws -> IssueContext {
        let comments = try await useCases.comments.list()
        return IssueContext(
            projects: Dictionary(uniqueKeysWithValues: try await useCases.projects.list().map { ($0.id, $0) }),
            statusList: try await useCases.statuses.load(),
            labels: Dictionary(uniqueKeysWithValues: try await useCases.labels.list().map { ($0.id, $0) }),
            commentCounts: Dictionary(comments.map { ($0.issueID, 1) }, uniquingKeysWith: +)
        )
    }

    // MARK: - 補助

    /// クエリの書き方の誤り。
    private struct QueryError: Error {
        let message: String
    }

    private func boolQuery(_ request: HTTPRequest, _ name: String) throws -> Bool {
        switch request.query[name]?.lowercased() {
        case nil, "false", "0":
            return false
        case "true", "1", "":
            return true
        default:
            throw QueryError(message: "\(name) には true か false を指定してください。")
        }
    }

    private func notFound(_ request: HTTPRequest) -> HTTPResponse {
        .error(404, code: "not_found", message: "\(request.method) \(request.path) という API はありません。使える API は GET /api で確認できます。")
    }
}
