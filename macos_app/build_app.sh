#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="YouTube Download Studio"
EXECUTABLE_NAME="YouTubeDownloadStudio"
BUILD_DIR="$ROOT_DIR/build"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/${APP_NAME}.app"
BIN_PATH="$APP_DIR/Contents/MacOS/${EXECUTABLE_NAME}"
PLIST_PATH="$APP_DIR/Contents/Info.plist"
RESOURCES_DIR="$APP_DIR/Contents/Resources"
BUNDLED_BIN_DIR="$RESOURCES_DIR/bin"
SRC_PATH="$ROOT_DIR/YouTubeDownloaderNative.swift"
ICON_SWIFT="$ROOT_DIR/generate_icon.swift"
ICON_PNG="$BUILD_DIR/AppIcon-1024.png"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
ICON_ICNS="$RESOURCES_DIR/AppIcon.icns"

INSTALL_TO_APPLICATIONS=0
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --install)
      INSTALL_TO_APPLICATIONS=1
      shift
      ;;
    --sign)
      SIGN_IDENTITY="$2"
      shift 2
      ;;
    *)
      echo "Unknown argument: $1" >&2
      echo "Usage: ./build_app.sh [--install] [--sign \"Developer ID Application: ...\"]" >&2
      exit 1
      ;;
  esac
done

mkdir -p "$BUILD_DIR" "$DIST_DIR"
rm -rf "$APP_DIR" "$ICONSET_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$RESOURCES_DIR" "$ICONSET_DIR" "$BUNDLED_BIN_DIR"

SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"

swift "$ICON_SWIFT" "$ICON_PNG"

YTDLP_SOURCE="${YTDLP_PATH:-$(command -v yt-dlp || true)}"
FFMPEG_SOURCE="${FFMPEG_PATH:-$(command -v ffmpeg || true)}"
FFPROBE_SOURCE="${FFPROBE_PATH:-$(command -v ffprobe || true)}"
FFMPEG_RELEASE_BASE="${FFMPEG_RELEASE_BASE:-https://ffmpeg.martin-riedl.de/redirect/latest/macos}"

is_macho_binary() {
  local target="$1"
  local info
  info="$(file "$target")"
  [[ "$info" == *"Mach-O"* ]]
}

verify_runnable() {
  local bin="$1"
  [[ -n "$bin" && -x "$bin" ]] || return 1
  if "$bin" -version >/dev/null 2>&1; then
    return 0
  fi
  "$bin" --version >/dev/null 2>&1
}

is_portable_binary() {
  local bin="$1"
  verify_runnable "$bin" || return 1
  ! otool -L "$bin" 2>/dev/null | grep -qE '/opt/homebrew/Cellar|/usr/local/Cellar'
}

