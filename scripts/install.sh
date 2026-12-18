#!/usr/bin/env bash
# Build and install KBHintZed.app into ~/Applications, then launch it.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${DEST:-$HOME/Applications}"

"$ROOT/scripts/build-app.sh"
mkdir -p "$DEST"
rm -rf "$DEST/KBHintZed.app"
cp -R "$ROOT/build/KBHintZed.app" "$DEST/KBHintZed.app"
echo "installed $DEST/KBHintZed.app"

if [[ "${1:-}" != "--no-launch" ]]; then
  open "$DEST/KBHintZed.app"
fi
