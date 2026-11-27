"""
Widget assets: dither masks + brand glyph, as *template* images.

    python3 scripts/icon/make_widget_assets.py intermezzoWidget/Assets.xcassets

Why template PNGs instead of the app's Metal dither shader: WidgetKit renders
widgets as archived snapshots, so custom `colorEffect` shaders aren't reliable
there. A 1-bit alpha mask tinted with `.foregroundStyle(categoryColor)` gives the
same ordered-dither look, per category, with no shader.

Outputs (each in its own .imageset, rendering intent = template):
- widget_dither_small / _medium / _large : Bayer 8x8 dot field, dense at the
  top-right, dissolving toward the bottom-left (text starts top-left).
- widget_glyph : the mascot's glasses, pupils cut out.
"""

import json
import os
import struct
import sys
import zlib

import numpy as np

BAYER8 = np.array([
    [0, 32, 8, 40, 2, 34, 10, 42], [48, 16, 56, 24, 50, 18, 58, 26],
    [12, 44, 4, 36, 14, 46, 6, 38], [60, 28, 52, 20, 62, 30, 54, 22],
    [3, 35, 11, 43, 1, 33, 9, 41], [51, 19, 59, 27, 49, 17, 57, 25],
    [15, 47, 7, 39, 13, 45, 5, 37], [63, 31, 55, 23, 61, 29, 53, 21],
]) / 64 + 1 / 128

DOT = 6  # px at @3x  -> 2 pt dots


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


def dither_mask(w_pt, h_pt):
    w, h = w_pt * 3, h_pt * 3
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float64)
    # Sample the gradient at each dot's center so every dot is a crisp square.
    cx = (xs // DOT) * DOT + DOT / 2
    cy = (ys // DOT) * DOT + DOT / 2
    # Light source just off the top-right corner; ~70% of the shorter side of reach.
    reach = max(w, h) * 0.95
    d = np.hypot(cx - w * 1.02, cy + h * 0.05) / reach
    v = np.clip(1 - d, 0, 1) ** 1.35 * 0.9
    t = BAYER8[(ys // DOT).astype(int) % 8, (xs // DOT).astype(int) % 8]
    return (v > t).astype(np.float64)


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
    sizes = {"small": (170, 170), "medium": (364, 170), "large": (364, 382)}
    for name, (w, h) in sizes.items():
        imageset(root, f"widget_dither_{name}", lambda p, w=w, h=h: write_rgba(p, dither_mask(w, h)))
        print("wrote", name)
    imageset(root, "widget_glyph", lambda p: write_rgba(p, glyph()))
    print("wrote glyph")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
