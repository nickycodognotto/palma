#!/bin/bash
# Checks that dist/Palma.app carries mediaremote-adapter, with its license, for both processors.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/bundle.sh
folder=dist/Palma.app/Contents/Resources/mediaremote-adapter
for file in mediaremote-adapter.pl LICENSE MediaRemoteAdapter.framework/MediaRemoteAdapter; do
  [[ -s "$folder/$file" ]] && echo "ok   $file" || { echo "FAIL $folder/$file is missing"; exit 1; }
done
/usr/bin/perl -c "$folder/mediaremote-adapter.pl"
archs="$(lipo -archs "$folder/MediaRemoteAdapter.framework/MediaRemoteAdapter")"
for arch in arm64 x86_64; do
  [[ "$archs" == *"$arch"* ]] && echo "ok   $arch" || { echo "FAIL $arch is missing: $archs"; exit 1; }
done
codesign --verify --strict --deep dist/Palma.app && echo "ok   signature"
