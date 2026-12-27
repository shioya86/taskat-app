//
//  BackupData.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 書き出すデータの全体。Taskat に保存しているものを、すべて Domain の型で持つ。
nonisolated struct BackupData: Sendable {
    /// プロジェクト。サイドバーの並び順。
    let projects: [Project]

    /// プロジェクトごとの、これまでに振った課題の番号の最大値。消した Issue の番号を使い回さないために持つ。
    let lastIssueNumbers: [Project.ID: Int]

    /// ステータス。カンバンの左から右の順。
    let statusList: StatusList

    let labels: [IssueLabel]
    let initiatives: [Initiative]
    let issues: [Issue]
    let comments: [IssueComment]
}

/// データの書き出しと取り込み。
nonisolated struct BackupUseCases: Sendable {
    let projects: any ProjectRepository
    let issues: any IssueRepository
    let comments: any CommentRepository
    let statuses: any StatusRepository
    let labels: any LabelRepository
    let initiatives: any InitiativeRepository
    let dataStore: any DataReplacementRepository

    /// 保存しているデータをすべて読む。アーカイブしたプロジェクトとその Issue も含める。
    func export() async throws -> BackupData {
        BackupData(
            projects: try await projects.fetchAll(),
            lastIssueNumbers: try await projects.lastIssueNumbers(),
            statusList: try await statuses.fetch() ?? .defaults(),
            labels: try await labels.fetchAll(),
            initiatives: try await initiatives.fetchAll(),
            issues: try await issues.fetchAll(),
            comments: try await comments.fetchAll()
        )
    }

    /// 書き出しのファイル（JSON）を読み、全件を Domain の規則で確かめる。保存しているデータは変えない。
    ///
    /// 置き換える前に、ファイルの中身（件数）を利用者に示すために使う。
    ///
    /// - Throws: ファイルが読めない、値が規則に合わない、参照先がないときは `DomainError`。
    func read(_ fileData: Data) throws -> BackupData {
        try BackupFile.decoded(from: fileData).backupData()
    }

    /// 保存しているデータを、すべて `data`（`read(_:)` で読んだもの）で置き換える。途中で失敗したら、何も変えない。
    func restore(_ data: BackupData) async throws {
        try await dataStore.replaceAll(with: data)
    }
}
