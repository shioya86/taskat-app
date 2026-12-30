//
//  ChecklistItem.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue の中のチェックリストの 1 項目。状態（未完了、完了、取りやめ）と、やることの詳細、先に終わらせること、期限を持つ。
///
/// サブタスクと違い、ステータス、優先度、ラベルは持たない。Issue の中の小さな手順を並べるために使う。
nonisolated struct ChecklistItem: Identifiable, Equatable, Sendable {
    /// 項目の文の最大文字数。
    static let textLimit = 100

    /// やることの詳細の最大文字数。
    static let noteLimit = 2000

    /// 先に終わらせることの最大文字数。
    static let prerequisiteLimit = 500

    /// 内部の識別子。
    let id: UUID

    /// 項目の文。前後の空白を取り除いた値を保持する。
    let text: String

    /// 状態。
    var state: ChecklistItemState

    /// 完了したかどうか。`true` にすると完了、`false` にすると未完了になる。
    var isDone: Bool {
        get { state == .done }
        set { state = newValue ? .done : .open }
    }

    /// 取りやめたかどうか。
    var isCancelled: Bool {
        state == .cancelled
    }

    /// まだ終わっていない（完了も取りやめもしていない）かどうか。
    var isOpen: Bool {
        state == .open
    }

    /// やることの詳細。プレーンテキストで、空でもよい。前後の空白と改行を取り除いた値を保持する。
    let note: String

    /// 先に終わらせること（例：「#23 の後」）。文章で書き、空でもよい。前後の空白と改行を取り除いた値を保持する。
    ///
    /// 項目どうしのつながりは、画面や AI エージェントが文章として読むものとし、アプリは解釈しない。
    let prerequisite: String

    /// 期限（この日までに終える日付）。その日の始まりの時刻で持つ。決めていなければ `nil`。
    ///
    /// 未完了の項目の期限は、Issue の期限より後にできない。この規則は `Issue` が守る。
    let dueDate: Date?

    /// - Throws: 文が空なら `DomainError.emptyChecklistItem`、長すぎれば `DomainError.checklistItemTooLong`。
    ///   やることの詳細が長すぎれば `DomainError.checklistNoteTooLong`。
    ///   先に終わらせることが長すぎれば `DomainError.checklistPrerequisiteTooLong`。
    init(id: UUID = UUID(), text: String, isDone: Bool = false, note: String = "", prerequisite: String = "", dueDate: Date? = nil) throws {
        try self.init(id: id, text: text, state: isDone ? .done : .open, note: note, prerequisite: prerequisite, dueDate: dueDate)
    }

    /// - Throws: `init(id:text:isDone:note:prerequisite:dueDate:)` と同じ。
    init(id: UUID = UUID(), text: String, state: ChecklistItemState, note: String = "", prerequisite: String = "", dueDate: Date? = nil) throws {
        self.id = id
        self.text = try text.validatedText(
            limit: Self.textLimit,
            ifEmpty: .emptyChecklistItem,
            ifTooLong: DomainError.checklistItemTooLong
        )
        self.state = state
        self.note = try note.validatedText(limit: Self.noteLimit, ifEmpty: nil, ifTooLong: DomainError.checklistNoteTooLong)
        self.prerequisite = try prerequisite.validatedText(
            limit: Self.prerequisiteLimit,
            ifEmpty: nil,
            ifTooLong: DomainError.checklistPrerequisiteTooLong
        )
        self.dueDate = dueDate.map { Calendar.current.startOfDay(for: $0) }
    }
}

/// チェックリストの項目の状態。
nonisolated enum ChecklistItemState: String, Sendable, CaseIterable {
    /// 未完了。
    case open
    /// 完了。
    case done
    /// 取りやめ。やらないことにした。今の項目にも、進み具合にも数えない。
    case cancelled
}

nonisolated extension Array where Element == ChecklistItem {
    /// 今の項目。上から見て最初の、まだ終わっていない（完了も取りやめもしていない）項目。
    var currentItem: ChecklistItem? {
        first(where: \.isOpen)
    }

    /// カードに出す項目。期限が近いか過ぎた未完了の項目があれば、期限が一番早いもの。なければ今の項目。
    ///
    /// 今の項目より後ろに、先に期限を迎える項目があっても、見落とさないようにするため。
    func itemForCard(now: Date = .now) -> ChecklistItem? {
        let urgent = filter { item in
            guard item.isOpen, let dueDate = item.dueDate else {
                return false
            }
            return DueStatus(dueDate: dueDate, now: now) != .later
        }
        return urgent.min { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) } ?? currentItem
    }

    /// 終わった（完了か取りやめの）項目の数。進み具合の表示に使う。
    var finishedCount: Int {
        count { !$0.isOpen }
    }
}
