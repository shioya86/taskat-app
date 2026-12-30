//
//  TimelineCallout.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// タイムラインの点から引き出す、項目の説明。
struct TimelineCallout: Identifiable {
    let id = UUID()

    /// 引き出す元の点の位置。方眼を表示している範囲の左上から数える。
    let anchor: CGPoint

    let day: Date

    /// 期限がこの日の、未完了の項目の文。
    let texts: [String]

    /// ポインタが離れて、消えるアニメーションをしているか。
    var isClosing = false
}

/// 点から斜めに線を引き出し、横線の上に項目の文を出す。出るときは線、文の順に現れ、消えるときは逆の順にたどって消える。
///
/// 端に近い点では、画面に収まるように左や下へ引き出す。
struct TimelineCalloutView: View {
    let callout: TimelineCallout

    /// 収める範囲。見出しと名前の列に隠れる部分は除いて渡す。
    let bounds: CGRect

    /// 消え終わったときに呼ぶ。
    let onClosed: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var textSize: CGSize = .zero
    @State private var lineProgress: CGFloat = 0
    @State private var textProgress: CGFloat = 0

    /// 斜めの線の、横と縦の長さ。
    private static let reach: CGFloat = 20
    private static let ringRadius: CGFloat = 8
    private static let maxTextWidth: CGFloat = 280

    var body: some View {
        let toRight = callout.anchor.x + Self.reach + textSize.width <= bounds.maxX
        let toTop = callout.anchor.y - Self.reach - textSize.height >= bounds.minY
        let elbow = CGPoint(
            x: callout.anchor.x + (toRight ? Self.reach : -Self.reach),
            y: callout.anchor.y + (toTop ? -Self.reach : Self.reach)
        )
        ZStack(alignment: .topLeading) {
            message
                .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                    // 線の長さは文の幅で決まるため、大きさがわかってから出し始める。
                    let isFirst = textSize == .zero
                    textSize = size
                    if isFirst, !callout.isClosing {
                        open()
                    }
                }
                // 文は、線の伸びる向きに合わせて、曲がり角の側から現れる。
                .mask {
                    Rectangle()
                        .scaleEffect(x: textProgress, anchor: toRight ? .leading : .trailing)
                }
                .opacity(textProgress)
                // 長い文はこの幅で折り返す。短い文では、背景と線を文の幅に合わせる。
                .frame(width: Self.maxTextWidth, alignment: .topLeading)
                .offset(x: toRight ? elbow.x : elbow.x - textSize.width, y: toTop ? elbow.y - textSize.height : elbow.y)
            Circle()
                .trim(from: 0, to: lineProgress)
                .stroke(color, lineWidth: 1.5)
                .frame(width: Self.ringRadius * 2, height: Self.ringRadius * 2)
                .rotationEffect(.degrees(-45))
                .offset(x: callout.anchor.x - Self.ringRadius, y: callout.anchor.y - Self.ringRadius)
            Path { path in
                // 点を囲む輪の外側から始める。
                let edge = Self.ringRadius / 2.0.squareRoot()
                path.move(to: CGPoint(
                    x: callout.anchor.x + (toRight ? edge : -edge),
                    y: callout.anchor.y + (toTop ? -edge : edge)
                ))
                path.addLine(to: elbow)
                path.addLine(to: CGPoint(x: elbow.x + (toRight ? textSize.width : -textSize.width), y: elbow.y))
            }
            .trim(from: 0, to: lineProgress)
            .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .shadow(color: color.opacity(0.5), radius: 4)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: callout.isClosing) { _, isClosing in
            if isClosing {
                close()
            }
        }
    }

    private var message: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(callout.day.shortDueDateText)
                    .foregroundStyle(.secondary)
                RemainingDaysText(dueDate: callout.day)
            }
            .font(.caption.bold().monospacedDigit())
            ForEach(Array(callout.texts.enumerated()), id: \.offset) { _, text in
                Text(text)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .fixedSize(horizontal: false, vertical: true)
        // 後ろの帯や方眼と重なっても読めるようにする。
        .background(.background.opacity(0.92))
    }

    private var color: Color {
        DueStatus(dueDate: callout.day).dotColor
    }

    private func open() {
        guard !reduceMotion else {
            lineProgress = 1
            withAnimation(.easeOut(duration: 0.15)) { textProgress = 1 }
            return
        }
        withAnimation(.easeOut(duration: 0.28)) { lineProgress = 1 }
        withAnimation(.easeOut(duration: 0.22).delay(0.16)) { textProgress = 1 }
    }

    private func close() {
        withAnimation(.easeIn(duration: 0.14)) { textProgress = 0 }
        withAnimation(.easeIn(duration: 0.2).delay(reduceMotion ? 0 : 0.08), completionCriteria: .logicallyComplete) {
            lineProgress = 0
        } completion: {
            onClosed()
        }
    }
}

extension DueStatus {
    /// タイムラインの点の色。3 日以内は橙、過ぎたら赤、それより先は灰色にする。
    var dotColor: Color {
        switch self {
        case .overdue: .red
        case .soon: .orange
        case .later: .gray
        }
    }
}
