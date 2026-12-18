#!/usr/bin/env bash
# Builds Manc in release mode, assembles build/Manc.app, and ad-hoc signs it.
# Usage: ./scripts/bundle.sh [--install]
#   --install  also replaces ~/Applications/Manc.app and launches it.
set -euo pipefail

cd "$(dirname "$0")/.."

INSTALL=0
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

swift build -c release --arch arm64
BIN_DIR="$(swift build -c release --arch arm64 --show-bin-path)"

APP="build/Manc.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp "$BIN_DIR/Manc" "$APP/Contents/MacOS/Manc"

codesign --force --sign - "$APP"
echo "built $APP"

if [ "$INSTALL" -eq 1 ]; then
  pkill -x Manc || true
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/Manc.app"
  cp -R "$APP" "$HOME/Applications/Manc.app"
  open "$HOME/Applications/Manc.app"
  echo "installed ~/Applications/Manc.app"
fi
