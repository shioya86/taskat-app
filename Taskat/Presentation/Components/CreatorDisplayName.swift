//
//  CreatorDisplayName.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

extension Creator {
    /// 画面に表示する名前。
    var displayName: String {
        switch self {
        case .app: "ユーザー（手動）"
        case .rest: "REST API"
        case .mcp: "AI（MCP）"
        }
    }
}
