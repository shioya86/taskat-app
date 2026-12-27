//
//  SchemaV4.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/27.
//

import Foundation
import SwiftData

// SwiftData に保存するデータの形（版 4）。
// 版 3 から、コメントに、どこから書いたか（createdBy）を足した。Issue は版 3、ほかの型は版 1 と同じものを使う。

nonisolated enum SchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        [SchemaV1.ProjectRecord.self, SchemaV3.IssueRecord.self, CommentRecord.self, SchemaV1.StatusRecord.self, SchemaV1.LabelRecord.self]
    }

    /// コメント。
    @Model
    final class CommentRecord {
        @Attribute(.unique) var id: UUID
        var issueID: UUID
        var body: String
        var createdAt: Date
        /// どこから書いたか（Creator の rawValue）。版 3 から移したデータは nil になる。
        var createdBy: String?

        init(id: UUID, issueID: UUID, body: String, createdAt: Date, createdBy: String?) {
            self.id = id
            self.issueID = issueID
            self.body = body
            self.createdAt = createdAt
            self.createdBy = createdBy
        }
    }
}
