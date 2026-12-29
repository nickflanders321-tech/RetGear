"""Card borders for Waypath+ cards: Media/Arcade/BordersRails.blp (a side rail for each of the 16 kits in kits.KITS) and
Media/Arcade/BordersCrests.blp (seven rarity crests and their lower corners). ArcadeBorders.lua knows where each piece is.

Each piece is forged from a height map: a shape's edge distance gives it a bevel or a ridge, light from above gives it
its shine, and every part throws a shadow on the ones below it. Units are card units (a card is 256 x 358); the sheets
hold 2 pixels for each unit. Rails are the place's own neutral materials; the metals and gems of the crests say the rarity.
Run: python3 tools/arcade/art_borders.py [preview.png]
"""
import importlib.util, math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, HERE); import kits
S, OUT = 6, 2      # drawn at 6 pixels a unit, kept at 2

# (plain numpy, so it runs wherever the other art tools do)
def blur(a, s):
    """a gaussian blur of a's first two axes"""
    s = s[0] if isinstance(s, tuple) else s; r = max(1, int(3 * s + .5)); k = np.exp(-np.arange(-r, r + 1) ** 2 / (2 * s * s)); k /= k.sum(); a = np.asarray(a, np.float32)
    for ax in (0, 1):
        n = a.shape[ax]; pad = [(0, 0)] * a.ndim; pad[ax] = (r, r); q = np.pad(a, pad, "edge"); o = np.zeros_like(a)
        for i, v in enumerate(k): o += np.float32(v) * (q[i:i + n] if ax == 0 else q[:, i:i + n])
        a = o
    return a
def edt(m, far=9.5 * S):
    """how far each pixel inside m is from its edge (up to far)"""
    out = np.zeros(m.shape, np.float32); ys, xs = np.where(m.any(1))[0], np.where(m.any(0))[0]
    if not len(ys): return out
    y0, y1, x0, x1 = max(0, ys[0] - 1), ys[-1] + 2, max(0, xs[0] - 1), xs[-1] + 2; q = m[y0:y1, x0:x1]; h, w = q.shape; R = int(far); up = np.zeros((h, w), np.float32); dn = up.copy(); c = np.full(w, far, np.float32)
    for y in range(h): c = np.where(q[y], np.minimum(c + 1, far), 0); up[y] = c
    c = np.full(w, far, np.float32)
    for y in range(h - 1, -1, -1): c = np.where(q[y], np.minimum(c + 1, far), 0); dn[y] = c
    g = np.minimum(up, dn) ** 2; best = g.copy(); p = np.pad(g, ((0, 0), (R, R)), constant_values=far * far)
    for d in range(1, R + 1): best = np.minimum(best, np.minimum(p[:, R - d:R - d + w], p[:, R + d:R + d + w]) + d * d)
    out[y0:y1, x0:x1] = np.sqrt(best) * q; return out
def nz(h, w, sx, sy, seed, octaves=4):
    """grain, 0 to 1: sx, sy its size in units across and down"""
    rng = np.random.default_rng(seed); o = np.zeros((h, w)); amp = 1; tot = 0
    for _ in range(octaves):
        gh, gw = max(2, int(h / S / sy) + 2), max(2, int(w / S / sx) + 2)
        g = np.asarray(Image.fromarray(rng.random((gh, gw)).astype(np.float32)).resize((w, h), Image.BILINEAR))
        o += amp * g; tot += amp; amp *= .55; sx = max(sx / 2, .3); sy = max(sy / 2, .3)
    return o / tot

# a material: four colours from shadow to shine, how much light it throws back, its grain (size across, down, depth, colour)
M = {
    "iron": ((14, 15, 20), (70, 74, 86), (142, 150, 168), (226, 236, 255), 1.0, (1.2, 1.2, .16, .10)),
    "darkiron": ((8, 8, 11), (40, 40, 48), (94, 96, 110), (190, 198, 220), .9, (1.4, 1.4, .2, .12)),
    "bronze": ((30, 14, 8), (134, 78, 40), (208, 142, 84), (255, 226, 178), 1.0, (1.4, 1.4, .1, .06)),
    "copper": ((34, 12, 8), (142, 70, 38), (214, 128, 82), (255, 218, 190), 1.0, (1.4, 1.4, .1, .10)),
    "brass": ((34, 20, 6), (138, 98, 40), (206, 164, 84), (255, 240, 186), 1.0, (1.4, 1.4, .1, .06)),
    "silver": ((28, 32, 46), (118, 128, 150), (196, 206, 226), (255, 255, 255), 1.15, (1.6, 1.6, .06, .04)),
    "gold": ((50, 22, 4), (176, 112, 26), (240, 188, 78), (255, 248, 200), 1.15, (1.6, 1.6, .06, .04)),
    "sungold": ((66, 24, 2), (206, 124, 18), (255, 206, 84), (255, 252, 220), 1.25, (1.6, 1.6, .05, .04)),
    "crimson": ((26, 2, 6), (134, 18, 30), (216, 56, 62), (255, 196, 180), 1.1, (1.4, 1.4, .1, .08)),
    "whitegold": ((74, 40, 20), (206, 158, 82), (255, 232, 166), (255, 255, 246), 1.3, (1.6, 1.6, .05, .04)),
    "wood": ((20, 11, 6), (92, 58, 34), (142, 98, 60), (196, 156, 106), .25, (.9, 26, .5, .5)),
    "darkwood": ((14, 9, 6), (62, 42, 28), (102, 74, 50), (150, 120, 84), .2, (.9, 22, .5, .5)),
    "stone": ((18, 17, 22), (84, 80, 92), (134, 130, 144), (190, 188, 202), .22, (5, 5, .7, .35)),
    "greystone": ((20, 18, 16), (96, 88, 78), (146, 136, 122), (204, 194, 178), .22, (5, 5, .7, .35)),
    "sandstone": ((40, 26, 12), (140, 110, 68), (190, 158, 106), (236, 212, 160), .2, (4, 3, .6, .3)),
    "basalt": ((8, 6, 8), (42, 36, 40), (84, 74, 78), (150, 136, 136), .4, (4, 4, .9, .3)),
    "marble": ((40, 38, 56), (140, 138, 162), (200, 198, 218), (250, 248, 255), .5, (3, 9, .15, .3)),
    "vine": ((12, 18, 8), (62, 66, 34), (110, 112, 62), (176, 180, 118), .3, (1.2, 5, .5, .4)),
    "leaf": ((8, 22, 10), (42, 88, 40), (88, 142, 66), (176, 214, 128), .4, (1.5, 1.5, .15, .25)),
    "jungle": ((8, 24, 12), (30, 86, 50), (76, 146, 82), (168, 220, 142), .5, (1.5, 1.5, .15, .25)),
    "bamboo": ((36, 30, 10), (128, 116, 52), (184, 172, 92), (232, 226, 154), .5, (1, 14, .15, .25)),
    "coral": ((40, 20, 24), (150, 84, 78), (206, 138, 122), (250, 208, 190), .5, (1.2, 1.2, .55, .2)),
    "teal": ((6, 24, 30), (34, 92, 100), (84, 156, 158), (190, 238, 230), .7, (2, 2, .3, .3)),
    "pearl": ((70, 76, 96), (170, 180, 196), (222, 230, 238), (255, 255, 255), 1.2, (4, 4, 0, .05)),
    "crystal": ((26, 12, 54), (92, 62, 150), (158, 128, 214), (240, 224, 255), 1.3, (6, 6, .1, .15)),
    "arcane": ((14, 10, 28), (48, 38, 76), (88, 74, 124), (170, 156, 210), .8, (6, 6, .1, .2)),
    "hide": ((24, 14, 8), (92, 62, 40), (140, 102, 70), (190, 154, 114), .15, (1.4, 1.4, .5, .3)),
    "bone": ((52, 42, 28), (160, 144, 112), (214, 200, 166), (252, 246, 224), .5, (1.2, 5, .2, .2)),
    "thorn": ((22, 16, 14), (88, 66, 56), (140, 112, 94), (206, 182, 154), .35, (1.2, 6, .4, .35)),
    "scale": ((12, 8, 18), (52, 40, 64), (104, 86, 122), (198, 178, 216), 1.0, (2, 2, .2, .15)),
    "crimsonpaint": ((30, 4, 6), (112, 26, 28), (158, 50, 46), (224, 128, 112), .4, (3, 3, .2, .2)),
}
def gem(rgb):
    r, g, b = rgb; return ((int(r * .16), int(g * .16), int(b * .16)), (int(r * .62), int(g * .62), int(b * .62)), (r, g, b), (255, 255, 255), 1.6, (4, 4, 0, .05))
