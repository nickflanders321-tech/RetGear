"""Full art action scenes for the dungeons' bosses (ArcadeFullScenes.lua): three layers that move apart as the card turns: Media/Arcade/
FullScenes1.blp (the places) and FullScenesFx.blp (the sparks), 2048 x 2048, 9 x 6 cells of 224 x 314 (the card's shape), and
FullScenesBoss1-2.blp (the bosses, see-through), 7 x 5 cells of 292 x 408. Each is the boss's own model caught mid-swing or mid-spell in its own dungeon, with its fire, frost,
lightning or shadow painted round it.
    python3 tools/arcade/art_fullscenes.py                 draws what changed, packs the atlas and writes ArcadeFullScenes.lua's table
    python3 tools/arcade/art_fullscenes.py part 0/4        only draws a quarter of the pictures (run four at once, then the line above)
    python3 tools/arcade/art_fullscenes.py sheet OUT.png ["Name" ...]     a contact sheet
Needs what art_packfronts.py needs. Work files: tools/harness/.cache/t/packart/scene."""
import math, os, re, sys, zlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import art_packfronts as P
W, H = 448, 628; CW, CH, COLS = 224, 314, 9; BW, BH, BCOLS, BPER = 292, 408, 7, 35; VER = 4
COL = dict(fire=(1, .48, .12), frost=(.45, .8, 1.15), shadow=(.62, .28, 1.05), holy=(1.1, .88, .5), nature=(.45, 1.0, .3), arcane=(.85, .4, 1.15), storm=(.5, .75, 1.3), blood=(1.1, .18, .14), dust=(1, .78, .45), steel=(.95, .95, 1.05), sea=(.25, .9, .95), fel=(.55, 1.15, .2))
# boss: where, its effect, a second one, animation, moment, yaw, width of the figure (1 = the card's), middle x, top y (shares of the card), more for art_packmodels2.draw
def s(where, fx, fx2=None, anim=17, at=.42, yaw=.45, wide=1.2, x=.5, y=.09, flip=False, **o): return dict(where=where, fx=fx, fx2=fx2, wide=wide, x=x, y=y, flip=flip, o=dict(o, anim=anim, at=at, yaw=yaw))
SCENES = {
    "Jergosh the Invoker": s("Ragefire Chasm", "fire", "shadow", 53, .5), "Taragaman the Hungerer": s("Ragefire Chasm", "fire", None, 16),
    "Edwin VanCleef": s("The Deadmines", "steel", "blood", 17, .45), "Mr. Smite": s("The Deadmines", "dust", "steel", 17, .5, .3), "Cookie": s("The Deadmines", "sea", "steel", 17), "Sneed's Shredder": s("The Deadmines", "steel", "fire", 16),
    "Mutanus the Devourer": s("Wailing Caverns", "nature", "sea", 17, .5, .5, wide=1.35), "Verdan the Everliving": s("Wailing Caverns", "nature", None, 16), "Lord Serpentis": s("Wailing Caverns", "storm", "nature", 53, .5),
    "Archmage Arugal": s("Shadowfang Keep", "shadow", "arcane", 53, .5), "Baron Silverlaine": s("Shadowfang Keep", "frost", "steel", 17), "Wolf Master Nandos": s("Shadowfang Keep", "blood", "steel", 16),
    "Bruegal Ironknuckle": s("The Stockade", "steel", "dust", 17, .6, .5, x=.62), "Aku'mai": s("Blackfathom Deeps", "sea", "nature", 16, .6, .2, wide=1.35, x=.6), "Twilight Lord Kelris": s("Blackfathom Deeps", "shadow", "sea", 53, .5),
    "Mekgineer Thermaplugg": s("Gnomeregan", "nature", "storm", 17, wide=1.15), "Electrocutioner 6000": s("Gnomeregan", "storm", None, 16),
    "Charlga Razorflank": s("Razorfen Kraul", "storm", "nature", 53, .5), "Overlord Ramtusk": s("Razorfen Kraul", "dust", "steel", 17),
    "Scarlet Commander Mograine": s("Scarlet Monastery", "holy", "steel", 18), "High Inquisitor Whitemane": s("Scarlet Monastery", "holy", None, 54, .5), "Herod": s("Scarlet Monastery", "blood", "steel", 18), "Arcanist Doan": s("Scarlet Monastery", "arcane", "fire", 54, .5),
    "Amnennar the Coldbringer": s("Razorfen Downs", "frost", None, 53, .5), "Mordresh Fire Eye": s("Razorfen Downs", "fire", None, 53, .5),
    "Archaedas": s("Uldaman", "dust", "holy", 16, .65, .3), "Grimlok": s("Uldaman", "storm", None, 53, .5),
    "Chief Ukorz Sandscalp": s("Zul'Farrak", "dust", "steel", 18), "Witch Doctor Zum'rah": s("Zul'Farrak", "shadow", "fel", 53, .5), "Gahz'rilla": s("Zul'Farrak", "sea", "frost", 16, .6, .2, wide=1.35, x=.6),
    "Landslide": s("Maraudon", "dust", None, 16), "Princess Theradras": s("Maraudon", "arcane", "dust", 16, wide=1.2), "Lord Vyletongue": s("Maraudon", "shadow", "nature", 17, .65, .5),
    "Jammal'an the Prophet": s("The Temple of Atal'Hakkar", "fire", "blood", 53, .5), "Avatar of Hakkar": s("The Temple of Atal'Hakkar", "blood", "shadow", 0, .3, .5, wide=1.9),
    "Emperor Dagran Thaurissan": s("Blackrock Depths", "fire", "holy", 17), "Ambassador Flamelash": s("Blackrock Depths", "fire", None, 16), "General Angerforge": s("Blackrock Depths", "steel", "fire", 17), "Golem Lord Argelmach": s("Blackrock Depths", "storm", None, 53, .5),
    "King Gordok": s("Dire Maul", "blood", "dust", 16), "Immol'thar": s("Dire Maul", "arcane", "shadow", 16), "Prince Tortheldrin": s("Dire Maul", "arcane", "steel", 17),
    "General Drakkisath": s("Blackrock Spire", "fire", None, 17, wide=1.35), "Warchief Rend Blackhand": s("Blackrock Spire", "blood", "fire", 17), "The Beast": s("Blackrock Spire", "fire", None, 16, wide=1.3),
    "Baron Rivendare": s("Stratholme", "shadow", "fel", 17, .42, .85, wide=1.5, x=.68, y=-.07), "Balnazzar": s("Stratholme", "shadow", "fire", 16, wide=1.75, x=.62), "Ramstein the Gorger": s("Stratholme", "nature", "blood", 16),
    "Darkmaster Gandling": s("Scholomance", "arcane", "shadow", 53, .5), "Ras Frostwhisper": s("Scholomance", "frost", None, 53, .5), "Death Knight Darkreaver": s("Scholomance", "shadow", "frost", 17, .42, .85, wide=1.5, x=.68, y=-.07), "Kirtonos the Herald": s("Scholomance", "shadow", "blood", 16, wide=1.8, x=.68),
    "Plunder": s("The Hall of Thanes", "dust", "holy", 16), "Magmatus": s("The Hall of Thanes", "fire", None, 0, .2, .35),
}
Y, X = np.mgrid[:H, :W].astype(np.float32)
def noise(rng, cell, oct=4, sx=1.):
    out, amp = np.zeros((H, W), np.float32), 1.
    for _ in range(oct):
        g = rng.random((int(H / cell) + 3, int(W / cell / sx) + 3)).astype(np.float32); out += amp * np.asarray(Image.fromarray(g).resize((int((g.shape[1]) * cell * sx) + 1, int(g.shape[0] * cell) + 1), Image.BICUBIC))[:H, :W]; amp *= .55; cell = max(cell / 2, 2)
    return (out - out.min()) / (np.ptp(out) + 1e-6)
