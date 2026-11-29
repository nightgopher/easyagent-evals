#!/usr/bin/env bash
# 从 easyagent origin/main 的干净临时 worktree 交叉编译 linux 二进制到 bin/，
# 并记录基线 revision（保证评测跑的是已核实主线，不混入本地未提交改动）。
#
# 用法: scripts/build-agent-binary.sh [arm64|amd64]   # 默认 arm64（Apple Silicon docker）
set -euo pipefail

ARCH="${1:-arm64}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
EA_REPO="${EA_REPO:-$(cd "$REPO_ROOT/../easyagent" && pwd)}"

if [ ! -d "$EA_REPO/.git" ]; then
    echo "error: easyagent repo not found at $EA_REPO (override with EA_REPO=...)" >&2
    exit 1
fi

# 尽量更新 origin/main；离线时用现有本地 ref 并给出警告
if ! git -c http.proxy="${EA_GIT_PROXY:-}" -c https.proxy="${EA_GIT_PROXY:-}" -C "$EA_REPO" fetch origin main 2>/dev/null; then
    if [ -n "${EA_GIT_PROXY:-}" ]; then
        git -C "$EA_REPO" fetch origin main
    else
        echo "warn: git fetch failed, using existing origin/main ref" >&2
    fi
fi
REV="$(git -C "$EA_REPO" rev-parse --short origin/main)"

OUT_DIR="$REPO_ROOT/bin"
mkdir -p "$OUT_DIR"
WT="$(mktemp -d "${TMPDIR:-/tmp}/ea-eval-build.XXXXXX")"
cleanup() { git -C "$EA_REPO" worktree remove "$WT" >/dev/null 2>&1 || git -C "$EA_REPO" worktree remove --force "$WT" >/dev/null 2>&1 || true; }
trap cleanup EXIT

echo "building easyagent@$REV (linux/$ARCH) ..."
git -C "$EA_REPO" worktree add --detach "$WT" origin/main >/dev/null
git -C "$WT" submodule update --init --depth 1 >/dev/null 2>&1 || git -C "$WT" submodule update --init >/dev/null

(cd "$WT" && CGO_ENABLED=0 GOOS=linux GOARCH="$ARCH" \
    go build -trimpath -ldflags "-s -w" -o "$OUT_DIR/easyagent-linux-$ARCH" ./cmd/easyagent)

echo "$REV" > "$OUT_DIR/REVISION"
echo "built bin/easyagent-linux-$ARCH @ $REV"
