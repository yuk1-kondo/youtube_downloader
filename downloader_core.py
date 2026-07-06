#!/usr/bin/env python3
from __future__ import annotations

import os
from pathlib import Path
from shutil import which
from typing import Iterable

from yt_dlp import YoutubeDL


def ensure_output_dir(output_template: str) -> None:
    target = Path(output_template)
    directory = target.parent if target.suffix else target
    directory.mkdir(parents=True, exist_ok=True)


def _resolve_binary(name: str) -> str | None:
    found = which(name)
    if found:
        return found

    candidates = [
        f"/opt/homebrew/bin/{name}",
        f"/usr/local/bin/{name}",
        f"/opt/local/bin/{name}",
    ]
    for candidate in candidates:
        if os.path.isfile(candidate) and os.access(candidate, os.X_OK):
            return candidate
    return None


def detect_ffmpeg() -> tuple[str | None, str | None]:
    return _resolve_binary("ffmpeg"), _resolve_binary("ffprobe")


def has_ffmpeg() -> bool:
    ffmpeg_bin, ffprobe_bin = detect_ffmpeg()
    return ffmpeg_bin is not None and ffprobe_bin is not None


def has_js_runtime() -> bool:
    return _resolve_binary("deno") is not None or _resolve_binary("node") is not None


def build_options(
    output_template: str,
    *,
    audio_only: bool = False,
    quality: int | None = None,
    cookies: str | None = None,
    logger=None,
    progress_hooks=None,
) -> dict:
    ffmpeg_bin, ffprobe_bin = detect_ffmpeg()
    ffmpeg_available = ffmpeg_bin is not None and ffprobe_bin is not None

    opts = {
        "outtmpl": output_template,
        "noplaylist": True,
        "quiet": False,
    }

    if logger is not None:
        opts["logger"] = logger
    if progress_hooks is not None:
        opts["progress_hooks"] = progress_hooks
    if ffmpeg_bin is not None:
        opts["ffmpeg_location"] = str(Path(ffmpeg_bin).parent)

    if audio_only:
        if ffmpeg_available:
            opts.update(
                {
                    "format": "bestaudio/best",
                    "postprocessors": [
                        {
                            "key": "FFmpegExtractAudio",
                            "preferredcodec": "mp3",
                            "preferredquality": "192",
                        }
                    ],
                }
            )
        else:
            if logger is not None:
                logger.warning(
                    "ffmpeg is not installed; audio-only mode will download source audio without MP3 conversion"
                )
            opts["format"] = "bestaudio[ext=m4a]/bestaudio/best"
    else:
        if ffmpeg_available:
            if quality is None:
                opts["format"] = "bv*+ba/b"
            else:
                opts["format"] = (
                    f"bestvideo[height<={quality}][ext=mp4]+bestaudio[ext=m4a]/best[height<={quality}][ext=mp4]/best[height<={quality}]/best"
                )
            opts["merge_output_format"] = "mp4"
        else:
            if logger is not None:
                logger.warning(
                    "ffmpeg is not installed; downloading single-file format only (no video+audio merge)"
                )
            if quality is None:
                opts["format"] = "best[ext=mp4]/best"
            else:
                opts["format"] = (
                    f"best[height<={quality}][ext=mp4]/best[height<={quality}]/best"
                )

    if cookies:
        opts["cookiefile"] = cookies

    return opts


def download_urls(urls: Iterable[str], options: dict) -> None:
    normalized = [u.strip() for u in urls if u and u.strip()]
    if not normalized:
        raise ValueError("No valid URL was provided")
    with YoutubeDL(options) as ydl:
        ydl.download(normalized)
