//
//  ChecklistItem.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue の中のチェックリストの 1 項目。状態（未完了、完了、取りやめ）と、やることの詳細、先に終わらせることを持つ。
///
/// サブタスクと違い、ステータスや期限は持たない。Issue の中の小さな手順を並べるために使う。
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

    /// - Throws: 文が空なら `DomainError.emptyChecklistItem`、長すぎれば `DomainError.checklistItemTooLong`。
    ///   やることの詳細が長すぎれば `DomainError.checklistNoteTooLong`。
    ///   先に終わらせることが長すぎれば `DomainError.checklistPrerequisiteTooLong`。
    init(id: UUID = UUID(), text: String, isDone: Bool = false, note: String = "", prerequisite: String = "") throws {
        try self.init(id: id, text: text, state: isDone ? .done : .open, note: note, prerequisite: prerequisite)
    }

    /// - Throws: `init(id:text:isDone:note:prerequisite:)` と同じ。
    init(id: UUID = UUID(), text: String, state: ChecklistItemState, note: String = "", prerequisite: String = "") throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw DomainError.emptyChecklistItem
        }
        guard trimmed.count <= Self.textLimit else {
            throw DomainError.checklistItemTooLong(length: trimmed.count, limit: Self.textLimit)
        }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedNote.count <= Self.noteLimit else {
            throw DomainError.checklistNoteTooLong(length: trimmedNote.count, limit: Self.noteLimit)
        }
        self.id = id
        self.text = trimmed
        self.state = state
        let trimmedPrerequisite = prerequisite.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPrerequisite.count <= Self.prerequisiteLimit else {
            throw DomainError.checklistPrerequisiteTooLong(length: trimmedPrerequisite.count, limit: Self.prerequisiteLimit)
        }
        self.note = trimmedNote
        self.prerequisite = trimmedPrerequisite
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
