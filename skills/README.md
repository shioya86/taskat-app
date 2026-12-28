# skills

Taskat を AI エージェントから使うためのスキルである。
スキルは、`SKILL.md` を入れたフォルダからなる。
使うときは、フォルダごと AI エージェントのスキルの置き場所に写す。

| スキル | 内容 |
|---|---|
| `taskat-work` | Taskat でタスクを管理しながら作業する。頼まれた仕事を Issue として記録し、Issue ごとに計画、合意、実装、レビューの順で進め、進み具合と今の位置を示す。1 つの成果は 1 つの Issue にし、必要な作業はチェックリストに分ける。Issue を登録するときに、どの取り組みに入れるかを提案する。利用者が別の開発の進め方を使っているときは、その進め方を優先する |

## 置き場所

| AI エージェント | 利用者ごと | リポジトリごと |
|---|---|---|
| Claude Code | `~/.claude/skills/` | `.claude/skills/` |
| Codex | `~/.codex/skills/` | `.agents/skills/` |

## Taskat の MCP サーバーへのつなぎ方

スキルは、Taskat の MCP サーバー（`http://127.0.0.1:47600/mcp`）の道具を使う。
Taskat を起動したうえで、AI エージェントに MCP サーバーを登録する。

Claude Code では、次のコマンドで登録する。

```sh
claude mcp add --transport http taskat http://127.0.0.1:47600/mcp
```

Codex では、`~/.codex/config.toml` に次の設定を書く。

```toml
[mcp_servers.taskat]
url = "http://127.0.0.1:47600/mcp"
```
