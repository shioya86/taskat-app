//
//  APIRouter.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 要求のメソッドとパスから、呼ぶユースケースを決める。
nonisolated struct APIRouter: Sendable {
    let useCases: UseCases
    let onDataChange: @Sendable () -> Void

    func route(_ request: HTTPRequest) async -> HTTPResponse {
        switch (request.method, request.path) {
        case ("GET", "/api/health"):
            return .json(200, ["status": "ok"])
        default:
            return .error(404, code: "not_found", message: "\(request.method) \(request.path) という API はありません。")
        }
    }
}
