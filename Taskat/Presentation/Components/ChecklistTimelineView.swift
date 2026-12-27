//
//  ChecklistTimelineView.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import SwiftUI

/// チェックリストを、上から順に進むタイムラインとして表示し、項目の追加と削除をする。
///
/// 項目を縦の線でつなぎ、完了した項目、今の項目（上から見て最初の未完了の項目）、まだの項目で見た目を変える。
/// 色で塗るのは完了した項目だけで、今の項目は濃い輪郭と太字で示す。
/// 丸を押すたびに、未完了、完了、取りやめの順に切り替える。削除は、確認のダイアログで確かめてから行う。
/// 項目の文の下に、先に終わらせること（未完了の項目だけ）と、やることの詳細（枠に入れて 3 行まで）を表示する。
/// 項目をダブルクリックするか、右クリックの「編集…」を選ぶと、`onEdit` が呼ばれる。
/// 並べ替えは、この部品ではなく `ChecklistReorderView` で行う。
struct ChecklistTimelineView: View {
    let items: [ChecklistItem]

    /// 丸が押されたときに呼ばれる。
    let onToggle: (ChecklistItem.ID) -> Void

    /// 「追加」が押されたときに呼ばれる。規則に違反していれば `DomainError` を投げる。
    let onAdd: (_ text: String) async throws -> Void

    /// 削除が確かめられたときに呼ばれる。
    let onRemove: (ChecklistItem.ID) -> Void

    /// 項目の編集が求められたときに呼ばれる。
    let onEdit: (ChecklistItem.ID) -> Void

    /// 右クリックのメニューで、取りやめにする（`true`）か、取りやめを戻す（`false`）が選ばれたときに呼ばれる。
    let onSetCancelled: (_ itemID: ChecklistItem.ID, _ isCancelled: Bool) -> Void

    @State private var text = ""
    @State private var errorMessage: String?
    @State private var itemPendingDeletion: ChecklistItem?

