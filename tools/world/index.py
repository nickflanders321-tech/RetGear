"""Where every place is: scans every terrain chunk's area number -> .cache/world/areas.json {area id: [map, [[x,y,z]...]]}"""
import json, os, sys, collections
import multiprocessing as mp
import world as W
def job(a): return a[0], W.area_scan(*a)
def init():
    if W._casc: W._casc._files = {}      # (each worker its own file handles)
if __name__ == "__main__":
    maps = [int(v) for v in sys.argv[1:]] or [0, 1, 2991, 30, 2994, 529, 489, 2997]
    todo = []
    for m in maps:
        try: ids = W.wdt(m)["ids"]
        except Exception as e: print("map", m, e); continue
        t = [(m, x, y) for y in range(64) for x in range(64) if ids[y, x, 0]]; print("map", m, len(t), "tiles"); todo += t
    out = collections.defaultdict(lambda: collections.defaultdict(list))
    with mp.get_context("fork").Pool(8, init) as p:
        for m, r in p.imap_unordered(job, todo, 8):
            for a, x, y, z in r: out[a][m].append([round(x, 1), round(y, 1), round(z, 1)])
    json.dump(out, open(os.path.join(W.CACHE, "areas.json"), "w")); print(len(out), "areas")
