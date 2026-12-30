//
//  StatusColumnView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI
import UniformTypeIdentifiers

/// カンバンの 1 列。見出し（ステータス名と件数）と、Issue のカードを縦に並べる。
///
/// 「すべて」を選んでいるときは、カードをプロジェクトごとの見出しで区切る。
/// カードはドラッグして、同じプロジェクトの範囲で別の列や別の位置へ移せる。
/// ドラッグ中は、落とせるまとまりを色付きの枠で囲み、落とせないまとまりを薄く表示する。
struct StatusColumnView: View {
    let status: Status
    let viewModel: BoardViewModel

    private var groups: [IssueGroup] {
        viewModel.issueGroups(in: status)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(status.name)
                    .font(.headline)
                Text("\(groups.reduce(0) { $0 + $1.issues.count })")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                // この列に Issue を作る。プロジェクトは、追加の画面で選ぶ。
                Button {
                    viewModel.beginAddingIssue(statusID: status.id)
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
                .help("「\(status.name)」に Issue を追加")
                .accessibilityLabel("「\(status.name)」に Issue を追加")
            }
            .padding(.horizontal, 4)

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(groups) { group in
                        groupSection(group)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(8)
        .frame(width: 260)
        .frame(maxHeight: .infinity, alignment: .top)
        // 半透明の素材にして、背景のグラデーションがうっすら透けるようにする。
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
    }

    /// 1 つのまとまり（見出し、カード、末尾への落とし先）。ドラッグ中は、落とせるかどうかで見た目を変える。
    private func groupSection(_ group: IssueGroup) -> some View {
        let dropState = viewModel.dropState(for: group)
        // プロジェクトを個別に表示しているときは、列の残りの余白全体を末尾への落とし先にする。
        let fillsRemainingSpace = !viewModel.isGroupedByProject
        return VStack(alignment: .leading, spacing: 8) {
            if viewModel.isGroupedByProject {
                groupHeader(group.project)
            }
            ForEach(group.issues) { issue in
                DraggableIssueCard(issue: issue, group: group, viewModel: viewModel)
            }
            GroupEndDropArea(group: group, viewModel: viewModel, showsHint: dropState == .allowed)
        }
        .frame(maxHeight: fillsRemainingSpace ? .infinity : nil, alignment: .top)
        .padding(4)
        .background {
            if dropState == .allowed {
                RoundedRectangle(cornerRadius: 8)
                    .fill(.tint.opacity(0.08))
                    .strokeBorder(.tint.opacity(0.6), lineWidth: 1.5)
            }
        }
        .opacity(dropState == .disallowed ? 0.35 : 1)
        .animation(.easeOut(duration: 0.15), value: dropState)
    }

    private func groupHeader(_ project: Project) -> some View {
        HStack(spacing: 6) {
            project.iconImage
                .font(.caption)
            Text(project.name)
                .font(.caption.bold())
            Text(project.key.rawValue)
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
            Rectangle()
                .fill(.separator)
                .frame(height: 1)
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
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
                initiativeName: viewModel.initiative(of: issue)?.name,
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
    StatusColumnView(status: viewModel.statuses[0], viewModel: viewModel)
        .frame(height: 400)
        .padding()
}
