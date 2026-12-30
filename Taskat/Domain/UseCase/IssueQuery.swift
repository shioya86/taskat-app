//
//  IssueQuery.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue の一覧を絞り込む条件。指定しなかった条件では絞り込まない。
///
/// AI エージェントや人間が指定しやすいよう、プロジェクトはキー、ステータスとラベルは名前で指定する。
nonisolated struct IssueQuery: Sendable {
    /// プロジェクトのキー（例：`WORK`）。大文字と小文字は区別しない。
    var projectKey: String?

    /// ステータスの名前（例：`In Progress`）。大文字と小文字は区別しない。
    var statusName: String?

    /// ステータスのカテゴリ。
    var category: StatusCategory?

    /// ラベルの名前。大文字と小文字は区別しない。
    var labelName: String?

    /// 優先度。
    var priority: IssuePriority?

    /// 期限が近い（Issue の期限か、未完了のチェックリストの項目の期限が 3 日後まで。過ぎたものも含む）か。
    /// `true` なら近い Issue だけ、`false` ならそれ以外の Issue だけに絞る。完了した Issue は、近いとしない。
    var isDueSoon: Bool?

    /// 「すぐやる」の印。`true` なら印のある Issue だけ、`false` なら印のない Issue だけに絞る。
    var isFlagged: Bool?

    /// 同期の Issue か。`true` なら同期の Issue だけ、`false` なら通常の Issue だけに絞る。
    var isSynced: Bool?

    /// 要確認（完了かどうかが Taskat とリモートで食い違っている）か。`true` なら要確認の同期の Issue だけに絞る。
    var needsReview: Bool?

    /// アーカイブしたプロジェクトの Issue も含めるか。プロジェクトのキーを指定したときは、この値によらず含める。
    var includeArchived = false
}
