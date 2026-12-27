//
//  SwiftDataStore.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

/// SwiftData への読み書きをまとめて受け持つアクター。
///
/// 5 つのリポジトリは、すべてこのアクターを通して読み書きする。
/// 同じ ModelContext を使うため、あるリポジトリで保存した内容が、ほかのリポジトリからもすぐに見える。
/// アクターなので、メインスレッドを止めずに読み書きでき、同時に呼ばれても順番に処理する。
@ModelActor
actor SwiftDataStore {
    // MARK: - Project

    func fetchProjects() throws -> [Project] {
        try projectRecords().map { try $0.toDomain() }
    }

    func saveProject(_ project: Project) throws {
        if let record = try projectRecord(id: project.id) {
            try record.update(from: project)
        } else {
            let nextOrder = (try projectRecords().map(\.sortOrder).max() ?? -1) + 1
            let record = ProjectRecord(
                id: project.id, key: "", name: "", body: "", linksJSON: Data(), color: "", icon: "",
                archivedAt: nil, createdAt: project.createdAt, sortOrder: nextOrder, lastIssueNumber: 0
            )
            try record.update(from: project)
            modelContext.insert(record)
        }
        try modelContext.save()
    }

    func saveProjectOrder(_ projectIDs: [UUID]) throws {
        let records = try projectRecords()
        let ordered = projectIDs.compactMap { id in records.first { $0.id == id } }
        let rest = records.filter { !projectIDs.contains($0.id) }
        for (order, record) in (ordered + rest).enumerated() {
            record.sortOrder = order
        }
        try modelContext.save()
    }

    func deleteProject(id: UUID) throws {
        try modelContext.delete(model: ProjectRecord.self, where: #Predicate { $0.id == id })
        try modelContext.save()
    }

    func nextIssueNumber(projectID: UUID) throws -> Int {
        guard let record = try projectRecord(id: projectID) else {
            throw DomainError.projectNotFound(id: projectID)
        }
        record.lastIssueNumber += 1
        try modelContext.save()
        return record.lastIssueNumber
    }

    // MARK: - Issue

    func fetchIssues() throws -> [Issue] {
        try modelContext.fetch(FetchDescriptor<IssueRecord>()).map { try $0.toDomain() }
    }

    func fetchIssues(projectID: UUID) throws -> [Issue] {
        let descriptor = FetchDescriptor<IssueRecord>(predicate: #Predicate { $0.projectID == projectID })
        return try modelContext.fetch(descriptor).map { try $0.toDomain() }
    }

    func fetchIssue(id: UUID) throws -> Issue? {
        try issueRecord(id: id)?.toDomain()
    }

    func saveIssues(_ issues: [Issue]) throws {
        for issue in issues {
            if let record = try issueRecord(id: issue.id) {
                try record.update(from: issue)
            } else {
                let record = IssueRecord(
                    id: issue.id, projectID: issue.projectID, projectKey: "", number: 0, title: "", body: "",
                    statusID: issue.statusID, dueDate: nil, priority: nil, isFlagged: false, resolution: nil, position: 0, labelIDsJSON: Data(),
                    linksJSON: Data(), checklistJSON: Data(), createdAt: issue.createdAt, createdBy: nil,
                    updatedAt: issue.updatedAt
                )
                try record.update(from: issue)
                modelContext.insert(record)
            }
        }
        try modelContext.save()
    }

    func deleteIssue(id: UUID) throws {
        try modelContext.delete(model: IssueRecord.self, where: #Predicate { $0.id == id })
        try modelContext.save()
    }

    func deleteIssues(projectID: UUID) throws {
        try modelContext.delete(model: IssueRecord.self, where: #Predicate { $0.projectID == projectID })
        try modelContext.save()
    }

    // MARK: - Comment

    func fetchComments() throws -> [IssueComment] {
        try modelContext.fetch(FetchDescriptor<CommentRecord>()).map { try $0.toDomain() }
    }

    func saveComment(_ comment: IssueComment) throws {
        let id = comment.id
        if let record = try modelContext.fetch(FetchDescriptor<CommentRecord>(predicate: #Predicate { $0.id == id })).first {
            record.body = comment.body
        } else {
            modelContext.insert(CommentRecord(
                id: comment.id,
                issueID: comment.issueID,
                body: comment.body,
                createdAt: comment.createdAt,
                createdBy: comment.createdBy?.rawValue
            ))
        }
        try modelContext.save()
    }

    func deleteComment(id: UUID) throws {
        try modelContext.delete(model: CommentRecord.self, where: #Predicate { $0.id == id })
        try modelContext.save()
    }

    func deleteComments(issueIDs: [UUID]) throws {
        try modelContext.delete(model: CommentRecord.self, where: #Predicate { issueIDs.contains($0.issueID) })
        try modelContext.save()
    }

    // MARK: - Status

    func fetchStatusList() throws -> StatusList? {
        let descriptor = FetchDescriptor<StatusRecord>(sortBy: [SortDescriptor(\.sortOrder)])
        let records = try modelContext.fetch(descriptor)
        guard !records.isEmpty else {
            return nil
        }
        return try StatusList(records.map { try $0.toDomain() })
    }

    func saveStatusList(_ statusList: StatusList) throws {
        try modelContext.delete(model: StatusRecord.self)
        for (order, status) in statusList.statuses.enumerated() {
            modelContext.insert(StatusRecord(id: status.id, name: status.name, category: status.category.rawValue, sortOrder: order))
        }
        try modelContext.save()
    }

    // MARK: - Label

    func fetchLabels() throws -> [IssueLabel] {
        try modelContext.fetch(FetchDescriptor<LabelRecord>()).map { try $0.toDomain() }
    }

    func saveLabel(_ label: IssueLabel) throws {
        let id = label.id
        if let record = try modelContext.fetch(FetchDescriptor<LabelRecord>(predicate: #Predicate { $0.id == id })).first {
            record.name = label.name
            record.color = label.color.rawValue
        } else {
            modelContext.insert(LabelRecord(id: label.id, name: label.name, color: label.color.rawValue))
        }
        try modelContext.save()
    }

    func deleteLabel(id: UUID) throws {
        try modelContext.delete(model: LabelRecord.self, where: #Predicate { $0.id == id })
        try modelContext.save()
    }

    // MARK: - Private

    private func projectRecords() throws -> [ProjectRecord] {
        try modelContext.fetch(FetchDescriptor<ProjectRecord>(sortBy: [SortDescriptor(\.sortOrder)]))
    }

    private func projectRecord(id: UUID) throws -> ProjectRecord? {
        try modelContext.fetch(FetchDescriptor<ProjectRecord>(predicate: #Predicate { $0.id == id })).first
    }

    private func issueRecord(id: UUID) throws -> IssueRecord? {
        try modelContext.fetch(FetchDescriptor<IssueRecord>(predicate: #Predicate { $0.id == id })).first
    }
}
