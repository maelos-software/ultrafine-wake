#!/bin/bash
# Turn AppIcon.svg into AppIcon.icns. Run it after changing the drawing. Needs rsvg-convert
# (brew install librsvg).
set -euo pipefail

cd "$(dirname "$0")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
iconset="$work/AppIcon.iconset"
mkdir "$iconset"
for size in 16 32 128 256 512; do
    rsvg-convert -w "$size" AppIcon.svg -o "$iconset/icon_${size}x$size.png"
    rsvg-convert -w "$((size * 2))" AppIcon.svg -o "$iconset/icon_${size}x$size@2x.png"
done
iconutil --convert icns "$iconset" --output AppIcon.icns
