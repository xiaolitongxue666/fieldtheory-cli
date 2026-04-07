#!/usr/bin/env bash
# safe-sync-macos.sh — 温和同步 X 书签到本地（fieldtheory-cli / ft）
#
# 与本仓库 CLI 的对应关系
# -----------------------
# - 主命令是「ft sync」（「ft bookmarks …」只是别名，没有网传那种独立的 --limit 抓书签语义）。
# - GraphQL 模式约 20 条/页；用 --max-pages、--max-minutes、--delay-ms 控制批量与节奏（见 src/cli.ts、src/graphql-bookmarks.ts）。
# - 全量历史：默认增量 sync 在本地已有「时间线上最新一条」书签后，只会合并头部新书签，不会继续向更旧翻页；
#   若首次拉取被 max-minutes/max-pages 打断，游标不会持久化到下次进程，多次短跑通常无法续啃中间空白。
#   初次全量请尽量单次长会话跑够参数；日常再用 FT_SYNC_PROFILE=daily。
# - 429：工具内已有退避重试；仍频繁时请加大 FT_DELAY_MS、拉长冷却，勿硬刷。
#
# 用法
# ----
#   chmod +x scripts/safe-sync-macos.sh
#   ./scripts/safe-sync-macos.sh
#
# 环境变量
# --------
#   FT_SYNC_PROFILE   initial | daily（默认 initial）
#   FT_DELAY_MS       覆盖本 profile 默认的请求间隔（毫秒）
#   FT_MAX_PAGES      覆盖本 profile 默认的本次最大翻页数
#   FT_MAX_MINUTES    覆盖本 profile 默认的本次最长运行分钟数
#   FT_EXTRA_ARGS     附加参数（按空白切分）；含空格的值请改用本机全局 ft 或手动调用 node bin/ft.mjs
#   FT_DATA_DIR       数据目录（默认 ~/.ft-bookmarks），需与 ft 一致，用于读取 bookmarks-backfill-state.json
#   FT_FNM_VERSION    用 fnm 安装/切换的 Node 主版本号（默认 20，与 engines 一致；无 .node-version 时使用）
#   FT_DISABLE_NODE_ENV_PROXY  设为 1 时：不自动加 NODE_USE_ENV_PROXY（见下）
#
# 代理（Clash / h_proxy 等）
# ------------------------
# curl 会读 HTTP_PROXY，但 Node 自带的 fetch 默认不读，需 Node 22.21+ 且 NODE_USE_ENV_PROXY=1
# 或运行 node --use-env-proxy（见 Node 文档 Enterprise network configuration）。
# 本脚本在检测到 HTTP_PROXY / HTTPS_PROXY / ALL_PROXY（及小写）且你未显式设置 NODE_USE_ENV_PROXY 时，
# 会自动 export NODE_USE_ENV_PROXY=1。
# 若 NODE_USE_ENV_PROXY=0 已导出则将不会覆盖。
#
# 示例
# ----
#   FT_SYNC_PROFILE=daily ./scripts/safe-sync-macos.sh
#   FT_EXTRA_ARGS="--browser brave" ./scripts/safe-sync-macos.sh
#
# 前置条件（脚本会自动检查）
# ------------------------
# - Node.js >= 20（与 package.json engines 一致）；版本不对时会尝试用 fnm 切换（需已安装 fnm）
# - npm（用于安装依赖与编译；避免无 node_modules 时误用全局旧 tsc）
# - python3 可选：用于在同步后解析 stopReason

set -euo pipefail

die() {
  echo "  Error: $*" >&2
  exit 1
}

if [[ "$(uname -s)" != "Darwin" ]]; then
  die "本脚本面向 macOS（Chrome cookie 同步），当前系统不是 Darwin。"
fi

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ft_bin="$repo_root/bin/ft.mjs"
dist_main="$repo_root/dist/cli.js"
pkg_json="$repo_root/package.json"

# 与 package.json \"engines\": { \"node\": \">=20\" } 一致
REQUIRED_NODE_MAJOR=20
FT_FNM_VERSION="${FT_FNM_VERSION:-20}"

node_meets_engine() {
  command -v node >/dev/null 2>&1 || return 1
  node -e "process.exit(+process.version.slice(1).split('.')[0] >= $REQUIRED_NODE_MAJOR ? 0 : 1)"
}

resolve_fnm_bin() {
  if command -v fnm >/dev/null 2>&1; then
    command -v fnm
    return 0
  fi
  if [[ -x /opt/homebrew/bin/fnm ]]; then
    echo /opt/homebrew/bin/fnm
    return 0
  fi
  if [[ -x /usr/local/bin/fnm ]]; then
    echo /usr/local/bin/fnm
    return 0
  fi
  return 1
}

