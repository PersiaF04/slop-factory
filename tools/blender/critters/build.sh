#!/usr/bin/env bash
# Build critters headless: tools/blender/critters/build.sh <out_root> <pet_id>...
# BLENDER defaults to the Microsoft Store launcher; set it to your blender binary elsewhere.
set -u
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; shift
mkdir -p "$out" && out="$(cd "$out" && { pwd -W 2>/dev/null || pwd; })" # absolute: the Store launcher runs elsewhere
blender="${BLENDER:-$LOCALAPPDATA/Microsoft/WindowsApps/blender-launcher.exe}"
for pet in "$@"; do
  rm -f "$out/$pet/stats.json" "$out/$pet/error.txt"
  "$blender" --background --factory-startup --python "$here/run.py" -- "$pet" "$out" >/dev/null 2>&1
  # The Store launcher returns before Blender finishes: wait for the result file.
  for _ in $(seq 1 120); do
    [ -f "$out/$pet/stats.json" ] || [ -f "$out/$pet/error.txt" ] && break
    sleep 2
  done
  if [ -f "$out/$pet/error.txt" ]; then echo "$pet FAILED"; tail -4 "$out/$pet/error.txt"
  elif [ -f "$out/$pet/stats.json" ]; then echo "$pet $(cat "$out/$pet/stats.json")"
  else echo "$pet TIMEOUT"; fi
done
