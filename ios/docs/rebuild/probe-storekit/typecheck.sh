#!/bin/sh
# The exact --ios-typecheck step of architecture §8.3, run against this probe's Platform/iOS folder.
set -eu
CLT=/Library/Developer/CommandLineTools
export DEVELOPER_DIR="$CLT"
export SDKROOT="$CLT/SDKs/MacOSX26.5.sdk"
cd "$(dirname "$0")"
swiftc -typecheck -swift-version 5 -sdk "$SDKROOT" -target arm64-apple-ios17.0-macabi \
  -Fsystem "$SDKROOT/System/iOSSupport/System/Library/Frameworks" -I "$SDKROOT/System/iOSSupport/usr/lib/swift" \
  Sources/StillburnKit/Platform/iOS/*.swift
echo "ios-typecheck: ok"
