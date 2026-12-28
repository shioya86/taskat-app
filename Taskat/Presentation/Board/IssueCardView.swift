//
//  IssueCardView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// カンバン上の 1 枚のカード。課題キー、優先度、タイトル、取り組み、ラベル、説明の冒頭、期限を表示する。
struct IssueCardView: View {
    let issue: Issue

    /// 付いているラベル。名前順に並べたものを渡す。
    var labels: [IssueLabel] = []

    /// 属する取り組みの名前。`nil` なら表示しない。
    var initiativeName: String?

    /// コメントの件数。0 なら表示しない。
    var commentCount = 0

    /// 選択中なら枠をアクセントカラーで強調する。
    var isSelected = false

    /// 期限切れなら期限を赤く表示する。
    var isOverdue = false

    /// 完了理由。「修正しない」なら、印を付けてカードを薄く表示する。
    var resolution: IssueResolution?

    /// 要確認（同期の Issue で、完了かどうかが Taskat とリモートで食い違っている）なら、印を付ける。
    var needsReview = false

    /// 「すぐやる」の印を切り替える。渡すと、カードの右上の旗を押して切り替えられる。
    /// 印のないカードにも、押せる場所がわかるよう、輪郭だけの旗を濃いめの灰色で表示する。
    var onToggleFlag: (() -> Void)?

    /// AI に渡す指示をコピーする。渡すと、ポインタを重ねている間だけ、カードの右下にコピーのボタンを出す。
    var onCopyForAI: (() -> Void)?

    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(issue.key.description)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Spacer()
                // 課題キーの長さによらず同じ位置に出るよう、右端に寄せる。
                flag
                PriorityIcon(priority: issue.priority)
            }
            Text(issue.title)
                .font(.body)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let initiativeName {
                Label(initiativeName, systemImage: "target")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help("取り組み：\(initiativeName)")
            }
            if resolution == .wontDo {
                Label("修正しない", systemImage: "nosign")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let remote = issue.remote {
                // 同期の Issue は、サービスの名前と、食い違いがあれば要確認を出す。
                HStack(spacing: 8) {
                    Label(remote.service, systemImage: "arrow.triangle.2.circlepath")
                        .foregroundStyle(.secondary)
                        .help("\(remote.service) の \(remote.externalID)（\(remote.status)）")
                    if needsReview {
                        Label("要確認", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .help("リモートと食い違っています。詳細パネルで確かめてください。")
                    }
                }
                .font(.caption)
            }
            LabelChipList(labels: labels)
            if !bodyPreview.isEmpty {
                Text(bodyPreview)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let next = issue.checklist.currentItem {
                // チェックリストの今の項目（上から見て最初の未完了の項目）。どこまで進んでいるかを示す。
                Label(next.text, systemImage: "arrow.turn.down.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help("次：\(next.text)")
            }
            if issue.dueDate != nil || !issue.checklist.isEmpty || commentCount > 0 {
                HStack(spacing: 10) {
                    if let dueDate = issue.dueDate {
                        Label(dueDate.dueDateText, systemImage: "calendar")
                            .foregroundStyle(isOverdue ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                            .help(isOverdue ? "期限切れ" : "期限")
                    }
                    if !issue.checklist.isEmpty {
                        // 取りやめた項目も、完了と同じく終わった項目として数える。
                        let finished = issue.checklist.finishedCount
                        Label("\(finished)/\(issue.checklist.count)", systemImage: "checklist")
                            .foregroundStyle(.secondary)
                            .help("チェックリスト（\(finished) / \(issue.checklist.count) 終了）")
                    }
                    if commentCount > 0 {
                        Label("\(commentCount)", systemImage: "text.bubble")
                            .foregroundStyle(.secondary)
                            .help("コメント \(commentCount) 件")
                    }
                }
                .font(.caption)
            }
        }
        .padding(10)
        // 「修正しない」で終えた Issue は、やり遂げた Issue と見分けられるよう、中身を薄くする。
        .opacity(resolution == .wontDo ? 0.6 : 1)
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
        // 背景から少し浮いて見えるよう、ごく薄い影を付ける。
        .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
        .contentShape(RoundedRectangle(cornerRadius: 8))
        // カード全体をコピーする操作なので、カードの右下に重ねて出す。
        // 出し入れするとポインタの判定が揺れてちらつくため、いつも置いておき、ポインタを重ねている間だけ見せて押せるようにする。
        .overlay(alignment: .bottomTrailing) {
            if let onCopyForAI {
                Button(action: onCopyForAI) {
                    Image(systemName: "doc.on.clipboard")
                        // 右上の旗とアイコンの太さを揃える。
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        // カード全体も詳細を開くボタンのため、少し外して押すと詳細が開いてしまう。
                        // アイコンの見た目はそのままで、押せる範囲をカードの右下の角まで広げる。
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help("AI に渡す指示をコピー")
                .accessibilityLabel("AI に渡す指示をコピー")
                .opacity(isHovering ? 1 : 0)
                .allowsHitTesting(isHovering)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator),
                              lineWidth: isSelected ? 2 : 1)
                .allowsHitTesting(false)
        }
        // ポインタの判定は、コピーのボタンを重ねた後のカード全体で行う。
        // ボタンより内側で判定すると、ボタンの上に来たときにカードから外れたと判定され、ボタンが消えてしまう。
        .onHover { isHovering = $0 }
    }

    /// 右上の「すぐやる」の旗。切り替えられるときはボタンにする。
    @ViewBuilder
    private var flag: some View {
        if let onToggleFlag {
            Button(action: onToggleFlag) {
                if issue.isFlagged {
                    FlaggedIcon()
                } else {
                    Image(systemName: "flag")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.55))
                }
            }
            .buttonStyle(.borderless)
            .help(issue.isFlagged ? "「すぐやる」を外す" : "すぐやる")
            .accessibilityLabel(issue.isFlagged ? "「すぐやる」を外す" : "すぐやる")
        } else if issue.isFlagged {
            FlaggedIcon()
                .help("すぐやる")
                .accessibilityLabel("すぐやる")
        }
    }

    /// 説明の冒頭。改行を空白に置き換えて 1 つの文として詰める。説明が空なら空文字列。
    private var bodyPreview: String {
        issue.body
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

extension Date {
    /// 期限の表示用の文字列（例：2027-01-01）。利用者のタイムゾーンで日付を求める。
    var dueDateText: String {
        formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }
}

#Preview {
    let viewModel = BoardViewModel.sample()
    VStack {
        IssueCardView(issue: viewModel.issues[0], labels: viewModel.labels(of: viewModel.issues[0]))
        IssueCardView(issue: viewModel.issues[1], isSelected: true)
        IssueCardView(issue: viewModel.issues[0], isOverdue: true)
    }
        .frame(width: 240)
        .padding()
}
