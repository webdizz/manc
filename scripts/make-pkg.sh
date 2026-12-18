#!/usr/bin/env bash
# Builds build/manc.app and wraps it in an installer package: build/manc-<version>.pkg
# Installing the package puts manc.app into /Applications.
# Usage: VERSION=0.2.0 ./scripts/make-pkg.sh
#   VERSION defaults to CFBundleShortVersionString in Resources/Info.plist.
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="${VERSION:-$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)}"
IDENTIFIER="com.webdizz.manc"
PKG="build/manc-${VERSION}.pkg"

./scripts/bundle.sh

rm -f "$PKG"
pkgbuild \
  --component build/manc.app \
  --install-location /Applications \
  --identifier "$IDENTIFIER" \
  --version "$VERSION" \
  "$PKG"

shasum -a 256 "$PKG" > "$PKG.sha256"
echo "built $PKG"
