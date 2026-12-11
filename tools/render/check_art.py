"""Pixel check of every card's picture in a detail-view sweep (cards.sh DIR --views detail): the art window of each card,
looked at as pixels. Flags a picture that is flat (nothing in it), has no detail in its middle (a model or icon that
didn't draw: only the sky and hills are there), or that is the same picture as another card's.
    python3 tools/render/check_art.py DIR
Writes DIR/art.md.
"""
import glob, json, os, sys, hashlib
from PIL import Image, ImageStat
d = sys.argv[1]
ART = (12, 20, 244, 202)   # the art window, in the card's 256 x 358 units (Arcade.lua: U.art)
rows, seen = [], {}
for f in sorted(glob.glob(os.path.join(d, "detail-*.json"))):
    if f.endswith(".models.json"): continue
    j = json.load(open(f))
    sw, sh = j["screen"]
    im = Image.open(f.replace(".json", ".png")).convert("RGB")
    k = im.size[0] / sw
    for m in j["marks"]:
        if not m.get("label") or m["r"][2] - m["r"][0] < 150: continue
        l, b, r, t = m["r"]
        cw = (r - l) * k; u = cw / 256.0
        x0, y0 = l * k, (sh - t) * k
        art = im.crop((int(x0 + ART[0] * u), int(y0 + ART[1] * u), int(x0 + ART[2] * u), int(y0 + ART[3] * u)))
        w, h = art.size
        mid = art.crop((int(w * .25), int(h * .2), int(w * .75), int(h * .85)))
        sd_all = sum(ImageStat.Stat(art).stddev) / 3
        sd_mid = sum(ImageStat.Stat(mid).stddev) / 3
        # the sky and hills alone have a smooth vertical gradient: compare the middle with a row-averaged copy of itself
        rowavg = mid.resize((1, mid.size[1]), Image.BILINEAR).resize(mid.size, Image.NEAREST)
        dev = sum(ImageStat.Stat(Image.eval(Image.blend(mid, rowavg, 0.0), lambda v: v)).stddev) / 3
        import PIL.ImageChops as C
        diff = sum(ImageStat.Stat(C.difference(mid, rowavg)).mean) / 3
        h8 = hashlib.md5(art.resize((24, 24)).tobytes()).hexdigest()
        rows.append((m["label"], sd_all, sd_mid, diff, h8))
        seen.setdefault(h8, []).append(m["label"])
        break
out = ["# Card art pixels", "", "%d cards" % len(rows), ""]
flag = [(n, sa, sm, df) for n, sa, sm, df, _ in rows if df < 6.0 or sa < 12]
out.append("## No detail in the middle of the art (diff from its own rows < 6) or flat: %d" % len(flag))
for n, sa, sm, df in sorted(flag, key=lambda x: x[3]): out.append("- %s (spread %.1f, middle %.1f, away from sky %.1f)" % (n, sa, sm, df))
out.append("")
dup = [v for v in seen.values() if len(set(v)) > 1]
out.append("## Identical pictures on different cards: %d" % len(dup))
for v in dup: out.append("- " + " = ".join(sorted(set(v))))
open(os.path.join(d, "art.md"), "w").write("\n".join(out))
print("\n".join(out[:60]))