def lines(draw, blur=(0, 3, 10), amt=(1, .8, .9)):
    im = Image.new("L", (W, H)); draw(ImageDraw.Draw(im)); return sum(a * np.asarray(im.filter(ImageFilter.GaussianBlur(b)) if b else im, np.float32) / 255 for a, b in zip(amt, blur))
def bolt(rng, a, b, rough=.24):
    pts = [np.array(a, float), np.array(b, float)]
    for _ in range(6):
        q = []
        for u, v in zip(pts, pts[1:]): d = v - u; q += [u, (u + v) / 2 + np.array([-d[1], d[0]]) * rng.normal() * rough]
        pts = q + [pts[-1]]
    return [tuple(p) for p in pts]
def back(kind, rng, cx, cy):      # light behind the figure
    r = np.hypot((X - cx) / 1.0, Y - cy); C = np.array(COL[kind], np.float32); g = .75 * np.exp(-(r / 120) ** 2) + .4 * np.exp(-(r / 230) ** 2); a = np.arctan2(Y - cy, X - cx); L = g
    if kind in ("holy", "steel", "dust"): rays = np.clip(np.sin(a * 9 + rng.random() * 6) * .5 + np.sin(a * 17 + 2) * .35 + np.sin(a * 5) * .3, 0, 1); L = L + rays * np.exp(-r / 210) * (.75 if kind == "holy" else .32)
    if kind in ("shadow", "fel", "arcane", "nature", "sea", "blood"): n = noise(rng, 90); sp = np.sin(a * 3 + r / 34 + n * 7) * .5 + .5; L = L + sp ** 3 * np.exp(-((r - 170) / 100) ** 2) * .6
    if kind == "fire": n = noise(rng, 70, 5, .5); up = np.clip((Y - 90) / 460, 0, 1); L = L + np.clip(n * 1.6 - 1.05 + up * .55, 0, 1) ** 1.4 * 1.5
    if kind == "frost": n = noise(rng, 60, 4, 2.4); L = L + n ** 3 * .6
    if kind == "storm":
        for k in range(3): L = L + 1.1 * lines(lambda d: d.line(bolt(rng, (rng.uniform(0, W), -10), (cx + rng.normal() * 130, cy + rng.uniform(60, 240))), fill=255, width=3), amt=(1, .8, 1.5))
    if kind == "arcane":
        for q, w in ((150, 2), (172, 5), (205, 2)): L = L + .55 * lines(lambda d, q=q, w=w: d.ellipse((cx - q, cy - q, cx + q, cy + q), outline=255, width=w), (0, 4), (1, .9))
    return L[..., None] * C + np.clip(L - .85, 0, 1)[..., None] * .55
