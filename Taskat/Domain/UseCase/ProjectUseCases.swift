//
//  ProjectUseCases.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// プロジェクトに対する操作。画面と、REST と MCP の入口から呼ぶ。
///
/// 複数のデータにまたがる規則（キーの重複の禁止、削除のときに Issue、コメント、ラベル、ステータスもまとめて消すこと）を守る。
nonisolated struct ProjectUseCases: Sendable {
    let projects: any ProjectRepository
    let issues: any IssueRepository
    let comments: any CommentRepository
    let labels: any LabelRepository
    let statuses: any StatusRepository

    /// すべてのプロジェクトを、サイドバーの並び順で返す。アーカイブしたものも含む。
    func list() async throws -> [Project] {
        try await projects.fetchAll()
    }

    /// キーでプロジェクトを探す。大文字と小文字は区別しない。
    ///
    /// - Throws: キーの形式が正しくない、プロジェクトがないときは `DomainError`。
    func find(key: String) async throws -> Project {
        try await projects.find(key: key)
    }

    /// プロジェクトを作る。並び順の末尾に入る。ステータスは、初期値（To Do、In Progress、Done）を用意する。
    ///
    /// - Throws: キーの形式が正しくない、同じキーのプロジェクトがある、名前が空、
    ///   同じ URL のリンクがあるときは `DomainError`。
    func create(
        name: String,
        key: String,
        body: String = "",
        links: [ExternalLink] = [],
        color: PaletteColor = .blue,
        icon: ProjectIcon = .folder
    ) async throws -> Project {
        let projectKey = try ProjectKey(key)
        guard try await !projects.fetchAll().contains(where: { $0.key == projectKey }) else {
            throw DomainError.duplicateProjectKey(projectKey.rawValue)
        }
        let project = try Project(key: projectKey, name: name, body: body, links: links, color: color, icon: icon)
        try await projects.save(project)
        try await statuses.save(.defaults(), projectID: project.id)
        return project
    }

    /// プロジェクトの名前、説明、リンク、色、アイコンをまとめて変更する。どれかが規則に違反していれば、どれも変更しない。
    ///
    /// - Throws: プロジェクトがない、名前が空、同じ URL のリンクがあるときは `DomainError`。
    func update(
        _ projectID: Project.ID,
        name: String,
        body: String,
        links: [ExternalLink],
        color: PaletteColor,
        icon: ProjectIcon
    ) async throws -> Project {
        var project = try await find(projectID)
        try project.rename(to: name)
        project.updateBody(body)
        try project.replaceLinks(with: links)
        project.color = color
        project.icon = icon
        try await projects.save(project)
        return project
    }

    /// プロジェクトの並び順を、渡した id の順にする。渡さなかったプロジェクトは、その後ろに今の順で並ぶ。
    func reorder(_ projectIDs: [Project.ID]) async throws {
        try await projects.saveOrder(projectIDs)
    }

    /// プロジェクトをアーカイブする。
    ///
    /// - Throws: プロジェクトがなければ `DomainError.projectNotFound`。
    func archive(_ projectID: Project.ID) async throws {
        var project = try await find(projectID)
        project.archive()
        try await projects.save(project)
    }

    /// プロジェクトのアーカイブを解除する。アーカイブしていないプロジェクトの並びの末尾に戻す。
    ///
    /// - Throws: プロジェクトがなければ `DomainError.projectNotFound`。
    func unarchive(_ projectID: Project.ID) async throws {
        var project = try await find(projectID)
        project.unarchive()
        try await projects.save(project)

        let all = try await projects.fetchAll()
        let active = all.filter { !$0.isArchived && $0.id != projectID }.map(\.id)
        try await projects.saveOrder(active + [projectID])
    }

    /// プロジェクトを削除する。所属する Issue と、その Issue のコメント、プロジェクトのラベルとステータスもまとめて削除する。
    ///
    /// 途中で失敗しても、プロジェクトだけが残って Issue が消えた状態にならないよう、コメント、Issue、ラベル、ステータス、プロジェクトの順に消す。
    func delete(_ projectID: Project.ID) async throws {
        let issueIDs = Set(try await issues.fetchAll(projectID: projectID).map(\.id))
        try await comments.deleteAll(issueIDs: issueIDs)
        try await issues.deleteAll(projectID: projectID)
        for label in try await labels.fetchAll() where label.projectID == projectID {
            try await labels.delete(id: label.id)
        }
        try await statuses.deleteAll(projectID: projectID)
        try await projects.delete(id: projectID)
    }

    private func find(_ projectID: Project.ID) async throws -> Project {
        guard let project = try await projects.fetchAll().first(where: { $0.id == projectID }) else {
            throw DomainError.projectNotFound(id: projectID)
        }
        return project
    }
}
