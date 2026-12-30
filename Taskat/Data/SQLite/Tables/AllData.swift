//
//  AllData.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

// データ全体の読み込みと置き換え。書き出し、読み込み、前の版からの移行で使う。

nonisolated extension SQLiteConnection {
    /// 保存しているデータをすべて読む。
    func allData() throws -> BackupData {
        try BackupData(
            projects: projects(),
            lastIssueNumbers: lastIssueNumbers(),
            statusList: statusList() ?? .defaults(),
            labels: labels(),
            initiatives: initiatives(),
            issues: issues(),
            comments: comments()
        )
    }

    /// 保存しているデータを、すべて `data` で置き換える。
    func replaceAll(with data: BackupData) throws {
        // Issue やプロジェクトの中に入る値は、持ち主と一緒に消える。
        for table in ["comments", "issues", "projects", "labels", "initiatives"] {
            try execute("DELETE FROM \(table)")
        }
        try saveStatusList(data.statusList)
        try data.labels.forEach(saveLabel)
        try data.initiatives.forEach(saveInitiative)
        for project in data.projects {
            try saveProject(project)
            try execute(
                "UPDATE projects SET last_issue_number = ? WHERE id = ?",
                [.integer(data.lastIssueNumbers[project.id] ?? 0), .id(project.id)]
            )
        }
        try data.issues.forEach(saveIssue)
        try data.comments.forEach(saveComment)
    }
}
