#!/bin/bash
# Makes dist/Palma.dmg, the installer for Apple Silicon and Intel.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/bundle.sh --universal
work="$(mktemp -d)"; folder="$work/content"; mkdir "$folder"
trap 'hdiutil detach -quiet "$work/volume" 2>/dev/null || true; rm -rf "$work"' EXIT
cp -R dist/Palma.app "$folder/"
ln -s /Applications "$folder/Applications"
# The look of the window: the background, and where each icon goes. The volume has to be named Palma.
cp Resources/installer/background.tiff "$folder/.background.tiff"
cp Resources/installer/DS_Store "$folder/.DS_Store"
cp Resources/Palma.icns "$folder/.VolumeIcon.icns"
chmod 755 "$folder"
rm -f dist/Palma.dmg
hdiutil create -quiet -volname Palma -srcfolder "$folder" -format UDRW "$work/draft.dmg"
# This mark tells the Finder to use .VolumeIcon.icns. It only stays when made on the volume itself.
mkdir "$work/volume"
hdiutil attach -quiet -nobrowse -mountpoint "$work/volume" "$work/draft.dmg"
xattr -wx com.apple.FinderInfo "$(printf '0%.0s' {1..16})0400$(printf '0%.0s' {1..44})" "$work/volume"
hdiutil detach -quiet "$work/volume"
hdiutil convert -quiet "$work/draft.dmg" -format UDZO -o dist/Palma.dmg
hdiutil verify -quiet dist/Palma.dmg
(cd dist && shasum -a 256 Palma.dmg > SHA256SUMS.txt)
echo "ok   dist/Palma.dmg"
