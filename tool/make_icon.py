"""Draws the Hazelwick Pantry launcher icon from BRAND.md colours (primary square, cream bun spiral)."""
import math
from PIL import Image, ImageDraw

PRIMARY = (0x8A, 0x3B, 0x12, 255)
CREAM = (0xFF, 0xF8, 0xEE, 255)
S = 4096  # supersample, downscaled to 1024


def spiral(d, c, r, w):
    d.ellipse([c - r, c - r, c + r, c + r], outline=CREAM, width=w)
    for i in range(0, 2001):
        t = i / 2000
        a = t * 2.6 * 2 * math.pi
        rad = r * 0.68 * t
        x, y = c + math.cos(a) * rad, c + math.sin(a) * rad
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=CREAM)


def make(path, background, radius_frac, glyph_frac):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if background:
        d.rounded_rectangle([0, 0, S - 1, S - 1], radius=int(S * radius_frac), fill=PRIMARY)
    r = S * glyph_frac / 2
    spiral(d, S / 2, r, int(r * 0.15))
    im.resize((1024, 1024), Image.LANCZOS).save(path)


make("assets/icon/icon.png", True, 0.22, 0.56)
make("assets/icon/icon_foreground.png", False, 0, 0.44)
