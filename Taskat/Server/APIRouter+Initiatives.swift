//
//  APIRouter+Initiatives.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// 取り組みの API。取り組みはプロジェクトの中にあるため、プロジェクトのキーの下に置く。
extension APIRouter {
    func listInitiatives(_ parameters: Parameters) async throws -> HTTPResponse {
        let project = try await initiativeProject(parameters)
        let initiatives = try await useCases.initiatives.list(in: project.id)
        return .json(200, ListDTO(initiatives.map { InitiativeDTO($0, projectKey: project.key.rawValue) }))
    }

    func createInitiative(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let project = try await initiativeProject(parameters)
        let body = try RequestBody(request.body)
        let initiative = try await useCases.initiatives.create(
            in: project.id,
            name: try body.requiredString("name"),
            body: try body.string("body") ?? ""
        )
        return changed(.json(201, InitiativeDTO(initiative, projectKey: project.key.rawValue)))
    }

    func updateInitiative(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let project = try await initiativeProject(parameters)
        let current = try await useCases.initiatives.find(parameters["initiative"] ?? "", in: project.id)
        let body = try RequestBody(request.body)
        let initiative = try await useCases.initiatives.update(
            current.id,
            name: try body.string("name"),
            body: try body.string("body")
        )
        return changed(.json(200, InitiativeDTO(initiative, projectKey: project.key.rawValue)))
    }

    func deleteInitiative(_ parameters: Parameters) async throws -> HTTPResponse {
        let project = try await initiativeProject(parameters)
        let initiative = try await useCases.initiatives.find(parameters["initiative"] ?? "", in: project.id)
        _ = try await useCases.initiatives.delete(initiative.id)
        return changed(HTTPResponse(status: 204))
    }

    private func initiativeProject(_ parameters: Parameters) async throws -> Project {
        try await useCases.projects.find(key: parameters["key"] ?? "")
    }
}
