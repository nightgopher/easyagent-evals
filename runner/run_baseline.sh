#!/usr/bin/env bash
# P1 基线：easyagent × glm-5.3-flash × terminal-bench 2.0 子集（24 任务，顺序执行）
# 前置：bin/easyagent-linux-arm64（scripts/build-agent-binary.sh）、
#       基础镜像已预拉（scripts/prepull-images.sh）、docker 已启动
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
GW_ENV="${GW_ENV:-$HOME/.local/share/gateway/.env}"
SUBSET="$REPO_ROOT/datasets/terminal-bench/subset.txt"
DATASET_DIR="$REPO_ROOT/datasets/terminal-bench/full"

if [ ! -f "$GW_ENV" ]; then
    echo "error: gateway env not found at $GW_ENV (override with GW_ENV=...)" >&2
    exit 1
fi
if [ ! -f "$SUBSET" ] || [ ! -d "$DATASET_DIR" ]; then
    echo "error: subset list or dataset dir missing — see datasets/terminal-bench/subset.md" >&2
    exit 1
fi

export EASYAGENT_EVAL_API_KEY="$(grep '^LITELLM_MASTER_KEY=' "$GW_ENV" | cut -d= -f2- | tr -d '"')"
export EASYAGENT_EVAL_BASE_URL="${EASYAGENT_EVAL_BASE_URL:-http://host.docker.internal:4001/v1}"
# 基线模型：glm-5.3-flash（直连别名可能熔断，默认走 easycode 活别名）
export EASYAGENT_EVAL_MODEL="${EASYAGENT_EVAL_MODEL:-easycode/glm-5.3-flash}"
export EASYAGENT_EVAL_BIN="${EASYAGENT_EVAL_BIN:-$REPO_ROOT/bin/easyagent-linux-arm64}"

if [ ! -x "$EASYAGENT_EVAL_BIN" ]; then
    echo "error: agent binary missing at $EASYAGENT_EVAL_BIN — run scripts/build-agent-binary.sh first" >&2
    exit 1
fi

# harbor -i 参数列表（include-task-name 过滤）
INCLUDE_ARGS=()
while IFS= read -r task; do
    [ -n "$task" ] && INCLUDE_ARGS+=(-i "$task")
done < "$SUBSET"

STAMP="$(date +%Y%m%d-%H%M%S)"
cd "$REPO_ROOT"
exec uv run harbor run \
    --path "$DATASET_DIR" \
    "${INCLUDE_ARGS[@]}" \
    --agent easyagent_adapter.adapter:EasyAgent \
    --model "openai/${EASYAGENT_EVAL_MODEL}" \
    --n-concurrent 1 \
    --jobs-dir "results/baseline-${STAMP}"
