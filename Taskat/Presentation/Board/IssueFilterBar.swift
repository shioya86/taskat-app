//
//  IssueFilterBar.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// カンバンの上に置く、絞り込みの帯。絞り込んでいる間は、隠れている件数をいつも出す。
struct IssueFilterBar: View {
    @Bindable var viewModel: BoardViewModel

    @State private var isChoosingLabels = false

    var body: some View {
        // 幅が足りなければ、隠れている件数を次の行に送る。件数が途中で切れて、気付けなくなるのを防ぐため。
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                conditions
                status
            }
            VStack(alignment: .leading, spacing: 8) {
                conditions
                status
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .toggleStyle(.button)
        .font(.callout)
        .lineLimit(1)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var conditions: some View {
        HStack(spacing: 8) {
            Text("絞り込み")
                .foregroundStyle(.secondary)
            Toggle("優先度 高", isOn: $viewModel.issueFilter.isHighPriority)
            Toggle("期限が近い", isOn: $viewModel.issueFilter.isDueSoon)
            if viewModel.canFilterByLabel {
                labelButton
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        if viewModel.issueFilter.isActive {
            HStack(spacing: 8) {
                hiddenCount
                Button("すべて外す") {
                    viewModel.issueFilter = IssueFilter()
                }
            }
        }
    }

    /// ラベルを選ぶボタン。選んだラベルの名前を、ボタンに出す。
    private var labelButton: some View {
        let choices = viewModel.filterLabels
        let selected = choices.filter { viewModel.issueFilter.labelIDs.contains($0.id) }
        // 選んでいる間は、ほかのボタンと同じように押し込んだ見た目にする。
        return Toggle(isOn: Binding(get: { !selected.isEmpty }, set: { _ in isChoosingLabels = true })) {
            HStack(spacing: 4) {
                Text(selected.isEmpty ? "ラベル" : "ラベル：\(selected.map(viewModel.distinctName).joined(separator: "、"))")
                    .truncationMode(.tail)
                    .frame(maxWidth: 260)
                    .fixedSize(horizontal: true, vertical: false)
                Image(systemName: "chevron.down")
                    .font(.caption2.bold())
            }
        }
        .disabled(choices.isEmpty)
        .popover(isPresented: $isChoosingLabels, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                Text("選んだラベルのどれかが付いた Issue を表示します。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                LabelPicker(labels: choices, selection: $viewModel.issueFilter.labelIDs, name: viewModel.distinctName)
            }
            .padding()
            .frame(width: 320)
        }
    }

    /// 隠れている件数。隠れている中に急ぎのものがあれば、その件数も出す。
    private var hiddenCount: some View {
        let hidden = viewModel.hiddenIssues
        let deadlines = hidden.filter { !viewModel.isDone($0) }.flatMap { UrgentDeadline.all(in: $0) }
        return HStack(spacing: 6) {
            Text("\(hidden.count) 件を隠しています")
                .monospacedDigit()
            if !deadlines.isEmpty {
                Text("隠れた期限：")
                    .foregroundStyle(.secondary)
                UrgentCountText(deadlines: deadlines)
            }
        }
    }
}

#Preview {
    IssueFilterBar(viewModel: .sample())
        .frame(width: 900)
}
