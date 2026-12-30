//
//  DomainErrorMessage.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

nonisolated extension DomainError {
    /// 日時を、API が返す形（ミリ秒までの ISO 8601）で書く。AI がそのまま `expected_updated_at` に使えるようにするため。
    private static func timestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    /// 日付を、API と画面で使う形（例：`2026-12-31`）で書く。
    private static func day(_ date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }

    /// 利用者や AI エージェントに伝えるメッセージ。何が問題で、どうすればよいかを含める。
    ///
    /// 画面と API（REST、MCP）で同じ説明を返すため、Domain に置く。
    var message: String {
        switch self {
        case .emptyStatusName:
            "ステータスの名前を入力してください。"
        case .statusNameTooLong(let length, let limit):
            "ステータスの名前が長すぎます（\(length) / \(limit) 文字）。短い語にしてください。"
        case .statusHasIssues(let name, let count):
            "ステータス「\(name)」には \(count) 件の Issue があります。移動先のステータスを指定してください。"
        case .invalidStatusDestination:
            "移動先には、削除するステータス以外を指定してください。"
        case .duplicateStatusName(let name):
            "「\(name)」という名前のステータスはすでにあります。別の名前にしてください。"
        case .emptyStatusList:
            "ステータスが 1 つもありません。"
        case .lastStatusCannotBeRemoved:
            "ステータスは最低 1 つ必要です。先に別のステータスを追加してください。"
        case .statusNotFound:
            "ステータスが見つかりません。"
        case .statusIndexOutOfRange(_, let validRange):
            "ステータスの位置は \(validRange.lowerBound) から \(validRange.upperBound) の範囲で指定してください。"
        case .invalidProjectKey:
            "キーは英大文字で始まり、英大文字と数字だけからなる 2〜10 文字にしてください（例：WORK、WEB2）。"
        case .emptyProjectName:
            "プロジェクトの名前を入力してください。"
        case .duplicateProjectKey(let key):
            "キー「\(key)」のプロジェクトはすでにあります。別のキーにしてください。"
        case .linkNotFound:
            "指定されたリンクは、この Issue にありません。"
        case .checklistItemNotFound:
            "指定されたチェックリストの項目は、この Issue にありません。"
        case .commentNotFound:
            "指定されたコメントは、この Issue にありません。"
        case .issueModified(_, let current):
            "この Issue は、読み込んだ後に変更されています（今の更新日時：\(Self.timestamp(current))）。最新の内容を読み込み直してから、もう一度変更してください。"
        case .projectKeyNotFound(let key):
            "キー「\(key)」のプロジェクトはありません。"
        case .issueKeyNotFound(let key):
            "課題キー「\(key)」の Issue はありません。"
        case .statusNameNotFound(let name):
            "「\(name)」という名前のステータスはありません。"
        case .labelNameNotFound(let name):
            "「\(name)」という名前のラベルはありません。"
        case .projectNotFound:
            "プロジェクトが見つかりません。"
        case .projectArchived(let name):
            "プロジェクト「\(name)」はアーカイブ済みのため、Issue を追加できません。先にアーカイブを解除してください。"
        case .invalidIssueKey(let text):
            "課題キー「\(text)」の形式が正しくありません（例：WORK-12）。"
        case .invalidIssueNumber:
            "Issue の番号は 1 以上にしてください。"
        case .emptyIssueTitle:
            "タイトルを入力してください。"
        case .issueTitleTooLong(let length, let limit):
            "タイトルが長すぎます（\(length) / \(limit) 文字）。要点だけの短い文にしてください。"
        case .startDateAfterDueDate:
            "開始日は、期限と同じ日か、それより前にしてください。"
        case .checklistDueDateAfterIssue(let text, let dueDate, let issueDueDate):
            "チェックリストの項目「\(text)」の期限（\(Self.day(dueDate))）が、Issue の期限（\(Self.day(issueDueDate))）より後になります。項目の期限を Issue の期限以前にするか、Issue の期限を延ばしてください。"
        case .invalidFiscalQuarter(let quarter):
            "四半期は 1〜4 で指定してください（\(quarter) が指定されました）。第 1 四半期は 4〜6 月です。"
        case .invalidFiscalHalf(let half):
            "半期は 1（上期、4〜9 月）か 2（下期、10〜3 月）で指定してください（\(half) が指定されました）。"
        case .reportStartAfterEnd:
            "期間の開始の日は、終了の日と同じ日か、それより前にしてください。"
        case .emptyLabelName:
            "ラベルの名前を入力してください。"
        case .labelNameTooLong(let length, let limit):
            "ラベルの名前が長すぎます（\(length) / \(limit) 文字）。短い語にしてください。"
        case .duplicateLabelName(let name):
            "「\(name)」という名前のラベルはすでにあります。別の名前にしてください。"
        case .labelNotFound:
            "ラベルが見つかりません。"
        case .ambiguousLabelName(let name):
            "「\(name)」という名前のラベルが、複数のプロジェクトにあります。名前の代わりに id で指定してください。"
        case .labelNotAvailable(let name, let project):
            "ラベル「\(name)」はほかのプロジェクトのラベルのため、プロジェクト「\(project)」の Issue には付けられません。"
                + "プロジェクト「\(project)」にラベルを作るか、「\(name)」をすべてのプロジェクトで使うラベルに変えてください。"
        case .emptyInitiativeName:
            "取り組みの名前を入力してください。"
        case .initiativeNameTooLong(let length, let limit):
            "取り組みの名前が長すぎます（\(length) / \(limit) 文字）。短い名前にしてください。"
        case .duplicateInitiativeName(let name):
            "「\(name)」という名前の取り組みはすでにあります。別の名前にしてください。"
        case .initiativeNotFound:
            "取り組みが見つかりません。"
        case .initiativeNameNotFound(let name):
            "「\(name)」という名前の取り組みはありません。"
        case .issueNotFound:
            "Issue が見つかりません。"
        case .invalidLinkURL:
            "URL は http:// か https:// で始まる形で入力してください（例：https://example.com/）。"
        case .linkTitleTooLong(let length, let limit):
            "リンクの表示名が長すぎます（\(length) / \(limit) 文字）。"
        case .duplicateLink:
            "同じ URL のリンクがすでにあります。"
        case .emptyChecklistItem:
            "チェックリストの項目を入力してください。"
        case .checklistItemTooLong(let length, let limit):
            "チェックリストの項目が長すぎます（\(length) / \(limit) 文字）。項目を分けてください。"
        case .checklistNoteTooLong(let length, let limit):
            "チェックリストの項目のやることが長すぎます（\(length) / \(limit) 文字）。"
        case .checklistPrerequisiteTooLong(let length, let limit):
            "チェックリストの項目の先に終わらせることが長すぎます（\(length) / \(limit) 文字）。"
        case .resolutionRequiresDoneStatus:
            "完了理由は、完了のカテゴリのステータスにある Issue にだけ付けられます。完了のカテゴリのステータスへ移すときに指定してください。"
        case .emptyRemoteValue(let field):
            "\(field) を指定してください。空にはできません。"
        case .remoteValueTooLong(let field, let length, let limit):
            "\(field) が長すぎます（\(length) / \(limit) 文字）。"
        case .remoteTitleTooLongForIssue(let length, let limit):
            "リモートのタイトルが、Taskat のタイトルの上限より長いです（\(length) / \(limit) 文字）。title に \(limit) 文字以内の短いタイトルを指定してください。"
        case .issueNotSynced(let key):
            "\(key) は同期の Issue ではないため、取り込み元を更新できません。リモートの Issue は、取り込んで起票してください。"
        case .emptyCommentBody:
            "コメントを入力してください。"
        case .commentBodyTooLong(let length, let limit):
            "コメントが長すぎます（\(length) / \(limit) 文字）。"
        case .initiativeArchived(let name):
            "取り組み「\(name)」はアーカイブされているため、Issue を入れられません。入れるには、先にアーカイブを解除してください。"
        }
    }
}
