//
//  InitiativeProgress.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 取り組みの進み具合。属する Issue のうち、完了のカテゴリのステータスにあるもの（完了日時のあるもの）を終わったものとして数える。
/// 「修正しない」で終えた Issue も、終わったものに含める。
nonisolated struct InitiativeProgress: Equatable, Sendable {
    /// 属する Issue の数。
    let issueCount: Int

    /// 属する Issue のうち、終わったものの数。
    let completedCount: Int

    /// 終わった割合（0〜1）。Issue がなければ 0。
    var fraction: Double {
        issueCount == 0 ? 0 : Double(completedCount) / Double(issueCount)
    }

    /// Issue が 1 つ以上あり、すべて終わっているか。
    var isFinished: Bool {
        issueCount > 0 && completedCount == issueCount
    }
}
