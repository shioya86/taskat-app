//
//  APIServer.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// AI や外部ツール向けの入口（REST の `/api` と MCP の `/mcp`）。
///
/// 受け取った要求を検証し、REST か MCP に振り分けるだけで、業務の規則は持たない。
nonisolated final class APIServer: Sendable {
    /// 待ち受けるポート番号。固定とする。
    static let port: UInt16 = 47600

    /// 待ち受けるアドレス。設定画面などに表示する。
    static var baseURL: String {
        "http://127.0.0.1:\(port)"
    }

    private let server: HTTPServer

    /// - Parameters:
    ///   - useCases: 要求を処理するユースケース。
    ///   - onDataChange: API でデータを変えたときに呼ぶ。画面のデータを読み込み直すために使う。
    ///   - onStateChange: サーバーの状態が変わったときに呼ぶ。
    init(
        useCases: UseCases,
        onDataChange: @escaping @Sendable () -> Void,
        onStateChange: @escaping @Sendable (HTTPServer.State) -> Void
    ) {
        let router = APIRouter(useCases: useCases, onDataChange: onDataChange)
        let mcp = MCPServer(router: router)
        server = HTTPServer(port: Self.port, handler: { request in
            if let rejection = RequestGuard.check(request, port: Self.port) {
                return rejection
            }
            if request.path == "/mcp" {
                return await mcp.handle(request)
            }
            return await router.route(request)
        }, onStateChange: onStateChange)
    }

    func start() {
        server.start()
    }
}

/// ブラウザで開いた Web ページからの要求を拒む検証。
///
/// サーバーは `127.0.0.1` だけで待ち受けるが、利用者のブラウザで開いたページの JavaScript からは要求が届く。
/// トークンによる認証は持たず、次の 3 つの検証で防ぐ。
/// - `Host` が `127.0.0.1` か `localhost` でなければ拒む（DNS リバインディングへの対策）
/// - `Origin` が付いていれば拒む（Web ページからの要求への対策。curl や AI クライアントは付けない）。
///   ただし、データを含まない OpenAPI の定義ファイルは、Swagger UI から読めるよう許す
/// - 本文を送る要求は `Content-Type: application/json` に限る（ブラウザの「簡単な要求」による書き換えへの対策）
nonisolated enum RequestGuard {
    static func check(_ request: HTTPRequest, port: UInt16) -> HTTPResponse? {
        let allowedHosts: Set<String> = ["127.0.0.1:\(port)", "localhost:\(port)"]
        guard let host = request.header("Host")?.lowercased(), allowedHosts.contains(host) else {
            return .error(403, code: "forbidden_host", message: "Host ヘッダーは 127.0.0.1:\(port) か localhost:\(port) にしてください。")
        }
        // OpenAPI の定義ファイルだけは、別に立ち上げた Swagger UI から読めるよう、Origin の付いた要求も受け付ける。
        let isOpenAPIDocument = request.method == "GET" && request.path == "/api/openapi.yaml"
        guard isOpenAPIDocument || request.header("Origin") == nil else {
            return .error(403, code: "forbidden_origin", message: "ブラウザからの要求は受け付けません。")
        }
        if ["POST", "PUT", "PATCH"].contains(request.method) {
            let contentType = request.header("Content-Type")?.lowercased() ?? ""
            guard contentType.hasPrefix("application/json") else {
                return .error(415, code: "unsupported_media_type", message: "本文は JSON にし、Content-Type: application/json を付けてください。")
            }
        }
        return nil
    }
}
