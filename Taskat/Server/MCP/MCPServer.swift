//
//  MCPServer.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import os

/// AI クライアント向けの入口（MCP の `/mcp`）。
///
/// MCP の Streamable HTTP で、`POST /mcp` に届いた JSON-RPC の要求を 1 件ずつ処理し、JSON で 1 件の応答を返す。
/// サーバーから AI に知らせることはないため、SSE のストリームとセッションは持たない。
/// ツールは REST の API を呼び、その応答を AI 向けの結果に変える（`MCPTools`）。業務の規則は持たない。
/// プロンプトは、利用者が選んで呼ぶ作業の手順を返す（`MCPPrompts`）。
nonisolated struct MCPServer: Sendable {
    /// 対応する MCP の版。新しい順に並べる。
    static let supportedVersions = ["2025-11-25", "2025-06-18", "2025-03-26"]

    let router: APIRouter
    let tools = MCPTools()
    let prompts = MCPPrompts()

    private static let logger = Logger(subsystem: "Taskat", category: "MCP")

    func handle(_ request: HTTPRequest) async -> HTTPResponse {
        guard request.method == "POST" else {
            return HTTPResponse(status: 405, headers: ["Allow": "POST"])
        }
        if let version = request.header("MCP-Protocol-Version"), !Self.supportedVersions.contains(version) {
            return Self.error(id: nil, code: -32600, message: "MCP の版 \(version) には対応していません。対応する版：\(Self.supportedVersions.joined(separator: "、"))", status: 400)
        }

        let object: [String: Any]
        switch try? JSONSerialization.jsonObject(with: request.body) {
        case let value as [String: Any]:
            object = value
        case is [Any]:
            return Self.error(id: nil, code: -32600, message: "複数の要求をまとめて送ることには対応していません。", status: 400)
        default:
            return Self.error(id: nil, code: -32700, message: "本文を JSON として読めません。", status: 400)
        }

        let method = object["method"] as? String
        let params = object["params"] as? [String: Any] ?? [:]
        Self.log(request, method: method, params: params)

        // id のない要求は通知で、応答を返さない。
        guard let id = object["id"], !(id is NSNull) else {
            return HTTPResponse(status: 202)
        }
        guard let method else {
            return Self.error(id: id, code: -32600, message: "method を指定してください。")
        }

        switch method {
        case "initialize":
            return Self.success(id: id, result: initializeResult(params))
        case "ping":
            return Self.success(id: id, result: [:])
        case "tools/list":
            return Self.success(id: id, result: ["tools": tools.list()])
        case "tools/call":
            guard let name = params["name"] as? String else {
                return Self.error(id: id, code: -32602, message: "params.name にツールの名前を指定してください。")
            }
            guard let arguments = (params["arguments"] ?? [String: Any]()) as? [String: Any] else {
                return Self.error(id: id, code: -32602, message: "params.arguments はオブジェクトにしてください。")
            }
            guard let result = await tools.call(name, arguments: arguments, router: router) else {
                return Self.error(id: id, code: -32602, message: "Unknown tool: \(name)")
            }
            return Self.success(id: id, result: result)
        case "prompts/list":
            return Self.success(id: id, result: ["prompts": prompts.list()])
        case "prompts/get":
            guard let name = params["name"] as? String else {
                return Self.error(id: id, code: -32602, message: "params.name にプロンプトの名前を指定してください。")
            }
            guard let result = prompts.get(name) else {
                return Self.error(id: id, code: -32602, message: "Unknown prompt: \(name)")
            }
            return Self.success(id: id, result: result)
        default:
            return Self.error(id: id, code: -32601, message: "\(method) には対応していません。")
        }
    }

    /// 接続の始めに、使う版とサーバーの情報を返す。
    ///
    /// クライアントが求めた版に対応していればその版を、そうでなければ対応する最新の版を返す。
    private func initializeResult(_ params: [String: Any]) -> [String: Any] {
        let requested = params["protocolVersion"] as? String ?? ""
        let version = Self.supportedVersions.contains(requested) ? requested : Self.supportedVersions[0]
        return [
            "protocolVersion": version,
            "capabilities": ["tools": ["listChanged": false], "prompts": ["listChanged": false]],
            "serverInfo": [
                "name": "taskat",
                "title": "Taskat",
                "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0",
            ],
            "instructions": Self.instructions,
        ]
    }

    /// AI 向けの使い方の説明。
    private static let instructions = """
        Taskat は、利用者が 1 人で使うローカルのカンバン形式のタスク管理アプリである。
        データは、プロジェクト、Issue、ステータス（カンバンの列）、ラベル、コメントからなる。
        Issue は課題キー（例：WORK-12）で指定する。課題キーの先頭は、プロジェクトのキー（例：WORK）である。
        利用者が課題キーを示して作業を頼んだら、get_issue でその Issue を読み、内容に沿って進める。スキル taskat-work があれば、その手順に従う。
        ステータスとラベルは、名前か id で指定する。使える名前は list_statuses と list_labels で確かめる。ステータスはプロジェクトごとに違うため、list_statuses には project を渡す。ラベルは、list_labels の body（どんな Issue に付けるかの説明）を見て選ぶ。
        エラーの結果には、直し方を説明する文が入っている。読んで要求を直してから、もう一度呼ぶこと。
        同期の Issue は、リモート（GitHub Issues、Jira など）の Issue を手元に起票したもの。リモートとの同期の手順は、プロンプト sync_remote にある。リモートは変えない。
        """

    // MARK: - 応答

    private static func success(id: Any, result: [String: Any]) -> HTTPResponse {
        json(["jsonrpc": "2.0", "id": id, "result": result], status: 200)
    }

    private static func error(id: Any?, code: Int, message: String, status: Int = 200) -> HTTPResponse {
        json(["jsonrpc": "2.0", "id": id ?? NSNull(), "error": ["code": code, "message": message]], status: status)
    }

    private static func json(_ object: [String: Any], status: Int) -> HTTPResponse {
        let body = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])) ?? Data()
        return HTTPResponse(status: status, headers: ["Content-Type": "application/json; charset=utf-8"], body: body)
    }

    /// デバッグ版で、届いた要求の種類を記録する。AI クライアントがどの版の手順で話すかを確かめるため。
    private static func log(_ request: HTTPRequest, method: String?, params: [String: Any]) {
        #if DEBUG
        let header = request.header("MCP-Protocol-Version") ?? "-"
        let requested = params["protocolVersion"] as? String ?? "-"
        let hasMeta = params["_meta"] != nil
        let agent = request.header("User-Agent") ?? "-"
        logger.debug("method=\(method ?? "-", privacy: .public) header=\(header, privacy: .public) protocolVersion=\(requested, privacy: .public) meta=\(hasMeta, privacy: .public) agent=\(agent, privacy: .public)")
        #endif
    }
}
