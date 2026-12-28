#!/bin/bash
# Tests every package that already has code, two at a time, then the app if it exists.
set -uo pipefail
cd "$(dirname "$0")/.."
one() { if out="$(scripts/test.sh "$1" 2>&1)"; then echo "ok   $1"; else printf 'FAIL %s\n%s\n' "$1" "$out"; return 1; fi; }
export -f one
failed=0
names="$(for d in Packages/*/Sources; do [[ -d "$d" ]] && basename "$(dirname "$d")"; done)"
[[ -z "$names" ]] || xargs -P 2 -I{} bash -c 'one {}' <<< "$names" || failed=1
if [[ -d Sources/Palma ]]; then scripts/check-app.sh || failed=1; fi
if [[ -d Sources/Palma/LockScreen ]]; then scripts/check-lock.sh || failed=1; fi
exit "$failed"
