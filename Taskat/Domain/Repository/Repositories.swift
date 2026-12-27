//
//  Repositories.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// リポジトリは、Domain のエンティティを保存し、読み込むための約束ごと（プロトコル）である。
// Domain にはプロトコルだけを置き、実装は Data 層（SwiftData、メモリ上）に置く。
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

    /// プロジェクトごとの、これまでに振った Issue の番号の最大値。データの書き出しで使う。
    func lastIssueNumbers() async throws -> [Project.ID: Int]
}

/// データ全体の保存先。データの取り込みで、保存しているものをまとめて置き換えるために使う。
nonisolated protocol DataReplacementRepository: Sendable {
    /// 保存しているデータを、すべて `data` で置き換える。途中で失敗したら、何も変えない。
    func replaceAll(with data: BackupData) async throws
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

/// ステータスの一覧の保存先。
nonisolated protocol StatusRepository: Sendable {
    /// 保存されているステータスの一覧を返す。まだ一度も保存していなければ `nil`。
    func fetch() async throws -> StatusList?

    /// ステータスの一覧を保存する。一覧全体を置き換える。
    func save(_ statusList: StatusList) async throws
}

/// ラベルの保存先。
nonisolated protocol LabelRepository: Sendable {
    /// すべてのラベルを返す。並び順は決めない。
    func fetchAll() async throws -> [IssueLabel]

    /// ラベルを保存する。同じ id のものがあれば置き換え、なければ加える。
    func save(_ label: IssueLabel) async throws
    func delete(id: IssueLabel.ID) async throws
}

/// 取り組みの保存先。
nonisolated protocol InitiativeRepository: Sendable {
    /// すべての取り組みを返す。並び順は決めない。
    func fetchAll() async throws -> [Initiative]

    /// 取り組みを保存する。同じ id のものがあれば置き換え、なければ加える。
    func save(_ initiative: Initiative) async throws

    /// 取り組みを削除する。属していた Issue からは外さない（ユースケースが別に外す）。
    func delete(id: Initiative.ID) async throws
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

nonisolated extension InitiativeRepository {
    /// id か名前で取り組みを探す。名前の大文字と小文字は区別しない。
    ///
    /// - Throws: 取り組みがなければ `DomainError.initiativeNameNotFound`。
    func find(_ reference: String) async throws -> Initiative {
        let all = try await fetchAll()
        if let id = UUID(uuidString: reference), let initiative = all.first(where: { $0.id == id }) {
            return initiative
        }
        let trimmed = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let initiative = all.first(where: { $0.name.isSameName(as: trimmed) }) else {
            throw DomainError.initiativeNameNotFound(trimmed)
        }
        return initiative
    }
}
