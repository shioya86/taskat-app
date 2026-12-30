//
//  StatusList.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation

/// 1 つのプロジェクトのステータスの一覧。ステータスはプロジェクトごとに持ち、ほかのプロジェクトとは共有しない。
///
/// 一覧全体を見ないと判断できない規則（名前の重複の禁止、最低 1 つ残すこと、並び順）を守る。
/// Issue が残っているステータスの削除で移動先を指定させる規則は、Issue を扱うユースケースが守る。
nonisolated struct StatusList: Equatable, Sendable {
    /// ステータスの一覧。配列の順番が、カンバンの左から右の順番を表す。
    private(set) var statuses: [Status]

    /// - Throws: 配列が空なら `DomainError.emptyStatusList`。
    ///   名前が重複していれば `DomainError.duplicateStatusName`。
    init(_ statuses: [Status]) throws {
        guard !statuses.isEmpty else {
            throw DomainError.emptyStatusList
        }
        for (index, status) in statuses.enumerated() {
            let others = statuses[..<index]
            if others.contains(where: { $0.name.isSameName(as: status.name) }) {
                throw DomainError.duplicateStatusName(status.name)
            }
        }
        self.statuses = statuses
    }

    /// プロジェクトを作ったときに用意する初期値（To Do / In Progress / Done）。
    static func defaults() -> StatusList {
        // 名前はどれも空でなく重複もしないので、エラーは起きない。
        try! StatusList([
            Status(name: "To Do", category: .todo),
            Status(name: "In Progress", category: .inProgress),
            Status(name: "Done", category: .done),
        ])
    }

    /// 一番左のステータス。新しい Issue はここに入る。
    ///
    /// 一覧は常に 1 つ以上のステータスを持つので、`Optional` にならない。
    var first: Status {
        statuses[0]
    }

    /// 指定された id のステータスを返す。見つからなければ `nil`。
    func status(id: UUID) -> Status? {
        statuses.first { $0.id == id }
    }

    /// 指定された名前のステータスを返す。大文字と小文字は区別しない。見つからなければ `nil`。
    func status(named name: String) -> Status? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return statuses.first { $0.name.isSameName(as: trimmed) }
    }

    /// 別のプロジェクトから移す Issue を入れるステータス。
    ///
    /// 同じ名前のものにする。なければ同じカテゴリの一番左、それもなければ一番左にする。
    func counterpart(of status: Status) -> Status {
        self.status(named: status.name) ?? statuses.first { $0.category == status.category } ?? first
    }

    /// ステータスを一番右に追加し、追加したステータスを返す。
    ///
    /// - Throws: 名前が空なら `DomainError.emptyStatusName`。
    ///   同じ名前のステータスがあれば `DomainError.duplicateStatusName`。
    @discardableResult
    mutating func add(name: String, category: StatusCategory) throws -> Status {
        let status = try Status(name: name, category: category)
        try ensureNameIsUnique(status.name, excluding: nil)
        statuses.append(status)
        return status
    }

    /// ステータスの名前を変更する。
    ///
    /// - Throws: ステータスがなければ `DomainError.statusNotFound`。
    ///   名前が空なら `DomainError.emptyStatusName`。
    ///   ほかのステータスと名前が重複すれば `DomainError.duplicateStatusName`。
    mutating func rename(id: UUID, to newName: String) throws {
        let index = try index(of: id)
        var renamed = statuses[index]
        try renamed.rename(to: newName)
        try ensureNameIsUnique(renamed.name, excluding: id)
        statuses[index] = renamed
    }

    /// ステータスのカテゴリを変更する。
    ///
    /// - Throws: ステータスがなければ `DomainError.statusNotFound`。
    mutating func changeCategory(id: UUID, to category: StatusCategory) throws {
        let index = try index(of: id)
        statuses[index].category = category
    }

    /// ステータスを指定された位置へ移動する。位置は 0 始まりで、0 が一番左。
    ///
    /// - Throws: ステータスがなければ `DomainError.statusNotFound`。
    ///   位置が範囲外なら `DomainError.statusIndexOutOfRange`。
    mutating func move(id: UUID, to newIndex: Int) throws {
        let validRange = 0...(statuses.count - 1)
        guard validRange.contains(newIndex) else {
            throw DomainError.statusIndexOutOfRange(index: newIndex, validRange: validRange)
        }
        let index = try index(of: id)
        let status = statuses.remove(at: index)
        statuses.insert(status, at: newIndex)
    }

    /// ステータスを削除する。
    ///
    /// Issue が残っているかは確認しない。呼び出す前に、Issue を移動先へ移しておくこと。
    ///
    /// - Throws: ステータスがなければ `DomainError.statusNotFound`。
    ///   最後の 1 つなら `DomainError.lastStatusCannotBeRemoved`。
    mutating func remove(id: UUID) throws {
        let index = try index(of: id)
        guard statuses.count > 1 else {
            throw DomainError.lastStatusCannotBeRemoved
        }
        statuses.remove(at: index)
    }

    // MARK: - Private

    private func index(of id: UUID) throws -> Int {
        guard let index = statuses.firstIndex(where: { $0.id == id }) else {
            throw DomainError.statusNotFound(id: id)
        }
        return index
    }

    private func ensureNameIsUnique(_ name: String, excluding excludedID: UUID?) throws {
        let isDuplicate = statuses.contains { status in
            status.id != excludedID && status.name.isSameName(as: name)
        }
        if isDuplicate {
            throw DomainError.duplicateStatusName(name)
        }
    }
}

/// プロジェクトごとのステータスの一覧から、Issue のステータスを探す。
nonisolated extension Dictionary where Key == UUID, Value == StatusList {
    /// Issue のステータス。見つからなければ `nil`。
    func status(of issue: Issue) -> Status? {
        self[issue.projectID]?.status(id: issue.statusID)
    }

    /// Issue のステータスのカテゴリ。ステータスが見つからなければ（通常は起きない）未着手として扱う。
    func category(of issue: Issue) -> StatusCategory {
        status(of: issue)?.category ?? .todo
    }
}
