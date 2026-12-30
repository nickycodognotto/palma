#!/bin/bash
# Builds mediaremote-adapter for both processors, with only the Command Line Tools: .build/mediaremote-adapter
set -euo pipefail
cd "$(dirname "$0")/.."
source=Vendor/mediaremote-adapter; out=.build/mediaremote-adapter
framework="$out/MediaRemoteAdapter.framework"; inside="$framework/Versions/A"
rm -rf "$out"; mkdir -p "$inside/Resources" "$inside/Headers"
files=(); while IFS= read -r file; do files+=("$file"); done < <(find "$source/src" -name '*.m' -not -path '*/test/*' | sort)
clang -dynamiclib -arch arm64 -arch x86_64 -mmacosx-version-min=14.4 -O2 -fobjc-arc -fvisibility=default \
  -I "$source/include" -I "$source/src" "${files[@]}" \
  -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
  -install_name @rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter -o "$inside/MediaRemoteAdapter"
cp "$source/include/MediaRemoteAdapter.h" "$inside/Headers/"
cat > "$inside/Resources/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>MediaRemoteAdapter</string>
<key>CFBundleExecutable</key><string>MediaRemoteAdapter</string>
<key>CFBundleIdentifier</key><string>com.vandenbe.MediaRemoteAdapter</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>0.9.1</string>
<key>CFBundleVersion</key><string>0.9.1</string>
</dict></plist>
PLIST
ln -s A "$framework/Versions/Current"
for name in MediaRemoteAdapter Resources Headers; do ln -s "Versions/Current/$name" "$framework/$name"; done
codesign --force --sign - "$framework"
cp "$source/bin/mediaremote-adapter.pl" "$source/LICENSE" "$out/"
echo "ok   $out"
