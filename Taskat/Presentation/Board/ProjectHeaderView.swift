//
//  ProjectHeaderView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/28.
//

import SwiftUI

/// プロジェクトを開いたときに、カンバンの上に出す見出し。
///
/// アイコン、名前、キー、説明、リンク、Issue の件数を並べ、右端に編集のボタンを置く。アーカイブと削除は、編集の画面の中にある。
/// 操作を対象のプロジェクトのすぐそばに置き、何に効くのかがわかるようにする。
struct ProjectHeaderView: View {
    let project: Project
    let viewModel: BoardViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                project.iconImage
                    .font(.title2)
                Text(project.name)
                    .font(.title2.bold())
                Text(project.key.rawValue)
                    .font(.callout.monospaced())
                    .foregroundStyle(.secondary)
                if project.isArchived {
                    Label("アーカイブ済み", systemImage: "archivebox")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                actions
            }

            if !description.isEmpty {
                Text(description)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: 720, alignment: .leading)
                    .help(project.body)
            }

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

            counts
        }
        .padding(.horizontal, 24)
        .padding(.top, 16)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 説明の前後の空白を除いたもの。空なら説明の行を出さない。
    private var description: String {
        project.body.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 右端の操作。アーカイブと削除も、編集の画面の中にある。
    private var actions: some View {
        Button("編集") {
            viewModel.editingProject = project
        }
        .help("名前、説明、リンクなどの変更、アーカイブ、削除")
    }

    /// カテゴリごとの Issue の件数と、期限切れの件数。
    private var counts: some View {
        let issues = viewModel.issues.filter { $0.projectID == project.id }
        let categories = issues.compactMap { viewModel.status(of: $0)?.category }
        let overdue = issues.filter { issue in
            viewModel.status(of: issue).map { issue.isOverdue(statusCategory: $0.category) } ?? false
        }.count
        return HStack(spacing: 16) {
            countLabel("未着手", categories.count { $0 == .todo })
            countLabel("進行中", categories.count { $0 == .inProgress })
            countLabel("完了", categories.count { $0 == .done })
            if overdue > 0 {
                countLabel("期限切れ", overdue)
                    .foregroundStyle(.red)
            }
        }
        .font(.callout)
    }

    private func countLabel(_ title: String, _ count: Int) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .foregroundStyle(.secondary)
            Text("\(count)")
                .monospacedDigit()
                .fontWeight(.semibold)
        }
    }
}
