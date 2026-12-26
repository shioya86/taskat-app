//
//  PaletteColorPicker.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 8 色の丸を横に並べ、選んだ色を枠で囲む。ラベルとプロジェクトの画面で使う。
struct PaletteColorPicker: View {
    @Binding var selection: PaletteColor

    var body: some View {
        HStack(spacing: 10) {
            ForEach(PaletteColor.allCases, id: \.self) { option in
                Button {
                    selection = option
                } label: {
                    Circle()
                        .fill(option.color)
                        .frame(width: 20, height: 20)
                        .padding(3)
                        .overlay {
                            if option == selection {
                                Circle().strokeBorder(.primary, lineWidth: 2)
                            }
                        }
                }
                .buttonStyle(.plain)
                .help(option.title)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(option == selection ? .isSelected : [])
            }
        }
    }
}

/// 12 種類のアイコンを 6 列で並べ、選んだアイコンを色付きの角丸で囲む。プロジェクトの画面で使う。
struct ProjectIconPicker: View {
    @Binding var selection: ProjectIcon

    /// 選んだアイコンの色。プロジェクトの色を渡す。
    let color: PaletteColor

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(36), spacing: 8), count: 6), alignment: .leading, spacing: 8) {
            ForEach(ProjectIcon.allCases, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    Image(systemName: option.systemImage)
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(color.color) : AnyShapeStyle(.secondary))
                        .frame(width: 36, height: 32)
                        .background(
                            isSelected ? AnyShapeStyle(color.color.opacity(0.15)) : AnyShapeStyle(.clear),
                            in: RoundedRectangle(cornerRadius: 6)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help(option.title)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
