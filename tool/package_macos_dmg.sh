#!/usr/bin/env bash
set -euo pipefail

# Package a built macOS .app bundle into a styled DMG using create-dmg.
# Usage: tool/package_macos_dmg.sh <volname> [app_path] [dmg_path]

if [[ $# -lt 1 || $# -gt 3 ]]; then
  echo "Usage: $0 <volname> [app_path] [dmg_path]" >&2
  exit 1
fi

VOLNAME="$1"
VOLNAME_LOWER="$(printf '%s' "$VOLNAME" | tr '[:upper:]' '[:lower:]')"
RELEASE_DIR="build/macos/Build/Products/Release"
APP_PATH="${2:-$RELEASE_DIR/${VOLNAME}.app}"
DMG_PATH="${3:-$RELEASE_DIR/${VOLNAME_LOWER}-macos-universal.dmg}"

if [[ ! -d "$APP_PATH" ]]; then
  echo "Error: App bundle not found at $APP_PATH" >&2
  exit 1
fi

if ! command -v create-dmg >/dev/null 2>&1; then
  echo "Error: create-dmg is not installed. Run: brew install create-dmg" >&2
  exit 1
fi

APP_NAME="$(basename "$APP_PATH")"
STAGING_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGING_DIR"' EXIT

# Stage only the .app bundle so create-dmg neither flattens Contents/ nor packs build intermediates.
ditto "$APP_PATH" "$STAGING_DIR/$APP_NAME"
mkdir -p "$(dirname "$DMG_PATH")"
rm -f "$DMG_PATH"

VOLICON_ARGS=()
ICON_PATH="$(find "$APP_PATH/Contents/Resources" -maxdepth 1 -name 'AppIcon*.icns' 2>/dev/null | head -n 1 || true)"
if [[ -n "$ICON_PATH" && -f "$ICON_PATH" ]]; then
  VOLICON_ARGS=(--volicon "$ICON_PATH")
fi

create-dmg \
  --volname "$VOLNAME" \
  "${VOLICON_ARGS[@]}" \
  --window-pos 200 120 \
  --window-size 600 400 \
  --icon-size 100 \
  --icon "$APP_NAME" 150 150 \
  --app-drop-link 450 150 \
  "$DMG_PATH" \
  "$STAGING_DIR"
