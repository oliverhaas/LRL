#!/usr/bin/env bash
# Build the game for Windows and Linux: build/LRL-windows.zip and build/LRL-linux.tar.gz.
# One of them alone: tools/export.sh Linux. Needs the export templates of this Godot version (in Godot: Editor > Manage Export Templates).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/godot/godot}"
mkdir -p build
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
pack() {  # preset, name of the program
  local dir="build/$1/LRL"
  rm -rf "build/$1"
  mkdir -p "$dir/lizenzen"
  # not headless: only with a graphics card can Godot bake the shaders, which shortens the first start
  MESA_VK_WSI_DEBUG=sw xvfb-run -a "$GODOT" --path . --audio-driver Dummy --export-release "$1" "$PWD/$dir/$2" 2>&1 \
    | grep -E "ERROR" || true
  test -s "$dir/$2"
  cp CREDITS.md "$dir/"
  cp tools/liesmich.txt "$dir/LIESMICH.txt"
  cp assets/fonts/OFL.txt "$dir/lizenzen/Fredoka-OFL.txt"
  "$GODOT" --headless --path . --no-header -s tools/licenses.gd > "$dir/lizenzen/Godot.txt" 2>/dev/null
}
for what in ${1:-Windows Linux}; do
  if [ "$what" = Windows ]; then pack Windows LRL.exe; else pack Linux LRL.x86_64; fi
done
if [ -d build/Windows ]; then
  sed 's/$/\r/' tools/liesmich.txt > build/Windows/LRL/LIESMICH.txt
  rm -f build/LRL-windows.zip
  (cd build/Windows && zip -qr ../LRL-windows.zip LRL)
fi
if [ -d build/Linux ]; then
  tar -C build/Linux -czf build/LRL-linux.tar.gz --owner=0 --group=0 LRL
fi
ls -lh build/*.zip build/*.tar.gz
