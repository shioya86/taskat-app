//
//  LabelPicker.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// ラベルの札を並べ、押すたびに付け外しする。付けたラベルには印を付けて濃く表示する。
///
/// Issue の追加画面、詳細パネル、カンバンの絞り込みで使う。追加画面と詳細パネルでは、足りないラベルは、「ラベルを追加」でその場で作れる。
struct LabelPicker: View {
    /// 選べるラベル。Issue のプロジェクトで使えるものだけを、名前順に並べたものを渡す。
    let labels: [IssueLabel]

    @Binding var selection: Set<IssueLabel.ID>

    /// 「ラベルを追加」が押されたときに呼ぶ。渡さなければ、「ラベルを追加」を出さない。
    var onAdd: (() -> Void)?

    /// ラベルの名前の出し方。別々のプロジェクトのラベルを並べるときに、見分けられる名前を渡す。
    var name: (IssueLabel) -> String = { $0.name }

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(labels) { label in
                chip(for: label)
            }
            if let onAdd {
                Button(action: onAdd) {
                    Label("ラベルを追加", systemImage: "plus")
                        .font(.callout)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                Text(name(label))
            }
            .font(.callout)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(label.color.color.opacity(isSelected ? 0.25 : 0.08), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(label.body)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
