//
//  SidebarItem.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

/// サイドバーで選べる項目。選んだ項目に応じて、カンバンに表示する Issue が決まる。
enum SidebarItem: Hashable {
    /// 全プロジェクトのすべての Issue。
    case allIssues

    /// 全プロジェクトの、「すぐやる」の印のある Issue。
    case flagged

    /// 指定されたプロジェクトの Issue。
    case project(Project.ID)

    /// 取り組みの一覧。カンバンの代わりに、取り組みごとの進み具合を並べる。
    case initiatives

    /// レポート。期間内に完了した Issue を、取り組みごとに並べる。
    case report
}
