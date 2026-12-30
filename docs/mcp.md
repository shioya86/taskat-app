# MCP の使い方

Taskat は、起動している間、この Mac の中で MCP サーバーとして動く。
AI エージェントは、このサーバーのツールで Taskat のデータを読み書きする。
ツールの結果と画面は同じデータを使うので、AI エージェントの変更はすぐにカンバンに表示される。

## つなぎ方

アドレスは `http://127.0.0.1:47600/mcp` である。

Claude Code では、次のコマンドで登録する。

```sh
claude mcp add --transport http taskat http://127.0.0.1:47600/mcp
```

Codex では、`~/.codex/config.toml` に次の設定を書く。

```toml
[mcp_servers.taskat]
url = "http://127.0.0.1:47600/mcp"
```

ほかの AI エージェントでは、HTTP でつなぐ MCP サーバー（Streamable HTTP）として、同じアドレスを登録する。

## 通信の決まり

- MCP の版は `2025-11-25`、`2025-06-18`、`2025-03-26` に対応する。`initialize` で求められた版に対応していればその版を、そうでなければ `2025-11-25` を返す。
- `POST /mcp` で JSON-RPC 2.0 の要求を 1 件受け、JSON で 1 件返す。SSE のストリーム、セッション（`Mcp-Session-Id`）、複数の要求をまとめた配列は使わない。
- 通知（`id` のない要求）には、本文なしの 202 を返す。
- `GET /mcp` と `DELETE /mcp` には 405 を返す。
- この Mac の中（`127.0.0.1`）からだけつながる。`Origin` ヘッダーの付いた要求（ブラウザで開いた Web ページからの要求）は断る。認証はない。

扱うメソッドは、`initialize`、`notifications/initialized`、`ping`、`tools/list`、`tools/call`、`prompts/list`、`prompts/get` である。
`initialize` の結果の `instructions` には、AI エージェント向けの使い方の説明が入る。

## ツール

ツールは 42 個ある。
各ツールの入力の形は、`tools/list` で得られる。
ツールは REST の API と 1 対 1 で対応する。
決まりの詳細は [REST の使い方](rest.md) と OpenAPI の定義にある。

### プロジェクト

| ツール | 内容 |
|---|---|
| `list_projects` | プロジェクトの一覧を、サイドバーの並び順で返す |
| `get_project` | キーを指定して、プロジェクトを 1 つ返す |
| `create_project` | プロジェクトを作る |
| `update_project` | 渡した項目だけを変える。キーは変えられない |
| `archive_project`、`unarchive_project` | アーカイブする、アーカイブを解除する |
| `reorder_projects` | 渡したキーの順にプロジェクトを並べる |
| `delete_project` | プロジェクトを、所属する Issue、コメント、ラベルごと削除する |

### Issue

| ツール | 内容 |
|---|---|
| `list_issues` | Issue の一覧を返す。プロジェクト、ステータス、カテゴリ、ラベル、取り組み、「すぐやる」の印、同期の Issue かどうか、要確認かどうかで絞り込める |
| `get_issue` | 課題キーを指定して、Issue を 1 つ返す |
| `create_issue` | Issue を作る。`status` で作る列を指定できる（省くと一番左の列）。課題キーは自動で振られる |
| `update_issue` | 渡した項目だけを変える。ステータスは変えない |
| `move_issue` | 別のステータスの列へ移す、または列の中で並べ替える |
| `change_issue_project` | 別のプロジェクトへ移す。課題キーが新しくなり、前の課題キーでは開けなくなる |
| `delete_issue` | Issue を、コメントごと削除する |
| `add_issue_link`、`remove_issue_link` | リンクを加える、外す |

### チェックリスト

| ツール | 内容 |
|---|---|
| `add_checklist_item` | チェックリストの末尾に項目を加える |
| `update_checklist_item` | 項目の文、詳細、先に終わらせること、期限、状態を変える |
| `reorder_checklist` | 渡した id の順に項目を並べる |
| `remove_checklist_item` | 項目を削除する |

### コメント

| ツール | 内容 |
|---|---|
| `list_comments` | Issue のコメントを、古い順に返す |
| `add_comment` | Issue にコメントを付ける |
| `remove_comment` | コメントを削除する |

