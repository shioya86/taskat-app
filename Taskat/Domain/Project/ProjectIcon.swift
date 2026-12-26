//
//  ProjectIcon.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// プロジェクトのアイコン。決まった 12 種類から選ぶ。
///
/// Domain は画面の部品に依存しないため、アイコンは名前だけで持つ。実際の記号は Presentation 層で決める。
/// REST や MCP からは、`briefcase` のような生の値で指定する。
nonisolated enum ProjectIcon: String, CaseIterable, Sendable {
    case folder
    case briefcase
    case house
    case book
    case star
    case heart
    case cart
    case gameController
    case wrench
    case graduationCap
    case leaf
    case airplane
}
