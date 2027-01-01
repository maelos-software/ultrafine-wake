#!/bin/bash
# Build ".build/UltraFine Wake.app" for this Mac, or for the architectures in ARCHS.
# It is signed with the maintainer's Developer ID when that is in the keychain, otherwise ad hoc.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
team="645U24M65U"
app="$here/.build/UltraFine Wake.app"
binary="$app/Contents/MacOS/ultrafine-wake"
min_macos="$(plutil -extract LSMinimumSystemVersion raw "$here/Info.plist")"

rm -rf "$app"
mkdir -p "$(dirname "$binary")" "$app/Contents/Resources"
cp "$here/Info.plist" "$app/Contents/Info.plist"
cp "$here/Icon/AppIcon.icns" "$app/Contents/Resources/"

slices=()
for arch in ${ARCHS:-$(uname -m)}; do
    slice="$here/.build/ultrafine-wake-$arch"
    swiftc -O -swift-version 6 -target "$arch-apple-macos$min_macos" -o "$slice" "$here"/Sources/*.swift
    slices+=("$slice")
done
lipo -create "${slices[@]}" -output "$binary"

identity="$(security find-identity -v -p codesigning |
    awk -v team="($team)" '/Developer ID Application/ && index($0, team) { print $2; exit }')"
signing=(--force --options runtime)
if [[ -n $identity ]]; then
    signing+=(--timestamp)
fi
codesign "${signing[@]}" --sign "${identity:--}" "$app"
