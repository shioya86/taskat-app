//
//  SupportUseCases.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// ステータスに対する操作。
nonisolated struct StatusUseCases: Sendable {
    let statuses: any StatusRepository

    /// ステータスの一覧を返す。まだ一度も保存していなければ、初期値（To Do、In Progress、Done）を保存して返す。
    func load() async throws -> StatusList {
        if let statusList = try await statuses.fetch() {
            return statusList
        }
        let defaults = StatusList.defaults()
        try await statuses.save(defaults)
        return defaults
    }
}

/// ラベルに対する操作。
nonisolated struct LabelUseCases: Sendable {
    let labels: any LabelRepository
    let issues: any IssueRepository

    /// すべてのラベルを、名前順に返す。数字は数の大きさで比べる（例：「v2」は「v10」より前）。
    func list() async throws -> [IssueLabel] {
        try await labels.fetchAll().sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    /// ラベルを作る。
    ///
    /// - Throws: 名前が空、長すぎる、同じ名前のラベルがある（大文字と小文字は区別しない）ときは `DomainError`。
    func create(name: String, color: PaletteColor) async throws -> IssueLabel {
        let label = try IssueLabel(name: name, color: color)
        try await checkNoDuplicateName(of: label)
        try await labels.save(label)
        return label
    }

    /// ラベルの名前と色をまとめて変更する。名前が規則に違反していれば、色も変更しない。
    ///
    /// - Throws: ラベルがない、名前が空、長すぎる、ほかのラベルと同じ名前のときは `DomainError`。
    func update(_ labelID: IssueLabel.ID, name: String, color: PaletteColor) async throws -> IssueLabel {
        guard var label = try await labels.fetchAll().first(where: { $0.id == labelID }) else {
            throw DomainError.labelNotFound(id: labelID)
        }
        try label.rename(to: name)
        label.color = color
        try await checkNoDuplicateName(of: label)
        try await labels.save(label)
        return label
    }

    /// ラベルを削除する。付いていた Issue からも外す（Issue の更新日時は変えない）。
    ///
    /// 途中で失敗しても、存在しないラベルを Issue が指したままにならないよう、Issue から外してからラベルを消す。
    ///
    /// ラベルを外した Issue を返す。
    func delete(_ labelID: IssueLabel.ID) async throws -> [Issue] {
        let changed = try await issues.fetchAll()
            .filter { $0.labelIDs.contains(labelID) }
            .map { issue in
                var issue = issue
                issue.detachLabel(id: labelID)
                return issue
            }
        try await issues.save(changed)
        try await labels.delete(id: labelID)
        return changed
    }

    /// ほかのラベルに同じ名前（大文字と小文字は区別しない）がないことを確かめる。自分自身とは比べない。
    private func checkNoDuplicateName(of label: IssueLabel) async throws {
        let isDuplicate = try await labels.fetchAll().contains {
            $0.id != label.id && $0.name.caseInsensitiveCompare(label.name) == .orderedSame
        }
        guard !isDuplicate else {
            throw DomainError.duplicateLabelName(label.name)
        }
    }
}

/// コメントに対する操作。コメントの追加と削除では、Issue の更新日時を変えない。
nonisolated struct CommentUseCases: Sendable {
    let comments: any CommentRepository
    let issues: any IssueRepository

    /// すべてのコメントを返す。並び順は決めない。
    func list() async throws -> [IssueComment] {
        try await comments.fetchAll()
    }

    /// Issue にコメントを付ける。
    ///
    /// - Throws: Issue がない、本文が空、長すぎるときは `DomainError`。
    func add(to issueID: Issue.ID, body: String) async throws -> IssueComment {
        guard try await issues.fetch(id: issueID) != nil else {
            throw DomainError.issueNotFound(id: issueID)
        }
        let comment = try IssueComment(issueID: issueID, body: body)
        try await comments.save(comment)
        return comment
    }

    /// コメントを削除する。
    func remove(_ commentID: IssueComment.ID) async throws {
        try await comments.delete(id: commentID)
    }
}

/// すべてのユースケースをまとめたもの。アプリの起動時に組み立て、画面と各入口に渡す。
nonisolated struct UseCases: Sendable {
    let projects: ProjectUseCases
    let issues: IssueUseCases
    let comments: CommentUseCases
    let statuses: StatusUseCases
    let labels: LabelUseCases

    init(
        projects: any ProjectRepository,
        issues: any IssueRepository,
        comments: any CommentRepository,
        statuses: any StatusRepository,
        labels: any LabelRepository
    ) {
        self.projects = ProjectUseCases(projects: projects, issues: issues, comments: comments)
        self.issues = IssueUseCases(issues: issues, comments: comments, projects: projects, statuses: statuses, labels: labels)
        self.comments = CommentUseCases(comments: comments, issues: issues)
        self.statuses = StatusUseCases(statuses: statuses)
        self.labels = LabelUseCases(labels: labels, issues: issues)
    }
}
