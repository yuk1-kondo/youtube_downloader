#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_PATH="${1:-$ROOT_DIR/dist/YouTube Download Studio.app}"
ZIP_PATH="$ROOT_DIR/build/YouTube-Download-Studio-notarize.zip"
PROFILE_NAME="${NOTARY_PROFILE:-}"

if [[ -z "$PROFILE_NAME" ]]; then
  echo "Set NOTARY_PROFILE to your notarytool keychain profile name." >&2
  echo "Example: export NOTARY_PROFILE=AC_NOTARY" >&2
  echo "Create it once with:" >&2
  echo "xcrun notarytool store-credentials AC_NOTARY --apple-id <APPLE_ID> --team-id <TEAM_ID> --password <APP_SPECIFIC_PASSWORD>" >&2
  exit 1
fi

if [[ ! -d "$APP_PATH" ]]; then
  echo "App bundle not found: $APP_PATH" >&2
  exit 1
fi

codesign --verify --deep --strict --verbose=2 "$APP_PATH"

rm -f "$ZIP_PATH"
ditto -c -k --keepParent "$APP_PATH" "$ZIP_PATH"

xcrun notarytool submit "$ZIP_PATH" --keychain-profile "$PROFILE_NAME" --wait
xcrun stapler staple "$APP_PATH"
xcrun stapler validate "$APP_PATH"

echo "Notarization complete: $APP_PATH"