M.update(gViolet=gem((186, 104, 255)), gOrange=gem((255, 150, 40)), gRed=gem((255, 60, 76)), gBlue=gem((90, 160, 255)), gWhite=gem((255, 246, 214)),
         gCyan=gem((120, 240, 240)), gGreen=gem((120, 230, 130)), gPink=gem((255, 140, 220)), gMoon=gem((190, 215, 255)))

class Forge:
    """A sheet of w x h units whose top left is at x0, y0 (card units). add() lays one more part over what is there."""
    def __init__(s, x0, y0, w, h, light=(-.42, -.62, .66)):
        s.x0, s.y0 = x0, y0; s.W, s.H = int(round(w * S)), int(round(h * S)); s.rgb = np.zeros((s.H, s.W, 3)); s.a = np.zeros((s.H, s.W)); s.n = 0
        l = np.array(light); s.L = l / np.linalg.norm(l)
    def blank(s): return Image.new("L", (s.W, s.H), 0)
    def p(s, pts): return [((x - s.x0) * S, (y - s.y0) * S) for x, y in pts]
    def poly(s, *shapes, cut=()):
        im = s.blank(); d = ImageDraw.Draw(im)
        for q in shapes: d.polygon(s.p(q), fill=255)
        for q in cut: d.polygon(s.p(q), fill=0)
        return np.asarray(im) > 127
    def disc(s, *cs):
        yy, xx = np.mgrid[0:s.H, 0:s.W]; m = np.zeros((s.H, s.W), bool)
        for x, y, r in cs: m |= np.hypot(xx - (x - s.x0) * S, yy - (y - s.y0) * S) <= r * S
        return m
    def tube(s, pts, wd):
        """a round rod along pts, wd its half width (a number or a function of 0..1) -> mask, height"""
        pts = np.array(pts, float); seg = np.hypot(*np.diff(pts, axis=0).T); t = np.r_[0, np.cumsum(seg)]; n = max(8, int(t[-1] * 5)); q = np.linspace(0, t[-1], n)
        c = np.c_[np.interp(q, t, pts[:, 0]), np.interp(q, t, pts[:, 1])]; r = np.array([wd(v) if callable(wd) else wd for v in q / t[-1]])
        h = np.zeros((s.H, s.W), np.float32)
        for (px, py), rr in zip(c, r):
            x, y, k = (px - s.x0) * S, (py - s.y0) * S, int(rr * S) + 2; xa, xb, ya, yb = max(0, int(x) - k), min(s.W, int(x) + k + 1), max(0, int(y) - k), min(s.H, int(y) + k + 1)
            if xa >= xb or ya >= yb: continue
            yy, xx = np.mgrid[ya:yb, xa:xb]; h[ya:yb, xa:xb] = np.maximum(h[ya:yb, xa:xb], np.sqrt(np.maximum(0, rr * rr - ((xx - x) ** 2 + (yy - y) ** 2) / S / S)))
        return h > .05, h
    def add(s, mask, mat, bevel=2, kind="round", up=1.0, height=None, shadow=.75, sh=1.4, line=.5, tint=None, glow=0, carve=None):
        """mask in material mat. kind: round (a soft edge), bevel (a flat top), ridge (a blade's spine), given (height)"""
        if not mask.any(): return s
        lo, mid, hi, hot, gloss, (gx, gy, gd, gc) = M[mat]; s.n += 1; d = edt(mask) / S
        if height is not None: h = height
        elif kind == "ridge": h = np.minimum(d, 9)
        elif kind == "bevel": h = np.minimum(d, bevel)
        else: q = 1 - np.minimum(d / bevel, 1); h = np.sqrt(np.maximum(0, 1 - q * q)) * bevel
        h = h * up
        if carve is not None: h = h - carve
        g = nz(s.H, s.W, gx, gy, 11 + s.n * 7, 4); h = blur(h, S * .16) + (g - .5) * gd * 1.6
        dy, dx = np.gradient(h, 1 / S); nm = np.dstack([-dx, -dy, np.ones_like(h)]); nm /= np.linalg.norm(nm, axis=2, keepdims=True)
        dif = np.clip(nm @ s.L, 0, 1); half = s.L + np.array([0, 0, 1]); half /= np.linalg.norm(half); sp = np.clip(nm @ half, 0, 1)
        ry = -2 * nm[..., 2] * nm[..., 1]                       # where a mirror there would look: up is the sky, down the floor
        env = .16 * np.exp(-((ry - .55) / .22) ** 2) - .16 * np.exp(-((ry + .12) / .16) ** 2) * min(gloss, 1) + .12 * np.exp(-((ry + .75) / .2) ** 2)
        v = .06 + .80 * dif ** 1.25 + env * gloss + (g - .5) * gc
        v = v * (1 - .55 * np.exp(-(d / .55) ** 2) * (line > 0)) ; v = np.clip(v, 0, 1)
        xp = [0, .42, .78, 1.12]; col = np.dstack([np.interp(v, xp, [lo[c], mid[c], hi[c], hot[c]]) for c in range(3)]) / 255
        col += (gloss * (.62 * sp ** 46 + .16 * sp ** 9))[..., None] * (np.array(hot) / 255)
        if tint is not None: col = col * (1 - tint[1][..., None]) + tint[0] * tint[1][..., None]
        a = np.clip(blur(mask.astype(float), S * .10), 0, 1)
        if shadow:                                              # its shadow, on what is below it
            k = np.clip(blur(np.roll(mask.astype(float), int(sh * .9 * S), 0), S * sh * .7) * shadow, 0, 1) * (1 - a); s.rgb *= (1 - k)[..., None]; s.a = np.maximum(s.a, k * .55 * (s.a < .99))
        s.rgb = s.rgb * (1 - a[..., None]) + np.clip(col, 0, 1) * a[..., None]; s.a = np.maximum(s.a * (1 - a) + a, s.a * (s.a > a)); return s
    def light(s, mask, rgb, soft=1.2, k=1.0, inside=None):
        """a glow (lava, a rune): brightens what is there"""
        g = np.clip(blur(mask.astype(float), S * soft) * 1.8, 0, 1) * k
        if inside is not None: g = g * inside
        s.rgb = np.clip(s.rgb + g[..., None] * np.array(rgb) / 255, 0, 1); return s
    def out(s):
        """premultiplied down to 2 pixels a unit"""
        f = S // OUT; h, w = s.H // f, s.W // f; a = s.a[:h * f, :w * f].reshape(h, f, w, f).mean((1, 3)); c = s.rgb[:h * f, :w * f].reshape(h, f, w, f, 3).mean((1, 3))
        # (rgb is colour over black: divided by the coverage of what is solid)
        c = c / np.maximum(a, .02)[..., None]; return Image.fromarray((np.dstack([np.clip(c, 0, 1), a]) * 255 + .5).astype(np.uint8))

