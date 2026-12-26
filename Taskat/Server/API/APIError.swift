//
//  APIError.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// エラーを HTTP の応答に変える。REST と MCP で同じ対応にするため、変換はここにまとめる。
nonisolated enum APIError {
    static func response(for error: any Error) -> HTTPResponse {
        guard let error = error as? DomainError else {
            return .error(500, code: "internal_error", message: "処理に失敗しました。（\(error.localizedDescription)）")
        }
        return .error(status(of: error), code: code(of: error), message: error.message)
    }

    /// 見つからないものは 404、重複や今の状態とのぶつかりは 409、入力の規則への違反は 422 とする。
    static func status(of error: DomainError) -> Int {
        switch error {
        case .statusNotFound, .projectNotFound, .labelNotFound, .issueNotFound,
             .projectKeyNotFound, .issueKeyNotFound, .statusNameNotFound, .labelNameNotFound:
            404
        case .duplicateStatusName, .duplicateProjectKey, .duplicateLabelName, .duplicateLink,
             .lastStatusCannotBeRemoved, .statusHasIssues, .projectArchived:
            409
        default:
            422
        }
    }

    /// 機械が判定しやすいよう、エラーの種類をスネークケースの文字列で返す（例：`issue_key_not_found`）。
    static func code(of error: DomainError) -> String {
        let name = String(describing: error).prefix { $0 != "(" }
        var code = ""
        for character in name {
            if character.isUppercase {
                code += "_" + character.lowercased()
            } else {
                code.append(character)
            }
        }
        return code
    }
}
