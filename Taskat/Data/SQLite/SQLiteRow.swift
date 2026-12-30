//
//  SQLiteRow.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation
import SQLite3

/// SQL に渡す値。Taskat の表は、文字列と整数だけを使う。
nonisolated enum SQLiteValue {
    case text(String)
    case integer(Int)
    case null

    static func text(_ value: String?) -> SQLiteValue {
        value.map { .text($0) } ?? .null
    }

    static func id(_ value: UUID?) -> SQLiteValue {
        .text(value?.uuidString)
    }

    static func bool(_ value: Bool) -> SQLiteValue {
        .integer(value ? 1 : 0)
    }

    static func dateTime(_ value: Date?) -> SQLiteValue {
        .text(value.map(StoredDate.dateTimeText))
    }

    static func day(_ value: Date?) -> SQLiteValue {
        .text(value.map(StoredDate.dayText))
    }
}

/// 結果の 1 行。列は名前で読む。`query` の `transform` の中だけで使える。
nonisolated struct SQLiteRow {
    private let statement: OpaquePointer
    private let columns: [String: Int32]

    init(statement: OpaquePointer) {
        self.statement = statement
        var columns: [String: Int32] = [:]
        for index in 0..<sqlite3_column_count(statement) {
            columns[String(cString: sqlite3_column_name(statement, index))] = index
        }
        self.columns = columns
    }

    func optionalText(_ column: String) throws -> String? {
        let index = try index(of: column)
        guard let bytes = sqlite3_column_text(statement, index) else {
            return nil
        }
        let count = Int(sqlite3_column_bytes(statement, index))
        return String(decoding: UnsafeBufferPointer(start: bytes, count: count), as: UTF8.self)
    }

    func text(_ column: String) throws -> String {
        guard let text = try optionalText(column) else {
            throw StoredDataError(field: column, value: "")
        }
        return text
    }

    func integer(_ column: String) throws -> Int {
        Int(sqlite3_column_int64(statement, try index(of: column)))
    }

    func bool(_ column: String) throws -> Bool {
        try integer(column) != 0
    }

    func optionalID(_ column: String) throws -> UUID? {
        try converted(column, UUID.init(uuidString:))
    }

    func id(_ column: String) throws -> UUID {
        try required(column, optionalID(column))
    }

    func optionalDateTime(_ column: String) throws -> Date? {
        try converted(column, StoredDate.dateTime)
    }

    func dateTime(_ column: String) throws -> Date {
        try required(column, optionalDateTime(column))
    }

    func optionalDay(_ column: String) throws -> Date? {
        try converted(column, StoredDate.day)
    }

    /// 文字列を値に変える。文字列があるのに変えられなければ、エラーにする。
    private func converted<T>(_ column: String, _ convert: (String) -> T?) throws -> T? {
        guard let text = try optionalText(column) else {
            return nil
        }
        guard let value = convert(text) else {
            throw StoredDataError(field: column, value: text)
        }
        return value
    }

    private func required<T>(_ column: String, _ value: T?) throws -> T {
        guard let value else {
            throw StoredDataError(field: column, value: "")
        }
        return value
    }

    private func index(of column: String) throws -> Int32 {
        guard let index = columns[column] else {
            throw SQLiteError(code: SQLITE_RANGE, message: "列 \(column) がありません")
        }
        return index
    }
}
