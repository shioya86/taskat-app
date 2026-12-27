//
//  HTTPMessage.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 受け取った HTTP の要求。
nonisolated struct HTTPRequest: Sendable {
    let method: String
    /// クエリを除いたパス（例：`/api/health`）。
    let path: String
    /// クエリの値。同じ名前が複数あれば、最後の値を使う。
    let query: [String: String]
    /// ヘッダー。名前は小文字にそろえて持つ。
    let headers: [String: String]
    let body: Data
    /// MCP のツールから中で呼んだリクエストか。HTTP のヘッダーではないため、外から送られたリクエストでは常に false になる。
    var isFromMCP = false

    func header(_ name: String) -> String? {
        headers[name.lowercased()]
    }
}

/// 返す HTTP の応答。
nonisolated struct HTTPResponse: Sendable {
    let status: Int
    let headers: [String: String]
    let body: Data

    init(status: Int, headers: [String: String] = [:], body: Data = Data()) {
        self.status = status
        self.headers = headers
        self.body = body
    }

    /// JSON の応答を作る。
    static func json(_ status: Int, _ value: some Encodable) -> HTTPResponse {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        // 日時はミリ秒まで書き出す。変更前の更新日時による確認で、同じ 1 秒の中の変更も見分けられるようにするため。
        encoder.dateEncodingStrategy = .custom { date, encoder in
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            var container = encoder.singleValueContainer()
            try container.encode(formatter.string(from: date))
        }
        // 項目名はスネークケース（例：due_date）にする。curl やスクリプトで扱うときの慣例に合わせるため。
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let body = (try? encoder.encode(value)) ?? Data("{}".utf8)
        return HTTPResponse(status: status, headers: ["Content-Type": "application/json; charset=utf-8"], body: body)
    }

    /// エラーの応答を作る。本文は `{"error": {"code": ..., "message": ...}}` の形にする。
    static func error(_ status: Int, code: String, message: String) -> HTTPResponse {
        json(status, ErrorBody(error: .init(code: code, message: message)))
    }

    private struct ErrorBody: Encodable {
        struct Detail: Encodable {
            let code: String
            let message: String
        }
        let error: Detail
    }

    /// 送信するバイト列。応答を返したら接続を閉じる。
    func serialized() -> Data {
        var head = "HTTP/1.1 \(status) \(Self.reasonPhrase(status))\r\n"
        var allHeaders = headers
        allHeaders["Content-Length"] = String(body.count)
        allHeaders["Connection"] = "close"
        for (name, value) in allHeaders.sorted(by: { $0.key < $1.key }) {
            head += "\(name): \(value)\r\n"
        }
        head += "\r\n"
        return Data(head.utf8) + body
    }

    private static func reasonPhrase(_ status: Int) -> String {
        switch status {
        case 200: "OK"
        case 201: "Created"
        case 202: "Accepted"
        case 204: "No Content"
        case 400: "Bad Request"
        case 403: "Forbidden"
        case 404: "Not Found"
        case 405: "Method Not Allowed"
        case 409: "Conflict"
        case 413: "Content Too Large"
        case 415: "Unsupported Media Type"
        case 422: "Unprocessable Content"
        case 500: "Internal Server Error"
        default: "Unknown"
        }
    }
}

/// 受け取ったバイト列から HTTP の要求を組み立てる。
nonisolated enum HTTPParser {
    /// 受け付ける本文の最大の大きさ。Taskat の要求は小さいため、大きすぎる要求は拒む。
    static let maxBodySize = 1_000_000

    enum Result {
        /// まだ要求の終わりまで届いていない。
        case incomplete
        case complete(HTTPRequest)
        case invalid(HTTPResponse)
    }

    static func parse(_ data: Data) -> Result {
        let separator = Data("\r\n\r\n".utf8)
        guard let headerEnd = data.range(of: separator) else {
            return data.count > 64_000 ? .invalid(.error(400, code: "bad_request", message: "ヘッダーが大きすぎます。")) : .incomplete
        }
        guard let head = String(data: data[..<headerEnd.lowerBound], encoding: .utf8) else {
            return .invalid(.error(400, code: "bad_request", message: "ヘッダーを読み取れません。"))
        }
        var lines = head.components(separatedBy: "\r\n")
        let requestLine = lines.removeFirst().split(separator: " ")
        guard requestLine.count == 3 else {
            return .invalid(.error(400, code: "bad_request", message: "要求の 1 行目の形式が正しくありません。"))
        }

        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else {
                continue
            }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[name] = value
        }

        let length = headers["content-length"].flatMap(Int.init) ?? 0
        guard length <= maxBodySize else {
            return .invalid(.error(413, code: "payload_too_large", message: "本文が大きすぎます。"))
        }
        let bodyStart = headerEnd.upperBound
        guard data.count - bodyStart >= length else {
            return .incomplete
        }
        let body = data.subdata(in: bodyStart..<(bodyStart + length))

        let target = String(requestLine[1])
        let components = URLComponents(string: target)
        var query: [String: String] = [:]
        for item in components?.queryItems ?? [] {
            query[item.name] = item.value ?? ""
        }
        let path = components?.percentEncodedPath.removingPercentEncoding ?? target

        return .complete(HTTPRequest(
            method: String(requestLine[0]).uppercased(),
            path: path,
            query: query,
            headers: headers,
            body: body
        ))
    }
}
