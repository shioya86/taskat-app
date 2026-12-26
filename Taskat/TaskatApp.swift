//
//  TaskatApp.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

@main
struct TaskatApp: App {
    @State private var viewModel = BoardViewModel.sample()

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
