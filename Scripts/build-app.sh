#!/bin/bash
# Builds "Inko.app" into build/.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
if [ "$#" -gt 0 ]; then shift; fi
swift build -c "$CONFIG" "$@"
BIN="$(swift build -c "$CONFIG" "$@" --show-bin-path)"

APP="build/Inko.app"
if [[ "${INKO_REVIEW:-0}" == 1 ]]; then APP="build/InkoStudio.app"; fi
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/JessesPadApp" "$APP/Contents/MacOS/Inko"
cp -R "$BIN/JessesPad_JessesPad.bundle" "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIconFile</key><string>Inko.icns</string>
  <key>CFBundleName</key><string>Inko</string>
  <key>CFBundleDisplayName</key><string>Inko</string>
  <key>CFBundleExecutable</key><string>Inko</string>
  <key>CFBundleIdentifier</key><string>pad.jesse.JessesPad</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>CFBundleVersion</key><string>106</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSRequiresAquaSystemAppearance</key><false/>
</dict>
</plist>
PLIST

cp Assets/Inko.icns "$APP/Contents/Resources/"
if [[ "${INKO_REVIEW:-0}" == 1 ]]; then
  plutil -replace CFBundleIdentifier -string inkowriting.review.studio "$APP/Contents/Info.plist"
  plutil -replace CFBundleDisplayName -string "Inko Review" "$APP/Contents/Info.plist"
  python3 Tools/seed-review.py "$APP/Contents/Resources/Sample"
fi
codesign --force --sign - "$APP"
echo "$APP"
