#!/usr/bin/env bash
# 预拉子集任务的基础镜像：本机 docker hub 直连被墙（auth.docker.io RST），
# 走 daocloud 镜像源 pull 后 retag 回原名，docker build 见本地已有镜像即不再外联。
# 不改 daemon 配置、不重启 OrbStack、不影响在跑容器。
# 兼容 macOS 自带 bash 3.2（不用 mapfile/关联数组）。
#
# 用法: scripts/prepull-images.sh            # 按子集清单扫描
#       scripts/prepull-images.sh <task-dir> # 扫描指定任务目录
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
MIRROR="${MIRROR:-docker.m.daocloud.io}"

collect_from() {
    local f="$1/environment/Dockerfile"
    [ -f "$f" ] && grep -iE '^\s*FROM ' "$f" | awk '{print $2}'
}

IMAGES_FILE="$(mktemp)"
trap 'rm -f "$IMAGES_FILE"' EXIT

if [ $# -ge 1 ]; then
    collect_from "$1" >> "$IMAGES_FILE" || true
else
    DATASET_DIR="$REPO_ROOT/datasets/terminal-bench/full/terminal-bench"
    while IFS= read -r task; do
        [ -n "$task" ] || continue
        collect_from "$DATASET_DIR/$task" >> "$IMAGES_FILE" || true
    done < "$REPO_ROOT/datasets/terminal-bench/subset.txt"
fi

# 去重保序
sort -u "$IMAGES_FILE" | while IFS= read -r img; do
    [ -n "$img" ] || continue
    if docker image inspect "$img" >/dev/null 2>&1; then
        echo "[skip] $img already local"
        continue
    fi
    # 官方 library 镜像（无 registry 段）补 library/ 前缀
    case "$img" in
        */*) mirror_img="$MIRROR/$img" ;;
        *)  mirror_img="$MIRROR/library/$img" ;;
    esac
    echo "[pull] $mirror_img -> $img"
    if docker pull -q "$mirror_img" && docker tag "$mirror_img" "$img"; then
        docker rmi "$mirror_img" >/dev/null 2>&1 || true
    else
        echo "[fail] $img" >&2
        exit 1
    fi
done
