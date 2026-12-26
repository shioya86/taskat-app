//
//  SettingsView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 設定ウィンドウ（Taskat ▸ 設定…、⌘,）。項目ごとにタブで分ける。
///
/// たまにしか触らない設定や一覧の管理は、メイン画面ではなくここに置く。
struct SettingsView: View {
    let viewModel: BoardViewModel
    let serverStatus: APIServerStatus

    var body: some View {
        TabView {
            Tab("ラベル", systemImage: "tag") {
                LabelSettingsView(viewModel: viewModel)
            }
            Tab("ステータス", systemImage: "square.split.3x1") {
                StatusSettingsView(viewModel: viewModel)
            }
            Tab("API", systemImage: "network") {
                APISettingsView(status: serverStatus)
            }
        }
        .frame(width: 480, height: 360)
    }
}

#Preview {
    SettingsView(viewModel: .sample(), serverStatus: APIServerStatus(baseURL: "http://127.0.0.1:47600"))
}
