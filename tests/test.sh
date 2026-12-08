#!/usr/bin/bash
set -euo pipefail
program=${1:-build/d-base}

check() {
  local expression=$1 expected=$2 actual
  actual=$(printf '%s\n' "$expression" | "$program")
  if [[ "$actual" != "$expected" ]]; then
    echo "FAIL: $expression => '$actual' (expected '$expected')" >&2
    exit 1
  fi
  echo "PASS: $expression => $actual"
}

check '1 + 2 * 3' '7'
check '(1 + 2) * 3' '9'
check '20 / 3' '6'
check '-8 + 3 * 2' '-2'
check '18 / -3' '-6'
check '0.5 + 1.25' '1.75'
check '"12.5" + 0.5' '13'
check "'2' * 3" '6'
check '`hello`' 'hello'

if printf '%s\n' '1 / 0' | "$program" >/dev/null 2>&1; then
  echo 'FAIL: division by zero was accepted' >&2
  exit 1
fi
if printf '%s\n' '"hello" + 1' | "$program" >/dev/null 2>&1; then
  echo 'FAIL: non-numeric string arithmetic was accepted' >&2
  exit 1
fi

echo 'All tests passed.'
