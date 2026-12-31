"""The gallery's six pack fronts: Media/Arcade/GalleryPacks.blp and GalleryPacks2.blp, each 1024 x 1024 DXT5: three fronts of 256 x 384, and under them three
figures of 170 for the shape in the light when a pack bursts (ArcadeGallery.lua has the cells). Two are drawn with the dungeons' own
maker (art_packfronts.py); the Old School pack is a crumpled foil wrapper of long ago, with its crimped ends.
    python3 tools/arcade/gallery_packs.py          (needs Chrome, and the paintings of gallery_art.py)"""
import os,math
import art_packfronts as P
import numpy as np
from PIL import Image,ImageDraw,ImageFont
K, p = P.K, P.p
P.WORK = os.path.join(P.ROOT, "tools", "harness", ".cache", "t", "gallerypacks"); os.makedirs(P.WORK, exist_ok=True)
G = os.path.join(P.ROOT, "tools", "harness", ".cache", "gallery")
SETS = {
    "Heroes and Villains": (("arcane", "#2a2740", "#cfd4ff"), p([("HEROES", 1), ("AND VILLAINS", .72)], "the-tainted-scar", "15843", (196, 84, 74), (.5, .3), two=("Kel'Thuzad", (180, 186, 70), dict(yaw=-.3, rim=(.4, 1.1, 1.6))), rim=(1.4, 1.0, .5), yaw=.45, hold=[(1, "Might of Menethil")])),
    "Grand Paintings": (("lava", "#59240f", "#ffc766"), p([("GRAND", .74), ("PAINTINGS", 1)], "searing-gorge", "Ragnaros", (236, 128, 74), (.5, .3), rim=(1.3, .7, .3), yaw=.2, pitch=-.15, persp=.8)),
    "Mounts and Beasts": (("timber", "#4a2a14", "#ffcc76"), p([("MOUNTS", 1), ("AND BEASTS", .74)], "durotar", "Black War Wolf", (232, 128, 74), (.5, .3), rim=(1.4, .7, .35), yaw=.5, anim=5, at=.4)),
    "Dragonflights": (("dragon", "#4a100c", "#ff9e52"), p([("DRAGON", 1), ("FLIGHTS", .86)], "wetlands", "Caelestrasz Dragon Form", (250, 128, 74), (.5, .3), rim=(1.4, .7, .3), yaw=.45, persp=.6)),
    "Relics": (("arcane", "#2c1c0c", "#ffdc80"), p([("RELICS", 1)], "light-s-hope-chapel", "Highlord Mograine", (232, 118, 70), (.5, .3), rim=(1.4, 1.05, .5), yaw=.35, hold=[(1, "Ashbringer")])),
}
SHEETS = (("GalleryPacks", ("Old School", "Heroes and Villains", "Grand Paintings")), ("GalleryPacks2", ("Mounts and Beasts", "Dragonflights", "Relics")))
import art_packmodels2 as M
_draw = M.draw
def soft(who, **o):
    """Ragnaros' flames end at the model's edge in a straight line: let them thin out"""
    im = _draw(who, **o)
    if who != "Ragnaros": return im
    a = np.asarray(im).astype(np.float32); h = a.shape[0]; X = np.arange(a.shape[1]) / a.shape[1]; y = np.arange(h)[:, None] / h; edge = .02 + .02 * np.sin(X * 21) + .015 * np.sin(X * 47 + 1)
    a[..., 3] *= np.clip((y - edge) / .11, 0, 1) ** 1.3; return Image.fromarray(a.astype(np.uint8))
