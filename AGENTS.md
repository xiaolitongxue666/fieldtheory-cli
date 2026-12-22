# fieldtheory-cli

Field Theory CLI（命令 `ft`）：本地同步、全文搜索、分类 X/Twitter 书签。本仓是本地 fork。

项目布局真源是 [`.agent/`](.agent/)：规则 `.agent/rules/`，记忆 `.agent/memory/`，技能 `.agent/skills/`。会话开始读本文件、`.agent/rules/`、`.agent/memory/project.md`、`.agent/memory/decisions.md`。上游操作说明仍以根 [`CLAUDE.md`](CLAUDE.md) 为准。根 [`PROJECT_MEMORY.md`](PROJECT_MEMORY.md) 只指向决策记忆。

## 入口

```bash
npm run build
npm run test
```

Cookie、OAuth 与 `~/.ft-bookmarks/` 不进仓库。

## Agent 行为

1. 决策只写 `.agent/memory/decisions.md`。
2. 投影文件不要手改。
