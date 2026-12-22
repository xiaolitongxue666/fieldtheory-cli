# Project Memory (Compact)

1) **记忆真源** — 决策与例外只写本文件（≤25 条）。上游说明仍以根 `CLAUDE.md` 为准。
2) **本地 fork** — origin `xiaolitongxue666/fieldtheory-cli`，gitea `xiaolitongxue/fieldtheory-cli`。默认分支 `main`。
3) **数据目录** — 全部本地数据在 `~/.ft-bookmarks/`。
4) **同步路径** — 默认可走 Chrome 会话 GraphQL；另有 OAuth API 路径（`src/bookmarks.ts`、`src/xauth.ts`）。
5) **存储** — SQLite FTS5 经 sql.js-fts5 WASM，无 native SQLite 绑定。
6) **测试** — `npm run test`。涉及 Chrome cookie / 真实同步的路径不要在未授权时跑。
7) **版本** — 当前 `package.json` 为 1.3.0。
