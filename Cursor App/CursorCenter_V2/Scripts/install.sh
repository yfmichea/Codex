#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_SOURCE="$ROOT_DIR/Build/CursorC.app"
APP_TARGET="/Applications/CursorC.app"

if [[ ! -d "$APP_SOURCE" ]]; then
  "$ROOT_DIR/Scripts/build.sh"
fi

rm -rf "$APP_TARGET"
cp -R "$APP_SOURCE" "$APP_TARGET"

echo "Installed: $APP_TARGET"
echo "Open the app once, then enable 'Start at login' in its preferences."
