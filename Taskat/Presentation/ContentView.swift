//
//  ContentView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 画面全体。左にサイドバー、中央に選択中の項目のカンバン、右に選択中の Issue の詳細を表示する。
struct ContentView: View {
    @State private var viewModel = BoardViewModel.sample()

    var body: some View {
        NavigationSplitView {
            ProjectSidebarView(
                projects: viewModel.projects,
                allIssuesCount: viewModel.allIssuesCount,
                selection: $viewModel.selectedItem
            )
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            if let title = viewModel.selectedItemTitle {
                BoardView(viewModel: viewModel)
                    .navigationTitle(title)
                    .inspector(isPresented: $viewModel.isDetailPresented) {
                        if let issue = viewModel.selectedIssue {
                            IssueDetailView(
                                issue: issue,
                                status: viewModel.status(of: issue),
                                isOverdue: viewModel.isOverdue(issue)
                            )
                                .inspectorColumnWidth(min: 260, ideal: 320)
                        }
                    }
                    .toolbar {
                        ToolbarItem {
                            Button {
                                viewModel.isDetailPresented = false
                            } label: {
                                Label("詳細を閉じる", systemImage: "sidebar.right")
                            }
                            .disabled(!viewModel.isDetailPresented)
                            .help("詳細を閉じる")
                        }
                    }
            } else {
                ContentUnavailableView("サイドバーから項目を選択してください", systemImage: "sidebar.left")
            }
        }
        .frame(minWidth: 800, minHeight: 500)
    }
}

#Preview {
    ContentView()
}
