"""The foil patterns of the card finishes (ArcadeFoils.lua): Media/Arcade/Foil2_*.blp and .tga. Run at the repo root in WSL:
    python3 tools/arcade/art_foils.py [name ...]
A pattern file is a shape: white, with the shape in its alpha. The game lays it as a mask over a sheet of colours that
slides under it, so each rune, line or facet changes colour as the card moves. The gold leaf is a painting of its own,
with two more files that hold only the light on its raised parts, one lit from the left and one from the right."""
import os, sys, importlib.util
import numpy as np
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "..", "..", "Media", "Arcade")
sp = importlib.util.spec_from_file_location("itempack", os.path.join(HERE, "..", "items", "pack.py")); IP = importlib.util.module_from_spec(sp); sp.loader.exec_module(IP)

# (a few pieces of scipy, which this computer's Python does not have)
def gaussian_filter(a, s, mode="reflect"):
    s = s if isinstance(s, tuple) else (s, s); h, w = a.shape; py, px = (0, 0) if mode == "wrap" else (int(4 * s[0]) + 1, int(4 * s[1]) + 1)
    py, px = min(py, h), min(px, w); b = np.pad(a, ((py, py), (px, px)), "symmetric") if py else a; fy, fx = np.fft.fftfreq(b.shape[0])[:, None], np.fft.rfftfreq(b.shape[1])
    out = np.fft.irfft2(np.fft.rfft2(b) * np.exp(-2 * np.pi ** 2 * (fy * fy * s[0] ** 2 + fx * fx * s[1] ** 2)), b.shape); return out[py:py + h, px:px + w]
def nearest(p, q):
    """the distance from each q to the nearest point of p, and which it is"""
    p = p.astype(np.float32); D, I = [], []
    for k in range(0, len(q), 65536):
        c = q[k:k + 65536].astype(np.float32); d = ((c[:, None] - p[None]) ** 2).sum(-1); i = d.argmin(1); I.append(i); D.append(np.sqrt(d[np.arange(len(c)), i]))
    return np.concatenate(D), np.concatenate(I)
def triangles(p):
    """Delaunay triangles, one point at a time (Bowyer and Watson)"""
    m = len(p); q = np.vstack([p, [(-30, -20), (30, -20.5), (.3, 40)]]); T = [(m, m + 1, m + 2)]
    def circ(t):
        (ax, ay), (bx, by), (cx, cy) = q[list(t)]; d = 2 * (ax * (by - cy) + bx * (cy - ay) + cx * (ay - by)); A, B, C = ax * ax + ay * ay, bx * bx + by * by, cx * cx + cy * cy
        ux, uy = (A * (by - cy) + B * (cy - ay) + C * (ay - by)) / d, (A * (cx - bx) + B * (ax - cx) + C * (bx - ax)) / d; return ux, uy, (ax - ux) ** 2 + (ay - uy) ** 2
    O = {T[0]: circ(T[0])}
    for i in range(m):
        bad = [t for t, (x, y, r) in O.items() if (q[i][0] - x) ** 2 + (q[i][1] - y) ** 2 < r]; E = {}
        for t in bad:
            for e in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])): k = tuple(sorted(e)); E[k] = E.get(k, 0) + 1
            del O[t]
        for (a, b), c in E.items():
            if c == 1: O[(a, b, i)] = circ((a, b, i))
    return np.array([t for t in O if max(t) < m])

def save(name, rgb, a, tga=False):
    im = Image.fromarray(np.dstack([rgb, a]).clip(0, 1).__mul__(255).round().astype(np.uint8), "RGBA")
    if tga: im.save(os.path.join(OUT, "Foil2_%s.tga" % name))
    else: IP.blp(im, os.path.join(OUT, "Foil2_%s.blp" % name))
    print(name, im.size)
def shape(name, a, tga=False): save(name, np.ones(a.shape + (3,)), a, tga)
def noise(n, s, seed, wrap=True):
    r = np.random.RandomState(seed).randn(n, n); g = gaussian_filter(r, s, mode="wrap" if wrap else "reflect"); return g / np.abs(g).max()
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def grid(n): y, x = np.mgrid[0:n, 0:n]; return (x + .5) / n, (y + .5) / n