### ステータスとラベル

| ツール | 内容 |
|---|---|
| `list_statuses` | ステータスの一覧を、カンバンの左から順に返す |
| `create_status`、`update_status`、`delete_status` | ステータスを作る、変える、削除する。Issue が残っているステータスを削除するときは、移動先を指定する |
| `reorder_statuses` | 渡した順に、ステータスを左から並べる |
| `list_labels` | ラベルの一覧を、説明（どんな Issue に付けるか）と一緒に返す |
| `create_label`、`update_label`、`delete_label` | ラベルを作る、変える、削除する。作るときは、使うプロジェクトを `project` で指定する（`null` ならすべてのプロジェクト） |

### 取り組み

| ツール | 内容 |
|---|---|
| `list_initiatives` | 取り組みの一覧を、属する Issue の数と完了した数を付けて返す。アーカイブした取り組みは、`include_archived` を指定したときだけ含める |
| `create_initiative`、`update_initiative`、`delete_initiative` | 取り組みを作る、変える、削除する |
| `archive_initiative`、`unarchive_initiative` | アーカイブする、アーカイブを解除する |

### レポート

| ツール | 内容 |
|---|---|
| `get_report` | 期間内に完了した Issue を、プロジェクトかラベルごと（`group_by`）にまとめて返す |

### 同期の Issue

| ツール | 内容 |
|---|---|
| `import_issue` | リモートの Issue を、同期の Issue として取り込む。同じサービスと識別子の同期の Issue があれば、リモートの状態だけを記録し直す。新しく作るときは、リモートの説明も入れられる |
| `update_remote` | 同期の Issue に、リモートの今の状態を記録する。Taskat の値（タイトル、ステータスなど）は変えない |

## プロンプト

| プロンプト | 内容 |
|---|---|
| `sync_remote` | 同期の Issue に、リモート（GitHub Issues、Jira）の今の状態を記録し、完了したかどうかが食い違っている Issue を知らせる手順。リモートと、Taskat の Issue の値は変えない |

リモートは、AI エージェントが使える道具（GitHub は `gh`、Jira は Jira の MCP サーバーなど）で読む。

## 呼び方の例

Issue を作って進め、終えるまでの流れの例である。

1. `list_projects` と `list_statuses` で、プロジェクトのキーとステータスの名前を確かめる。
2. `create_issue` で Issue を作る。`checklist` に区切りを並べておく。結果の課題キー（例：`WORK-12`）で、以後の操作を行う。
3. 取りかかるときに、`move_issue` で進行中のカテゴリのステータスへ移す。
4. 区切りを終えるごとに、`update_checklist_item` で項目の `state` を `done` にする。途中経過は `add_comment` で残す。
5. 終えたら、`move_issue` で完了のカテゴリのステータスへ移す。やらないことにしたときは、`resolution` に `wont_do` を渡す。

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "tools/call",
  "params": {
    "name": "create_issue",
    "arguments": {
      "project": "WORK",
      "title": "見積書を送る",
      "checklist": ["金額を確かめる", "宛先を確かめる", "送る"]
    }
  }
}
```

## 結果とエラー

ツールが成功すると、結果の JSON を `content` の文と `structuredContent` に入れて返す。
削除のツールは、削除したことを伝える文を返す。

入力が規則に合わないときや、対象が見つからないときは、`isError: true` の結果を返す。
文には、何が問題でどう直せばよいかの説明と、エラーのコードが入る。
AI エージェントは、説明に従って入力を直し、もう一度呼ぶ。

```text
タイトルが長すぎます（64 / 50 文字）。要点だけの短い文にしてください。（エラーコード：issue_title_too_long）
```

要求の形の誤りには、JSON-RPC のエラーを返す。

| コード | 場合 |
|---|---|
| `-32700` | 本文を JSON として読めない |
| `-32600` | 要求の形が正しくない、対応していない MCP の版、複数の要求をまとめた配列 |
| `-32601` | 対応していないメソッド |
| `-32602` | 存在しないツールやプロンプト、引数の形が正しくない |
