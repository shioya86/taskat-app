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
/// ラベル、リンク、チェックリストの項目の結び付きも、ここで書き込む。
/// 同じ ModelContext を使うため、あるリポジトリで保存した内容が、ほかのリポジトリからもすぐに見える。
/// アクターなので、メインスレッドを止めずに読み書きでき、同時に呼ばれても順番に処理する。
@ModelActor
actor SwiftDataStore {
    // MARK: - Project

    func fetchProjects() throws -> [Project] {
        try projectRecords().map { try $0.toDomain() }
    }

    func saveProject(_ project: Project) throws {
        let record: ProjectRecord
        if let existing = try projectRecord(id: project.id) {
            record = existing
        } else {
            let nextOrder = (try projectRecords().map(\.sortOrder).max() ?? -1) + 1
            record = ProjectRecord(
                id: project.id, key: "", name: "", body: "", color: "", icon: "",
                archivedAt: nil, createdAt: project.createdAt, sortOrder: nextOrder, lastIssueNumber: 0
            )
            modelContext.insert(record)
        }
        record.update(from: project)
        record.links = linkRecords(for: project.links, replacing: record.links)
        try modelContext.save()
    }

    func saveProjectOrder(_ projectIDs: [UUID]) throws {
        for (order, record) in try projectRecords().reordered(by: projectIDs, id: \.id).enumerated() {
            record.sortOrder = order
        }
        try modelContext.save()
    }

    func deleteProject(id: UUID) throws {
        // 結び付いたリンクも消えるよう、1 件ずつ消す（条件を指定した一括の削除では、結び付きの規則が働かないことがある）。
        try projectRecord(id: id).map(modelContext.delete)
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

    func lastIssueNumbers() throws -> [UUID: Int] {
        Dictionary(uniqueKeysWithValues: try projectRecords().map { ($0.id, $0.lastIssueNumber) })
    }

    // MARK: - Issue

    func fetchIssues() throws -> [Issue] {
        try issues(from: modelContext.fetch(FetchDescriptor<IssueRecord>()))
    }

    func fetchIssues(projectID: UUID) throws -> [Issue] {
        let descriptor = FetchDescriptor<IssueRecord>(predicate: #Predicate { $0.projectID == projectID })
        return try issues(from: modelContext.fetch(descriptor))
    }

    func fetchIssues(labelID: UUID) throws -> [Issue] {
        try issues(from: labelRecord(id: labelID)?.issues ?? [])
    }

    func fetchIssue(id: UUID) throws -> Issue? {
        try issueRecord(id: id).map { try $0.toDomain(remote: remoteSourceRecord(issueID: id)) }
    }

    func saveIssues(_ issues: [Issue]) throws {
        for issue in issues {
            try upsertIssue(issue)
        }
        try modelContext.save()
    }

    /// Issue を、保存せずに書き換える（なければ加える）。
    private func upsertIssue(_ issue: Issue) throws {
        let record: IssueRecord
        if let existing = try issueRecord(id: issue.id) {
            record = existing
        } else {
            record = IssueRecord(
                id: issue.id, projectID: issue.projectID, projectKey: "", number: 0, title: "", body: "",
                statusID: issue.statusID, startDate: nil, dueDate: nil, priority: nil, isFlagged: false, resolution: nil, completedAt: nil, position: 0,
                createdAt: issue.createdAt, createdBy: nil, updatedAt: issue.updatedAt
            )
            modelContext.insert(record)
        }
        record.update(from: issue)
        if Set(record.labels.map(\.id)) != issue.labelIDs {
            record.labels = try labelRecords(ids: issue.labelIDs)
        }
        if record.initiative?.id != issue.initiativeID {
            record.initiative = try issue.initiativeID.flatMap(initiativeRecord(id:))
        }
        record.links = linkRecords(for: issue.links, replacing: record.links)
        record.checklistItems = checklistItemRecords(for: issue.checklist, replacing: record.checklistItems)
        try saveRemoteSource(issue.remote, issueID: issue.id)
    }

    // 結び付いたリンクとチェックリストの項目も消えるよう、1 件ずつ消す。取り込み元は Issue の id で指しているため、合わせて消す。

    func deleteIssue(id: UUID) throws {
        try issueRecord(id: id).map(modelContext.delete)
        try remoteSourceRecord(issueID: id).map(modelContext.delete)
        try modelContext.save()
    }

    func deleteIssues(projectID: UUID) throws {
        let descriptor = FetchDescriptor<IssueRecord>(predicate: #Predicate { $0.projectID == projectID })
        for record in try modelContext.fetch(descriptor) {
            try remoteSourceRecord(issueID: record.id).map(modelContext.delete)
            modelContext.delete(record)
        }
        try modelContext.save()
    }

    // MARK: - Comment

    func fetchComments() throws -> [IssueComment] {
        try modelContext.fetch(FetchDescriptor<CommentRecord>()).map { try $0.toDomain() }
    }

    func fetchComments(issueID: UUID) throws -> [IssueComment] {
        let descriptor = FetchDescriptor<CommentRecord>(predicate: #Predicate { $0.issueID == issueID })
        return try modelContext.fetch(descriptor).map { try $0.toDomain() }
    }

    func countComments(issueID: UUID) throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<CommentRecord>(predicate: #Predicate { $0.issueID == issueID }))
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
        if let record = try labelRecord(id: label.id) {
            record.name = label.name
            record.color = label.color.rawValue
        } else {
            modelContext.insert(LabelRecord(id: label.id, name: label.name, color: label.color.rawValue))
        }
        try modelContext.save()
    }

    func deleteLabel(id: UUID) throws {
        // Issue との結び付きも外れるよう、1 件ずつ消す。
        try labelRecord(id: id).map(modelContext.delete)
        try modelContext.save()
    }

    // MARK: - Initiative

    func fetchInitiatives() throws -> [Initiative] {
        try modelContext.fetch(FetchDescriptor<InitiativeRecord>()).map { try $0.toDomain() }
    }

    func saveInitiative(_ initiative: Initiative) throws {
        if let record = try initiativeRecord(id: initiative.id) {
            record.name = initiative.name
            record.body = initiative.body
            record.targetDate = initiative.targetDate
            record.archivedAt = initiative.archivedAt
        } else {
            modelContext.insert(InitiativeRecord(
                id: initiative.id,
                name: initiative.name,
                body: initiative.body,
                createdAt: initiative.createdAt,
                targetDate: initiative.targetDate,
                archivedAt: initiative.archivedAt
            ))
        }
        try modelContext.save()
    }

    func deleteInitiative(id: UUID) throws {
        // Issue との結び付きも外れるよう、1 件ずつ消す。
        try initiativeRecord(id: id).map(modelContext.delete)
        try modelContext.save()
    }

    // MARK: - データ全体の置き換え

    /// 保存しているデータを、すべて `data` で置き換える。最後に 1 回だけ保存し、途中で失敗したら変更を取り消す。
    ///
    /// id が重ならないよう決まっているデータ（プロジェクト、Issue、ラベル、取り組み）は、すべて消してから入れ直すのではなく、
    /// 同じ id のものを書き換え、新しいものを加え、なくなったものを消す。消すのと同じ id で入れるのを、1 回の保存の中で行わないため。
    func replaceAll(with data: BackupData) throws {
        do {
            try saveStatusListWithoutSaving(data.statusList)
            try replaceLabels(data.labels)
            try replaceInitiatives(data.initiatives)
            try replaceProjects(data.projects, lastIssueNumbers: data.lastIssueNumbers)
            try replaceIssues(data.issues)
            try replaceComments(data.comments)
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    private func saveStatusListWithoutSaving(_ statusList: StatusList) throws {
        for record in try modelContext.fetch(FetchDescriptor<StatusRecord>()) {
            modelContext.delete(record)
        }
        for (order, status) in statusList.statuses.enumerated() {
            modelContext.insert(StatusRecord(id: status.id, name: status.name, category: status.category.rawValue, sortOrder: order))
        }
    }

    private func replaceLabels(_ labels: [IssueLabel]) throws {
        let keep = Set(labels.map(\.id))
        for record in try modelContext.fetch(FetchDescriptor<LabelRecord>()) where !keep.contains(record.id) {
            modelContext.delete(record)
        }
        for label in labels {
            if let record = try labelRecord(id: label.id) {
                record.name = label.name
                record.color = label.color.rawValue
            } else {
                modelContext.insert(LabelRecord(id: label.id, name: label.name, color: label.color.rawValue))
            }
        }
    }

    private func replaceInitiatives(_ initiatives: [Initiative]) throws {
        let keep = Set(initiatives.map(\.id))
        for record in try modelContext.fetch(FetchDescriptor<InitiativeRecord>()) where !keep.contains(record.id) {
            modelContext.delete(record)
        }
        for initiative in initiatives {
            if let record = try initiativeRecord(id: initiative.id) {
                record.name = initiative.name
                record.body = initiative.body
                record.targetDate = initiative.targetDate
                record.archivedAt = initiative.archivedAt
                record.createdAt = initiative.createdAt
            } else {
                modelContext.insert(InitiativeRecord(
                    id: initiative.id, name: initiative.name, body: initiative.body,
                    createdAt: initiative.createdAt, targetDate: initiative.targetDate, archivedAt: initiative.archivedAt
                ))
            }
        }
    }

    private func replaceProjects(_ projects: [Project], lastIssueNumbers: [UUID: Int]) throws {
        let keep = Set(projects.map(\.id))
        for record in try projectRecords() where !keep.contains(record.id) {
            modelContext.delete(record)
        }
        for (order, project) in projects.enumerated() {
            let record: ProjectRecord
            if let existing = try projectRecord(id: project.id) {
                record = existing
            } else {
                record = ProjectRecord(
                    id: project.id, key: "", name: "", body: "", color: "", icon: "",
                    archivedAt: nil, createdAt: project.createdAt, sortOrder: order, lastIssueNumber: 0
                )
                modelContext.insert(record)
            }
            record.update(from: project)
            record.links = linkRecords(for: project.links, replacing: record.links)
            record.sortOrder = order
            record.lastIssueNumber = lastIssueNumbers[project.id] ?? 0
        }
    }

    private func replaceIssues(_ issues: [Issue]) throws {
        let keep = Set(issues.map(\.id))
        for record in try modelContext.fetch(FetchDescriptor<IssueRecord>()) where !keep.contains(record.id) {
            modelContext.delete(record)
        }
        for record in try modelContext.fetch(FetchDescriptor<RemoteSourceRecord>()) where !keep.contains(record.issueID) {
            modelContext.delete(record)
        }
        for issue in issues {
            try upsertIssue(issue)
        }
    }

    private func replaceComments(_ comments: [IssueComment]) throws {
        for record in try modelContext.fetch(FetchDescriptor<CommentRecord>()) {
            modelContext.delete(record)
        }
        for comment in comments {
            modelContext.insert(CommentRecord(
                id: comment.id, issueID: comment.issueID, body: comment.body,
                createdAt: comment.createdAt, createdBy: comment.createdBy?.rawValue
            ))
        }
    }

    // MARK: - Private

    private func initiativeRecord(id: UUID) throws -> InitiativeRecord? {
        try modelContext.fetch(FetchDescriptor<InitiativeRecord>(predicate: #Predicate { $0.id == id })).first
    }

    private func projectRecords() throws -> [ProjectRecord] {
        try modelContext.fetch(FetchDescriptor<ProjectRecord>(sortBy: [SortDescriptor(\.sortOrder)]))
    }

    private func projectRecord(id: UUID) throws -> ProjectRecord? {
        try modelContext.fetch(FetchDescriptor<ProjectRecord>(predicate: #Predicate { $0.id == id })).first
    }

    private func issueRecord(id: UUID) throws -> IssueRecord? {
        try modelContext.fetch(FetchDescriptor<IssueRecord>(predicate: #Predicate { $0.id == id })).first
    }

    /// Issue の保存用の型を、取り込み元と合わせて Domain の Issue にする。取り込み元は、まとめて 1 回で読む。
    private func issues(from records: [IssueRecord]) throws -> [Issue] {
        let remotes = Dictionary(
            try modelContext.fetch(FetchDescriptor<RemoteSourceRecord>()).map { ($0.issueID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return try records.map { try $0.toDomain(remote: remotes[$0.id]) }
    }

    private func remoteSourceRecord(issueID: UUID) throws -> RemoteSourceRecord? {
        try modelContext.fetch(FetchDescriptor<RemoteSourceRecord>(predicate: #Predicate { $0.issueID == issueID })).first
    }

    /// Issue の取り込み元を保存する。取り込み元がなくなったら消す（通常の Issue に戻すことはないが、保存の形として揃える）。
    private func saveRemoteSource(_ remote: RemoteSource?, issueID: UUID) throws {
        let existing = try remoteSourceRecord(issueID: issueID)
        guard let remote else {
            existing.map(modelContext.delete)
            return
        }
        let record = existing ?? {
            let record = RemoteSourceRecord(
                issueID: issueID, service: "", externalID: "", url: "", status: "", category: "", title: "", syncedAt: .now
            )
            modelContext.insert(record)
            return record
        }()
        record.update(from: remote)
    }

    private func labelRecord(id: UUID) throws -> LabelRecord? {
        try modelContext.fetch(FetchDescriptor<LabelRecord>(predicate: #Predicate { $0.id == id })).first
    }

    /// 指定された id のラベル。ない id は無視する（Issue の側で、存在しないラベルは外してある）。
    private func labelRecords(ids: Set<UUID>) throws -> [LabelRecord] {
        let ids = Array(ids)
        return try modelContext.fetch(FetchDescriptor<LabelRecord>(predicate: #Predicate { ids.contains($0.id) }))
    }

    /// Domain のリンクの一覧に合わせて、持ち主のリンクのデータを作り直す。
    /// 同じ id のものは書き換え、新しいものは加え、なくなったものは消す。
    private func linkRecords(for links: [ExternalLink], replacing existing: [LinkRecord]) -> [LinkRecord] {
        synced(links, replacing: existing, valueID: \.id, recordID: \.id) { link in
            LinkRecord(id: link.id, url: "", title: nil, sortOrder: 0)
        } update: { record, link, order in
            record.update(from: link, sortOrder: order)
        }
    }

    /// Domain のチェックリストに合わせて、Issue のチェックリストの項目のデータを作り直す。
    private func checklistItemRecords(for items: [ChecklistItem], replacing existing: [ChecklistItemRecord]) -> [ChecklistItemRecord] {
        synced(items, replacing: existing, valueID: \.id, recordID: \.id) { item in
            ChecklistItemRecord(id: item.id, text: "", state: "", note: "", prerequisite: "", sortOrder: 0)
        } update: { record, item, order in
            record.update(from: item, sortOrder: order)
        }
    }

    /// Domain の値の一覧に合わせて、結び付いたデータの一覧を作り直す。
    ///
    /// 同じ id のデータは書き換え、新しい値のデータは作って加え、一覧からなくなったデータは消す。
    private func synced<Value, Record: PersistentModel>(
        _ values: [Value],
        replacing existing: [Record],
        valueID: (Value) -> UUID,
        recordID: (Record) -> UUID,
        make: (Value) -> Record,
        update: (Record, Value, Int) -> Void
    ) -> [Record] {
        var remaining = Dictionary(existing.map { (recordID($0), $0) }, uniquingKeysWith: { first, _ in first })
        let records = values.enumerated().map { order, value in
            let record = remaining.removeValue(forKey: valueID(value)) ?? {
                let record = make(value)
                modelContext.insert(record)
                return record
            }()
            update(record, value, order)
            return record
        }
        for removed in remaining.values {
            modelContext.delete(removed)
        }
        return records
    }
}
