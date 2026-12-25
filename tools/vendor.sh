#!/usr/bin/env bash
# Fetches pinned third-party Luau modules into vendor/ (gitignored) and verifies checksums.
# Run before `rojo build` and `lune run tests`.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p vendor
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# ProfileStore by loleris (Apache-2.0), shipped as Luau source in the @rbxts/profile-store npm package.
curl -sSfL -o "$tmp/profile-store.tgz" \
  https://registry.npmjs.org/@rbxts/profile-store/-/profile-store-1.0.3.tgz
echo "7d2fd078aa7590869f7b495f039e42e6f866c3eb1a0eb1fa129e619a6f35ec70  $tmp/profile-store.tgz" | sha256sum -c --quiet -
tar -xzf "$tmp/profile-store.tgz" -C "$tmp" package/src/init.luau package/LICENSE
cp "$tmp/package/src/init.luau" vendor/ProfileStore.luau
cp "$tmp/package/LICENSE" vendor/ProfileStore.LICENSE
echo "vendored ProfileStore 1.0.3"

# Jest Roblox 3.10.0 by jsdotlua (MIT), from npm. Its requires are string paths ("@pkg/@jsdotlua/x");
# darklua rewrites them to Roblox instance paths so the tree runs in a place as vendor/Jest.
# The SHA-256 covers every file of the resolved package tree, so a changed dependency fails here.
npm install --silent --ignore-scripts --no-audit --no-fund --prefix "$tmp/npm" \
  @jsdotlua/jest@3.10.0 @jsdotlua/jest-globals@3.10.0
(cd "$tmp/npm/node_modules" && for pkg in @jsdotlua/* luau-regexp symbol-luau; do
  main="$(sed -nE 's/^  "main": "([^"]+)".*/\1/p' "$pkg/package.json")"
  mkdir -p "$tmp/jest/$pkg" && cp -R "$pkg/$(dirname "$main")/." "$tmp/jest/$pkg/"
  printf '== %s (%s)\n' "$pkg" "$(sed -nE 's/^  "license": "([^"]+)".*/\1/p' "$pkg/package.json")"
  for license in "$pkg"/LICENSE*; do if [ -f "$license" ]; then cat "$license"; echo; fi; done
done) > "$tmp/LICENSES"
tree="$(cd "$tmp/jest" && find . -type f | LC_ALL=C sort | xargs sha256sum | sha256sum | cut -d' ' -f1)"
[ "$tree" = 7e8fd7efbc6c16e010d9c18f77838175cb1d76b2c639b48c2061c5eb2577b262 ] \
  || { echo "Jest tree checksum mismatch: $tree" >&2; exit 1; }
echo '{"name":"Jest","tree":{"$path":"jest"}}' > "$tmp/jest.project.json"
echo '{"generator":"retain_lines","rules":[{"rule":"convert_require",
  "current":{"name":"path","sources":{"@pkg":"jest"}},
  "target":{"name":"roblox","rojo_sourcemap":"sourcemap.json","indexing_style":"wait_for_child"}}]}' \
  > "$tmp/darklua.json"
(cd "$tmp" && rojo sourcemap jest.project.json -o sourcemap.json >/dev/null \
  && darklua process -c darklua.json jest out >/dev/null)
rm -rf vendor/Jest && mv "$tmp/out" vendor/Jest && mv "$tmp/LICENSES" vendor/Jest.LICENSE
echo "vendored Jest Roblox 3.10.0"
