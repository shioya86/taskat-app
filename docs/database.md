# データベースの形

Taskat は、すべてのデータを 1 つの SQLite のファイルに保存する。
この文書は、ほかの道具からデータを読む人のために、表の形をまとめたものである。

## ファイルの場所

`~/Library/Containers/com.shioya86.Taskat/Data/Library/Application Support/Taskat.sqlite`

最近の変更は、隣の `Taskat.sqlite-wal` に入っていることがある。
そのため、`Taskat.sqlite` だけをコピーすると、最近の変更が抜けることがある。

## 控えを取る

次のコマンドで、すべてのデータを 1 つのファイルに写す。Taskat を開いたままでよい。

```sh
cd "$HOME/Library/Containers/com.shioya86.Taskat/Data/Library/Application Support"
sqlite3 -readonly Taskat.sqlite ".backup '$HOME/Desktop/Taskat-backup.sqlite'"
```

控えに戻すときは、**Taskat を終了してから**、次のコマンドを実行する。今のデータは、控えの中身に置き換わる。

```sh
cd "$HOME/Library/Containers/com.shioya86.Taskat/Data/Library/Application Support"
rm -f Taskat.sqlite-wal Taskat.sqlite-shm
cp "$HOME/Desktop/Taskat-backup.sqlite" Taskat.sqlite
```

`-wal` と `-shm` を残したまま置き換えると、前のデータの変更が混ざり、ファイルが壊れることがある。

## 読むだけにする

ほかの道具からは、読み取り専用で開く。

```sh
sqlite3 -readonly "$HOME/Library/Containers/com.shioya86.Taskat/Data/Library/Application Support/Taskat.sqlite" \
  "SELECT project_key || '-' || number AS key, title, due_date FROM issues ORDER BY due_date"
```

直接書き込むと、画面が変更に気付けず、データの規則も確かめられない。
書き込みは [MCP](mcp.md) か [REST](rest.md) で行う。

## 値の書き方

| 種類 | 書き方 | 例 |
|---|---|---|
| id | UUID（大文字） | `5F0C2B1E-7C1B-4E0B-9B52-0E3C6B0C9A11` |
| 日時（`_at` で終わる列） | UTC の ISO 8601。ミリ秒まで | `2026-12-30T05:54:26.377Z` |
| 日付（`_date` で終わる列） | 時刻のない日付 | `2026-12-31` |
| はい・いいえ（`is_` で始まる列） | `1` か `0` | `1` |
| 並び順（`sort_order`、`position`） | 小さいほうが先 | `0` |

値がないときは `NULL` にする。

## 表

| 表 | 中身 | 主な列 |
|---|---|---|
| `projects` | プロジェクト | `key`、`name`、`body`、`color`、`icon`、`sort_order`、`last_issue_number`（最後に振った番号）、`archived_at` |
| `project_links` | プロジェクトのリンク | `project_id`、`url`、`title`、`sort_order` |
| `issues` | Issue | `project_id`、`project_key` と `number`（合わせて課題キー）、`title`、`body`、`status_id`、`initiative_id`、`priority`、`is_flagged`（すぐやる）、`start_date`、`due_date`、`resolution`、`completed_at`、`position`、`created_by` |
| `issue_labels` | Issue に付いたラベル | `issue_id`、`label_id` |
| `issue_links` | Issue のリンク | `issue_id`、`url`、`title`、`sort_order` |
| `checklist_items` | チェックリストの項目 | `issue_id`、`text`、`state`、`note`、`prerequisite`、`due_date`、`sort_order` |
| `issue_remotes` | 同期の Issue の取り込み元と、最後に同期したときの状態 | `issue_id`、`service`、`external_id`、`url`、`status`、`category`、`title`、`synced_at` |
| `comments` | コメント | `issue_id`、`body`、`created_at`、`created_by` |
| `statuses` | ステータス | `name`、`category`、`sort_order` |
| `labels` | ラベル | `name`、`body`、`color`、`project_id`（`NULL` ならすべてのプロジェクトで使う） |
| `initiatives` | 取り組み | `name`、`body`、`target_date`、`archived_at` |

表の形の版は `PRAGMA user_version` で読める。今の版は 3 である。
Taskat の新しい版で、表の形が変わることがある。
