//
//  TimelineParts.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

// ガントチャートの部品。1 日を 1 マスにした方眼、日付の見出し、帯を描く。

// MARK: - 方眼

/// 方眼の寸法。1 日を 1 マスとして、日付を横の位置に変える。
struct TimelineGrid {
    /// 1 日の幅。
    let dayWidth: CGFloat = 28

    /// 方眼の左端の日。
    let start: Date

    /// 方眼に並べる日。
    let days: [Date]

    init(range: ClosedRange<Date>) {
        let calendar = Calendar.current
        start = range.lowerBound
        let count = (calendar.dateComponents([.day], from: range.lowerBound, to: range.upperBound).day ?? 0) + 1
        days = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: range.lowerBound) }
    }

    var totalWidth: CGFloat {
        CGFloat(days.count) * dayWidth
    }

    /// 日付のマスの左端。
    func x(of date: Date) -> CGFloat {
        let calendar = Calendar.current
        let index = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
        return CGFloat(index) * dayWidth
    }

    /// 帯の幅。始まりの日から終わりの日まで、両端のマスを含める。
    func width(of span: TimelineSpan) -> CGFloat {
        x(of: span.end) - x(of: span.start) + dayWidth
    }
}

/// 日付の見出し。上から月、日、曜日の 3 段。土日は薄く塗り、今日は赤くする。
///
/// 月の名前は、その月が見えている間は左端に残し、次の月が来たら押し出して入れ替える。
struct TimelineHeader: View {
    let grid: TimelineGrid

    /// 見えている範囲の左端の位置（方眼の中の位置）。
    let visibleMinX: CGFloat

    /// 月の名前の欄の幅。
    private let monthLabelWidth: CGFloat = 90

    /// 月の段の高さ。
    private static let monthRowHeight: CGFloat = 24

    /// 日付の段（日にちと曜日）の高さ。
    private static let dayRowHeight: CGFloat = 40

    /// 見出し全体の高さ。
    static var height: CGFloat {
        monthRowHeight + dayRowHeight
    }

    var body: some View {
        let calendar = Calendar.current
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                ForEach(months, id: \.firstIndex) { month in
                    // 月の始まりが見える範囲より左にあれば、見える範囲の左端に寄せる。ただし、その月の終わりを越えない。
                    let startX = CGFloat(month.firstIndex) * grid.dayWidth
                    let endX = CGFloat(month.firstIndex + month.dayCount) * grid.dayWidth
                    let x = max(min(max(startX, visibleMinX), endX - monthLabelWidth), startX)
                    Text(verbatim: "\(month.year)年\(month.month)月")
                        .font(.caption.bold())
                        .fixedSize()
                        .offset(x: x + 4)
                }
            }
            .frame(width: grid.totalWidth, height: Self.monthRowHeight, alignment: .leading)

            HStack(spacing: 0) {
                ForEach(grid.days, id: \.self) { day in
                    let parts = calendar.dateComponents([.day, .weekday], from: day)
                    let isToday = calendar.isDateInToday(day)
                    VStack(spacing: 1) {
                        Text(verbatim: "\(parts.day ?? 0)")
                            .font(.caption.monospacedDigit())
                            .fontWeight(isToday ? .bold : .regular)
                        Text(weekdaySymbol(parts.weekday ?? 1))
                            .font(.caption2)
                    }
                    .foregroundStyle(isToday ? AnyShapeStyle(.white) : AnyShapeStyle(weekdayStyle(parts.weekday ?? 1)))
                    .frame(width: grid.dayWidth - 2, height: Self.dayRowHeight - 4)
                    .background(isToday ? AnyShapeStyle(.red) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 5))
                    .frame(width: grid.dayWidth, height: Self.dayRowHeight)
                }
            }
        }
        .frame(width: grid.totalWidth, height: Self.height, alignment: .topLeading)
    }

    /// 方眼に入っている月。最初の日の位置と日数を持つ。
    private var months: [(year: Int, month: Int, firstIndex: Int, dayCount: Int)] {
        let calendar = Calendar.current
        var result: [(year: Int, month: Int, firstIndex: Int, dayCount: Int)] = []
        for (index, day) in grid.days.enumerated() {
            let parts = calendar.dateComponents([.year, .month], from: day)
            if let last = result.last, last.year == parts.year, last.month == parts.month {
                result[result.count - 1].dayCount += 1
            } else {
                result.append((parts.year ?? 0, parts.month ?? 0, index, 1))
            }
        }
        return result
    }

    private func weekdaySymbol(_ weekday: Int) -> String {
        ["日", "月", "火", "水", "木", "金", "土"][(weekday - 1) % 7]
    }

    private func weekdayStyle(_ weekday: Int) -> AnyShapeStyle {
        weekday == 1 || weekday == 7 ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary)
    }
}

/// 方眼の背景。日ごとの縦線を引き、土日の列を薄く塗り、今日の列を赤く塗る。月の初めの線は濃くする。
struct GridBackground: View {
    let grid: TimelineGrid

    var body: some View {
        Canvas { context, size in
            let calendar = Calendar.current
            for (index, day) in grid.days.enumerated() {
                let x = CGFloat(index) * grid.dayWidth
                let column = CGRect(x: x, y: 0, width: grid.dayWidth, height: size.height)
                if calendar.isDateInToday(day) {
                    context.fill(Path(column), with: .color(.red.opacity(0.12)))
                } else if calendar.isDateInWeekend(day) {
                    context.fill(Path(column), with: .color(.secondary.opacity(0.08)))
                }
                let isMonthStart = calendar.component(.day, from: day) == 1
                var line = Path()
                line.move(to: CGPoint(x: x, y: 0))
                line.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(line, with: .color(.secondary.opacity(isMonthStart ? 0.5 : 0.15)), lineWidth: isMonthStart ? 1 : 0.5)
            }
        }
    }
}

/// 帯。`fraction` を渡すと、その割合だけ濃く塗る。終わりが決まっていなければ、右端をぼかす。
struct TimelineBar: View {
    let minX: CGFloat
    let width: CGFloat
    let height: CGFloat
    let color: Color
    let fraction: Double?
    let isOpenEnded: Bool

    var body: some View {
        GeometryReader { geometry in
            let shape = RoundedRectangle(cornerRadius: 4)
            ZStack(alignment: .leading) {
                if let fraction {
                    shape.fill(color.opacity(0.25))
                    Rectangle().fill(color)
                        .frame(width: width * fraction)
                } else {
                    shape.fill(color.opacity(0.85))
                }
            }
            .frame(width: width, height: height)
            .clipShape(shape)
            // 終わりが決まっていない帯は、右に向かって薄くする。
            .mask {
                LinearGradient(
                    stops: isOpenEnded
                        ? [.init(color: .black, location: 0), .init(color: .black, location: 0.6), .init(color: .black.opacity(0.15), location: 1)]
                        : [.init(color: .black, location: 0), .init(color: .black, location: 1)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
            .offset(x: minX, y: (geometry.size.height - height) / 2)
        }
    }
}
