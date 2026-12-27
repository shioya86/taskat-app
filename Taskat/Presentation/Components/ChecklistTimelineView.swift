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
/// 丸を押すと完了の印を付け外しできる。削除は、確認のダイアログで確かめてから行う。
/// 並べ替えは、この部品ではなく `ChecklistReorderView` で行う。
struct ChecklistTimelineView: View {
    let items: [ChecklistItem]

    /// 丸が押されたときに呼ばれる。
    let onToggle: (ChecklistItem.ID) -> Void

    /// 「追加」が押されたときに呼ばれる。規則に違反していれば `DomainError` を投げる。
    let onAdd: (_ text: String) async throws -> Void

    /// 削除が確かめられたときに呼ばれる。
    let onRemove: (ChecklistItem.ID) -> Void

    @State private var text = ""
    @State private var errorMessage: String?
    @State private var itemPendingDeletion: ChecklistItem?

    var body: some View {
        let currentID = items.first { !$0.isDone }?.id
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
            index + 1 < items.count ? items[index + 1].isDone : nil
        } ?? false
        return HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 0) {
                // 上の線。完了した項目へつながる線には色を付ける。
                line(isDone: item.isDone)
                    .frame(height: 6)
                    .opacity(isFirst ? 0 : 1)
                marker(item, isCurrent: isCurrent)
                // 下の線。行の高さいっぱいに伸ばし、次の行の上の線につなげる。
                line(isDone: nextIsDone)
                    .frame(maxHeight: .infinity)
            }
            .frame(width: 20)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("#\(number)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 22, alignment: .trailing)
                Text(item.text)
                    .fontWeight(isCurrent ? .semibold : .regular)
                    .foregroundStyle(item.isDone || isCurrent ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 6)
            .padding(.bottom, 14)

            Button {
                itemPendingDeletion = item
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .padding(.top, 6)
            .help("項目を削除")
            .accessibilityLabel("項目を削除")
        }
        // 線を行の高さに合わせて伸ばすため、行の高さを中身から決める。
        .fixedSize(horizontal: false, vertical: true)
        .contextMenu {
            Button("削除…", role: .destructive) {
                itemPendingDeletion = item
            }
        }
    }

    /// 最後の行。項目を追加する入力欄を、タイムラインの続きとして置く。
    private var addRow: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 0) {
                line(isDone: false)
                    .frame(height: 6)
                    .opacity(items.isEmpty ? 0 : 1)
                Image(systemName: "plus.circle")
                    .font(.title3)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .frame(width: 20)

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
            .padding(.top, 4)
        }
    }

    private func line(isDone: Bool) -> some View {
        Rectangle()
            .fill(isDone ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator))
            .frame(width: 2)
    }

    private func marker(_ item: ChecklistItem, isCurrent: Bool) -> some View {
        Button {
            onToggle(item.id)
        } label: {
            // 色で塗るのは完了した項目だけにする。今の項目は、塗らずに濃い輪郭と太い線で示し、完了と見分けやすくする。
            Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                .font(.title3.weight(isCurrent ? .bold : .regular))
                .foregroundStyle(item.isDone ? AnyShapeStyle(.tint) : (isCurrent ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary)))
        }
        .buttonStyle(.borderless)
        .help(item.isDone ? "完了を取り消す" : "完了にする")
        .accessibilityLabel(item.isDone ? "完了を取り消す" : "完了にする")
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
            ChecklistTimelineView(items: items, onToggle: { _ in }, onAdd: { _ in }, onRemove: { _ in })
        }
    }
    .formStyle(.grouped)
    .frame(width: 360, height: 360)
}
