//
//  Repositories.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// リポジトリは、Domain のエンティティを保存し、読み込むための約束ごと（プロトコル）である。
// Domain にはプロトコルだけを置き、実装は Data 層（SQLite、メモリ上）に置く。
// 業務の規則はユースケースが守り、リポジトリは保存と読み込みだけを受け持つ。
//
// 実装はアクターなど、メインスレッド以外で動くことがあるため、メソッドはすべて async にする。

/// プロジェクトの保存先。
nonisolated protocol ProjectRepository: Sendable {
    /// すべてのプロジェクトを、サイドバーの並び順で返す。アーカイブしたものも含む。
    func fetchAll() async throws -> [Project]

    /// プロジェクトを保存する。同じ id のものがあれば置き換え、なければ並び順の末尾に加える。
    func save(_ project: Project) async throws

    /// プロジェクトの並び順を、渡した id の順にする。渡されなかったプロジェクトは、その後ろに今の順で並べる。
    func saveOrder(_ projectIDs: [Project.ID]) async throws

    /// プロジェクトを削除する。所属する Issue やコメントは削除しない（ユースケースが別に削除する）。
    func delete(id: Project.ID) async throws

    /// プロジェクトの次の Issue の番号を振る。振った番号は、Issue を削除しても再利用しない。
    func nextIssueNumber(for projectID: Project.ID) async throws -> Int
}

/// Issue の保存先。
nonisolated protocol IssueRepository: Sendable {
    /// すべての Issue を返す。並び順は決めない。
    func fetchAll() async throws -> [Issue]

    /// 指定されたプロジェクトの Issue を返す。並び順は決めない。
    func fetchAll(projectID: Project.ID) async throws -> [Issue]

    /// 指定されたラベルが付いた Issue を返す。並び順は決めない。
    func fetchAll(labelID: IssueLabel.ID) async throws -> [Issue]

    /// 指定された id の Issue を返す。見つからなければ `nil`。
    func fetch(id: Issue.ID) async throws -> Issue?

    /// Issue をまとめて保存する。同じ id のものがあれば置き換え、なければ加える。
    func save(_ issues: [Issue]) async throws

    /// Issue を 1 件削除する。コメントは削除しない。
    func delete(id: Issue.ID) async throws

    /// 指定されたプロジェクトの Issue をすべて削除する。
    func deleteAll(projectID: Project.ID) async throws
}

/// コメントの保存先。
nonisolated protocol CommentRepository: Sendable {
    /// すべてのコメントを返す。並び順は決めない。
    func fetchAll() async throws -> [IssueComment]

    /// 指定された Issue のコメントを返す。並び順は決めない。
    func fetchAll(issueID: Issue.ID) async throws -> [IssueComment]

    /// 指定された Issue のコメントの件数を返す。
    func count(issueID: Issue.ID) async throws -> Int

    /// コメントを保存する。同じ id のものがあれば置き換え、なければ加える。
    func save(_ comment: IssueComment) async throws

    /// コメントを削除する。
    func delete(id: IssueComment.ID) async throws

    /// 指定された Issue のコメントをすべて削除する。
    func deleteAll(issueIDs: Set<Issue.ID>) async throws
}

/// プロジェクトごとのステータスの一覧の保存先。
nonisolated protocol StatusRepository: Sendable {
    /// すべてのプロジェクトのステータスの一覧を返す。まだ保存していないプロジェクトは含まない。
    func fetchAll() async throws -> [Project.ID: StatusList]

    /// プロジェクトのステータスの一覧を保存する。そのプロジェクトの一覧全体を置き換える。
    func save(_ statusList: StatusList, projectID: Project.ID) async throws

    /// プロジェクトのステータスをすべて削除する。
    func deleteAll(projectID: Project.ID) async throws
}

nonisolated extension StatusRepository {
    /// プロジェクトのステータスの一覧を返す。まだ保存していなければ、初期値（To Do、In Progress、Done）を保存して返す。
    func list(projectID: Project.ID) async throws -> StatusList {
        if let statusList = try await fetchAll()[projectID] {
            return statusList
        }
        let defaults = StatusList.defaults()
        try await save(defaults, projectID: projectID)
        return defaults
    }
}

/// ラベルの保存先。
nonisolated protocol LabelRepository: Sendable {
    /// すべてのラベルを返す。並び順は決めない。
    func fetchAll() async throws -> [IssueLabel]

    /// ラベルを保存する。同じ id のものがあれば置き換え、なければ加える。
    func save(_ label: IssueLabel) async throws
    func delete(id: IssueLabel.ID) async throws
}

nonisolated extension ProjectRepository {
    /// キー（例：`WORK`）でプロジェクトを探す。大文字と小文字は区別しない。
    ///
    /// - Throws: キーの形式が正しくない、プロジェクトがないときは `DomainError`。
    func find(key: String) async throws -> Project {
        let projectKey = try ProjectKey(key.trimmingCharacters(in: .whitespaces).uppercased())
        guard let project = try await fetchAll().first(where: { $0.key == projectKey }) else {
            throw DomainError.projectKeyNotFound(projectKey.rawValue)
        }
        return project
    }
}
