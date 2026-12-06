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
    cy = top + (H - top) // 2 - 110
    imgs = [card(p) for p in cards]
    if len(imgs) >= 5:
        canvas = place(canvas, imgs[3], 0.66, 22, 200, cy + 230)
        canvas = place(canvas, imgs[4], 0.66, -22, W - 200, cy + 230)
    canvas = place(canvas, imgs[1], 0.8, 11, 340, cy + 110)
    canvas = place(canvas, imgs[2], 0.8, -11, W - 340, cy + 110)
    canvas = place(canvas, imgs[0], 1.08, 0, W / 2, cy, shadow=190)
    canvas.convert("RGB").save(out, optimize=True)
    print(out)


if __name__ == "__main__":
    main()
