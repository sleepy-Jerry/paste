#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
APP="dist/Paste History.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
ICONSET=".build/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
cp .build/release/PasteHistory "$APP/Contents/MacOS/PasteHistory"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - --identifier com.sleepyjerry.pastehistory "$APP"
echo "Built: $APP"