# ---- the colours that slide under the shapes: two turns each way, so half a sheet moves without a seam
def ramp(stops, t):
    s = np.array(stops, float); n = len(s); t = (t % 1) * n; i = t.astype(int) % n; f = (t - np.floor(t))[..., None]; f = f * f * (3 - 2 * f); return s[i] * (1 - f) + s[(i + 1) % n] * f
def colours():
    u, v = grid(256)
    save("Spectrum", ramp([(.36, .93, 1), (.45, 1, .66), (1, .94, .5), (1, .56, .66), (.86, .56, 1), (.46, .64, 1)], 2 * u + 2 * v), np.ones((256, 256)), True)
    # (the ley lines: a pulse of pale light in teal, mint and blue)
    t = 2 * u + 2 * v; k = .5 + .5 * np.cos(2 * np.pi * 2 * t); rgb = ramp([(.16, .82, .80), (.42, 1, .74), (.28, .62, 1)], t); k = (k ** 2)[..., None]
    save("Aurora", rgb * (.62 + .38 * k) * (1 - k) + np.array([.92, 1, .93]) * k, .5 + .5 * k[..., 0], True)

# ---- the masks: where on the picture a foil may show, and the band of light
def masks():
    n = 128; u, v = grid(n); d = np.minimum(np.minimum(u, 1 - u), v)
    shape("MaskAll", smooth(0, .05, d) * (1 - .75 * smooth(.62, 1, v)) * (1 - .35 * np.exp(-(((u - .5) / .2) ** 2 + ((v - .6) / .34) ** 2))), True)
    # (the gold leaf: whole, thinning out over the ground at the creature's feet)
    shape("MaskLeaf", smooth(0, .03, d) * (1 - .8 * smooth(.66, 1, v)), True)
    # (a place's picture: only its sky and upper edges)
    e = smooth(.2, .62, np.hypot((u - .5) / .62, (v - .74) / .8)); shape("MaskEdge", smooth(0, .04, d) * e * (1 - smooth(.5, .85, v)), True)
    # (a Full art print: gone before the name)
    shape("MaskFull", smooth(0, .03, d) * (1 - smooth(.34, .56, v)) * (1 - .3 * np.exp(-(((u - .5) / .2) ** 2 + ((v - .34) / .16) ** 2))), True)
    e = smooth(.24, .6, np.hypot((u - .5) / .62, (v - .4) / .62)); shape("MaskFullEdge", smooth(0, .03, d) * e * (1 - smooth(.32, .54, v)), True)
    # (the band: a bright core and a long soft side, leaning)
    x = (u - .5) + (v - .5) * .34; shape("Band", np.clip(np.exp(-(x / .055) ** 2) + .55 * np.exp(-(x / .13) ** 2), 0, 1) * smooth(0, .08, np.minimum(u, 1 - u)), True)

# ---- Holo: runes. Each is cut by hand from straight strokes, as they were into wood
RUNES = ["M1 0V8M1 1L4 3L1 5", "M1 0V8M1 0L4 2V8", "M1 0V8M1 2L4 4L1 6", "M1 0V8M1 3L4 0M1 5L4 2", "M1 0V8L1 0L4 2L1 4L4 8", "M4 0L1 4L4 8", "M0 0L4 8M4 0L0 8", "M1 0V8M1 0L4 2L1 4", "M0 0V8M4 0V8M0 3L4 5",
    "M2 0V8M0 3L4 5", "M2 0V8M0 2L2 0L4 2", "M1 8V0L4 3V8", "M2 0V8M0 0L2 3L4 0", "M0 8V0L2 3L4 0V8", "M2 0L4 3L2 6L0 3ZM2 6L0 8M2 6L4 8", "M0 0V8L4 0V8L0 0", "M2 1L4 4L2 7L0 4Z", "M1 0V8M1 0L4 3", "M3 0L1 3L3 5L1 8", "M2 0V8M0 8L2 5L4 8"]
