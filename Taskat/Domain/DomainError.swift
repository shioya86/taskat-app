//
//  DomainError.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Domain の規則に違反したときに投げるエラー。
///
/// 呼び出し側（画面、REST、MCP）は、このエラーをそれぞれの表現に変換して利用者や AI エージェントに返す。
nonisolated enum DomainError: Error, Equatable, Sendable {
    /// ステータスの名前が空（前後の空白を除いて 0 文字）だった。
    case emptyStatusName

    /// ステータスの名前が上限の文字数を超えた。
    case statusNameTooLong(length: Int, limit: Int)

    /// Issue が残っているステータスを、移動先を指定せずに削除しようとした。
    case statusHasIssues(name: String, count: Int)

    /// 削除するステータスの Issue の移動先に、削除するステータス自身を指定した。
    case invalidStatusDestination

    /// 同じ名前のステータスがすでにある。名前の比較では大文字と小文字を区別しない。
    case duplicateStatusName(String)

    /// ステータスが 1 つもない一覧を作ろうとした。
    case emptyStatusList

    /// 最後の 1 つのステータスを削除しようとした。ステータスは最低 1 つ必要である。
    case lastStatusCannotBeRemoved

    /// 指定された id のステータスが見つからない。
    case statusNotFound(id: UUID)

    /// ステータスの移動先の位置が範囲外だった。
    case statusIndexOutOfRange(index: Int, validRange: ClosedRange<Int>)

    /// プロジェクトのキーの形式が正しくない。
    /// キーは英大文字で始まり、英大文字と数字だけからなる 2 文字以上 10 文字以下の文字列である。
    case invalidProjectKey(String)

    /// 指定された id のリンクが Issue にない。
    case linkNotFound(id: UUID)

    /// 指定された id のチェックリストの項目が Issue にない。
    case checklistItemNotFound(id: UUID)

    /// 指定された id のコメントが Issue にない。
    case commentNotFound(id: UUID)

    /// 変更しようとした Issue が、読み込んだ後にほかの操作で変更されていた。
    /// `expected` は呼び出し側が示した更新日時、`current` は保存されている更新日時。
    case issueModified(expected: Date, current: Date)

    /// 指定されたキーのプロジェクトが見つからない。
    case projectKeyNotFound(String)

    /// 指定された課題キーの Issue が見つからない。
    case issueKeyNotFound(String)

    /// 指定された名前のステータスが見つからない。
    case statusNameNotFound(String)

    /// 指定された名前のラベルが見つからない。
    case labelNameNotFound(String)

    /// プロジェクトの名前が空（前後の空白を除いて 0 文字）だった。
    case emptyProjectName

    /// 同じキーのプロジェクトがすでにある。
    case duplicateProjectKey(String)

    /// 指定された id のプロジェクトが見つからない。
    case projectNotFound(id: UUID)

    /// アーカイブしたプロジェクトに Issue を追加しようとした。
    case projectArchived(name: String)

    /// 課題キーの形式が正しくない。課題キーはプロジェクトのキーと 1 以上の番号をハイフンでつないだ文字列である（例：`PROJ-12`）。
    case invalidIssueKey(String)

    /// Issue の番号が 1 未満だった。
    case invalidIssueNumber(Int)

    /// Issue のタイトルが空（前後の空白を除いて 0 文字）だった。
    case emptyIssueTitle

    /// Issue のタイトルが長すぎる。タイトルは要点だけの短い文にする。
    case issueTitleTooLong(length: Int, limit: Int)

    /// Issue の開始日が期限より後だった。
    case startDateAfterDueDate

    /// 未完了のチェックリストの項目の期限が、Issue の期限より後だった。
    case checklistDueDateAfterIssue(text: String, dueDate: Date, issueDueDate: Date)

    /// レポートの四半期の番号が 1〜4 でなかった。
    case invalidFiscalQuarter(Int)

    /// レポートの半期の番号が 1 か 2 でなかった。
    case invalidFiscalHalf(Int)

    /// レポートの任意の期間で、開始の日が終了の日より後だった。
    case reportStartAfterEnd

    /// ラベルの名前が空（前後の空白を除いて 0 文字）だった。
    case emptyLabelName

    /// ラベルの名前が長すぎる。ラベルは短い語にする。
    case labelNameTooLong(length: Int, limit: Int)

    /// 同じ名前のラベルがすでにある。名前の比較では大文字と小文字を区別しない。
    case duplicateLabelName(String)

    /// 指定された id のラベルが見つからない。
    case labelNotFound(id: UUID)

    /// 名前だけでは、どのプロジェクトのラベルかが決まらない。
    case ambiguousLabelName(String)

    /// ほかのプロジェクトのラベルを、Issue に付けようとした。
    case labelNotAvailable(name: String, project: String)

    /// 取り組みの名前が空（前後の空白を除いて 0 文字）だった。
    case emptyInitiativeName

    /// 取り組みの名前が長すぎる。
    case initiativeNameTooLong(length: Int, limit: Int)

    /// 同じ名前の取り組みがすでにある。名前の比較では大文字と小文字を区別しない。
    case duplicateInitiativeName(String)

    /// 指定された id の取り組みが見つからない。
    case initiativeNotFound(id: UUID)

    /// 指定された名前の取り組みが見つからない。
    case initiativeNameNotFound(String)

    /// 指定された id の Issue が見つからない。
    case issueNotFound(id: UUID)

    /// リンクの URL の形式が正しくない。URL は `http` か `https` で始まる。
    case invalidLinkURL(String)

    /// リンクの表示名が長すぎる。
    case linkTitleTooLong(length: Int, limit: Int)

    /// 同じ URL のリンクが、その Issue やプロジェクトにすでにある。
    case duplicateLink(URL)

    /// チェックリストの項目の文が空（前後の空白を除いて 0 文字）だった。
    case emptyChecklistItem

    /// チェックリストの項目の文が長すぎる。
    case checklistItemTooLong(length: Int, limit: Int)

    /// チェックリストの項目のやることの詳細が長すぎる。
    case checklistNoteTooLong(length: Int, limit: Int)

    /// チェックリストの項目の先に終わらせることが長すぎる。
    case checklistPrerequisiteTooLong(length: Int, limit: Int)

    /// 完了のカテゴリのステータスでない Issue に、完了理由を付けようとした。
    case resolutionRequiresDoneStatus

    /// 取り込み元の値（サービスの名前、外部の ID、リモートのステータス、リモートのタイトル）が空だった。
    case emptyRemoteValue(field: String)

    /// 取り込み元の値が長すぎる。
    case remoteValueTooLong(field: String, length: Int, limit: Int)

    /// リモートの Issue を新しく取り込むときに、リモートのタイトルが Taskat のタイトルの上限より長く、短いタイトルの指定もなかった。
    case remoteTitleTooLongForIssue(length: Int, limit: Int)

    /// 同期の Issue でない Issue の、取り込み元を更新しようとした。
    case issueNotSynced(key: String)

    /// コメントの本文が空（前後の空白と改行を除いて 0 文字）だった。
    case emptyCommentBody

    /// コメントの本文が長すぎる。
    case commentBodyTooLong(length: Int, limit: Int)

    /// アーカイブした取り組みに、Issue を入れようとした。
    case initiativeArchived(name: String)
}
