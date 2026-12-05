#!/bin/bash
# Builds "Inko.app" into build/.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
if [ "$#" -gt 0 ]; then shift; fi
swift build -c "$CONFIG" "$@"
BIN="$(swift build -c "$CONFIG" "$@" --show-bin-path)"

APP="build/Inko.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/JessesPadApp" "$APP/Contents/MacOS/Inko"
cp -R "$BIN/JessesPad_JessesPad.bundle" "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Inko</string>
  <key>CFBundleDisplayName</key><string>Inko</string>
  <key>CFBundleExecutable</key><string>Inko</string>
  <key>CFBundleIdentifier</key><string>pad.jesse.JessesPad</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSRequiresAquaSystemAppearance</key><false/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"
echo "$APP"
