#!/bin/sh
# Renders the app icon candidate (AppIconView, Q24 option (a): a lit lamp in the night) as an opaque 1024 px PNG,
# with `swift run StillburnSnapshots --icon`, to the ignored .snapshots/icon. With --install it replaces the asset
# catalogue's icon-1024.png; without, nothing in the app changes (Q24's default keeps the current icon until the
# product owner chooses).
set -e
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/.snapshots/icon"
mkdir -p "$out"
(cd "$here/StillburnKit" && swift run StillburnSnapshots --icon --no-ocr --out "$out" >/dev/null)
icon="$out/app-icon.png"
sips -g pixelWidth -g pixelHeight -g hasAlpha "$icon" | tail -3
if [ "$1" = "--install" ]; then
  cp "$icon" "$here/Stillburn/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
  echo "make-icon: installed in the asset catalogue"
else
  echo "make-icon: $icon (not installed; --install puts it in the asset catalogue)"
fi
