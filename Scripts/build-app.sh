#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build --product CoveDock
bin=$(swift build --show-bin-path)
app=.build/CoveDock.app
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources"
cp Gallery/listings.json "$app/Contents/Resources/listings.json"
cp "$bin/CoveDock" "$app/Contents/MacOS/CoveDock.new"
mv -f "$app/Contents/MacOS/CoveDock.new" "$app/Contents/MacOS/CoveDock"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
    <key>CFBundleExecutable</key><string>CoveDock</string>
    <key>CFBundleIdentifier</key><string>dev.covedock.host</string>
    <key>LSUIElement</key><true/>
    <key>CFBundleName</key><string>CoveDock</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSMinimumSystemVersion</key><string>26.0</string>
    <key>NSAppleEventsUsageDescription</key><string>CoveDock reads Apple Music playback state when you enable Now Playing, so it can show the current state and offer supported controls.</string>
</dict></plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
if [[ ${1:-} == --smoke-test ]]; then
    "$app/Contents/MacOS/CoveDock" --smoke-test
fi
