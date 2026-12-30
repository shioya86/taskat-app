//
//  APIRouter+Issues.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// Issue とコメントの API。
extension APIRouter {
    // MARK: - 読み取り

    func listIssues(_ request: HTTPRequest) async throws -> HTTPResponse {
        var query = IssueQuery()
        query.projectKey = request.query["project"]
        query.statusName = request.query["status"]
        query.labelName = request.query["label"]
        query.initiative = request.query["initiative"]
        if let category = request.query["category"] {
            guard let value = StatusCategory(rawValue: category) else {
                throw RequestError("category には todo、inProgress、done のどれかを指定してください。")
            }
            query.category = value
        }
        query.includeArchived = try boolQuery(request, "include_archived")
        // 指定がなければ絞り込まない。true なら印のある Issue だけ、false なら印のない Issue だけにする。
        if request.query["flagged"] != nil {
            query.isFlagged = try boolQuery(request, "flagged")
        }
        if request.query["synced"] != nil {
            query.isSynced = try boolQuery(request, "synced")
        }
        if request.query["needs_review"] != nil {
            query.needsReview = try boolQuery(request, "needs_review")
        }

        let issues = try await useCases.issues.list(matching: query)
        let comments = try await useCases.comments.list()
        let context = try await issueContext(commentCounts: Dictionary(comments.map { ($0.issueID, 1) }, uniquingKeysWith: +))
        return .json(200, ListDTO(issues.map(context.dto(for:))))
    }

    func getIssue(_ parameters: Parameters) async throws -> HTTPResponse {
        try await issueResponse(try await issue(parameters))
    }

    func listComments(_ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        return .json(200, ListDTO(try await useCases.comments.list(of: issue.id).map(CommentDTO.init)))
    }

    // MARK: - 作成、変更、削除

    func createIssue(_ request: HTTPRequest) async throws -> HTTPResponse {
        let body = try RequestBody(request.body)
        let project = try await useCases.projects.find(key: try body.requiredString("project"))
        // 優先度は、送らなければ初期値（中）、null なら優先度なしにする。
        let priority: IssuePriority? = body.contains("priority")
            ? try body.enumValue("priority", as: IssuePriority.self)
            : .default
        let issue = try await useCases.issues.create(
            projectID: project.id,
            title: try body.requiredString("title"),
            statusID: try await body.string("status").asyncMap { try await useCases.statuses.find($0).id },
            body: try body.string("body") ?? "",
            startDate: try body.date("start_date"),
            dueDate: try body.date("due_date"),
            priority: priority,
            isFlagged: try body.bool("is_flagged") ?? false,
            labelIDs: try await labelIDs(try body.stringArray("labels") ?? [], usableIn: project.id),
            initiativeID: try await body.string("initiative").asyncMap { try await useCases.initiatives.find($0).id },
            links: try (body.links("links") ?? []).map { try ExternalLink(url: $0.url, title: $0.title) },
            checklist: try (body.stringArray("checklist") ?? []).map { try ChecklistItem(text: $0) },
            createdBy: request.creator
        )
        return changed(try await issueResponse(issue, status: 201))
    }

    func importIssue(_ request: HTTPRequest) async throws -> HTTPResponse {
        let body = try RequestBody(request.body)
        let category = try requiredCategory(body)
        let remote = try RemoteSource(
            service: try body.requiredString("service"),
            externalID: try body.requiredString("external_id"),
            url: try body.requiredString("url"),
            status: try body.requiredString("remote_status"),
            category: category,
            title: try body.requiredString("remote_title")
        )
        let result = try await useCases.issues.importRemote(
            remote,
            intoProjectWithKey: try body.requiredString("project"),
            title: try body.string("title"),
            body: try body.string("body") ?? "",
            createdBy: request.creator
        )
        return changed(try await issueResponse(result.issue, status: result.isNew ? 201 : 200))
    }

    func updateRemote(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let body = try RequestBody(request.body)
        let updated = try await useCases.issues.updateRemote(
            issue.id,
            status: try body.requiredString("remote_status"),
            category: try requiredCategory(body),
            title: try body.requiredString("remote_title"),
            url: try body.string("url")
        )
        return changed(try await issueResponse(updated))
    }

