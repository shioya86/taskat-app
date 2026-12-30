//
//  SQLiteSchema.swift
//  Taskat
//
//  Created by shioya86 on 2026/12/30.
//

import Foundation

/// 表の形と、その変更の手順。
///
/// 形を変えるときは、`migrations` の末尾に、変える分だけの SQL を足す。公開した版の SQL は書き換えない。
/// どこまで実行したかは、ファイルの中の版の番号（`PRAGMA user_version`）で覚える。
/// 表の形を変えたら、利用者向けの文書（`docs/database.md`）も直す。
nonisolated enum SQLiteSchema {
    /// 版 1 から順に並べる。配列の n 番目（0 始まり）が、版 n から版 n + 1 への手順になる。
    private static let migrations = [version1, version2, version3, version4, version5]

    /// まだ実行していない手順を順に実行し、使える状態にする。
    ///
    /// - Throws: 新しい版の Taskat が作ったファイルのときは `NewerDatabaseError`。
    static func prepare(_ connection: SQLiteConnection) throws {
        let version = try connection.query("PRAGMA user_version") { try $0.integer("user_version") }.first ?? 0
        guard version <= migrations.count else {
            throw NewerDatabaseError()
        }
        for (offset, sql) in migrations.enumerated().dropFirst(version) {
            try connection.transaction {
                try connection.executeScript(sql)
                try connection.executeScript("PRAGMA user_version = \(offset + 1)")
            }
        }
        // 表を作り直す手順の途中で、結び付いた行が消えないよう、手順が終わってから有効にする。
        try connection.executeScript("PRAGMA foreign_keys = ON")
    }

    // Issue とプロジェクト、ステータス、コメントと Issue は、id で指すだけにする。まとめて消す規則は、ユースケースが守る。
    // Issue とプロジェクトの中に入る値（リンク、チェックリストの項目など）は、持ち主を消すと一緒に消える。
    private static let version1 = """
    CREATE TABLE projects (
        id TEXT PRIMARY KEY NOT NULL,
        key TEXT NOT NULL,
        name TEXT NOT NULL,
        body TEXT NOT NULL,
        color TEXT NOT NULL,
        icon TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        last_issue_number INTEGER NOT NULL DEFAULT 0,
        archived_at TEXT,
        created_at TEXT NOT NULL
    );
    CREATE TABLE project_links (
        project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
        sort_order INTEGER NOT NULL,
        id TEXT NOT NULL,
        url TEXT NOT NULL,
        title TEXT,
        PRIMARY KEY (project_id, sort_order)
    );
    CREATE TABLE statuses (
        id TEXT PRIMARY KEY NOT NULL,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        sort_order INTEGER NOT NULL
    );
    CREATE TABLE labels (
        id TEXT PRIMARY KEY NOT NULL,
        name TEXT NOT NULL,
        color TEXT NOT NULL
    );
    CREATE TABLE initiatives (
        id TEXT PRIMARY KEY NOT NULL,
        name TEXT NOT NULL,
        body TEXT NOT NULL,
        target_date TEXT,
        archived_at TEXT,
        created_at TEXT NOT NULL
    );
    CREATE TABLE issues (
        id TEXT PRIMARY KEY NOT NULL,
        project_id TEXT NOT NULL,
        project_key TEXT NOT NULL,
        number INTEGER NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        status_id TEXT NOT NULL,
        initiative_id TEXT REFERENCES initiatives(id) ON DELETE SET NULL,
        priority TEXT,
        is_flagged INTEGER NOT NULL,
        start_date TEXT,
        due_date TEXT,
        resolution TEXT,
        completed_at TEXT,
        position INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        created_by TEXT,
        updated_at TEXT NOT NULL
    );
    CREATE INDEX issues_project_id ON issues(project_id);
    CREATE INDEX issues_initiative_id ON issues(initiative_id);
    CREATE TABLE issue_labels (
        issue_id TEXT NOT NULL REFERENCES issues(id) ON DELETE CASCADE,
        label_id TEXT NOT NULL REFERENCES labels(id) ON DELETE CASCADE,
        PRIMARY KEY (issue_id, label_id)
    );
    CREATE INDEX issue_labels_label_id ON issue_labels(label_id);
    CREATE TABLE issue_links (
        issue_id TEXT NOT NULL REFERENCES issues(id) ON DELETE CASCADE,
        sort_order INTEGER NOT NULL,
        id TEXT NOT NULL,
        url TEXT NOT NULL,
        title TEXT,
        PRIMARY KEY (issue_id, sort_order)
    );
    CREATE TABLE checklist_items (
        issue_id TEXT NOT NULL REFERENCES issues(id) ON DELETE CASCADE,
        sort_order INTEGER NOT NULL,
        id TEXT NOT NULL,
        text TEXT NOT NULL,
        state TEXT NOT NULL,
        note TEXT NOT NULL,
        prerequisite TEXT NOT NULL,
        PRIMARY KEY (issue_id, sort_order)
    );
    CREATE TABLE issue_remotes (
        issue_id TEXT PRIMARY KEY NOT NULL REFERENCES issues(id) ON DELETE CASCADE,
        service TEXT NOT NULL,
        external_id TEXT NOT NULL,
        url TEXT NOT NULL,
        status TEXT NOT NULL,
        category TEXT NOT NULL,
        title TEXT NOT NULL,
        synced_at TEXT NOT NULL
    );
    CREATE TABLE comments (
        id TEXT PRIMARY KEY NOT NULL,
        issue_id TEXT NOT NULL,
        body TEXT NOT NULL,
        created_at TEXT NOT NULL,
        created_by TEXT
    );
    CREATE INDEX comments_issue_id ON comments(issue_id);
    """

    // チェックリストの項目に期限を足す。
    private static let version2 = """
    ALTER TABLE checklist_items ADD COLUMN due_date TEXT;
    """

    // ラベルに説明を足し、プロジェクトの持ち物にする。project_id の NULL は、すべてのプロジェクトで使う共通のラベル。
    // 今あるラベルのうち、1 つのプロジェクトの Issue にだけ付いているものは、そのプロジェクトのラベルにする。ほかは共通にする。
    private static let version3 = """
    ALTER TABLE labels ADD COLUMN body TEXT NOT NULL DEFAULT '';
    ALTER TABLE labels ADD COLUMN project_id TEXT REFERENCES projects(id) ON DELETE CASCADE;
    UPDATE labels SET project_id = (
        SELECT MIN(issues.project_id)
        FROM issue_labels
        JOIN issues ON issues.id = issue_labels.issue_id
        JOIN projects ON projects.id = issues.project_id
        WHERE issue_labels.label_id = labels.id
        HAVING COUNT(DISTINCT issues.project_id) = 1
    );
    """

    // 取り組みをなくす。属していた Issue は、結び付きだけを外して残す。
    private static let version4 = """
    DROP INDEX issues_initiative_id;
    ALTER TABLE issues DROP COLUMN initiative_id;
    DROP TABLE initiatives;
    """

    // ステータスをプロジェクトの持ち物にする。今の一覧をプロジェクトごとに写し、Issue を自分のプロジェクトのものに付け替える。
    // そのプロジェクトで使っていないステータスは、同じカテゴリのものがほかに残るときだけ外す。
    // 同じカテゴリのどれも使っていなければ、初期値の名前のもの、それがなければ一番右のものを残す。
    private static let version5 = """
    CREATE TABLE project_statuses (
        id TEXT PRIMARY KEY NOT NULL,
        project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        old_id TEXT NOT NULL
    );
    INSERT INTO project_statuses (id, project_id, name, category, sort_order, old_id)
    SELECT
        hex(randomblob(4)) || '-' || hex(randomblob(2)) || '-4' || substr(hex(randomblob(2)), 2) || '-'
            || substr('89AB', 1 + (random() & 3), 1) || substr(hex(randomblob(2)), 2) || '-' || hex(randomblob(6)),
        projects.id,
        statuses.name,
        statuses.category,
        ROW_NUMBER() OVER (PARTITION BY projects.id ORDER BY statuses.sort_order) - 1,
        statuses.id
    FROM projects CROSS JOIN statuses
    WHERE EXISTS (
        SELECT 1 FROM issues WHERE issues.project_id = projects.id AND issues.status_id = statuses.id
    ) OR (
        NOT EXISTS (
            SELECT 1 FROM issues JOIN statuses AS used ON used.id = issues.status_id
            WHERE issues.project_id = projects.id AND used.category = statuses.category
        ) AND statuses.id = (
            SELECT kept.id FROM statuses AS kept WHERE kept.category = statuses.category
            ORDER BY kept.name IN ('To Do', 'In Progress', 'Done') DESC, kept.sort_order DESC LIMIT 1
        )
    );
    UPDATE issues SET status_id = COALESCE((
        SELECT project_statuses.id FROM project_statuses
        WHERE project_statuses.project_id = issues.project_id AND project_statuses.old_id = issues.status_id
    ), status_id);
    DROP TABLE statuses;
    ALTER TABLE project_statuses DROP COLUMN old_id;
    ALTER TABLE project_statuses RENAME TO statuses;
    CREATE INDEX statuses_project_id ON statuses(project_id);
    """
}

/// 今のアプリより新しい版の Taskat が作ったファイルを開こうとした。
nonisolated struct NewerDatabaseError: LocalizedError {
    var errorDescription: String? {
        "このデータは、新しい版の Taskat で保存されています。Taskat を最新の版にしてください。"
    }
}
