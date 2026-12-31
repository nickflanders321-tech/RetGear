"""Draws places from their specs (tools/world/specs/<slug>.json): the wide picture and the tall one a Full art print shows.
    python3 tools/world/place.py [--draft] [--sheet OUT.png] SLUG...      (no slug: every place whose spec is newer than its picture)
Pictures: .cache/world/final/<slug>-w.png (960 x 672) and <slug>-t.png (672 x 942). --sheet: both, as the cards crop them, at card size."""
import json, os, sys, io, glob, math
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw
import scout
SP = os.path.join(scout.HERE, "specs"); FN = os.path.join(scout.C, "final")
def specs(s):
    """the wide and the tall scene of a spec: the tall one is the wide one's view, wider up and down, with the subject set high"""
    b = {k: v for k, v in s.items() if k not in ("tall", "note", "name", "status")}; b["name"] = s["name"]
    w = dict(b, w=960, h=672); f = b.get("fov", 42); t = dict(b, w=672, h=942)
    t["fov"] = round(math.degrees(2 * math.atan(math.tan(math.radians(f) / 2) * 1.32)), 1); t["shift"] = [0, -.2]
    if "focus" in b: t["focus"] = [b["focus"][0], min(.66, b["focus"][1] + .12), *b["focus"][2:]]
    else: t["focus"] = [.5, .6, .5, .35]
    t.update(s.get("tall") or {}); return w, t
def one(sl, draft=False):
    s = json.load(open(os.path.join(SP, sl + ".json"), encoding="utf-8")); out = []
    for k, q in zip("wt", specs(s)):
        if draft: q.update(w=q["w"] // 2, h=q["h"] // 2, ss=1.5, paint=2.2)
        im, _ = scout.shot(q); im.save(os.path.join(FN, "%s-%s%s.png" % (sl, k, "-draft" if draft else ""))); out.append(im)
    return sl, out
def sheet(rs, out):
    """as the player sees it: the wide picture in the card's arched window, the tall one behind the card's words (the lower part covered)"""
    W, H = 640, 330; S = Image.new("RGB", (W * min(3, len(rs)), H * ((len(rs) + 2) // 3)), (22, 18, 16)); d = ImageDraw.Draw(S)
    for i, (sl, (w, t)) in enumerate(rs):
        x, y = i % 3 * W, i // 3 * H; c = round(w.width * (1 - 1.275 / (960 / 672)) / 2); a = w.crop((c, 0, w.width - c, w.height)).resize((382, 300), Image.LANCZOS)
        S.paste(a, (x + 4, y + 22)); S.paste(t.resize((214, 300), Image.LANCZOS), (x + 398, y + 22)); d.text((x + 6, y + 5), sl, fill=(250, 220, 140)); d.rectangle((x + 398, y + 22 + 176, x + 611, y + 321), outline=(200, 170, 90))
    S.save(out)
def main():
    a = sys.argv[1:]; draft = "--draft" in a; sh = a[a.index("--sheet") + 1] if "--sheet" in a else None; a = [v for v in a if v not in ("--draft", "--sheet", sh)]
    os.makedirs(FN, exist_ok=True)
    if not a: a = [q for q in sorted(os.path.basename(f)[:-5] for f in glob.glob(SP + "/*.json")) if not os.path.exists(f"{FN}/{q}-t.png") or os.path.getmtime(f"{FN}/{q}-t.png") < os.path.getmtime(f"{SP}/{q}.json")]
    def safe(q):
        try: return one(q, draft)
        except Exception as e: print("FAILED", q, str(e)[:300]); return None
    with ThreadPoolExecutor(3) as ex: rs = [r for r in ex.map(safe, a) if r]
    if sh and rs: sheet(rs, sh)
    print("drew", len(rs))
if __name__ == "__main__": main()
