"""The three foil textures the add-on lays over a Prismatic card (ArcadePrismatic.lua): Media/Arcade/PrismRainbow.tga (512x1024,
twice the card each way so the tilt can slide a window over it), PrismGlare.tga (1024x256, one soft streak) and PrismSparkle.tga
(256x512, scattered stars, the card's own proportions).   python3 make_textures.py"""
import os, math, random
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "Media", "Arcade")
def rainbow():
    h, w = 1024, 512
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    t = (x * 0.62 + y * 0.78) / 170.0   # (the sheet is half the size of foil_proto's, so the bands are half as wide)
    rgb = np.stack([0.5 + 0.5 * np.sin(2 * math.pi * (t + k / 3.0)) for k in range(3)], -1) * 255
    ln = (np.sin((x * 0.78 - y * 0.62) / 1.3) > 0.78).astype(np.float32)[..., None]
    rgb = np.clip(rgb * 0.7 + ln * 38, 0, 255)
    return Image.fromarray(np.dstack([rgb, np.full((h, w, 1), 255, np.float32)]).astype(np.uint8), "RGBA")
def glare():
    h, w = 256, 1024
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    d = (x - w / 2) * 0.82 + (y - h / 2) * 0.57
    a = np.clip(np.exp(-(d / 55.0) ** 2) * 0.9 + np.exp(-((d - 150) / 20.0) ** 2) * 0.35, 0, 1) * 255
    return Image.fromarray(np.dstack([np.full((h, w), 255, np.float32)] * 3 + [a]).astype(np.uint8), "RGBA")
def sparkle(seed=4):
    h, w = 512, 256; im = np.zeros((h, w), np.float32); rnd = random.Random(seed)
    for _ in range(26):
        cx, cy, s = rnd.randint(10, w - 10), rnd.randint(10, int(h * 358 / 512) - 10), rnd.choice([3, 4, 5, 7, 9])
        y0, y1, x0, x1 = max(0, cy - 3 * s), min(h, cy + 3 * s + 1), max(0, cx - 3 * s), min(w, cx + 3 * s + 1)
        yy, xx = np.mgrid[y0:y1, x0:x1]; dx, dy = (xx - cx).astype(np.float32), (yy - cy).astype(np.float32)
        core = np.exp(-(dx * dx + dy * dy) / (s * 0.5) ** 2)
        arms = np.exp(-(np.abs(dx) / (s * 0.18)) ** 2) * np.exp(-(np.abs(dy) / (s * 1.4)) ** 2) + np.exp(-(np.abs(dy) / (s * 0.18)) ** 2) * np.exp(-(np.abs(dx) / (s * 1.4)) ** 2)
        im[y0:y1, x0:x1] = np.maximum(im[y0:y1, x0:x1], np.clip(core + arms * 0.9, 0, 1))
    a = (im * 255).astype(np.uint8)
    return Image.fromarray(np.dstack([np.full((h, w), 255, np.uint8)] * 3 + [a]), "RGBA")
for name, im in (("PrismRainbow", rainbow()), ("PrismGlare", glare()), ("PrismSparkle", sparkle())):
    p = os.path.join(OUT, name + ".tga"); im.save(p, compression=None); print("wrote", p, im.size)