def box(x0, y0, x1, y1, c=0): return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]
def bez(p0, p1, p2, p3, n=24):
    t = np.linspace(0, 1, n)[:, None]; a, b, c, d = map(np.array, (p0, p1, p2, p3)); return [tuple(q) for q in (1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t * t * c + t ** 3 * d]
def gearpts(cx, cy, r, n, k=.8):
    p = []
    for i in range(n * 4):
        a = 2 * math.pi * (i + .5) / (n * 4); q = r if i % 4 in (0, 1) else r * k; p.append((cx + q * math.cos(a), cy + q * math.sin(a)))
    return p
def blade(x, y, ang, ln, wd, curve=0.0, base=.8, n=14):
    """a leaf shaped blade from x, y: ang in degrees from straight up (right is positive), its tip bent by curve degrees"""
    l, r = [], []; px, py = x, y
    for i in range(n + 1):
        t = i / n; a = math.radians(ang + curve * t); w = wd * (base + (1 - base) * math.sin(min(1, t / .35) * math.pi / 2)) * (1 - t ** 1.7)
        l.append((px - math.cos(a) * w, py - math.sin(a) * w)); r.append((px + math.cos(a) * w, py + math.sin(a) * w)); px += math.sin(a) * ln / n; py -= math.cos(a) * ln / n
    return l + r[::-1]
def leafpts(x, y, ang, ln, wd, n=16):
    l, r = [], []; a = math.radians(ang); ux, uy = math.sin(a), -math.cos(a)
    for i in range(n + 1):
        t = i / n; w = wd * math.sin(math.pi * t ** .8) ** .9; cx, cy = x + ux * ln * t, y + uy * ln * t; l.append((cx + uy * w, cy - ux * w)); r.append((cx - uy * w, cy + ux * w))
    return l + r[::-1]

# ------------------------------------------------------------------ the rails: x -14..14, y 44..316; the rail itself is
# about -8..7 (the picture starts at 12), clear of the cost (above 44) and the attack and health (below 314)
RX, RY, RW, RH = -14, 42, 28, 272
T0, T1 = 47, 309
def rivet(f, x, y, r=1.7, m="brass"): f.add(f.disc((x, y, r)), m, r, shadow=.7, sh=.7)
def band(f, y, h=9, m="iron", x0=-9.5, x1=8.5, r="brass"):
    f.add(f.poly(box(x0, y - h / 2, x1, y + h / 2, 1)), m, 1.3, "bevel", up=1.4)
    if r: rivet(f, -5.4, y, 1.7, r); rivet(f, 4.6, y, 1.7, r)
def k_timber(f):
    rng = random.Random(3)
    def plank(x0, x1, y0, y1, m):
        top = [(x0 + (x1 - x0) * i / 5, y0 + rng.uniform(0, 5)) for i in range(6)]; bot = [(x1 - (x1 - x0) * i / 5, y1 - rng.uniform(0, 5)) for i in range(6)]
        f.add(f.poly(top + bot), m, 1.2, up=.9)
    plank(-7.5, -.3, T0 + 3, T1 - 5, "darkwood"); plank(-.2, 6.6, T0, 172, "wood"); plank(-.2, 6.6, 172.6, T1, "wood")
    for y in (76, 280): band(f, y, 10, "iron")
    for i in range(6): y = 164 + i * 3.1; f.add(*(lambda t: (t[0], "hide"))(f.tube([(-8.8, y + 1.4), (-4, y + .3), (4, y - .3), (8, y - 1.4)], 1.7)), height=f.tube([(-8.8, y + 1.4), (-4, y + .3), (4, y - .3), (8, y - 1.4)], 1.7)[1], shadow=.5, sh=.7)
def k_gear(f):
    f.add(f.poly(box(-7.5, T0, 6.5, T1, 1.5)), "darkiron", 1.6, "bevel", up=1.3)
    for a, b in ((52, 128), (150, 214), (236, 304)):
        m, h = f.tube([(-.5, a), (-.5, b)], 3.1); f.add(m, "copper", height=h, shadow=.8)
        for y in (a + 2, b - 2): f.add(f.poly(box(-5.2, y - 2.4, 4.2, y + 2.4, .8)), "brass", 1, "bevel", up=1.5)
    def cog(x, y, r, n, m="brass"):
        cut = f.disc((x, y, r * .36)); f.add(f.poly(gearpts(x, y, r, n)) & ~cut, m, 1.1, "bevel", up=1.4); rim = f.disc((x, y, r * .62)) & ~f.disc((x, y, r * .5)); f.add(rim, m, .6, up=1.2, shadow=.4, sh=.5)
        f.add(f.disc((x, y, r * .3)), "darkiron", 1.4, shadow=0)
    cog(1.5, 235, 7.2, 9, "bronze"); cog(-1.5, 222, 11.2, 12); cog(0, 140, 9.2, 10); cog(3, 126.6, 5.4, 8, "bronze")
def k_gothic(f):
    f.add(f.poly([(-7, 60), (-3.8, 53), (-.5, T0 - 2), (2.8, 53), (6, 60), (6, T1), (-7, T1)]), "stone", 1.8, "bevel", up=1.1)
    for y0, y1 in ((64, 122), (140, 216), (234, 292)):          # a pointed niche, cut in
        n = f.poly([(-3.2, y0 + 7), (-.5, y0), (2.2, y0 + 7), (2.2, y1), (-3.2, y1)]); f.add(n, "darkiron", 1.2, up=-1.0, shadow=0)
    for y in (131, 225):
        f.add(f.poly([(-7, y - 8), (-13, y), (-7, y + 8)]), "stone", 3, "ridge", up=.8); f.add(f.poly(box(-9, y - 5, 8, y + 5, 1.5)), "stone", 1.6, "bevel", up=1.3)
        f.add(f.poly([(-.5, y - 5), (4, y), (-.5, y + 5), (-5, y)]), "iron", 2.4, "ridge", up=1.1)
    for y in (300,): f.add(f.poly(box(-9, y - 4, 8, y + 6, 1.5)), "stone", 1.6, "bevel", up=1.3)
def k_scarlet(f):
    f.add(f.poly(box(-7, T0, 6, T1, 2)), "bronze", 1.5, up=1.2); f.add(f.poly(box(-4.6, T0 + 3, 3.6, T1 - 3, 1)), "crimsonpaint", 1.2, up=.7, shadow=0)
    for y in (76, 126, 230, 280): f.add(f.poly([(-.5, y - 8), (5.4, y), (-.5, y + 8), (-6.4, y)]), "bronze", 3, "ridge", up=1.0)
    y = 178; f.add(f.disc((-.5, y, 9.5)), "bronze", 2, "bevel", up=1.2); f.add(f.disc((-.5, y, 6.8)), "crimsonpaint", 1.5, up=.7, shadow=0)
    f.add(f.poly(box(-2, y - 14, 1, y + 14, .8), box(-8, y - 2.6, 7, y + .4, .8)), "brass", 1.2, up=1.3)
    for a in (y - 14, y + 14): f.add(f.disc((-.5, a, 2)), "brass", 2)
def k_dwarf(f):
    y = T0
    for i, h in enumerate((38, 44, 30, 38, 30, 44, 38)):
        f.add(f.poly(box(-7.6 - (i % 2) * .9, y + .6, 6.6, y + h - .6, 2.2)), "greystone", 2, "bevel", up=1.2, shadow=.6, sh=.6)
        if i % 2 == 0:      # a rune cut in (three kinds)
            c = y + h / 2; g = [[(-.5, c - 9), (-.5, c + 9)], [(-.5, c - 9), (3.6, c - 5)], [(-.5, c), (-4.6, c - 4)]] if i % 4 == 0 else [[(-.5, c - 9), (-.5, c + 9)], [(-4.6, c - 6), (-.5, c - 1), (3.6, c - 6)]] if i == 6 else [[(-3.6, c - 8), (2.6, c + 8)], [(2.6, c - 8), (-3.6, c + 8)]]
            r = np.zeros_like(f.a, bool)
            for q in g: r |= f.tube(q, .8)[0]
            f.add(r, "bronze", .8, up=-.7, shadow=0)
        y += h
    for c in (47 + 38 + 22, 309 - 38 - 22):
        f.add(f.poly(box(-9.6, c - 9, 8, c + 9, 2.4)), "bronze", 1.7, "bevel", up=1.3)
        k = f.poly([(-.8, c - 6.5), (5, c), (-.8, c + 6.5), (-6.6, c)]) & ~f.poly([(-.8, c - 3), (1.9, c), (-.8, c + 3), (-3.5, c)]); f.add(k, "brass", .9, up=1.2, shadow=.6, sh=.6)
def k_lava(f):
    rng = random.Random(6); y = T0; cells = []
    while y < T1 - 6:
        h = min(rng.uniform(17, 30), T1 - y); w0, w1 = -7.5 - rng.uniform(0, 3), 5.6 + rng.uniform(0, 1.6); s = rng.uniform(-3.4, 3.4)
        cells.append([(w0 + 2, y + .8), (rng.uniform(-3, 2), y + .4 + s * .3), (w1 - 1, y + 1.4 + s), (w1, y + h * .5), (w1 - 1.6, y + h - .8 + s * .6), (rng.uniform(-3, 2), y + h - .4), (w0 + 1, y + h - 1.6), (w0 - .6, y + h * .55)]); y += h
    core = f.poly(box(-5.4, T0 + 5, 4.4, T1 - 5, 2)); f.add(core, "basalt", 2); f.rgb[core] = np.array([.92, .27, .05])
    for c in cells: f.add(f.poly(c), "basalt", 2.4, up=1.1, shadow=0)
    hot = core & (edt(~np.any([f.poly(c) for c in cells], 0)) > 0); f.light(hot, (230, 70, 14), 1.4, .55, f.a > .5); f.light(hot, (255, 170, 70), .35, .28, f.a > .5)
    for y in (107, 247): f.add(f.poly(box(-9.6, y - 5, 8, y + 5, 1.6)), "darkiron", 1.5, "bevel", up=1.4); f.add(f.poly([(-.6, y - 4), (4, y), (-.6, y + 4), (-5.2, y)]), "gOrange", 2, "ridge", up=.9, shadow=0)
def vines(f, m, m2, amp, ph, turns):
    ys = np.linspace(T0 + 2, T1 - 2, 120); w = lambda t: 2.5 * (.55 + .45 * math.sin(math.pi * min(1, max(0, t))) ** .5)
    a = [(-.6 + amp * math.sin(ph + turns * math.pi * (y - T0) / (T1 - T0)), y) for y in ys]; b = [(-.6 - amp * math.sin(ph + turns * math.pi * (y - T0) / (T1 - T0)), y) for y in ys]
    n = int(turns); cutsize = len(ys)
    for pts, mm in ((a, m), (b, m2)): t = f.tube(pts, w); f.add(t[0], mm, height=t[1])
    for i in range(n):          # the first goes over the second at every other crossing
        if i % 2: q = a[int(cutsize * (i - .32 - ph / math.pi) / turns):int(cutsize * (i + .32 - ph / math.pi) / turns)]
        else: continue
        if len(q) > 3: t = f.tube(q, 2.4); f.add(t[0], m, height=t[1], shadow=.4)
    return a, b
def leaves(f, m, spots):
    for x, y, ang, ln, wd in spots:
        p = leafpts(x, y, ang, ln, wd); f.add(f.poly(p), m, 2, "ridge", up=.55, shadow=.7, sh=1); a = math.radians(ang); t = f.tube([(x, y), (x + math.sin(a) * ln * .9, y - math.cos(a) * ln * .9)], .35); f.add(t[0], "vine", height=t[1] * .8, shadow=0)
def k_vine(f):
    vines(f, "vine", "darkwood", 4.2, .3, 8)
    leaves(f, "leaf", [(1, 70, -128, 13, 3.6), (0, 74, 40, 11, 3.2), (-2, 108, -60, 11, 3.4), (1, 136, 30, 11, 3.2), (-1, 146, -140, 13, 3.6), (1, 186, -58, 12, 3.6), (0, 200, 140, 11, 3.2), (-1, 232, -132, 12, 3.4), (1, 262, 34, 11, 3.2), (-1, 272, -55, 12, 3.4), (0, 298, -150, 10, 3)])
    for x, y in ((-3, 160), (2, 88), (-3, 246)):
        for i in range(5): a = i * 72 + 10; f.add(f.poly(leafpts(x, y, a, 4.6, 1.7)), "crystal", 1.5, up=.6, shadow=.5, sh=.6)
        f.add(f.disc((x, y, 1.2)), "brass", 1.2, shadow=.4, sh=.4)
def k_coral(f):
    rng = random.Random(9); t = f.tube([(-1 + 1.6 * math.sin(y / 21), y) for y in np.linspace(T0 + 2, T1 - 2, 80)], lambda t: 3.6 - 1.2 * abs(t - .5)); f.add(t[0], "coral", height=t[1])
    for i, y in enumerate(range(58, 304, 15)):
        d = -1 if i % 2 else 1; x = -1 + 1.6 * math.sin(y / 21); L = rng.uniform(7, 10) if d < 0 else 6.2
        q = bez((x, y + 5), (x + d * L * .5, y + 3), (x + d * L * .75, y - 3), (x + d * L * .82, y - 9 - rng.uniform(0, 4))); t = f.tube(q, lambda t: 2.1 - .7 * t); f.add(t[0], "coral", height=t[1], sh=.9)
        q = bez((x + d * L * .6, y), (x + d * L * .4, y - 3), (x + d * L * .3, y - 5), (x + d * L * .3, y - 8)); t = f.tube(q, lambda t: 1.5 - .5 * t); f.add(t[0], "coral", height=t[1], shadow=.4, sh=.6)
    for y in (112, 178, 244):   # shells, each with a pearl
        for k in range(-3, 4): f.add(f.poly(blade(-.6, y + 5, k * 27, 11 - abs(k) * .5, 2.5, 0, .5)), "teal", 1.6, up=.9, shadow=.5, sh=.7)
        f.add(f.disc((-.6, y + 4.4, 2.7)), "pearl", 2.7)
def k_prison(f):
    f.add(f.poly(box(-7.2, T0, -4.4, T1, .6), box(3, T0, 5.8, T1, .6)), "darkiron", 1.4)
    i = 0; y = T0 + 6
    while y < T1 - 4:           # a chain, every other link seen from the side
        if i % 2 == 0: m = f.poly(box(-4.4, y - 7, 3, y + 7, 3.2)) & ~f.poly(box(-1.8, y - 4.4, .4, y + 4.4, 1)); f.add(m, "iron", 1.3, up=1.2)
        else: f.add(f.poly(box(-1.8, y - 7, .4, y + 7, 1)), "iron", 1.1, up=1.2)
        y += 9.6; i += 1
    for y in (62, 294): band(f, y, 9, "darkiron", r="iron")
    y = 178; f.add(f.poly(box(-10.5, y - 13, 8.5, y + 13, 3)), "iron", 2, "bevel", up=1.2); f.add(f.poly(box(-7.6, y - 10, 5.6, y + 10, 2)), "darkiron", 1, up=.8, shadow=0)
    hole = f.disc((-1, y - 2.4, 2.6)) | f.poly([(-2.2, y - 1), (.2, y - 1), (1.2, y + 6), (-3.2, y + 6)]); f.add(hole, "brass", .8, up=1, shadow=.4); f.add(f.disc((-1, y - 2.4, 1.6)) | f.poly([(-1.6, y - 1), (-.4, y - 1), (.2, y + 4.8), (-2.2, y + 4.8)]), "basalt", .8, up=-1, shadow=0)
    for x, yy in ((-8.4, y - 10.8), (6.4, y - 10.8), (-8.4, y + 10.8), (6.4, y + 10.8)): rivet(f, x, yy, 1.1, "iron")
def k_arcane(f):
    f.add(f.poly(box(-6.6, T0 + 4, 5.4, T1 - 4, 2.4)), "marble", 1.5, up=1.1); f.add(f.poly(box(-3.8, T0 + 8, 2.6, T1 - 8, 1.2)), "arcane", 1.2, up=-.6, shadow=0)
    for y in np.arange(66, 296, 14.6):
        r = f.tube([(-2.4, y - 3), (1.2, y), (-2.4, y + 3)] if int(y) % 2 else [(-.6, y - 3.4), (-.6, y + 3.4)], .55)[0]; f.light(r, (130, 105, 220), .8, .5, f.a > .5); f.light(r, (220, 205, 255), .25, .4, f.a > .5)
    for y in (98, 178, 258):
        for a, l, w in ((-62, 11, 2.6), (-118, 11, 2.6), (-90, 14, 2.4)): f.add(f.poly(blade(1, y, a, l, w, 0, .6)), "crystal", 3, "ridge", up=1.1)
        f.add(f.poly([(-.6, y - 13), (6.4, y), (-.6, y + 13), (-7.6, y)]), "marble", 1.5, "bevel", up=1.3); f.add(f.poly([(-.6, y - 9), (3.8, y), (-.6, y + 9), (-5, y)]), "crystal", 5, "ridge", up=1.2, shadow=.5)
def k_thorn(f):
    a, b = vines(f, "thorn", "darkwood", 3.6, .2, 6); rng = random.Random(2)
    for i, y in enumerate(range(58, 306, 13)):
        d = -1 if i % 3 != 1 else 1; ln = rng.uniform(9, 12.5) if d < 0 else 6.6; f.add(f.poly(blade(-1 + d * 1.5, y + 2, d * rng.uniform(58, 78), ln, 2.7, -d * 38, 1)), "bone" if i % 3 == 0 else "thorn", 3, "ridge", up=1)
    for y in (120, 236):
        for i in range(5): yy = y + i * 2.6; t = f.tube([(-7, yy + 1.2), (-1, yy - .4), (5.8, yy - 1.2)], 1.4); f.add(t[0], "hide", height=t[1], shadow=.5, sh=.6)
def k_orc(f):
    y = T0
    for i in range(6):
        h = (T1 - T0) / 6; f.add(f.poly([(-8, y + 4), (-5, y + .6), (5, y + .6), (6.4, y + 3), (6.4, y + h - 2), (4, y + h + 3), (-6, y + h + 3), (-8.6, y + h - 3)]), "darkiron", 2, "bevel", up=1.2); y += h
    for y in np.arange(58, 306, 43.6):
        f.add(f.poly(blade(-5, y + 11, -74, 10.5, 4.2, -14, 1)), "iron", 4, "ridge", up=1)
        rivet(f, 3.4, y, 1.5, "iron"); rivet(f, -4.6, y, 1.5, "iron")
    for y in (134, 222):
        for i in range(4): yy = y - 5 + i * 3.1; t = f.tube([(-9.2, yy + 1.2), (-1, yy), (7.4, yy - 1.2)], 1.7); f.add(t[0], "hide", height=t[1], shadow=.5, sh=.6)
        f.add(f.poly(blade(3.6, y + 14, -20, 26, 3.4, -46, .9)), "bone", 3, up=1)
def k_troll(f):
    y = T0
    for i, h in enumerate((30, 30, 30, 82, 30, 30, 30)):
        if h == 30: f.add(f.poly(box(-7 - (i % 2) * 1.8, y + .5, 6.4, y + h - .5, 1)), "sandstone", 1.8, "bevel", up=1.2, shadow=.6, sh=.6)
        if h == 30 and i % 2 == 0:
            c = y + 15; q = [(-4.6, c + 7), (-4.6, c - 7), (3.6, c - 7), (3.6, c + 4), (-1.6, c + 4), (-1.6, c - 3), (.8, c - 3)]; f.add(f.tube(q, .85)[0], "sandstone", .8, up=-1.1, shadow=0)
        elif h == 30: c = y + 15; f.add(f.poly([(-7.4, c), (-.8, c - 8), (5.6, c), (-.8, c + 8)]), "teal", 4, "ridge", up=.7, shadow=.4)
        y += h
    c = 178                     # a carved mask
    for d in (-1, 1):
        for a in (22, 52): f.add(f.poly(blade(-.8, c - 24, d * a if d < 0 or a < 40 else 34, 20 if a < 40 else 15, 3.2)), "teal" if a > 40 else "bronze", 3, "ridge", up=.8)
    f.add(f.poly([(-10.5, c - 28), (8.6, c - 28), (9.6, c - 6), (6, c + 22), (-.8, c + 34), (-8, c + 22), (-12, c - 6)]), "sandstone", 3, up=1.2)
    f.add(f.poly([(-9, c - 14), (-2.4, c - 10), (-3.4, c - 4), (-8.6, c - 7)], [(7.2, c - 14), (.8, c - 10), (1.8, c - 4), (6.8, c - 7)]), "basalt", 1, up=-1, shadow=0)
    f.light(f.disc((-5.6, c - 8.4, 1.1), (3.8, c - 8.4, 1.1)), (255, 190, 80), .5, .9, f.a > .5)
    f.add(f.poly([(-2.4, c - 8), (.8, c - 8), (2.6, c + 7), (-4.2, c + 7)]), "sandstone", 2, "ridge", up=1.2, shadow=.5, sh=.7); f.add(f.poly(box(-6.6, c + 12, 5, c + 18, 1.6)), "basalt", 1, up=-1, shadow=0)
    for x in (-5, 3.4): f.add(f.poly(blade(x, c + 20, 0, 13, 1.9)), "bone", 2, up=.9, shadow=.6, sh=.6)
    f.add(f.poly(box(-9, c - 25, 7.4, c - 20, 1)), "bronze", 1.2, up=1.1)
def k_elven(f):
    f.add(f.poly(box(-4.6, T0 + 8, 3.6, T1 - 8, 1)), "marble", 2.6, up=1)
    for x in (-2.2, .9): f.add(f.poly(box(x - .35, T0 + 14, x + .35, T1 - 14)), "stone", .5, up=-.7, shadow=0)
    for y0, sgn in ((T0 + 2, 1), (T1 - 2, -1)):
        for d in (-1, 1):
            q = bez((-.5, y0 + sgn * 26), (-.5 + d * 9, y0 + sgn * 20), (-.5 + d * 9, y0 + sgn * 4), (-.5 + d * 2.4, y0 + sgn * 4)); t = f.tube(q, lambda t: 1.7 - .6 * t); f.add(t[0], "silver", height=t[1])
        f.add(f.poly(leafpts(-.5, y0 + sgn * 17, 0 if sgn > 0 else 180, 18, 3)), "silver", 3, "ridge", up=.8)
    for y in (112, 178, 244):
        for sgn in (-1, 1):
            for d, ln in ((-1, 17), (1, 13)): f.add(f.poly(blade(-.5, y + sgn * 1, d * 34 if sgn < 0 else 180 - d * 34, ln * 1.25, 2.6, -d * 48 if sgn < 0 else d * 48, .6)), "silver", 3, "ridge", up=.9)
        f.add(f.disc((-.5, y, 6.4)), "silver", 1.6, "bevel", up=1.3); f.add(f.disc((-.5, y, 4.2)), "gMoon", 4.2, up=.7, shadow=0)
def k_jungle(f):
    for x, r in ((-4.2, 3.2), (2.6, 2.9)):
        t = f.tube([(x, T0 + 1), (x, T1 - 1)], r); f.add(t[0], "bamboo", height=t[1])
        for y in range(70 if x < 0 else 58, 306, 31): f.add(f.poly(box(x - r - .7, y - 1.4, x + r + .7, y + 1.4, .7)), "bamboo", 1.2, up=1.3, shadow=.6, sh=.6)
    for y in (118, 238):
        for i in range(4): yy = y - 5 + i * 3; t = f.tube([(-8.4, yy + 1), (-1, yy), (6.4, yy - 1)], 1.6); f.add(t[0], "vine", height=t[1], shadow=.5, sh=.6)
    leaves(f, "jungle", [(0, 126, -150, 18, 4.2), (0, 122, 150, 14, 3.4), (-1, 112, -34, 18, 4.2), (1, 112, 26, 15, 3.4), (0, 246, -148, 18, 4.2), (0, 244, 152, 14, 3.4), (-1, 232, -36, 18, 4.2), (1, 232, 24, 15, 3.4), (-3, 58, -152, 16, 3.8), (-3, 300, -30, 17, 3.8)])
    y = 178
    for i in range(12): f.add(f.poly(blade(-.8, y, i * 30, 12.6 if i % 2 == 0 else 10.4, 2.2, 0, 1)), "bronze", 2, "ridge", up=1, shadow=.4, sh=.6)
    f.add(f.disc((-.8, y, 7)), "brass", 1.8, "bevel", up=1.3); f.add(f.disc((-.8, y, 4.4)), "gGreen", 4.4, up=.6, shadow=0)
def k_dragon(f):
    f.add(f.poly(box(-7, T0 + 4, 6, T1 - 4, 3)), "scale", 2)
    y = T1 - 6
    while y > T0 + 2:           # overlapping scales, each row over the one below
        for x in (-6, .2, 5): f.add(f.poly([(x - 3.8, y - 12), (x + 3.8, y - 12), (x + 4, y - 4), (x, y + 4.5), (x - 4, y - 4)]), "scale", 3.4, "ridge", up=.75, shadow=.8, sh=.8)
        y -= 9
        for x in (-3, 3): f.add(f.poly([(x - 3.8, y - 12), (x + 3.8, y - 12), (x + 4, y - 4), (x, y + 4.5), (x - 4, y - 4)]), "scale", 3.4, "ridge", up=.75, shadow=.8, sh=.8)
        y -= 9
    for yy, k in ((84, 1), (130, .9), (176, 1.1), (222, .9), (268, 1)): f.add(f.poly(blade(-4, yy + 10, -58, 13 * k, 3.6, -44, 1)), "bone", 3, up=1, sh=1.2)
    for yy in (108, 246): f.add(f.poly(box(-9, yy - 4, 7.6, yy + 4, 2)), "darkiron", 1.5, "bevel", up=1.3); f.add(f.disc((-.7, yy, 2.7)), "gRed", 2.7, up=.8, shadow=0)
RAILS = {n[2:]: v for n, v in list(globals().items()) if n.startswith("k_")}

# ------------------------------------------------------------------ the crests: the left half, x -14..128, y -46..50
# (mirrored on the right; only the Artifact's broken crown has a right half of its own)
CX, CY, CW, CH = -14, -46, 142, 96
BX, BY, BW, BH = -14, 306, 62, 62         # the lower left corner
TOP = (0, -.66, .62)                      # light from straight above: the mirrored half is lit the same
METAL = ("iron", "bronze", "silver", "gold", "sungold", "crimson", "whitegold")
GEMS = (None, None, "gBlue", "gViolet", "gOrange", "gRed", "gWhite")
def corner(f, t, bottom=False):
    """the part on a card's corner; bottom: the lower left one (drawn the right way up for the light)"""
    Y = (lambda y: 358 - y) if bottom else (lambda y: y); P = lambda q: [(x, Y(y)) for x, y in q]; m = METAL[t - 1]
    if t == 1: f.add(f.poly(P([(-1.5, 15), (-1.5, 6), (6, -1.5), (15, -1.5), (13, 2.4), (7, 2.4), (2.4, 7), (2.4, 13)])), m, 1.3, "bevel", up=1.2); return
    if t == 2:
        f.add(f.poly(P([(-2, 22), (-2, 6), (6, -2), (22, -2), (17, 2.6), (7.6, 2.6), (2.6, 7.6), (2.6, 17)])), m, 1.4, "bevel", up=1.2)
        f.add(f.disc((2.2, Y(2.2), 7)), m, 1.6, "bevel", up=1.3); f.add(f.disc((2.2, Y(2.2), 4.6)), m, 4.6, up=.9, shadow=.6, sh=.6); return
    ln = {3: 40, 4: 42, 5: 43, 6: 46, 7: 45}[t]
    if t == 6:                  # the Artifact's: hacked and jagged
        f.add(f.poly(P([(-4, 47), (-6, 32), (-3, 27), (-7, 16), (-5, -2), (-9, -8), (0, -5), (18, -7), (25, -3), (34, -6), (47, -4), (40, 1), (31, 2), (27, 4.6), (20, 2), (8, 5), (4.6, 10), (2, 20), (4.4, 27), (1, 32), (1, 41)])), m, 2.2, "ridge", up=.95)
        for q in ([(-5, 34), (-1.5, 30), (-3, 27)], [(28, -5), (24, -1), (27, 3)]): f.add(f.tube(P(q), .5)[0], "darkiron", .6, up=-1, shadow=0)
        f.add(f.poly(P([(1, -6.4), (7.4, 1), (1, 8.4), (-5.4, 1)])), "gRed", 4, "ridge", up=1, shadow=.7, sh=.7); return
    e = -5
    f.add(f.poly(P([(e, ln - 8), (e, 3), (3, e), (ln - 8, e), (ln, -1.4), (ln - 7, 3.2), (12, 3.2), (3.2, 12), (3.2, ln - 7), (-1.4, ln)])), m, 1.8, "bevel", up=1.4)
    f.add(f.poly(P([(e + 2.6, ln - 11), (e + 2.6, 4.4), (4.4, e + 2.6), (ln - 11, e + 2.6), (ln - 14, -.4), (6.6, -.4), (-.4, 6.6), (-.4, ln - 14)])), m, .8, up=-.8, shadow=0)
    if t >= 5:                  # a curl at the end of each arm
        for q in (bez((ln - 10, -1), (ln + 2, -4), (ln + 5, 5), (ln - 3, 5.4)), bez((-1, ln - 10), (-4, ln + 2), (5, ln + 5), (5.4, ln - 3))):
            h = f.tube(P(q), lambda t: 1.9 - .8 * t); f.add(h[0], m, height=h[1])
    if t == 7:                  # and a thorn off the corner
        f.add(f.poly(P([(-9.6, -9.6), (9, -4), (4, 4), (-4, 9)])), m, 5, "ridge", up=1)
    if t >= 3:
        r = {3: 3.4, 4: 4, 5: 4.4, 7: 5}[t]; q = [(1, 1 - r * 1.7), (1 + r * 1.7, 1), (1, 1 + r * 1.7), (1 - r * 1.7, 1)]; f.add(f.poly(P(q)), m, 1.4, "bevel", up=1.4)
        f.add(f.poly(P([(1 + (x - 1) * .62, 1 + (y - 1) * .62) for x, y in q])), GEMS[t - 1], 4, "ridge", up=1.1, shadow=0)
def rail(f, x0, y0, x1, y1, m, w=2.2):
    """the moulding along the card's top edge, from the middle out to a point"""
    f.add(f.poly([(x0, y0 - w), (x1 + 12, y1 - w), (x1, y1), (x1 + 12, y1 + w), (x0, y0 + w)]), m, 1.5, up=1.2)
def cradle(f, m, r=18.4, w=3.4):
    """a ring round the card's kind emblem (radius 15 at 128, 9)"""
    f.add(f.disc((128, 9, r)) & ~f.disc((128, 9, r - w)), m, 1.7, up=1.3)
def feather(f, x, y, ang, ln, wd, m, c=-24): f.add(f.poly(blade(x, y, ang, ln, wd, c, .7)), m, 5, "ridge", up=1, sh=1)
def top_epic(f, m, g):
    rail(f, 128, -.6, 74, -.6, m, 2.4)
    f.add(f.poly([(128, -21), (121, -12), (108, -8.6), (92, -5.4), (86, -.8), (128, 4)] + [(128, -21)]), m, 2, "bevel", up=1.4)
    h = f.tube(bez((112, -6), (100, -13), (88, -10), (93, -4)), lambda t: 1.9 - .7 * t); f.add(h[0], m, height=h[1])
    cradle(f, m); f.add(f.poly([(128, -27), (133.6, -17), (128, -7), (122.4, -17)]), m, 1.5, "bevel", up=1.5); f.add(f.poly([(128, -23.4), (131.6, -17), (128, -10.6), (124.4, -17)]), g, 4, "ridge", up=1.2, shadow=0)
def top_legend(f, m, g):
    rail(f, 128, -.6, 62, -.6, m, 2.6)
    for i, (x, y, a, ln, w) in enumerate(((104, 1, -84, 52, 3.4), (106, -1, -74, 46, 3.6), (109, -3, -62, 38, 3.7), (113, -5, -48, 29, 3.6))): feather(f, x, y, a, ln, w, m, 14)
    f.add(f.poly([(128, -30), (121, -17), (112, -11), (100, -8), (96, -1), (108, 5), (128, 5)]), m, 2.2, "bevel", up=1.5)
    h = f.tube(bez((118, -10), (108, -16), (99, -9), (106, -4)), lambda t: 2 - .7 * t); f.add(h[0], m, height=h[1])
    cradle(f, m, 19, 3.8); f.add(f.poly([(128, -37), (135, -22), (128, -7.6), (121, -22)]), m, 1.6, "bevel", up=1.6); f.add(f.poly([(128, -31.6), (132.4, -22), (128, -12.4), (123.6, -22)]), g, 5, "ridge", up=1.2, shadow=0)
def top_mythic(f, m, g, ring=True):
    rail(f, 128, -.6, 58, -.6, m, 3)
    for a, ln, w, x in ((-80, 50, 3.4, 102), (-66, 40, 3.2, 100), (-70, 58, 3.6, 104), (-52, 40, 3.4, 105)): feather(f, x, 2, a, ln, w, m, 8)
    # the crown's points, tall and short by turns, over the wings
    for x, a, ln, w in ((92, -34, 21, 4.4), (108, -24, 25, 4.6), (100, -29, 31, 5.4), (119, -12, 28, 4.6), (113, -17, 37, 6)): feather(f, x, 0, a, ln, w, m, 6)
    f.add(f.poly(blade(128, 0, 0, 45, 8.4, 0, .8)), m, 8, "ridge", up=1)
    f.add(f.poly([(128, -13), (108, -10.6), (90, -5.6), (82, 0), (90, 3.6), (128, 6)]), m, 2, "bevel", up=1.6)
    for x, y, c, r in ((112, -4.4, "gPink", 2.9), (101, -2.4, "gCyan", 2.5), (92, -.8, "gGreen", 2.1)): f.add(f.disc((x, y, r + 1)), m, 1, up=1.3, shadow=.5, sh=.5); f.add(f.disc((x, y, r)), c, r, up=.9, shadow=0)
    if ring: cradle(f, m, 19.6, 4.2)
    f.add(f.poly([(128, -33), (134.6, -20.4), (128, -8), (121.4, -20.4)]), m, 1.4, "bevel", up=1.6); f.add(f.poly([(128, -28.4), (132.2, -20.4), (128, -12.4), (123.8, -20.4)]), g, 5, "ridge", up=1.2, shadow=0)
def top_artifact(f, m, g, side):
    """a crown broken on one side: side -1 the tall half, 1 what is left of the other (drawn mirrored)"""
    if side < 0:
        rail(f, 128, -.6, 70, -.6, m, 2.4)
        for x, a, ln, w, c in ((84, -52, 23, 4.2, 26), (97, -30, 37, 5.4, 18), (111, -14, 27, 4.8, -14), (121, -9, 44, 6.4, 10)): feather(f, x, 1, a, ln, w, m, c)
        f.add(f.poly([(130, -13), (112, -10), (88, -6), (76, .6), (92, 4), (130, 5)]), m, 2, up=1.4); f.add(f.disc((104, -2.6, 3.6)), m, 1.2, up=1.3, shadow=.5); f.add(f.disc((104, -2.6, 2.5)), g, 2.5, up=.9, shadow=0)
        cradle(f, m, 19, 3.8)
    else:                       # snapped off: a stump, a leaning shard and one piece hanging loose
        f.add(f.poly([(126, -13), (117, -11), (113, -15.4), (110, -7), (106, -9.4), (104, -1), (100, 1), (108, 4.6), (126, 5)]), m, 2, "ridge", up=1.1); cradle(f, m, 19, 3.8)
        f.add(f.poly([(97, -14), (91, -26), (87, -12), (78, -8), (88, -2), (96, -6)]), m, 4, "ridge", up=1.1); f.add(f.poly([(72, 1.4), (64, -10), (59, -1.4), (48, .6), (60, 4)]), m, 3, "ridge", up=1.1)
        f.add(f.poly([(112, -24), (106, -33), (104, -23), (108, -19)]), m, 3, "ridge", up=1.1)
def crest(t, side=-1):
    f = Forge(CX, CY, CW, CH, TOP); m, g = METAL[t - 1], GEMS[t - 1]; corner(f, t)
    if t == 4: top_epic(f, m, g)
    elif t == 5: top_legend(f, m, g)
    elif t == 6: top_artifact(f, m, g, side)
    elif t == 7: top_mythic(f, m, g, side < 1)
    return f.out()
def foot(t): f = Forge(BX, BY, BW, BH, TOP); corner(f, t, True); return f.out()
def side(k): f = Forge(RX, RY, RW, RH); RAILS[k](f); return f.out()

def blp(im, name):
    sp = importlib.util.spec_from_file_location("itempack", os.path.join(ROOT, "tools", "items", "pack.py")); P = importlib.util.module_from_spec(sp); sp.loader.exec_module(P)
    # (the colour runs on under the clear parts, so no dark line shows at an edge)
    a = np.asarray(im, np.float32); al = a[..., 3:] / 255; num, den = a[..., :3] * al, al.copy()
    for r in (1, 2, 4): num2, den2 = blur(num, r), blur(den, r); k = den < .02; num = np.where(k, num2, num); den = np.where(k, den2, den)
    im = Image.fromarray(np.dstack([np.clip(num / np.maximum(den, 1e-4), 0, 255), a[..., 3]]).astype(np.uint8)); P.blp(im, os.path.join(ROOT, "Media", "Arcade", name))
if __name__ == "__main__":
    only = [a for a in sys.argv[2:]] if len(sys.argv) > 2 else None
    names = sorted(RAILS); assert names == kits.KITS, (names, kits.KITS)
    R = Image.new("RGBA", (1024, 1024)); C = Image.new("RGBA", (1024, 1024)); W = Image.new("RGBA", (1024, 1024))
    for i, k in enumerate(names):
        if only and k not in only: continue
        R.paste(side(k), (4 + i * 64, 2))
    for i in range(9):          # 1..7, then the Artifact's right half, then the Mythic's crown with no ring (a boss stands in front of it)
        if only and "crest" not in only: break
        C.paste(crest(6, 1) if i == 7 else crest(7, 1) if i == 8 else crest(i + 1), (2 + i % 3 * 292, 2 + i // 3 * 200))
        if i < 7: C.paste(foot(i + 1), (2 + i * 128, 2 + 3 * 200))
    if not only: blp(R, "BordersRails.blp"); blp(C, "BordersCrests.blp")
    if len(sys.argv) > 1:
        o = Image.new("RGBA", (2048, 1024), (24, 20, 18, 255)); o.alpha_composite(R); o.alpha_composite(C, (1024, 0)); o.convert("RGB").save(sys.argv[1])
    print("rails", len(names), "crests 7")
