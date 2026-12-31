"""The card packs' pictures: a front for every pack, every place's boss alone, the broken pieces of the frames, a ribbon and a bow.

    python3 tools/arcade/art_packfronts.py              everything whose recipe changed, then the sheets
    python3 tools/arcade/art_packfronts.py "Uldaman"    only these packs, then the sheets (--sheet: also contact sheets; --draft: no .blp)
    python3 tools/arcade/art_packfronts.py --holidaybits    only the holidays' broken pieces (PackBits2) and ArcadePackArt.lua
Needs the local game install (tools/render), Chrome, tools/harness/.cache/world/final (tools/world) and the data/wago branch. Work files:
tools/harness/.cache/t/packart. Writes Media/Arcade/PackFronts1.blp, PackBosses1-2.blp, PackBits.blp, PackBits2.blp, PackRibbon2.tga, PackBow2.tga and ArcadePackArt.lua.

A front is a 256 x 384 cell, the wrapper 4..252 x 4..380. The game splits it at y 62 to tear the strip off: faces stay below that.
kits.py has the colours and materials, art_packkits2.py the frames and pieces, art_packmodels2.py draws the bosses.
"""
import hashlib, io, json, math, os, re, struct, sys, importlib.util
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import kits as K, art_packkits2 as F
ROOT = K.ROOT; WORK = os.path.join(ROOT, "tools", "harness", ".cache", "t", "packart"); FINAL = os.path.join(ROOT, "tools", "harness", ".cache", "world", "final"); MED = os.path.join(ROOT, "Media", "Arcade"); W, H = 256, 384
slug = lambda n: re.sub(r"[^a-z0-9]+", "-", n.lower()).strip("-")

