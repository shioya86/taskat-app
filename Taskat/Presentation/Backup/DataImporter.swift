//
//  DataImporter.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import AppKit
import UniformTypeIdentifiers

/// メニューの「読み込む…」。書き出しのファイルを macOS 標準の画面で選んでもらい、今のデータをすべてその中身で置き換える。
///
/// ファイルの中身を先に確かめ、件数を添えて、今のデータが消えることを確認してから置き換える。
/// 全部を置き換える操作のため、REST と MCP には出さず、画面からだけ行う。
enum DataImporter {
    static func importData(viewModel: BoardViewModel) {
        let panel = NSOpenPanel()
        panel.title = "データを読み込む"
        panel.message = "Taskat の「書き出す…」で保存したファイルを選んでください。"
        panel.prompt = "読み込む"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }

        let data: BackupData
        do {
            data = try viewModel.readBackup(try Data(contentsOf: url))
        } catch {
            viewModel.errorMessage = error.displayMessage
            return
        }

        guard confirm(data, fileName: url.lastPathComponent) else {
            return
        }
        Task {
            do {
                try await viewModel.restore(data)
            } catch {
                viewModel.errorMessage = "読み込めませんでした。今のデータは変わっていません。\(error.displayMessage)"
            }
        }
    }

    /// 今のデータが消えることを知らせ、置き換えてよいかを聞く。
    private static func confirm(_ data: BackupData, fileName: String) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "今のデータを、ファイルの中身で置き換えますか？"
        alert.informativeText = """
        「\(fileName)」には、プロジェクト \(data.projects.count) 件、Issue \(data.issues.count) 件、取り組み \(data.initiatives.count) 件、コメント \(data.comments.count) 件が入っています。

        今のデータはすべて消え、この中身に置き換わります。この操作は取り消せません。今のデータを残したいときは、先に「ファイル ▸ 書き出す…」で保存してください。
        """
        let replace = alert.addButton(withTitle: "置き換える")
        replace.hasDestructiveAction = true
        alert.addButton(withTitle: "キャンセル")
        return alert.runModal() == .alertFirstButtonReturn
    }
}
