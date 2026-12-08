#!/usr/bin/env python3
"""CurseForge page media from the renderer's pictures (see tools/render/README.md): screenshots, GIFs, logo, banner.
   python3 tools/render/cfmedia.py OUTDIR      (needs ~/shots/hi, ~/shots/media: tools/harness/_media.sh, _hi.sh)
These are drawn by the harness from the add-on's own code and the game's own art, not captured in the game."""
import glob, os, re, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
H = os.path.expanduser("~/shots/hi"); M = os.path.expanduser("~/shots/media")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
GOLD = (212, 180, 106)

def save(im, name, q=84):
    p = os.path.join(OUT, name)
    im.convert("RGB").save(p, quality=q, optimize=True) if name.endswith(".jpg") else im.save(p, optimize=True)
    print(name, im.size, os.path.getsize(p) // 1024, "KB")

# ---- screenshots: the window and the tracker, drawn at 2x, cut to the UI and shown at 2200 wide
SHOTS = [("01-quest-tracker", "main-route"), ("02-dungeons", "main-dungeons"), ("03-flight-paths", "main-flights"),
         ("04-professions-fishing", "main-fish"), ("05-cards-home", "main-cards")]
for name, src in SHOTS:
    f = os.path.join(H, src + ".png")
    if not os.path.exists(f): print("missing", f); continue
    im = Image.open(f).convert("RGB").crop((790, 295, 3800, 2045))
    im = im.resize((1600, round(1600 * im.size[1] / im.size[0])), Image.LANCZOS)
    save(im, name + ".jpg")

# ---- the four finishes of one card, side by side
def card_crop(path):
    im = Image.open(path).convert("RGB")
    return im
fins = [os.path.join(M, "finishes", "tier5-fin%d.png" % i) for i in (1, 2, 3, 4)]
if all(os.path.exists(f) for f in fins):
    ims = [Image.open(f).convert("RGB") for f in fins]
    w, h = ims[0].size
    print("finish shot", w, h)

# ---- pack opening GIF: the window only
film = sorted(glob.glob(os.path.join(M, "anim", "film-*.png")), key=lambda f: (os.path.basename(f).split("-")[1], int(re.search(r"-(\d+)\.png$", f).group(1))))
order = ["seal", "tear", "chip1", "chip2", "chip3", "deal", "flip", "settle"]
film = sorted(film, key=lambda f: (order.index(os.path.basename(f).split("-")[1]) if os.path.basename(f).split("-")[1] in order else 99, int(re.search(r"-(\d+)\.png$", f).group(1))))
if film:
    frames = []
    for f in film[::3]:
        im = Image.open(f).convert("RGB").crop((540, 80, 1380, 930)).resize((520, 526), Image.LANCZOS)
        frames.append(im.quantize(colors=96, method=Image.Quantize.MEDIANCUT))
    p = os.path.join(OUT, "pack-opening.gif")
    frames[0].save(p, save_all=True, append_images=frames[1:], duration=165, loop=0, optimize=True)
    print("pack-opening.gif", len(frames), "frames", os.path.getsize(p) // 1024, "KB")

# ---- cards: four finishes, the Mythic chase cards, and the big views
H2 = os.path.expanduser("~/shots/hi2")
FONT = lambda n, s: ImageFont.truetype(os.path.join(ROOT, "media", "Fonts", n), s)
def card(t, f):
    p = os.path.join(H2, "t%d-f%d.png" % (t, f))
    return Image.open(p).convert("RGB").crop((1530, 680, 2010, 1340)) if os.path.exists(p) else None
def backdrop(w, h):
    bg = Image.new("RGB", (w, h), (14, 12, 10)); d = ImageDraw.Draw(bg)
    for y in range(h):   # a slow warm glow from the top
        k = max(0, 1 - y / (h * 0.9)); d.line([(0, y), (w, y)], fill=(int(14 + 30 * k), int(12 + 22 * k), int(10 + 12 * k)))
    return bg
def row(tier, labels, title, sub, name):
    cs = [card(tier, i + 1) for i in range(4)]
    if not all(cs): print("missing cards for", name); return
    pad, gap, top = 70, 40, 190
    cw, ch = cs[0].size
    W = pad * 2 + cw * 4 + gap * 3; Hh = top + ch + 110
    im = backdrop(W, Hh); d = ImageDraw.Draw(im)
    d.text((W // 2, 62), title, font=FONT("Cinzel-SemiBold.ttf", 54), fill=GOLD, anchor="mm")
    d.text((W // 2, 122), sub, font=FONT("Marcellus-Regular.ttf", 28), fill=(205, 195, 175), anchor="mm")
    for i, c in enumerate(cs):
        x = pad + i * (cw + gap)
        im.paste(c, (x, top))
        d.text((x + cw // 2, top + ch + 48), labels[i], font=FONT("Cinzel-SemiBold.ttf", 30), fill=GOLD, anchor="mm")
    save(im.resize((1600, round(1600 * im.size[1] / im.size[0])), Image.LANCZOS), name)
row(3, ["Common", "Rare", "Holo", "Full art"], "Four finishes, every card", "Collect each one: the same card, a different shine.", "06-card-finishes.jpg")
row(7, ["Mythic", "x2", "x3", "x4"], "Mythic chase cards", "About one pack in 400.", "07-mythic-cards.jpg") if False else None

def cut(src, box, name, w=1600):
    p = os.path.join(H2, src)
    if not os.path.exists(p): print("missing", p); return
    im = Image.open(p).convert("RGB").crop(box)
    save(im.resize((w, round(w * im.size[1] / im.size[0])), Image.LANCZOS), name)
cut("mythic-big.png", (1130, 345, 2780, 1560), "08-mythic-card-view.jpg", 1400)
cut("pack-turned.png", (1130, 345, 2710, 1810), "09-prismatic-reveal.jpg", 1400)
cut("reserve.png", (1105, 345, 2735, 1810), "10-guild-reserve.jpg", 1500)

# finishes as a looping GIF, and the Mythic's prints
def gif(frames, name, ms=900, size=(300, 413)):
    fr = [f.resize(size, Image.LANCZOS).quantize(colors=200, method=Image.Quantize.MEDIANCUT) for f in frames if f]
    if not fr: return
    p = os.path.join(OUT, name); fr[0].save(p, save_all=True, append_images=fr[1:], duration=ms, loop=0, optimize=True)
    print(name, len(fr), "frames", os.path.getsize(p) // 1024, "KB")
gif([card(3, i) for i in (1, 2, 3, 4)], "card-finishes.gif")
gif([card(7, i) for i in (1, 2, 3, 4)], "mythic-prints.gif")

# ---- logo and banner
def logo():
    src = Image.open(os.path.join(ROOT, "media", "LogoLarge.tga")).convert("RGBA")
    im = src.resize((400, 400), Image.LANCZOS)
    bg = Image.new("RGBA", (400, 400), (16, 13, 10, 255)); bg.alpha_composite(im)
    save(bg, "logo-400.png")
    return src
src = logo()
def banner():
    W, Hh = 1600, 480
    im = backdrop(W, Hh); d = ImageDraw.Draw(im)
    cs = [card(3, 4), card(2, 3), card(7, 3)]
    x = 880
    for k, c in enumerate(cs):
        if not c: continue
        c = c.resize((250, 344), Image.LANCZOS)
        rot = c.convert("RGBA").rotate(8 - 8 * k, expand=True, resample=Image.BICUBIC)
        sh = Image.new("RGBA", rot.size, (0, 0, 0, 0))
        im.paste(rot, (x + k * 190, 60 + (k % 2) * 34), rot)
    L = src.resize((150, 150), Image.LANCZOS); im.paste(L, (80, 80), L)
    d.text((260, 125), "Waypath+", font=FONT("Cinzel-SemiBold.ttf", 104), fill=GOLD, anchor="lm")
    d.text((84, 270), "Level 1 to 60 in WoW Forever", font=FONT("Marcellus-Regular.ttf", 44), fill=(236, 226, 205), anchor="lm")
    d.text((84, 326), "without alt-tabbing.", font=FONT("Marcellus-Regular.ttf", 44), fill=(236, 226, 205), anchor="lm")
    d.text((84, 400), "Arrow  ·  Quest route  ·  Gear  ·  Professions  ·  Cards", font=FONT("Inter-Medium.ttf", 26), fill=(170, 160, 140), anchor="lm")
    save(im.resize((1200, 360), Image.LANCZOS), "banner-1200x360.jpg", 88)
banner()

# ---- the description editor takes images at most 850 px wide: a copy of every picture at that width, in description/
DESC = os.path.join(OUT, "description"); os.makedirs(DESC, exist_ok=True)
for f in sorted(glob.glob(os.path.join(OUT, "*"))):
    n = os.path.basename(f)
    if not n.lower().endswith((".jpg", ".png")) or n.startswith("logo"): continue
    im = Image.open(f).convert("RGB")
    if im.size[0] > 850: im = im.resize((850, round(850 * im.size[1] / im.size[0])), Image.LANCZOS)
    im.save(os.path.join(DESC, n), quality=86, optimize=True) if n.endswith(".jpg") else im.save(os.path.join(DESC, n), optimize=True)
    print("description/" + n, im.size, os.path.getsize(os.path.join(DESC, n)) // 1024, "KB")

# ---- the Gear tab: its character-model frame can't be drawn for "player" offline, so a mage model (display 1484) stands in
def gear_tab():
    p = os.path.join(H2, "gear.png")
    if not os.path.exists(p): print("missing", p); return
    import numpy as np
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import model
    im = Image.open(p).convert("RGB"); a = np.array(im).astype(int)
    mask = (a[..., 0] > 200) & (a[..., 1] < 60) & (a[..., 2] > 200)   # the placeholder's magenta outline
    cols = np.where(mask.sum(axis=0) > 250)[0]; rows = np.where(mask.sum(axis=1) > 150)[0]   # the frame's own edges, not purple item borders
    if not len(cols) or not len(rows): print("no model frame found"); return
    l, t, r, b = cols.min(), rows.min(), cols.max() + 1, rows.max() + 1
    w, h = r - l, b - t
    d = ImageDraw.Draw(im)
    for y in range(t, b):   # a soft dark panel, lighter behind the shoulders
        k = 1 - abs((y - t) / h - 0.45)
        d.line([(l, y), (r - 1, y)], fill=(int(18 + 16 * k), int(15 + 12 * k), int(12 + 8 * k)))
    d.rectangle([l, t, r - 1, b - 1], outline=(70, 58, 40), width=2)
    it = {"disp": 1484, "zoom": 0, "cam": 1, "facing": 0.5, "pos": [0, 0, 0], "scale": 1, "r": [0, 0, w, h], "log": []}
    mi = model.render_item(it, w, h)
    if mi is None: print("no model"); return
    mi = (np.clip(mi, 0, 1) * 255).astype(np.uint8)
    mim = Image.fromarray(mi, "RGBA")
    im.paste(mim, (l, t), mim)
    save(im.resize((1600, round(1600 * im.size[1] / im.size[0])), Image.LANCZOS), "07-gear-tab.jpg")
gear_tab()

# ---- the Arena duel as a GIF (tools/harness/_duel3.sh draws the frames: scenes/duel.lua, cropped to the board)
def duel_gif():
    fs = sorted(glob.glob(os.path.join(M, "duel", "film-duel-*.png")))
    if not fs: print("no duel frames"); return
    fr = []
    for f in fs[::3]:
        im = Image.open(f).convert("RGB")
        fr.append(im.resize((480, round(480 * im.size[1] / im.size[0])), Image.LANCZOS).quantize(colors=48, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))
    p = os.path.join(OUT, "arena-duel.gif")
    fr[0].save(p, save_all=True, append_images=fr[1:], duration=420, loop=0, optimize=True)
    print("arena-duel.gif", len(fr), "frames", fr[0].size, os.path.getsize(p) // 1024, "KB")
duel_gif()

# ---- the Character > Everyone leaderboard (tools/harness/_rank.sh draws it at 2x with made-up players)
def rankings():
    p = os.path.join(M, "rank", "rank-chareveryone.png")
    if not os.path.exists(p): print("missing", p); return
    im = Image.open(p).convert("RGB").crop((790, 310, 3050, 1850))
    save(im.resize((1400, round(1400 * im.size[1] / im.size[0])), Image.LANCZOS), "11-rankings.jpg")
rankings()

# ---- the fishing HUD at work (tools/harness/_fish.sh and _fish3.sh draw the frames, cropped round the HUD, over lakebg.py's backdrop)
def fish_gif():
    fs = sorted(glob.glob(os.path.join(M, "fish", "film-fish-*.png")))
    if not fs: print("no fishing frames"); return
    fr, dur = [], []
    for i, f in enumerate(fs):
        opening = 3 <= i < 15      # (these were shot every 0.05 s, the rest every 0.2 s)
        if not opening and i % 2: continue
        im = Image.open(f).convert("RGB").resize((600, 450), Image.LANCZOS)
        fr.append(im.quantize(colors=128, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))
        dur.append(60 if opening else 380)
    p = os.path.join(OUT, "fishing-hud.gif")
    fr[0].save(p, save_all=True, append_images=fr[1:], duration=dur, loop=0, optimize=True)
    print("fishing-hud.gif", len(fr), "frames", fr[0].size, os.path.getsize(p) // 1024, "KB")
fish_gif()

# ---- the 850 px copies again, now that every picture is made (this must stay the last block)
for f in sorted(glob.glob(os.path.join(OUT, "*"))):
    n = os.path.basename(f)
    if not n.lower().endswith((".jpg", ".png")) or n.startswith("logo"): continue
    im = Image.open(f).convert("RGB")
    if im.size[0] > 850: im = im.resize((850, round(850 * im.size[1] / im.size[0])), Image.LANCZOS)
    im.save(os.path.join(DESC, n), quality=86, optimize=True) if n.endswith(".jpg") else im.save(os.path.join(DESC, n), optimize=True)
# ---- every file must be under 2 MB (CurseForge's limit)
for f in glob.glob(os.path.join(OUT, "**", "*"), recursive=True):
    if os.path.isfile(f) and os.path.splitext(f)[1].lower() in (".jpg", ".png", ".gif") and os.path.getsize(f) > 1900000:
        print("TOO BIG:", f, os.path.getsize(f))
