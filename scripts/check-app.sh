#!/bin/bash
# Builds the app and checks the size of the pictures that `Palma --render <folder>` draws.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build --product Palma 2>&1 | tail -15
bin="$(swift build --show-bin-path)/Palma"
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
# An app that does not know the option would open and never quit, so the wait has a limit.
limited() { perl -e 'alarm shift; exec @ARGV or exit 127' 60 "$@"; }
limited "$bin" --render "$out"
size() { sips -g pixelWidth -g pixelHeight "$out/$1.png" 2>/dev/null | awk '/pixel/{printf "%s ", $2}'; }
check() { [[ "$(size "$1")" == "$2 " ]] && echo "ok   $1 $2" || { echo "FAIL $1: expected $2, got $(size "$1")"; exit 1; }; }
check rest "150 28"
check activity "270 28"
read -r w h <<< "$(size open)"
[[ "$w" == 710 && "$h" -ge 120 && "$h" -le 300 ]] && echo "ok   open $w $h" || { echo "FAIL open: expected 710 by 120 to 300, got $w $h"; exit 1; }