fetch_portable_ffmpeg_pair() {
  local arch="$1"
  local dest_dir="$2"
  local ffmpeg_zip="$BUILD_DIR/ffmpeg-${arch}.zip"
  local ffprobe_zip="$BUILD_DIR/ffprobe-${arch}.zip"
  local work_dir="$BUILD_DIR/ffmpeg-${arch}"

  mkdir -p "$dest_dir" "$work_dir"
  rm -f "$ffmpeg_zip" "$ffprobe_zip"
  rm -rf "$work_dir"/*
  mkdir -p "$work_dir"

  echo "Fetching portable ffmpeg/ffprobe for ${arch}..."
  curl -fL --silent --show-error "${FFMPEG_RELEASE_BASE}/${arch}/release/ffmpeg.zip" -o "$ffmpeg_zip"
  curl -fL --silent --show-error "${FFMPEG_RELEASE_BASE}/${arch}/release/ffprobe.zip" -o "$ffprobe_zip"
  ditto -x -k "$ffmpeg_zip" "$work_dir"
  ditto -x -k "$ffprobe_zip" "$work_dir"

  [[ -x "$work_dir/ffmpeg" && -x "$work_dir/ffprobe" ]] || {
    echo "Error: ffmpeg/ffprobe not found in ${arch} archive." >&2
    return 1
  }
  verify_runnable "$work_dir/ffmpeg" || {
    echo "Error: downloaded ffmpeg (${arch}) is not runnable." >&2
    return 1
  }
  verify_runnable "$work_dir/ffprobe" || {
    echo "Error: downloaded ffprobe (${arch}) is not runnable." >&2
    return 1
  }

  cp "$work_dir/ffmpeg" "$dest_dir/ffmpeg"
  cp "$work_dir/ffprobe" "$dest_dir/ffprobe"
  chmod +x "$dest_dir/ffmpeg" "$dest_dir/ffprobe"
  echo "Bundled: ffmpeg/ffprobe (${arch}, portable release)"
}

if [[ -n "$YTDLP_SOURCE" && -x "$YTDLP_SOURCE" ]] && is_macho_binary "$YTDLP_SOURCE"; then
  cp "$YTDLP_SOURCE" "$BUNDLED_BIN_DIR/yt-dlp"
  chmod +x "$BUNDLED_BIN_DIR/yt-dlp"
  echo "Bundled: yt-dlp (local binary)"
else
  YTDLP_FALLBACK="$BUILD_DIR/yt-dlp_macos"
  echo "Fetching portable yt-dlp binary for distribution..."
  if curl -fL --silent --show-error "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos" -o "$YTDLP_FALLBACK"; then
    chmod +x "$YTDLP_FALLBACK"
    cp "$YTDLP_FALLBACK" "$BUNDLED_BIN_DIR/yt-dlp"
    chmod +x "$BUNDLED_BIN_DIR/yt-dlp"
    echo "Bundled: yt-dlp (portable release binary)"
  else
    echo "Warning: could not bundle yt-dlp. App will require user install." >&2
  fi
fi

if [[ -n "$FFMPEG_SOURCE" && -x "$FFMPEG_SOURCE" && -n "$FFPROBE_SOURCE" && -x "$FFPROBE_SOURCE" ]] \
  && is_portable_binary "$FFMPEG_SOURCE" && is_portable_binary "$FFPROBE_SOURCE"; then
  mkdir -p "$BUNDLED_BIN_DIR/arm64" "$BUNDLED_BIN_DIR/amd64"
  for arch in arm64 amd64; do
    cp "$FFMPEG_SOURCE" "$BUNDLED_BIN_DIR/${arch}/ffmpeg"
    cp "$FFPROBE_SOURCE" "$BUNDLED_BIN_DIR/${arch}/ffprobe"
    chmod +x "$BUNDLED_BIN_DIR/${arch}/ffmpeg" "$BUNDLED_BIN_DIR/${arch}/ffprobe"
  done
  echo "Bundled: ffmpeg/ffprobe (portable local binaries for arm64/amd64)"
elif [[ -n "$FFMPEG_SOURCE" && -n "$FFPROBE_SOURCE" ]]; then
  echo "Warning: local ffmpeg/ffprobe depend on Homebrew libraries and were not bundled." >&2
  echo "Warning: fetching portable ffmpeg/ffprobe release builds instead." >&2
  mkdir -p "$BUNDLED_BIN_DIR/arm64" "$BUNDLED_BIN_DIR/amd64"
  fetch_portable_ffmpeg_pair arm64 "$BUNDLED_BIN_DIR/arm64"
  fetch_portable_ffmpeg_pair amd64 "$BUNDLED_BIN_DIR/amd64"
else
  mkdir -p "$BUNDLED_BIN_DIR/arm64" "$BUNDLED_BIN_DIR/amd64"
  fetch_portable_ffmpeg_pair arm64 "$BUNDLED_BIN_DIR/arm64"
  fetch_portable_ffmpeg_pair amd64 "$BUNDLED_BIN_DIR/amd64"
fi

sips -z 16 16 "$ICON_PNG" --out "$ICONSET_DIR/icon_16x16.png" >/dev/null
sips -z 32 32 "$ICON_PNG" --out "$ICONSET_DIR/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "$ICON_PNG" --out "$ICONSET_DIR/icon_32x32.png" >/dev/null
sips -z 64 64 "$ICON_PNG" --out "$ICONSET_DIR/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "$ICON_PNG" --out "$ICONSET_DIR/icon_128x128.png" >/dev/null
sips -z 256 256 "$ICON_PNG" --out "$ICONSET_DIR/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "$ICON_PNG" --out "$ICONSET_DIR/icon_256x256.png" >/dev/null
sips -z 512 512 "$ICON_PNG" --out "$ICONSET_DIR/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "$ICON_PNG" --out "$ICONSET_DIR/icon_512x512.png" >/dev/null
cp "$ICON_PNG" "$ICONSET_DIR/icon_512x512@2x.png"

iconutil -c icns "$ICONSET_DIR" -o "$ICON_ICNS"

swiftc \
  -O \
  -parse-as-library \
  -target arm64-apple-macos13.0 \
  -sdk "$SDKROOT" \
  -framework SwiftUI \
  -framework AppKit \
  "$SRC_PATH" \
  -o "$BIN_PATH"

cat > "$PLIST_PATH" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>${EXECUTABLE_NAME}</string>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.yuki.youtube-download-studio</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.3</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

chmod +x "$BIN_PATH"

xattr -cr "$APP_DIR" 2>/dev/null || true

if [[ "$SIGN_IDENTITY" == "-" ]]; then
  codesign --force --deep --sign - "$APP_DIR"
else
  codesign --force --deep --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP_DIR"
fi

if [[ "$INSTALL_TO_APPLICATIONS" -eq 1 ]]; then
  TARGET_DIR="/Applications"
  if [[ ! -w "$TARGET_DIR" ]]; then
    TARGET_DIR="$HOME/Applications"
    mkdir -p "$TARGET_DIR"
  fi
  ditto "$APP_DIR" "$TARGET_DIR/${APP_NAME}.app"
  echo "Installed: $TARGET_DIR/${APP_NAME}.app"
fi

echo "Built: $APP_DIR"
