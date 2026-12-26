//
//  TaskatApp.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

@main
struct TaskatApp: App {
    @State private var container = AppContainer()

    private var viewModel: BoardViewModel {
        container.viewModel
    }

    var body: some Scene {
        // ウィンドウは 1 つだけにする。⌘N を「新規ウィンドウ」ではなく「新規 Issue」に使うため。
        Window("Taskat", id: "main") {
            ContentView(viewModel: viewModel)
                .environment(container.serverStatus)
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
            SettingsView(viewModel: viewModel, serverStatus: container.serverStatus)
        }
    }
}

/// アプリの部品を組み立てて持つ（コンポジションルート）。
///
/// データを SwiftData に保存するユースケースを作り、画面の ViewModel と、AI や外部ツール向けのサーバーに渡す。
/// サーバーは、ウィンドウを開くのを待たずにアプリの起動と同時に立ち上げる。
final class AppContainer {
    let viewModel: BoardViewModel
    let serverStatus = APIServerStatus(baseURL: APIServer.baseURL)
    private let apiServer: APIServer

    init() {
        let useCases: UseCases
        var startupError: String?
        do {
            useCases = try .persistent()
        } catch {
            // 保存先を開けなかったときは、メモリ上のリポジトリで起動し、変更が残らないことを知らせる。
            useCases = .inMemory()
            startupError = "データの保存先を開けませんでした。この状態で行った変更は、アプリを終了すると消えます。（\(error.localizedDescription)）"
        }

        let viewModel = BoardViewModel(useCases: useCases)
        viewModel.errorMessage = startupError
        self.viewModel = viewModel

        let serverStatus = serverStatus
        apiServer = APIServer(
            useCases: useCases,
            onDataChange: {
                // AI が API でデータを変えたら、画面のデータを読み込み直す。
                Task { @MainActor in
                    await viewModel.load()
                }
            },
            onStateChange: { state in
                Task { @MainActor in
                    switch state {
                    case .starting:
                        serverStatus.state = .starting
                    case .running:
                        serverStatus.state = .running
                    case .failed(let message):
                        serverStatus.state = .failed(message: message)
                    }
                }
            }
        )
        apiServer.start()
    }
}
