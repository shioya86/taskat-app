//
//  BackupFile+Restore.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// 書き出しのファイルを読み、Domain の型に戻す。
nonisolated extension BackupFile {
    /// JSON を読む。
    ///
    /// - Throws: JSON として読めない、Taskat の書き出しのファイルでないときは `DomainError.invalidBackupFile`。
    ///   今のアプリより新しい形式の版のときは `DomainError.unsupportedBackupFormatVersion`。
    static func decoded(from data: Data) throws -> BackupFile {
        // 形式の版を先に読む。版によって、ファイルの形が違うため。
        struct Header: Decodable {
            let format: String?
            let formatVersion: Int?
        }
        let decoder = Self.decoder()
        guard let header = try? decoder.decode(Header.self, from: data) else {
            throw DomainError.invalidBackupFile(reason: "JSON の形式になっていません。")
        }
        guard header.format == formatName, let version = header.formatVersion else {
            throw DomainError.invalidBackupFile(reason: "Taskat の「書き出す…」で保存したファイルを選んでください。")
        }
        guard version <= currentFormatVersion else {
            throw DomainError.unsupportedBackupFormatVersion(version: version, supported: currentFormatVersion)
        }
        // 形を変えたときは、ここで古い版のファイルを今の形に直してから読む。今は版 1 だけ。
        do {
            return try decoder.decode(BackupFile.self, from: data)
        } catch {
            throw DomainError.invalidBackupFile(reason: "ファイルの中身が壊れているか、足りない項目があります。")
        }
    }

    private static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            let withFraction = ISO8601DateFormatter()
            withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = withFraction.date(from: text) ?? ISO8601DateFormatter().date(from: text) {
                return date
            }
            throw DomainError.invalidBackupFile(reason: "日時（\(text)）が読めません。")
        }
        return decoder
    }

    /// Domain の型に戻す。値は Domain の規則で確かめ、参照先がファイルの中にあるかも確かめる。
    ///
    /// - Throws: 値が規則に合わない、参照先がない、id やキーが重なっているときは `DomainError`。
    func backupData() throws -> BackupData {
        let statusList = try StatusList(statuses.map { try Status(id: $0.id, name: $0.name, category: Self.value($0.category, "ステータスのカテゴリ")) })
        let labels = try self.labels.map { try IssueLabel(id: $0.id, name: $0.name, color: Self.value($0.color, "ラベルの色")) }
        let initiatives = try self.initiatives.map {
            try Initiative(id: $0.id, name: $0.name, body: $0.body, targetDate: $0.targetDate, archivedAt: $0.archivedAt, createdAt: $0.createdAt)
        }
        let projects = try self.projects.map { dto in
            try Project(
                id: dto.id,
                key: ProjectKey(dto.key),
                name: dto.name,
                body: dto.body,
                links: dto.links.map(Self.link),
                color: Self.value(dto.color, "プロジェクトの色"),
                icon: Self.value(dto.icon, "プロジェクトのアイコン"),
                archivedAt: dto.archivedAt,
                createdAt: dto.createdAt
            )
        }

        try Self.checkUnique(statusList.statuses.map(\.id), "ステータスの id")
        try Self.checkUnique(labels.map(\.id), "ラベルの id")
        try Self.checkUnique(initiatives.map(\.id), "取り組みの id")
        try Self.checkUnique(projects.map(\.id), "プロジェクトの id")
        try Self.checkUnique(projects.map(\.key.rawValue), "プロジェクトのキー")

        let projectsByID = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0) })
        let statusIDs = Set(statusList.statuses.map(\.id))
        let labelIDs = Set(labels.map(\.id))
        let initiativeIDs = Set(initiatives.map(\.id))

        let issues = try self.issues.map { dto in
            guard let project = projectsByID[dto.projectId] else {
                throw Self.missing("Issue（id \(dto.id)）のプロジェクト")
            }
            guard statusIDs.contains(dto.statusId) else {
                throw Self.missing("Issue（\(project.key.rawValue)-\(dto.number)）のステータス")
            }
            guard Set(dto.labelIds).isSubset(of: labelIDs) else {
                throw Self.missing("Issue（\(project.key.rawValue)-\(dto.number)）のラベル")
            }
            if let initiativeID = dto.initiativeId, !initiativeIDs.contains(initiativeID) {
                throw Self.missing("Issue（\(project.key.rawValue)-\(dto.number)）の取り組み")
            }
            return try Issue(
                id: dto.id,
                projectID: dto.projectId,
                key: IssueKey(projectKey: project.key, number: dto.number),
                title: dto.title,
                body: dto.body,
                statusID: dto.statusId,
                startDate: dto.startDate,
                dueDate: dto.dueDate,
                priority: try dto.priority.map { try Self.value($0, "Issue の優先度") },
                isFlagged: dto.isFlagged,
                resolution: try dto.resolution.map { try Self.value($0, "Issue の完了理由") },
                completedAt: dto.completedAt,
                remote: try dto.remote.map(Self.remote),
                position: dto.position,
                labelIDs: Set(dto.labelIds),
                initiativeID: dto.initiativeId,
                links: try dto.links.map(Self.link),
                checklist: try dto.checklist.map {
                    try ChecklistItem(id: $0.id, text: $0.text, state: Self.value($0.state, "チェックリストの項目の状態"), note: $0.note, prerequisite: $0.prerequisite)
                },
                createdAt: dto.createdAt,
                createdBy: try dto.createdBy.map { try Self.value($0, "Issue を作った入口") },
                updatedAt: dto.updatedAt
            )
        }
        try Self.checkUnique(issues.map(\.id), "Issue の id")
        try Self.checkUnique(issues.map(\.key.description), "課題キー")

        // 課題の番号の続きは、ファイルの値と、ファイルにある Issue の番号の最大値の、大きいほうにする。
        // 続きが番号より小さいと、次に作る Issue の課題キーが重なるため。
        var lastIssueNumbers: [Project.ID: Int] = [:]
        for dto in self.projects {
            let maxNumber = issues.filter { $0.projectID == dto.id }.map(\.key.number).max() ?? 0
            lastIssueNumbers[dto.id] = max(dto.lastIssueNumber, maxNumber)
        }

        let issueIDs = Set(issues.map(\.id))
        let comments = try self.comments.map { dto in
            guard issueIDs.contains(dto.issueId) else {
                throw Self.missing("コメント（id \(dto.id)）の Issue")
            }
            return try IssueComment(
                id: dto.id,
                issueID: dto.issueId,
                body: dto.body,
                createdAt: dto.createdAt,
                createdBy: try dto.createdBy.map { try Self.value($0, "コメントを書いた入口") }
            )
        }
        try Self.checkUnique(comments.map(\.id), "コメントの id")

        return BackupData(
            projects: projects,
            lastIssueNumbers: lastIssueNumbers,
            statusList: statusList,
            labels: labels,
            initiatives: initiatives,
            issues: issues,
            comments: comments
        )
    }

    private static func link(_ dto: LinkDTO) throws -> ExternalLink {
        try ExternalLink(id: dto.id, url: dto.url, title: dto.title)
    }

    private static func remote(_ dto: RemoteDTO) throws -> RemoteSource {
        try RemoteSource(
            service: dto.service,
            externalID: dto.externalId,
            url: dto.url,
            status: dto.status,
            category: value(dto.category, "取り込み元のカテゴリ"),
            title: dto.title,
            syncedAt: dto.syncedAt
        )
    }

    /// 文字列を、決まった値の型に読む。決まった値でなければエラーにする。
    private static func value<T: RawRepresentable>(_ text: String, _ field: String) throws -> T where T.RawValue == String {
        guard let value = T(rawValue: text) else {
            throw DomainError.invalidBackupFile(reason: "\(field)（\(text)）が、決まった値ではありません。")
        }
        return value
    }

    private static func checkUnique<T: Hashable>(_ values: [T], _ field: String) throws {
        guard Set(values).count == values.count else {
            throw DomainError.invalidBackupFile(reason: "\(field)が重なっています。")
        }
    }

    private static func missing(_ what: String) -> DomainError {
        .invalidBackupFile(reason: "\(what)が、ファイルの中にありません。")
    }
}
