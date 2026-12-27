//
//  ProjectSidebarView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// サイドバー。全 Issue を対象にした項目、プロジェクトの一覧、取り組みの一覧を表示する。選んだ項目が `selection` に入る。
/// アーカイブしたプロジェクトは、一番下の閉じた「アーカイブ済み」の区切りにまとめる。
/// 左下には、この Mac のユーザーのアイコンと名前を表示する。
struct ProjectSidebarView: View {
    /// アーカイブしていないプロジェクト。
    let projects: [Project]

    /// アーカイブしたプロジェクト。
    let archivedProjects: [Project]

    let allIssuesCount: Int

    /// 「すぐやる」の印のある Issue の件数。
    let flaggedIssuesCount: Int
    @Binding var selection: SidebarItem?

    /// 「プロジェクト」の見出しの「＋」ボタンが押されたときに呼ばれる。
    let onAddProject: () -> Void

    /// 右クリックのメニューで「プロジェクトを編集…」が選ばれたときに呼ばれる。
    let onEditProject: (Project) -> Void

    /// 右クリックのメニューで「プロジェクトを削除…」が選ばれたときに呼ばれる。
    let onDeleteProject: (Project) -> Void

    /// プロジェクトがドラッグで並べ替えられたときに呼ばれる。
    let onMoveProjects: (IndexSet, Int) -> Void

    /// 右クリックのメニューで「アーカイブ」が選ばれたときに呼ばれる。
    let onArchiveProject: (Project) -> Void

    /// 右クリックのメニューで「アーカイブを解除」が選ばれたときに呼ばれる。
    let onUnarchiveProject: (Project) -> Void

    /// 取り組みの一覧。作った順に並べたものを渡す。
    let initiatives: [Initiative]

    /// 取り組みの行に出す、属する Issue の件数を返す。
    let initiativeIssueCount: (Initiative.ID) -> Int

    /// 「取り組み」の見出しの「＋」ボタンが押されたときに呼ばれる。
    let onAddInitiative: () -> Void

    /// 右クリックのメニューで「取り組みを編集…」が選ばれたときに呼ばれる。
    let onEditInitiative: (Initiative) -> Void

    /// 右クリックのメニューで「取り組みを削除…」が選ばれたときに呼ばれる。
    let onDeleteInitiative: (Initiative) -> Void

    /// 「アーカイブ済み」の区切りを開いているか。初めは閉じておく。
    @State private var showsArchived = false

    var body: some View {
        List(selection: $selection) {
            Section("Issue") {
                Label("すべて", systemImage: "tray.full")
                    .badge(allIssuesCount)
                    .tag(SidebarItem.allIssues)
                Label("すぐやる", systemImage: "flag")
                    .badge(flaggedIssuesCount)
                    .tag(SidebarItem.flagged)
            }

            Section {
                ForEach(projects) { project in
                    projectRow(project)
                }
                .onMove(perform: onMoveProjects)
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

            Section {
                ForEach(initiatives) { initiative in
                    initiativeRow(initiative)
                }
            } header: {
                HStack {
                    Text("取り組み")
                    Spacer()
                    Button(action: onAddInitiative) {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("新しい取り組み")
                    .help("新しい取り組み")
                }
                .padding(.trailing, 16)
            }

            if !archivedProjects.isEmpty {
                Section("アーカイブ済み", isExpanded: $showsArchived) {
                    ForEach(archivedProjects) { project in
                        projectRow(project)
                    }
                }
            }
        }
        // macOS 26 の、スクロールする内容の端に置くバーとして配置する。
        // リストの内容がバーの下に隠れるとき、OS 標準のぼかしがかかる。
        .safeAreaBar(edge: .bottom, spacing: 0) {
            UserProfileView()
        }
    }
}

extension ProjectSidebarView {
    /// プロジェクトの 1 行。アイコン、名前、キーを並べ、右クリックのメニューを付ける。
    private func projectRow(_ project: Project) -> some View {
        HStack {
            Label {
                Text(project.name)
            } icon: {
                project.iconImage
            }
            Spacer()
            Text(project.key.rawValue)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
        }
        .tag(SidebarItem.project(project.id))
        // マウスを乗せると説明を表示する。
        .help(project.body)
        .contextMenu {
            Button("プロジェクトを編集…") {
                onEditProject(project)
            }
            if project.isArchived {
                Button("アーカイブを解除") {
                    onUnarchiveProject(project)
                }
            } else {
                Button("アーカイブ") {
                    onArchiveProject(project)
                }
            }
            Divider()
            Button("プロジェクトを削除…", role: .destructive) {
                onDeleteProject(project)
            }
        }
    }
}

extension ProjectSidebarView {
    /// 取り組みの 1 行。名前と属する Issue の件数を並べ、右クリックのメニューを付ける。
    private func initiativeRow(_ initiative: Initiative) -> some View {
        Label(initiative.name, systemImage: "target")
            .badge(initiativeIssueCount(initiative.id))
            .tag(SidebarItem.initiative(initiative.id))
            // マウスを乗せると説明を表示する。
            .help(initiative.body)
            .contextMenu {
                Button("取り組みを編集…") {
                    onEditInitiative(initiative)
                }
                Divider()
                Button("取り組みを削除…", role: .destructive) {
                    onDeleteInitiative(initiative)
                }
            }
    }
}

#Preview {
    @Previewable @State var selection: SidebarItem? = .allIssues
    let viewModel = BoardViewModel.sample()
    ProjectSidebarView(
        projects: viewModel.activeProjects,
        archivedProjects: viewModel.archivedProjects,
        allIssuesCount: viewModel.allIssuesCount,
        flaggedIssuesCount: viewModel.flaggedIssuesCount,
        selection: $selection,
        onAddProject: {},
        onEditProject: { _ in },
        onDeleteProject: { _ in },
        onMoveProjects: { _, _ in },
        onArchiveProject: { _ in },
        onUnarchiveProject: { _ in },
        initiatives: viewModel.initiatives,
        initiativeIssueCount: viewModel.visibleIssueCount(inInitiative:),
        onAddInitiative: {},
        onEditInitiative: { _ in },
        onDeleteInitiative: { _ in }
    )
        .frame(width: 220, height: 300)
}
