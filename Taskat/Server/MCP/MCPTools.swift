//
//  MCPTools.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// MCP のツールの一覧と、ツールの呼び出しを REST の要求に変える処理。
///
/// ツールの定義は、アプリに同梱した `mcp-tools.json` に書く。各ツールの `rest` に、呼ぶ REST の API を書く。
/// 引数のうち、パスの `{名前}` に当たるものはパスに入れ、残りは GET と DELETE ならクエリ、それ以外なら本文の JSON にする。
/// 本文には `null` もそのまま入れる（例：`"priority": null` で優先度を外す）。パスとクエリでは、`null` の引数は省いたものとして扱う。
nonisolated struct MCPTools: Sendable {
    /// `mcp-tools.json` の中身。`[String: Any]` はスレッドをまたいで渡せないため、JSON のまま持ち、使うたびに読む。
    private let catalog: Data

    init() {
        guard let url = Bundle.main.url(forResource: "mcp-tools", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              (try? Self.tools(in: data)) != nil else {
            assertionFailure("mcp-tools.json を読み込めませんでした。")
            catalog = Data(#"{"tools": []}"#.utf8)
            return
        }
        catalog = data
    }

    /// `tools/list` で返すツールの一覧。REST との対応（`rest`）は AI に見せないため外す。
    func list() -> [[String: Any]] {
        ((try? Self.tools(in: catalog)) ?? []).map { tool in
            tool.filter { $0.key != "rest" }
        }
    }

    /// ツールを呼ぶ。存在しないツールなら `nil` を返す。
    func call(_ name: String, arguments: [String: Any], router: APIRouter) async -> [String: Any]? {
        guard let tool = ((try? Self.tools(in: catalog)) ?? []).first(where: { $0["name"] as? String == name }),
              let rest = tool["rest"] as? [String: String],
              let method = rest["method"],
              let path = rest["path"] else {
            return nil
        }
        do {
            let request = try Self.restRequest(method: method, pathTemplate: path, arguments: arguments)
            return Self.result(from: await router.route(request))
        } catch let error as RequestError {
            return Self.errorResult(error.message)
        } catch {
            return Self.errorResult("処理に失敗しました。（\(error.localizedDescription)）")
        }
    }

    private static func tools(in data: Data) throws -> [[String: Any]] {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tools = object["tools"] as? [[String: Any]] else {
            throw RequestError("mcp-tools.json の形が正しくありません。")
        }
        return tools
    }

    // MARK: - REST の要求を組み立てる

    static func restRequest(method: String, pathTemplate: String, arguments: [String: Any]) throws -> HTTPRequest {
        var remaining = arguments
        var segments: [String] = []
        for segment in pathTemplate.split(separator: "/").map(String.init) {
            guard segment.hasPrefix("{"), segment.hasSuffix("}") else {
                segments.append(segment)
                continue
            }
            let name = String(segment.dropFirst().dropLast())
            guard let value = remaining.removeValue(forKey: name), !(value is NSNull) else {
                throw RequestError("\(name) を指定してください。")
            }
            let text = try queryValue(value, name: name)
            guard !text.isEmpty else {
                throw RequestError("\(name) を指定してください。")
            }
            // REST はパスを / で区切って読むため、値に / を含められない。
            guard !text.contains("/") else {
                throw RequestError("\(name) には / を含む値を指定できません。名前に / を含むときは、代わりに id を指定してください。")
            }
            segments.append(text)
        }

        var query: [String: String] = [:]
        var body = Data()
        if method == "GET" || method == "DELETE" {
            for (name, value) in remaining where !(value is NSNull) {
                query[name] = try queryValue(value, name: name)
            }
        } else {
            body = try JSONSerialization.data(withJSONObject: remaining)
        }
        return HTTPRequest(
            method: method,
            path: "/" + segments.joined(separator: "/"),
            query: query,
            headers: [
                "host": "127.0.0.1:\(APIServer.port)",
                "content-type": "application/json",
            ],
            body: body,
            isFromMCP: true
        )
    }

    /// パスやクエリに入れる値を文字列にする。
    private static func queryValue(_ value: Any, name: String) throws -> String {
        if CFGetTypeID(value as CFTypeRef) == CFBooleanGetTypeID(), let bool = value as? Bool {
            return bool ? "true" : "false"
        }
        if let string = value as? String {
            return string
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        throw RequestError("\(name) には、文字列、数、真偽値のどれかを指定してください。")
    }

    // MARK: - REST の応答をツールの結果に変える

    /// 成功なら応答の JSON をそのまま返し、失敗ならエラーの説明文を `isError` の結果として返す。
    private static func result(from response: HTTPResponse) -> [String: Any] {
        let json = try? JSONSerialization.jsonObject(with: response.body)
        guard (200..<300).contains(response.status) else {
            let error = (json as? [String: Any])?["error"] as? [String: Any]
            let message = error?["message"] as? String ?? "処理に失敗しました。（HTTP \(response.status)）"
            let code = error?["code"] as? String ?? "http_\(response.status)"
            return errorResult("\(message)（エラーコード：\(code)）")
        }
        guard response.status != 204 else {
            return ["content": [["type": "text", "text": "削除しました。"]], "isError": false]
        }
        var result: [String: Any] = [
            "content": [["type": "text", "text": String(decoding: response.body, as: UTF8.self)]],
            "isError": false,
        ]
        if let object = json as? [String: Any] {
            result["structuredContent"] = object
        }
        return result
    }

    private static func errorResult(_ message: String) -> [String: Any] {
        ["content": [["type": "text", "text": message]], "isError": true]
    }
}
