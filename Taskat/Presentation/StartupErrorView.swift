//
//  StartupErrorView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import AppKit
import SwiftUI

/// データの保存先を開けなかったときに、ウィンドウに表示する画面。データは読み書きせず、アプリを終了してもらう。
struct StartupErrorView: View {
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label("データを開けませんでした", systemImage: "exclamationmark.triangle")
        } description: {
            Text("保存されているデータは変更していません。アプリを終了して、データの保存先を確かめてください。")
            Text(message)
                .font(.caption)
                .textSelection(.enabled)
        } actions: {
            Button("Taskat を終了") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(minWidth: 480, minHeight: 320)
    }
}

#Preview {
    StartupErrorView(message: "The file couldn’t be opened.")
}
