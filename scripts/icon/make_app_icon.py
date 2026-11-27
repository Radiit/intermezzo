"""
Intermezzos app icon generator (light / dark / tinted, 1024 px).

    python3 scripts/icon/make_app_icon.py intermezzo/Assets.xcassets/AppIcon.appiconset

Design:
- Mascot from intermezzo/intermezzos-app-icon-source.svg, without the temple arms
  (they ran to the icon edge and vanish at 60 pt), scaled to ~63% width and
  optically centered.
- Background: two-tone ordered (Bayer 4x4) dither on large 32 px cells, the app's
  texture language. Large cells keep it a deliberate pattern at small sizes
  instead of moiré.
- Rasterized from signed distance functions with 4x supersampling.
"""

import os
import struct
import sys
import zlib

import numpy as np

N = 1024
SS = 4                     # supersampling factor
K = 0.9                    # mascot scale vs. the 1024 SVG (glasses ≈ 63% of width)
CELL = 32                  # dither cell size in px
BAYER4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + 1 / 32


def hex_rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float64) / 255


# ------------------------------------------------------------------ SDF helpers
def sd_round_box(px, py, cx, cy, hw, hh, r):
    qx = np.abs(px - cx) - (hw - r)
    qy = np.abs(py - cy) - (hh - r)
    outside = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    inside = np.minimum(np.maximum(qx, qy), 0)
    return outside + inside - r


def sd_circle(px, py, cx, cy, r):
    return np.hypot(px - cx, py - cy) - r


def sd_ellipse_approx(px, py, cx, cy, rx, ry):
    k = np.hypot((px - cx) / rx, (py - cy) / ry)
    return (k - 1) * min(rx, ry)


def star_mask(px, py, cx, cy, r):
    # 4-point sparkle: |x|^p + |y|^p <= r^p with p < 1 gives concave arms.
    p = 0.55
    return (np.abs(px - cx) / r) ** p + (np.abs(py - cy) / r) ** p <= 1


# ------------------------------------------------------------------ mascot
def mascot_layers():
    """Returns (white_mask, pupil_mask) in [0,1] at N×N, antialiased."""
    n = N * SS
    ys, xs = np.mgrid[0:n, 0:n].astype(np.float64)
    # Icon px -> SVG units centered on the mascot origin.
    ox, oy = N / 2, N / 2 + 20          # optical center: mouth is heavier than the sparkle
    sx = (xs / SS - ox) / K
    sy = (ys / SS - oy) / K

    white = np.zeros((n, n), dtype=bool)
    # Lens rings (240 box, r62, stroke 40).
    for cx in (-210, 210):
        ring = np.abs(sd_round_box(sx, sy, cx, -10, 120, 120, 62)) - 20
        white |= ring <= 0
    # Bridge.
    white |= sd_round_box(sx, sy, 0, -12, 90, 18, 18) <= 0
    # Eye whites.
    for cx in (-210, 210):
        white |= sd_circle(sx, sy, cx, -10, 58) <= 0
    # Mouth "Oh!" — slightly smaller than the splash so the glasses lead.
    white |= sd_ellipse_approx(sx, sy, 0, 200, 62, 76) <= 0
    # Sparkle, tucked to the upper-right lens corner (reads as "aha").
    white |= star_mask(sx, sy, 355, -238, 70)

    pupil = np.zeros((n, n), dtype=bool)
    for cx in (-210, 210):
        pupil |= sd_circle(sx, sy, cx, -10, 26) <= 0

    def down(m):
        return m.reshape(N, SS, N, SS).mean(axis=(1, 3))

    return down(white), down(pupil)


# ------------------------------------------------------------------ background
def dither_background(dark, lit, falloff=1.25):
    ys, xs = np.mgrid[0:N, 0:N].astype(np.float64)
    # Light enters from the top-left; value 1 there, 0 toward the bottom-right.
    d = np.hypot(xs - N * 0.08, ys - N * 0.0) / (N * 1.25)
    v = np.clip(1 - d, 0, 1) ** falloff
    cy, cx = (ys // CELL).astype(int) % 4, (xs // CELL).astype(int) % 4
    # Threshold per cell (sampled at cell centers so each cell is one flat square).
    vc = v[(ys // CELL * CELL + CELL // 2).astype(int).clip(0, N - 1),
           (xs // CELL * CELL + CELL // 2).astype(int).clip(0, N - 1)]
    on = vc > BAYER4[cy, cx]
    return np.where(on[..., None], lit, dark)


def compose(bg, white, pupil, white_rgb, pupil_rgb):
    img = bg * (1 - white[..., None]) + white_rgb * white[..., None]
    img = img * (1 - pupil[..., None]) + pupil_rgb * pupil[..., None]
    return img


# ------------------------------------------------------------------ PNG writer (RGB8, no deps)
def write_png(path, rgb):
    arr = (np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, _ = arr.shape
    raw = b"".join(b"\x00" + arr[y].tobytes() for y in range(h))

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def main(out_dir):
    white, pupil = mascot_layers()
    W = hex_rgb("FFFFFF")

    variants = {
        # Light: brand violet, lit corner dissolves into deep violet.
        "intermezzos-app-icon-1024.png": (
            dither_background(hex_rgb("3A2E8C"), hex_rgb("6D5BD0")), W, hex_rgb("3F2C9E")),
        # Dark: near-black field, violet only in the dither, so it sits with dark-mode icons.
        "intermezzos-app-icon-1024 1.png": (
            dither_background(hex_rgb("110E22"), hex_rgb("2D2563")), W, hex_rgb("4A3AB0")),
        # Tinted: grayscale; iOS maps luminance to the user's tint.
        "intermezzos-app-icon-1024 2.png": (
            dither_background(hex_rgb("000000"), hex_rgb("2A2A2A")), W, hex_rgb("1A1A1A")),
    }
    for name, (bg, w_rgb, p_rgb) in variants.items():
        write_png(os.path.join(out_dir, name), compose(bg, white, pupil, w_rgb, p_rgb))
        print("wrote", name)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
