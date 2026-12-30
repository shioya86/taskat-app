//
//  ProjectTimelineView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import SwiftUI

/// タイムライン。サイドバーで「タイムライン」を選んだときに、カンバンの代わりに表示する。
///
/// 1 日を 1 マスにした方眼の上に、プロジェクトと Issue の帯を描く。左に名前の列、上に日付の見出しを置き、どちらもスクロールしても動かさない。
/// プロジェクトの名前を押すと開き、その下に Issue ごとの帯を並べる。Issue を押すと、詳細パネルを開く。
/// 日付のない Issue は、「日付なし」の区切りの下に、帯のない行として並べる。
struct ProjectTimelineView: View {
    let viewModel: BoardViewModel

    /// 開いているプロジェクト。
    @State private var expandedIDs: Set<Project.ID>

    /// 方眼のスクロールの位置。見出しと名前の列を、スクロールしても動かないように見せるために使う。
    @State private var scrollOffset: CGPoint = .zero
    @State private var scrollPosition = ScrollPosition()

    /// 点から引き出している説明。続けて別の点に移ったとき、前のものが消えきるまで重ねて出すため、複数持つ。
    @State private var callouts: [TimelineCallout] = []

    /// プロジェクトの帯の色。Issue の帯の色（期限切れの赤など）と取り違えないよう、プロジェクトの色は使わない。
    private static let projectBarColor = Color.primary.opacity(0.45)

    private let labelWidth: CGFloat = 260
    private let headerHeight: CGFloat = TimelineHeader.height

    init(viewModel: BoardViewModel, expandedIDs: Set<Project.ID> = []) {
        self.viewModel = viewModel
        _expandedIDs = State(initialValue: expandedIDs)
    }

