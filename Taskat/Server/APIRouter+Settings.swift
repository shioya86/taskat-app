//
//  APIRouter+Settings.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// プロジェクト、ステータス、ラベルの API。
extension APIRouter {
    // MARK: - プロジェクト

    func listProjects(_ request: HTTPRequest) async throws -> HTTPResponse {
        let includeArchived = try boolQuery(request, "include_archived")
        let projects = try await useCases.projects.list().filter { includeArchived || !$0.isArchived }
        return .json(200, ListDTO(try await projectDTOs(projects)))
    }

    func getProject(_ parameters: Parameters) async throws -> HTTPResponse {
        .json(200, try await projectDTO(try await project(parameters)))
    }

    func createProject(_ request: HTTPRequest) async throws -> HTTPResponse {
        let body = try RequestBody(request.body)
        let project = try await useCases.projects.create(
            name: try body.requiredString("name"),
            key: try body.requiredString("key"),
            body: try body.string("body") ?? "",
            links: try externalLinks(body) ?? [],
            color: try body.enumValue("color", as: PaletteColor.self) ?? .blue,
            icon: try body.enumValue("icon", as: ProjectIcon.self) ?? .folder
        )
        return changed(.json(201, try await projectDTO(project)))
    }

    func updateProject(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let current = try await project(parameters)
        let body = try RequestBody(request.body)
        // 送られなかった項目は、今の値のままにする。
        let project = try await useCases.projects.update(
            current.id,
            name: try body.string("name") ?? current.name,
            body: try body.string("body") ?? current.body,
            links: try externalLinks(body) ?? current.links,
            color: try body.enumValue("color", as: PaletteColor.self) ?? current.color,
            icon: try body.enumValue("icon", as: ProjectIcon.self) ?? current.icon
        )
        return changed(.json(200, try await projectDTO(project)))
    }

    func deleteProject(_ parameters: Parameters) async throws -> HTTPResponse {
        try await useCases.projects.delete(try await project(parameters).id)
        return changed(HTTPResponse(status: 204))
    }

    func archiveProject(_ parameters: Parameters, archived: Bool) async throws -> HTTPResponse {
        let project = try await project(parameters)
        if archived {
            try await useCases.projects.archive(project.id)
        } else {
            try await useCases.projects.unarchive(project.id)
        }
        return changed(.json(200, try await projectDTO(try await useCases.projects.find(key: project.key.rawValue))))
    }

    func reorderProjects(_ request: HTTPRequest) async throws -> HTTPResponse {
        let body = try RequestBody(request.body)
        guard let keys = try body.stringArray("projects") else {
            throw RequestError("projects にプロジェクトのキーの配列を指定してください。")
        }
        var ids: [Project.ID] = []
        for key in keys {
            ids.append(try await useCases.projects.find(key: key).id)
        }
        try await useCases.projects.reorder(ids)
        return changed(.json(200, ListDTO(try await projectDTOs(try await useCases.projects.list()))))
    }

    private func project(_ parameters: Parameters) async throws -> Project {
        try await useCases.projects.find(key: parameters["key"] ?? "")
    }

    private func externalLinks(_ body: RequestBody) throws -> [ExternalLink]? {
        try body.links("links")?.map { try ExternalLink(url: $0.url, title: $0.title) }
    }

    private func projectDTO(_ project: Project) async throws -> ProjectDTO {
        try await projectDTOs([project])[0]
    }

    private func projectDTOs(_ projects: [Project]) async throws -> [ProjectDTO] {
        let counts = Dictionary(try await useCases.issues.list().map { ($0.projectID, 1) }, uniquingKeysWith: +)
        return projects.map { ProjectDTO($0, issueCount: counts[$0.id] ?? 0) }
    }

    // MARK: - ステータス

    func listStatuses(_ parameters: Parameters) async throws -> HTTPResponse {
        let list = try await useCases.statuses.load(projectID: try await project(parameters).id)
        return .json(200, ListDTO(list.statuses.map(StatusDTO.init)))
    }

