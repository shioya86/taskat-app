//
//  RemoteSource.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 同期の Issue の取り込み元。リモート（Jira、GitHub Issues など）の Issue を指し、最後に同期したときのリモートの状態を持つ。
///
/// Taskat はリモートに接続せず、リモートを変えることもない。リモートの状態は、AI エージェントが読んで REST や MCP で記録する。
/// リモートの状態は、ステータスが Taskat と食い違っていないかを確かめるため（要確認の印）と、画面に見せるために持つ。
nonisolated struct RemoteSource: Equatable, Sendable {
    static let serviceLimit = 50
    static let externalIDLimit = 200
    static let statusLimit = 100
    static let titleLimit = 500

    /// サービスの名前（例：`jira`、`github`）。スクリプトが決める。外部の ID と組み合わせて、リモートの Issue を見分ける。
    let service: String

    /// サービスの中での Issue の ID（例：`PROJ-123`、`owner/repo#45`）。
    let externalID: String

    /// リモートの Issue の URL。
    let url: URL

    /// リモートのステータスの名前（例：`In Review`、`open`）。サービスの値をそのまま持つ。
    let status: String

    /// リモートのステータスのカテゴリ。サービスごとのステータスを、Taskat のカテゴリに当てはめたもの。記録する側（AI エージェント）が決める。
    let category: StatusCategory

    /// リモートのタイトル。Taskat のタイトルより長くてもよい。
    let title: String

    /// 最後に同期した日時。
    let syncedAt: Date

    /// - Throws: サービスの名前、外部の ID、ステータスの名前、タイトルが空か長すぎれば `DomainError`。
    ///   URL の形式が正しくなければ `DomainError.invalidLinkURL`。
    init(
        service: String,
        externalID: String,
        url: String,
        status: String,
        category: StatusCategory,
        title: String,
        syncedAt: Date = .now
    ) throws {
        self.service = try Self.validated(service, field: "service", limit: Self.serviceLimit)
        self.externalID = try Self.validated(externalID, field: "external_id", limit: Self.externalIDLimit)
        self.url = try ExternalLink.validatedURL(url)
        self.status = try Self.validated(status, field: "remote_status", limit: Self.statusLimit)
        self.category = category
        self.title = try Self.validated(title, field: "remote_title", limit: Self.titleLimit)
        self.syncedAt = syncedAt
    }

    /// 同じリモートの Issue を指しているか。サービスの名前（大文字と小文字は区別しない）と外部の ID で比べる。
    func refersToSameIssue(as other: RemoteSource) -> Bool {
        service.isSameName(as: other.service) && externalID == other.externalID
    }

    private static func validated(_ text: String, field: String, limit: Int) throws -> String {
        try text.validatedText(
            limit: limit,
            ifEmpty: .emptyRemoteValue(field: field),
            ifTooLong: { .remoteValueTooLong(field: field, length: $0, limit: $1) }
        )
    }
}

/// 同期の Issue で、Taskat の値とリモートの値が食い違っている項目。
///
/// 今は完了かどうかだけを比べる。比べる項目を足せるよう、項目の集まりとして扱う。
nonisolated enum RemoteMismatch: String, Sendable, CaseIterable {
    /// 完了かどうか（例：Taskat では完了、リモートでは進行中）。未着手と進行中の違いは食い違いとしない。
    case status
}
