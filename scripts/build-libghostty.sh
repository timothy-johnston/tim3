#!/bin/zsh
set -euo pipefail

GHOSTTY_VERSION=1.4.0
GHOSTTY_SHA256=cb188ac6c3a8278d5fd7bfef15d8c017104c87f638b5560eb38024a71ae0f005
ZIG_VERSION=0.17.0
ZIG_SHA256=b607e9b9234790a008116ae5bdb71c6243b84b9fb42a53a9e70fde41c06c536a

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/vendor-build"
OUT="$ROOT/Vendor"
ZIG_DIR="$WORK/zig-aarch64-macos-$ZIG_VERSION"
SRC_DIR="$WORK/ghostty-$GHOSTTY_VERSION"

export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
export ZIG_GLOBAL_CACHE_DIR="$WORK/zig-global-cache"

mkdir -p "$WORK"

if [[ ! -x "$ZIG_DIR/zig" ]]; then
    curl -fL -o "$WORK/zig.tar.xz" "https://ziglang.org/download/$ZIG_VERSION/zig-aarch64-macos-$ZIG_VERSION.tar.xz"
    echo "$ZIG_SHA256  $WORK/zig.tar.xz" | shasum -a 256 -c
    tar -xJf "$WORK/zig.tar.xz" -C "$WORK"
    rm "$WORK/zig.tar.xz"
fi

if [[ ! -d "$SRC_DIR" ]]; then
    curl -fL -o "$WORK/ghostty.tar.gz" "https://release.files.ghostty.org/$GHOSTTY_VERSION/ghostty-$GHOSTTY_VERSION.tar.gz"
    echo "$GHOSTTY_SHA256  $WORK/ghostty.tar.gz" | shasum -a 256 -c
    tar -xzf "$WORK/ghostty.tar.gz" -C "$WORK"
    rm "$WORK/ghostty.tar.gz"
fi

cd "$SRC_DIR"
"$ZIG_DIR/zig" build \
    -Doptimize=ReleaseFast \
    -Demit-xcframework=true \
    -Demit-macos-app=false \
    -Dxcframework-target=native \
    -Demit-docs=false \
    -Di18n=false \
    -Dsentry=false

rm -rf "$OUT"
mkdir -p "$OUT/ghostty-resources"
cp -R "$SRC_DIR/macos/GhosttyKit.xcframework" "$OUT/"
cp -R "$SRC_DIR/zig-out/share/ghostty" "$OUT/ghostty-resources/ghostty"
cp -R "$SRC_DIR/zig-out/share/terminfo" "$OUT/ghostty-resources/terminfo"
cp "$SRC_DIR/LICENSE" "$OUT/GHOSTTY-LICENSE"
echo "Vendor ready: $OUT"
