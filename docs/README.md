# Taskat の文書

| 文書 | 内容 |
|---|---|
| [アプリの使い方](app.md) | データの種類と規則、画面での操作 |
| [MCP の使い方](mcp.md) | MCP サーバーへのつなぎ方、ツールとプロンプトの一覧、エラーの返り方 |
| [REST の使い方](rest.md) | REST のアドレス、要求と応答の決まり、エラー、例 |
| [データベースの形](database.md) | データのファイルの場所、控えの取り方と戻し方、表の形 |

REST の要求と応答の詳しい形は、OpenAPI の定義（[`Taskat/Server/openapi.yaml`](../Taskat/Server/openapi.yaml)）にある。
Taskat を起動していれば、`http://127.0.0.1:47600/api/openapi.yaml` からも読める。
