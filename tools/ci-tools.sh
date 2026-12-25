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
v=$(ver darklua); fetch seaofvoices/darklua "v$v" "darklua-linux-$arch.zip" darklua
# selene has no ARM64 build, and luau-lsp's 1.32.0 "arm64" zip holds an x86_64 binary, so on ARM64
# the runner host provides both at the pinned version, built from source (docs/decisions.md).
host() {  # <tool> <version>: link the host's copy if it is that version
  command -v "$1" >/dev/null && "$1" --version 2>&1 | grep -q "$2" && ln -sf "$(command -v "$1")" "$bin/$1" && return
  echo "$1 $2 is not installed on this ARM64 runner" >&2; exit 1
}
v=$(ver luau-lsp); if [ "$arch" = x86_64 ]; then fetch JohnnyMorganz/luau-lsp "$v" luau-lsp-linux.zip luau-lsp; else host luau-lsp "$v"; fi
v=$(ver selene); if [ "$arch" = x86_64 ]; then fetch Kampfkarren/selene "$v" "selene-$v-linux.zip" selene; else host selene "$v"; fi
echo "$bin" >> "${GITHUB_PATH:-/dev/null}"
for t in rojo stylua lune darklua luau-lsp selene; do printf '%s: ' "$t"; "$bin/$t" --version | head -1; done
