//
//  RequestBody.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 要求の本文（JSON のオブジェクト）を読み取る。
///
/// 変更の要求では、「項目を送らなかった（変えない）」と「`null` を送った（外す）」を区別する必要がある。
/// `Codable` ではこの区別を書きにくいため、JSON をそのまま読んで項目ごとに取り出す。
/// 書き方の誤りは `RequestError` として投げ、400 で返す。
nonisolated struct RequestBody {
    private let object: [String: Any]

    init(_ data: Data) throws {
        if data.isEmpty {
            object = [:]
            return
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw RequestError("本文は JSON のオブジェクト（{ ... }）にしてください。")
        }
        self.object = object
    }

    /// 項目が送られたか。値が `null` でも `true` を返す。
    func contains(_ key: String) -> Bool {
        object[key] != nil
    }

    /// 値が `null` か。
    func isNull(_ key: String) -> Bool {
        object[key] is NSNull
    }

    func requiredString(_ key: String) throws -> String {
        guard let value = try string(key) else {
            throw RequestError("\(key) を指定してください。")
        }
        return value
    }

    /// 文字列の項目。送られなかったか `null` なら `nil`。
    func string(_ key: String) throws -> String? {
        guard let value = object[key], !(value is NSNull) else {
            return nil
        }
        guard let string = value as? String else {
            throw RequestError("\(key) には文字列を指定してください。")
        }
        return string
    }

    func requiredBool(_ key: String) throws -> Bool {
        guard let value = object[key], CFGetTypeID(value as CFTypeRef) == CFBooleanGetTypeID(), let bool = value as? Bool else {
            throw RequestError("\(key) には true か false を指定してください。")
        }
        return bool
    }

    /// 真偽値の項目。送られなかったか `null` なら `nil`。
    func bool(_ key: String) throws -> Bool? {
        guard let value = object[key], !(value is NSNull) else {
            return nil
        }
        return try requiredBool(key)
    }

    /// 文字列の配列の項目。送られなかったか `null` なら `nil`。
    func stringArray(_ key: String) throws -> [String]? {
        guard let value = object[key], !(value is NSNull) else {
            return nil
        }
        guard let array = value as? [String] else {
            throw RequestError("\(key) には文字列の配列を指定してください。")
        }
        return array
    }

    /// リンクの配列の項目（`[{"url": ..., "title": ...}]`）。送られなかったか `null` なら `nil`。
    func links(_ key: String) throws -> [(url: String, title: String?)]? {
        guard let value = object[key], !(value is NSNull) else {
            return nil
        }
        guard let array = value as? [[String: Any]] else {
            throw RequestError("\(key) には {\"url\": ..., \"title\": ...} の配列を指定してください。")
        }
        return try array.map { item in
            guard let url = item["url"] as? String else {
                throw RequestError("\(key) の各要素には url を文字列で指定してください。")
            }
            return (url, item["title"] as? String)
        }
    }

    /// 期限の項目（`YYYY-MM-DD`）。送られなかったか `null` なら `nil`。
    func date(_ key: String) throws -> Date? {
        guard let text = try string(key) else {
            return nil
        }
        return try Self.parseDate(text, key: key)
    }

    /// 日時の項目（ISO 8601）。送られなかったか `null` なら `nil`。
    func dateTime(_ key: String) throws -> Date? {
        guard let text = try string(key) else {
            return nil
        }
        for options: ISO8601DateFormatter.Options in [[.withInternetDateTime], [.withInternetDateTime, .withFractionalSeconds]] {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = options
            if let date = formatter.date(from: text) {
                return date
            }
        }
        throw RequestError("\(key) は ISO 8601 の日時（例：2026-12-27T10:00:00Z）にしてください。")
    }

    /// 決まった値のどれかをとる項目。送られなかったか `null` なら `nil`。
    func enumValue<T: RawRepresentable & CaseIterable>(_ key: String, as type: T.Type) throws -> T? where T.RawValue == String {
        guard let text = try string(key) else {
            return nil
        }
        guard let value = T(rawValue: text) else {
            let allowed = T.allCases.map(\.rawValue).joined(separator: "、")
            throw RequestError("\(key) には \(allowed) のどれかを指定してください。")
        }
        return value
    }

    /// 日付（`YYYY-MM-DD`）を、利用者の Mac の暦でのその日の始まりとして読む。クエリの日付にも使う。
    static func parseDate(_ text: String, key: String) throws -> Date {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              Calendar.current.component(.day, from: date) == parts[2] else {
            throw RequestError("\(key) は日付（例：2026-12-30）にしてください。")
        }
        return date
    }
}

/// 要求の書き方の誤り。400 で返す。
nonisolated struct RequestError: Error {
    let message: String

    init(_ message: String) {
        self.message = message
    }
}
