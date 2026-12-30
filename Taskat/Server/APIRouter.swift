//
//  APIRouter.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 要求のメソッドとパスから、呼ぶユースケースを決める。
///
/// URL、クエリ、本文を読み取ってユースケースを呼び、結果を JSON に変えるだけにする。業務の規則はユースケースに任せる。
/// API を足したり変えたりしたときは、`routes` と openapi.yaml を同じ PR で更新する。
nonisolated struct APIRouter: Sendable {
    let useCases: UseCases

    /// API でデータを変えたときに呼ぶ。画面のデータを読み込み直すために使う。
    let onDataChange: @Sendable () -> Void

    /// パスの中の値（`{key}` など）。
    typealias Parameters = [String: String]

    /// 1 つの API。`pattern` の `{名前}` の部分は、パスの中の値として `Parameters` に入る。
    struct Route: Sendable {
        let method: String
        let pattern: String
        let handler: @Sendable (APIRouter, HTTPRequest, Parameters) async throws -> HTTPResponse

        var segments: [String] {
            pattern.split(separator: "/").map(String.init)
        }
    }

    /// 公開する API の一覧。`GET /api` の案内にも使う。
    static let routes: [Route] = [
        Route(method: "GET", pattern: "/api") { router, _, _ in router.index() },
        Route(method: "GET", pattern: "/api/health") { _, _, _ in .json(200, ["status": "ok"]) },
        Route(method: "GET", pattern: "/api/openapi.yaml") { router, _, _ in router.openAPIDocument() },

        Route(method: "GET", pattern: "/api/projects") { router, request, _ in try await router.listProjects(request) },
        Route(method: "POST", pattern: "/api/projects") { router, request, _ in try await router.createProject(request) },
        Route(method: "PUT", pattern: "/api/projects/order") { router, request, _ in try await router.reorderProjects(request) },
        Route(method: "GET", pattern: "/api/projects/{key}") { router, _, parameters in try await router.getProject(parameters) },
        Route(method: "PATCH", pattern: "/api/projects/{key}") { router, request, parameters in try await router.updateProject(request, parameters) },
        Route(method: "DELETE", pattern: "/api/projects/{key}") { router, _, parameters in try await router.deleteProject(parameters) },
        Route(method: "POST", pattern: "/api/projects/{key}/archive") { router, _, parameters in try await router.archiveProject(parameters, archived: true) },
        Route(method: "POST", pattern: "/api/projects/{key}/unarchive") { router, _, parameters in try await router.archiveProject(parameters, archived: false) },

        Route(method: "GET", pattern: "/api/issues") { router, request, _ in try await router.listIssues(request) },
        Route(method: "POST", pattern: "/api/issues") { router, request, _ in try await router.createIssue(request) },
        Route(method: "POST", pattern: "/api/issues/import") { router, request, _ in try await router.importIssue(request) },
        Route(method: "GET", pattern: "/api/issues/{key}") { router, _, parameters in try await router.getIssue(parameters) },
        Route(method: "PATCH", pattern: "/api/issues/{key}") { router, request, parameters in try await router.updateIssue(request, parameters) },
        Route(method: "DELETE", pattern: "/api/issues/{key}") { router, _, parameters in try await router.deleteIssue(parameters) },
        Route(method: "PUT", pattern: "/api/issues/{key}/remote") { router, request, parameters in try await router.updateRemote(request, parameters) },
        Route(method: "POST", pattern: "/api/issues/{key}/move") { router, request, parameters in try await router.moveIssue(request, parameters) },
        Route(method: "PUT", pattern: "/api/issues/{key}/project") { router, request, parameters in try await router.changeIssueProject(request, parameters) },
        Route(method: "POST", pattern: "/api/issues/{key}/links") { router, request, parameters in try await router.addLink(request, parameters) },
        Route(method: "DELETE", pattern: "/api/issues/{key}/links/{id}") { router, request, parameters in try await router.removeLink(request, parameters) },
        Route(method: "POST", pattern: "/api/issues/{key}/checklist") { router, request, parameters in try await router.addChecklistItem(request, parameters) },
        Route(method: "PUT", pattern: "/api/issues/{key}/checklist/order") { router, request, parameters in try await router.reorderChecklist(request, parameters) },
        Route(method: "PATCH", pattern: "/api/issues/{key}/checklist/{id}") { router, request, parameters in try await router.updateChecklistItem(request, parameters) },
        Route(method: "DELETE", pattern: "/api/issues/{key}/checklist/{id}") { router, request, parameters in try await router.removeChecklistItem(request, parameters) },
        Route(method: "GET", pattern: "/api/issues/{key}/comments") { router, _, parameters in try await router.listComments(parameters) },
        Route(method: "POST", pattern: "/api/issues/{key}/comments") { router, request, parameters in try await router.addComment(request, parameters) },
        Route(method: "DELETE", pattern: "/api/issues/{key}/comments/{id}") { router, _, parameters in try await router.removeComment(parameters) },

        Route(method: "GET", pattern: "/api/statuses") { router, _, _ in try await router.listStatuses() },
        Route(method: "POST", pattern: "/api/statuses") { router, request, _ in try await router.createStatus(request) },
        Route(method: "PUT", pattern: "/api/statuses/order") { router, request, _ in try await router.reorderStatuses(request) },
        Route(method: "PATCH", pattern: "/api/statuses/{status}") { router, request, parameters in try await router.updateStatus(request, parameters) },
        Route(method: "DELETE", pattern: "/api/statuses/{status}") { router, request, parameters in try await router.deleteStatus(request, parameters) },

        Route(method: "GET", pattern: "/api/labels") { router, _, _ in try await router.listLabels() },
        Route(method: "POST", pattern: "/api/labels") { router, request, _ in try await router.createLabel(request) },
        Route(method: "PATCH", pattern: "/api/labels/{label}") { router, request, parameters in try await router.updateLabel(request, parameters) },
        Route(method: "DELETE", pattern: "/api/labels/{label}") { router, _, parameters in try await router.deleteLabel(parameters) },

        Route(method: "GET", pattern: "/api/initiatives") { router, request, _ in try await router.listInitiatives(request) },
        Route(method: "POST", pattern: "/api/initiatives") { router, request, _ in try await router.createInitiative(request) },
        Route(method: "PATCH", pattern: "/api/initiatives/{initiative}") { router, request, parameters in try await router.updateInitiative(request, parameters) },
        Route(method: "DELETE", pattern: "/api/initiatives/{initiative}") { router, _, parameters in try await router.deleteInitiative(parameters) },
        Route(method: "POST", pattern: "/api/initiatives/{initiative}/archive") { router, _, parameters in try await router.archiveInitiative(parameters, archived: true) },
        Route(method: "POST", pattern: "/api/initiatives/{initiative}/unarchive") { router, _, parameters in try await router.archiveInitiative(parameters, archived: false) },

        Route(method: "GET", pattern: "/api/report") { router, request, _ in try await router.getReport(request) },
    ]

    func route(_ request: HTTPRequest) async -> HTTPResponse {
        let segments = request.path.split(separator: "/").map(String.init)
        var pathMatched = false
        for route in Self.routes {
            guard let parameters = Self.match(route.segments, segments) else {
                continue
            }
            pathMatched = true
            guard route.method == request.method else {
                continue
            }
            do {
                return try await route.handler(self, request, parameters)
            } catch let error as RequestError {
                return .error(400, code: "invalid_request", message: error.message)
            } catch {
                return APIError.response(for: error)
            }
        }
        if pathMatched {
            let allowed = Self.routes.filter { Self.match($0.segments, segments) != nil }.map(\.method)
            return .error(405, code: "method_not_allowed", message: "\(request.path) で使えるメソッドは \(allowed.joined(separator: "、")) です。")
        }
        return .error(404, code: "not_found", message: "\(request.method) \(request.path) という API はありません。使える API は GET /api で確認できます。")
    }

    /// パスが型に合えば、パスの中の値を返す。合わなければ `nil` を返す。
    private static func match(_ pattern: [String], _ segments: [String]) -> Parameters? {
        guard pattern.count == segments.count else {
            return nil
        }
        var parameters: Parameters = [:]
        for (expected, actual) in zip(pattern, segments) {
            if expected.hasPrefix("{") && expected.hasSuffix("}") {
                parameters[String(expected.dropFirst().dropLast())] = actual
            } else if expected != actual {
                return nil
            }
        }
        return parameters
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
            endpoints: Self.routes.map { "\($0.method) \($0.pattern)" }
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

    // MARK: - 補助

    /// データを変えたことを知らせてから、応答を返す。
    func changed(_ response: HTTPResponse) -> HTTPResponse {
        onDataChange()
        return response
    }

    func boolQuery(_ request: HTTPRequest, _ name: String) throws -> Bool {
        switch request.query[name]?.lowercased() {
        case nil, "false", "0":
            return false
        case "true", "1", "":
            return true
        default:
            throw RequestError("\(name) には true か false を指定してください。")
        }
    }

    /// パスの中の id を読み取る。
    func uuid(_ parameters: Parameters, _ name: String) throws -> UUID {
        guard let text = parameters[name], let id = UUID(uuidString: text) else {
            throw RequestError("パスの \(name) には UUID を指定してください。")
        }
        return id
    }

    /// DELETE の要求で、変更前の更新日時をクエリから読み取る。DELETE には本文を付けないため。
    func expectedUpdatedAt(fromQuery request: HTTPRequest) throws -> Date? {
        guard let text = request.query["expected_updated_at"] else {
            return nil
        }
        let body = try RequestBody(JSONSerialization.data(withJSONObject: ["expected_updated_at": text]))
        return try body.dateTime("expected_updated_at")
    }
}
