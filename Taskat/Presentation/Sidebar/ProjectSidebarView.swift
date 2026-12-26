//
//  ProjectSidebarView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// サイドバー。全 Issue を対象にした項目と、プロジェクトの一覧を表示する。選んだ項目が `selection` に入る。
/// 左下には、この Mac のユーザーのアイコンと名前を表示する。
struct ProjectSidebarView: View {
    let projects: [Project]
    let allIssuesCount: Int
    @Binding var selection: SidebarItem?

    /// 「プロジェクト」の見出しの「＋」ボタンが押されたときに呼ばれる。
    let onAddProject: () -> Void

    var body: some View {
        List(selection: $selection) {
            Section("Issue") {
                Label("すべて", systemImage: "tray.full")
                    .badge(allIssuesCount)
                    .tag(SidebarItem.allIssues)
            }

            Section {
                ForEach(projects) { project in
                    HStack {
                        Label(project.name, systemImage: "folder")
                        Spacer()
                        Text(project.key.rawValue)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    .tag(SidebarItem.project(project.id))
                }
            } header: {
                HStack {
                    Text("プロジェクト")
                    Spacer()
                    Button(action: onAddProject) {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("新規プロジェクト")
                    .help("新規プロジェクト（⇧⌘N）")
                }
                // 右端に寄りすぎないよう、右側に余白を取る。
                .padding(.trailing, 16)
            }
        }
        // macOS 26 の、スクロールする内容の端に置くバーとして配置する。
        // リストの内容がバーの下に隠れるとき、OS 標準のぼかしがかかる。
        .safeAreaBar(edge: .bottom, spacing: 0) {
            UserProfileView()
        }
    }
}

#Preview {
    @Previewable @State var selection: SidebarItem? = .allIssues
    let viewModel = BoardViewModel.sample()
    ProjectSidebarView(
        projects: viewModel.projects,
        allIssuesCount: viewModel.allIssuesCount,
        selection: $selection,
        onAddProject: {}
    )
        .frame(width: 220, height: 300)
}
