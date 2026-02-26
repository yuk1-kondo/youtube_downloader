#!/usr/bin/env python3
import argparse
import sys

from downloader_core import build_options, download_urls, ensure_output_dir


def load_urls(args) -> list[str]:
    urls = list(args.urls)
    if args.urls_file:
        try:
            with open(args.urls_file, "r", encoding="utf-8") as f:
                for line in f:
                    line = line.strip()
                    if line and not line.startswith("#"):
                        urls.append(line)
        except OSError as e:
            raise RuntimeError(f"Failed to read URL file: {e}") from e
    return urls


def main() -> int:
    parser = argparse.ArgumentParser(description="Batch YouTube downloader")
    parser.add_argument("urls", nargs="*", help="YouTube URLs")
    parser.add_argument("-f", "--urls-file", help="Text file with one URL per line")
    parser.add_argument(
        "-o",
        "--output",
        default="downloads/%(title)s.%(ext)s",
        help="Output template (default: downloads/%%(title)s.%%(ext)s)",
    )
    parser.add_argument("--audio-only", action="store_true", help="Extract MP3 only")
    parser.add_argument("--cookies", default=None, help="Path to cookies.txt")
    args = parser.parse_args()

    urls = load_urls(args)
    if not urls:
        print("Error: specify URLs or --urls-file", file=sys.stderr)
        return 1

    ensure_output_dir(args.output)
    options = build_options(
        args.output,
        audio_only=args.audio_only,
        cookies=args.cookies,
    )

    try:
        download_urls(urls, options)
        return 0
    except Exception as e:
        print(f"Error: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
