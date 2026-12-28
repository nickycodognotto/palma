#!/bin/bash
# Runs the tests of one package: scripts/test.sh Geometry
# Works with Xcode or only with the Command Line Tools, and fails when no test ran.
set -uo pipefail
cd "$(dirname "$0")/.."
name="${1:?usage: scripts/test.sh <package>}"
flags=()
dev="$(xcode-select -p)"
if [[ "$dev" == *CommandLineTools* ]]; then
  f="$dev/Library/Developer/Frameworks"; l="$dev/Library/Developer/usr/lib"
  flags=(-Xswiftc -F -Xswiftc "$f" -Xlinker -F -Xlinker "$f" -Xlinker -rpath -Xlinker "$f" -Xlinker -rpath -Xlinker "$l")
fi
out="$(swift test --package-path "Packages/$name" ${flags[@]+"${flags[@]}"} 2>&1)"; code=$?
echo "$out" | tail -60
[[ $code -eq 0 ]] || exit "$code"
echo "$out" | grep -qE "Test run with [1-9][0-9]* tests?" || { echo "No test ran."; exit 1; }
