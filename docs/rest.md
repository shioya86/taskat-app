# REST の使い方

Taskat は、起動している間、この Mac の中で REST の API を提供する。
REST の API は、MCP のツールと同じ操作を持つ。
AI エージェントからは、MCP でつなぐことを基本とする（[MCP の使い方](mcp.md)）。
REST は、スクリプトやほかのプログラムから Taskat を操作するときに使う。

## アドレスと定義

| 用途 | アドレス |
|---|---|
| API の入口（使える API の一覧） | `http://127.0.0.1:47600/api` |
| 動作の確認 | `http://127.0.0.1:47600/api/health` |
| OpenAPI の定義 | `http://127.0.0.1:47600/api/openapi.yaml` |

要求と応答の形は、すべて OpenAPI の定義（[`Taskat/Server/openapi.yaml`](../Taskat/Server/openapi.yaml)）にある。
AI エージェントに REST を使わせるときは、先にこの定義を読ませる。

## つながる範囲

- Taskat を起動している間だけ使える。
- この Mac の中から `127.0.0.1:47600` につなぐ。`Host` ヘッダーは `127.0.0.1:47600` か `localhost:47600` にする。
- 認証はない。
- `Origin` ヘッダーの付いた要求（ブラウザで開いた Web ページからの要求）は、403 で断る。ただし、OpenAPI の定義だけは、Swagger UI などから読める。

## 書き方の決まり

- JSON の項目名はスネークケース（例：`due_date`）にする。
- 日時はミリ秒までの ISO 8601（例：`2026-12-27T10:00:00.123Z`）、開始日と期限は日付だけ（例：`2026-12-30`）で書く。
- プロジェクトはキー、Issue は課題キー、ステータスとラベルと取り組みは名前か id で指定する。名前とキーの大文字と小文字は区別しない。
- 本文を送る要求（POST、PUT、PATCH）には、本文が空でも `Content-Type: application/json` を付ける。付けなければ 415 を返す。
- PATCH では、送った項目だけを変える。開始日、期限、優先度、取り組みは、`null` を送ると外れる。
- 成功したら、変更後のデータを返す。作成は 201、削除は 204（本文なし）を返す。
- 一覧は `{"items": [...]}` の形で返す。

## エラー

エラーは、次の形で返す。

```json
{
  "error": {
    "code": "issue_title_too_long",
    "message": "タイトルが長すぎます（51 / 50 文字）。要点だけの短い文にしてください。"
  }
}
```

`message` には、何が問題でどう直せばよいかを日本語で書く。
規則に違反したときは、`message` に従って入力を直してから送り直す。

| 状態 | 場合 |
|---|---|
| 400 | 本文を JSON として読めない、項目の型が正しくない（`invalid_request`） |
| 403 | `Host` ヘッダーが正しくない（`forbidden_host`）、`Origin` ヘッダーが付いている（`forbidden_origin`） |
| 404 | 対象が見つからない、その API がない |
| 405 | その API で使えないメソッド |
| 409 | 名前やキーの重複、今の状態とのぶつかり（最後のステータスの削除、アーカイブしたプロジェクトへの追加、ほかの操作による変更など） |
| 415 | `Content-Type: application/json` が付いていない |
| 422 | 入力が規則に違反している（文字数の上限、形式など） |

## ほかの操作との食い違いを防ぐ

AI エージェントと利用者が同じ Issue を同時に変えると、片方の変更をもう片方が上書きするおそれがある。
これを防ぐため、Issue を変える要求には、読み込んだときの `updated_at` を `expected_updated_at` として付けられる。

- 付けると、その後に Issue が変更されていた場合は、何も変えずに 409（`issue_modified`）を返す。そのときは Issue を読み込み直し、内容を確かめてから送り直す。
- 省くと確かめない。
- DELETE では、クエリで渡す。

`updated_at` は、タイトル、説明、ステータスなどの内容を変えたときに変わる。
列の中での並べ替えと、コメントの追加では変わらない。

## 例

Issue を作る。

```sh
curl -X POST http://127.0.0.1:47600/api/issues \
  -H 'Content-Type: application/json' \
  -d '{"project": "WORK", "title": "見積書を送る", "due_date": "2026-12-30"}'
```

`status` にステータスの名前か id を渡すと、その列に作る。省くと一番左の列に作る。

未完了の Issue を読む（カテゴリが `todo` と `inProgress` のもの）。

```sh
curl 'http://127.0.0.1:47600/api/issues?category=todo&category=inProgress'
```

Issue を進行中のステータスへ移す。

```sh
curl -X POST http://127.0.0.1:47600/api/issues/WORK-12/move \
  -H 'Content-Type: application/json' \
  -d '{"status": "In Progress"}'
```

読み込んだときの更新日時を付けて、期限を外す。

```sh
curl -X PATCH http://127.0.0.1:47600/api/issues/WORK-12 \
  -H 'Content-Type: application/json' \
  -d '{"due_date": null, "expected_updated_at": "2026-12-27T12:00:00.000Z"}'
```

すべてのデータを書き出す。

```sh
curl http://127.0.0.1:47600/api/export > taskat-backup.json
```
