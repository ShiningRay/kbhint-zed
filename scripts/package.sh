#!/usr/bin/env bash
# Build a release zip for GitHub Releases (or a Homebrew cask).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${VERSION:-0.1.0}"
DIST="$ROOT/dist"

SIGN_IDENTITY="${SIGN_IDENTITY:-}" CONFIG=release "$ROOT/scripts/build-app.sh"
mkdir -p "$DIST"
rm -f "$DIST/kbhint-zed-$VERSION-macos.zip" "$DIST/kbhint-zed-$VERSION-macos.zip.sha256"
ditto -c -k --sequesterRsrc --keepParent "$ROOT/build/KBHintZed.app" "$DIST/kbhint-zed-$VERSION-macos.zip"
shasum -a 256 "$DIST/kbhint-zed-$VERSION-macos.zip" | tee "$DIST/kbhint-zed-$VERSION-macos.zip.sha256"
echo "packaged $DIST/kbhint-zed-$VERSION-macos.zip"
