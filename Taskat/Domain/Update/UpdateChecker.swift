//
//  UpdateChecker.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 公開されている版。
nonisolated struct AppRelease: Sendable {
    let version: AppVersion

    /// 版を入手できるページ。
    let pageURL: URL
}

/// 公開されている最新の版を読む。GitHub の Release などから読む実装を、Data 層に置く。
nonisolated protocol AppReleaseSource: Sendable {
    /// - Returns: 公開されている版がまだなければ `nil`。
    /// - Throws: 読めなかったとき。
    func latestRelease() async throws -> AppRelease?
}

/// アップデートを確かめた結果。
nonisolated enum UpdateCheckResult: Sendable {
    /// 今の版が最新。
    case upToDate(current: AppVersion)

    /// 新しい版がある。
    case available(AppRelease, current: AppVersion)

    /// 公開されている版がまだない。
    case noRelease
}

/// アップデートを確かめる。新しい版を知らせるだけで、入手と入れ替えは利用者が行う。
///
/// アプリそのものの機能で、データを読み書きしないため、REST と MCP には出さない。
nonisolated struct UpdateChecker: Sendable {
    let source: any AppReleaseSource
    let currentVersion: AppVersion

    func check() async throws -> UpdateCheckResult {
        guard let latest = try await source.latestRelease() else {
            return .noRelease
        }
        if currentVersion < latest.version {
            return .available(latest, current: currentVersion)
        }
        return .upToDate(current: currentVersion)
    }
}
