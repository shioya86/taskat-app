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

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 16) {
                ForEach(viewModel.statuses) { status in
                    StatusColumnView(
                        status: status,
                        issues: viewModel.issues(in: status),
                        selectedIssueID: viewModel.selectedIssueID,
                        onSelect: { viewModel.toggleSelection(of: $0) }
                    )
                }
            }
            .padding()
        }
    }
}

#Preview {
    BoardView(viewModel: .sample())
        .frame(width: 900, height: 500)
}
