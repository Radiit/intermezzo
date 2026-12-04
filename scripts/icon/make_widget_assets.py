"""
Widget asset: the brand glyph, as a *template* image.

    python3 scripts/icon/make_widget_assets.py intermezzoWidget/Assets.xcassets

Output (its own .imageset, rendering intent = template):
- widget_glyph : the mascot's glasses, pupils cut out.
"""

import json
import os
import struct
import sys
import zlib

import numpy as np


def write_rgba(path, alpha):
    a = (np.clip(alpha, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w = a.shape
    rgba = np.dstack([np.full_like(a, 255)] * 3 + [a])
    raw = b"".join(b"\x00" + rgba[y].tobytes() for y in range(h))

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def imageset(root, name, png_writer):
    d = os.path.join(root, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    png_writer(os.path.join(d, f"{name}.png"))
    with open(os.path.join(d, "Contents.json"), "w") as f:
        json.dump({
            "images": [{"filename": f"{name}.png", "idiom": "universal", "scale": "3x"}],
            "info": {"author": "xcode", "version": 1},
            "properties": {"template-rendering-intent": "template"},
        }, f, indent=2)


def glyph():
    ss = 4
    w, h = 150 * ss, 60 * ss
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float64)
    k = w / 760                                # SVG units across: rings span -350..350 (+margin)
    sx = (xs - w / 2) / k
    sy = (ys - h / 2) / k

    def round_box(cx, cy, hw, hh, r):
        qx = np.abs(sx - cx) - (hw - r)
        qy = np.abs(sy - cy) - (hh - r)
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r

    m = np.zeros((h, w), dtype=bool)
    for cx in (-210, 210):
        m |= np.abs(round_box(cx, 0, 120, 120, 62)) - 22 <= 0      # slightly heavier stroke for small size
        m |= np.hypot(sx - cx, sy) <= 58
        m &= ~(np.hypot(sx - cx, sy) <= 28)                         # pupil cut-out
    m |= round_box(0, -2, 92, 20, 20) <= 0
    return m.reshape(60, ss, 150, ss).mean(axis=(1, 3))


def main(root):
    imageset(root, "widget_glyph", lambda p: write_rgba(p, glyph()))
    print("wrote glyph")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
