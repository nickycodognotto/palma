#!/bin/bash
# Makes dist/Palma.app, signed only for this Mac. Open it with: open dist/Palma.app
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release --product Palma 2>&1 | tail -5
app=dist/Palma.app; rm -rf "$app"; mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Helpers"
cp "$(swift build -c release --show-bin-path)/Palma" "$app/Contents/MacOS/Palma"
# The command line is the same program. A file "palma" beside "Palma" would replace it: macOS ignores case.
ln -s ../MacOS/Palma "$app/Contents/Helpers/palma"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Palma</string>
<key>CFBundleExecutable</key><string>Palma</string>
<key>CFBundleIdentifier</key><string>app.palma.Palma</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>LSMinimumSystemVersion</key><string>14.4</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
# mediaremote-adapter reads and controls the music. `cp -R` keeps the links inside the framework.
if [[ -f scripts/build-adapter.sh ]]; then
  bash scripts/build-adapter.sh
  built=.build/mediaremote-adapter; adapter="$app/Contents/Resources/mediaremote-adapter"
  mkdir -p "$adapter"
  cp -R "$built/mediaremote-adapter.pl" "$built/MediaRemoteAdapter.framework" "$built/LICENSE" "$adapter/"
  # Signed before the app, whose signature covers it.
  codesign --force --sign - "$adapter/MediaRemoteAdapter.framework"
else
  echo "warning: scripts/build-adapter.sh is missing, so the app has no music."
fi
codesign --force --sign - "$app" &&codesign --verify --strict "$app" && echo "ok   $app"
