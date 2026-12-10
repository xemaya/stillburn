#!/bin/bash
# Prints each name that SwiftUI, StoreKit, Vision, ImageIO, UTType or JavaScriptCore already export as a type.
export DEVELOPER_DIR=/Library/Developer/CommandLineTools SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
for n in "$@"; do
  printf 'import SwiftUI\nimport StoreKit\nimport Vision\nimport ImageIO\nimport UniformTypeIdentifiers\nimport JavaScriptCore\nlet _ = %s.self\n' "$n" > "t-$n.swift"
  if swiftc -typecheck -target arm64-apple-macos14.0 "t-$n.swift" >/dev/null 2>&1; then printf '%s ' "$n"; fi
  rm -f "t-$n.swift"
done
echo
