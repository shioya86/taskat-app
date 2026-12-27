//
//  APIRouter+Export.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

// データの書き出しの API。画面の「書き出す…」と同じ形式の JSON を返す。
extension APIRouter {
    func exportData() async throws -> HTTPResponse {
        let data = try await useCases.backup.export()
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let body = try BackupFile(data, appVersion: appVersion).encoded()
        return HTTPResponse(status: 200, headers: ["Content-Type": "application/json; charset=utf-8"], body: body)
    }
}