# ---- each pack: title lines (text, share of the full size), background, its grading, the boss and where it stands -----------------------------------
# bg: a place's own picture (its slug) or "ls" (its loading screen, or that file number); at: which part of it shows, zoom: how close
# grade: tint, how much of it, brightness, contrast.  boss: art_packmodels2.draw's name and options; put: width, middle x, top y (all of the solid figure)
def p(title, bg, boss, put, pic=(.5, .5), zoom=1.0, grade=None, two=None, frame=None, light=None, **o): return dict(title=title, bg=bg, boss=boss, put=put, at=pic, zoom=zoom, grade=grade, two=two, frame=frame, light=light, o=o)
PACKS = {
    "PACK": p([("PACK", 1)], "elwynn-forest", "Hogger", (214, 118, 66), (.5, .3), 1.15, yaw=.45),
    "JUMBO": p([("JUMBO", 1)], "winterspring", "Frostsaber", (262, 134, 122), (.4, .35), 1.1, yaw=.5, rim=(.6, .85, 1.2)),
    "SUPER JUMBO": p([("SUPER", .8), ("JUMBO", 1)], "blackrock-mountain", "Nefarian", (330, 148, 84), (.5, .2), 1.05, yaw=.4, rim=(1.2, .7, .35), gain=1.15),
    "The Hall of Thanes": p([("THE HALL OF", .62), ("THANES", 1)], "ls", "Plunder", (238, 124, 72), (.5, .5), rim=(1.2, .85, .4), gain=1.55, yaw=.35),
    "Ragefire Chasm": p([("RAGEFIRE", 1), ("CHASM", 1)], "ls", "Jergosh the Invoker", (236, 118, 70), (.5, .5), rim=(1.3, .6, .25)),
    "Ruins of Lordaeron": p([("RUINS OF", .62), ("LORDAERON", 1)], "ls", "Rath'mael", (166, 128, 66), (.68, .5), rim=(.6, 1.0, .85)),
    "The Deadmines": p([("THE", .55), ("DEADMINES", 1)], "ls", "Edwin VanCleef", (238, 118, 66), (.48, .5), yaw=.4, rim=(.5, .95, 1.1)),
    "Wailing Caverns": p([("WAILING", 1), ("CAVERNS", 1)], "ls", "Mutanus the Devourer", (222, 128, 62), (.45, .5), rim=(.5, 1.1, .6), sat=1.1),
    "Shadowfang Keep": p([("SHADOWFANG", 1), ("KEEP", 1)], "ls", "Archmage Arugal", (190, 118, 50), (.45, .5), rim=(.6, .75, 1.3)),
    "Blackfathom Deeps": p([("BLACKFATHOM", 1), ("DEEPS", 1)], "ls", "Aku'mai", (330, 176, 74), (.66, .5), grade=("#2a90b0", .3, 1.05, 1.1), rim=(.4, 1.0, 1.2), yaw=.2),
    "Excavation Site: Wetlands": p([("EXCAVATION SITE", .62), ("WETLANDS", 1)], "ls", "Relic Guardian", (238, 130, 74), (.5, .5), grade=("#88a04a", .55, .95, 1.05), yaw=-.4, rim=(.8, 1.0, .5)),
    "The Stockade": p([("THE", .55), ("STOCKADE", 1)], "ls", "Bruegal Ironknuckle", (190, 128, 66), (.5, .5), grade=("#6f88b8", .25, 1.7, 1.1), rim=(.7, .85, 1.2)),
    "City of Dalaran": p([("CITY OF", .62), ("DALARAN", 1)], "ls", "Shade of the Archmage", (150, 128, 66), (.62, .5), grade=("#b060ff", .3, 1.0, 1.15), rim=(1.0, .5, 1.3)),
    "Gnomeregan": p([("GNOMEREGAN", 1)], "ls", "Mekgineer Thermaplugg", (274, 130, 80), (.46, .5), grade=("#2a6a66", .35, .62, 1.0), rim=(.4, 1.0, .9), gain=1.15),
    "Razorfen Kraul": p([("RAZORFEN", 1), ("KRAUL", 1)], "razorfen-kraul", "Charlga Razorflank", (220, 118, 60), (.5, .3), rim=(1.2, .75, .4)),
    "Scarlet Monastery": p([("SCARLET", 1), ("MONASTERY", 1)], "ls", "Scarlet Commander Mograine", (300, 98, 66), (.8, .5), rim=(1.1, .9, .6), anim=26),
    "The Drowned City": p([("THE DROWNED", .74), ("CITY", 1)], "the-drowned-city", "Min'loth the Serpent", (214, 136, 62), (.5, .2), rim=(.4, 1.1, .9), yaw=-.4, gain=1.35, sat=1.15),
    "Razorfen Downs": p([("RAZORFEN", 1), ("DOWNS", 1)], "razorfen-downs", "Amnennar the Coldbringer", (200, 128, 52), (.5, .3), rim=(.6, .8, 1.4)),
    "Krol'dok Stronghold": p([("KROL'DOK", 1), ("STRONGHOLD", 1)], "krol-dok-stronghold", "Overlord Mugg", (216, 126, 58), (.5, .2), rim=(1.1, .7, .5), yaw=-.4),
    "Uldaman": p([("ULDAMAN", 1)], "ls", "Archaedas", (244, 116, 66), (.5, .5), grade=("#e0a848", .75, 1.6, 1.25), rim=(.4, 1.1, 1.1), gain=1.45, amb=.5, pitch=-.08),
    "Zul'Farrak": p([("ZUL'FARRAK", 1)], "ls", "Chief Ukorz Sandscalp", (228, 124, 58), (.62, .5), rim=(1.3, .9, .4)),
    "Maraudon": p([("MARAUDON", 1)], "ls", "Princess Theradras", (256, 128, 78), (.4, .5), grade=("#a060d0", .3, 1.0, 1.1), rim=(1.0, .5, 1.2)),
    "Alcaz Prison": p([("ALCAZ", 1), ("PRISON", 1)], "alcaz-prison", "Blazeroar", (330, 142, 74), (.5, .25), rim=(.6, 1.0, 1.2), yaw=.9, anim=17, at=.4, gain=1.25),
    "Blackmaw Hold": p([("BLACKMAW", 1), ("HOLD", 1)], "blackmaw-hold", "Varrox Bleakhoof", (184, 128, 58), (.6, .3), rim=(1.2, .7, .4)),
    "Blackrock Depths": p([("BLACKROCK", 1), ("DEPTHS", 1)], "ls", "Emperor Dagran Thaurissan", (238, 118, 68), (.32, .5), rim=(1.4, .6, .2)),
    "The Temple of Atal'Hakkar": p([("THE TEMPLE OF", .62), ("ATAL'HAKKAR", 1)], "ls", "Shade of Eranikus", (296, 140, 72), (.42, .5), rim=(.6, 1.2, .4)),
    "Dire Maul": p([("DIRE MAUL", 1)], "dire-maul", "King Gordok", (232, 128, 64), (.5, .3), rim=(.8, .7, 1.4)),
    "Blackrock Spire": p([("BLACKROCK", 1), ("SPIRE", 1)], "blackrock-stronghold", "General Drakkisath", (322, 196, -52), (.5, .3), rim=(1.4, .5, .2), gain=1.15),
    "Stratholme": p([("STRATHOLME", 1)], "stratholme", "Baron Rivendare", (190, 126, 44), (.5, .3), rim=(1.0, .6, 1.3)),
    "Scholomance": p([("SCHOLOMANCE", 1)], "ls", "Darkmaster Gandling", (222, 114, 48), (.45, .5), rim=(.6, 1.3, .5)),
    "The Shaper's Terrace": p([("THE SHAPER'S", .62), ("TERRACE", 1)], "the-shaper-s-terrace", "Direhorn Matriarch", (250, 132, 84), (.6, .3), rim=(.8, 1.2, .6)),
    "The Barrow Deeps": p([("THE BARROW", 1), ("DEEPS", 1)], "the-barrow-deeps", 144670, (222, 128, 48), (.5, .3), rim=(.5, 1.0, 1.5), gain=1.45, amb=.5),
    "Hyjal Summit": p([("HYJAL", 1), ("SUMMIT", 1)], "hyjal-summit", 143148, (232, 128, 50), (.6, .3), rim=(.9, .6, 1.3)),
    "Onyxia's Lair": p([("ONYXIA'S LAIR", 1)], "ls", "Onyxia", (360, 158, 72), (.0, .5), rim=(1.0, .5, 1.5), gain=1.6, amb=.46, yaw=.4),
    "Lunar Festival": p([("LUNAR", 1), ("FESTIVAL", 1)], "moonglade", "Omen", (232, 134, 100), (.5, .3), rim=(1.2, .7, .5)),
    "Love is in the Air": p([("LOVE IS IN", .72), ("THE AIR", 1)], "the-temple-gardens", "Kwee Q. Peddlefeet", (220, 138, 84), (.5, .3), rim=(1.3, .6, .9)),
    "Children's Week": p([("CHILDREN'S", 1), ("WEEK", 1)], "stormwind-city", "Human Orphan", (112, 84, 86), (.5, .2), two=("Orcish Orphan", (112, 178, 102), {}), rim=(.6, .9, 1.3)),
    "Midsummer Fire Festival": p([("MIDSUMMER", 1), ("FIRE FESTIVAL", .74)], "the-crossroads", "Festival Flamekeeper", (178, 128, 72), (.6, .3), rim=(1.4, .8, .3), yaw=.3, gain=1.3, amb=.5),
    "Hallow's End": p([("HALLOW'S", 1), ("END", 1)], "the-cemetary", "Darkcaller Yanka", (220, 138, 62), (.5, .3), rim=(1.3, .6, .2)),
    "Feast of Winter Veil": p([("FEAST OF", .62), ("WINTER VEIL", 1)], "ironforge", "Greatfather Winter", (222, 106, 68), (.5, .3), two=("Metzen the Reindeer", (158, 190, 68), dict(yaw=.75, gain=1.1)), rim=(.7, .9, 1.3)),
}
assert list(PACKS) == list(K.KIT), "a pack per kits.KIT entry, in its order"
COUNT = {"PACK": 5, "JUMBO": 8, "SUPER JUMBO": 12}
key = lambda *a: hashlib.md5(json.dumps(a, sort_keys=True, default=str).encode()).hexdigest()[:10]
def cached(kind, name, k, make):
    """make() -> a picture, kept until its recipe changes"""
    d = os.path.join(WORK, kind); os.makedirs(d, exist_ok=True); f = os.path.join(d, "%s-%s.png" % (slug(str(name)), k))
    if not os.path.exists(f):
        for o in os.listdir(d):
            if re.fullmatch(re.escape(slug(str(name))) + r"-[0-9a-f]{10}\.png", o): os.remove(os.path.join(d, o))
        make().save(f); print("  drew", kind, name, flush=True)
    return f

