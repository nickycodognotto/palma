#!/bin/bash
# Checks the pictures of the lock screen that `Palma --render-lock <folder>` draws, without locking anything.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build --product Palma 2>&1 | tail -15
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
# An app that does not know the option would open and never quit, so the wait has a limit.
limited() { perl -e 'alarm shift; exec @ARGV or exit 127' 60 "$@"; }
limited "$(swift build --show-bin-path)/Palma" --render-lock "$out"
swift scripts/lock-pixels.swift "$out"
