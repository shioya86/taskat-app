//
//  BoardView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 選択中のプロジェクトのカンバン。ステータスの列を左から右へ並べる。
struct BoardView: View {
    let viewModel: BoardViewModel

    /// 畳んだ列。「すべて」や「すぐやる」とは別に覚える。
    @AppStorage("collapsedColumns.project") private var collapsedColumns = CollapsedState()

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 16) {
                ForEach(viewModel.projectBoards.first?.groups ?? [], id: \.status.id) { group in
                    let key = CollapsedState.columnKey(group)
                    StatusColumnView(
                        group: group,
                        viewModel: viewModel,
                        isCollapsed: collapsedColumns.contains(key),
                        onSetCollapsed: { setCollapsed(key, $0) }
                    )
                }
            }
            .padding()
        }
    }

    private func setCollapsed(_ key: String, _ collapsed: Bool) {
        var state = collapsedColumns
        state.removeMissing(projects: viewModel.projects, statuses: viewModel.allStatuses)
        state.set(key, collapsed: collapsed)
        withAnimation { collapsedColumns = state }
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    viewModel.selectedItem = .project(viewModel.projects[0].id)
    return BoardView(viewModel: viewModel)
        .frame(width: 900, height: 500)
}
