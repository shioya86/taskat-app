//
//  APIRouter+Initiatives.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// 取り組みの API。
extension APIRouter {
    func listInitiatives(_ request: HTTPRequest) async throws -> HTTPResponse {
        let includeArchived = try boolQuery(request, "include_archived")
        let progress = try await useCases.initiatives.progress()
        let initiatives = try await useCases.initiatives.list().filter { includeArchived || !$0.isArchived }
        return .json(200, ListDTO(initiatives.map { InitiativeDTO($0, progress: progress[$0.id]) }))
    }

    func archiveInitiative(_ parameters: Parameters, archived: Bool) async throws -> HTTPResponse {
        let current = try await useCases.initiatives.find(parameters["initiative"] ?? "")
        let initiative = archived
            ? try await useCases.initiatives.archive(current.id)
            : try await useCases.initiatives.unarchive(current.id)
        return changed(.json(200, InitiativeDTO(initiative, progress: try await progress(of: initiative))))
    }

    func createInitiative(_ request: HTTPRequest) async throws -> HTTPResponse {
        let body = try RequestBody(request.body)
        let initiative = try await useCases.initiatives.create(
            name: try body.requiredString("name"),
            body: try body.string("body") ?? "",
            targetDate: try body.date("target_date")
        )
        return changed(.json(201, InitiativeDTO(initiative, progress: try await progress(of: initiative))))
    }

    func updateInitiative(_ request: HTTPRequest, _ parameters: Parameters) async throws -> HTTPResponse {
        let current = try await useCases.initiatives.find(parameters["initiative"] ?? "")
        let body = try RequestBody(request.body)
        let initiative = try await useCases.initiatives.update(
            current.id,
            name: try body.string("name"),
            body: try body.string("body"),
            // 項目を省いたときは変えず、null を渡したときは外す。
            targetDate: body.contains("target_date") ? .some(try body.date("target_date")) : nil
        )
        return changed(.json(200, InitiativeDTO(initiative, progress: try await progress(of: initiative))))
    }

    private func progress(of initiative: Initiative) async throws -> InitiativeProgress? {
        try await useCases.initiatives.progress()[initiative.id]
    }

    func deleteInitiative(_ parameters: Parameters) async throws -> HTTPResponse {
        let initiative = try await useCases.initiatives.find(parameters["initiative"] ?? "")
        _ = try await useCases.initiatives.delete(initiative.id)
        return changed(HTTPResponse(status: 204))
    }
}
