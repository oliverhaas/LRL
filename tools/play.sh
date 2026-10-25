#!/usr/bin/env bash
# Run the game natively. Extra arguments go to the game, e.g. tools/play.sh --mute
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/godot/godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
exec "$GODOT" --path . -- "$@"