def front_(kind, rng, cx, cy, side):     # sparks, shards and blades before it
    C = np.array(COL[kind], np.float32); out = np.zeros((H, W), np.float32)
    def bits(n, lo, hi, streak, slant=0.):
        def d(q):
            for _ in range(n):
                x, y, z = rng.uniform(0, W), H * rng.random() ** .8, rng.uniform(lo, hi); t = rng.normal() * .5 + slant; q.line((x, y, x + math.sin(t) * streak * z, y - math.cos(t) * streak * z), fill=int(rng.uniform(110, 255)), width=max(1, int(z)))
        return lines(d, (0, 2, 7), (1, .7, .8))
    if kind in ("fire", "dust", "holy"): out += bits(80 if kind == "fire" else 55, 1, 4, 3.2 if kind == "fire" else 1.2)
    elif kind in ("shadow", "fel", "arcane", "nature", "sea"): out += bits(45, 1, 4, 1.5) * .9
    elif kind == "blood": out += bits(50, 1, 4, 4, .9) * .8
    elif kind == "frost":
        out += bits(90, 1, 4, .8) * .8
        def shards(d):
            for k in range(11): x, h, t, w = rng.uniform(-10, W + 10), rng.uniform(60, 170), rng.normal() * .35, rng.uniform(9, 20); b = 470 + rng.uniform(0, 50); d.polygon([(x - w, b), (x + math.sin(t) * h, b - h), (x + w, b)], fill=int(rng.uniform(40, 90)), outline=210)
        out += lines(shards, (0, 6), (.8, .6))
    elif kind == "storm": out += bits(40, 1, 3, 4) * .8 + .8 * lines(lambda d: d.line(bolt(rng, (cx + side * 240, 40), (cx - side * 40, 380)), fill=255, width=2))
    if kind == "steel":      # the arc of a blade
        R, ox, oy, t0 = 250, cx - side * 60, cy + 95, rng.uniform(-.1, .1); r = np.hypot(X - ox, (Y - oy) * 1.45); a = np.arctan2((Y - oy) * -1.45, (X - ox) * side) + t0; u = np.clip((a + .75) / 2.3, 0, 1); arc = np.clip(np.sin(np.pi * u), 0, 1); w = 3 + 46 * arc * u; e = R - r; out += np.where((e > 0) & (e < w), (1 - e / np.maximum(w, 1)) ** 1.6, 0) * arc ** .7 * .85 + .5 * np.exp(-((r - R) / 2.4) ** 2) * arc; out += bits(26, 1, 3, 5, side * .9) * .8
    return out[..., None] * C + np.clip(out - .7, 0, 1)[..., None] * .6
