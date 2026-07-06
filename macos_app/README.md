# Native macOS App

## Build

```bash
cd /Users/yuki/youtube_downloader/macos_app
chmod +x build_app.sh notarize_app.sh
./build_app.sh
```

`build_app.sh` bundles portable `yt-dlp`, `ffmpeg`, and `ffprobe` into the app (`Contents/Resources/bin`).
If your local `yt-dlp` is a Python wrapper script (common with Homebrew/pip), the build script automatically fetches the portable `yt-dlp_macos` release binary so distributed apps work on other Macs.
`ffmpeg` and `ffprobe` are always fetched as static release builds for both `arm64` (Apple Silicon) and `amd64` (Intel). Homebrew-linked binaries are not bundled because they break on other Macs.
If you want explicit paths for portable local binaries, you can set:

```bash
YTDLP_PATH=/path/to/yt-dlp FFMPEG_PATH=/path/to/ffmpeg FFPROBE_PATH=/path/to/ffprobe ./build_app.sh
```

Output:

- `/Users/yuki/youtube_downloader/macos_app/dist/YouTube Download Studio.app`

## Build and install to Applications

```bash
./build_app.sh --install
```

If `/Applications` is not writable, it installs to `~/Applications`.

## Sign with Developer ID certificate

```bash
./build_app.sh --sign "Developer ID Application: YOUR NAME (TEAMID)"
```

## Notarize (after Developer ID signing)

1. Store notary credentials one time:

```bash
xcrun notarytool store-credentials AC_NOTARY --apple-id <APPLE_ID> --team-id <TEAM_ID> --password <APP_SPECIFIC_PASSWORD>
```

2. Submit and staple:

```bash
export NOTARY_PROFILE=AC_NOTARY
./notarize_app.sh
```

## Launch

```bash
open "/Users/yuki/youtube_downloader/macos_app/dist/YouTube Download Studio.app"
```

## Startup dependency auto-update

On launch, the app now checks for newer `yt-dlp`, `ffmpeg`, and `ffprobe` and updates them in:

- `~/Library/Application Support/YouTubeDownloadStudio/bin`
- `~/Library/Application Support/YouTubeDownloadStudio/bin/arm64` or `.../bin/amd64` for ffmpeg/ffprobe

This avoids modifying the signed app bundle directly. The check runs at most once every 6 hours.
If ffmpeg is missing or broken, the app tries to download portable binaries immediately on launch.
If the network is unavailable, the app keeps using bundled binaries (or runnable system binaries) and continues working.

## Package DMG (local distribution)

```bash
cd /Users/yuki/youtube_downloader/macos_app
chmod +x package_dmg.sh
./package_dmg.sh
```

The DMG now includes:

- Drag-and-drop layout (`App -> Applications`)
- Custom Finder window size, icon placement, and text size
- A generated liquid-glass style background image

Output:

- `/Users/yuki/youtube_downloader/macos_app/dist/YouTube-Download-Studio.dmg`
