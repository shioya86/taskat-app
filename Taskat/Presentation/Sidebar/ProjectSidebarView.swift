//
//  ProjectSidebarView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// サイドバー。全 Issue を対象にした項目と、プロジェクトの一覧を表示する。選んだ項目が `selection` に入る。
struct ProjectSidebarView: View {
    let projects: [Project]
    let allIssuesCount: Int
    @Binding var selection: SidebarItem?

    var body: some View {
        List(selection: $selection) {
            Section("Issue") {
                Label("すべて", systemImage: "tray.full")
                    .badge(allIssuesCount)
                    .tag(SidebarItem.allIssues)
            }

            Section("プロジェクト") {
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
            }
        }
    }
}

#Preview {
    @Previewable @State var selection: SidebarItem? = .allIssues
    let viewModel = BoardViewModel.sample()
    ProjectSidebarView(
        projects: viewModel.projects,
        allIssuesCount: viewModel.allIssuesCount,
        selection: $selection
    )
        .frame(width: 220, height: 300)
}
