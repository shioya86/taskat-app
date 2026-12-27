//
//  IssueUseCases.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue に対する操作。画面と、今後作る REST と MCP の入口から呼ぶ。
///
/// 複数のデータにまたがる規則を守る。
/// - 番号の採番（リポジトリに振らせる）
/// - アーカイブしたプロジェクトへの追加の拒否
/// - 付けるラベル、移動先のステータスが存在するかの確認
/// - 列内の順序の振り直し
///
/// 変更した Issue を返す。呼び出す側は、手元に持っている Issue をこれで置き換える。
nonisolated struct IssueUseCases: Sendable {
    let issues: any IssueRepository
    let comments: any CommentRepository
    let projects: any ProjectRepository
    let statuses: any StatusRepository
    let labels: any LabelRepository

    /// すべての Issue を返す。並び順は決めない。
    func list() async throws -> [Issue] {
        try await issues.fetchAll()
    }

    /// 条件に合う Issue を返す。
    ///
    /// プロジェクトの並び順、ステータスの並び順（カンバンの左から右）、列内の順序の順に並べる。
    /// アーカイブしたプロジェクトの Issue は、`includeArchived` が `true` のときだけ含める。
    ///
    /// - Throws: 指定されたプロジェクト、ステータス、ラベルがないときは `DomainError`。
    func list(matching query: IssueQuery) async throws -> [Issue] {
        let allProjects = try await projects.fetchAll()
        let statusList = try await statusList()

        var projectIDs = Set(allProjects.filter { query.includeArchived || !$0.isArchived }.map(\.id))
        if let projectKey = query.projectKey {
            let key = try ProjectKey(projectKey.trimmingCharacters(in: .whitespaces).uppercased())
            guard let project = allProjects.first(where: { $0.key == key }) else {
                throw DomainError.projectKeyNotFound(key.rawValue)
            }
            // キーを指定したときは、アーカイブしたプロジェクトでも返す。
            projectIDs = [project.id]
        }

        var statusIDs = Set(statusList.statuses.map(\.id))
        if let statusName = query.statusName {
            guard let status = statusList.status(named: statusName) else {
                throw DomainError.statusNameNotFound(statusName)
            }
            statusIDs = [status.id]
        }
        if let category = query.category {
            statusIDs = statusIDs.filter { statusList.status(id: $0)?.category == category }
        }

        var requiredLabelID: IssueLabel.ID?
        if let labelName = query.labelName {
            let trimmed = labelName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let label = try await labels.fetchAll().first(where: {
                $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
            }) else {
                throw DomainError.labelNameNotFound(trimmed)
            }
            requiredLabelID = label.id
        }

        let projectOrder = Dictionary(uniqueKeysWithValues: allProjects.enumerated().map { ($1.id, $0) })
        let statusOrder = Dictionary(uniqueKeysWithValues: statusList.statuses.enumerated().map { ($1.id, $0) })
        return try await issues.fetchAll()
            .filter { issue in
                projectIDs.contains(issue.projectID)
                    && statusIDs.contains(issue.statusID)
                    && requiredLabelID.map { issue.labelIDs.contains($0) } ?? true
                    && query.isFlagged.map { issue.isFlagged == $0 } ?? true
            }
            .sorted {
                (projectOrder[$0.projectID] ?? .max, statusOrder[$0.statusID] ?? .max, $0.position)
                    < (projectOrder[$1.projectID] ?? .max, statusOrder[$1.statusID] ?? .max, $1.position)
            }
    }

    /// 課題キー（例：`WORK-12`）で Issue を探す。大文字と小文字は区別しない。
    ///
    /// - Throws: 課題キーの形式が正しくない、Issue がないときは `DomainError`。
    func find(key: String) async throws -> Issue {
        let issueKey = try IssueKey(parsing: key.trimmingCharacters(in: .whitespaces).uppercased())
        guard let issue = try await issues.fetchAll().first(where: { $0.key == issueKey }) else {
            throw DomainError.issueKeyNotFound(issueKey.description)
        }
        return issue
    }

    /// Issue を作る。一番左のステータスの列の、同じプロジェクトの Issue の末尾に入る。
    ///
    /// `createdBy` には、Issue を作った入口（画面、REST、MCP）を渡す。
    ///
    /// - Throws: プロジェクトがない、アーカイブ済み、ラベルがない、タイトルが規則に違反している、
    ///   同じ URL のリンクがあるときは `DomainError`。
    func create(
        projectID: Project.ID,
        title: String,
        body: String = "",
        dueDate: Date? = nil,
        priority: IssuePriority? = .default,
        isFlagged: Bool = false,
        labelIDs: Set<IssueLabel.ID> = [],
        links: [ExternalLink] = [],
        checklist: [ChecklistItem] = [],
        createdBy: Creator
    ) async throws -> Issue {
        guard let project = try await projects.fetchAll().first(where: { $0.id == projectID }) else {
            throw DomainError.projectNotFound(id: projectID)
        }
        guard !project.isArchived else {
            throw DomainError.projectArchived(name: project.name)
        }
        let knownLabelIDs = Set(try await labels.fetchAll().map(\.id))
        if let unknown = labelIDs.first(where: { !knownLabelIDs.contains($0) }) {
            throw DomainError.labelNotFound(id: unknown)
        }
        let statusID = try await statusList().first.id
        let position = try await issues.fetchAll(projectID: projectID).count { $0.statusID == statusID }

        // タイトルなどの規則を先に確かめてから番号を振る。規則に違反した入力で番号を使い切らないようにするため。
        let draft = try Issue(
            projectID: projectID,
            key: IssueKey(projectKey: project.key, number: 1),
            title: title,
            body: body,
            statusID: statusID,
            links: links
        )
        let number = try await projects.nextIssueNumber(for: projectID)
        let issue = try Issue(
            id: draft.id,
            projectID: projectID,
            key: IssueKey(projectKey: project.key, number: number),
            title: title,
            body: body,
            statusID: statusID,
            dueDate: dueDate,
            priority: priority,
            isFlagged: isFlagged,
            position: position,
            labelIDs: labelIDs,
            links: links,
            checklist: checklist,
            createdBy: createdBy
        )
        try await issues.save([issue])
        return issue
    }

    // MARK: - 項目の変更

    /// 複数の項目をまとめて変更する。どれかが規則に違反していれば、どの項目も変更しない。
    ///
    /// `expectedUpdatedAt` を渡すと、保存されている更新日時とミリ秒の単位まで比べ、違えば変更しない。
    ///
    /// - Throws: Issue がない、ラベルがない、タイトルが規則に違反している、
    ///   ほかの操作で変更されていたときは `DomainError`。
    func update(_ issueID: Issue.ID, with changes: IssueChanges, expectedUpdatedAt: Date? = nil) async throws -> Issue {
        if let labelIDs = changes.labelIDs {
            let knownLabelIDs = Set(try await labels.fetchAll().map(\.id))
            if let unknown = labelIDs.first(where: { !knownLabelIDs.contains($0) }) {
                throw DomainError.labelNotFound(id: unknown)
            }
        }
        let statusList = try await statusList()
        return try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { issue in
            if let resolution = changes.resolution {
                let category = statusList.status(id: issue.statusID)?.category ?? .todo
                try issue.changeResolution(to: resolution, statusCategory: category)
            }
            if let title = changes.title {
                try issue.retitle(to: title)
            }
            if let body = changes.body {
                issue.updateBody(body)
            }
            if let dueDate = changes.dueDate {
                issue.changeDueDate(to: dueDate)
            }
            if let priority = changes.priority {
                issue.changePriority(to: priority)
            }
            if let isFlagged = changes.isFlagged {
                issue.setFlagged(isFlagged)
            }
            if let labelIDs = changes.labelIDs {
                issue.changeLabels(to: labelIDs)
            }
        }
    }

    /// タイトルを変更する。
    func retitle(_ issueID: Issue.ID, to title: String) async throws -> Issue {
        try await modify(issueID) { try $0.retitle(to: title) }
    }

    /// 説明を変更する。
    func updateBody(_ issueID: Issue.ID, to body: String) async throws -> Issue {
        try await modify(issueID) { $0.updateBody(body) }
    }

    /// 期限を変更する。`nil` を渡すと期限を外す。
    func changeDueDate(_ issueID: Issue.ID, to dueDate: Date?) async throws -> Issue {
        try await modify(issueID) { $0.changeDueDate(to: dueDate) }
    }

    /// 優先度を変更する。`nil` を渡すと優先度なしにする。
    func changePriority(_ issueID: Issue.ID, to priority: IssuePriority?) async throws -> Issue {
        try await modify(issueID) { $0.changePriority(to: priority) }
    }

    /// 「すぐやる」の印を付ける、または外す。
    func setFlagged(_ issueID: Issue.ID, to flagged: Bool) async throws -> Issue {
        try await modify(issueID) { $0.setFlagged(flagged) }
    }

    /// 付けるラベルを変更する。存在しないラベルの id は無視する。
    func changeLabels(_ issueID: Issue.ID, to labelIDs: Set<IssueLabel.ID>) async throws -> Issue {
        let knownLabelIDs = Set(try await labels.fetchAll().map(\.id))
        return try await modify(issueID) { $0.changeLabels(to: labelIDs.intersection(knownLabelIDs)) }
    }

    /// リンクを末尾に追加する。
    ///
    /// - Throws: URL の形式が正しくない、表示名が長すぎる、同じ URL がすでにあるときは `DomainError`。
    func addLink(to issueID: Issue.ID, url: String, title: String, expectedUpdatedAt: Date? = nil) async throws -> Issue {
        let link = try ExternalLink(url: url, title: title)
        return try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { try $0.addLink(link) }
    }

    /// リンクを外す。
    ///
    /// - Throws: リンクがなければ `DomainError.linkNotFound`。
    func removeLink(_ linkID: ExternalLink.ID, from issueID: Issue.ID, expectedUpdatedAt: Date? = nil) async throws -> Issue {
        try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { issue in
            guard issue.links.contains(where: { $0.id == linkID }) else {
                throw DomainError.linkNotFound(id: linkID)
            }
            issue.removeLink(id: linkID)
        }
    }

    /// チェックリストの末尾に項目を加える。
    ///
    /// - Throws: 文が空、または長すぎるときは `DomainError`。
    func addChecklistItem(
        to issueID: Issue.ID,
        text: String,
        note: String = "",
        prerequisite: String = "",
        expectedUpdatedAt: Date? = nil
    ) async throws -> Issue {
        let item = try ChecklistItem(text: text, note: note, prerequisite: prerequisite)
        return try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { $0.addChecklistItem(item) }
    }

    /// チェックリストの項目の完了の印を付け外しする。
    func toggleChecklistItem(_ itemID: ChecklistItem.ID, in issueID: Issue.ID) async throws -> Issue {
        try await modify(issueID) { $0.toggleChecklistItem(id: itemID) }
    }

    /// チェックリストの項目の完了の印を、指定した状態にする。
    ///
    /// - Throws: 項目がなければ `DomainError.checklistItemNotFound`。
    func setChecklistItem(
        _ itemID: ChecklistItem.ID,
        in issueID: Issue.ID,
        isDone: Bool,
        expectedUpdatedAt: Date? = nil
    ) async throws -> Issue {
        try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { issue in
            guard issue.checklist.contains(where: { $0.id == itemID }) else {
                throw DomainError.checklistItemNotFound(id: itemID)
            }
            issue.setChecklistItem(id: itemID, isDone: isDone)
        }
    }

    /// チェックリストの項目を変更する。`nil` を渡した値は変えない。
    /// 状態（`state`）は、完了の印（`isDone`）より優先する。
    ///
    /// - Throws: Issue や項目がない、文などが規則に違反している、ほかの操作で変更されていたときは `DomainError`。
    ///   どれか 1 つでも規則に違反していれば、どの値も変えない。
    func updateChecklistItem(
        _ itemID: ChecklistItem.ID,
        in issueID: Issue.ID,
        text: String? = nil,
        note: String? = nil,
        prerequisite: String? = nil,
        isDone: Bool? = nil,
        state: ChecklistItemState? = nil,
        expectedUpdatedAt: Date? = nil
    ) async throws -> Issue {
        try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { issue in
            guard let item = issue.checklist.first(where: { $0.id == itemID }) else {
                throw DomainError.checklistItemNotFound(id: itemID)
            }
            if text != nil || note != nil || prerequisite != nil {
                try issue.editChecklistItem(
                    id: itemID,
                    text: text ?? item.text,
                    note: note ?? item.note,
                    prerequisite: prerequisite ?? item.prerequisite
                )
            }
            if let state {
                issue.setChecklistItem(id: itemID, state: state)
            } else if let isDone {
                issue.setChecklistItem(id: itemID, isDone: isDone)
            }
        }
    }

    /// チェックリストを並べ替える。渡した id の順に並べ、渡さなかった項目は、その後ろに今の順で並べる。
    ///
    /// - Throws: Issue がない、チェックリストにない id が含まれている、ほかの操作で変更されていたときは `DomainError`。
    func reorderChecklist(
        _ orderedIDs: [ChecklistItem.ID],
        in issueID: Issue.ID,
        expectedUpdatedAt: Date? = nil
    ) async throws -> Issue {
        try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { try $0.reorderChecklist(orderedIDs) }
    }

    /// チェックリストの項目を削除する。
    ///
    /// - Throws: 項目がなければ `DomainError.checklistItemNotFound`。
    func removeChecklistItem(_ itemID: ChecklistItem.ID, from issueID: Issue.ID, expectedUpdatedAt: Date? = nil) async throws -> Issue {
        try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { issue in
            guard issue.checklist.contains(where: { $0.id == itemID }) else {
                throw DomainError.checklistItemNotFound(id: itemID)
            }
            issue.removeChecklistItem(id: itemID)
        }
    }

    // MARK: - 削除

    /// Issue を削除する。その Issue のコメントもまとめて削除する。元に戻せない。
    ///
    /// 削除した Issue の番号は再利用しない。同じ列に残った Issue の順序は 0 からの連番に振り直す。
    /// 途中で失敗しても、Issue だけが残ってコメントが消えた状態にとどまるよう、コメント、Issue の順に消す。
    ///
    /// 列内の順序を振り直した Issue を返す。
    ///
    /// - Throws: Issue がなければ `DomainError.issueNotFound`。
    func delete(_ issueID: Issue.ID) async throws -> [Issue] {
        let issue = try await find(issueID)
        try await comments.deleteAll(issueIDs: [issueID])
        try await issues.delete(id: issueID)

        let remaining = try await issues.fetchAll(projectID: issue.projectID)
            .filter { $0.statusID == issue.statusID }
            .sorted { $0.position < $1.position }
        let changed = renumbered(remaining).filter { renumberedIssue in
            remaining.first { $0.id == renumberedIssue.id }?.position != renumberedIssue.position
        }
        try await issues.save(changed)
        return changed
    }

    // MARK: - 移動

    /// ステータスを変更する。ドラッグで別の列へ移したときと同じく、移動先の列の末尾に入れる。
    ///
    /// 列内の順序を振り直した Issue をすべて返す。
    func changeStatus(_ issueID: Issue.ID, to statusID: Status.ID, resolution: IssueResolution? = nil) async throws -> [Issue] {
        let issue = try await find(issueID)
        guard issue.statusID != statusID else {
            return []
        }
        return try await move(issueID, toStatus: statusID, before: nil, resolution: resolution)
    }

    /// 完了理由を変更する。
    ///
    /// - Throws: Issue がない、完了のカテゴリのステータスでない、ほかの操作で変更されていたときは `DomainError`。
    func changeResolution(_ issueID: Issue.ID, to resolution: IssueResolution, expectedUpdatedAt: Date? = nil) async throws -> Issue {
        let statusList = try await statusList()
        return try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { issue in
            let category = statusList.status(id: issue.statusID)?.category ?? .todo
            try issue.changeResolution(to: resolution, statusCategory: category)
        }
    }

    /// Issue を指定されたステータスの列へ移す。`targetID` の Issue の直前に入れ、`nil` なら末尾に入れる。
    ///
    /// 移動先の組み合わせ（プロジェクトとステータス）の順序を 0 からの連番に振り直す。
    /// 別の列へ移したときは、移動元の組み合わせも振り直し、ステータスを変える（更新日時も変わる）。
    /// 列内の並べ替えでは、更新日時を変えない。
    ///
    /// 列内の順序を振り直した Issue をすべて返す。
    ///
    /// 完了のカテゴリのステータスへ移すときは、`resolution` で完了理由を付けられる。
    /// 省くと今の完了理由を保ち、なければ「完了」にする。同じ列の中で動かすときに渡すと、完了理由だけを変える。
    ///
    /// - Throws: Issue がなければ `DomainError.issueNotFound`、ステータスがなければ `DomainError.statusNotFound`。
    ///   完了のカテゴリでないステータスへ移すときに `resolution` を渡すと `DomainError.resolutionRequiresDoneStatus`。
    func move(
        _ issueID: Issue.ID,
        toStatus statusID: Status.ID,
        before targetID: Issue.ID?,
        resolution: IssueResolution? = nil,
        expectedUpdatedAt: Date? = nil
    ) async throws -> [Issue] {
        var moving = try await find(issueID)
        try Self.checkNotModified(moving, expectedUpdatedAt: expectedUpdatedAt)
        guard targetID != issueID else {
            return []
        }
        guard let status = try await statusList().status(id: statusID) else {
            throw DomainError.statusNotFound(id: statusID)
        }
        if resolution != nil && status.category != .done {
            throw DomainError.resolutionRequiresDoneStatus
        }
        let sourceStatusID = moving.statusID
        let projectIssues = try await issues.fetchAll(projectID: moving.projectID)

        func cell(_ statusID: Status.ID) -> [Issue] {
            projectIssues
                .filter { $0.statusID == statusID && $0.id != issueID }
                .sorted { $0.position < $1.position }
        }

        var destination = cell(statusID)
        let insertIndex = targetID.flatMap { target in destination.firstIndex { $0.id == target } } ?? destination.count
        if moving.statusID == status.id, let resolution {
            try moving.changeResolution(to: resolution, statusCategory: status.category)
        } else {
            moving.changeStatus(to: status, resolution: resolution)
        }
        destination.insert(moving, at: insertIndex)

        var changed = renumbered(destination)
        if sourceStatusID != statusID {
            changed += renumbered(cell(sourceStatusID))
        }
        try await issues.save(changed)
        return changed
    }

    // MARK: - Private

    /// 並び順のとおりに、列内の順序を 0 からの連番に振り直す。
    private func renumbered(_ orderedIssues: [Issue]) -> [Issue] {
        orderedIssues.enumerated().map { position, issue in
            var issue = issue
            issue.updatePosition(position)
            return issue
        }
    }

    private func find(_ issueID: Issue.ID) async throws -> Issue {
        guard let issue = try await issues.fetch(id: issueID) else {
            throw DomainError.issueNotFound(id: issueID)
        }
        return issue
    }

    /// Issue を読み込み、変更を加えて保存し、変更後の Issue を返す。
    private func modify(
        _ issueID: Issue.ID,
        expectedUpdatedAt: Date? = nil,
        _ change: (inout Issue) throws -> Void
    ) async throws -> Issue {
        var issue = try await find(issueID)
        try Self.checkNotModified(issue, expectedUpdatedAt: expectedUpdatedAt)
        try change(&issue)
        try await issues.save([issue])
        return issue
    }

    /// 呼び出し側が読み込んだ後に、Issue がほかの操作で変更されていないかを確かめる。
    ///
    /// API は日時をミリ秒の単位までしか返さないため、差が 1 ミリ秒未満なら同じ日時とみなす。
    ///
    /// - Throws: 変更されていれば `DomainError.issueModified`。
    private static func checkNotModified(_ issue: Issue, expectedUpdatedAt: Date?) throws {
        guard let expectedUpdatedAt else {
            return
        }
        guard abs(expectedUpdatedAt.timeIntervalSince(issue.updatedAt)) < 0.001 else {
            throw DomainError.issueModified(expected: expectedUpdatedAt, current: issue.updatedAt)
        }
    }

    private func statusList() async throws -> StatusList {
        guard let statusList = try await statuses.fetch() else {
            // 起動時にステータスの一覧を用意するため、通常は起きない。
            return StatusList.defaults()
        }
        return statusList
    }
}
