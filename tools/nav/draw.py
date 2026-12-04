"""Draw tools/nav/demo.lua's routes on the game's own map of the zone (its art from the local WoW Forever install, as
the offline renderer reads it: tools/render). The map art table comes from tools/harness/maps.sh
(tools/harness/.cache/mapart.lua).

Usage: python3 tools/nav/draw.py ROUTES.json OUT.png
"""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "render"))
from PIL import Image, ImageDraw  # noqa: E402
import render  # noqa: E402  (find_texture: a FileDataID -> picture, through the local game files)

data = json.load(open(sys.argv[1], encoding="utf-8"))
art = open(os.path.join(HERE, "..", "harness", ".cache", "mapart.lua"), encoding="utf-8").read()
m = re.search(r"\[%d\] = \{ (\d+), (\d+), (\d+), (\d+), \{ ([\d, ]+) \} \}" % data["map"], art)
if not m:
    sys.exit("no map art for map %d (run sh tools/harness/maps.sh)" % data["map"])
lw, lh, tw, th = (int(m.group(i)) for i in range(1, 5))
files = [int(x) for x in m.group(5).split(",")]
cols = (lw + tw - 1) // tw
img = Image.new("RGBA", (lw, lh), (20, 16, 12, 255))
for i, fid in enumerate(files):
    t = render.find_texture(fid)
    if t is not None:
        img.paste(t.convert("RGBA"), ((i % cols) * tw, (i // cols) * th))
img = img.crop((0, 0, lw, lh)).resize((lw * 2, lh * 2))
W, H = img.size
d = ImageDraw.Draw(img, "RGBA")
COLORS = [(255, 209, 0, 255), (120, 200, 255, 255), (255, 140, 60, 255), (125, 230, 140, 255)]
for i, r in enumerate(data["routes"]):
    pts = [(u * W, v * H) for u, v in r["points"]]
    c = COLORS[i % len(COLORS)]
    d.line(pts, fill=(0, 0, 0, 200), width=7)
    d.line(pts, fill=c, width=4)
    for p in (pts[0], pts[-1]):
        d.ellipse((p[0] - 7, p[1] - 7, p[0] + 7, p[1] + 7), fill=c, outline=(0, 0, 0, 255), width=2)
    d.text((14, 14 + i * 22), "%s: %d yd" % (r["name"], r["yards"]), fill=c)
for u1, v1, u2, v2 in data.get("walls", []):
    d.line([(u1 * W, v1 * H), (u2 * W, v2 * H)], fill=(230, 40, 40, 255), width=8)
img.convert("RGB").save(sys.argv[2])
print("drawn:", sys.argv[2])
