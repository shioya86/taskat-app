//
//  GitHubReleaseSource.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// GitHub の Release から、公開されている最新の版を読む。
///
/// GitHub の API の `releases/latest` を使う。下書きと試験版（prerelease）は、API が最新の版から外す。
/// 版番号は、Release のタグ（例：`v1.2.3`）から読む。
nonisolated struct GitHubReleaseSource: AppReleaseSource {
    /// リポジトリ（`owner/repo`）。
    let repository: String

    func latestRelease() async throws -> AppRelease? {
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else {
            throw GitHubReleaseError.invalidResponse
        }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        // GitHub の API は User-Agent を求める。アプリの名前だけを送る。
        request.setValue("Taskat", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw GitHubReleaseError.invalidResponse
        }
        // Release が 1 つもないときは 404 が返る。
        if http.statusCode == 404 {
            return nil
        }
        guard http.statusCode == 200 else {
            throw GitHubReleaseError.unexpectedStatus(http.statusCode)
        }
        let release = try JSONDecoder().decode(ReleaseDTO.self, from: data)
        guard let version = AppVersion(release.tagName), let pageURL = URL(string: release.htmlURL) else {
            throw GitHubReleaseError.invalidResponse
        }
        return AppRelease(version: version, pageURL: pageURL)
    }

    private struct ReleaseDTO: Decodable {
        let tagName: String
        let htmlURL: String

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
        }
    }
}

/// GitHub の Release を読めなかったときのエラー。
nonisolated enum GitHubReleaseError: Error {
    case unexpectedStatus(Int)
    case invalidResponse
}
