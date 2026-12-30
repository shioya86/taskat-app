//
//  ProjectBoardsView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// 「すべて」と「すぐやる」の画面。プロジェクトごとのカンバンを縦に並べる。
///
/// 終わっていない Issue は、利用者がプロジェクトや列を畳んだときと、絞り込んだときのほかは、すべて出す。
struct ProjectBoardsView: View {
    let viewModel: BoardViewModel

    /// 畳んだプロジェクトと、畳んだ列。「すべて」で畳んだものが「すぐやる」で隠れないよう、別々に覚える。
    @AppStorage private var collapsedProjects: CollapsedState
    @AppStorage private var collapsedColumns: CollapsedState

    /// 開いている、Issue のないプロジェクト。Issue のないプロジェクトは、初めは畳んでおく。
    @State private var openedEmptyIDs: Set<Project.ID> = []

    @State private var width: CGFloat = 0

    private static let columnSpacing: CGFloat = 12
    private static let padding: CGFloat = 16

    init(viewModel: BoardViewModel) {
        self.viewModel = viewModel
        let scope = viewModel.selectedItem == .flagged ? "flagged" : "all"
        _collapsedProjects = AppStorage(wrappedValue: CollapsedState(), "collapsedProjects.\(scope)")
        _collapsedColumns = AppStorage(wrappedValue: CollapsedState(), "collapsedColumns.\(scope)")
    }

    var body: some View {
        let boards = viewModel.projectBoards
        if boards.isEmpty {
            emptyMessage
        } else {
            boardList(boards)
        }
    }

    private func boardList(_ boards: [ProjectBoard]) -> some View {
        let deadlines = viewModel.urgentDeadlines
        return ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                if !deadlines.isEmpty {
                    UrgentSection(deadlines: deadlines, viewModel: viewModel)
                }
                if boards.count > 1 {
                    collapseAllButton(boards)
                }
                ForEach(boards) { board in
                    section(board)
                }
            }
            .padding(Self.padding)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var emptyMessage: some View {
        ContentUnavailableView {
            Label {
                Text(viewModel.selectedItem == .flagged ? "「すぐやる」の Issue はありません" : "プロジェクトはまだありません")
            } icon: {
                MuscatBerryImage()
            }
        } description: {
            Text(viewModel.selectedItem == .flagged
                ? "カードの右上の旗を押すと、ここに並びます。"
                : "サイドバーの「プロジェクト」の「＋」で作ると、ここにカンバンが並びます。")
        }
        // 残りの高さいっぱいに広げる。広げないと、ページの背景が案内文の高さに縮むため。
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 畳む

    private func isCollapsed(_ board: ProjectBoard) -> Bool {
        board.isEmpty ? !openedEmptyIDs.contains(board.id) : collapsedProjects.contains(board.id.uuidString)
    }

    private func setCollapsed(_ collapsed: Bool, _ boards: [ProjectBoard]) {
        var state = collapsedProjects
        state.removeMissing(projects: viewModel.projects, statuses: [])
        for board in boards {
            if !board.isEmpty {
                state.set(board.id.uuidString, collapsed: collapsed)
            } else if collapsed {
                openedEmptyIDs.remove(board.id)
            } else {
                openedEmptyIDs.insert(board.id)
            }
        }
        collapsedProjects = state
    }

    private func setCollapsed(_ collapsed: Bool, columnKey: String) {
        var state = collapsedColumns
        state.removeMissing(projects: viewModel.projects, statuses: viewModel.allStatuses)
        state.set(columnKey, collapsed: collapsed)
        withAnimation { collapsedColumns = state }
    }

    /// すべてを一度に畳むか開くボタン。Issue のあるプロジェクトが 1 つでも開いていれば、畳むボタンにする。
    private func collapseAllButton(_ boards: [ProjectBoard]) -> some View {
        let filled = boards.filter { !$0.isEmpty }
        let hasOpen = filled.contains { !isCollapsed($0) }
        return Button(
            hasOpen ? "すべて畳む" : "すべて開く",
            systemImage: hasOpen ? "rectangle.compress.vertical" : "rectangle.expand.vertical"
        ) {
            withAnimation { setCollapsed(hasOpen, hasOpen ? boards : filled) }
        }
        .controlSize(.small)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    // MARK: - プロジェクト

    private func section(_ board: ProjectBoard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            header(board)
            if !isCollapsed(board) {
                columns(board)
            }
        }
    }

    /// プロジェクトの名前。押すと開閉する。畳んでいるときは、列ごとの件数と、急ぎの件数も出す。
    private func header(_ board: ProjectBoard) -> some View {
        let collapsed = isCollapsed(board)
        return Button {
            withAnimation { setCollapsed(!collapsed, [board]) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(collapsed ? 0 : 90))
                board.project.iconImage
                Text(board.project.name)
                    .font(.headline)
                    .lineLimit(1)
                Text(board.project.key.rawValue)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                if collapsed {
                    summary(board)
                        .padding(.leading, 8)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .background(.background.opacity(collapsed ? 0.7 : 0), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityHint(collapsed ? "開く" : "畳む")
    }

    private func summary(_ board: ProjectBoard) -> some View {
        HStack(spacing: 12) {
            if board.isEmpty {
                Text(viewModel.issueFilter.isActive ? "条件に合う Issue なし" : "Issue なし")
            }
            ForEach(board.groups.filter { !$0.issues.isEmpty }, id: \.status.id) { group in
                Text("\(group.status.name) \(group.issues.count)")
            }
            UrgentCountText(deadlines: board.deadlines)
        }
        .font(.callout.monospacedDigit())
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    /// プロジェクトの列。開いている列の数に合わせて幅を縮め、なるべく横にスクロールせずに全部の列が見えるようにする。
    private func columns(_ board: ProjectBoard) -> some View {
        let count = CGFloat(board.groups.count)
        let openCount = CGFloat(board.groups.count { !collapsedColumns.contains(CollapsedState.columnKey($0)) })
        let available = width - Self.padding * 2 - Self.columnSpacing * (count - 1)
            - StatusColumnView.collapsedWidth * (count - openCount)
        let columnWidth = min(max(available / max(openCount, 1), 200), 300)
        return ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: Self.columnSpacing) {
                ForEach(board.groups, id: \.status.id) { group in
                    let key = CollapsedState.columnKey(group)
                    StatusColumnView(
                        group: group,
                        viewModel: viewModel,
                        width: columnWidth,
                        fillsHeight: false,
                        isCollapsed: collapsedColumns.contains(key),
                        onSetCollapsed: { setCollapsed($0, columnKey: key) }
                    )
                }
            }
            // どの列も、一番長い列の高さにそろえる。短い列の余白にも落とせるようにするため。
            .fixedSize(horizontal: false, vertical: true)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}

#Preview {
    ProjectBoardsView(viewModel: .sample())
        .frame(width: 1000, height: 700)
}
