//
//  AppearanceMode.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import AppKit

/// アプリの外観。システムの設定に合わせるか、ライトかダークに固定する。
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: Self { self }

    /// メニューに表示する名前。
    var title: String {
        switch self {
        case .system: "システム"
        case .light: "ライト"
        case .dark: "ダーク"
        }
    }

    /// メニューとボタンに表示するアイコン（SF Symbols の名前）。
    var systemImage: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    /// アプリ全体に設定する外観。`nil` ならシステムの設定に従う。
    ///
    /// SwiftUI の `.preferredColorScheme` は、macOS ではライトかダークに固定したあと
    /// システムに戻してもすぐに反映されないことがあるため、AppKit の `NSApp.appearance` を使う。
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}
