#!/usr/bin/env bash
set -euo pipefail
program=${1:-build/Tree}
actual=$(printf '1 + 2 * 3\n(1 + 2) * 3\n20 / 4 - 1\n:quit\n' | "$program" | sed '/^Tree> /d' | tr -d '\r')
expected=$(printf '7\n9\n4\n')
if [[ "$actual" != "$expected" ]]; then
  echo "FAIL: unexpected REPL output:" >&2
  printf '%s\n' "$actual" >&2
  exit 1
fi
echo 'Tree console arithmetic tests passed.'
