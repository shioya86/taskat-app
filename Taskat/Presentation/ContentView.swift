//
//  ContentView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 画面全体。左にサイドバー、中央に選択中の項目のカンバン、右に選択中の Issue の詳細を表示する。
struct ContentView: View {
    @Bindable var viewModel: BoardViewModel

    /// 外観の設定。次に起動したときも同じ外観になるよう保存する。
    @AppStorage("appearanceMode") private var appearanceMode: AppearanceMode = .system

    var body: some View {
        NavigationSplitView {
            ProjectSidebarView(
                projects: viewModel.projects,
                allIssuesCount: viewModel.allIssuesCount,
                selection: $viewModel.selectedItem,
                onAddProject: { viewModel.isAddingProject = true }
            )
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            if let title = viewModel.selectedItemTitle {
                // 詳細パネルは標準のインスペクター（.inspector）を使わず、カンバンの横に並べる。
                // インスペクターはツールバーを含むウィンドウ全体の高さで開き、ツールバーの配置を変えてしまうため。
                HStack(spacing: 0) {
                    BoardView(viewModel: viewModel)
                    if let issue = viewModel.selectedIssue {
                        Divider()
                        IssueDetailView(
                            issue: issue,
                            viewModel: viewModel,
                            onClose: { viewModel.isDetailPresented = false }
                        )
                        // 選ぶ Issue が変わったら作り直し、入力途中の文字が次の Issue に残らないようにする。
                        .id(issue.id)
                        // 4 つのタブの名前が収まる幅にする。
                        .frame(width: 420)
                        .transition(.move(edge: .trailing))
                    }
                }
                .background {
                    BoardBackground()
                }
                // 開閉のときだけアニメーションする。別の Issue に切り替えたときは中身を入れ替えるだけにする。
                .animation(.default, value: viewModel.isDetailPresented)
                .navigationTitle(title)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        appearanceMenu
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            viewModel.isAddingIssue = true
                        } label: {
                            Label("新規 Issue", systemImage: "plus")
                                .labelStyle(.titleAndIcon)
                        }
                        .disabled(!viewModel.canAddIssue)
                        .help("新規 Issue（⌘N）")
                    }
                }
            } else {
                ContentUnavailableView("サイドバーから項目を選択してください", systemImage: "sidebar.left")
            }
        }
        .frame(minWidth: 800, minHeight: 500)
        .onChange(of: appearanceMode, initial: true) { _, mode in
            NSApp.appearance = mode.nsAppearance
        }
        .sheet(isPresented: $viewModel.isAddingIssue) {
            NewIssueView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.isAddingProject) {
            NewProjectView(viewModel: viewModel)
        }
    }
}

extension ContentView {
    /// 外観を切り替えるボタン。押すと、システム、ライト、ダークから選べるメニューが開く。
    private var appearanceMenu: some View {
        Menu {
            Picker("外観", selection: $appearanceMode) {
                ForEach(AppearanceMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.systemImage)
                        .tag(mode)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label("外観", systemImage: appearanceMode.systemImage)
        }
        .help("外観（\(appearanceMode.title)）")
    }
}

#Preview {
    ContentView(viewModel: .sample())
}
