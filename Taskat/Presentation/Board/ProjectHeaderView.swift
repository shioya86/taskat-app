//
//  ProjectHeaderView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/28.
//

import SwiftUI

/// プロジェクトを開いたときに、カンバンの上に出す見出し。
///
/// アイコン、名前、キー、説明、リンク、Issue の件数を並べ、右端に列の編集とプロジェクトの編集のボタンを置く。アーカイブと削除は、編集の画面の中にある。
struct ProjectHeaderView: View {
    let project: Project
    let viewModel: BoardViewModel

    @State private var isEditingStatuses = false

    var body: some View {
        PageHeader(title: project.name, description: project.body) {
            project.iconImage
        } titleAccessory: {
            Text(project.key.rawValue)
                .font(.callout.monospaced())
                .foregroundStyle(.secondary)
            if project.isArchived {
                Label("アーカイブ済み", systemImage: "archivebox")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } trailing: {
            Button("列を編集") {
                isEditingStatuses = true
            }
            .help("このプロジェクトのカンバンの列の追加、名前の変更、並べ替え、削除")
            .sheet(isPresented: $isEditingStatuses) {
                StatusListView(viewModel: viewModel, project: project)
            }
            Button("編集") {
                viewModel.editingProject = project
            }
            .help("名前、説明、リンクなどの変更、アーカイブ、削除")
        } details: {
            if !project.links.isEmpty {
                HStack(spacing: 12) {
                    ForEach(project.links) { link in
                        Link(destination: link.url) {
                            Label(link.title ?? link.url.host() ?? link.url.absoluteString, systemImage: "link")
                                .lineLimit(1)
                        }
                        .font(.callout)
                        .help(link.url.absoluteString)
                    }
                }
            }
            CountList(items: viewModel.countItems(of: viewModel.boardIssues))
        }
    }
}
