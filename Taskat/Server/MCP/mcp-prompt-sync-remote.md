# リモートとの同期

Taskat の同期の Issue に、リモート（GitHub Issues、Jira）の今の状態を記録する。
記録したあと、完了かどうかが Taskat とリモートで食い違っている Issue（要確認）を利用者に知らせる。未着手と進行中の違いは食い違いとしない。

## 守ること

- リモートを変えない。Issue の作成、編集、ステータスの変更、コメントをしない。リモートは、チームの運用ルールに沿って利用者が直す。
- Taskat の Issue の値（タイトル、説明、ステータス、チェックリストなど）を変えない。Taskat に書いてよいのは、`update_remote` と `import_issue` だけ。
- 食い違いは直さず、知らせるだけにする。
- リモートは、使える道具（GitHub は `gh`、Jira は Jira の MCP サーバーや CLI など）で読む。読む道具がないサービスは飛ばし、そのことを利用者に伝える。

## 手順

1. `list_issues` に `synced: true` を渡して、同期の Issue を読む。各 Issue の `remote` に、どのサービス（`service`）のどの Issue（`external_id`、`url`）と同期するかと、前回の状態が入っている。
2. 同期の Issue ごとに、リモートの Issue の今の状態（ステータスとタイトル）を読み、`update_remote` で記録する。
   - 値の決め方は、下の「値の決め方」に従う。
   - URL は、リモートの Issue の URL が変わったとき（移動されたときなど）だけ `url` に渡す。
   - リモートの Issue が読めない（消えた、権限がない）ときは記録せず、最後に利用者に伝える。Taskat の Issue は消さない。
3. 利用者がリモートの新しい Issue の取り込みを求めたときだけ、`import_issue` で起票する。
   - どの範囲を取り込むか（例：自分が担当の未完了の Issue）と、どのプロジェクトに起票するかを、利用者に聞く。
   - すでに同期の Issue がある（`service` と `external_id` が同じ）リモートの Issue は、起票しない。
   - リモートのタイトルが 50 文字を超えるときは、意味を保って 50 文字以内に縮めたタイトルを `title` に渡す。
   - リモートの説明を、要約せずにそのまま `body` に渡す。
   - 起票する Issue ごとに、どの取り組みに入れるかを、下の「取り組みの決め方」に従って利用者に提案する。承認を得たら、起票したあとに `update_issue` の `initiative` で指定する。
4. 最後に、次のことを利用者に知らせる。
   - 要確認の Issue（`list_issues` に `synced: true` と `needs_review: true` を渡して読む）。課題キー、Taskat のステータス、リモートのステータス、リモートの URL を並べる。
   - 読めなかったリモートの Issue と、その理由。
   - 新しく起票した Issue。

## 取り組みの決め方

取り組みは、Issue がどの成果につながるかを表す Taskat の入れ物である。
リモートで親にあたるまとまり（Jira のエピック、GitHub の親の Issue やマイルストーンなど）を手がかりにして、次の順で提案する。

1. `list_initiatives` で、取り組みを読む。
2. リモートのまとまりに対応しそうな取り組み（名前や説明が同じものを指しているもの）があれば、その取り組みに入れることを提案する。
3. 対応する取り組みがなければ、リモートのまとまりの名前で取り組みを作ることを提案する。承認を得たら `create_initiative` で作る。
4. リモートのまとまりがなく、一時的な作業らしければ、取り組みなしで起票することを提案する。

## 値の決め方

| 項目 | GitHub Issues | Jira |
|---|---|---|
| `service` | `github` | `jira` |
| `external_id` | `owner/repo#番号`（例：`octo/app#45`） | 課題キー（例：`TEAM-102`） |
| `url` | Issue のページの URL | `https://<サイト>/browse/<課題キー>` |
| `remote_status` | `open` か `closed` | ステータスの名前（例：`In Review`） |
| `remote_category` | `open` は `todo`、`closed` は `done` | ステータスのカテゴリが To Do（`new`）なら `todo`、In Progress（`indeterminate`）なら `inProgress`、Done（`done`）なら `done` |
| `remote_title` | Issue のタイトル | 要約（summary） |
| `body`（`import_issue` だけ） | Issue の本文 | 説明（description）。Markdown でなければ Markdown に直す |

GitHub の Issue を読むときは、`gh issue view <番号> --repo <owner/repo> --json state,title,url` を使う。取り込むときは、`--json` に `body` を足す。
