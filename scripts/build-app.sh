#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
APP="dist/Paste History.app"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/PasteHistory "$APP/Contents/MacOS/PasteHistory"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - --identifier com.sleepyjerry.pastehistory "$APP"
echo "Built: $APP"
