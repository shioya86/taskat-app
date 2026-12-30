//
//  IssueUseCases.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// Issue に対する操作。画面と、REST と MCP の入口から呼ぶ。
///
/// 複数のデータにまたがる規則を守る。
/// - 番号の採番（リポジトリに振らせる）
/// - アーカイブしたプロジェクトへの追加と移動の拒否
/// - 移動先のステータスが存在するかの確認（付けるラベルのうち、存在しないものは外す）
/// - ほかのプロジェクトのラベルを付けることの拒否
/// - 列内の順序の振り直し
///
/// 変更した Issue を返す。呼び出す側は、手元に持っている Issue をこれで置き換える。
nonisolated struct IssueUseCases: Sendable {
    let issues: any IssueRepository
    let comments: any CommentRepository
    let projects: any ProjectRepository
    let statuses: any StatusRepository
    let labels: any LabelRepository
    let initiatives: any InitiativeRepository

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
            // キーを指定したときは、アーカイブしたプロジェクトでも返す。
            projectIDs = [try await projects.find(key: projectKey).id]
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

        var requiredInitiativeID: Initiative.ID?
        if let reference = query.initiative {
            requiredInitiativeID = try await initiatives.find(reference).id
        }

        // 別々のプロジェクトに同じ名前のラベルがあれば、どれが付いた Issue も返す。
        var requiredLabelIDs: Set<IssueLabel.ID>?
        if let labelName = query.labelName {
            let trimmed = labelName.trimmingCharacters(in: .whitespacesAndNewlines)
            let matches = try await labels.fetchAll().filter { $0.name.isSameName(as: trimmed) }
            guard !matches.isEmpty else {
                throw DomainError.labelNameNotFound(trimmed)
            }
            requiredLabelIDs = Set(matches.map(\.id))
        }

        let projectOrder = Dictionary(uniqueKeysWithValues: allProjects.enumerated().map { ($1.id, $0) })
        let statusOrder = Dictionary(uniqueKeysWithValues: statusList.statuses.enumerated().map { ($1.id, $0) })
        return try await issues.fetchAll()
            .filter { issue in
                projectIDs.contains(issue.projectID)
                    && statusIDs.contains(issue.statusID)
                    && requiredLabelIDs.map { !issue.labelIDs.isDisjoint(with: $0) } ?? true
                    && requiredInitiativeID.map { issue.initiativeID == $0 } ?? true
                    && query.isFlagged.map { issue.isFlagged == $0 } ?? true
                    && query.isSynced.map { issue.isSynced == $0 } ?? true
                    && query.needsReview.map { needsReview in
                        let mismatches = issue.remoteMismatches(statusCategory: statusList.category(of: issue))
                        return mismatches.isEmpty != needsReview
                    } ?? true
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

    /// Issue を作る。`statusID` の列（省くと一番左の列）の、同じプロジェクトの Issue の末尾に入る。
    ///
    /// 完了のカテゴリの列に作ると、完了日時を記録し、完了理由を「やり遂げた」にして、「すぐやる」の印は付けない。
    ///
    /// `createdBy` には、Issue を作った入口（画面、REST、MCP）を渡す。
    ///
    /// 存在しないラベルの id は外す。
    ///
    /// - Throws: プロジェクトがない、アーカイブ済み、タイトルが規則に違反している、
    ///   同じ URL のリンクがある、取り組みがない、ステータスがない、開始日が期限より後のときは `DomainError`。
    func create(
        projectID: Project.ID,
        title: String,
        statusID: Status.ID? = nil,
        body: String = "",
        startDate: Date? = nil,
        dueDate: Date? = nil,
        priority: IssuePriority? = .default,
        isFlagged: Bool = false,
        labelIDs: Set<IssueLabel.ID> = [],
        initiativeID: Initiative.ID? = nil,
        links: [ExternalLink] = [],
        checklist: [ChecklistItem] = [],
        createdBy: Creator,
        remote: RemoteSource? = nil
    ) async throws -> Issue {
        guard let project = try await projects.fetchAll().first(where: { $0.id == projectID }) else {
            throw DomainError.projectNotFound(id: projectID)
        }
        guard !project.isArchived else {
            throw DomainError.projectArchived(name: project.name)
        }
        let labelIDs = try await usableLabelIDs(labelIDs, projectID: projectID)
        if let initiativeID {
            try await checkInitiativeExists(initiativeID)
        }
        let statusList = try await statusList()
        let status: Status
        if let statusID {
            guard let found = statusList.status(id: statusID) else {
                throw DomainError.statusNotFound(id: statusID)
            }
            status = found
        } else {
            status = statusList.first
        }
        let statusID = status.id
        let isDone = status.category == .done
        let position = try await issues.fetchAll(projectID: projectID).count { $0.statusID == statusID }

        // タイトルなどの規則を先に確かめてから番号を振る。規則に違反した入力で番号を使い切らないようにするため。
        let draft = try Issue(
            projectID: projectID,
            key: IssueKey(projectKey: project.key, number: 1),
            title: title,
            body: body,
            statusID: statusID,
            startDate: startDate,
            dueDate: dueDate,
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
            startDate: startDate,
            dueDate: dueDate,
            priority: priority,
            isFlagged: isDone ? false : isFlagged,
            resolution: isDone ? .done : nil,
            completedAt: isDone ? .now : nil,
            remote: remote,
            position: position,
            labelIDs: labelIDs,
            initiativeID: initiativeID,
            links: links,
            checklist: checklist,
            createdBy: createdBy
        )
        try await issues.save([issue])
        return issue
    }

    // MARK: - 同期

    /// リモートの Issue を取り込む。取り込みの結果の Issue と、新しく作ったかを返す。
    ///
    /// サービスの名前と外部の ID が同じ同期の Issue があれば、取り込み元のリモートの状態だけを更新する。
    /// Taskat の値（タイトル、説明、ステータス、チェックリストなど）は変えず、プロジェクトの指定も使わない。
    /// なければ、指定されたプロジェクトに同期の Issue を作る。
    /// - タイトルは `title` を使い、省けばリモートのタイトルを使う
    /// - ステータスは、リモートのカテゴリと同じカテゴリの、一番左のステータスにする（なければ一番左のステータス）
    /// - 説明は `body` を入れる
    ///
    /// - Parameter projectKey: 新しく作るときのプロジェクトのキー。更新するときは使わない（調べもしない）。
    /// - Throws: 新しく作るときに、プロジェクトがない、アーカイブ済み、タイトルが規則に違反しているときは `DomainError`。
    ///   リモートのタイトルが Taskat のタイトルの上限より長いときは、`title` に短いタイトルを指定するよう促す。
    func importRemote(
        _ remote: RemoteSource,
        intoProjectWithKey projectKey: String,
        title: String? = nil,
        body: String = "",
        createdBy: Creator
    ) async throws -> (issue: Issue, isNew: Bool) {
        if var existing = try await issues.fetchAll().first(where: { issue in
            issue.remote.map { $0.refersToSameIssue(as: remote) } ?? false
        }) {
            existing.updateRemote(remote)
            try await issues.save([existing])
            return (existing, false)
        }
        let projectID = try await projects.find(key: projectKey).id
        let statusList = try await statusList()
        let status = statusList.statuses.first { $0.category == remote.category } ?? statusList.first
        var issue: Issue
        do {
            issue = try await create(
                projectID: projectID, title: title ?? remote.title, body: body, createdBy: createdBy, remote: remote
            )
        } catch DomainError.issueTitleTooLong(let length, let limit) where title == nil {
            throw DomainError.remoteTitleTooLongForIssue(length: length, limit: limit)
        }
        if status.id != issue.statusID {
            issue = try await move(issue.id, toStatus: status.id, before: nil).first { $0.id == issue.id } ?? issue
        }
        return (issue, true)
    }

    /// 同期の Issue の取り込み元を、リモートの今の状態で更新する。最後に同期した日時は今にする。
    ///
    /// サービスの名前と外部の ID は変えない。`url` を省くと今の URL のままにする。Taskat の値（タイトル、ステータスなど）は変えない。
    ///
    /// - Throws: Issue がない、同期の Issue でない、値が規則に違反しているときは `DomainError`。
    func updateRemote(
        _ issueID: Issue.ID,
        status: String,
        category: StatusCategory,
        title: String,
        url: String? = nil
    ) async throws -> Issue {
        var issue = try await find(issueID)
        guard let current = issue.remote else {
            throw DomainError.issueNotSynced(key: issue.key.description)
        }
        issue.updateRemote(try RemoteSource(
            service: current.service,
            externalID: current.externalID,
            url: url ?? current.url.absoluteString,
            status: status,
            category: category,
            title: title
        ))
        try await issues.save([issue])
        return issue
    }

    // MARK: - 項目の変更

    /// 複数の項目をまとめて変更する。どれかが規則に違反していれば、どの項目も変更しない。
    ///
    /// `expectedUpdatedAt` を渡すと、保存されている更新日時とミリ秒の単位まで比べ、違えば変更しない。
    ///
    /// 付けるラベルのうち、存在しないものの id は外す。
    ///
    /// - Throws: Issue がない、タイトルが規則に違反している、完了のカテゴリでないのに完了理由を指定した、
    ///   取り組みがない、ほかのプロジェクトのラベルを指定した、開始日が期限より後になる、ほかの操作で変更されていたときは `DomainError`。
    func update(_ issueID: Issue.ID, with changes: IssueChanges, expectedUpdatedAt: Date? = nil) async throws -> Issue {
        var labelIDs = changes.labelIDs
        if let requested = labelIDs {
            labelIDs = try await usableLabelIDs(requested, projectID: find(issueID).projectID)
        }
        if case let .some(.some(initiativeID)) = changes.initiativeID,
           try await issues.fetch(id: issueID)?.initiativeID != initiativeID {
            // すでに入っている取り組みを指定し直すだけなら、アーカイブしていても受け付ける。
            try await checkInitiativeExists(initiativeID)
        }
        let statusList = try await statusList()
        return try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { issue in
            if let resolution = changes.resolution {
                try issue.changeResolution(to: resolution, statusCategory: statusList.category(of: issue))
            }
            if let title = changes.title {
                try issue.retitle(to: title)
            }
            if let body = changes.body {
                issue.updateBody(body)
            }
            if let startDate = changes.startDate {
                issue.changeStartDate(to: startDate)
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
            if let labelIDs {
                issue.changeLabels(to: labelIDs)
            }
            if let initiativeID = changes.initiativeID {
                issue.changeInitiative(to: initiativeID)
            }
        }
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
    /// - Throws: 文が空、または長すぎる、期限が Issue の期限より後のときは `DomainError`。
    func addChecklistItem(
        to issueID: Issue.ID,
        text: String,
        note: String = "",
        prerequisite: String = "",
        dueDate: Date? = nil,
        expectedUpdatedAt: Date? = nil
    ) async throws -> Issue {
        let item = try ChecklistItem(text: text, note: note, prerequisite: prerequisite, dueDate: dueDate)
        return try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { $0.addChecklistItem(item) }
    }

    /// チェックリストの項目を変更する。`nil` を渡した値は変えない。
    /// 期限（`dueDate`）は、`.some(nil)` を渡すと外す。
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
        dueDate: Date?? = nil,
        isDone: Bool? = nil,
        state: ChecklistItemState? = nil,
        expectedUpdatedAt: Date? = nil
    ) async throws -> Issue {
        try await modify(issueID, expectedUpdatedAt: expectedUpdatedAt) { issue in
            guard let item = issue.checklist.first(where: { $0.id == itemID }) else {
                throw DomainError.checklistItemNotFound(id: itemID)
            }
            if text != nil || note != nil || prerequisite != nil || dueDate != nil {
                try issue.editChecklistItem(
                    id: itemID,
                    text: text ?? item.text,
                    note: note ?? item.note,
                    prerequisite: prerequisite ?? item.prerequisite,
                    dueDate: dueDate ?? item.dueDate
                )
            }
            if let state {
                issue.setChecklistItem(id: itemID, state: state)
            } else if let isDone {
                issue.setChecklistItem(id: itemID, state: isDone ? .done : .open)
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

    /// Issue を別のプロジェクトへ移す。ステータスは変えず、移動先の同じ列の末尾に入れる。
    ///
    /// 課題キーは、移動先のプロジェクトで新しく振る。前の課題キーでは開けなくなり、その番号は使い回さない。
    /// 移す前のプロジェクトのラベルは、移動先に同じ名前のラベルがあればそれに替え、なければ外す。
    /// 移した Issue と、元の列で順序を振り直した Issue を返す。今と同じプロジェクトを渡したときは何も変えず、空の配列を返す。
    ///
    /// - Throws: Issue がなければ `DomainError.issueNotFound`、プロジェクトがなければ `DomainError.projectNotFound`、
    ///   移動先のプロジェクトがアーカイブ済みなら `DomainError.projectArchived`。
    func changeProject(
        of issueID: Issue.ID,
        to projectID: Project.ID,
        expectedUpdatedAt: Date? = nil
    ) async throws -> [Issue] {
        var moving = try await find(issueID)
        try Self.checkNotModified(moving, expectedUpdatedAt: expectedUpdatedAt)
        guard let project = try await projects.fetchAll().first(where: { $0.id == projectID }) else {
            throw DomainError.projectNotFound(id: projectID)
        }
        guard projectID != moving.projectID else {
            return []
        }
        guard !project.isArchived else {
            throw DomainError.projectArchived(name: project.name)
        }
        let statusID = moving.statusID
        let sourceColumn = try await issues.fetchAll(projectID: moving.projectID)
            .filter { $0.statusID == statusID && $0.id != issueID }
            .sorted { $0.position < $1.position }
        let position = try await issues.fetchAll(projectID: projectID).count { $0.statusID == statusID }
        let labelIDs = try await labels.fetchAll().carriedOver(moving.labelIDs, to: projectID)

        let number = try await projects.nextIssueNumber(for: projectID)
        moving.changeLabels(to: labelIDs)
        moving.changeProject(to: projectID, key: try IssueKey(projectKey: project.key, number: number))
        moving.updatePosition(position)

        let changed = [moving] + renumbered(sourceColumn)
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
        try issue.checkDateOrder()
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

    /// Issue を入れられる取り組みかを確かめる。
    ///
    /// - Throws: 取り組みがなければ `DomainError.initiativeNotFound`、アーカイブしていれば `DomainError.initiativeArchived`。
    private func checkInitiativeExists(_ initiativeID: Initiative.ID) async throws {
        guard let initiative = try await initiatives.fetchAll().first(where: { $0.id == initiativeID }) else {
            throw DomainError.initiativeNotFound(id: initiativeID)
        }
        guard !initiative.isArchived else {
            throw DomainError.initiativeArchived(name: initiative.name)
        }
    }

    /// 渡したラベルの id のうち、存在するものだけを返す。途中で消されたラベルは、黙って外す。
    ///
    /// - Throws: ほかのプロジェクトのラベルがあれば `DomainError.labelNotAvailable`。
    private func usableLabelIDs(_ labelIDs: Set<IssueLabel.ID>, projectID: Project.ID) async throws -> Set<IssueLabel.ID> {
        guard !labelIDs.isEmpty else {
            return []
        }
        let requested = try await labels.fetchAll().filter { labelIDs.contains($0.id) }
        if let label = requested.first(where: { !$0.isUsable(in: projectID) }) {
            let project = try await projects.fetchAll().first { $0.id == projectID }
            throw DomainError.labelNotAvailable(name: label.name, project: project?.name ?? "")
        }
        return Set(requested.map(\.id))
    }

    private func statusList() async throws -> StatusList {
        guard let statusList = try await statuses.fetch() else {
            // 起動時にステータスの一覧を用意するため、通常は起きない。
            return StatusList.defaults()
        }
        return statusList
    }
}

nonisolated private extension StatusList {
    /// Issue のステータスのカテゴリ。ステータスが見つからなければ（通常は起きない）未着手として扱う。
    func category(of issue: Issue) -> StatusCategory {
        status(id: issue.statusID)?.category ?? .todo
    }
}
