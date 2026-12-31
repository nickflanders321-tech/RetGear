"""Every place card: where it is and what stands there -> .cache/world/places.json (and batches of neighbours for the scouts)."""
import re, os, json, csv, glob, struct, collections, sys
import numpy as np, world as W
from scout import areas, middle
ROOT = os.path.join(W.HERE, "..", ".."); slug = lambda n: re.sub(r"[^a-z0-9]+", "-", n.lower()).strip("-")
def box(fid, memo={}):
    if fid not in memo:
        d = W.read(fid); memo[fid] = np.array(struct.unpack_from("<6f", dict(W.chunks(d))["MOHD"], 36)) if d else np.zeros(6)
    return memo[fid]
def main():
    names = [m.group(1) for m in re.finditer(r'\["((?:[^"\\]|\\.)*)"\] = \{ \d+, \d+ \}', open(os.path.join(ROOT, "ArcadePlaces.lua"), encoding="utf-8").read())]
    info = {}
    for f in glob.glob(os.path.join(ROOT, "Arcade*.lua")):
        for m in re.finditer(r'\{ 3, "((?:[^"\\]|\\.)*)", (\d+), (-?\d+), "([^"]*)"', open(f, encoding="utf-8").read()): info.setdefault(m.group(1), m.group(4))
    objs = {}; out = []
    for n in names:
        a = areas(n); t = info.get(n, ""); zone = t.replace("Found in ", "") if t.startswith("Found in") else n if t == "Zone" else t
        p = {"name": n, "slug": slug(n), "zone": zone, "what": t}
        if a:
            m, aid, l = a[0]; mid = middle(l); p.update(map=m, area=aid, chunks=len(l), at=mid)
            big = []; cells = {(round(c[0]), round(c[1])) for c in l}; ks = {W.tile_of(c[0], c[1]) for c in l}
            for k in ks if len(l) < 1500 else []:
                if (m, k) not in objs:
                    try: objs[m, k] = W.tile_objects(m, *k)[1]
                    except Exception: objs[m, k] = []
                for f, uid, M, *_ in objs[m, k]:
                    c = W.CHUNK; near = min((abs(M[0, 3] - x) + abs(M[1, 3] - y) for x, y, _ in l), default=1e9)
                    if near > c * 1.1: continue
                    b = box(f); s = np.abs(b[3:] - b[:3]) * np.linalg.norm(M[:3, 0]); mc = M @ np.array([*(b[:3] + b[3:]) / 2, 1])
                    big.append([round(float(np.prod(np.maximum(s, 1)) ** (1 / 3)), 1), f, [round(float(v), 1) for v in mc[:3]], [round(float(v)) for v in s]])
            big.sort(key=lambda q: -q[0]); p["wmo"] = big[:6]
        out.append(p)
    json.dump(out, open(os.path.join(W.CACHE, "places.json"), "w"), indent=0); print(len(out), "places;", sum("map" not in p for p in out), "with no terrain:", [p["name"] for p in out if "map" not in p])
    print("no building:", sum(not p.get("wmo") for p in out))
if __name__ == "__main__": main()
