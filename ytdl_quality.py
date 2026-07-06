#!/usr/bin/env python3
import argparse
import sys

from downloader_core import build_options, download_urls, ensure_output_dir


def main() -> int:
    parser = argparse.ArgumentParser(
        description="YouTube downloader with quality control"
    )
    parser.add_argument("urls", nargs="+", help="One or more YouTube URLs")
    parser.add_argument(
        "-q",
        "--quality",
        type=int,
        default=1080,
        help="Max video height in pixels (e.g. 1080, 720)",
    )
    parser.add_argument(
        "-o",
        "--output",
        default="downloads/%(title)s.%(ext)s",
        help="Output template (default: downloads/%%(title)s.%%(ext)s)",
    )
    parser.add_argument("--cookies", default=None, help="Path to cookies.txt")
    args = parser.parse_args()

    ensure_output_dir(args.output)
    options = build_options(
        args.output,
        quality=args.quality,
        cookies=args.cookies,
    )

    try:
        download_urls(args.urls, options)
        return 0
    except Exception as e:
        print(f"Error: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
