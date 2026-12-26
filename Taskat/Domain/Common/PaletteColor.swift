//
//  PaletteColor.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// ラベルやプロジェクトの色。決まった 8 色から選ぶ。
///
/// Domain は画面の部品に依存しないため、色は名前だけで持つ。実際の色は Presentation 層で決める。
/// REST や MCP からは、`red` のような生の値で指定する。
nonisolated enum PaletteColor: String, CaseIterable, Sendable {
    case red
    case orange
    case yellow
    case green
    case cyan
    case blue
    case purple
    case gray
}
