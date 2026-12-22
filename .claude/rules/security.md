<!-- generated-from: .agent/rules/security.md -->

# 安全约束

- 仓库不放 API Key、token、私钥、Chrome cookie 或 OAuth 凭据。
- 书签与会话数据在 `~/.ft-bookmarks/` 与本机 Chrome/Keychain，不进仓库。
- `.env` 只留在本机。

