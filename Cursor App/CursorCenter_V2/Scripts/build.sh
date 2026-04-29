#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$ROOT_DIR/Build/CursorC.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
MODULE_CACHE_DIR="$ROOT_DIR/Build/ModuleCache"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$MODULE_CACHE_DIR"

swiftc \
  -module-cache-path "$MODULE_CACHE_DIR" \
  "$ROOT_DIR/Sources/main.swift" \
  "$ROOT_DIR/Sources/AppDelegate.swift" \
  -o "$MACOS_DIR/CursorCenter" \
  -framework AppKit \
  -framework Carbon \
  -framework CoreGraphics

cp "$ROOT_DIR/Info.plist" "$CONTENTS_DIR/Info.plist"
if [[ -f "$ROOT_DIR/Resources/CursorCenter.icns" ]]; then
  cp "$ROOT_DIR/Resources/CursorCenter.icns" "$RESOURCES_DIR/CursorCenter.icns"
else
  echo "Icon not found: $ROOT_DIR/Resources/CursorCenter.icns"
  echo "Build will continue with the default macOS app icon."
fi
chmod +x "$MACOS_DIR/CursorCenter"

echo "Built: $APP_DIR"
