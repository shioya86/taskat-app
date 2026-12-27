//
//  Optional+AsyncMap.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

nonisolated extension Optional {
    /// 値があれば、非同期の変換を施す。`map` の非同期版。
    func asyncMap<T>(_ transform: (Wrapped) async throws -> T) async rethrows -> T? {
        guard let self else {
            return nil
        }
        return try await transform(self)
    }
}
