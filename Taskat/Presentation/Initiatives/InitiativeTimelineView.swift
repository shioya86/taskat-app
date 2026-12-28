//
//  InitiativeTimelineView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// 取り組みのガントチャート。サイドバーで「すべての取り組み」を選んだときに、カンバンの代わりに表示する。
///
/// 1 日を 1 マスにした方眼の上に、取り組みと Issue の帯を描く。左に名前の列、上に日付の見出しを置き、どちらもスクロールしても動かさない。
/// 取り組みの帯は進み具合の割合だけ塗り、目標の日付は旗の印、今日は赤い列で示す。
/// 取り組みの名前を押すと開き、その下に Issue ごとの帯を並べる。Issue を押すと、詳細パネルを開く。
/// アーカイブした取り組みは、一番下の「アーカイブ済み」の区切りを開いたときだけ並べる。
struct InitiativeTimelineView: View {
    let viewModel: BoardViewModel

    /// 開いている取り組み。
    @State private var expandedIDs: Set<Initiative.ID> = []

    /// 「アーカイブ済み」の区切りを開いているか。
    @State private var isShowingArchived = false

    /// 方眼のスクロールの位置。見出しと名前の列を、スクロールしても動かないように見せるために使う。
    @State private var scrollOffset: CGPoint = .zero
    @State private var scrollPosition = ScrollPosition()

    private let labelWidth: CGFloat = 260
    private let headerHeight: CGFloat = TimelineHeader.height

    var body: some View {
        if viewModel.initiatives.isEmpty {
            ContentUnavailableView {
                Label {
                    Text("取り組みはまだありません")
                } icon: {
                    MuscatBerryImage()
                }
            } description: {
                Text("取り組みは、Issue がつながる成果をまとめる入れ物です。Issue は、詳細パネルで取り組みに入れられます。")
            } actions: {
                Button("新しい取り組み") {
                    viewModel.isAddingInitiative = true
                }
            }
        } else {
            chart
        }
    }

