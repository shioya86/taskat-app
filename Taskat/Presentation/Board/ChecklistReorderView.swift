//
//  ChecklistReorderView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// チェックリストの並べ替えの画面。シートとして表示する。
///
/// チェックリストは上から順に進めるため、並び順がそのまま取りかかる順番（優先度）になる。
/// 項目をドラッグして並べ替えると、すぐに保存する。
struct ChecklistReorderView: View {
    let viewModel: BoardViewModel
    let issueID: Issue.ID

    @Environment(\.dismiss) private var dismiss

    /// 並べ替えのたびに保存し、保存後の内容を表示するため、毎回 ViewModel から読む。
    private var items: [ChecklistItem] {
        viewModel.issues.first { $0.id == issueID }?.checklist ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS のシートでは .navigationTitle が表示されないため、見出しを自分で置く。
            VStack(alignment: .leading, spacing: 2) {
                Text("チェックリストの並べ替え")
                    .font(.title2.bold())
                Text("ドラッグして、取りかかる順に並べます。上にある項目から進めます。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(20)

            // 設定のフォームの中ではドラッグでの並べ替えが効かないため、List を使う。
            List {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    HStack {
                        Text("#\(index + 1)")
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 32, alignment: .trailing)
                        Image(systemName: item.isDone ? "checkmark.circle.fill" : (item.isCancelled ? "xmark.circle" : "circle"))
                            .foregroundStyle(item.isDone ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        Text(item.text)
                            .foregroundStyle(item.isDone ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                        Spacer()
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                }
                .onMove { offsets, destination in
                    viewModel.moveChecklistItems(in: issueID, fromOffsets: offsets, toOffset: destination)
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            .padding(.horizontal, 20)

            HStack {
                Spacer()
                Button("完了") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
        .frame(width: 460, height: 480)
    }
}
