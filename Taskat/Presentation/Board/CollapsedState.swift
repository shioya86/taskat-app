//
//  CollapsedState.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

/// 畳んだプロジェクトや列の印の集まり。画面の設定として `@AppStorage` に保存するため、「,」でつないだ文字列と行き来する。
struct CollapsedState: RawRepresentable, Equatable {
    private(set) var keys: Set<String>

    init(keys: Set<String> = []) {
        self.keys = keys
    }

    init(rawValue: String) {
        keys = Set(rawValue.split(separator: ",").map(String.init))
    }

    var rawValue: String {
        keys.sorted().joined(separator: ",")
    }

    /// 列の印。同じステータスの列でも、プロジェクトごとに別のものとして覚える。
    static func columnKey(_ group: IssueGroup) -> String {
        "\(group.project.id)/\(group.status.id)"
    }

    func contains(_ key: String) -> Bool {
        keys.contains(key)
    }

    mutating func set(_ key: String, collapsed: Bool) {
        if collapsed {
            keys.insert(key)
        } else {
            keys.remove(key)
        }
    }

    /// 削除したプロジェクトやステータスの印を取り除く。
    mutating func removeMissing(projects: [Project], statuses: [Status]) {
        let ids = Set(projects.map(\.id.uuidString) + statuses.map(\.id.uuidString))
        keys = keys.filter { key in
            key.split(separator: "/").allSatisfy { ids.contains(String($0)) }
        }
    }
}