def rune(dr, k, cx, cy, h, ang, w, S):
    import re
    p, cur, start = [], None, None
    for c, a in re.findall(r"([MLVZ])([^MLVZ]*)", RUNES[k]):
        q = [float(z) for z in a.split()]
        if c == "M": cur = start = (q[0], q[1])
        else:
            nx = (q[0], q[1]) if c == "L" else ((cur[0], q[0]) if c == "V" else start); p.append((cur, nx)); cur = nx
    ca, sa = np.cos(ang), np.sin(ang); f = lambda q: ((cx + ((q[0] - 2) * ca - (q[1] - 4) * sa) * h / 8) * S, (cy + ((q[0] - 2) * sa + (q[1] - 4) * ca) * h / 8) * S)
    for a, b in p:
        a, b = f(a), f(b); d = np.hypot(b[0] - a[0], b[1] - a[1]) + 1e-6; nx, ny = -(b[1] - a[1]) / d, (b[0] - a[0]) / d; ex, ey = (b[0] - a[0]) / d, (b[1] - a[1]) / d; r = w * S / 2; q = r * .75
        dr.polygon([(a[0] - ex * r, a[1] - ey * r), (a[0] + nx * r, a[1] + ny * r), (b[0] + nx * q, b[1] + ny * q), (b[0] + ex * r, b[1] + ey * r), (b[0] - nx * q, b[1] - ny * q), (a[0] - nx * r, a[1] - ny * r)], fill=255)
def scatter(n, r, seed, tries=9000):
    g, p = np.random.RandomState(seed), []
    for _ in range(tries):
        q = g.uniform(r * .4, n - r * .4, 2)
        if all((q[0] - o[0]) ** 2 + (q[1] - o[1]) ** 2 > r * r for o in p): p.append(q)
    return p
def runes():
    n, S = 512, 4
    for name, gap, size, w, seed in (("RunesA", 66, (34, 46), 4.4, 5), ("RunesB", 40, (13, 20), 2.5, 11)):
        g = np.random.RandomState(seed); A = np.zeros((n, n)); last = -1
        lev = [Image.new("L", (n * S, n * S)) for _ in range(4)]; dr = [ImageDraw.Draw(l) for l in lev]
        for i, (x, y) in enumerate(scatter(n, gap, seed)):
            j = i % 4; k = g.randint(len(RUNES)); k = (k + 1) % len(RUNES) if k == last else k; last = k
            if name == "RunesB" and i % 3 == 0:   # (a fleck of foil between the small ones)
                r = g.uniform(1.6, 3.4) * S; dr[j].polygon([(x * S, y * S - r * 1.7), (x * S + r, y * S), (x * S, y * S + r * 1.7), (x * S - r, y * S)], fill=255); continue
            rune(dr[j], k, x, y, g.uniform(*size), g.uniform(-.38, .38), w, S)
        for l, k in zip(lev, (1, .82, .66, .5)): A = np.maximum(A, np.asarray(l.resize((n, n), Image.LANCZOS), float) / 255 * k)
        shape(name, np.clip(A + .3 * gaussian_filter(A, 5), 0, 1))

# ---- Full art: ley lines, the level lines of a rolling field, drawn at an even thickness
def ley():
    n = 512; u, v = grid(n)
    def lines(f, count, w, major):
        f = f * count; gy, gx = np.gradient(f); g = np.hypot(gx, gy) + 1e-5; k = np.round(f); d = np.abs(f - k) / g; big = (k % major) == 0
        return np.clip((np.where(big, w * 2.1, w) - d) + .5, 0, 1) * np.where(big, 1, .62) * smooth(.004, .02, g)
    wx, wy = u + .10 * noise(n, 70, 3), v + .10 * noise(n, 70, 4)
    f = np.zeros((n, n))
    for x, y, r, h in ((.24, .27, .20, 1.0), (.80, .20, .16, -.85), (.70, .66, .22, .75), (.16, .78, .2, -.7), (.5, .02, .2, .5)): f += h * np.exp(-(((wx - x) ** 2 + (wy - y) ** 2) / (2 * r * r)))
    f += .22 * noise(n, 46, 8) + .5 * wy
    A = lines(f, 17, .85, 4); shape("LeyA", np.clip(A + .28 * gaussian_filter(A, 4), 0, 1))
    # (the power itself: broad soft streams that follow the same field)
    s = (.5 + .5 * np.cos(2 * np.pi * f * 2.1)) ** 5; shape("LeyB", s * (.55 + .45 * noise(n, 30, 9)).clip(0, 1))

