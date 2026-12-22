<!-- generated-from: .agent/rules/testing.md -->

# 测试规范

- `npm run test`（`tsx --test tests/**/*.test.ts`）
- `npm run build` 编译到 `dist/`
- 测试应离线；不要在测试里做真实 X 同步或读用户 Chrome 会话，除非用户明确要求。

