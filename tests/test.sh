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

echo 'All tests passed.'
