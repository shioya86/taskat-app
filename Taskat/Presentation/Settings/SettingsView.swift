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
/// ウィンドウの高さはタブごとに決め、タブを切り替えると高さが変わる。
struct SettingsView: View {
    let viewModel: BoardViewModel
    let serverStatus: APIServerStatus

    var body: some View {
        TabView {
            Tab("ラベル", systemImage: "tag") {
                LabelSettingsView(viewModel: viewModel)
                    .frame(width: 480, height: 360)
            }
            Tab("ステータス", systemImage: "rectangle.split.3x1") {
                StatusSettingsView(viewModel: viewModel)
                    .frame(width: 480, height: 360)
            }
            // API のタブは項目が多いため、スクロールせずに全体が見えるよう、ウィンドウを高くする。
            Tab("API", systemImage: "network") {
                APISettingsView(status: serverStatus)
                    .frame(width: 480, height: 600)
            }
        }
    }
}

#Preview {
    SettingsView(viewModel: .sample(), serverStatus: APIServerStatus(baseURL: "http://127.0.0.1:47600"))
}
