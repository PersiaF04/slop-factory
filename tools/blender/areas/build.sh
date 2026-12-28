#!/usr/bin/env bash
# Build area pieces headless: tools/blender/areas/build.sh <out_root> <area>/<piece>...
# e.g. build.sh out defence/rock_a defence/path_straight. BLENDER overrides the binary.
set -u
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; shift
mkdir -p "$out" && out="$(cd "$out" && { pwd -W 2>/dev/null || pwd; })"
blender="${BLENDER:-$LOCALAPPDATA/Microsoft/WindowsApps/blender-launcher.exe}"
fail=0
for piece in "$@"; do
  dir="$out/$piece"
  rm -f "$dir/stats.json" "$dir/error.txt"
  "$blender" --background --factory-startup --python "$here/run.py" -- "$piece" "$out" >/dev/null 2>&1
  for _ in $(seq 1 120); do # the Store launcher returns before Blender finishes
    [ -f "$dir/stats.json" ] || [ -f "$dir/error.txt" ] && break
    sleep 2
  done
  if [ -f "$dir/error.txt" ]; then echo "$piece FAILED"; tail -3 "$dir/error.txt"; fail=1
  elif [ -f "$dir/stats.json" ]; then echo "$piece $(cat "$dir/stats.json")"
  else echo "$piece TIMEOUT"; fail=1; fi
done
exit $fail
