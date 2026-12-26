//
//  PaletteColor+Color.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

extension PaletteColor {
    /// 画面に表示する色。システムの色を使い、ライトモードとダークモードで自動的に見やすい色にする。
    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .cyan: .cyan
        case .blue: .blue
        case .purple: .purple
        case .gray: .gray
        }
    }

    /// 色の名前。色を選ぶボタンの読み上げとヘルプに使う。
    var title: String {
        switch self {
        case .red: "赤"
        case .orange: "オレンジ"
        case .yellow: "黄"
        case .green: "緑"
        case .cyan: "水色"
        case .blue: "青"
        case .purple: "紫"
        case .gray: "灰"
        }
    }
}
