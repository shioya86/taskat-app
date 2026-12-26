//
//  LabelChip.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// ラベルの札。色の丸と名前を、ラベルの色を薄く敷いた角丸の中に表示する。
///
/// 文字はラベルの色ではなく標準の文字色にする。黄色のような明るい色でも読めるようにするため。
struct LabelChip: View {
    let label: IssueLabel

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(label.color.color)
                .frame(width: 6, height: 6)
            Text(label.name)
                .lineLimit(1)
        }
        .font(.caption2)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(label.color.color.opacity(0.15), in: Capsule())
    }
}

/// ラベルの札を、幅に合わせて折り返しながら並べる。ラベルがなければ何も表示しない。
struct LabelChipList: View {
    let labels: [IssueLabel]

    var body: some View {
        if !labels.isEmpty {
            FlowLayout(spacing: 4) {
                ForEach(labels) { label in
                    LabelChip(label: label)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("ラベル：\(labels.map(\.name).joined(separator: "、"))")
        }
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    LabelChipList(labels: viewModel.labels)
        .frame(width: 200)
        .padding()
}
