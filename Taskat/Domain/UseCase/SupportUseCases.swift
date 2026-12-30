//
//  SupportUseCases.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// ステータスに対する操作。ステータスはプロジェクトごとに持つ。
///
/// 変更後の、そのプロジェクトのステータスの一覧を返す。呼び出す側は、手元の一覧をこれで置き換える。
nonisolated struct StatusUseCases: Sendable {
    let statuses: any StatusRepository
    let issues: any IssueRepository
    let projects: any ProjectRepository

    /// すべてのプロジェクトのステータスの一覧を返す。まだ保存していないプロジェクトには、初期値（To Do、In Progress、Done）を保存して返す。
    func load() async throws -> [Project.ID: StatusList] {
        var lists = try await statuses.fetchAll()
        for project in try await projects.fetchAll() where lists[project.id] == nil {
            lists[project.id] = try await statuses.list(projectID: project.id)
        }
        return lists
    }

    /// プロジェクトのステータスの一覧を返す。
    func load(projectID: Project.ID) async throws -> StatusList {
        try await statuses.list(projectID: projectID)
    }

    /// id か名前で、プロジェクトのステータスを探す。名前の大文字と小文字は区別しない。
    ///
    /// - Throws: そのプロジェクトにステータスがなければ `DomainError.statusNameNotFound`。
    func find(_ reference: String, in projectID: Project.ID) async throws -> Status {
        let list = try await load(projectID: projectID)
        if let id = UUID(uuidString: reference), let status = list.status(id: id) {
            return status
        }
        guard let status = list.status(named: reference) else {
            throw DomainError.statusNameNotFound(
                reference.trimmingCharacters(in: .whitespacesAndNewlines),
                available: list.statuses.map(\.name)
            )
        }
        return status
    }

    /// ステータスを、プロジェクトのカンバンの一番右に追加する。
    ///
    /// - Throws: 名前が空、長すぎる、同じプロジェクトのほかのステータスと同じ名前のときは `DomainError`。
    func add(name: String, category: StatusCategory, to projectID: Project.ID) async throws -> StatusList {
        try await modify(projectID) { _ = try $0.add(name: name, category: category) }
    }

    /// ステータスの名前とカテゴリをまとめて変更する。名前が規則に違反していれば、カテゴリも変更しない。
    ///
    /// - Throws: ステータスがない、名前が空、長すぎる、同じプロジェクトのほかのステータスと同じ名前のときは `DomainError`。
    ///
    /// 完了のカテゴリに入るか出るようにカテゴリを変えたときは、そのステータスにある Issue の完了理由と完了日時を合わせる
    /// （完了に入るなら完了日時を記録し、出るなら完了理由と完了日時を外す）。
    /// 変更後のステータスの一覧と、完了理由や完了日時を合わせた Issue を返す。
    func update(
        _ statusID: Status.ID,
        in projectID: Project.ID,
        name: String,
        category: StatusCategory
    ) async throws -> (statusList: StatusList, changedIssues: [Issue]) {
        let wasDone = try await load(projectID: projectID).status(id: statusID)?.category == .done
        let list = try await modify(projectID) { list in
            try list.rename(id: statusID, to: name)
            try list.changeCategory(id: statusID, to: category)
        }
        // 完了のカテゴリに入るか出るときだけ、そのステータスの Issue の完了理由と完了日時を合わせる。
        guard wasDone != (category == .done) else {
            return (list, [])
        }
        let changed = try await issues.fetchAll(projectID: projectID)
            .filter { $0.statusID == statusID }
            .map { issue in
                var issue = issue
                issue.applyStatusCategory(category)
                return issue
            }
        try await issues.save(changed)
        return (list, changed)
    }

    /// ステータスの並び順を、渡した id の順にする。渡さなかったステータスは、その後ろに今の順で並ぶ。
    ///
    /// - Throws: 渡した id のステータスがなければ `DomainError.statusNotFound`。
    func reorder(_ statusIDs: [Status.ID], in projectID: Project.ID) async throws -> StatusList {
        try await modify(projectID) { list in
            for id in statusIDs where list.status(id: id) == nil {
                throw DomainError.statusNotFound(id: id)
            }
            for (index, status) in list.statuses.reordered(by: statusIDs, id: \.id).enumerated() {
                try list.move(id: status.id, to: index)
            }
        }
    }

    /// ステータスを削除する。
    ///
    /// Issue が残っていれば、同じプロジェクトの `destinationID` のステータスへ移す。
    /// 移した Issue は、移動先の列の末尾に、元の並び順のまま入る。
    /// ステータスが変わるため、移した Issue の更新日時は変わる。
    /// 途中で失敗しても、存在しないステータスを Issue が指したままにならないよう、Issue を移してからステータスを消す。
    ///
    /// 変更後のステータスの一覧と、移した Issue を返す。
    ///
    /// - Throws: ステータスがない、最後の 1 つ、Issue が残っているのに移動先がない、
    ///   移動先が自分自身または存在しないときは `DomainError`。
    func delete(
        _ statusID: Status.ID,
        in projectID: Project.ID,
        movingIssuesTo destinationID: Status.ID?
    ) async throws -> (statusList: StatusList, movedIssues: [Issue]) {
        var list = try await load(projectID: projectID)
        guard let status = list.status(id: statusID) else {
            throw DomainError.statusNotFound(id: statusID)
        }
        try list.remove(id: statusID)

        let projectIssues = try await issues.fetchAll(projectID: projectID)
        let leaving = projectIssues.filter { $0.statusID == statusID }.sorted { $0.position < $1.position }
        var moved: [Issue] = []
        if !leaving.isEmpty {
            guard let destinationID else {
                throw DomainError.statusHasIssues(name: status.name, count: leaving.count)
            }
            guard destinationID != statusID else {
                throw DomainError.invalidStatusDestination
            }
            guard let destination = list.status(id: destinationID) else {
                throw DomainError.statusNotFound(id: destinationID)
            }
            let start = projectIssues.count { $0.statusID == destinationID }
            for (offset, issue) in leaving.enumerated() {
                var issue = issue
                issue.changeStatus(to: destination)
                issue.updatePosition(start + offset)
                moved.append(issue)
            }
            try await issues.save(moved)
        }
        try await statuses.save(list, projectID: projectID)
        return (list, moved)
    }

    /// プロジェクトのステータスの一覧を読み込み、変更を加えて保存し、変更後の一覧を返す。
    private func modify(_ projectID: Project.ID, _ change: (inout StatusList) throws -> Void) async throws -> StatusList {
        var list = try await load(projectID: projectID)
        try change(&list)
        try await statuses.save(list, projectID: projectID)
        return list
    }
}