    var body: some View {
        let currentID = items.first(where: \.isOpen)?.id
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                row(item, number: index + 1, isCurrent: item.id == currentID, isFirst: index == 0)
            }
            addRow
        }
        .alert(
            "項目を削除しますか？",
            isPresented: Binding(
                get: { itemPendingDeletion != nil },
                set: { if !$0 { itemPendingDeletion = nil } }
            ),
            presenting: itemPendingDeletion
        ) { item in
            Button("削除", role: .destructive) {
                onRemove(item.id)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { item in
            Text("「\(item.text)」を削除します。")
        }
    }

    /// 1 つの項目。左に丸と線、右に番号、項目の文、削除のボタンを置く。
    ///
    /// 番号は上から数えた順番（1 から）で、「#3 をやる」のように項目を指すために使う。
    ///
    /// 下の線は、最後に置く追加の行へもつなげる。
    private func row(_ item: ChecklistItem, number: Int, isCurrent: Bool, isFirst: Bool) -> some View {
        let nextIsDone = items.firstIndex(where: { $0.id == item.id }).flatMap { index in
            index + 1 < items.count ? !items[index + 1].isOpen : nil
        } ?? false
        return HStack(alignment: .top, spacing: 6) {
            VStack(spacing: 0) {
                // 上の線。完了した項目へつながる線には色を付ける。
                line(isDone: !item.isOpen)
                    .frame(height: 3)
                    .opacity(isFirst ? 0 : 1)
                marker(item, isCurrent: isCurrent)
                // 下の線。行の高さいっぱいに伸ばし、次の行の上の線につなげる。
                line(isDone: nextIsDone)
                    .frame(maxHeight: .infinity)
            }
            .frame(width: 16)

            // 番号と文を 1 行に並べ、先に終わらせることとやることは、番号の左端からそろえて下に置く。
            // 詳細を文の位置まで下げると右に寄って見え、幅も狭くなるため。
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("#\(number)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text(item.text)
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .strikethrough(item.isCancelled)
                        .foregroundStyle(item.isDone || isCurrent ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                }
                if !item.prerequisite.isEmpty && item.isOpen {
                    // 先に終わらせることは、終わった項目では不要になるため、未完了の項目だけに出す。
                    Label(item.prerequisite, systemImage: "hourglass")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                        .help("先に終わらせること：\(item.prerequisite)")
                }
                if !item.note.isEmpty {
                    // やることの詳細は、項目の文と分けて、薄い背景の枠の中に 3 行まで見せる。全体は編集の画面で読む。
                    // 詳細をここに書けるため、項目の文は短く書ける。
                    Text(item.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
                        .padding(.top, 1)
                        .help(item.note)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 3)
            .padding(.bottom, 6)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                onEdit(item.id)
            }

            Button {
                itemPendingDeletion = item
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .padding(.top, 3)
            .help("項目を削除")
            .accessibilityLabel("項目を削除")
        }
        // 線を行の高さに合わせて伸ばすため、行の高さを中身から決める。
        .fixedSize(horizontal: false, vertical: true)
        .contextMenu {
            Button("編集…") {
                onEdit(item.id)
            }
            if item.isCancelled {
                Button("取りやめを戻す") {
                    onSetCancelled(item.id, false)
                }
            } else {
                Button("取りやめにする") {
                    onSetCancelled(item.id, true)
                }
            }
            Button("削除…", role: .destructive) {
                itemPendingDeletion = item
            }
        }
    }

    /// 最後の行。項目を追加する入力欄を、タイムラインの続きとして置く。
    private var addRow: some View {
        HStack(alignment: .top, spacing: 6) {
            VStack(spacing: 0) {
                line(isDone: false)
                    .frame(height: 3)
                    .opacity(items.isEmpty ? 0 : 1)
                Image(systemName: "plus.circle")
                    .font(.body)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .frame(width: 16)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    TextField("項目", text: $text, prompt: Text("項目を追加"))
                        .labelsHidden()
                        .onSubmit(add)
                    Button("追加", action: add)
                        .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .padding(.top, 1)
        }
    }

    private func line(isDone: Bool) -> some View {
        Rectangle()
            .fill(isDone ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator))
            .frame(width: 2)
    }

    /// 項目の丸。押すたびに、未完了、完了、取りやめの順に切り替える。
    private func marker(_ item: ChecklistItem, isCurrent: Bool) -> some View {
        Button {
            switch item.state {
            case .open: onToggle(item.id)
            case .done: onSetCancelled(item.id, true)
            case .cancelled: onSetCancelled(item.id, false)
            }
        } label: {
            // 色で塗るのは完了した項目だけにする。今の項目は、塗らずに濃い輪郭と太い線で示し、完了と見分けやすくする。
            // 取りやめた項目は、灰色のバツの印にする。
            Image(systemName: item.isDone ? "checkmark.circle.fill" : (item.isCancelled ? "xmark.circle" : "circle"))
                .font(.body.weight(isCurrent ? .bold : .regular))
                .foregroundStyle(item.isDone ? AnyShapeStyle(.tint) : (isCurrent ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary)))
        }
        .buttonStyle(.borderless)
        .help(markerHelp(item))
        .accessibilityLabel(markerHelp(item))
    }

    /// 丸を押したときに何が起きるかの説明。
    private func markerHelp(_ item: ChecklistItem) -> String {
        switch item.state {
        case .open: "完了にする"
        case .done: "取りやめにする"
        case .cancelled: "未完了に戻す"
        }
    }

    private func add() {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else {
            return
        }
        Task {
            do {
                try await onAdd(text)
                text = ""
                errorMessage = nil
            } catch let error as DomainError {
                errorMessage = error.message
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    let items = [
        try! ChecklistItem(text: "要件を整理する", isDone: true),
        try! ChecklistItem(text: "画面の案を作る", isDone: true),
        try! ChecklistItem(text: "試しに作ってみる"),
        try! ChecklistItem(text: "使ってみて直す"),
    ]
    Form {
        Section {
            ChecklistTimelineView(items: items, onToggle: { _ in }, onAdd: { _ in }, onRemove: { _ in }, onEdit: { _ in }, onSetCancelled: { _, _ in })
        }
    }
    .formStyle(.grouped)
    .frame(width: 360, height: 360)
}
