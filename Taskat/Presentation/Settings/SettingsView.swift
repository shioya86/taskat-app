//
//  SettingsView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 設定ウィンドウ（Taskat ▸ 設定…、⌘,）。
///
/// アプリそのものの設定（AI や外部ツール向けのサーバー）だけを置く。
/// ステータスやラベルのように、カンバンの中身にかかわるものはメイン画面のサイドバーの「共通」で扱う。
struct SettingsView: View {
    let serverStatus: APIServerStatus

    var body: some View {
        // 項目が多いため、スクロールせずに全体が見えるよう、ウィンドウを高くする。
        APISettingsView(status: serverStatus)
            .frame(width: 480, height: 600)
    }
}

#Preview {
    SettingsView(serverStatus: APIServerStatus(baseURL: "http://127.0.0.1:47600"))
}
