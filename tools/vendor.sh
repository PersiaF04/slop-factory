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
tree="$(cd "$tmp/jest" && find . -type f | LC_ALL=C sort | xargs sha256sum | sed "s| \*|  |" | sha256sum | cut -d' ' -f1)"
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

# Iris 2.5.1 by SirMallard (MIT), DEV places only (DevOverlay). GitHub tag archives are not
# byte-stable, so the SHA-256 covers every file of lib/, sorted, like the Jest tree above.
curl -sSfL -o "$tmp/iris.tgz" https://github.com/SirMallard/Iris/archive/refs/tags/v2.5.1.tar.gz
tar -xzf "$tmp/iris.tgz" -C "$tmp" Iris-2.5.1/lib Iris-2.5.1/LICENSE.txt
tree="$(cd "$tmp/Iris-2.5.1/lib" && find . -type f | LC_ALL=C sort | xargs sha256sum | sed "s| \*|  |" | sha256sum | cut -d' ' -f1)"
[ "$tree" = 0807083253d5f9857552e9ece14ea18242a4ba666837d7883925647c5efa35a0 ] \
  || { echo "Iris tree checksum mismatch: $tree" >&2; exit 1; }
rm -rf vendor/Iris && mv "$tmp/Iris-2.5.1/lib" vendor/Iris
cp "$tmp/Iris-2.5.1/LICENSE.txt" vendor/Iris.LICENSE
echo "vendored Iris 2.5.1"

# TopbarPlus 3.5.0 by ForeverHD (MPL-2.0), from the v3.5.0 tag. MPL is file-level copyleft, so
# its files stay unmodified (Attribute.lua included, which its credit terms require); the
# framework's Topbar.luau wraps it. The SHA-256 covers every file under src/.
curl -sSfL -o "$tmp/topbarplus.tgz" \
  https://codeload.github.com/1ForeverHD/TopbarPlus/tar.gz/refs/tags/v3.5.0
tar -xzf "$tmp/topbarplus.tgz" -C "$tmp" TopbarPlus-3.5.0/src TopbarPlus-3.5.0/LICENSE
tree="$(cd "$tmp/TopbarPlus-3.5.0/src" && find . -type f | LC_ALL=C sort | xargs sha256sum | sed "s| \*|  |" | sha256sum | cut -d' ' -f1)"
[ "$tree" = 04335fe91dc85037551e5904d7c4b049d1b503102260d1f525dcbe5a0874e7f6 ] \
  || { echo "TopbarPlus tree checksum mismatch: $tree" >&2; exit 1; }
rm -rf vendor/TopbarPlus && mv "$tmp/TopbarPlus-3.5.0/src" vendor/TopbarPlus
cp "$tmp/TopbarPlus-3.5.0/LICENSE" vendor/TopbarPlus.LICENSE
echo "vendored TopbarPlus 3.5.0"
