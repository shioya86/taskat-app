//
//  StatusCategory.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

/// ステータスが、未着手、進行中、完了のどれにあたるか。
///
/// ステータスの名前は利用者が自由に付けられるため、名前だけでは完了したかどうかを判別できない。
/// カテゴリを持たせることで、名前によらず `done` 以外を未完了として扱える。
nonisolated enum StatusCategory: String, Sendable, CaseIterable {
    /// 未着手
    case todo
    /// 進行中
    case inProgress
    /// 完了
    case done
}
