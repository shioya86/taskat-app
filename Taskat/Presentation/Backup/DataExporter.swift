//
//  DataExporter.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import AppKit
import UniformTypeIdentifiers

/// メニューの「書き出す…」。保存先を macOS 標準の画面で選んでもらい、データを JSON のファイルに書き出す。
///
/// ファイルの形式は、REST の `GET /api/export` と同じ。
enum DataExporter {
    static func export(viewModel: BoardViewModel) {
        let panel = NSSavePanel()
        panel.title = "データを書き出す"
        panel.message = "Taskat のデータをすべて、1 つのファイルに書き出します。"
        panel.prompt = "書き出す"
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Taskat-\(Date.now.formatted(.iso8601.year().month().day())).json"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }
        Task {
            do {
                let data = try await viewModel.exportedData()
                try data.write(to: url, options: .atomic)
            } catch {
                viewModel.errorMessage = "書き出せませんでした。\(error.localizedDescription)"
            }
        }
    }
}