# ---- cut crystal: two sets of facets, and the bright cuts between them
def crystal():
    n = 512; u, v = grid(n); P = np.stack([u, v], -1).reshape(-1, 2)
    def cut(k, r, seed):
        g = np.random.RandomState(seed); p = np.array(scatter(1000, r, seed, 4000)) / 1000; e = np.linspace(-.05, 1.05, k); p = np.vstack([p, [(a, -.05) for a in e], [(a, 1.05) for a in e], [(-.05, a) for a in e[1:-1]], [(1.05, a) for a in e[1:-1]]])
        p = p + g.uniform(-1e-4, 1e-4, p.shape); T = triangles(p); s, b = np.zeros(len(P), int), np.zeros((len(P), 3))
        for k, t in enumerate(T):
            (ax, ay), (bx, by), (cx, cy) = p[t]; d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy); w0 = ((by - cy) * (P[:, 0] - cx) + (cx - bx) * (P[:, 1] - cy)) / d; w1 = ((cy - ay) * (P[:, 0] - cx) + (ax - cx) * (P[:, 1] - cy)) / d; w2 = 1 - w0 - w1
            m = (w0 >= 0) & (w1 >= 0) & (w2 >= 0); s[m] = k; b[m] = np.stack([w0, w1, w2], 1)[m]
        # (each facet is a flat plane that catches the light its own way: a level, and a slope across it)
        m = len(T); lev = g.beta(.75, 1.15, m); dr = g.uniform(-1, 1, (m, 2)); c = p[T].mean(1); sl = ((P - c[s]) * dr[s]).sum(1) * 2.6
        q = p[T[s]]; e1, e2 = q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]; ar = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]); h = np.stack([b[:, i] * ar / np.linalg.norm(q[:, (i + 1) % 3] - q[:, (i + 2) % 3], axis=1) for i in range(3)], 1).min(1) * n
        return np.clip(lev[s] + sl, .03, 1).reshape(n, n), h.reshape(n, n), lev[s].reshape(n, n)
    a, ha, la = cut(5, 175, 6); b, hb, lb = cut(4, 260, 14)
    shape("FacetA", np.clip(a * .92, 0, 1)); shape("FacetB", np.clip(b * .92, 0, 1))
    e = np.clip(1.25 - ha, 0, 1) * (.4 + .6 * la) + .35 * np.clip(1 - np.abs(ha - 5) / 3, 0, 1) * smooth(.45, .9, la) + .5 * np.clip(1.1 - hb, 0, 1) * lb
    shape("FacetE", np.clip(e, 0, 1))

