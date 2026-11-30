#!/bin/sh
set -eu

BUILD=202611300746
EXPECTED_SIZE=3363310
EXPECTED_SHA=d898f713af5520ccb2ca8d52b75fe57eb34c6429b78e1c6c3057a97b54bc8f64
BASE="${HOME}/.treenb-rootshell-test"
BIN="$BASE/bin"
STATE="$BASE/state"
ENGINE="$BIN/treenb-rootshell.wasm"
BACKUP="$ENGINE.previous"
UPDATE=0

if [ "${1:-}" = "--update" ]; then
  UPDATE=1
  shift
fi
SOURCE="${1:-${TREENB_ENGINE_URL:-}}"

usage() {
  echo "用法：sh install.sh [--update] <本地.wasm|https://地址>"
  echo "不带参数时重新打开已安装的测试引擎。"
}

if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ]; then
  usage
  exit 0
fi

fail() {
  printf '\n[TNB] 错误：%s\n' "$1" >&2
  exit 1
}

hash_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    HASH_OUT=$(sha256sum "$1") || return 1
  elif command -v shasum >/dev/null 2>&1; then
    HASH_OUT=$(shasum -a 256 "$1") || return 1
  else
    echo "缺少 sha256sum 或 shasum，拒绝执行未校验引擎。" >&2
    return 1
  fi
  set -- $HASH_OUT
  [ "$#" -ge 1 ] || return 1
  printf '%s' "$1"
}

verify_engine() {
  FILE=$1
  [ -s "$FILE" ] || fail "引擎不存在或为空：$FILE"
  SIZE_OUT=$(wc -c < "$FILE") || fail "无法读取引擎大小。"
  set -- $SIZE_OUT
  SIZE=$1
  [ "$SIZE" = "$EXPECTED_SIZE" ] || fail "引擎大小不符：$SIZE != $EXPECTED_SIZE"
  MAGIC_OUT=$(od -An -tx1 -N4 "$FILE") || fail "无法读取引擎头。"
  set -- $MAGIC_OUT
  [ "$#" -eq 4 ] || fail "引擎头无效。"
  MAGIC="$1$2$3$4"
  [ "$MAGIC" = "0061736d" ] || fail "不是 WASM 文件。"
  ACTUAL=$(hash_of "$FILE") || fail "无法计算 SHA-256。"
  [ "$ACTUAL" = "$EXPECTED_SHA" ] || fail "SHA-256 不符：$ACTUAL"
}

[ ! -e "$ENGINE" ] || [ -f "$ENGINE" ] || fail "引擎路径不是普通文件：$ENGINE"
[ ! -e "$BACKUP" ] || [ -f "$BACKUP" ] || fail "备份路径不是普通文件：$BACKUP"

if [ -z "$SOURCE" ]; then
  [ -f "$ENGINE" ] || { usage; exit 2; }
  verify_engine "$ENGINE"
  BARISTORE_HOME="$STATE" "$ENGINE" --join
  exit $?
fi

case "$SOURCE" in
  http://*) fail "只允许 HTTPS 下载地址。" ;;
  https://*) ;;
  -*) fail "本地路径不能以 - 开头。" ;;
esac

if [ -f "$ENGINE" ] && [ "$UPDATE" = "0" ]; then
  if ( verify_engine "$ENGINE" ) 2>/dev/null; then
    if BARISTORE_HOME="$STATE" "$ENGINE" --join >/dev/null 2>&1; then
      echo "测试引擎已经在运行。"
      exit 0
    fi
  fi
fi

command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1 \
  || fail "需要 sha256sum 或 shasum 才能校验下载。"
mkdir -p "$BIN" "$STATE"
TMP="$ENGINE.new.$$"
trap 'rm -f "$TMP"' EXIT HUP INT TERM

case "$SOURCE" in
  https://*)
    echo "下载 TreeNB RootShell 测试引擎…"
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL --retry 2 --proto '=https' --tlsv1.2 -o "$TMP" "$SOURCE" \
        || fail "下载失败：$SOURCE"
    elif command -v wget >/dev/null 2>&1; then
      wget -q -O "$TMP" "$SOURCE" || fail "下载失败：$SOURCE"
    else
      fail "需要 curl 或 wget。"
    fi
    ;;
  *)
    [ -f "$SOURCE" ] || fail "找不到本地引擎：$SOURCE"
    cp "$SOURCE" "$TMP" || fail "复制本地引擎失败。"
    ;;
esac

verify_engine "$TMP"
PROBE="$BASE/.probe"
if ! BARISTORE_HOME="$PROBE" "$TMP" --version >/dev/null 2>&1; then
  fail "当前 RootShell 无法运行此 WASM。App Store 1.0.17-184 起已移除 WASM Runtime；请使用仍保留该能力的构建。旧引擎未改动。"
fi

HAD_ENGINE=0
if [ -f "$ENGINE" ]; then
  HAD_ENGINE=1
  cp "$ENGINE" "$BACKUP" || fail "备份旧引擎失败，未替换。"
fi
if ! mv -f "$TMP" "$ENGINE"; then
  if [ "$HAD_ENGINE" = "1" ]; then
    cp "$BACKUP" "$ENGINE" || fail "替换失败，且旧引擎恢复也失败。备份：$BACKUP"
    fail "替换失败，已恢复旧引擎。"
  fi
  fail "替换失败，未安装新引擎。"
fi
if ! chmod +x "$ENGINE"; then
  if [ "$HAD_ENGINE" = "1" ]; then
    cp "$BACKUP" "$ENGINE" || fail "授权失败，且旧引擎恢复也失败。备份：$BACKUP"
    fail "引擎授权失败，已恢复旧引擎。"
  fi
  rm -f "$ENGINE" || fail "引擎授权失败，且新引擎清理也失败：$ENGINE"
  fail "引擎授权失败，已移除未安装完成的新引擎。"
fi

echo "引擎 $BUILD 已校验并安装。"
echo "Apple ID 凭据与测试状态只写入："
echo "$BASE"
BARISTORE_HOME="$STATE"
export BARISTORE_HOME
exec "$ENGINE"
