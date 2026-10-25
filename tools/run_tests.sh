#!/usr/bin/env bash
# Run the GUT tests headless. Extra arguments go to GUT, e.g. -gselect=test_look_check
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/godot/godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --audio-driver Dummy -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit "$@"
