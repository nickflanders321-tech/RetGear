#!/usr/bin/env python3
"""What holds a raid pack shut (Waypath+ 1.45), drawn over the pack's front:
  PackChains  two crossed chains, light grey (tinted in game: they glow as the lock heats; 256x512)
  PackLock    the padlock where they cross (64x64)
(A holiday pack's ribbon and bow, and every front, are tools/arcade/art_packfronts.py's.)
All drawn here. Run: python3 tools/arcade/art_packfx.py [preview]"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
import art
from art import S, canvas, mask_rrect, mask_poly, sub, shift, noise, save

W, H = 256 * S, 512 * S


def P(v): return int(v * S)


def link(d, cx, cy, ang, rx, ry, col, width):
    # an oval chain link at an angle
    pts = []
    for k in range(40):
        a = 2 * math.pi * k / 40
        x, y = rx * math.cos(a), ry * math.sin(a)
        pts.append((cx + x * math.cos(ang) - y * math.sin(ang), cy + x * math.sin(ang) + y * math.cos(ang)))
    d.line(pts + [pts[0]], fill=col, width=width)


def make_chains():
    out = canvas(W, H)
    shadow = canvas(W, H); ds = ImageDraw.Draw(shadow)
    d = ImageDraw.Draw(out)
    for (ax, ay, bx, by) in ((P(-10), P(120), P(266), P(400)), (P(-10), P(400), P(266), P(120))):
        ang = math.atan2(by - ay, bx - ax)
        L = math.hypot(bx - ax, by - ay)
        step = P(22)
        for i in range(int(L / step) + 1):
            cx, cy = ax + math.cos(ang) * step * i, ay + math.sin(ang) * step * i
            flat = i % 2 == 1
            link(ds, cx + P(3), cy + P(4), ang, P(15), P(4 if flat else 8), (0, 0, 0, 150), P(5))
            link(d, cx, cy, ang, P(15), P(4 if flat else 8), (232, 232, 238, 255), P(5))
            link(d, cx, cy, ang, P(15), P(4 if flat else 8), (130, 130, 140, 255), P(1))
    shadow = shadow.filter(ImageFilter.GaussianBlur(P(2)))
    shadow.alpha_composite(out)
    return shadow


def make_lock(size=64):
    s = size * S
    out = canvas(s, s); d = ImageDraw.Draw(out)
    c = s / 2
    d.arc((c - s * 0.22, s * 0.06, c + s * 0.22, s * 0.52), 180, 360, fill=(220, 220, 228, 255), width=int(s * 0.08))
    body = (c - s * 0.32, s * 0.36, c + s * 0.32, s * 0.92)
    d.rounded_rectangle(body, radius=int(s * 0.08), fill=(200, 200, 208, 255), outline=(40, 40, 46, 255), width=S * 2)
    d.rounded_rectangle((body[0] + S * 3, body[1] + S * 3, body[2] - S * 3, body[1] + s * 0.12), radius=S * 2, fill=(245, 245, 250, 255))
    d.ellipse((c - s * 0.06, s * 0.56, c + s * 0.06, s * 0.68), fill=(30, 30, 36, 255))
    d.polygon([(c - s * 0.03, s * 0.64), (c + s * 0.03, s * 0.64), (c + s * 0.02, s * 0.8), (c - s * 0.02, s * 0.8)], fill=(30, 30, 36, 255))
    return out


def main():
    save("PackChains", make_chains(), 256, 512)
    save("PackLock", make_lock(), 64, 64)


if __name__ == "__main__":
    main()
