//
//  LabelPicker.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// ラベルの札を並べ、押すたびに付け外しする。付けたラベルには印を付けて濃く表示する。
///
/// Issue の追加画面と詳細パネルで使う。ラベルが 1 つもなければ、どこで追加できるかを案内する。
struct LabelPicker: View {
    /// 選べるラベル。名前順に並べたものを渡す。
    let labels: [IssueLabel]

    @Binding var selection: Set<IssueLabel.ID>

    var body: some View {
        if labels.isEmpty {
            Text("ラベルはまだありません。サイドバーの「共通」▸「ラベル」で追加できます。")
                .font(.callout)
                .foregroundStyle(.secondary)
        } else {
            FlowLayout(spacing: 6) {
                ForEach(labels) { label in
                    chip(for: label)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func chip(for label: IssueLabel) -> some View {
        let isSelected = selection.contains(label.id)
        return Button {
            if isSelected {
                selection.remove(label.id)
            } else {
                selection.insert(label.id)
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(label.color.color)
                Text(label.name)
            }
            .font(.callout)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(label.color.color.opacity(isSelected ? 0.25 : 0.08), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
