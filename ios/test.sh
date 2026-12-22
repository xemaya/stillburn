#!/bin/sh
# Stillburn iOS checks on a Mac with only the Command Line Tools (no Xcode licence needed, except for --ios-build).
#   ios/test.sh [--walks] [--snapshots | --keep-snapshots] [--live] [--release-check] [--ship] [--ios-typecheck] [--ios-build] [--] [swift test args]
# --snapshots: the pictures (about 37 GB in .snapshots/latest) are deleted once their checks pass, and kept when one
# fails. --keep-snapshots: the same run, the pictures kept to look at; delete .snapshots/latest afterwards.
# --release-check: the Release build of StillburnDesk has no DEBUG-only code. --ship: no COPY-PENDING copy is left (G9),
# which fails until the product owner has approved every native line; run it before a store build, not in daily gates.
# POSIX sh on purpose: TESTFLAGS must word-split, which zsh would not do.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/.." && pwd)
CLT=/Library/Developer/CommandLineTools
export DEVELOPER_DIR="$CLT"
export SDKROOT="$CLT/SDKs/MacOSX26.5.sdk"
F="$CLT/Library/Developer/Frameworks"
TESTFLAGS="-Xswiftc -F -Xswiftc $F -Xswiftc -plugin-path -Xswiftc $CLT/usr/lib/swift/host/plugins/testing -Xlinker -F -Xlinker $F -Xlinker -rpath -Xlinker $F -Xlinker -rpath -Xlinker $CLT/Library/Developer/usr/lib"

walks=0 snaps=0 keep=0 live=0 release=0 ship=0 ios=0 iosbuild=0
while [ $# -gt 0 ]; do
  case "$1" in
    --walks) walks=1 ;;
    --snapshots) snaps=1 ;;
    --keep-snapshots) snaps=1 keep=1 ;;
    --live) live=1 ;;
    --release-check) release=1 ;;
    --ship) ship=1 ;;
    --ios-typecheck) ios=1 ;;
    --ios-build) iosbuild=1 ;;
    --) shift; break ;;
    *) break ;;
  esac
  shift
done

if [ "$walks" = 1 ]; then node "$here/tools/sync.mjs" --check --walks; else node "$here/tools/sync.mjs" --check; fi
node "$here/tools/lint/index.mjs" "$here"

cd "$here/StillburnKit"
swift build
# shellcheck disable=SC2086
swift test $TESTFLAGS "$@"

if [ "$release" = 1 ]; then
  swift build -c release --product StillburnDesk
  bin=$(swift build -c release --show-bin-path)
  if nm "$bin/StillburnDesk" | grep -q TimeTravel; then
    echo "test.sh: DEBUG-only TimeTravel code is in the Release build" >&2; exit 1
  fi
fi

if [ "$ship" = 1 ]; then
  node "$here/tools/lint/index.mjs" "$here" --release
fi

if [ "$ios" = 1 ]; then
  # iOS-only adapters (Sources/StillburnKit/Platform/iOS), type-checked for Mac Catalyst, the iOS 17 API surface,
  # with the CLT macOS SDK (R16). A whole-package Catalyst build does not work here: SwiftUI's macros plugin ships
  # only inside Xcode. Each file there imports Apple frameworks only.
  swiftc -typecheck -swift-version 5 -sdk "$SDKROOT" -target arm64-apple-ios17.0-macabi \
    -Fsystem "$SDKROOT/System/iOSSupport/System/Library/Frameworks" -I "$SDKROOT/System/iOSSupport/usr/lib/swift" \
    Sources/StillburnKit/Platform/iOS/*.swift
fi

if [ "$iosbuild" = 1 ]; then
  # The app library (Rules, Wire, Flow, Kit) compiled for iOS devices with Xcode's toolchain and the iPhoneOS SDK.
  # It needs Xcode's licence accepted, and is skipped with a note otherwise. It builds into .build/ios, so the
  # Command Line Tools build above is left alone.
  XC=/Applications/Xcode.app/Contents/Developer
  if sdk=$(env -u SDKROOT DEVELOPER_DIR="$XC" xcrun --sdk iphoneos --show-sdk-path 2>/dev/null); then
    env -u SDKROOT DEVELOPER_DIR="$XC" swift build --product StillburnKit --triple arm64-apple-ios17.0 --sdk "$sdk" \
      --scratch-path .build/ios
  else
    echo "test.sh: --ios-build skipped: Xcode's toolchain is not usable here (licence not accepted, or no iPhoneOS SDK)"
  fi
fi

if [ "$snaps" = 1 ]; then
  swift run StillburnSnapshots --walks all --catalog --sizes pro,se --out "$here/.snapshots/latest" --pairs "$here/.snapshots/ref"
  # Reached only when every check passed (set -e). Never .snapshots/ref: those renders are inputs, and not in git.
  if [ "$keep" = 1 ]; then
    echo "test.sh: snapshots kept in $here/.snapshots/latest (about 37 GB; delete it when done)"
  else
    rm -rf "$here/.snapshots/latest"
    echo "test.sh: snapshots passed and were deleted (--keep-snapshots keeps them)"
  fi
fi

if [ "$live" = 1 ]; then
  # One serve-local per server configuration the live walks ask for, each on its own port with its info file in .live
  # (StillburnWalk --live-servers writes them a line each, its name and its arguments; the standard one comes first, and
  # the Live tests run on it). Every server is stopped on the way out, whichever step fails, and on an interrupt.
  dir="$here/.live"
  mkdir -p "$dir"
  servers=""
  stop_servers() { for p in $servers; do kill "$p" 2>/dev/null || true; done; }
  trap stop_servers EXIT
  trap 'stop_servers; exit 130' INT
  trap 'stop_servers; exit 143' TERM
  swift run StillburnWalk --live-servers "$dir/servers.txt"
  while read -r name args; do
    # shellcheck disable=SC2086
    node "$here/tools/serve-local.mjs" --repo "$repo" --info "$dir/$name.json" $args </dev/null &
    servers="$servers $!"
  done <"$dir/servers.txt"
  while read -r name args; do
    node "$here/tools/serve-local.mjs" --wait "$dir/$name.json" </dev/null
  done <"$dir/servers.txt"
  standard=$(sed -n '1s/ .*//p' "$dir/servers.txt")
  # shellcheck disable=SC2086
  STILLBURN_LIVE="$dir/$standard.json" swift test $TESTFLAGS --filter Live
  swift run StillburnWalk --all-live --live "$dir"
fi
