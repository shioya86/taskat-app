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

    /// 指定された取り組みに属する、全プロジェクトの Issue。
    case initiative(Initiative.ID)
}