def layers(name):
    """-> the place (without its boss), the boss alone (see-through, drawn BK times as big) and the sparks (on black, to be added)"""
    c = SCENES[name]; rng = np.random.default_rng(zlib.crc32(name.encode())); C = np.array(COL[c["fx"]]).astype(np.float32); rim = tuple(C / C.max() * 1.55); w2, h2 = BW * 2, BH * 2; Q = w2 / W
    o = dict(dict(rim=rim, gain=1.18, amb=.42, sat=1.08, persp=.55, pitch=-.04), **c["o"]); im = Image.open(P.boss(name, o, 760)).convert("RGBA"); im = im.transpose(Image.FLIP_LEFT_RIGHT) if c["flip"] else im
    x0, y0, x1, y1 = P.solid(im); k = min(c["wide"] * W / (x1 - x0), H * .95 / (y1 - y0) * (1.2 if c["wide"] > 1.2 else 1)); cx, cy = c["x"] * W, c["y"] * H + (y1 - y0) * k * .33; px, py = c["x"] * W - (x0 + x1) / 2 * k, c["y"] * H - y0 * k
    F = Image.new("RGBA", (w2, h2)); fig = im.resize((int(im.width * k * Q), int(im.height * k * Q)), Image.LANCZOS); F.paste(fig, (int(px * Q), int(py * Q)))
    bg = Image.open(P.background(c["where"], P.PACKS[c["where"]])).convert("RGB").resize((int(504 * H / 652) + 1, H), Image.LANCZOS); q = max(0, (bg.width - W) // 2); bg = bg.crop((q, 0, q + W, H)) if bg.width >= W else bg.resize((W, H)); B = np.asarray(bg.filter(ImageFilter.GaussianBlur(1.6)), np.float32) / 255
    l = B.mean(-1, keepdims=True); B = (B * .72 + l * C * .42) * .8 * min(1.6, max(.7, .34 / max(float(l.mean()), .05))); B = B + back(c["fx"], rng, cx, cy) * .8 * (1 - .45 * np.clip(B, 0, 1))
    sh = np.asarray(F.getchannel("A").resize((W, H), Image.BOX).filter(ImageFilter.GaussianBlur(14)), np.float32)[..., None] / 255; B = B * (1 - .42 * np.roll(sh, 8, 0))
    side = -1 if rng.random() < .5 else 1; S = front_(c["fx"], rng, cx, cy, side) * .75
    if c["fx2"]: S = S + front_(c["fx2"], rng, cx, cy, side) * .55
    n = noise(rng, 110, 4, 2.2); m = np.clip((Y - 330) / 220, 0, 1) * np.clip(n * 1.5 - .25, 0, 1); v = 1 - .5 * np.clip(np.hypot((X - W / 2) / (W * .62), (Y - H * .4) / (H * .62)) - .55, 0, 1) - .45 * np.clip((Y - 400) / 200, 0, 1)
    knee = lambda a: np.where(a > .75, .75 + (1 - np.exp(-(a - .75) * 1.8)) * .25, a).clip(0, 1); u8 = lambda a: (a * 255 + .5).astype(np.uint8); big = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize((w2, h2), Image.BILINEAR))[..., None]
    A = np.asarray(F, np.float32) / 255; a = A[..., 3:]; ed = np.clip(np.asarray(F.getchannel("A").filter(ImageFilter.GaussianBlur(5 * Q)), np.float32)[..., None] / 255 * a, 0, 1); f = A[..., :3] * (1.04 + .1 * ed) + (1 - ed) * C * .3      # (the light behind wraps round its edge)
    M, V = big(m), big(v); f = knee((f * (1 - .6 * M) + M * C * .2) * V); B = knee((B * (1 - .6 * m[..., None]) + m[..., None] * C * .2) * v[..., None])
    return Image.fromarray(u8(B)), Image.fromarray(np.dstack([u8(f), u8(a[..., 0])]), "RGBA"), Image.fromarray(u8(knee(S * v[..., None])))
