//
//  FlaggedIcon.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 「すぐやる」の印。オレンジの旗のまわりに、波紋がふわっと広がっては消える動きを繰り返す。
///
/// 波紋は旗の後ろに重ねて描き、周りの配置には影響しない。
/// 動きの段階は時刻から決めるため、画面に出ているすべての印が同じ拍子で揺れる。
/// アクセシビリティの「視差効果を減らす」がオンなら、動かさずに旗だけを表示する。
/// 説明（`help` や読み上げの名前）は、使う側で付ける。ボタンにするかどうかで文言が変わるため。
struct FlaggedIcon: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 波紋が 1 つ広がりきるまでの秒数。
    private static let period: Double = 2.4

    var body: some View {
        Image(systemName: "flag.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.orange)
            .background {
                if !reduceMotion {
                    ripples
                }
            }
    }

    /// 半周期ずらした 2 つの波紋。
    private var ripples: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            ZStack {
                ripple(progress: (time / Self.period).truncatingRemainder(dividingBy: 1))
                ripple(progress: (time / Self.period + 0.5).truncatingRemainder(dividingBy: 1))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// `progress` が 0 から 1 に進むにつれて、大きくなりながら薄くなる輪。
    private func ripple(progress: Double) -> some View {
        Circle()
            .fill(.orange.opacity(0.35 * (1 - progress)))
            .frame(width: 18, height: 18)
            .scaleEffect(0.6 + 1.6 * progress)
    }
}

#Preview {
    HStack(spacing: 24) {
        FlaggedIcon()
        Text("WORK-12")
            .font(.caption.monospaced())
    }
    .padding(40)
}
