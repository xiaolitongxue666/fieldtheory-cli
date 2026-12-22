<!-- generated-from: .agent/rules/architecture.md -->

# 架构规则

- Field Theory CLI：把 X/Twitter 书签同步到本地并检索。数据目录 `~/.ft-bookmarks/`。
- 单 CLI，Commander.js。关键文件：`src/cli.ts`、`src/paths.ts`、`src/graphql-bookmarks.ts`、`src/bookmarks-db.ts`、`src/chrome-cookies.ts`、`src/db.ts`。
- 数据流：Chrome cookies → GraphQL → JSONL 缓存 → SQLite FTS5 → 分类 → 搜索/列表/可视化。
- 上游说明真源是根 `CLAUDE.md`。scaffold 生成的根 `AGENTS.md` 只作 `.agent/` 短入口。
- 决策只写 `.agent/memory/decisions.md`。

