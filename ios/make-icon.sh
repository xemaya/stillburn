#!/bin/sh
# Renders the app icon (AppIconArt) and puts it in the asset catalog as an
# opaque 1024 px PNG: the App Store refuses an icon with an alpha channel.
set -e
here="$(cd "$(dirname "$0")" && pwd)"
out="$(mktemp -d)"
(cd "$here/StillburnKit" && swift run StillburnSnapshots "$out" >/dev/null 2>&1)
icon="$here/Stillburn/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
# Through JPEG and back drops the alpha channel without touching the pixels that matter.
sips -s format jpeg -s formatOptions 100 "$out/app-icon.png" --out "$out/flat.jpg" >/dev/null
sips -s format png "$out/flat.jpg" --out "$icon" >/dev/null
sips -g pixelWidth -g pixelHeight -g hasAlpha "$icon" | tail -3
rm -rf "$out"
