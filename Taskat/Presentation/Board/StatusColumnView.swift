//
//  StatusColumnView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI
import UniformTypeIdentifiers

/// カンバンの 1 列。見出し（ステータス名と件数）と、1 つのプロジェクトの Issue のカードを縦に並べる。
///
/// カードはドラッグして、同じプロジェクトの別の列や別の位置へ移せる。列の見出しや余白に落とすと、列の末尾に入る。
/// ドラッグ中は、落とせる列を色付きの枠で囲み、落とせない列を薄く表示する。
struct StatusColumnView: View {
    let group: IssueGroup
    let viewModel: BoardViewModel
    var width: CGFloat = 260

    /// 画面の高さいっぱいに広げ、列の中で縦にスクロールするか。`false` なら、中身に合わせた高さにし、
    /// 終わった Issue は新しく終わったものだけを初めに出す。終わっていない Issue は、いつもすべて出す。
    var fillsHeight = true

    /// 終わった Issue をすべて出しているか。
    @State private var showsAllDone = false

    /// 初めに出す、終わった Issue の数。
    static let recentDoneCount = 5

    var body: some View {
        let dropState = viewModel.dropState(for: group)
        VStack(alignment: .leading, spacing: 8) {
            header
            if fillsHeight {
                ScrollView(.vertical) {
                    cards(showsHint: dropState == .allowed)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
            } else {
                cards(showsHint: dropState == .allowed)
            }
        }
        .padding(8)
        .frame(width: width)
        .frame(maxHeight: .infinity, alignment: .top)
        // 半透明の素材にして、背景のグラデーションがうっすら透けるようにする。
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            if dropState == .allowed {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.tint.opacity(0.06))
                    .strokeBorder(.tint.opacity(0.6), lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
        }
        .opacity(dropState == .disallowed ? 0.35 : 1)
        .animation(.easeOut(duration: 0.15), value: dropState)
        .contentShape(Rectangle())
        // カードより外側（見出しや余白）に落としたら、列の末尾に入れる。
        .onDrop(of: [.text], delegate: IssueDropDelegate(
            viewModel: viewModel,
            group: group,
            indicatorForLocation: { _ in .end(projectID: group.project.id, statusID: group.status.id) }
        ))
    }

    private var header: some View {
        HStack {
            Text(group.status.name)
                .font(.headline)
                .lineLimit(1)
            Text("\(group.issues.count)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            // このプロジェクトのこの列に Issue を作る。
            Button {
                viewModel.beginAddingIssue(projectID: group.project.id, statusID: group.status.id)
            } label: {
                // 列に対する主な操作なので、アクセントカラーで示して見つけやすくする。
                Image(systemName: "plus")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(!viewModel.canAddIssue)
            .help("「\(group.status.name)」に Issue を追加")
            .accessibilityLabel("「\(group.status.name)」に Issue を追加")
        }
        .padding(.horizontal, 4)
    }

    private func cards(showsHint: Bool) -> some View {
        let recent = fillsHeight ? group : viewModel.recentDone(in: group, limit: Self.recentDoneCount)
        let shown = showsAllDone ? group : recent
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(shown.issues) { issue in
                DraggableIssueCard(issue: issue, group: shown, viewModel: viewModel)
            }
            if recent.issues.count < group.issues.count {
                Button(showsAllDone ? "新しく終わったものだけ表示" : "あと \(group.issues.count - recent.issues.count) 件") {
                    showsAllDone.toggle()
                }
                .buttonStyle(.borderless)
                .font(.callout)
                .frame(maxWidth: .infinity)
            }
            GroupEndDropArea(group: group, viewModel: viewModel, showsHint: showsHint)
        }
        .padding(4)
    }
}

// MARK: - DraggableIssueCard

/// ドラッグでき、ドロップも受け付けるカード。
///
/// カードの上半分に落とすとそのカードの前、下半分に落とすと後ろ（次のカードの前）に入る。
private struct DraggableIssueCard: View {
    let issue: Issue
    let group: IssueGroup
    let viewModel: BoardViewModel

    @State private var height: CGFloat = 0

    var body: some View {
        Button {
            viewModel.toggleSelection(of: issue)
        } label: {
            IssueCardView(
                issue: issue,
                labels: viewModel.labels(of: issue),
                commentCount: viewModel.commentCount(of: issue),
                isSelected: issue.id == viewModel.selectedIssueID,
                isOverdue: issue.isOverdue(statusCategory: group.status.category),
                isDone: group.status.category == .done,
                resolution: issue.resolution(in: group.status.category),
                needsReview: !issue.remoteMismatches(statusCategory: group.status.category).isEmpty,
                onToggleFlag: { viewModel.setIssueFlagged(issue.id, !issue.isFlagged) },
                onCopyKey: { viewModel.copyKey(of: issue) },
                onCopyForAI: { viewModel.copyInstructionForAI(issue) }
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("AI に渡す指示をコピー", systemImage: "doc.on.clipboard") {
                viewModel.copyInstructionForAI(issue)
            }
            Button(issue.isFlagged ? "「すぐやる」を外す" : "すぐやる", systemImage: issue.isFlagged ? "flag.slash" : "flag") {
                viewModel.setIssueFlagged(issue.id, !issue.isFlagged)
            }
            Divider()
            Button("削除…", role: .destructive) {
                viewModel.issuePendingDeletion = issue
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .overlay(alignment: .top) {
            if viewModel.dropIndicator == .before(issue.id) {
                DropIndicatorLine()
                    .offset(y: -5)
            }
        }
        .onDrag {
            viewModel.beginDragging(issue.id)
            return NSItemProvider(object: issue.id.uuidString as NSString)
        }
        .onDrop(of: [.text], delegate: IssueDropDelegate(
            viewModel: viewModel,
            group: group,
            indicatorForLocation: { location in
                if location.y < height / 2 {
                    return .before(issue.id)
                }
                // 下半分なら、次のカードの前。最後のカードなら末尾。
                if let index = group.issues.firstIndex(where: { $0.id == issue.id }),
                   index + 1 < group.issues.count {
                    return .before(group.issues[index + 1].id)
                }
                return .end(projectID: group.project.id, statusID: group.status.id)
            }
        ))
    }
}

// MARK: - GroupEndDropArea

/// まとまりの末尾への落とし先。Issue のないまとまりにも落とせるようにする。
private struct GroupEndDropArea: View {
    let group: IssueGroup
    let viewModel: BoardViewModel

    /// ドラッグ中に落とせるまとまりなら `true`。Issue のないまとまりに「ここにドロップ」と表示する。
    let showsHint: Bool

    private var indicator: DropIndicator {
        .end(projectID: group.project.id, statusID: group.status.id)
    }

    var body: some View {
        Color.clear
            .frame(minHeight: group.issues.isEmpty ? 36 : 12)
            .frame(maxHeight: .infinity)
            .overlay {
                if showsHint && group.issues.isEmpty {
                    Text("ここにドロップ")
                        .font(.caption)
                        .foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if viewModel.dropIndicator == indicator {
                    DropIndicatorLine()
                }
            }
            .onDrop(of: [.text], delegate: IssueDropDelegate(
                viewModel: viewModel,
                group: group,
                indicatorForLocation: { _ in indicator }
            ))
    }
}

// MARK: - IssueDropDelegate

/// カードやまとまりの末尾にドロップされたときの処理。
///
/// ドラッグ中の Issue は `BoardViewModel.draggingIssueID` から取得する。
/// 別のプロジェクトのまとまりには落とせない。
private struct IssueDropDelegate: DropDelegate {
    let viewModel: BoardViewModel
    let group: IssueGroup
    let indicatorForLocation: (CGPoint) -> DropIndicator

    func validateDrop(info: DropInfo) -> Bool {
        viewModel.canDrop(into: group)
    }

    func dropEntered(info: DropInfo) {
        viewModel.dropIndicator = indicatorForLocation(info.location)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard viewModel.canDrop(into: group) else {
            return DropProposal(operation: .forbidden)
        }
        viewModel.dropIndicator = indicatorForLocation(info.location)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        if viewModel.dropIndicator == indicatorForLocation(info.location) {
            viewModel.dropIndicator = nil
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        defer {
            viewModel.dropIndicator = nil
            viewModel.draggingIssueID = nil
        }
        guard let draggingIssueID = viewModel.draggingIssueID, viewModel.canDrop(into: group) else {
            return false
        }
        let targetID: Issue.ID? = switch indicatorForLocation(info.location) {
        case .before(let id): id
        case .end: nil
        }
        withAnimation {
            viewModel.moveIssue(id: draggingIssueID, toStatus: group.status.id, before: targetID)
        }
        return true
    }
}

// MARK: - DropIndicatorLine

/// ドロップしたときに Issue が入る位置を示す線。
private struct DropIndicatorLine: View {
    var body: some View {
        Capsule()
            .fill(.tint)
            .frame(height: 3)
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    StatusColumnView(group: viewModel.projectBoards[0].groups[0], viewModel: viewModel)
        .frame(height: 400)
        .padding()
}
