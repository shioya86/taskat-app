//
//  IssueFilter.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

/// カンバンの絞り込みの条件。複数の条件は、すべてに合う Issue だけを出す。
///
/// 隠れた Issue に気付かないことを防ぐため、保存しない。
struct IssueFilter: Equatable {
    /// 優先度が「高」の Issue に絞る。
    var isHighPriority = false

    /// 期限が近い Issue に絞る。過ぎたものも含む。
    var isDueSoon = false

    /// どれかが付いている Issue に絞るラベル。空なら絞らない。
    var labelIDs: Set<IssueLabel.ID> = []

    var isActive: Bool {
        self != IssueFilter()
    }

    func matches(_ issue: Issue, statusCategory: StatusCategory) -> Bool {
        (!isHighPriority || issue.priority == .high)
            && (!isDueSoon || issue.isDueSoon(statusCategory: statusCategory))
            && (labelIDs.isEmpty || !labelIDs.isDisjoint(with: issue.labelIDs))
    }
}
