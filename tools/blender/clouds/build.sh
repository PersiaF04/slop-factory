#!/usr/bin/env bash
# Build clouds headless: tools/blender/clouds/build.sh <out> <renders> <name>...
# e.g. build.sh games/kite-rush/assets/CloudMeshes build/clouds puff_small storm. BLENDER
# overrides the binary (the Microsoft Store launcher by default, as the critters use).
set -u
here="$(cd "$(dirname "$0")" && pwd)"
abs() { mkdir -p "$1" && (cd -P "$1" && { pwd -W 2>/dev/null || pwd -P; }); } # physical: a symlink to the shipped folder is the shipped folder
out="$(abs "$1")"; renders="$(abs "$2")"; shift 2
# The checked-in reports (tests/CloudMeshes.spec.luau) move only with the shipped assets; a
# scratch build reports beside its renders.
reports="$renders"
[ "$out" = "$(abs "$here/../../../games/kite-rush/assets/CloudMeshes")" ] && reports="$here/stats"
blender="${BLENDER:-$LOCALAPPDATA/Microsoft/WindowsApps/blender-launcher.exe}"
fail=0
for name in "$@"; do
  stats="$reports/$name.json"
  rm -f "$stats" "$out/$name.error.txt"
  "$blender" --background --factory-startup --python "$here/run.py" -- "$name" "$out" "$renders" "$reports" >/dev/null 2>&1
  for _ in $(seq 1 120); do # the Store launcher returns before Blender finishes
    { [ -f "$stats" ] || [ -f "$out/$name.error.txt" ]; } && break
    sleep 2
  done
  if [ -f "$out/$name.error.txt" ]; then echo "$name FAILED"; tail -3 "$out/$name.error.txt"; fail=1
  elif [ -f "$stats" ]; then echo "$name $(cat "$stats")"
  else echo "$name TIMEOUT"; fail=1; fi
done
exit $fail
