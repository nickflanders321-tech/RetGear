"""The cracks of light on a boss hoard's front (ArcadePackFx.lua): Media/Arcade/PackCracks.blp, 1024 x 512, three cells of 256 x 384
(a pack's front), each the cracks that open next, on black, to be added.
    python3 tools/arcade/art_packcracks.py"""
import importlib.util, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); K = 3; W, H = 256 * K, 384 * K
rng = np.random.default_rng(29); segs = []      # (from, to, width, how far along it opens: 0 to 1)
def crack(p, a, left, w, t, step):
    while left > 0 and w > .5:
        l = rng.uniform(11, 26); a += rng.normal() * .42; q = (p[0] + math.cos(a) * l, p[1] + math.sin(a) * l)
        if not (8 < q[0] < 248 and 70 < q[1] < 374): return
        segs.append((p, q, w, t)); p = q; left -= l; w *= .93; t += step * l
        if rng.random() < .33: crack(p, a + rng.choice((-1, 1)) * rng.uniform(.5, 1.1), left * .55, w * .62, t, step)
for k in range(9): crack((128 + rng.normal() * 5, 214 + rng.normal() * 5), k * 2 * math.pi / 9 + rng.normal() * .16, 230, 3.4, 0, 1 / 215)
sheet = Image.new("RGB", (1024, 512))
for s in range(3):
    im = Image.new("L", (W, H)); d = ImageDraw.Draw(im)
    for p, q, w, t in segs:
        if min(2, int(t * 3.9)) == s: d.line([(p[0] * K, p[1] * K), (q[0] * K, q[1] * K)], fill=255, width=max(1, int(w * K))); r = w * K / 2; d.ellipse((q[0] * K - r, q[1] * K - r, q[0] * K + r, q[1] * K + r), fill=255)
    a = np.asarray(im, np.float32) / 255; b = lambda r: np.asarray(im.filter(ImageFilter.GaussianBlur(r * K)), np.float32) / 255
    L = np.clip(a * .95 + b(2.2) * 1.0 + b(8) * 1.5, 0, 1.6); y, x = np.mgrid[:H, :W] / K; edge = np.clip(np.minimum(np.minimum(x - 3, 253 - x), np.minimum(y - 60, 381 - y)) / 8, 0, 1); L = L * edge
    c = np.dstack([np.clip(L * 1.0, 0, 1), np.clip(L * .84, 0, 1) ** 1.15, np.clip(L * .62, 0, 1) ** 1.7]); sheet.paste(Image.fromarray((c * 255).astype(np.uint8)).resize((256, 384), Image.LANCZOS), (s * 256, 0))
sp = importlib.util.spec_from_file_location("placepack", os.path.join(ROOT, "tools", "world", "pack.py")); PP = importlib.util.module_from_spec(sp); sp.loader.exec_module(PP)
PP.blp(sheet, os.path.join(ROOT, "Media", "Arcade", "PackCracks.blp")); sheet.save(os.path.join(ROOT, "tools", "harness", ".cache", "t", "cracks.png")); print(len(segs), "cracks")
