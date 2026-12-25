#!/usr/bin/env bash
# Installs the rokit.toml toolchain for CI on x86_64 or aarch64 Linux (the self-hosted runner is ARM64,
# where rokit has no build of every tool). Versions come from rokit.toml, so there is one pin per tool.
set -euo pipefail
bin="${RUNNER_TEMP:-/tmp}/tools/bin"; mkdir -p "$bin"
arch=$(uname -m); case "$arch" in aarch64|arm64) arch=aarch64;; x86_64) ;; *) echo "unsupported arch $arch" >&2; exit 1;; esac
ver() { sed -nE "s/^$1 = \"[^@]+@([^\"]+)\"/\1/p" rokit.toml; }
fetch() {  # <owner/repo> <tag> <asset> <binary>
  local tmp; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' RETURN
  curl -sSfL --retry 3 -o "$tmp/a.zip" "https://github.com/$1/releases/download/$2/$3"
  unzip -q -o "$tmp/a.zip" -d "$tmp/x"
  install -m 755 "$(find "$tmp/x" -type f -name "$4" | head -1)" "$bin/$4"
}
v=$(ver rojo); fetch rojo-rbx/rojo "v$v" "rojo-$v-linux-$arch.zip" rojo
v=$(ver stylua); fetch JohnnyMorganz/StyLua "v$v" "stylua-linux-$arch.zip" stylua
v=$(ver lune); fetch lune-org/lune "v$v" "lune-$v-linux-$arch.zip" lune
v=$(ver luau-lsp); [ "$arch" = aarch64 ] && a=luau-lsp-linux-arm64.zip || a=luau-lsp-linux.zip
fetch JohnnyMorganz/luau-lsp "$v" "$a" luau-lsp
# selene ships x86_64 Linux builds only; on ARM64 the runner host provides the same version, built from source.
v=$(ver selene)
if [ "$arch" = x86_64 ]; then fetch Kampfkarren/selene "$v" "selene-$v-linux.zip" selene
elif command -v selene >/dev/null && selene --version | grep -q " $v\$"; then ln -sf "$(command -v selene)" "$bin/selene"
else echo "selene $v is not installed on this ARM64 runner" >&2; exit 1; fi
echo "$bin" >> "${GITHUB_PATH:-/dev/null}"
for t in rojo stylua lune luau-lsp selene; do printf '%s: ' "$t"; "$bin/$t" --version | head -1; done
