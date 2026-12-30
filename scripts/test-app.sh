#!/bin/bash
# Runs the app tests of one feature: bash scripts/test-app.sh Music
# The tests live in Tests/App/<name>. Package.swift adds only the target named in PALMA_TEST,
# so the tests of a feature that is not ready do not stop the others from compiling.
set -uo pipefail
cd "$(dirname "$0")/.."
name="${1:?usage: scripts/test-app.sh <feature>}"
[[ -d "Tests/App/$name" ]] || { echo "Tests/App/$name does not exist."; exit 1; }
export PALMA_TEST="$name"
flags=()
dev="$(xcode-select -p)"
if [[ "$dev" == *CommandLineTools* ]]; then
  f="$dev/Library/Developer/Frameworks"; l="$dev/Library/Developer/usr/lib"
  flags=(-Xswiftc -F -Xswiftc "$f" -Xlinker -F -Xlinker "$f" -Xlinker -rpath -Xlinker "$f" -Xlinker -rpath -Xlinker "$l")
fi
out="$(swift test ${flags[@]+"${flags[@]}"} 2>&1)"; code=$?
echo "$out" | tail -80
[[ $code -eq 0 ]] || exit "$code"
echo "$out" | grep -qE "Test run with [1-9][0-9]* tests?" || { echo "No test ran."; exit 1; }