    func updateIssue(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let body = try RequestBody(request.body)
        var changes = IssueChanges()
        changes.title = try body.string("title")
        changes.body = try body.string("body")
        if body.contains("start_date") {
            changes.startDate = .some(try body.date("start_date"))
        }
        if body.contains("due_date") {
            changes.dueDate = .some(try body.date("due_date"))
        }
        if body.contains("priority") {
            changes.priority = .some(try body.enumValue("priority", as: IssuePriority.self))
        }
        changes.isFlagged = try body.bool("is_flagged")
        changes.resolution = try body.enumValue("resolution", as: IssueResolution.self)
        if let labels = try body.stringArray("labels") {
            changes.labelIDs = try await labelIDs(labels, usableIn: issue.projectID)
        }
        // null なら取り組みから外す。
        if body.contains("initiative") {
            changes.initiativeID = .some(
                try await body.string("initiative").asyncMap { try await useCases.initiatives.find($0).id }
            )
        }
        let updated = try await useCases.issues.update(
            issue.id,
            with: changes,
            expectedUpdatedAt: try body.dateTime("expected_updated_at")
        )
        return changed(try await issueResponse(updated))
    }

    func deleteIssue(_ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        _ = try await useCases.issues.delete(issue.id)
        return changed(HTTPResponse(status: 204))
    }

    func moveIssue(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let body = try RequestBody(request.body)
        let status = try await useCases.statuses.find(try body.requiredString("status"))
        let target = try await body.string("before").asyncMap { try await useCases.issues.find(key: $0) }
        _ = try await useCases.issues.move(
            issue.id,
            toStatus: status.id,
            before: target?.id,
            resolution: try body.enumValue("resolution", as: IssueResolution.self),
            expectedUpdatedAt: try body.dateTime("expected_updated_at")
        )
        return changed(try await issueResponse(try await useCases.issues.find(key: issue.key.description)))
    }

    func changeIssueProject(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let body = try RequestBody(request.body)
        let project = try await useCases.projects.find(key: try body.requiredString("project"))
        let updated = try await useCases.issues.changeProject(
            of: issue.id,
            to: project.id,
            expectedUpdatedAt: try body.dateTime("expected_updated_at")
        )
        return changed(try await issueResponse(updated.first { $0.id == issue.id } ?? issue))
    }

    // MARK: - リンクとチェックリスト

    func addLink(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let body = try RequestBody(request.body)
        let updated = try await useCases.issues.addLink(
            to: issue.id,
            url: try body.requiredString("url"),
            title: try body.string("title") ?? "",
            expectedUpdatedAt: try body.dateTime("expected_updated_at")
        )
        return changed(try await issueResponse(updated, status: 201))
    }

    func removeLink(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let updated = try await useCases.issues.removeLink(
            try uuid(parameters, "id"),
            from: issue.id,
            expectedUpdatedAt: try expectedUpdatedAt(fromQuery: request)
        )
        return changed(try await issueResponse(updated))
    }

    func addChecklistItem(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let body = try RequestBody(request.body)
        let updated = try await useCases.issues.addChecklistItem(
            to: issue.id,
            text: try body.requiredString("text"),
            note: try body.string("note") ?? "",
            prerequisite: try body.string("prerequisite") ?? "",
            dueDate: try body.date("due_date"),
            expectedUpdatedAt: try body.dateTime("expected_updated_at")
        )
        return changed(try await issueResponse(updated, status: 201))
    }

    func reorderChecklist(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let body = try RequestBody(request.body)
        guard let texts = try body.stringArray("items") else {
            throw RequestError("items にチェックリストの項目の id の配列を指定してください。")
        }
        let ids = try texts.map { text in
            guard let id = UUID(uuidString: text) else {
                throw RequestError("items には UUID の配列を指定してください。")
            }
            return id
        }
        let updated = try await useCases.issues.reorderChecklist(
            ids,
            in: issue.id,
            expectedUpdatedAt: try body.dateTime("expected_updated_at")
        )
        return changed(try await issueResponse(updated))
    }

