#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
DIST_DIR="$ROOT_DIR/dist"
APP_NAME="YouTube Download Studio.app"
APP_PATH="$DIST_DIR/$APP_NAME"
VOL_NAME="YouTube Download Studio"
DMG_PATH="$DIST_DIR/YouTube-Download-Studio.dmg"

STAGING_DIR="$BUILD_DIR/dmg-staging"
RW_DMG_PATH="$BUILD_DIR/YouTube-Download-Studio-rw.dmg"
MOUNT_DIR="$BUILD_DIR/dmg-mount"
BG_SWIFT="$ROOT_DIR/generate_dmg_background.swift"
BG_IMAGE="$BUILD_DIR/dmg-background.png"

if [[ ! -d "$APP_PATH" ]]; then
  echo "App not found: $APP_PATH" >&2
  echo "Build first: ./build_app.sh" >&2
  exit 1
fi

mkdir -p "$BUILD_DIR" "$DIST_DIR"
rm -rf "$STAGING_DIR" "$MOUNT_DIR"
rm -f "$DMG_PATH" "$RW_DMG_PATH"

mkdir -p "$STAGING_DIR/.background"
cp -R "$APP_PATH" "$STAGING_DIR/"
ln -s /Applications "$STAGING_DIR/Applications"

swift "$BG_SWIFT" "$BG_IMAGE"
cp "$BG_IMAGE" "$STAGING_DIR/.background/background.png"

hdiutil create \
  -volname "$VOL_NAME" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDRW \
  "$RW_DMG_PATH"

mkdir -p "$MOUNT_DIR"
hdiutil attach "$RW_DMG_PATH" -readwrite -noverify -noautoopen -mountpoint "$MOUNT_DIR" >/dev/null

APPLESCRIPT_FILE="$BUILD_DIR/configure_dmg.scpt"
cat > "$APPLESCRIPT_FILE" <<EOF
on run argv
  set mountPath to item 1 of argv
  set appName to item 2 of argv
  set dmgFolder to POSIX file mountPath as alias
  set bgFile to POSIX file (mountPath & "/.background/background.png") as alias
  tell application "Finder"
    open dmgFolder
    set win to container window of dmgFolder
    set current view of win to icon view
    set toolbar visible of win to false
    set statusbar visible of win to false
    set bounds of win to {160, 120, 1180, 760}

    set opts to the icon view options of win
    set arrangement of opts to not arranged
    set icon size of opts to 140
    set text size of opts to 15
    set background picture of opts to bgFile

    set position of item appName of dmgFolder to {300, 440}
    set position of item "Applications" of dmgFolder to {760, 440}

    update dmgFolder without registering applications
    delay 1
    close win
  end tell
end run
EOF

osascript "$APPLESCRIPT_FILE" "$MOUNT_DIR" "$APP_NAME"

chmod -Rf go-w "$MOUNT_DIR"
sync
if ! hdiutil detach "$MOUNT_DIR" >/dev/null; then
  hdiutil detach "$MOUNT_DIR" -force >/dev/null
fi

hdiutil convert "$RW_DMG_PATH" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH" >/dev/null
rm -f "$RW_DMG_PATH" "$APPLESCRIPT_FILE"
rm -rf "$STAGING_DIR" "$MOUNT_DIR"

echo "Created: $DMG_PATH"
