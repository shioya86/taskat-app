//
//  TaskatApp.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

@main
struct TaskatApp: App {
    @State private var viewModel = Self.makeViewModel()

    /// データを SwiftData に保存する ViewModel を組み立てる（コンポジションルート）。
    ///
    /// 保存先を開けなかったときは、メモリ上のリポジトリで起動し、変更が残らないことを知らせる。
    private static func makeViewModel() -> BoardViewModel {
        do {
            return BoardViewModel(useCases: try .persistent())
        } catch {
            let viewModel = BoardViewModel(useCases: .inMemory())
            viewModel.errorMessage = "データの保存先を開けませんでした。この状態で行った変更は、アプリを終了すると消えます。（\(error.localizedDescription)）"
            return viewModel
        }
    }

    var body: some Scene {
        // ウィンドウは 1 つだけにする。⌘N を「新規ウィンドウ」ではなく「新規 Issue」に使うため。
        Window("Taskat", id: "main") {
            ContentView(viewModel: viewModel)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新規 Issue") {
                    viewModel.isAddingIssue = true
                }
                .keyboardShortcut("n")
                .disabled(!viewModel.canAddIssue)

                Button("新規プロジェクト") {
                    viewModel.isAddingProject = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }
        }

        // 設定ウィンドウ。メニューの「Taskat ▸ 設定…」と ⌘, は、SwiftUI が自動で用意する。
        Settings {
            SettingsView(viewModel: viewModel)
        }
    }
}
