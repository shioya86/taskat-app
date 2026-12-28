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

    init() {
        // ツールチップを出すまでの待ち時間（ミリ秒）。標準の 1〜2 秒では、アイコンだけのボタンの意味を確かめにくいため短くする。
        // AppKit が読む設定で、このアプリの中のツールチップにだけ効く。利用者が値を設定していれば、そちらを使う。
        UserDefaults.standard.register(defaults: ["NSInitialToolTipDelay": 400])
    }

    private var viewModel: BoardViewModel {
        container.viewModel
    }

    var body: some Scene {
        // ウィンドウは 1 つだけにする。⌘N を「新規ウィンドウ」ではなく「新規 Issue」に使うため。
        Window("Taskat", id: "main") {
            if let startupError = container.startupError {
                StartupErrorView(message: startupError)
            } else {
                ContentView(viewModel: viewModel)
                    .environment(container.serverStatus)
                    .updateCheckNotice(container.updateCheck)
            }
        }
        .commands {
            // アップデートの確認は、アプリのメニューの「Taskat について」の下に置く。押したときだけ通信する。
            CommandGroup(after: .appInfo) {
                Button("アップデートを確認…") {
                    container.updateCheck.check()
                }
                .disabled(container.updateCheck.isChecking)
            }
            CommandGroup(replacing: .newItem) {
                Button("新規 Issue") {
                    viewModel.isAddingIssue = true
                }
                .keyboardShortcut("n")
                .disabled(!viewModel.canAddIssue || container.startupError != nil)

                Button("リモートの Issue を取り込む…") {
                    viewModel.newIssueMode = .importRemote
                    viewModel.isAddingIssue = true
                }
                .disabled(!viewModel.canAddIssue || container.startupError != nil)

                Button("新規プロジェクト") {
                    viewModel.isAddingProject = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(container.startupError != nil)
            }
            // データの書き出しと読み込みは、「ファイル」のメニューの、保存の項目の並びに置く。
            CommandGroup(replacing: .saveItem) {
                Button("書き出す…") {
                    DataExporter.export(viewModel: viewModel)
                }
                .disabled(container.startupError != nil)

                Button("読み込む…") {
                    DataImporter.importData(viewModel: viewModel)
                }
                .disabled(container.startupError != nil)
            }
        }

        // 設定ウィンドウ。メニューの「Taskat ▸ 設定…」と ⌘, は、SwiftUI が自動で用意する。
        Settings {
            if let startupError = container.startupError {
                StartupErrorView(message: startupError)
            } else {
                SettingsView(serverStatus: container.serverStatus)
            }
        }
    }
}

/// アプリの部品を組み立てて持つ（コンポジションルート）。
///
/// データを SwiftData に保存するユースケースを作り、画面の ViewModel と、AI や外部ツール向けのサーバーに渡す。
/// サーバーは、ウィンドウを開くのを待たずにアプリの起動と同時に立ち上げる。
///
/// 保存先を開けなかったときは、空のデータで動かすと、データが消えたように見えたり、残らない変更を受け付けたりする。
/// そのため、画面にはエラーだけを表示し、サーバーも立ち上げない。
final class AppContainer {
    let viewModel: BoardViewModel
    let serverStatus = APIServerStatus(baseURL: APIServer.baseURL)
    private let apiServer: APIServer

    /// メニューの「アップデートを確認…」。公開されている版は、GitHub の Release から読む。
    let updateCheck = UpdateCheckModel(
        checker: UpdateChecker(
            source: GitHubReleaseSource(repository: "shioya86/taskat-app"),
            currentVersion: AppContainer.currentVersion
        )
    )

    /// アプリの今の版。Info.plist の版番号（ビルドの設定の MARKETING_VERSION）から読む。
    private static var currentVersion: AppVersion {
        let text = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        return AppVersion(text) ?? AppVersion("0")!
    }

    /// 保存先を開けなかったときの説明。開けたときは `nil`。
    let startupError: String?

    init() {
        let useCases: UseCases
        do {
            useCases = try .persistent()
            startupError = nil
        } catch {
            // 画面とサーバーの型をそろえるため、メモリ上のリポジトリを作るが、使わせない。
            useCases = .inMemory()
            startupError = error.localizedDescription
        }

        let viewModel = BoardViewModel(useCases: useCases)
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
        if startupError == nil {
            apiServer.start()
        }
    }
}
