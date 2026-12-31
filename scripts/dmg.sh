#!/bin/bash
# Makes dist/Palma.dmg, the installer for Apple Silicon and Intel.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/bundle.sh --universal
folder="$(mktemp -d)"; trap 'rm -rf "$folder"' EXIT
cp -R dist/Palma.app "$folder/"
ln -s /Applications "$folder/Applications"
rm -f dist/Palma.dmg
hdiutil create -quiet -volname Palma -srcfolder "$folder" -format UDZO dist/Palma.dmg
hdiutil verify -quiet dist/Palma.dmg
(cd dist && shasum -a 256 Palma.dmg > SHA256SUMS.txt)
echo "ok   dist/Palma.dmg"
