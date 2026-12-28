#!/bin/bash
# Checks the pictures of the lock screen that `Palma --render-lock <folder>` draws, without locking anything.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build --product Palma 2>&1 | tail -15
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
"$(swift build --show-bin-path)/Palma" --render-lock "$out"
swift scripts/lock-pixels.swift "$out"
