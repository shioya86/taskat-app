//
//  IssueCreator.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue をどこから作ったか。画面と AI のどちらで作ったかを見分けるために使う。
///
/// 値は、Issue を作った入口がアプリの側で決める。REST や MCP から指定することはできない。
nonisolated enum IssueCreator: String, Sendable {
    /// アプリの画面から作った。
    case app
    /// REST API から作った。
    case rest
    /// MCP から作った。
    case mcp
}