    /// 見出し、名前の列、方眼を、1 つのスクロールの中に置く。
    ///
    /// 背景は、ツールバーの下の余白に広げない。広げると、ツールバーの帯がこの画面の部分だけ違う色になるため。
    ///
    /// 見出しと名前の列は、方眼と同じ長さがあるため、スクロールの外に置くと画面全体の配置がその長さに引っ張られる。
    /// そこでスクロールの中に置き、スクロールした分だけ逆にずらして、固定されているように見せる。
    private var chart: some View {
        let grid = TimelineGrid(range: timelineRange)
        let rows = self.rows
        // 引っ張って端を越えたときに、見出しや名前の列が離れないよう、ずらす量は 0 以上にする。
        let pinX = max(scrollOffset.x, 0)
        let pinY = max(scrollOffset.y, 0)
        return GeometryReader { viewport in
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    // 方眼と帯。
                    VStack(spacing: 0) {
                        ForEach(rows) { row in
                            bars(of: row, grid: grid)
                                .frame(width: grid.totalWidth, height: row.height)
                                .overlay(alignment: .bottom) { rowSeparator }
                        }
                    }
                    .frame(width: grid.totalWidth, alignment: .top)
                    .frame(minHeight: max(viewport.size.height - headerHeight, 0), alignment: .top)
                    .background(GridBackground(grid: grid))
                    .padding(.leading, labelWidth)
                    .padding(.top, headerHeight)

                    // 名前の列。横にスクロールしても左端に残す。
                    VStack(spacing: 0) {
                        ForEach(rows) { row in
                            label(of: row)
                                .frame(width: labelWidth, height: row.height)
                                .overlay(alignment: .bottom) { rowSeparator }
                        }
                    }
                    .frame(width: labelWidth, alignment: .top)
                    .frame(minHeight: max(viewport.size.height - headerHeight, 0), alignment: .top)
                    .background(.background, ignoresSafeAreaEdges: [])
                    .overlay(alignment: .trailing) { columnSeparator }
                    .padding(.top, headerHeight)
                    .offset(x: pinX)

                    // 日付の見出し。縦にスクロールしても上端に残す。
                    TimelineHeader(grid: grid, visibleMinX: pinX)
                        .frame(width: grid.totalWidth, height: headerHeight)
                        .clipped()
                        .background(.background, ignoresSafeAreaEdges: [])
                        .overlay(alignment: .bottom) { rowSeparator }
                        .padding(.leading, labelWidth)
                        .offset(y: pinY)

                    // 左上の角。どちらにスクロールしても残す。
                    Text("取り組み")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .padding(.leading, 12)
                        .frame(width: labelWidth, height: headerHeight, alignment: .leading)
                        .background(.background, ignoresSafeAreaEdges: [])
                        .overlay(alignment: .bottom) { rowSeparator }
                        .overlay(alignment: .trailing) { columnSeparator }
                        .offset(x: pinX, y: pinY)
                }
                .frame(minWidth: viewport.size.width, minHeight: viewport.size.height, alignment: .topLeading)
            }
            .scrollPosition($scrollPosition)
            // サイドバーやツールバーの下に広がる分の余白（contentInsets）は、スクロールの位置に含まれる。
            // 余白を足して、中身の左上から数えたスクロールの量にする。
            .onScrollGeometryChange(for: CGPoint.self) { geometry in
                CGPoint(
                    x: geometry.contentOffset.x + geometry.contentInsets.leading,
                    y: geometry.contentOffset.y + geometry.contentInsets.top
                )
            } action: { _, offset in
                scrollOffset = offset
            }
            .onAppear {
                // 今日の 1 週間前が、名前の列のすぐ右に来るようにする。
                scrollPosition.scrollTo(x: max(grid.x(of: .now) - 7 * grid.dayWidth, 0))
            }
        }
        .background(.background, ignoresSafeAreaEdges: [])
    }

    private var columnSeparator: some View {
        Rectangle()
            .fill(.separator)
            .frame(width: 0.5)
    }

    private var rowSeparator: some View {
        Rectangle()
            .fill(.separator)
            .frame(height: 0.5)
    }

    // MARK: - 行

    /// 上から順に並べる行。開いている取り組みの下には、その Issue の行を入れる。
    /// アーカイブした取り組みがあれば、最後に「アーカイブ済み」の区切りを置き、開いていればその下に並べる。
    private var rows: [TimelineRow] {
        var rows = viewModel.sortedInitiatives.flatMap(rows(of:))
        // 追加のボタンは、アーカイブしていない取り組みの末尾に置く。追加した取り組みが入る場所のため。
        rows.append(.addInitiative)
        let archived = viewModel.archivedInitiatives
        if !archived.isEmpty {
            rows.append(.archivedHeader(count: archived.count))
            if isShowingArchived {
                rows += archived.flatMap(rows(of:))
            }
        }
        return rows
    }

    private func rows(of initiative: Initiative) -> [TimelineRow] {
        var rows = [TimelineRow.initiative(initiative)]
        if expandedIDs.contains(initiative.id) {
            rows += (viewModel.remainingIssues(in: initiative) + viewModel.completedIssues(in: initiative)).map(TimelineRow.issue)
        }
        return rows
    }

    /// ガントチャートに並べている取り組み。
    private var visibleInitiatives: [Initiative] {
        viewModel.sortedInitiatives + (isShowingArchived ? viewModel.archivedInitiatives : [])
    }

    @ViewBuilder
    private func label(of row: TimelineRow) -> some View {
        switch row {
        case .initiative(let initiative): initiativeLabel(initiative)
        case .issue(let issue): issueLabel(issue)
        case .archivedHeader(let count): archivedHeaderLabel(count: count)
        case .addInitiative: addInitiativeLabel
        }
    }

    @ViewBuilder
    private func bars(of row: TimelineRow, grid: TimelineGrid) -> some View {
        switch row {
        case .initiative(let initiative): initiativeBar(initiative, grid: grid)
        case .issue(let issue): issueBar(issue, grid: grid)
        case .archivedHeader, .addInitiative: Color.clear
        }
    }

    /// 取り組みを追加するボタン。
    private var addInitiativeLabel: some View {
        Button {
            viewModel.isAddingInitiative = true
        } label: {
            Label("新しい取り組み", systemImage: "plus")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("新しい取り組みを追加")
    }

    /// 「アーカイブ済み」の区切り。押すと、アーカイブした取り組みを出し入れする。
    private func archivedHeaderLabel(count: Int) -> some View {
        Button {
            isShowingArchived.toggle()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .rotationEffect(.degrees(isShowingArchived ? 90 : 0))
                Text("アーカイブ済み")
                    .font(.caption.bold())
                Text(verbatim: "\(count)")
                    .font(.caption.monospacedDigit())
                Spacer(minLength: 0)
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isShowingArchived ? "アーカイブした取り組みを隠す" : "アーカイブした取り組みを表示する")
    }

    /// 取り組みの名前の欄。押すと開閉する。右端の「…」のボタンで、編集と削除のメニューを開く。
    private func initiativeLabel(_ initiative: Initiative) -> some View {
        HStack(spacing: 0) {
            initiativeToggle(initiative)
            Menu {
                initiativeMenu(initiative)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .padding(.trailing, 10)
            .accessibilityLabel("取り組みの操作")
            .help("取り組みの編集、アーカイブ、削除")
        }
        .contextMenu { initiativeMenu(initiative) }
    }

    /// 名前の欄のうち、押すと開閉する部分。
    private func initiativeToggle(_ initiative: Initiative) -> some View {
        let progress = viewModel.progress(of: initiative)
        return Button {
            toggle(initiative.id)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(expandedIDs.contains(initiative.id) ? 90 : 0))
                VStack(alignment: .leading, spacing: 2) {
                    Text(initiative.name)
                        .font(.headline)
                        .lineLimit(1)
                        .foregroundStyle(initiative.isArchived ? .secondary : .primary)
                    HStack(spacing: 8) {
                        Text("\(progress.completedCount) / \(progress.issueCount) 完了")
                            .monospacedDigit()
                        if let targetDate = initiative.targetDate {
                            Label(targetDate.dueDateText, systemImage: "flag.checkered")
                                .foregroundStyle(initiative.isOverdue(progress: progress) ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(initiative.body)
    }

    /// 取り組みの帯と、目標の日付の印。
    private func initiativeBar(_ initiative: Initiative, grid: TimelineGrid) -> some View {
        let progress = viewModel.progress(of: initiative)
        let span = viewModel.timelineSpan(of: initiative)
        return ZStack(alignment: .topLeading) {
            TimelineBar(
                minX: grid.x(of: span.start),
                width: grid.width(of: span),
                height: 16,
                color: progress.isFinished ? .green : .accentColor,
                fraction: progress.fraction,
                isOpenEnded: span.isOpenEnded
            )
            if let targetDate = initiative.targetDate {
                TargetMarker(minX: grid.x(of: targetDate), dayWidth: grid.dayWidth)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { toggle(initiative.id) }
        .contextMenu { initiativeMenu(initiative) }
    }

    @ViewBuilder
    private func initiativeMenu(_ initiative: Initiative) -> some View {
        Button("取り組みを編集…") {
            viewModel.editingInitiative = initiative
        }
        if initiative.isArchived {
            Button("アーカイブを解除") {
                viewModel.unarchiveInitiative(initiative.id)
            }
        } else {
            Button("アーカイブ") {
                viewModel.archiveInitiative(initiative.id)
            }
        }
        Divider()
        Button("取り組みを削除…", role: .destructive) {
            viewModel.initiativePendingDeletion = initiative
        }
    }

    /// Issue の名前の欄。押すと詳細パネルを開く。
    private func issueLabel(_ issue: Issue) -> some View {
        Button {
            viewModel.toggleSelection(of: issue)
        } label: {
            HStack(spacing: 6) {
                Text(issue.key.description)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Text(issue.title)
                    .font(.callout)
                    .lineLimit(1)
                    .strikethrough(viewModel.resolution(of: issue) == .wontDo)
                Spacer(minLength: 0)
            }
            .padding(.leading, 34)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(selectionBackground(issue))
        }
        .buttonStyle(.plain)
        .help(issueHelp(issue))
    }

    /// Issue の帯。押すと詳細パネルを開く。
    private func issueBar(_ issue: Issue, grid: TimelineGrid) -> some View {
        let span = viewModel.timelineSpan(of: issue)
        return TimelineBar(
            minX: grid.x(of: span.start),
            width: grid.width(of: span),
            height: 12,
            color: barColor(of: issue),
            fraction: nil,
            isOpenEnded: span.isOpenEnded
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(selectionBackground(issue))
        .contentShape(Rectangle())
        .onTapGesture { viewModel.toggleSelection(of: issue) }
        .help(issueHelp(issue))
    }

    private func selectionBackground(_ issue: Issue) -> some ShapeStyle {
        issue.id == viewModel.selectedIssueID ? AnyShapeStyle(.tint.opacity(0.12)) : AnyShapeStyle(.clear)
    }

    /// Issue の帯の色。終わったものは緑（「修正しない」は灰色）、期限切れは赤、それ以外はアクセントカラー。
    private func barColor(of issue: Issue) -> Color {
        if issue.completedAt != nil {
            return viewModel.resolution(of: issue) == .wontDo ? .gray : .green
        }
        return viewModel.isOverdue(issue) ? .red : .accentColor
    }

    private func issueHelp(_ issue: Issue) -> String {
        let span = viewModel.timelineSpan(of: issue)
        let status = viewModel.status(of: issue)?.name ?? ""
        let end = span.isOpenEnded ? "期限なし" : span.end.dueDateText
        return "\(issue.key) \(issue.title)（\(status)）\n\(span.start.dueDateText) 〜 \(end)"
    }

    private func toggle(_ id: Initiative.ID) {
        if expandedIDs.contains(id) {
            expandedIDs.remove(id)
        } else {
            expandedIDs.insert(id)
        }
    }

    /// 方眼の範囲。すべての帯、目標の日付、今日が収まるよう、前に 2 週間、後ろに 4 週間の余白を取る。
    private var timelineRange: ClosedRange<Date> {
        var dates: [Date] = [.now]
        for initiative in visibleInitiatives {
            let span = viewModel.timelineSpan(of: initiative)
            dates += [span.start, span.end]
            if let targetDate = initiative.targetDate {
                dates.append(targetDate)
            }
        }
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -14, to: dates.min() ?? .now) ?? .now
        let end = calendar.date(byAdding: .day, value: 28, to: dates.max() ?? .now) ?? .now
        return calendar.startOfDay(for: start)...calendar.startOfDay(for: end)
    }
}

// MARK: - 行

/// ガントチャートの 1 行。
private enum TimelineRow: Identifiable {
    case initiative(Initiative)
    case issue(Issue)
    /// アーカイブした取り組みの区切り。
    case archivedHeader(count: Int)
    /// 取り組みを追加するボタンの行。
    case addInitiative

    /// 区切りの行の id。取り組みや Issue の id とは重ならない。
    private static let archivedHeaderID = UUID()

    /// 追加のボタンの行の id。
    private static let addInitiativeID = UUID()

    var id: UUID {
        switch self {
        case .initiative(let initiative): initiative.id
        case .issue(let issue): issue.id
        case .archivedHeader: Self.archivedHeaderID
        case .addInitiative: Self.addInitiativeID
        }
    }

    var height: CGFloat {
        switch self {
        case .initiative: 48
        case .issue: 28
        case .archivedHeader, .addInitiative: 32
        }
    }
}

// MARK: - 方眼

/// 方眼の寸法。1 日を 1 マスとして、日付を横の位置に変える。
private struct TimelineGrid {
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
private struct TimelineHeader: View {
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
private struct GridBackground: View {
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
private struct TimelineBar: View {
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

/// 目標の日付の印。その日のマスの右端に、行の高さいっぱいの線と旗を描く。
private struct TargetMarker: View {
    let minX: CGFloat
    let dayWidth: CGFloat

    var body: some View {
        GeometryReader { geometry in
            Rectangle()
                .fill(.orange)
                .frame(width: 2, height: geometry.size.height)
                .offset(x: minX + dayWidth - 1)
            Image(systemName: "flag.checkered")
                .font(.caption2)
                .foregroundStyle(.orange)
                .offset(x: minX + dayWidth + 2, y: 2)
        }
        .allowsHitTesting(false)
    }
}

#Preview {
    InitiativeTimelineView(viewModel: .sample())
        .frame(width: 900, height: 400)
}