    func updateChecklistItem(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let body = try RequestBody(request.body)
        let text = try body.string("text")
        let note = try body.string("note")
        let prerequisite = try body.string("prerequisite")
        // 期限は、送らなければ変えず、null なら外す。
        let dueDate: Date?? = body.contains("due_date") ? .some(try body.date("due_date")) : nil
        let isDone = try body.bool("is_done")
        let state = try body.enumValue("state", as: ChecklistItemState.self)
        guard text != nil || note != nil || prerequisite != nil || dueDate != nil || isDone != nil || state != nil else {
            throw RequestError("text、note、prerequisite、due_date、is_done、state のどれかを指定してください。")
        }
        guard isDone == nil || state == nil else {
            throw RequestError("is_done と state は同時に指定できません。取りやめるときは state に cancelled を指定してください。")
        }
        let updated = try await useCases.issues.updateChecklistItem(
            try uuid(parameters, "id"),
            in: issue.id,
            text: text,
            note: note,
            prerequisite: prerequisite,
            dueDate: dueDate,
            isDone: isDone,
            state: state,
            expectedUpdatedAt: try body.dateTime("expected_updated_at")
        )
        return changed(try await issueResponse(updated))
    }

    func removeChecklistItem(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let updated = try await useCases.issues.removeChecklistItem(
            try uuid(parameters, "id"),
            from: issue.id,
            expectedUpdatedAt: try expectedUpdatedAt(fromQuery: request)
        )
        return changed(try await issueResponse(updated))
    }

    // MARK: - コメント

    func addComment(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        let body = try RequestBody(request.body)
        let comment = try await useCases.comments.add(
            to: issue.id,
            body: try body.requiredString("body"),
            createdBy: request.creator
        )
        return changed(.json(201, CommentDTO(comment)))
    }

    func removeComment(_ parameters: Parameters) async throws -> HTTPResponse {
        let issue = try await issue(parameters)
        try await useCases.comments.remove(try uuid(parameters, "id"), from: issue.id)
        return changed(HTTPResponse(status: 204))
    }

    // MARK: - 補助

    /// リモートのステータスのカテゴリ。省くことはできない。
    private func requiredCategory(_ body: RequestBody) throws -> StatusCategory {
        guard let category = try body.enumValue("remote_category", as: StatusCategory.self) else {
            throw RequestError("remote_category を指定してください。")
        }
        return category
    }

    /// パスの課題キーの Issue。
    private func issue(_ parameters: Parameters) async throws -> Issue {
        try await useCases.issues.find(key: parameters["key"] ?? "")
    }

    /// ラベルの名前か id の一覧を、id の集合にする。
    private func labelIDs(_ references: [String], usableIn projectID: Project.ID) async throws -> Set<IssueLabel.ID> {
        var ids = Set<IssueLabel.ID>()
        for reference in references {
            ids.insert(try await useCases.labels.find(reference, usableIn: projectID).id)
        }
        return ids
    }

    private func issueResponse(_ issue: Issue, status: Int = 200) async throws -> HTTPResponse {
        // 1 件だけ返すときは、すべてのコメントを読まず、その Issue のコメントの件数だけを数える。
        let commentCount = try await useCases.comments.count(of: issue.id)
        return .json(status, try await issueContext(commentCounts: [issue.id: commentCount]).dto(for: issue))
    }

    /// Issue を JSON にするときに使う、プロジェクト、ステータス、ラベル、取り組みの一覧。コメントの件数は、呼び出す側が数えて渡す。
    private func issueContext(commentCounts: [Issue.ID: Int]) async throws -> IssueContext {
        IssueContext(
            projects: Dictionary(uniqueKeysWithValues: try await useCases.projects.list().map { ($0.id, $0) }),
            statusList: try await useCases.statuses.load(),
            labels: Dictionary(uniqueKeysWithValues: try await useCases.labels.list().map { ($0.id, $0) }),
            initiatives: Dictionary(uniqueKeysWithValues: try await useCases.initiatives.list().map { ($0.id, $0) }),
            commentCounts: commentCounts
        )
    }
}

private extension HTTPRequest {
    /// この要求で作ったものの作成元。MCP から呼ばれたら MCP、それ以外は REST にする。
    var creator: Creator {
        isFromMCP ? .mcp : .rest
    }
}
