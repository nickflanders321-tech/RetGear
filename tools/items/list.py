"""Which item cards have a 3D model of their own -> items.json {card: {item, model, tex, kind}}
    python3 tools/items/list.py <classic.sql> <wago dir with ItemAppearance, ItemDisplayInfo, ItemModifiedAppearance .csv.gz> <dir with ModelFileData-*, TextureFileData-*, ComponentModelFileData-* .csv> <out>"""
import csv, gzip, glob, collections, json, os, re, sys
sql, wg, wago, out = sys.argv[1:5]; HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, "..", "..")
src = open(os.path.join(HERE, "..", "arcade", "gen.py"), encoding="utf-8").read(); saved = sys.argv; sys.argv = ["", sql, "x/", ROOT]; ns = {}; exec(src[:src.index("BAD = re.compile")], ns); sys.argv = saved
inv = {int(i): (int(t), int(c), int(s)) for i, t, c, s in ns["rows"]("item_template", ["entry", "InventoryType", "class", "subclass"])}
O = lambda n: csv.DictReader(gzip.open(os.path.join(wg, n + ".csv.gz"), "rt", encoding="utf-8"))
D = lambda n: csv.DictReader(open(sorted(glob.glob(os.path.join(wago, n + "-*.csv")))[-1], encoding="utf-8"))
ap = {r["ID"]: r for r in O("ItemAppearance")}; im = {}; di = {r["ID"]: r for r in O("ItemDisplayInfo")}
for r in O("ItemModifiedAppearance"): im.setdefault(int(r["ItemID"]), r["ItemAppearanceID"])
mf, tf = collections.defaultdict(list), collections.defaultdict(list)
for r in D("ModelFileData"): mf[r["ModelResourcesID"]].append(int(r["FileDataID"]))
for r in D("TextureFileData"): tf[r["MaterialResourcesID"]].append(int(r["FileDataID"]))
comp = {int(r["ID"]): r for r in D("ComponentModelFileData")}
FLAT = {"Circlet of Faith", "Crown of the Fire Festival"}     # (a few loose scraps without the head they sit on: their icons are better)
KIND = {1: "helm", 3: "shoulder", 14: "shield", 23: "held"}
res, no = {}, collections.Counter()
for f in glob.glob(os.path.join(ROOT, "Arcade*.lua")):
    for n, i in re.findall(r'\{ 1, "((?:[^"\\]|\\.)*)", \d, (\d+),', open(f, encoding="utf-8").read()):
        i = int(i); a = ap.get(im.get(i, "")); d = di.get(a["ItemDisplayInfoID"]) if a else None
        if not d or n in FLAT or d["ModelResourcesID_0"] == "0": no["no model"] += 1; continue
        t, c, s = inv.get(i, (0, 0, 0)); ty = int(a["DisplayType"]); kind = KIND.get(t) or (t in (13, 15, 17, 21, 22, 25, 26) or c == 2) and "weapon" or {0: "helm", 1: "shoulder", 11: "weapon", 12: "weapon", 13: "weapon", 15: "weapon"}.get(ty)
        if kind == "weapon" and c == 2: kind = {10: "staff", 6: "pole", 17: "pole", 19: "pole"}.get(s, kind)
        if not kind: no["worn"] += 1; continue
        ms, ts = mf[d["ModelResourcesID_0"]], tf[d["ModelMaterialResourcesID_0"]]
        if kind == "helm": ms = sorted(ms, key=lambda x: (int(comp[x]["RaceID"]) != 1, int(comp[x]["GenderIndex"]) != 0) if x in comp else (2, 2))
        if not ms or not ts: no["no file"] += 1; continue
        res[n.replace('\\"', '"')] = dict(item=i, model=ms[0], tex=ts[0], kind=kind)
json.dump(res, open(out, "w"), indent=0); print(len(res), "cards,", len({(o["model"], o["tex"]) for o in res.values()}), "looks,", dict(collections.Counter(o["kind"] for o in res.values())), dict(no))
