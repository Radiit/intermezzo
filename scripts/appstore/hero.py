"""Composes the first App Store screenshot: a fan of collectible fact cards cut
from simulator frames of the pack reveal, under a caption.

usage: python3 hero.py <caption.png> <out.png> center.png left.png right.png [farleft.png farright.png]
"""
import sys
from PIL import Image, ImageDraw, ImageFilter
from compose import W, H, background

BOX = (225, 806, 1095, 2066)  # the revealed card on a 1320x2868 screen
RADIUS = 72


def card(path):
    img = Image.open(path).convert("RGBA").crop(BOX)
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.width - 1, img.height - 1), RADIUS, fill=255)
    img.putalpha(mask)
    return img


def place(canvas, img, scale, angle, cx, cy, shadow=150):
    img = img.resize((int(img.width * scale), int(img.height * scale)), Image.LANCZOS)
    img = img.rotate(angle, resample=Image.BICUBIC, expand=True)
    x, y = int(cx - img.width / 2), int(cy - img.height / 2)
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    a = img.getchannel("A").point(lambda v: shadow if v > 0 else 0)
    sh.paste(Image.new("RGBA", img.size, (15, 5, 50, 255)), (x, y + 40), a)
    canvas = Image.alpha_composite(canvas, sh.filter(ImageFilter.GaussianBlur(45)))
    canvas.alpha_composite(img, (max(x, 0), max(y, 0)), (max(-x, 0), max(-y, 0)))
    return canvas


def main():
    cap, out, *cards = sys.argv[1:]
    canvas = background()
    caption = Image.open(cap).convert("RGBA")
    canvas.alpha_composite(caption, (0, 190))
    top = 190 + caption.height
    # A hand of cards: each turned about a pivot below the screen, the center card on top.
    import math
    imgs = [card(p) for p in cards]
    order = [3, 1, 0, 2, 4][:len(imgs)] if len(imgs) >= 5 else [1, 0, 2]
    angles = {3: -30, 1: -15, 0: 0, 2: 15, 4: 30}
    d = 1150
    px, py = W / 2, top + 960 + d
    for i in sorted(order, key=lambda k: -abs(angles[k])):
        a = math.radians(angles[i])
        cx, cy = px + d * math.sin(a), py - d * math.cos(a)
        canvas = place(canvas, imgs[i], 0.84 if i else 0.92, -angles[i], cx, cy, shadow=190 if i == 0 else 150)
    canvas.convert("RGB").save(out, optimize=True)
    print(out)


if __name__ == "__main__":
    main()
