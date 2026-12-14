#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Build both slices explicitly: a default SwiftPM build only targets this Mac.
for arch in arm64 x86_64; do
    swift build -c release --scratch-path ".build/$arch" --triple "$arch-apple-macosx13.0"
done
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
lipo -create ".build/arm64/arm64-apple-macosx/release/PasteHistory" \
    ".build/x86_64/x86_64-apple-macosx/release/PasteHistory" \
    -output "$APP/Contents/MacOS/PasteHistory"
lipo "$APP/Contents/MacOS/PasteHistory" -verify_arch arm64 x86_64
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - --identifier com.sleepyjerry.pastehistory "$APP"
codesign --verify --strict "$APP"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")
ZIP="dist/Paste-History-$VERSION-universal.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
echo "Built: $APP"
echo "Archive: $ZIP (Intel + Apple silicon, macOS 13+)"
