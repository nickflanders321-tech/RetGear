"""Winter Veil card art (ArcadeWinterVeil.lua): three overlays the shape of a card (256 x 512, the card in the top 358 rows),
cut with CardMask so they follow the card's own rounded corners.
  WVEvergreen.tga  the Evergreen frame: holly-green border with gold trim, holly in two corners, a string of lights
  WVCandy.tga      the candy-cane ring of the Winter Veil Holo
  WVFrost.tga      the Frostbound print: an ice ring, frost in the corners and icicles along the top
Run from the repo root:  python3 tools/arcade/art_winterveil.py
"""
import math, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops

W, H, CH = 256, 512, 358
OUT = "Media/Arcade/"
mask = Image.open(OUT + "CardMask.tga").convert("RGBA").getchannel("A")
PAD = 20   # (a filter treats the image's own edge as more card: pad it, so the sides erode like the top)


def shape_ring(thick):
    """the band between the card's outline and the outline pulled in by `thick` pixels"""
    padded = Image.new("L", (W + 2 * PAD, H + 2 * PAD), 0)
    padded.paste(mask, (PAD, PAD))
    inner = padded.filter(ImageFilter.MinFilter(thick * 2 + 1)).crop((PAD, PAD, PAD + W, PAD + H))
    return ImageChops.subtract(mask, inner)


def ring(color, thick, shift=0):
    base = shape_ring(thick + shift)
    if shift:
        base = ImageChops.subtract(base, shape_ring(shift))
    im = Image.new("RGBA", (W, H), color + (0,))
    im.putalpha(base)
    return im


def holly(size=64):
    """three spiky leaves fanned from the lower right, and three berries, on a transparent square (drawn 4x, shrunk)"""
    k = 4
    S = size * k
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    for ang in (-62, -30, 2):
        leaf = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(leaf)
        L, Wd = S * 0.78, S * 0.17
        pts = []
        for t in range(0, 31):                       # a long leaf with a wavy edge
            u = t / 30
            r = Wd * math.sin(math.pi * u) * (1 + 0.28 * math.sin(u * 16))
            pts.append((u * L, r))
        poly = [(x, -r) for x, r in pts] + [(x, r) for x, r in reversed(pts)]
        d.polygon([(x + S * 0.08, y + S * 0.5) for x, y in poly], fill=(47, 154, 88, 255), outline=(20, 80, 46, 255))
        d.line([(S * 0.08, S * 0.5), (S * 0.08 + L, S * 0.5)], fill=(20, 80, 46, 255), width=k)
        leaf = leaf.rotate(ang, center=(S * 0.08, S * 0.5), resample=Image.BICUBIC)
        img.alpha_composite(leaf)
    d = ImageDraw.Draw(img)
    for bx, by in ((0.22, 0.58), (0.34, 0.52), (0.3, 0.68)):
        x, y, r = bx * S, by * S, S * 0.085
        d.ellipse([x - r, y - r, x + r, y + r], fill=(210, 67, 58, 255), outline=(143, 29, 29, 255), width=k)
        d.ellipse([x - r * 0.5, y - r * 0.6, x - r * 0.1, y - r * 0.2], fill=(255, 205, 195, 255))
    return img.resize((size, size), Image.LANCZOS)


def evergreen():
    im = ring((31, 107, 62), 9)
    trim = ring((246, 215, 122), 2, 9)
    im = Image.alpha_composite(im, trim)
    d = ImageDraw.Draw(im)
    cols = [(210, 67, 58), (246, 215, 122), (88, 184, 232)]
    n = 9
    for i in range(n):
        x = 36 + i * (W - 72) / (n - 1)
        c = cols[i % 3]
        for r, a in ((6, 60), (3.6, 120)):
            glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            ImageDraw.Draw(glow).ellipse([x - r, 6 - r, x + r, 6 + r], fill=c + (a,))
            im = Image.alpha_composite(im, glow)
        d = ImageDraw.Draw(im)
        d.ellipse([x - 2.2, 6 - 2.2, x + 2.2, 6 + 2.2], fill=c + (255,))
    h = holly(64)
    # (the corners hold the stat gems, so the sprigs sit where nothing is: top right, and the foot of the picture on the left, clear of the rules)
    im.alpha_composite(h.transpose(Image.FLIP_LEFT_RIGHT), (W - 70, 6))
    im.alpha_composite(h.rotate(-90), (4, 160))
    return im


def candy():
    thick = 9
    stripes = Image.new("RGBA", (W, H), (255, 246, 240, 255))
    d = ImageDraw.Draw(stripes)
    period = 18
    for k in range(-H, W + H, period):
        d.polygon([(k, 0), (k + period / 2, 0), (k + period / 2 + H, H), (k + H, H)], fill=(210, 67, 58, 255))
    ringa = shape_ring(thick)
    stripes.putalpha(ringa)
    edge = ring((120, 30, 28), 1)
    out = Image.alpha_composite(stripes, edge)
    return out


def frost():
    rnd = random.Random(7)
    im = ring((190, 230, 255), 4)
    # frost in the corners: a soft white bloom with crystal branches growing out of it
    bloom = Image.new("L", (W, H), 0)
    bd = ImageDraw.Draw(bloom)
    corners = [(0, 0, 1, 1), (W, 0, -1, 1), (0, CH, 1, -1), (W, CH, -1, -1)]
    for cx, cy, sx, sy in corners:
        bd.ellipse([cx - 46, cy - 46, cx + 46, cy + 46], fill=120)
    bloom = bloom.filter(ImageFilter.GaussianBlur(20))
    layer = Image.new("RGBA", (W, H), (228, 246, 255, 0))
    layer.putalpha(bloom)
    ld = ImageDraw.Draw(layer)
    for cx, cy, sx, sy in corners:
        for b in range(11):
            ang = rnd.uniform(0.05, math.pi / 2 - 0.05)
            ln = rnd.uniform(34, 84)
            x2, y2 = cx + sx * math.cos(ang) * ln, cy + sy * math.sin(ang) * ln
            ld.line([(cx, cy), (x2, y2)], fill=(244, 252, 255, 165), width=2)
            for t in (0.4, 0.68):
                bx, by = cx + (x2 - cx) * t, cy + (y2 - cy) * t
                for s2 in (-1, 1):
                    a2 = ang + s2 * 0.75
                    ld.line([(bx, by), (bx + sx * math.cos(a2) * ln * 0.28, by + sy * math.sin(a2) * ln * 0.28)], fill=(244, 252, 255, 140), width=1)
    layer = layer.filter(ImageFilter.GaussianBlur(0.5))
    # icicles along the top edge
    ic = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    idr = ImageDraw.Draw(ic)
    x = 22
    while x < W - 22:
        wd = rnd.uniform(7, 11)
        ln = rnd.uniform(10, 32)
        idr.polygon([(x - wd / 2, 4), (x + wd / 2, 4), (x, 4 + ln)], fill=(234, 247, 255, 235), outline=(159, 208, 238, 255))
        x += wd + rnd.uniform(5, 24)
    for tl in (layer, ic):
        a = ImageChops.multiply(tl.getchannel("A"), mask)
        tl.putalpha(a)
    out = Image.alpha_composite(layer, ic)
    out = Image.alpha_composite(out, im)
    return out


if __name__ == "__main__":
    for name, fn in (("WVEvergreen", evergreen), ("WVCandy", candy), ("WVFrost", frost)):
        im = fn()
        im.save(OUT + name + ".tga", format="TGA", rle=False)
        print(name, im.size)
