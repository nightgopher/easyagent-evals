#!/usr/bin/env bash
# 冒烟：harbor × easyagent adapter × tasks/smoke-echo
# 前置：scripts/build-agent-binary.sh 已生成 bin/easyagent-linux-arm64；docker 已启动
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

source "$SCRIPT_DIR/model_env.sh"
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
