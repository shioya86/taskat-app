//
//  IssueResolution.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 完了のカテゴリのステータスにある Issue の、終わり方（完了理由）。
nonisolated enum IssueResolution: String, Sendable, CaseIterable {
    /// やり遂げた。
    case done
    /// やらないことにした。
    case wontDo = "wont_do"
}
