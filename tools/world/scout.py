"""Find a view of a place: many small quick renders round a point on one sheet, each with the numbers to repeat it.
    python3 tools/world/scout.py "Place name" OUT.png ['{"at":[x,y],"dist":[60,130],"pitch":[6,16],"yaws":12,"mood":"gold", ...}']
Without "at" the middle of the place's own terrain is used. dist and pitch are paired lists: each pair is one row set."""
import sys, json, csv, os, io, statistics as st, urllib.request
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); C = os.path.join(HERE, "..", "harness", ".cache", "world")
PORT = int(os.environ.get("WORLD_PORT", "8765"))
def areas(name):
    """[(map, area id, [[x,y,z],...])] of a place, the biggest first"""
    A = json.load(open(os.path.join(C, "areas.json"))); out = []
    for r in csv.DictReader(open(os.path.join(C, "AreaTable.csv"), encoding="utf-8")):
        if r["AreaName_lang"].lower() == name.lower():
            for m, l in A.get(r["ID"], {}).items(): out.append((int(m), int(r["ID"]), l))
    return sorted(out, key=lambda q: -len(q[2]))
def middle(l):
    x, y = st.median(c[0] for c in l), st.median(c[1] for c in l); return min(l, key=lambda c: (c[0] - x) ** 2 + (c[1] - y) ** 2)
def shot(spec):
    r = urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:%d/render" % PORT, json.dumps(spec).encode()), timeout=420)
    return Image.open(io.BytesIO(r.read())).convert("RGB"), json.loads(r.headers.get("X-Stats") or "{}")
def main(argv=None):
    av = argv or sys.argv[1:]; name, out = av[0], av[1]; o = json.loads(av[2]) if len(av) > 2 else {}
    if "at" not in o:
        a = areas(name)
        if not a: sys.exit("no terrain carries that name: give at (and map)")
        o["map"] = a[0][0]; o["at"] = middle(a[0][2])[:2]; print("map", a[0][0], "chunks", len(a[0][2]), "middle", o["at"])
    ds, ps, n = o.pop("dist", [55, 130]), o.pop("pitch", [5, 15]), o.pop("yaws", 12); y0 = o.pop("yaw0", 0); span = o.pop("span", 360)
    ds, ps = [v if isinstance(v, list) else [v] for v in (ds, ps)]
    if len(ps) < len(ds): ps = ps + [ps[-1]] * (len(ds) - len(ps))
    todo = [dict(o, w=264, h=185, ss=1.5, paint=0, stats=1, far=o.get("far", 1500), name=name, yaw=round(y0 + i * span / n), dist=d, pitch=p) for d, p in zip(ds, ps) for i in range(n)]
    ims = [shot(t) for t in todo]; cols = 6 if n % 6 == 0 else 8 if n % 8 == 0 else n; W, H = 268, 201
    S = Image.new("RGB", (W * cols, H * ((len(ims) + cols - 1) // cols)), (16, 16, 16)); dr = ImageDraw.Draw(S)
    for k, ((im, s), t) in enumerate(zip(ims, todo)):
        x, y = k % cols * W, k // cols * H; S.paste(im, (x, y + 13))
        dr.text((x + 2, y), "yaw %d dist %s pitch %s%s" % (t["yaw"], t["dist"], t["pitch"], "  BLOCKED" if s.get("block", 0) > .35 else ""), fill=(255, 120, 90) if s.get("block", 0) > .35 else (240, 220, 150))
    S.save(out); print(out, o.get("at"), flush=True)
if __name__ == "__main__": main()
