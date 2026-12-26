//
//  DomainErrorMessage.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

extension DomainError {
    /// 画面に表示するメッセージ。何が問題で、どうすればよいかを含める。
    ///
    /// Domain は画面の言葉を持たないため、メッセージへの変換は Presentation 層で行う。
    var message: String {
        switch self {
        case .emptyStatusName:
            "ステータスの名前を入力してください。"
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
        case .projectNotFound:
            "プロジェクトが見つかりません。"
        case .invalidIssueKey(let text):
            "課題キー「\(text)」の形式が正しくありません（例：WORK-12）。"
        case .invalidIssueNumber:
            "Issue の番号は 1 以上にしてください。"
        case .emptyIssueTitle:
            "タイトルを入力してください。"
        case .issueTitleTooLong(let length, let limit):
            "タイトルが長すぎます（\(length) / \(limit) 文字）。要点だけの短い文にしてください。"
        case .emptyLabelName:
            "ラベルの名前を入力してください。"
        case .labelNameTooLong(let length, let limit):
            "ラベルの名前が長すぎます（\(length) / \(limit) 文字）。短い語にしてください。"
        case .duplicateLabelName(let name):
            "「\(name)」という名前のラベルはすでにあります。別の名前にしてください。"
        case .labelNotFound:
            "ラベルが見つかりません。"
        }
    }
}