M.draw = soft
def oldschool():
    W, H, Q = 672, 1008, 60; rng = np.random.default_rng(3); Y, X = np.mgrid[:H, :W].astype(np.float32); fa = lambda im: np.asarray(im.convert("RGB"), np.float32) / 255
    b = Image.open(os.path.join(G, "firstprintthrall-bg.png")).convert("RGB"); f = Image.open(os.path.join(G, "firstprintthrall-fig.png")); full = Image.new("RGBA", (W + 120, H + 260)); full.paste(b.point(lambda v: int(v * .8)), (Q, 200)); full.alpha_composite(f, (0, 200)); art = fa(full.crop((Q, Q, W + Q, H + Q)))
    m = np.clip(1 - ((X - W / 2) / (W * .45)) ** 6 - ((Y - H * .52) / (H * .32)) ** 6, 0, 1)[..., None] ** .6; a = np.ones((H, W, 3)) * np.array((.52, .10, .08)) * (1 - m) + art * m
    n = np.zeros((H, W))
    for _ in range(16): an = rng.uniform(-.5, .5) + (1.57 if rng.random() < .35 else 0); u = X * math.cos(an) + Y * math.sin(an); o = rng.uniform(0, W); w = rng.uniform(18, 60); n += np.tanh((u - o) / w) * np.exp(-((u - o) / (w * 2.2)) ** 2) * rng.uniform(.3, 1)
    hue = np.stack([.5 + .5 * np.sin(Y * .012 + X * .006 + n * 2 + k) for k in (0, 2.1, 4.2)], -1); a = a * (1 + n[..., None] * .40) + hue * np.clip(np.abs(n), 0, 1)[..., None] * .20 + np.clip(n - .5, 0, 1)[..., None] * .45
    cr = (np.sin(X * .3) * .5 + .5)[..., None]; a = np.where(((Y < 56) | (Y > H - 56))[..., None], np.array((.74, .72, .68)) * (.5 + .62 * cr), a)
    C = Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8)).convert("RGBA"); z = np.abs((X % 21) - 10.5) <= np.minimum(Y, H - 1 - Y) + .5; C.putalpha(Image.fromarray((z * 255).astype(np.uint8))); d = ImageDraw.Draw(C); F = lambda s: ImageFont.truetype(os.path.join(P.ROOT, "Media", "Fonts", "Fraunces-Black.ttf"), s)
    for t, y, s in (("OLD", 122, 104), ("SCHOOL", 222, 116)): d.text((W / 2 + 5, y + 7), t, font=F(s), fill=(20, 8, 4, 255), anchor="mm", stroke_width=11, stroke_fill=(20, 8, 4, 255)); d.text((W / 2, y), t, font=F(s), fill=(250, 206, 70, 255), anchor="mm", stroke_width=5, stroke_fill=(120, 20, 14, 255))
    d.rounded_rectangle([150, H - 158, W - 150, H - 88], 12, fill=(250, 206, 70, 255), outline=(40, 10, 6, 255), width=5); d.text((W / 2, H - 123), "FIRST PRINT", font=F(48), fill=(110, 16, 12, 255), anchor="mm")
    o = Image.new("RGBA", (256, 384)); o.paste(C.resize((248, 376), Image.LANCZOS), (4, 4)); return o
if __name__ == "__main__":
    import sys
    for n, (k, c) in SETS.items(): K.KIT[n] = k; P.PACKS[n] = c
    for sheet, names in SHEETS:      # (a sheet's name after "only" makes that one alone)
        if "only" in sys.argv and sheet != sys.argv[sys.argv.index("only") + 1]: continue
        f = P.fronts([n for n in names if n in SETS], scale=3); S = Image.new("RGBA", (1024, 1024))
        if "Old School" in names: f["Old School"] = oldschool()
        for i, n in enumerate(names):
            S.paste(f[n], (i * 256, 0)); q = ("Thrall", dict(yaw=.35)) if n == "Old School" else (SETS[n][1]["boss"], SETS[n][1]["o"])
            S.paste(P.alone(P.fit(Image.open(P.boss(*q)).convert("RGBA"), 170, 170, 4)), (i * 170, 384))
        s = Image.new("RGB", S.size, (74, 72, 88)); s.paste(S, (0, 0), S); s.crop((0, 0, 1024, 560)).save(os.path.join(P.WORK, sheet + "-look.png"))
        if "look" not in sys.argv: P.IP.blp(S, os.path.join(P.MED, sheet + ".blp"))
