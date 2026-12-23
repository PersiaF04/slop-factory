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
