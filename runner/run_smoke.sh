#!/usr/bin/env bash
# 冒烟：harbor × easyagent adapter × tasks/smoke-echo × 本地网关 glm-5.3
# 前置：scripts/build-agent-binary.sh 已生成 bin/easyagent-linux-arm64；docker 已启动
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# 凭据解析顺序：已导出的 EASYAGENT_EVAL_API_KEY → 仓库根 .env.local（gitignored，
# 见 .env.local.example；可含 EASYAGENT_EVAL_API_KEY 或指向网关 env 的 GW_ENV 路径）
if [ -z "${EASYAGENT_EVAL_API_KEY:-}" ] && [ -f "$REPO_ROOT/.env.local" ]; then
    set -a; source "$REPO_ROOT/.env.local"; set +a
fi
if [ -z "${EASYAGENT_EVAL_API_KEY:-}" ] && [ -n "${GW_ENV:-}" ] && [ -f "$GW_ENV" ]; then
    export EASYAGENT_EVAL_API_KEY="$(grep '^LITELLM_MASTER_KEY=' "$GW_ENV" | cut -d= -f2- | tr -d '"')"
fi
if [ -z "${EASYAGENT_EVAL_API_KEY:-}" ]; then
    echo "error: no API key — export EASYAGENT_EVAL_API_KEY or create .env.local (see .env.local.example)" >&2
    exit 1
fi
export EASYAGENT_EVAL_BASE_URL="${EASYAGENT_EVAL_BASE_URL:-http://host.docker.internal:4001/v1}"
export EASYAGENT_EVAL_MODEL="${EASYAGENT_EVAL_MODEL:-easycode/glm-5.3-flash}"
export EASYAGENT_EVAL_BIN="${EASYAGENT_EVAL_BIN:-$REPO_ROOT/bin/easyagent-linux-arm64}"

if [ ! -x "$EASYAGENT_EVAL_BIN" ]; then
    echo "error: agent binary missing at $EASYAGENT_EVAL_BIN — run scripts/build-agent-binary.sh first" >&2
    exit 1
fi

STAMP="$(date +%Y%m%d-%H%M%S)"
cd "$REPO_ROOT"
exec uv run harbor run \
    --path tasks/smoke-echo \
    --agent easyagent_adapter.adapter:EasyAgent \
    --model "openai/${EASYAGENT_EVAL_MODEL}" \
    --n-concurrent 1 \
    --jobs-dir "results/smoke-${STAMP}"
