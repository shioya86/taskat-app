//
//  BoardView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 選択中の項目のカンバン。ステータスの列を左から右へ並べる。
/// プロジェクトを開いているときは、列の上にプロジェクトの見出しを出す。
struct BoardView: View {
    let viewModel: BoardViewModel

    var body: some View {
        VStack(spacing: 0) {
            if let project = viewModel.selectedProject {
                ProjectHeaderView(project: project, viewModel: viewModel)
            }
            columns
        }
    }

    private var columns: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 16) {
                ForEach(viewModel.statuses) { status in
                    StatusColumnView(status: status, viewModel: viewModel)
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