    func createStatus(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let project = try await project(parameters)
        let body = try RequestBody(request.body)
        let list = try await useCases.statuses.add(
            name: try body.requiredString("name"),
            category: try body.enumValue("category", as: StatusCategory.self) ?? .inProgress,
            to: project.id
        )
        let status = list.statuses.last ?? list.first
        return changed(.json(201, StatusDTO(status)))
    }

    func updateStatus(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let project = try await project(parameters)
        let current = try await useCases.statuses.find(parameters["status"] ?? "", in: project.id)
        let body = try RequestBody(request.body)
        let (list, _) = try await useCases.statuses.update(
            current.id,
            in: project.id,
            name: try body.string("name") ?? current.name,
            category: try body.enumValue("category", as: StatusCategory.self) ?? current.category
        )
        return changed(.json(200, StatusDTO(list.status(id: current.id) ?? current)))
    }

    func reorderStatuses(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let project = try await project(parameters)
        let body = try RequestBody(request.body)
        guard let references = try body.stringArray("statuses") else {
            throw RequestError("statuses にステータスの名前か id の配列を指定してください。")
        }
        var ids: [Status.ID] = []
        for reference in references {
            ids.append(try await useCases.statuses.find(reference, in: project.id).id)
        }
        let list = try await useCases.statuses.reorder(ids, in: project.id)
        return changed(.json(200, ListDTO(list.statuses.map(StatusDTO.init))))
    }

    func deleteStatus(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let project = try await project(parameters)
        let status = try await useCases.statuses.find(parameters["status"] ?? "", in: project.id)
        var destinationID: Status.ID?
        if let destination = request.query["move_to"] {
            destinationID = try await useCases.statuses.find(destination, in: project.id).id
        }
        _ = try await useCases.statuses.delete(status.id, in: project.id, movingIssuesTo: destinationID)
        return changed(HTTPResponse(status: 204))
    }

    // MARK: - ラベル

    func listLabels() async throws -> HTTPResponse {
        let projects = try await projectsByID()
        return .json(200, ListDTO(try await useCases.labels.list().map { LabelDTO($0, projects: projects) }))
    }

    func createLabel(_ request: HTTPRequest) async throws -> HTTPResponse {
        let body = try RequestBody(request.body)
        // 省いただけで共通のラベルが増えないよう、どのプロジェクトのラベルかを必ず指定させる。
        guard body.contains("project") else {
            throw RequestError("project に、ラベルを使うプロジェクトのキーを指定してください。すべてのプロジェクトで使うときは null を指定してください。")
        }
        let label = try await useCases.labels.create(
            name: try body.requiredString("name"),
            body: try body.string("body") ?? "",
            color: try body.enumValue("color", as: PaletteColor.self) ?? .gray,
            projectID: try await labelProjectID(body)
        )
        return changed(.json(201, LabelDTO(label, projects: try await projectsByID())))
    }

    func updateLabel(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let current = try await useCases.labels.find(parameters["label"] ?? "")
        let body = try RequestBody(request.body)
        let (label, _) = try await useCases.labels.update(
            current.id,
            name: try body.string("name") ?? current.name,
            body: body.contains("body") ? try body.string("body") ?? "" : current.body,
            color: try body.enumValue("color", as: PaletteColor.self) ?? current.color,
            projectID: body.contains("project") ? try await labelProjectID(body) : current.projectID
        )
        return changed(.json(200, LabelDTO(label, projects: try await projectsByID())))
    }

    /// ラベルが属するプロジェクト。`null` なら共通のラベルとして `nil` を返す。
    private func labelProjectID(_ body: RequestBody) async throws -> Project.ID? {
        try await body.string("project").asyncMap { try await useCases.projects.find(key: $0).id }
    }

    private func projectsByID() async throws -> [Project.ID: Project] {
        Dictionary(uniqueKeysWithValues: try await useCases.projects.list().map { ($0.id, $0) })
    }

    func deleteLabel(_ parameters: Parameters) async throws -> HTTPResponse {
        let label = try await useCases.labels.find(parameters["label"] ?? "")
        _ = try await useCases.labels.delete(label.id)
        return changed(HTTPResponse(status: 204))
    }
}
