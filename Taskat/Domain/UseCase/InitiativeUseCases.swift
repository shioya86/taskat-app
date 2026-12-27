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

    /// すべての取り組みを、作った順に返す。アーカイブしたものも含む。
    func list() async throws -> [Initiative] {
        try await initiatives.fetchAll().sorted { $0.createdAt < $1.createdAt }
    }

    /// すべての取り組みの進み具合を、取り組みの id ごとに返す。Issue のない取り組みも含める。
    func progress() async throws -> [Initiative.ID: InitiativeProgress] {
        let allIssues = try await issues.fetchAll()
        let all = try await initiatives.fetchAll()
        return Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0.progress(of: allIssues)) })
    }

    /// id か名前で取り組みを探す。名前の大文字と小文字は区別しない。
    ///
    /// - Throws: 取り組みがなければ `DomainError.initiativeNameNotFound`。
    func find(_ reference: String) async throws -> Initiative {
        try await initiatives.find(reference)
    }

    /// 取り組みを作る。
    ///
    /// - Throws: 名前が空、長すぎる、同じ名前の取り組みがある（大文字と小文字は区別しない）ときは `DomainError`。
    func create(name: String, body: String = "", targetDate: Date? = nil) async throws -> Initiative {
        let initiative = try Initiative(name: name, body: body, targetDate: targetDate)
        try await checkNoDuplicateName(of: initiative)
        try await initiatives.save(initiative)
        return initiative
    }

    /// 取り組みの名前、説明、目標の日付を変更する。`nil` を渡した値は変えない。名前が規則に違反していれば、ほかの値も変更しない。
    ///
    /// 目標の日付は、`.some(nil)` を渡すと外す。
    ///
    /// - Throws: 取り組みがない、名前が空、長すぎる、ほかの取り組みと同じ名前のときは `DomainError`。
    func update(
        _ initiativeID: Initiative.ID,
        name: String? = nil,
        body: String? = nil,
        targetDate: Date?? = nil
    ) async throws -> Initiative {
        guard var initiative = try await initiatives.fetchAll().first(where: { $0.id == initiativeID }) else {
            throw DomainError.initiativeNotFound(id: initiativeID)
        }
        if let name {
            try initiative.rename(to: name)
        }
        if let body {
            initiative.body = body
        }
        if let targetDate {
            initiative.changeTargetDate(targetDate)
        }
        try await checkNoDuplicateName(of: initiative)
        try await initiatives.save(initiative)
        return initiative
    }

    /// 取り組みをアーカイブする。属する Issue はそのまま残す。
    ///
    /// - Throws: 取り組みがなければ `DomainError.initiativeNotFound`。
    func archive(_ initiativeID: Initiative.ID) async throws -> Initiative {
        try await modify(initiativeID) { $0.archive() }
    }

    /// 取り組みのアーカイブを解除する。
    ///
    /// - Throws: 取り組みがなければ `DomainError.initiativeNotFound`。
    func unarchive(_ initiativeID: Initiative.ID) async throws -> Initiative {
        try await modify(initiativeID) { $0.unarchive() }
    }

    private func modify(_ initiativeID: Initiative.ID, _ change: (inout Initiative) -> Void) async throws -> Initiative {
        guard var initiative = try await initiatives.fetchAll().first(where: { $0.id == initiativeID }) else {
            throw DomainError.initiativeNotFound(id: initiativeID)
        }
        change(&initiative)
        try await initiatives.save(initiative)
        return initiative
    }

    /// 取り組みを削除する。属していた Issue は、取り組みなしになる（Issue の更新日時は変えない）。
    ///
    /// 途中で失敗しても、存在しない取り組みを Issue が指したままにならないよう、Issue から外してから取り組みを消す。
    ///
    /// 取り組みを外した Issue を返す。
    func delete(_ initiativeID: Initiative.ID) async throws -> [Issue] {
        guard try await initiatives.fetchAll().contains(where: { $0.id == initiativeID }) else {
            throw DomainError.initiativeNotFound(id: initiativeID)
        }
        let changed = try await issues.fetchAll()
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

    /// ほかの取り組みに同じ名前（大文字と小文字は区別しない）がないことを確かめる。自分自身とは比べない。
    private func checkNoDuplicateName(of initiative: Initiative) async throws {
        let isDuplicate = try await initiatives.fetchAll().contains {
            $0.id != initiative.id && $0.name.isSameName(as: initiative.name)
        }
        guard !isDuplicate else {
            throw DomainError.duplicateInitiativeName(initiative.name)
        }
    }
}
