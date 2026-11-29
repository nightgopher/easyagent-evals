#!/bin/bash
set -uo pipefail

mkdir -p /logs/verifier

TARGET="/root/artifacts/hello.txt"
EXPECTED="HELLO-EVALS-2026"

if [ -f "$TARGET" ] && [ "$(tr -d '[:space:]' < "$TARGET")" = "$EXPECTED" ]; then
    echo 1 > /logs/verifier/reward.txt
else
    echo "verifier: missing or wrong content at $TARGET" >&2
    echo 0 > /logs/verifier/reward.txt
fi
