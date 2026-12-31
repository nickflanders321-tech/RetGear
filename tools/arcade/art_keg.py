#!/usr/bin/env python3
"""The flame and the smoke on a dungeon Mythic's card (ArcadeMythicPlus.lua), all drawn here (once the powder keg's,
which dungeon packs wore until 1.109):
  Flame       a flame (32x64)
  Smoke       a puff of smoke (128x128, tinted in game)
Run: python3 tools/arcade/art_keg.py [preview]"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
import art
from art import S, canvas, noise, save




def radial(w, h, cx, cy):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    return np.sqrt(((xx - cx) / (w / 2)) ** 2 + ((yy - cy) / (h / 2)) ** 2), np.arctan2(yy - cy, xx - cx)


def make_flame():
    w, h = 32 * S * 2, 64 * S * 2
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x = (xx - w / 2) / (w / 2); y = (yy - h * 0.72) / (h * 0.62)
    width = np.where(y < 0, 0.62 * np.clip(1 + y, 0, None) ** 0.8, 0.62 * np.sqrt(np.clip(1 - (y / 0.42) ** 2, 0, 1)))
    r = np.abs(x) / np.maximum(width, 1e-3)
    a = np.nan_to_num(np.clip(1 - r, 0, 1) ** 0.7 * (y > -1))
    core = np.clip(1 - r * 1.6, 0, 1) * np.clip(1 + y * 1.4, 0, 1)
    col = np.dstack([np.full_like(a, 255), 150 + 105 * core, 40 + 200 * core ** 2])
    return Image.fromarray(np.dstack([col, a * 255]).clip(0, 255).astype(np.uint8), "RGBA")



def make_smoke(size=128):
    z = size * S
    out = np.zeros((z, z), np.float32)
    rs = np.random.RandomState(3)
    yy, xx = np.mgrid[0:z, 0:z].astype(np.float32)
    for _ in range(9):
        cx, cy = z / 2 + rs.uniform(-0.18, 0.18) * z, z / 2 + rs.uniform(-0.16, 0.16) * z
        rr = rs.uniform(0.16, 0.26) * z
        out = np.maximum(out, np.exp(-(((xx - cx) ** 2 + (yy - cy) ** 2) / (rr * rr)) * 1.4))
    out *= 0.65 + 0.45 * noise(z, z, 5, 81)
    shade = 0.75 + 0.25 * np.clip(1 - (yy / z), 0, 1)
    a = np.clip(out * 1.15, 0, 1)
    g = 200 * shade
    return Image.fromarray(np.dstack([g, g, g * 0.98, a * 235]).astype(np.uint8), "RGBA")


def main():
    save("Flame", make_flame(), 32, 64)
    save("Smoke", make_smoke(), 128, 128)


if __name__ == "__main__":
    main()