    var body: some View {
        if viewModel.activeProjects.isEmpty {
            ContentUnavailableView {
                Label {
                    Text("プロジェクトはまだありません")
                } icon: {
                    MuscatBerryImage()
                }
            } description: {
                Text("Issue に開始日か期限を付けると、ここに帯が並びます。")
            }
            // 残りの高さいっぱいに広げる。広げないと、ページの背景が案内文の高さに縮むため。
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                legend
                rowSeparator
                chart
            }
        }
    }

    // MARK: - 凡例

    /// 帯と点の意味。ポインタを重ねなくてもわかるよう、常に出す。
    private var legend: some View {
        HStack(spacing: 16) {
            barLegend("プロジェクト全体", color: Self.projectBarColor)
            barLegend("予定", color: .accentColor)
            barLegend("完了", color: .green)
            barLegend("期限切れ", color: .red)
            Divider()
                .frame(height: 12)
            HStack(spacing: 10) {
                Text("チェックリストの期限：")
                dotLegend("4 日以上先", status: .later)
                dotLegend("3 日以内", status: .soon)
                dotLegend("過ぎた", status: .overdue)
            }
            Spacer(minLength: 0)
        }
        .font(.caption)
        .lineLimit(1)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    private func dotLegend(_ title: String, status: DueStatus) -> some View {
        HStack(spacing: 4) {
            ChecklistDueDot(status: status)
            Text(title)
        }
    }

    private func barLegend(_ title: String, color: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color.opacity(0.85))
                .frame(width: 18, height: 8)
            Text(title)
        }
    }

    // MARK: - 方眼

    /// 見出し、名前の列、方眼を、1 つのスクロールの中に置く。
    ///
    /// 背景は、ツールバーの下の余白に広げない。広げると、ツールバーの帯がこの画面の部分だけ違う色になるため。
    ///
    /// 見出しと名前の列は、方眼と同じ長さがあるため、スクロールの外に置くと画面全体の配置がその長さに引っ張られる。
    /// そこでスクロールの中に置き、スクロールした分だけ逆にずらして、固定されているように見せる。
    private var chart: some View {
        let sections = viewModel.timelineProjects
        let grid = TimelineGrid(range: range(of: sections))
        let rows = rows(of: sections)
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
                    Text("プロジェクト")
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
                // 点が動くと、引き出した線の元がずれるため、消す。
                closeCallouts()
            }
            .onAppear {
                // 今日の 1 週間前が、名前の列のすぐ右に来るようにする。
                scrollPosition.scrollTo(x: max(grid.x(of: .now) - 7 * grid.dayWidth, 0))
            }
        }
        .coordinateSpace(.named(Self.chartSpace))
        .overlay {
            GeometryReader { viewport in
                ForEach(callouts) { callout in
                    TimelineCalloutView(callout: callout, bounds: calloutBounds(in: viewport.size)) {
                        callouts.removeAll { $0.id == callout.id }
                    }
                }
            }
            .allowsHitTesting(false)
        }
        .background(.background, ignoresSafeAreaEdges: [])
    }

    /// 方眼を表示している範囲の座標の名前。
    private static let chartSpace = "timelineChart"

    /// 説明を収める範囲。見出しと名前の列を除き、端に少し余白を取る。
    private func calloutBounds(in size: CGSize) -> CGRect {
        CGRect(x: labelWidth, y: headerHeight, width: max(size.width - labelWidth, 0), height: max(size.height - headerHeight, 0))
            .insetBy(dx: 8, dy: 4)
    }

    /// 点にポインタが乗ったら説明を引き出し、離れたら消す。
    private func hoverDue(_ due: (day: Date, texts: [String]), at anchor: CGPoint, isHovering: Bool) {
        closeCallouts()
        // 見出しや名前の列の下に隠れている点では出さない。
        if isHovering, anchor.x > labelWidth, anchor.y > headerHeight {
            callouts.append(TimelineCallout(anchor: anchor, day: due.day, texts: due.texts))
        }
    }

    private func closeCallouts() {
        for index in callouts.indices where !callouts[index].isClosing {
            callouts[index].isClosing = true
        }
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

    /// 方眼の範囲。すべての帯、チェックリストの期限、今日が収まるよう、前に 2 週間、後ろに 4 週間の余白を取る。
    private func range(of sections: [TimelineProject]) -> ClosedRange<Date> {
        var dates: [Date] = [.now]
        for entry in sections.flatMap(\.entries) {
            if let span = entry.span {
                dates += [span.start, span.end]
            }
            dates += entry.checklistDues.map(\.day)
        }
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -14, to: dates.min() ?? .now) ?? .now
        let end = calendar.date(byAdding: .day, value: 28, to: dates.max() ?? .now) ?? .now
        return calendar.startOfDay(for: start)...calendar.startOfDay(for: end)
    }

    // MARK: - 行

    /// 上から順に並べる行。開いているプロジェクトの下には、日付のある Issue、「日付なし」の区切り、日付のない Issue の順に入れる。
    private func rows(of sections: [TimelineProject]) -> [TimelineRow] {
        sections.flatMap { section -> [TimelineRow] in
            guard expandedIDs.contains(section.id) else {
                return [.project(section)]
            }
            let undated = section.undated.isEmpty ? [] : [.undatedHeader(section)] + section.undated.map(TimelineRow.issue)
            return [.project(section)] + section.entries.map(TimelineRow.issue) + undated
        }
    }

    @ViewBuilder
    private func label(of row: TimelineRow) -> some View {
        switch row {
        case .project(let section): projectLabel(section)
        case .undatedHeader(let section): undatedHeaderLabel(section)
        case .issue(let entry): issueLabel(entry)
        }
    }

    @ViewBuilder
    private func bars(of row: TimelineRow, grid: TimelineGrid) -> some View {
        switch row {
        case .project(let section): projectBar(section, grid: grid)
        case .undatedHeader: Color.clear
        case .issue(let entry): issueBar(entry, grid: grid)
        }
    }

    /// プロジェクトの名前の欄。押すと開閉する。Issue がなければ、開くものがないため押せない。
    private func projectLabel(_ section: TimelineProject) -> some View {
        Button {
            toggle(section)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(expandedIDs.contains(section.id) ? 90 : 0))
                    .opacity(section.isEmpty ? 0 : 1)
                section.project.iconImage
                VStack(alignment: .leading, spacing: 2) {
                    Text(section.project.name)
                        .font(.headline)
                        .lineLimit(1)
                    // 開いているときは、区切りの行に件数が出る。
                    if !section.undated.isEmpty && !expandedIDs.contains(section.id) {
                        Text("日付なし \(section.undated.count) 件")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!section.isEmpty)
    }

    /// 日付のない Issue の前に置く区切り。
    private func undatedHeaderLabel(_ section: TimelineProject) -> some View {
        Text("日付なし \(section.undated.count) 件")
            .font(.caption.bold().monospacedDigit())
            .foregroundStyle(.secondary)
            .padding(.leading, 34)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func projectBar(_ section: TimelineProject, grid: TimelineGrid) -> some View {
        Group {
            if let span = section.span {
                TimelineBar(
                    minX: grid.x(of: span.start),
                    width: grid.width(of: span),
                    height: 16,
                    color: Self.projectBarColor,
                    isOpenEnded: span.isOpenEnded
                )
            } else {
                Color.clear
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { toggle(section) }
    }

    /// Issue の名前の欄。押すと詳細パネルを開く。
    private func issueLabel(_ entry: TimelineIssue) -> some View {
        let issue = entry.issue
        return Button {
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
            // 日付のない終わった Issue は、帯の色で終わったとわからないため、薄くする。
            .opacity(!entry.isDated && viewModel.isDone(issue) ? 0.45 : 1)
            .background(selectionBackground(issue))
        }
        .buttonStyle(.plain)
        .help(help(of: entry))
    }

    /// Issue の帯と、チェックリストの期限の点。押すと詳細パネルを開く。
    private func issueBar(_ entry: TimelineIssue, grid: TimelineGrid) -> some View {
        ZStack(alignment: .topLeading) {
            if let span = entry.span {
                TimelineBar(
                    minX: grid.x(of: span.start),
                    width: grid.width(of: span),
                    height: 12,
                    color: barColor(of: entry.issue),
                    isOpenEnded: span.isOpenEnded
                )
            }
            ForEach(entry.checklistDues, id: \.day) { due in
                HoverableDueDot(status: DueStatus(dueDate: due.day), space: Self.chartSpace) { anchor, isHovering in
                    hoverDue(due, at: anchor, isHovering: isHovering)
                }
                .accessibilityLabel("チェックリストの期限 \(due.day.dueDateText)：\(due.texts.joined(separator: "、"))")
                .frame(width: grid.dayWidth)
                .frame(maxHeight: .infinity)
                .offset(x: grid.x(of: due.day))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(selectionBackground(entry.issue))
        .contentShape(Rectangle())
        .onTapGesture { viewModel.toggleSelection(of: entry.issue) }
    }

    private func selectionBackground(_ issue: Issue) -> some ShapeStyle {
        issue.id == viewModel.selectedIssueID ? AnyShapeStyle(.tint.opacity(0.12)) : AnyShapeStyle(.clear)
    }

    /// Issue の帯の色。終わったものは緑（「修正しない」は灰色）、期限切れは赤、それ以外はアクセントカラー。
    private func barColor(of issue: Issue) -> Color {
        if viewModel.isDone(issue) {
            return viewModel.resolution(of: issue) == .wontDo ? .gray : .green
        }
        return viewModel.isOverdue(issue) ? .red : .accentColor
    }

    private func help(of entry: TimelineIssue) -> String {
        let issue = entry.issue
        let dates = [
            issue.startDate.map { "開始日 \($0.dueDateText)" },
            issue.dueDate.map { "期限 \($0.dueDateText)" },
        ].compactMap(\.self)
        return ([issue.title] + dates).joined(separator: "\n")
    }

    private func toggle(_ section: TimelineProject) {
        guard !section.isEmpty else {
            return
        }
        closeCallouts()
        if expandedIDs.contains(section.id) {
            expandedIDs.remove(section.id)
        } else {
            expandedIDs.insert(section.id)
        }
    }
}

// MARK: - 行

/// タイムラインの 1 行。
private enum TimelineRow: Identifiable {
    case project(TimelineProject)
    case issue(TimelineIssue)
    /// 日付のない Issue の前に置く区切り。
    case undatedHeader(TimelineProject)

    var id: String {
        switch self {
        case .project(let section): section.id.uuidString
        case .issue(let entry): entry.issue.id.uuidString
        case .undatedHeader(let section): "undated-\(section.id)"
        }
    }

    var height: CGFloat {
        switch self {
        case .project: 48
        case .issue, .undatedHeader: 28
        }
    }
}

/// 未完了のチェックリストの項目の期限を示す点。3 日以内は橙、過ぎたら赤、それより先は灰色にする。
private struct ChecklistDueDot: View {
    let status: DueStatus

    var body: some View {
        Circle()
            .fill(status.dotColor)
            .frame(width: 9, height: 9)
            // 帯の上に重なっても見分けられるよう、背景の色で縁取る。
            .overlay { Circle().stroke(.background, lineWidth: 1.5) }
    }
}

/// ポインタが乗ったことを、点の中心の位置と合わせて知らせる点。
private struct HoverableDueDot: View {
    let status: DueStatus

    /// 位置を測る座標の名前。
    let space: String

    let onHover: (CGPoint, Bool) -> Void

    @State private var center: CGPoint = .zero

    var body: some View {
        ChecklistDueDot(status: status)
            // 小さい点に合わせやすいよう、少し外側から反応する。
            .padding(5)
            .contentShape(Circle())
            .onGeometryChange(for: CGPoint.self) { geometry in
                let frame = geometry.frame(in: .named(space))
                return CGPoint(x: frame.midX, y: frame.midY)
            } action: { center = $0 }
            .onHover { onHover(center, $0) }
    }
}

#Preview {
    ProjectTimelineView(viewModel: .sample())
        .frame(width: 900, height: 400)
}
