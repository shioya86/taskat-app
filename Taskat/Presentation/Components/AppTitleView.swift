//
//  AppTitleView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/28.
//

import SwiftUI

/// アプリの印（マスカットの粒の絵とアプリの名前）と版番号。ツールバーの中央に置く。
struct AppTitleView: View {
    var body: some View {
        // ツールバーの高さに収まるよう、絵は小さめにし、文字と上下の中央でそろえる。
        HStack(alignment: .center, spacing: 6) {
            MuscatBerryImage(size: 16)
            Text(verbatim: "Taskat")
                .font(.headline)
            Text(verbatim: Self.appVersion)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .help("Taskat の版")
        }
        .accessibilityElement(children: .combine)
    }

    /// アプリの版番号（例：1.0.0）。
    private static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }
}