/// ラベルに対する操作。
///
/// 1 つのプロジェクトで使えるラベル（そのプロジェクトのラベルと共通のラベル）の中で、名前が重複しないことを守る。
/// 別々のプロジェクトのラベルどうしは、同じ名前でもよい。
nonisolated struct LabelUseCases: Sendable {
    let labels: any LabelRepository
    let issues: any IssueRepository

    /// すべてのラベルを、名前順に返す。数字は数の大きさで比べる（例：「v2」は「v10」より前）。
    func list() async throws -> [IssueLabel] {
        try await labels.fetchAll().sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    /// id か名前でラベルを探す。名前の大文字と小文字は区別しない。
    ///
    /// - Throws: ラベルがなければ `DomainError.labelNameNotFound`、同じ名前のラベルが複数あれば `DomainError.ambiguousLabelName`。
    func find(_ reference: String) async throws -> IssueLabel {
        let all = try await labels.fetchAll()
        if let id = UUID(uuidString: reference), let label = all.first(where: { $0.id == id }) {
            return label
        }
        let trimmed = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = all.filter { $0.name.isSameName(as: trimmed) }
        guard let label = matches.first else {
            throw DomainError.labelNameNotFound(trimmed)
        }
        guard matches.count == 1 else {
            throw DomainError.ambiguousLabelName(label.name)
        }
        return label
    }

    /// 指定されたプロジェクトの Issue に付けるラベルを、id か名前で探す。
    ///
    /// 名前は、そのプロジェクトで使えるラベルから先に探す。
    /// ほかのプロジェクトにしかなければそのラベルを返し、付けるときにユースケースが断る。
    ///
    /// - Throws: ラベルがなければ `DomainError.labelNameNotFound`。
    func find(_ reference: String, usableIn projectID: Project.ID) async throws -> IssueLabel {
        let trimmed = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = try await list()
        let matches = all.filter { $0.id == UUID(uuidString: trimmed) || $0.name.isSameName(as: trimmed) }
        guard let label = matches.first(where: { $0.isUsable(in: projectID) }) ?? matches.first else {
            throw DomainError.labelNameNotFound(trimmed)
        }
        return label
    }

    /// ラベルを作る。`projectID` に `nil` を渡すと、すべてのプロジェクトで使う共通のラベルになる。
    ///
    /// - Throws: 名前が空、長すぎる、同じ名前のラベルがある（大文字と小文字は区別しない）ときは `DomainError`。
    func create(name: String, body: String = "", color: PaletteColor, projectID: Project.ID?) async throws -> IssueLabel {
        let label = try IssueLabel(name: name, body: body, color: color, projectID: projectID)
        try await checkNoDuplicateName(of: label)
        try await labels.save(label)
        return label
    }

    /// ラベルの名前、説明、色、属するプロジェクトをまとめて変更する。名前が規則に違反していれば、どれも変更しない。
    ///
    /// 属するプロジェクトを変えて使えなくなった Issue からは、ラベルを外す（Issue の更新日時は変えない）。
    /// 変更後のラベルと、ラベルを外した Issue を返す。
    ///
    /// - Throws: ラベルがない、名前が空、長すぎる、ほかのラベルと同じ名前のときは `DomainError`。
    func update(
        _ labelID: IssueLabel.ID,
        name: String,
        body: String,
        color: PaletteColor,
        projectID: Project.ID?
    ) async throws -> (label: IssueLabel, changedIssues: [Issue]) {
        guard var label = try await labels.fetchAll().first(where: { $0.id == labelID }) else {
            throw DomainError.labelNotFound(id: labelID)
        }
        try label.rename(to: name)
        label.body = body
        label.color = color
        label.projectID = projectID
        try await checkNoDuplicateName(of: label)
        // 途中で失敗しても、使えないラベルが Issue に残らないよう、Issue から外してからラベルを保存する。
        let updated = label
        let changed = try await issues.fetchAll(labelID: labelID)
            .filter { !updated.isUsable(in: $0.projectID) }
            .map { issue in
                var issue = issue
                issue.detachLabel(id: labelID)
                return issue
            }
        try await issues.save(changed)
        try await labels.save(updated)
        return (updated, changed)
    }

    /// ラベルを削除する。付いていた Issue からも外す（Issue の更新日時は変えない）。
    ///
    /// 途中で失敗しても、存在しないラベルを Issue が指したままにならないよう、Issue から外してからラベルを消す。
    ///
    /// ラベルを外した Issue を返す。
    func delete(_ labelID: IssueLabel.ID) async throws -> [Issue] {
        let changed = try await issues.fetchAll(labelID: labelID)
            .map { issue in
                var issue = issue
                issue.detachLabel(id: labelID)
                return issue
            }
        try await issues.save(changed)
        try await labels.delete(id: labelID)
        return changed
    }

    /// 同じプロジェクトで使えるほかのラベルに、同じ名前（大文字と小文字は区別しない）がないことを確かめる。自分自身とは比べない。
    private func checkNoDuplicateName(of label: IssueLabel) async throws {
        let isDuplicate = try await labels.fetchAll().contains {
            $0.id != label.id && $0.name.isSameName(as: label.name)
                && ($0.isShared || label.isShared || $0.projectID == label.projectID)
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

    /// Issue のコメントを、古い順に返す。
    func list(of issueID: Issue.ID) async throws -> [IssueComment] {
        try await comments.fetchAll(issueID: issueID)
            .sorted { $0.createdAt < $1.createdAt }
    }

    /// Issue のコメントの件数を返す。
    func count(of issueID: Issue.ID) async throws -> Int {
        try await comments.count(issueID: issueID)
    }

    /// Issue にコメントを付ける。`createdBy` には、コメントを書いた入口（画面、REST、MCP）を渡す。
    ///
    /// - Throws: Issue がない、本文が空、長すぎるときは `DomainError`。
    func add(to issueID: Issue.ID, body: String, createdBy: Creator) async throws -> IssueComment {
        guard try await issues.fetch(id: issueID) != nil else {
            throw DomainError.issueNotFound(id: issueID)
        }
        let comment = try IssueComment(issueID: issueID, body: body, createdBy: createdBy)
        try await comments.save(comment)
        return comment
    }

    /// コメントを削除する。
    func remove(_ commentID: IssueComment.ID) async throws {
        try await comments.delete(id: commentID)
    }

    /// Issue のコメントを削除する。コメントがその Issue のものであることを確かめる。
    ///
    /// - Throws: その Issue に指定されたコメントがなければ `DomainError.commentNotFound`。
    func remove(_ commentID: IssueComment.ID, from issueID: Issue.ID) async throws {
        guard try await comments.fetchAll().contains(where: { $0.id == commentID && $0.issueID == issueID }) else {
            throw DomainError.commentNotFound(id: commentID)
        }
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
    let reports: ReportUseCases

    init(
        projects: any ProjectRepository,
        issues: any IssueRepository,
        comments: any CommentRepository,
        statuses: any StatusRepository,
        labels: any LabelRepository
    ) {
        self.projects = ProjectUseCases(
            projects: projects, issues: issues, comments: comments, labels: labels, statuses: statuses
        )
        self.issues = IssueUseCases(
            issues: issues, comments: comments, projects: projects, statuses: statuses, labels: labels
        )
        self.comments = CommentUseCases(comments: comments, issues: issues)
        self.statuses = StatusUseCases(statuses: statuses, issues: issues, projects: projects)
        self.labels = LabelUseCases(labels: labels, issues: issues)
        self.reports = ReportUseCases(issues: issues, projects: projects, labels: self.labels)
    }
}