if ! node_meets_engine; then
  if fnm_bin="$(resolve_fnm_bin)"; then
    echo "  当前默认 Node 未满足 >= ${REQUIRED_NODE_MAJOR}（或未找到），尝试通过 fnm 使用 Node ${FT_FNM_VERSION} …"
    eval "$("$fnm_bin" env --shell bash)"
    if ! (cd "$repo_root" && "$fnm_bin" use "$FT_FNM_VERSION" --install-if-missing); then
      "$fnm_bin" install "$FT_FNM_VERSION" || die "fnm install ${FT_FNM_VERSION} 失败。"
      (cd "$repo_root" && "$fnm_bin" use "$FT_FNM_VERSION") || die "fnm use ${FT_FNM_VERSION} 失败。"
    fi
    eval "$("$fnm_bin" env --shell bash)"
  fi
fi

if ! node_meets_engine; then
  node_v="(无)"
  command -v node >/dev/null 2>&1 && node_v="$(node -v)"
  die "需要 Node >= ${REQUIRED_NODE_MAJOR}（当前: ${node_v}）。请安装 https://nodejs.org/，或先安装 fnm（https://github.com/Schniz/fnm）后再运行本脚本；也可设置 FT_FNM_VERSION（默认 ${FT_FNM_VERSION}）。"
fi

command -v npm >/dev/null 2>&1 || die "未找到 npm（请确认当前 Node 安装完整，fnm 环境下可重新开一个终端或再次执行 eval \"\$(fnm env)\")。"

[[ -f "$pkg_json" ]] || die "未找到 $pkg_json（请从 fieldtheory-cli 仓库根目录运行此脚本）。"
[[ -f "$ft_bin" ]] || die "未找到 $ft_bin。"

if [[ ! -d "$repo_root/node_modules" ]] || [[ ! -f "$repo_root/node_modules/.bin/tsc" ]]; then
  echo "  未检测到本地依赖或可用的 node_modules/.bin/tsc，正在执行 npm install …"
  (cd "$repo_root" && npm install)
  [[ -f "$repo_root/node_modules/.bin/tsc" ]] || die "npm install 后仍无本地 tsc，请检查 npm 报错。"
fi

if [[ ! -f "$dist_main" ]]; then
  echo "  dist/cli.js 不存在，正在执行 npm run build …"
  (cd "$repo_root" && npm run build)
fi

[[ -f "$dist_main" ]] || die "编译失败：仍无 $dist_main，请在本机查看 npm run build 报错。"

echo ""
echo "  若使用 Chrome / Chromium / Brave 等读取登录态：请先 Cmd+Q 完全退出浏览器，再运行同步。"
echo ""

if [[ "${FT_DISABLE_NODE_ENV_PROXY:-}" != "1" ]] && [[ -z "${NODE_USE_ENV_PROXY+x}" ]]; then
  if [[ -n "${HTTPS_PROXY:-}${HTTP_PROXY:-}${https_proxy:-}${http_proxy:-}${ALL_PROXY:-}${all_proxy:-}" ]]; then
    export NODE_USE_ENV_PROXY=1
    echo "  检测到代理相关环境变量，已设置 NODE_USE_ENV_PROXY=1（让 Node fetch 走代理）。"
    echo "  需要 Node.js 22.21 及以上；可改用: node --use-env-proxy \"$ft_bin\" sync …"
    echo ""
  fi
fi

profile="${FT_SYNC_PROFILE:-initial}"
case "$profile" in
  initial)
    delay_ms="${FT_DELAY_MS:-2500}"
    max_pages="${FT_MAX_PAGES:-10000}"
    max_minutes="${FT_MAX_MINUTES:-480}"
    ;;
  daily)
    delay_ms="${FT_DELAY_MS:-1200}"
    max_pages="${FT_MAX_PAGES:-80}"
    max_minutes="${FT_MAX_MINUTES:-15}"
    ;;
  *)
    echo "Unknown FT_SYNC_PROFILE=$profile (use initial or daily)" >&2
    exit 1
    ;;
esac

extra_args=()
if [[ -n "${FT_EXTRA_ARGS:-}" ]]; then
  read -ra extra_args <<< "$FT_EXTRA_ARGS"
fi

echo "  Profile: $profile  |  --delay-ms $delay_ms  --max-pages $max_pages  --max-minutes $max_minutes"
echo "  Command: node \"$ft_bin\" sync ..."
echo ""

# macOS 默认 Bash 3.2 + set -u 下，空数组的 "${arr[@]}" 会触发 unbound variable
sync_cmd=(node "$ft_bin" sync --delay-ms "$delay_ms" --max-pages "$max_pages" --max-minutes "$max_minutes")
if [[ ${#extra_args[@]} -gt 0 ]]; then
  sync_cmd+=("${extra_args[@]}")
fi
"${sync_cmd[@]}"

data_dir="${FT_DATA_DIR:-$HOME/.ft-bookmarks}"
state_json="$data_dir/bookmarks-backfill-state.json"

if [[ -f "$state_json" ]] && command -v python3 >/dev/null 2>&1; then
  reason="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1])).get('stopReason',''))" "$state_json" 2>/dev/null || true)"
  if [[ -n "$reason" ]]; then
    echo ""
    echo "  bookmarks-backfill-state stopReason: $reason"
    echo "  (file: $state_json)"
  fi
elif [[ -f "$state_json" ]]; then
  echo ""
  echo "  Tip: install python3 to print stopReason from $state_json"
fi
