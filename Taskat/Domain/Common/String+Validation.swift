//
//  String+Validation.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

nonisolated extension String {
    /// 前後の空白と改行を取り除き、空でないかと文字数の上限を確かめてから返す。名前や本文などの入力の規則に使う。
    ///
    /// - Parameters:
    ///   - limit: 文字数の上限。
    ///   - emptyError: 空のときに投げるエラー。`nil` なら空を許す。
    ///   - tooLongError: 上限を超えたときに投げるエラー。文字数と上限を受け取って作る。
    func validatedText(
        limit: Int,
        ifEmpty emptyError: DomainError?,
        ifTooLong tooLongError: (_ length: Int, _ limit: Int) -> DomainError
    ) throws -> String {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty, let emptyError {
            throw emptyError
        }
        guard trimmed.count <= limit else {
            throw tooLongError(trimmed.count, limit)
        }
        return trimmed
    }
}
