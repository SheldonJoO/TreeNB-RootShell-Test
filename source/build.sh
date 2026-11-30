#!/bin/sh
set -eu

ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
COMMIT=25f161c10df1f84af4bd06cad6ae1ff9b06fbf4f
PATCH="$ROOT/source/treenb-v1.2.3.patch"
STAMP=$(date +%Y%m%d%H%M)
OUT="${1:-$ROOT/build/treenb-rootshell-$STAMP.wasm}"

[ -f "$PATCH" ] || { printf 'Missing patch: %s\n' "$PATCH" >&2; exit 1; }
[ ! -e "$OUT" ] || { printf 'Output already exists: %s\n' "$OUT" >&2; exit 1; }
command -v cargo >/dev/null 2>&1 || { echo "cargo is required" >&2; exit 1; }
command -v git >/dev/null 2>&1 || { echo "git is required" >&2; exit 1; }

WORK=$(mktemp -d "${TMPDIR:-/tmp}/treenb-baristore.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

git clone --quiet https://github.com/barismd/BariStore.git "$WORK/src"
git -C "$WORK/src" checkout --quiet --detach "$COMMIT"
git -C "$WORK/src" apply --check "$PATCH"
git -C "$WORK/src" apply "$PATCH"
rustup target add wasm32-wasip1
(cd "$WORK/src" && cargo build --locked --release --target wasm32-wasip1 --bin treenb-rootshell)

mkdir -p "$(dirname "$OUT")"
cp "$WORK/src/target/wasm32-wasip1/release/treenb-rootshell.wasm" "$OUT"
if command -v sha256sum >/dev/null 2>&1; then
  sha256sum "$OUT"
elif command -v shasum >/dev/null 2>&1; then
  shasum -a 256 "$OUT"
else
  echo "sha256sum or shasum is required to record the artifact hash" >&2
  exit 1
fi
wc -c "$OUT"
