//
//  StoredDataError.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

/// 保存されているデータが読めなかった。ファイルが壊れているか、新しい版のアプリで保存したデータを読もうとした。
nonisolated struct StoredDataError: LocalizedError {
    let field: String
    let value: String

    var errorDescription: String? {
        "保存されているデータを読めませんでした。\(field) の値「\(value)」は、このアプリでは使えません。"
    }

    /// 保存されている文字列を、列挙型の値にする。
    ///
    /// - Throws: どの値にも当たらなければ `StoredDataError`。
    static func decode<T: RawRepresentable>(_ rawValue: String, as type: T.Type, field: String) throws -> T where T.RawValue == String {
        guard let value = T(rawValue: rawValue) else {
            throw StoredDataError(field: field, value: rawValue)
        }
        return value
    }

    /// 省略できる値を、列挙型の値にする。`nil` なら `nil` を返す。
    static func decode<T: RawRepresentable>(_ rawValue: String?, as type: T.Type, field: String) throws -> T? where T.RawValue == String {
        try rawValue.map { try decode($0, as: type, field: field) }
    }
}
