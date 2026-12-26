//
//  APIServerStatus.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Observation

/// AI や外部ツール向けのサーバーの状態。設定の「API」タブに表示する。
///
/// Presentation は Server 層に依存しないため、アプリの起動部分がサーバーの状態をこの型に書き写す。
@Observable
final class APIServerStatus {
    enum State: Equatable {
        case starting
        case running
        case failed(message: String)
    }

    /// サーバーのアドレス（例：`http://127.0.0.1:47600`）。
    let baseURL: String

    var state: State = .starting

    init(baseURL: String) {
        self.baseURL = baseURL
    }
}