# ---- Gilded: gold leaf laid on a dark red ground, hammered, with a tooled halo as on an old panel painting
def leaf():
    n, N = 512, 1024; u, v = grid(N); cx, cy = .5, .40; x, y = (u - cx), (v - cy); r = np.hypot(x, y); th = np.arctan2(y, x)
    px = np.stack([u, v], -1).reshape(-1, 2)
    # hammer marks: shallow round dimples that cut into each other
    p = np.array(scatter(1000, 40, 2, 14000)) / 1000; d, i = nearest(p, px); g = np.random.RandomState(4); dim = (d / .034) ** 2; H = np.minimum(dim, 1.2).reshape(N, N) * .0034 * (.6 + .4 * g.uniform(0, 1, len(p))[i].reshape(N, N))
    # the halo: two raised rings with a row of punched beads between them, and a plain burnished disc inside
    ring = lambda q, w: np.exp(-((r - q) / w) ** 2)
    R = .235; inside = 1 - smooth(R - .006, R, r); H = H * (1 - .8 * inside)
    H += .010 * ring(R, .0062) + .010 * ring(R + .046, .0062) + .005 * ring(R - .018, .003)
    k = 46; a = (th / (2 * np.pi) * k) % 1 - .5; bx, by = a * 2 * np.pi * (R + .023) / k, r - (R + .023); H += .012 * np.sqrt(np.clip(1 - (bx ** 2 + by ** 2) / .0115 ** 2, 0, 1))
    # rays: long and short by turns, ridged like a chisel cut, straight then a flame
    m = 28; q = th / (2 * np.pi) * m; j = np.floor(q); f = q - j - .5; odd = (j % 2) == 1; q2 = np.where(odd, f + .16 * np.sin((r - R) * 60) * smooth(.29, .4, r), f)
    end = np.where(odd, .50, .68); w = .40 * (1 - smooth(.29, end, r) ** 1.4) + 1e-3; ray = np.clip(1 - np.abs(q2) / w, 0, 1) * smooth(R + .058, R + .066, r) * (r < end); H = H * (1 - .75 * (ray > 0)) + .020 * ray * (.5 + r)
    # a scribed line down each side of a ray, and punched dots where the short ones end
    for rr, kk, off, s in ((.545, 14, .75, .009), (.565, 14, .75, .0045), (.72, 14, .25, .009)):
        a = ((th / (2 * np.pi) * kk + off) % 1) - .5; bx, by = a * 2 * np.pi * rr / kk, r - rr; H += .011 * np.sqrt(np.clip(1 - (bx ** 2 + by ** 2) / s ** 2, 0, 1)); H -= .004 * np.exp(-((np.hypot(bx, by) - s * 1.6) / .0022) ** 2)
    # the leaf: sheets that overlap, fine cracks, and places where it has worn through to the ground
    H += .0005 * noise(N, 3, 12) + .004 * noise(N, 26, 13)
    c1, c2 = np.abs(noise(N, 20, 31)), np.abs(noise(N, 13, 32)); crack = np.clip(1 - c1 / .012, 0, 1) * smooth(-.1, .3, noise(N, 60, 33)) + .7 * np.clip(1 - c2 / .013, 0, 1) * smooth(.05, .4, noise(N, 50, 34)); H -= .003 * np.clip(crack, 0, 1)
    gy, gx = np.gradient(gaussian_filter(H, .8) * N); nz = 1 / np.sqrt(1 + gx * gx * 5 + gy * gy * 5); nx, ny = -gx * 2.236 * nz, -gy * 2.236 * nz
    def lit(lx, ly, lz, pw): l = np.array([lx, ly, lz]); l = l / np.linalg.norm(l); h = l + [0, 0, 1]; h = h / np.linalg.norm(h); return np.clip(nx * l[0] + ny * l[1] + nz * l[2], 0, 1), np.clip(nx * h[0] + ny * h[1] + nz * h[2], 0, 1) ** pw
    df, sf = lit(-.35, -.75, .62, 26); cav = np.clip((gaussian_filter(H, 7) - H) / .006, 0, 1)   # (the recesses hold the dark)
    t = .10 + .60 * df ** 1.5 + .42 * sf - .42 * cav + .05 * noise(N, 40, 41); t *= 1 - .42 * smooth(.30, .78, np.hypot(x, y * .95)); t *= 1 - .22 * np.exp(-(r / .19) ** 4); t = np.clip(t, 0, 1)
    rgb = np.stack([np.interp(t, [0, .2, .42, .62, .8, 1], c) for c in ([.09, .27, .52, .76, .93, 1], [.045, .14, .31, .53, .77, .95], [.03, .055, .10, .20, .42, .76])], -1)
    wear = np.clip(smooth(.42, .7, noise(N, 34, 51) + .35 * smooth(.45, .8, r) + .10 * noise(N, 4, 52)) + .85 * np.clip(crack, 0, 1), 0, 1)[..., None]
    rgb = rgb * (1 - wear * .8) + np.array([.20, .055, .035]) * wear * .8
    a = np.clip(.97 - .30 * wear[..., 0], 0, 1)
    half = lambda q: np.asarray(q).reshape(n, 2, n, 2, -1).mean((1, 3)).squeeze()
    save("Leaf", half(rgb), half(a))
    keep = (1 - wear[..., 0]) * (1 - .8 * cav)
    for name, lx in (("LeafL", -.95), ("LeafR", .95)):
        _, s = lit(lx, -.45, .62, 9); s = smooth(.30, .90, s) * keep * (.62 + .38 * smooth(0, .006, H - gaussian_filter(H, 10))); rg = np.array([1, .90, .62]) * (1 - s[..., None]) + np.array([1, .985, .90]) * s[..., None]; save(name, half(rg), half(s))

# ---- Rare: brushed silver
def brushed():
    r = np.random.RandomState(7).randn(256, 256); a = gaussian_filter(r, (.5, 26), mode="wrap"); b = gaussian_filter(r[::-1], (1.2, 60), mode="wrap"); a = a / a.std() * .16 + b / b.std() * .12; shape("Brushed", np.clip(.42 + a, 0, 1) ** 1.6)

ALL = [colours, masks, runes, ley, crystal, leaf, brushed]
if __name__ == "__main__":
    for f in ALL:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]: f()
