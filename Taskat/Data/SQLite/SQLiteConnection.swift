//
//  SQLiteConnection.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation
import SQLite3

/// SQLite の失敗。
nonisolated struct SQLiteError: LocalizedError {
    let code: Int32
    let message: String

    var errorDescription: String? {
        "データベースの処理に失敗しました。（\(message)、コード \(code)）"
    }
}

/// SQLite のファイルへの 1 本の接続。macOS に入っている SQLite を、そのまま使う。
///
/// 同時に使えないため、`SQLiteStore`（アクター）の中だけで使う。
nonisolated final class SQLiteConnection {
    private let handle: OpaquePointer

    /// ファイルを開く。なければ作る。
    init(url: URL) throws {
        var handle: OpaquePointer?
        let code = sqlite3_open_v2(url.path(percentEncoded: false), &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil)
        guard code == SQLITE_OK, let handle else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "ファイルを開けません"
            sqlite3_close_v2(handle)
            throw SQLiteError(code: code, message: message)
        }
        self.handle = handle
        // ほかの道具がファイルを読んでいる間は、すぐに失敗させず、少し待つ。
        sqlite3_busy_timeout(handle, 5_000)
    }

    deinit {
        sqlite3_close_v2(handle)
    }

    /// 値を渡さない SQL を実行する。`;` で区切って、いくつも書ける。
    func executeScript(_ sql: String) throws {
        try check(sqlite3_exec(handle, sql, nil, nil, nil))
    }

    /// 結果を使わない SQL を 1 つ実行する。
    func execute(_ sql: String, _ values: [SQLiteValue] = []) throws {
        _ = try query(sql, values) { _ in }
    }

    /// SQL を 1 つ実行し、結果の行を 1 つずつ `transform` で変える。
    func query<T>(_ sql: String, _ values: [SQLiteValue] = [], _ transform: (SQLiteRow) throws -> T) throws -> [T] {
        var prepared: OpaquePointer?
        try check(sqlite3_prepare_v2(handle, sql, -1, &prepared, nil))
        guard let statement = prepared else {
            return []
        }
        defer { sqlite3_finalize(statement) }

        for (offset, value) in values.enumerated() {
            try bind(value, to: statement, at: Int32(offset + 1))
        }
        let row = SQLiteRow(statement: statement)
        var results: [T] = []
        while true {
            let code = sqlite3_step(statement)
            if code == SQLITE_DONE {
                return results
            }
            guard code == SQLITE_ROW else {
                throw error(code)
            }
            results.append(try transform(row))
        }
    }

    /// `body` の変更を、まとめて保存する。途中で失敗したら、すべて取り消す。
    func transaction<T>(_ body: () throws -> T) throws -> T {
        try executeScript("BEGIN IMMEDIATE")
        do {
            let result = try body()
            try executeScript("COMMIT")
            return result
        } catch {
            try? executeScript("ROLLBACK")
            throw error
        }
    }

    private func bind(_ value: SQLiteValue, to statement: OpaquePointer, at index: Int32) throws {
        switch value {
        case .text(let text):
            // SQLite に文字列の写しを作らせる（SQLITE_TRANSIENT）。Swift の文字列は、この呼び出しの間しか使えないため。
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            try check(sqlite3_bind_text(statement, index, text, Int32(text.utf8.count), transient))
        case .integer(let number):
            try check(sqlite3_bind_int64(statement, index, Int64(number)))
        case .null:
            try check(sqlite3_bind_null(statement, index))
        }
    }

    private func check(_ code: Int32) throws {
        guard code == SQLITE_OK else {
            throw error(code)
        }
    }

    private func error(_ code: Int32) -> SQLiteError {
        SQLiteError(code: code, message: String(cString: sqlite3_errmsg(handle)))
    }
}
