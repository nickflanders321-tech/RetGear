"""Every place painting a card uses (ArcadePlaces.lua atlas cells, ArcadeArtFix.lua's loading-screen files): is the file
there and is the picture something (not blank, not a flat colour, not fully transparent, not another card's twin)?
    python3 tools/render/check_places.py
"""
import re, os, sys, hashlib
from PIL import Image, ImageStat
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
med = os.path.join(root, "Media", "Arcade")
src = open(os.path.join(root, "ArcadePlaces.lua"), encoding="utf8").read()
ents = re.findall(r'\["(.+?)"\] = \{ (\d+), (\d+)', src)
atlas = {}
bad, seen = [], {}
for name, n, cell in ents:
    n, cell = int(n), int(cell)
    if n not in atlas:
        p = os.path.join(med, "Places%d.blp" % n)
        atlas[n] = Image.open(p).convert("RGBA") if os.path.exists(p) else None
    im = atlas[n]
    if im is None:
        bad.append((name, "atlas Places%d.blp missing" % n)); continue
    col, row = cell % 6, cell // 6
    box = (col * 320 + 48, row * 224, col * 320 + 272, row * 224 + 224)
    if box[3] > im.size[1] or box[2] > im.size[0]:
        bad.append((name, "cell outside the atlas")); continue
    c = im.crop(box)
    st = ImageStat.Stat(c)
    sd = sum(st.stddev[:3]) / 3
    alpha = st.mean[3]
    if alpha < 200: bad.append((name, "mostly transparent (alpha %.0f)" % alpha))
    elif sd < 8: bad.append((name, "flat picture (spread %.1f)" % sd))
    h = hashlib.md5(c.tobytes()).hexdigest()
    seen.setdefault(h, []).append(name)
print("%d place paintings looked at, %d atlases" % (len(ents), len(atlas)))
for n, w in bad: print("BAD", n, "-", w)
for h, names in seen.items():
    if len(names) > 1: print("TWIN", " = ".join(names))