# ---- the pictures that go in -----------------------------------------------------------------------------------------------------------------
def boss(who, o, size=860):
    import art_packmodels2 as M
    return cached("boss", who, key(who, o, size, open(M.__file__, encoding="utf-8").read().split("def parse")[0]), lambda: M.draw(who, size=size, **o))
def solid(im):      # the figure without its glow: left, top, right, bottom
    return im.getchannel("A").point(lambda a: 255 if a > 150 else 0).getbbox()
def background(n, c):
    def make():
        if c["bg"] == "ls":
            import model as R
            m = re.search(r'\["%s"\] = \{ (\d+), (\d) \}' % re.escape(n), open(os.path.join(ROOT, "ArcadeArtFix.lua"), encoding="utf-8").read()); im = Image.open(io.BytesIO(R.casc().read(int(m[1])))).convert("RGB"); w, h = im.size
            if m[2] == "1": im = im.crop((0, int(h * .17), w, int(h * .83)))
            else: im = im.crop((0, int(h * .232), w, int(h * .79))); im = im.resize((int(im.width * 1.333 * 700 / im.height), 700), Image.LANCZOS)      # (drawn for a 4:3 screen; the logo above, the bar below)
        else: im = Image.open(os.path.join(FINAL, c["bg"] + "-t.png")).convert("RGB")
        w, h = im.size; r = 252 / 326; ch = min(h, w / r) / c["zoom"]; cw = ch * r; x, y = (w - cw) * c["at"][0], (h - ch) * c["at"][1]; im = im.crop((int(x), int(y), int(x + cw), int(y + ch))).resize((504, 652), Image.LANCZOS)
        if c["bg"] == "ls": im = im.filter(ImageFilter.UnsharpMask(2.2, 90, 2))
        if c["grade"]:
            t, k, g, ct = c["grade"]; a = np.asarray(im, np.float32) / 255; t = np.array([int(t[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255; l = (a @ np.array([.3, .59, .11], np.float32))[..., None]; duo = np.where(l < .5, 2 * l * t, 1 - 2 * (1 - l) * (1 - t)); a = (a * (1 - k) + duo * k) * g; a = (a - .42) * ct + .42; im = Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8))
        return im
    return cached("bg", n, key(c["bg"], c["at"], c["zoom"], c["grade"], 3), make)
def foil(i):
    """Creased wrapper foil: lit folds, puckered along both crimps; grey 128 is no change"""
    def make():
        r = np.random.default_rng(40 + i); y, x = np.mgrid[0:768, 0:512] / 2.0; h = np.zeros_like(x)
        for _ in range(16):
            a = r.uniform(-.5, .5) + (math.pi / 2 if r.random() < .3 else 0); d = (x - r.uniform(0, 256)) * math.cos(a) + (y - r.uniform(20, 364)) * math.sin(a); al = np.exp(-(((x - r.uniform(20, 236)) * -math.sin(a) + (y - r.uniform(40, 344)) * math.cos(a)) / r.uniform(40, 130)) ** 2); h += r.uniform(-1, 1) * 2.6 * np.exp(-np.abs(d) / r.uniform(4, 15)) * al
        for k in range(26):      # (puckers running in from the crimps)
            cx, top, L = r.uniform(4, 252), r.random() < .55, r.uniform(18, 60); dy = (y - 32) if top else (352 - y); h += r.uniform(.5, 1.6) * np.exp(-((x - cx + (dy * r.uniform(-.12, .12))) / r.uniform(2, 4.5)) ** 2) * np.exp(-np.clip(dy, 0, None) / L) * (dy > -2)
        gx = np.roll(h, -1, 1) - np.roll(h, 1, 1); gy = np.roll(h, -1, 0) - np.roll(h, 1, 0); v = np.clip(.5 + (-gx * .9 - gy * .55) * .62, 0, 1); return Image.fromarray((v * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.7))
    return cached("foil", str(i), key(i, 6), make)

# ---- one front --------------------------------------------------------------------------------------------------------------------------------
FONT = os.path.join(K.FONTS, "Cinzel-ExtraBold.ttf")
def width(s, px, sp=.01): return ImageFont.truetype(FONT, 100).getlength(s) * px / 100 + sp * px * len(s)
def title(n, c, main, acc):
    rows = c["title"]; big = min([29 if len(rows) > 1 else 34] + [(196 if K.KIT[n][0] == "gift" else 212) / width(t, 1) / k for t, k in rows]); sizes = [big * k for _, k in rows]; hgt = sum(s * .86 for s in sizes) + (len(rows) - 1) * 2; y = 321 - hgt / 2; o = ""
    for (t, k), s in zip(rows, sizes):
        y += s * .86; q = f'x="128" y="{y - s * .06:.1f}" text-anchor="middle" font-family="Cz" font-size="{s:.2f}" letter-spacing="{s * .01:.2f}"'; t = t.replace("&", "&amp;")
        o += f'<text {q} fill="none" stroke="#000" stroke-opacity=".55" stroke-width="7" stroke-linejoin="round" style="filter:blur(2.5px)">{t}</text><text {q} fill="none" stroke="#120806" stroke-width="3.6" stroke-linejoin="round" transform="translate(0 1.2)">{t}</text><text {q} fill="{"url(#tt)" if k > .7 else acc}">{t}</text>'; y += 2
    return f'<linearGradient id="tt" x1="0" y1="0" x2="0" y2="1"><stop offset=".15" stop-color="#fffdf2"/><stop offset=".55" stop-color="#ffeec2"/><stop offset=".9" stop-color="#f0c878"/></linearGradient>' + o
def zig():
    t = "".join(f"L{x} {4 if i % 2 else 7}" for i, x in enumerate(range(4, 253, 4))); b = "".join(f"L{x} {380 if i % 2 else 377}" for i, x in enumerate(range(252, 3, -4))); return f"M4 7{t}{b}z"
CSS = """body{display:flex}.pk{position:relative;width:256px;height:384px;overflow:hidden}.wr,.wr>*{position:absolute}.wr{inset:0;clip-path:url(#zig)}.fl{inset:0}.bg{left:2px;top:30px;width:252px;height:326px}
.cl{inset:0;clip-path:inset(30px 0 30px 0)}.cl>*{position:absolute}svg{position:absolute;left:0;top:0;overflow:visible}
.cr{left:0;right:0;height:31px;background:repeating-linear-gradient(90deg,#fff6 0 .9px,#fff0 1.3px 2.6px,#0007 3px 4px),linear-gradient(100deg,#fff1,#fff7 28%,#0002 46%,#fff4 72%,#0004),var(--c)}
.shine{inset:0;background:linear-gradient(107deg,#fff0 18%,#fff4 27%,#ffffff12 33%,#fff0 40%,#fff0 63%,#fff2 69%,#fff0 75%),linear-gradient(90deg,#0009 1%,#0000 8%,#fff2 11%,#0000 17%,#0000 86%,#fff1 90%,#000a 99%)}"""
def figure(who, o, put, rimc):
    f = boss(who, o); im = Image.open(f); l, t, r, b = solid(im); w, cx, top = put; k = w / (r - l)
    return f'<img src="{K.url(f)}" style="width:{im.width*k:.1f}px;left:{cx - (l + r) / 2 * k:.1f}px;top:{top - t * k:.1f}px;filter:drop-shadow(0 0 .6px #000) drop-shadow(0 0 7px {rimc}66) drop-shadow(0 5px 7px #000b) contrast(1.07) saturate(1.1)">'
def front(n):
    c = PACKS[n]; kit, main, acc = K.KIT[n]; i = list(PACKS).index(n); back, fore = F.frame(kit, n); light = c["light"] or acc; ct = ""
    figs = "".join(figure(w, dict(c["o"], **q), put, light) for w, put, q in ([c["two"]] if c["two"] else [])) + figure(c["boss"], c["o"], c["put"], light)
    if n in COUNT: ct = f'<svg width="256" height="384"><g transform="translate(224 {82})"><path d="M0 -25L25 0L0 25L-25 0z" fill="#1a0f06"/><path d="M0 -22.500L22.500 0L0 22.500L-22.500 0z" fill="#f5d273"/><path d="M0 -20L20 0L0 20L-20 0z" fill="url(#dia)"/><path d="M0 -20L20 0H-20z" fill="#fff" fill-opacity=".22"/><text y="8" text-anchor="middle" font-family="Cz" font-size="{23 if COUNT[n] < 10 else 20}" fill="#2a1206">{COUNT[n]}</text></g></svg>'
    return f'''<div class="pk" style="--c:{main}"><div class="wr"><div class="fl" style="background:var(--c)"></div><img class="bg" src="{K.url(background(n, c))}"><div class="fl" style="mix-blend-mode:screen;background:radial-gradient(110px 120px at 128px 165px,{light}77,{light}22 60%,#0000)"></div>
<div class="fl" style="background:radial-gradient(150px 190px at 128px 180px,#0000 55%,#0008)"></div><svg width="256" height="384"{' style="filter:' + c["frame"] + '"' if c["frame"] else ''}>{back}</svg><div class="cl">{figs}</div><div class="fl" style="background:linear-gradient(#0000 66%,#0008 78%,#000c 88%,#000b)"></div><svg width="256" height="384">{fore}</svg>
<div class="fl" style="background:linear-gradient(#0000 74%,#0005 81%,#0006 92%)"></div><div class="fl" style="top:31px;height:10px;background:linear-gradient(#000a,#0000)"></div><div class="fl" style="top:345px;height:8px;background:linear-gradient(#0000,#000a)"></div><div class="cr" style="top:0"></div><div class="cr" style="top:353px"></div>
<img class="fl" src="{K.url(foil(i % 5))}" style="width:256px;height:384px;mix-blend-mode:hard-light;opacity:.42;{"transform:scaleX(-1)" if i % 2 else ""}"><div class="shine"></div>{ct}
<svg width="256" height="384"><text x="128" y="22.500" text-anchor="middle" font-family="Cz" font-size="10.500" letter-spacing="2.6" fill="none" stroke="#000" stroke-opacity=".7" stroke-width="3" style="filter:blur(.6px)">WAYPATH</text><text x="128" y="22.500" text-anchor="middle" font-family="Cz" font-size="10.500" letter-spacing="2.6" fill="#fff6dc">WAYPATH</text>{title(n, c, main, acc)}</svg></div></div>'''
PRE = f'<svg width="0" height="0"><defs>{F.EXTRA}<clipPath id="zig" clipPathUnits="userSpaceOnUse"><path d="{zig()}"/></clipPath><linearGradient id="dia" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff3c4"/><stop offset="1" stop-color="#c98a1e"/></linearGradient></defs></svg>'
def small(im, w, h): a = np.asarray(im, np.float32); a = np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3]]); k = im.width // w; a = a.reshape(h, k, w, k, 4).mean((1, 3)); al = a[..., 3:]; a[..., :3] = a[..., :3] * 255 / np.maximum(al, 1); return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")
def fronts(names, scale=2):
    """{name: 256 x 384 picture}, drawn eight to a page and kept until a recipe changes"""
    out, todo = {}, []; os.makedirs(os.path.join(WORK, "front"), exist_ok=True)
    for n in names:
        h = front(n); f = os.path.join(WORK, "front", "%s-%s.png" % (slug(n), key(h, CSS, PRE, K.DEFS, scale)))
        if os.path.exists(f): out[n] = f
        else: todo.append((n, h, f))
    for q in range(0, len(todo), 8):
        part = todo[q:q + 8]; im = K.draw(PRE + "".join(h for _, h, _ in part), W * len(part), H, css=CSS, scale=scale); im = small(im, W * len(part), H)
        for i, (n, _, f) in enumerate(part):
            for o in os.listdir(os.path.dirname(f)):
                if re.fullmatch(re.escape(slug(n)) + r"-[0-9a-f]{10}\.png", o): os.remove(os.path.join(os.path.dirname(f), o))
            im.crop((i * W, 0, i * W + W, H)).save(f); out[n] = f
        print("  fronts:", ", ".join(n for n, _, _ in part), flush=True)
    return {n: Image.open(f).convert("RGBA") for n, f in out.items()}

