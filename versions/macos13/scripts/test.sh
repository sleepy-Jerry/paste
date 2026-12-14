#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc Sources/PasteHistory/History.swift Sources/PasteHistory/ClipboardWriter.swift Sources/PasteHistory/ClipboardReader.swift Tests/main.swift -o .build/history-tests
.build/history-tests
