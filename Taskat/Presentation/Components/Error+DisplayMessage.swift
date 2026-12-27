//
//  Error+DisplayMessage.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

extension Error {
    /// 画面に表示するメッセージ。Domain の規則の違反なら、その説明を返す。
    var displayMessage: String {
        (self as? DomainError)?.message ?? localizedDescription
    }
}
