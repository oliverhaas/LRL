#!/usr/bin/env bash
# Render the game offscreen on the real GPU and save screenshots. Sound is always off and nothing
# appears on the user's screen.
# Usage: tools/screenshot.sh OUT.png TIMES [WxH] [-- game args]
#   TIMES is a comma list of seconds; with several, OUT gets _1, _2, ... suffixes.
#   Example: tools/screenshot.sh shots/street.png 2,5 -- --demo=punish
#   SCENE=res://tools/inspect.tscn renders another scene.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/godot/godot}"
out="$(realpath -m "${1:-shots/shot.png}")"; shift || true
times="${1:-3}"; shift || true
res="1600x900"
if [ $# -gt 0 ] && [ "$1" != "--" ]; then res="$1"; shift; fi
[ "${1:-}" = "--" ] && shift
mkdir -p "$(dirname "$out")"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
scene=()
[ -n "${SCENE:-}" ] && scene=("$SCENE")
MESA_VK_WSI_DEBUG=sw xvfb-run -a -s "-screen 0 ${res}x24" "$GODOT" --path . "${scene[@]}" --audio-driver Dummy \
  --resolution "$res" -- --mute --shots="$out" --at="$times" "$@" 2>&1 \
  | grep -vE "^\s*$|XCreateIC|_create_xic" | tail -n "${LOG_LINES:-25}"
