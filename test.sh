#!/bin/bash
# Compile the decision logic with its tests and run them. Exits non-zero on any failure.
# The tests use fakes, so they never read or change the brightness of a monitor.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$here/.build"

swiftc -swift-version 6 -o "$here/.build/ultrafine-wake-tests" \
    "$here/Sources/Restorer.swift" "$here/Sources/Overview.swift" "$here/Sources/Displays.swift" \
    "$here/Sources/Log.swift" "$here"/Tests/*.swift
"$here/.build/ultrafine-wake-tests"
