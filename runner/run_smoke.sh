#!/usr/bin/env bash
# 冒烟：harbor × easyagent adapter × tasks/smoke-echo × 本地网关 glm-5.3
# 前置：scripts/build-agent-binary.sh 已生成 bin/easyagent-linux-arm64；docker 已启动
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
GW_ENV="${GW_ENV:-$HOME/.local/share/gateway/.env}"

if [ ! -f "$GW_ENV" ]; then
    echo "error: gateway env not found at $GW_ENV (override with GW_ENV=...)" >&2
    exit 1
fi

export EASYAGENT_EVAL_API_KEY="$(grep '^LITELLM_MASTER_KEY=' "$GW_ENV" | cut -d= -f2- | tr -d '"')"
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
