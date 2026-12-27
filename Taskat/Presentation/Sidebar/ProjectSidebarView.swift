//
//  ProjectSidebarView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// サイドバー。全 Issue を対象にした項目、取り組みの一覧への項目、プロジェクトの一覧を表示する。選んだ項目が `selection` に入る。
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

    /// 取り組みの数。
    let initiativeCount: Int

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

            // 取り組みは Issue の絞り込みではないため、「Issue」とは別の区切りにする。
            Section("取り組み") {
                Label("すべての取り組み", systemImage: "target")
                    .badge(initiativeCount)
                    .tag(SidebarItem.initiatives)
                Label("レポート", systemImage: "doc.text.magnifyingglass")
                    .tag(SidebarItem.report)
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

            if !archivedProjects.isEmpty {
                Section("アーカイブ済み", isExpanded: $showsArchived) {
                    ForEach(archivedProjects) { project in
                        projectRow(project)
                    }
                }
            }

            // ステータスとラベルは、すべてのプロジェクトに共通のため、プロジェクトの外の区切りに置く。
            Section("共通") {
                Label("ステータス", systemImage: "rectangle.split.3x1")
                    .tag(SidebarItem.statuses)
                Label("ラベル", systemImage: "tag")
                    .tag(SidebarItem.labels)
            }
        }
        // macOS 26 の、スクロールする内容の端に置くバーとして配置する。
        // リストの内容がバーの下に隠れるとき、OS 標準のぼかしがかかる。
        // 一番上に、アプリの印（マスカットの粒の絵とアプリの名前）と版番号を置く。
        .safeAreaBar(edge: .top, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                MuscatBerryImage(size: 26)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
                Text(verbatim: "Taskat")
                    .font(.title3.weight(.semibold))
                Text(verbatim: appVersion)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .help("Taskat の版")
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .accessibilityElement(children: .combine)
        }
        .safeAreaBar(edge: .bottom, spacing: 0) {
            UserProfileView()
        }
    }
}

extension ProjectSidebarView {
    /// アプリの版番号（例：1.0.0）。
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    /// プロジェクトの 1 行。アイコン、名前、キーを並べ、右クリックのメニューを付ける。
    /// 右クリックのメニューは近道で、同じ操作はプロジェクトを選んだときのツールバーの「…」からもできる。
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
        initiativeCount: viewModel.sortedInitiatives.count
    )
        .frame(width: 220, height: 300)
}
