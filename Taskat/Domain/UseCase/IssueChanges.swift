//
//  IssueChanges.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue の複数の項目をまとめて変えるときの、変更の内容。`nil` の項目は変えない。
///
/// 開始日、期限、優先度、取り組みは「外す」こともできるため、二重の省略可能な型にする。
/// `nil` なら変えない、`.some(nil)` なら外す、`.some(値)` ならその値にする。
nonisolated struct IssueChanges: Sendable {
    var title: String?
    var body: String?
    var startDate: Date??
    var dueDate: Date??
    var priority: IssuePriority??
    var isFlagged: Bool?
    var labelIDs: Set<IssueLabel.ID>?
    /// 属する取り組み。`.some(nil)` で取り組みから外す。
    var initiativeID: Initiative.ID??
    /// 完了理由。完了のカテゴリのステータスにある Issue にだけ指定できる。
    var resolution: IssueResolution?
}