def picture(name):
    """its three layers, kept until its recipe changes"""
    k = P.key(name, SCENES[name], VER); made = []
    def one(i):
        if not made: made.append(layers(name))
        return made[0][i]
    return [P.cached("scene-" + n, name, k, lambda i=i: one(i)) for i, n in enumerate(("place", "boss", "sparks"))]
def together(name, w, h):
    p, b, s = (Image.open(f) for f in picture(name)); A = np.asarray(p.convert("RGB").resize((w, h), Image.LANCZOS), np.float32); b = np.asarray(b.resize((w, h), Image.LANCZOS), np.float32); a = b[..., 3:] / 255
    return Image.fromarray((A * (1 - a) + b[..., :3] * a + np.asarray(s.convert("RGB").resize((w, h), Image.LANCZOS), np.float32) * .85).clip(0, 255).astype(np.uint8))
def sheet(out, names):
    c = min(9, len(names)); W2, H2 = 210, 294; S = Image.new("RGB", (c * W2, (len(names) + c - 1) // c * H2))
    for i, n in enumerate(names): S.paste(together(n, W2 - 4, H2 - 4), (i % c * W2, i // c * H2))
    S.save(out)
def main():
    a = sys.argv[1:]; names = list(SCENES)
    if a[:1] == ["part"]:
        k, n = map(int, a[1].split("/"))
        for x in names[k::n]:
            try: picture(x)
            except Exception as e: import traceback; traceback.print_exc(limit=-2); print("FAILED", x, repr(e)[:150], flush=True)
        return
    if a[:1] == ["sheet"]: return sheet(a[1], a[2:] or names)
    import importlib.util
    from multiprocessing import get_context
    def load(n, *p): sp = importlib.util.spec_from_file_location(n, os.path.join(P.ROOT, "tools", *p)); m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m); return m
    PP, IP = load("placepack", "world", "pack.py"), load("itempack", "items", "pack.py"); pics = [picture(n) for n in names]; jobs = []
    def flat(i, out):
        S = Image.new("RGB", (2048, 2048))
        for j, p in enumerate(pics): S.paste(Image.open(p[i]).convert("RGB").resize((CW, CH), Image.LANCZOS), (j % COLS * CW, j // COLS * CH))
        PP.blp(S, os.path.join(P.MED, out))
    def cut(q):
        S = Image.new("RGBA", (2048, 2048))
        for j, p in enumerate(pics[q * BPER:(q + 1) * BPER]):
            a = np.asarray(Image.open(p[1]), np.float32).reshape(BH, 2, BW, 2, 4); al = a[..., 3:].sum((1, 3)); c = (a[..., :3] * a[..., 3:]).sum((1, 3)) / np.maximum(al, 1e-3); S.paste(Image.fromarray(np.dstack([c, al / 4]).clip(0, 255).astype(np.uint8), "RGBA"), (j % BCOLS * BW, j // BCOLS * BH))
        IP.blp(S, os.path.join(P.MED, "FullScenesBoss%d.blp" % (q + 1)))
    ctx = get_context("fork"); jobs = [ctx.Process(target=flat, args=(0, "FullScenes1.blp")), ctx.Process(target=flat, args=(2, "FullScenesFx.blp"))] + [ctx.Process(target=cut, args=(q,)) for q in range((len(names) + BPER - 1) // BPER)]
    for j in jobs: j.start()
    for j in jobs: j.join()
    assert not any(j.exitcode for j in jobs), "a sheet failed"
    f = os.path.join(P.ROOT, "ArcadeFullScenes.lua"); t = open(f, encoding="utf-8").read(); rows = ['  ["%s"] = %d,' % (n, i) for i, n in enumerate(names)]
    t = re.sub(r"(RG\.ARCADE_FULL_SCENE = \{\n).*?^\}", lambda m: m[1] + "\n".join(rows) + "\n}", t, flags=re.S | re.M); open(f, "w", encoding="utf-8", newline="\n").write(t); print(len(names), "scenes")
if __name__ == "__main__": main()
