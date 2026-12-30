//
//  SidewaysLayout.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// 中身を右に 90 度回して、縦の細い場所に収める。回した後の幅と高さで場所を取る。
struct Sideways<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        SidewaysLayout {
            content
                .fixedSize()
                .rotationEffect(.degrees(90))
        }
    }
}

private struct SidewaysLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(.unspecified) ?? .zero
        return CGSize(width: size.height, height: size.width)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // 回転は中央を軸にするため、中央をそろえて置けば、回した後の形が場所に重なる。
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified)
    }
}
