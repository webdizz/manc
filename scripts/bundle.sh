#!/usr/bin/env bash
# Builds manc in release mode, assembles build/manc.app, and ad-hoc signs it.
# Usage: ./scripts/bundle.sh [--install]
#   --install  also replaces ~/Applications/manc.app and launches it.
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

APP="build/manc.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp "$BIN_DIR/manc" "$APP/Contents/MacOS/manc"

codesign --force --sign - "$APP"
echo "built $APP"

if [ "$INSTALL" -eq 1 ]; then
  pkill -x manc || true
  pkill -x Manc || true
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/Manc.app"
  rm -rf "$HOME/Applications/manc.app"
  cp -R "$APP" "$HOME/Applications/manc.app"
  open "$HOME/Applications/manc.app"
  echo "installed ~/Applications/manc.app"
fi
