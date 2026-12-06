"""Composes captioned App Store screenshots (6.9 inch, 1320x2868) from raw
simulator screens and caption PNGs made by captions.py.

usage: python3 compose.py <captions dir> <out dir> name=raw.png ...
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

W, H = 1320, 2868
TOP, BOTTOM = (0x6D, 0x5B, 0xD0), (0x3F, 0x2C, 0x9E)
SCALE, RADIUS = 0.80, 150


def background():
    grad = Image.linear_gradient("L").resize((W, H))
    img = Image.composite(Image.new("RGB", (W, H), BOTTOM), Image.new("RGB", (W, H), TOP), grad)
    glow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(glow).ellipse((-200, -500, W + 200, 700), fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(160))
    return Image.composite(Image.new("RGB", (W, H), (0x9A, 0x8B, 0xF0)), img, glow).convert("RGBA")


def compose(caption, raw):
    canvas = background()
    cap = Image.open(caption).convert("RGBA")
    canvas.alpha_composite(cap, (0, 190))
    shot = Image.open(raw).convert("RGB")
    sw, sh = int(shot.width * SCALE), int(shot.height * SCALE)
    r = int(RADIUS * SCALE)
    shot = shot.resize((sw, sh), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw, sh), r, fill=255)
    shot.putalpha(mask)
    sx, sy = (W - sw) // 2, max(190 + cap.height + 50, 560)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle((sx, sy + 30, sx + sw, sy + sh + 30), r, fill=(20, 10, 60, 150))
    canvas = Image.alpha_composite(canvas, layer.filter(ImageFilter.GaussianBlur(40)))
    rim = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle((sx - 10, sy - 10, sx + sw + 10, sy + sh + 10), r + 10, fill=(255, 255, 255, 60))
    canvas = Image.alpha_composite(canvas, rim)
    canvas.alpha_composite(shot, (sx, sy))
    return canvas.convert("RGB")


def main():
    captions, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for pair in sys.argv[3:]:
        name, raw = pair.split("=", 1)
        img = compose(captions / f"{name}.png", raw)
        assert img.size == (W, H)
        img.save(out / f"{name}.png", optimize=True)
        print(out / f"{name}.png")


if __name__ == "__main__":
    main()
