//
//  InitiativeUseCases.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 取り組みに対する操作。
nonisolated struct InitiativeUseCases: Sendable {
    let initiatives: any InitiativeRepository
    let issues: any IssueRepository
    let projects: any ProjectRepository

    /// すべての取り組みを、作った順に返す。
    func list() async throws -> [Initiative] {
        try await initiatives.fetchAll().sorted { $0.createdAt < $1.createdAt }
    }

    /// プロジェクトの取り組みを、作った順に返す。
    func list(in projectID: Project.ID) async throws -> [Initiative] {
        try await initiatives.fetchAll(projectID: projectID).sorted { $0.createdAt < $1.createdAt }
    }

    /// プロジェクトの取り組みを、id か名前で探す。名前の大文字と小文字は区別しない。
    ///
    /// - Throws: 取り組みがなければ `DomainError.initiativeNameNotFound`。
    func find(_ reference: String, in projectID: Project.ID) async throws -> Initiative {
        try await initiatives.find(reference, in: projectID)
    }

    /// 取り組みを作る。
    ///
    /// - Throws: プロジェクトがない、名前が空、長すぎる、同じプロジェクトに同じ名前の取り組みがある
    ///   （大文字と小文字は区別しない）ときは `DomainError`。
    func create(in projectID: Project.ID, name: String, body: String = "") async throws -> Initiative {
        guard try await projects.fetchAll().contains(where: { $0.id == projectID }) else {
            throw DomainError.projectNotFound(id: projectID)
        }
        let initiative = try Initiative(projectID: projectID, name: name, body: body)
        try await checkNoDuplicateName(of: initiative)
        try await initiatives.save(initiative)
        return initiative
    }

    /// 取り組みの名前と説明を変更する。`nil` を渡した値は変えない。名前が規則に違反していれば、説明も変更しない。
    ///
    /// - Throws: 取り組みがない、名前が空、長すぎる、同じプロジェクトのほかの取り組みと同じ名前のときは `DomainError`。
    func update(_ initiativeID: Initiative.ID, name: String? = nil, body: String? = nil) async throws -> Initiative {
        guard var initiative = try await initiatives.fetchAll().first(where: { $0.id == initiativeID }) else {
            throw DomainError.initiativeNotFound(id: initiativeID)
        }
        if let name {
            try initiative.rename(to: name)
        }
        if let body {
            initiative.body = body
        }
        try await checkNoDuplicateName(of: initiative)
        try await initiatives.save(initiative)
        return initiative
    }

    /// 取り組みを削除する。属していた Issue は、取り組みなしになる（Issue の更新日時は変えない）。
    ///
    /// 途中で失敗しても、存在しない取り組みを Issue が指したままにならないよう、Issue から外してから取り組みを消す。
    ///
    /// 取り組みを外した Issue を返す。
    func delete(_ initiativeID: Initiative.ID) async throws -> [Issue] {
        guard let initiative = try await initiatives.fetchAll().first(where: { $0.id == initiativeID }) else {
            throw DomainError.initiativeNotFound(id: initiativeID)
        }
        let changed = try await issues.fetchAll(projectID: initiative.projectID)
            .filter { $0.initiativeID == initiativeID }
            .map { issue in
                var issue = issue
                issue.detachInitiative()
                return issue
            }
        try await issues.save(changed)
        try await initiatives.delete(id: initiativeID)
        return changed
    }

    /// 同じプロジェクトのほかの取り組みに、同じ名前（大文字と小文字は区別しない）がないことを確かめる。自分自身とは比べない。
    private func checkNoDuplicateName(of initiative: Initiative) async throws {
        let isDuplicate = try await initiatives.fetchAll(projectID: initiative.projectID).contains {
            $0.id != initiative.id && $0.name.isSameName(as: initiative.name)
        }
        guard !isDuplicate else {
            throw DomainError.duplicateInitiativeName(initiative.name)
        }
    }
}
