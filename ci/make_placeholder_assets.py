#!/usr/bin/env python3
"""
Generate minimal placeholder PNG assets for Godot Android export.

Produces icon.png (192×192) and splash.png (1080×1920) using only the
Python standard library — no Pillow or ImageMagick required.

Real assets committed to the repo are left untouched (script skips
any file that already exists).

Usage:
    python3 ci/make_placeholder_assets.py <assets_dir>
"""

import os
import struct
import sys
import zlib


def _encode_png(width: int, height: int, r: int, g: int, b: int) -> bytes:
    """Create a solid-colour 24-bit PNG without any external dependency."""

    def chunk(tag: bytes, data: bytes) -> bytes:
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    signature = b"\x89PNG\r\n\x1a\n"

    # IHDR: width, height, bit-depth=8, colour-type=2 (RGB), compress=0, filter=0, interlace=0
    ihdr = chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))

    # Raw scanlines: filter byte (0 = None) + RGB pixels
    row = b"\x00" + bytes([r, g, b]) * width
    raw = row * height
    idat = chunk(b"IDAT", zlib.compress(raw, 9))

    iend = chunk(b"IEND", b"")

    return signature + ihdr + idat + iend


ASSETS = [
    # (filename, width, height, R, G, B)
    ("icon.png", 192, 192, 44, 95, 138),      # mountain-blue icon
    ("splash.png", 1080, 1920, 13, 25, 41),   # deep navy splash
]


def main(assets_dir: str) -> None:
    os.makedirs(assets_dir, exist_ok=True)

    for filename, w, h, r, g, b in ASSETS:
        dest = os.path.join(assets_dir, filename)
        if os.path.exists(dest):
            print(f"  skip  {dest}  (already exists)")
            continue
        png = _encode_png(w, h, r, g, b)
        with open(dest, "wb") as f:
            f.write(png)
        print(f"  created  {dest}  ({w}×{h} #{r:02x}{g:02x}{b:02x})")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__)
        sys.exit(1)
    main(sys.argv[1])
