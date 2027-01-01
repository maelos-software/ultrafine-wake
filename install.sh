#!/bin/bash
# Build UltraFine Wake, install it to /Applications and start it.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
app="/Applications/UltraFine Wake.app"

"$here/build.sh"

if pkill -TERM -f "^$app/"; then
    for _ in $(seq 1 25); do
        pgrep -f "^$app/" >/dev/null || break
        sleep 0.2
    done
    if pgrep -f "^$app/" >/dev/null; then
        echo "error: UltraFine Wake is still running; quit it and try again" >&2
        exit 1
    fi
fi
rm -rf "$app"
ditto "$here/.build/UltraFine Wake.app" "$app"
open "$app"

echo "Installed and started $app"