# ---- the sheets -------------------------------------------------------------------------------------------------------------------------------
sp = importlib.util.spec_from_file_location("itempack", os.path.join(ROOT, "tools", "items", "pack.py")); IP = importlib.util.module_from_spec(sp); sp.loader.exec_module(IP)
def blp(im, path):
    """tools/items/pack.py's DXT5 writer for sheets that aren't square"""
    mips, m = [], im
    while True:
        w, h = m.size; mips.append(IP.dxt5(m if w >= 4 and h >= 4 else m.resize((max(4, w), max(4, h)))))
        if w == h == 1: break
        kx, ky = min(2, w), min(2, h); a = np.asarray(m, np.float32).reshape(h // ky, ky, w // kx, kx, 4); al = a[..., 3:].mean((1, 3)); c = (a[..., :3] * a[..., 3:]).mean((1, 3)) / np.maximum(al, 1e-3); m = Image.fromarray(np.dstack([np.where(al > .5, c, a[..., :3].mean((1, 3))), al]).clip(0, 255).astype(np.uint8), "RGBA")
    off, o = [], 148 + 1024
    for b in mips: off.append(o); o += len(b)
    z = lambda l: struct.pack("<16I", *(l + [0] * (16 - len(l)))); open(path, "wb").write(b"BLP2" + struct.pack("<IBBBBII", 1, 2, 8, 7, 1, *im.size) + z(off) + z([len(b) for b in mips]) + b"\0" * 1024 + b"".join(mips)); print("wrote", os.path.relpath(path, ROOT), im.size, os.path.getsize(path))
def fit(im, w, h, pad):     # the whole figure, glow and all, in a cell
    bb = im.getchannel("A").point(lambda a: 255 if a > 24 else 0).getbbox(); im = im.crop(bb); a = np.asarray(im, np.float32); pm = Image.fromarray(np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3]]).clip(0, 255).astype(np.uint8), "RGBA"); k = min((w - 2 * pad) / im.width, (h - 2 * pad) / im.height)
    s = pm.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS); a = np.asarray(s, np.float32); a = np.dstack([a[..., :3] * 255 / np.maximum(a[..., 3:], 1), a[..., 3]]).clip(0, 255).astype(np.uint8); c = Image.new("RGBA", (w, h)); c.paste(Image.fromarray(a, "RGBA"), ((w - s.width) // 2, (h - s.height) // 2)); return c
def alone(im):      # (no haze round it: the opening shows it as a black outline)
    a = np.asarray(im).copy(); a[..., 3] = np.clip((a[..., 3].astype(float) - 115) * 2.2, 0, 255); return Image.fromarray(a, "RGBA")
PLACES = [n for n in PACKS if n not in COUNT and K.KIT[n][0] != "gift"]; BOSS_ORDER = PLACES + ["JUMBO"] + [n for n in PACKS if K.KIT[n][0] == "gift"] + ["PACK", "SUPER JUMBO"]      # (32 on the first sheet, 8 on the second)
BIT_KITS = K.KITS + ["copper", "silver", "gold", "gift"]
def chunky(a):
    """The broken pieces get a broken edge's thickness, a rounder light and a little wear"""
    import art_packmodels2 as M
    f = a.astype(np.float32) / 255; al, rgb = f[..., 3], f[..., :3]; on = np.clip((al - .75) * 4, 0, 1); h = M.gaussian_filter(on, 2) * 5 + M.gaussian_filter(on, 6) * 13; gx, gy = np.gradient(h, axis=1), np.gradient(h, axis=0); r = np.random.default_rng(3); n = M.gaussian_filter(r.random(al.shape), 1) + 2 * M.gaussian_filter(r.random(al.shape), 4)
    lit = 1 + np.clip(gx * .8 + gy, -1, 1) * .42; wear = .86 + (n - n.mean()) / n.std() * .06; k = np.where(on > 0, lit * wear, 1)[..., None]; rgb = np.clip(rgb * (1 - on[..., None] + on[..., None] * k), 0, 1); rgb = np.where(on[..., None] > 0, rgb ** 1.12, rgb)
    side = np.zeros_like(al); col = np.zeros_like(rgb)
    for d in range(1, 6): q = np.roll(on, (d, d // 2), (0, 1)); m = q > side; col[m] = np.roll(rgb, (d, d // 2), (0, 1))[m] * .38; side = np.maximum(side, q)
    under = side * (1 - on); A = np.maximum(al, under); c = np.where(on[..., None] > .5, rgb, np.where(under[..., None] > .3, col * under[..., None] + rgb * (1 - under[..., None]) * .3, rgb)); return (np.dstack([c, A]) * 255).clip(0, 255).astype(np.uint8)
def bits():
    f = {k: F.bits(k) for k in BIT_KITS}; cell = lambda s: f'<svg style="position:relative;display:block;flex:none" width="128" height="128" viewBox="-64 -64 128 128">{s}</svg>'
    def make():
        im = Image.new("RGBA", (2048, 1024))
        for q in range(0, 128, 64):
            cs = [b for k in BIT_KITS for b in f[k]][q:q + 64]; h = "".join(cell(s) for s in cs); im.paste(small(K.draw(PRE + h, 2048, 512, css="body{display:flex;flex-wrap:wrap;align-content:flex-start}", scale=2), 2048, 512), (0, q // 16 * 128))
        a = np.asarray(im).copy(); a = chunky(a); g = np.arange(2048) % 128; g2 = np.arange(1024) % 128; a[:, (g < 1) | (g > 126), 3] = 0; a[(g2 < 1) | (g2 > 126), :, 3] = 0; return Image.fromarray(a, "RGBA")
    return Image.open(cached("bits", "bits", key(f, K.DEFS, F.EXTRA, 4), make)).convert("RGBA")
def holiday_bits():
    """PackBits2: the pieces of five holidays, 8 x 4 cells of 128"""
    f = F.holiday_bits(); cs = [(n, i, b) for n, l in f.items() for i, b in enumerate(l)]; assert all(len(l) == 6 for l in f.values())
    def make():
        h = "".join(f'<svg style="position:relative;display:block;flex:none" width="128" height="128" viewBox="-64 -64 128 128">{b}</svg>' for _, _, b in cs)
        raw = np.asarray(small(K.draw(PRE + h, 1024, 512, css="body{display:flex;flex-wrap:wrap;align-content:flex-start}", scale=2), 1024, 512)); a = chunky(raw)
        for k, (n, i, _) in enumerate(cs):
            if (n, i) in F.SOFT: y, x = k // 8 * 128, k % 8 * 128; a[y:y + 128, x:x + 128] = raw[y:y + 128, x:x + 128]
        g, g2 = np.arange(1024) % 128, np.arange(512) % 128; a[:, (g < 1) | (g > 126), 3] = 0; a[(g2 < 1) | (g2 > 126), :, 3] = 0; return Image.fromarray(a, "RGBA")
    b = Image.open(cached("bits", "holidaybits", key(f, K.DEFS, F.EXTRA, 1), make)).convert("RGBA"); blp(b, os.path.join(MED, "PackBits2.blp")); S = Image.new("RGB", b.size, (74, 72, 88)); S.paste(b, (0, 0), b); S.save(os.path.join(WORK, "bits2.png"))
def tga(im, path): im.save(path); print("wrote", os.path.relpath(path, ROOT), im.size)
def ribbon():
    """The holidays' ribbon and bow, near white: the game tints them. They match: satin, a stitched edge, soft folds"""
    d = F.material("satin", (214, 210, 214), .05, ".04 .6", 51, k1=.04, bl=3, ss=4, sc=.55, se=12, lc="#ffffff", so=.75, sh=3, sb=4); st = 'fill="none" stroke="#fff" stroke-opacity=".55" stroke-width="1"'; pre = f'<svg width="0" height="0"><defs>{d}<clipPath id="zig" clipPathUnits="userSpaceOnUse"><path d="{zig()}"/></clipPath></defs></svg>'
    sheen = '<linearGradient id="s1" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#000" stop-opacity=".35"/><stop offset=".22" stop-color="#fff" stop-opacity=".25"/><stop offset=".5" stop-color="#000" stop-opacity=".06"/><stop offset=".76" stop-color="#fff" stop-opacity=".35"/><stop offset="1" stop-color="#000" stop-opacity=".4"/></linearGradient><linearGradient id="s2" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".3"/><stop offset=".5" stop-color="#000" stop-opacity=".05"/><stop offset="1" stop-color="#000" stop-opacity=".4"/></linearGradient>'
    rb = f'<svg width="256" height="384" style="clip-path:url(#zig)">{sheen}{F.mat("satin", F.path("M114 -4H142V232H114z"))}<path d="M114 0H142V232H114z" fill="url(#s1)"/><path d="M117.5 0V219M138.500 0V219" {st}/>{F.mat("satin", F.path("M-6 219H262V245H-6z"))}<path d="M0 219H256V245H0z" fill="url(#s2)"/><path d="M0 222.5H256M0 241.5H256" {st}/></svg>'
    loop = "M64 58C40 20 4 14 4 42C2 70 40 78 64 58z"; tail = "M58 60L26 118L42 111L52 124L68 66z"; both = lambda s: s + F.flip(s, 128)
    q = chr(34); dark = lambda d, o, b=2.2: f'<path d="{d}" fill="#000" fill-opacity="{o}" style="filter:blur({b}px)"/>'; lite = lambda d, o, b=1.8: f'<path d="{d}" fill="#fff" fill-opacity="{o}" style="filter:blur({b}px)"/>'
    lp = F.mat("satin", F.path(loop)) + dark("M62 58C48 40 34 36 26 40C34 46 46 54 62 58z", .5) + dark("M62 61C46 60 34 60 24 56C36 66 50 66 62 61z", .42) + dark("M6 34C2 46 6 58 16 60C10 52 9 42 14 32z", .4) + lite("M46 42C34 28 20 24 13 31C24 28 36 34 46 42z", .95) + lite("M44 58C34 58 26 54 18 47C20 56 32 62 44 58z", .6)
    tl = F.mat("satin", F.path(tail)) + dark("M60 62L50 86L58 92L68 66z", .45) + dark("M44 90L30 114L36 112L52 92z", .3) + lite("M54 78L42 108L48 114L60 84z", .55)
    bw = f'<svg width="128" height="128">{both(tl)}{both(lp)}{F.mat("satin", '<rect x="51" y="45" width="26" height="27" rx="9"/>')}{dark("M56 47q3 11 0 23l3 0q3 -12 0 -23z M69 47q-3 11 0 23l3 0q3 -12 0 -23z", .35, .9)}{lite("M61 48h5v20h-5z", .6, 1.6)}</svg>'
    r = small(K.draw(pre + rb, 256, 384, scale=2), 256, 384); b = small(K.draw(pre + bw, 128, 128, scale=2), 128, 128); return r, b
def lua(bosses):
    q = lambda s: '"' + s.replace('"', '\\"') + '"'; rgb = lambda h: "{ " + ", ".join("%.3g" % (int(h[i:i + 2], 16) / 255) for i in (1, 3, 5)) + " }"
    L = ["-- Waypath+ cards: the pack fronts, bosses and debris (GENERATED by tools/arcade/art_packfronts.py).", "local _, RG = ...", 'local MEDIA = "Interface\\\\AddOns\\\\Waypath\\\\Media\\\\Arcade\\\\"', "-- pack or place -> { kit, main colour, accent }", "RG.PACK_KIT = {"]
    L += ["  [%s] = { %s, %s, %s }," % (q(n), q(k), rgb(a), rgb(b)) for n, (k, a, b) in K.KIT.items()] + ["}", "-- pack or place -> its cell on PackFronts1 (8 x 5 cells of 256 x 384 on 2048 x 2048) and its boss's cell on PackBosses1 (8 x 4 of 256) and 2 (4 x 2)", "local FRONT, BOSS, KIT = {}, {}, {}"]
    L += ["for i, n in ipairs({ " + ", ".join(map(q, PACKS)) + " }) do FRONT[n] = i - 1 end", "for i, n in ipairs({ " + ", ".join(map(q, bosses)) + " }) do BOSS[n] = i - 1 end", "for i, k in ipairs({ " + ", ".join(map(q, BIT_KITS)) + " }) do KIT[k] = (i - 1) * 6 end", "local OWN = {}      -- holidays with broken pieces of their own, on PackBits2 (8 x 4 cells of 128)", "for i, n in ipairs({ " + ", ".join(map(q, F.holiday_bits())) + " }) do OWN[n] = (i - 1) * 6 end"]
    L += ["local function cell(file, i, cols, w, h, sw, sh)", "  local x, y = i % cols * w, math.floor(i / cols) * h", "  return MEDIA .. file, (x + 1) / sw, (x + w - 1) / sw, (y + 1) / sh, (y + h - 1) / sh", "end",
          "-- the whole wrapper: texture, left, right, top, bottom", "function RG.PackCell(name)", "  local i = name and FRONT[name]; if i then return cell(\"PackFronts1\", i, 8, 256, 384, 2048, 2048) end", "end",
          "-- the boss alone, see-through (also for \"PACK\", \"JUMBO\", \"SUPER JUMBO\" and the holidays)", "function RG.BossCell(place)", "  local i = place and BOSS[place]; if not i then return end", "  if i < 32 then return cell(\"PackBosses1\", i, 8, 256, 256, 2048, 1024) end", "  return cell(\"PackBosses2\", i - 32, 4, 256, 256, 1024, 512)", "end",
          "-- a broken piece of the pack's frame, i = 1 to 6 (higher numbers go round again)", "function RG.PackBit(name, i)", "  local h = name and OWN[name]; if h then return cell(\"PackBits2\", h + ((i or 1) - 1) % 6, 8, 128, 128, 1024, 512) end", "  local k = name and RG.PACK_KIT[name]; k = k and KIT[k[1]]; if k then return cell(\"PackBits\", k + ((i or 1) - 1) % 6, 16, 128, 128, 2048, 1024) end", "end"]
    open(os.path.join(ROOT, "ArcadePackArt.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(L) + "\n"); print("wrote ArcadePackArt.lua")
def contact(pics, path, w, h, cols, bg=(24, 18, 14), gap=8):
    n = len(pics); S = Image.new("RGB", (cols * (w + gap) + gap, -(-n // cols) * (h + gap) + gap), bg)
    for i, im in enumerate(pics):
        im = im if im.size == (w, h) else im.resize((w, h), Image.LANCZOS); S.paste(im, (gap + i % cols * (w + gap), gap + i // cols * (h + gap)), im)
    S.save(path); print("sheet", path, S.size)
def main():
    if "--holidaybits" in sys.argv: holiday_bits(); lua(BOSS_ORDER); return
    a = [x for x in sys.argv[1:] if not x.startswith("--")]; only = a or list(PACKS); draft = "--draft" in sys.argv; pics = fronts(only)
    if "--sheet" in sys.argv or a:
        L = [pics[n] for n in only]; pages = [L[i:i + 14] for i in range(0, len(L), 14)]
        for i, g in enumerate(pages): contact(g, os.path.join(WORK, "sheet%d.png" % (i + 1)), W, H, min(7, len(g)))
        contact(L, os.path.join(WORK, "small.png"), 84, 126, min(14, len(L)))
    if draft: return
    pics = fronts(PACKS) if a else pics; sh = Image.new("RGBA", (2048, 2048))
    for i, n in enumerate(PACKS): sh.paste(pics[n], (i % 8 * W, i // 8 * H))
    blp(sh, os.path.join(MED, "PackFronts1.blp")); cells = [fit(alone(Image.open(boss(PACKS[n]["boss"], PACKS[n]["o"]))), 256, 256, 6) for n in BOSS_ORDER]
    for k, (part, cols, size) in enumerate(((cells[:32], 8, (2048, 1024)), (cells[32:], 4, (1024, 512)))):
        sh = Image.new("RGBA", size)
        for i, c in enumerate(part): sh.paste(c, (i % cols * 256, i // cols * 256))
        blp(sh, os.path.join(MED, "PackBosses%d.blp" % (k + 1)))
    contact(cells, os.path.join(WORK, "bosses.png"), 256, 256, 8, (74, 72, 88), 2); b = bits(); blp(b, os.path.join(MED, "PackBits.blp")); S = Image.new("RGB", b.size, (74, 72, 88)); S.paste(b, (0, 0), b); S.save(os.path.join(WORK, "bits.png")); holiday_bits()
    r, bw = ribbon(); r2 = Image.new("RGBA", (256, 512)); tga(r.resize((256, 512), Image.LANCZOS), os.path.join(MED, "PackRibbon2.tga")); tga(bw, os.path.join(MED, "PackBow2.tga")); lua(BOSS_ORDER)
if __name__ == "__main__": main()
