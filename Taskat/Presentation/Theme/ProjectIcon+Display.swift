//
//  ProjectIcon+Display.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

extension ProjectIcon {
    /// 表示する記号（SF Symbols の名前）。
    var systemImage: String {
        switch self {
        case .folder: "folder"
        case .briefcase: "briefcase"
        case .house: "house"
        case .book: "book"
        case .star: "star"
        case .heart: "heart"
        case .cart: "cart"
        case .gameController: "gamecontroller"
        case .wrench: "wrench.and.screwdriver"
        case .graduationCap: "graduationcap"
        case .leaf: "leaf"
        case .airplane: "airplane"
        }
    }

    /// アイコンの名前。選ぶボタンの読み上げとヘルプに使う。
    var title: String {
        switch self {
        case .folder: "フォルダ"
        case .briefcase: "かばん"
        case .house: "家"
        case .book: "本"
        case .star: "星"
        case .heart: "ハート"
        case .cart: "カート"
        case .gameController: "ゲーム"
        case .wrench: "工具"
        case .graduationCap: "学校"
        case .leaf: "葉"
        case .airplane: "飛行機"
        }
    }
}

extension Project {
    /// プロジェクトのアイコンを、プロジェクトの色で表示する。サイドバーやカンバンの区切りの見出しで使う。
    var iconImage: some View {
        Image(systemName: icon.systemImage)
            .foregroundStyle(color.color)
    }
}
