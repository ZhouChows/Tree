#!/usr/bin/env bash
set -euo pipefail
program=${1:-build/Tree}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$program" "$work/Tree"
cd "$work"

./Tree
[[ -f Tree.treeproj.json ]]
[[ -f Root.tree ]]

cat > Tree.treeproj.json <<'JSON'
{"ProjectStart":"Root.tree.Main","MainArguments":[1,"x"]}
JSON
./Tree

cat > Tree.treeproj.json <<'JSON'
{"ProjectStart":"","MainArguments":[]}
JSON
printf 'NoMain=({},);\n' > Root.tree
if ./Tree >/dev/null 2>&1; then
  echo 'FAIL: missing Main accepted' >&2
  exit 1
fi

echo 'Tree bootstrap tests passed.'
