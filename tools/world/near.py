"""What stands near a point, by file name: buildings first, then the props that aren't common plants.
    python3 tools/world/near.py MAP X Y [RADIUS]      or      python3 tools/world/near.py "Place name" [RADIUS]"""
import sys, os, collections, sqlite3, re
import numpy as np, world as W
from scout import areas, middle
DB = os.path.join(W.CACHE, "names.db")
def names(ids):
    if not os.path.exists(DB):
        d = sqlite3.connect(DB + ".tmp"); d.execute("create table n(i integer primary key, p text)")
        d.executemany("insert or ignore into n values(?,?)", ((int(a), b.strip()) for a, _, b in (l.partition(";") for l in open(os.path.join(W.CACHE, "listfile.csv"), encoding="utf-8")) if b.strip().endswith((".m2", ".wmo")))); d.commit(); d.close(); os.replace(DB + ".tmp", DB)
    d = sqlite3.connect(DB); return {i: (d.execute("select p from n where i=?", (i,)).fetchone() or ("?%d" % i,))[0] for i in ids}
a = sys.argv[1:]
if re.match(r"^-?\d+$", a[0]) and len(a) > 2: m, x, y = int(a[0]), float(a[1]), float(a[2]); R = float(a[3]) if len(a) > 3 else 150
else: q = areas(a[0])[0]; m = q[0]; x, y = middle(q[2])[:2]; R = float(a[1]) if len(a) > 1 else 200
wm, dd = [], collections.defaultdict(list); seen = set(); tx, ty = W.tile_of(x, y); k = int(R // W.TILE) + 1
for v in range(ty - k, ty + k + 1):
    for u in range(tx - k, tx + k + 1):
        if not (0 <= u < 64 and 0 <= v < 64): continue
        D, B = W.tile_objects(m, u, v)
        for f, uid, M, *_ in B:
            d = np.hypot(M[0, 3] - x, M[1, 3] - y)
            if d < R * 1.5 and uid not in seen: seen.add(uid); wm.append((d, f, M))
        for f, uid, M in D:
            d = np.hypot(M[0, 3] - x, M[1, 3] - y)
            if d < R and uid not in seen: seen.add(uid); dd[f].append((d, M, np.linalg.norm(M[:3, 0])))
N = names([f for _, f, _ in wm] + list(dd)); print("map", m, "at %.0f %.0f" % (x, y), "radius", R)
print("BUILDINGS (distance, x y z, facing yaw, id, file)")
for d, f, M in sorted(wm, key=lambda q: q[0])[:45]: print("  %4.0f  %.0f %.0f %.0f  yaw %d  %d %s" % (d, *M[:3, 3], np.degrees(np.arctan2(M[1, 0], M[0, 0])), f, N[f].replace("world/wmo/", "")))
print("PROPS (count, nearest distance and x y z, id, file)")
for f, l in sorted(dd.items(), key=lambda q: (len(q[1]), q[1][0][0]))[:70]:
    d, M, s = min(l, key=lambda q: q[0]); print("  %3dx %4.0f  %.0f %.0f %.0f  %d %s" % (len(l), d, *M[:3, 3], f, N[f].replace("world/", "")))
