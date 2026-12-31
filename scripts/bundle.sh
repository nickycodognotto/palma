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
<key>NSAudioCaptureUsageDescription</key><string>O Palma ajusta o volume de cada app. O som não é gravado nem sai do Mac.</string>
<key>NSDesktopFolderUsageDescription</key><string>O Palma guarda na Bandeja os prints salvos na Mesa.</string>
</dict></plist>
PLIST
# mediaremote-adapter reads and controls the music. "cp -R" keeps the links inside the framework.
scripts/build-adapter.sh
adapter="$app/Contents/Resources/mediaremote-adapter"; mkdir -p "$adapter"
cp -R .build/mediaremote-adapter/ "$adapter/"
# The framework was signed first, because the signature of the app covers it.
# With the same certificate, macOS keeps the permissions from one version to the next.
# Without it, the signature is only for this build, and macOS may ask for them again.
identity="$(security find-identity -p codesigning | awk '/"Palma Dev"/ {print $2; exit}')"
codesign --force --sign "${identity:--}" "$app" && codesign --verify --strict "$app" && echo "ok   $app"
