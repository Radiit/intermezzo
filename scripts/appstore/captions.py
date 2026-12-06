"""Renders the App Store screenshot captions as transparent PNGs, 1320 px wide,
in New York Bold (macOS), white with an optional gold phrase.

usage: python3 captions.py <out dir> [font path]
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

W = 1320
GOLD = (0xF5, 0xC4, 0x51, 255)
CAPTIONS = [
    ("01-open", ["A new fact to open", "every day"], None),
    ("02-question", ["Guess first,", "then find out"], None),
    ("03-gold", ["Five days in a week,", "one gold card"], "gold card"),
    ("04-collection", ["Build your own", "collection"], None),
    ("05-rewind", ["Missed a day?", "Rewind it"], "Rewind it"),
    ("06-sources", ["Sources you can", "check yourself"], None),
]


def load(path, size):
    font = ImageFont.truetype(path, size)
    try:
        font.set_variation_by_name("Bold")
    except Exception:  # not a variable font, or no style of that name
        pass
    return font


def render(lines, highlight, path):
    size = 118
    probe = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    font = load(path, size)
    while max(probe.textlength(l, font=font) for l in lines) > W - 150:
        size -= 4
        font = load(path, size)
    step = int(size * 1.18)
    img = Image.new("RGBA", (W, step * len(lines) + int(size * 0.4)), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    for i, line in enumerate(lines):
        x = (W - draw.textlength(line, font=font)) / 2
        parts = [(line, (255, 255, 255, 255))]
        if highlight and highlight in line:
            before, after = line.split(highlight, 1)
            parts = [(before, (255, 255, 255, 255)), (highlight, GOLD), (after, (255, 255, 255, 255))]
        for part, color in parts:
            draw.text((x, i * step), part, font=font, fill=color)
            x += draw.textlength(part, font=font)
    return img


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    path = sys.argv[2] if len(sys.argv) > 2 else "/System/Library/Fonts/NewYork.ttf"
    for name, lines, highlight in CAPTIONS:
        render(lines, highlight, path).save(out / f"{name}.png")
        print(name)


if __name__ == "__main__":
    main()
