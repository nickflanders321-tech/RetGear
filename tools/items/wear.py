"""Item cards' pictures for armour that has no model of its own (robes, breastplates, belts, boots, cloaks): the item worn by a dark
mannequin, close up on the piece -> .cache/items/worn-<item id>.png. Read from the local game install, lit like the other items.
    python3 tools/items/wear.py <classic.sql> <cards.tsv or items to draw: "id,id,...">  [part/parts]
Textures come from ItemDisplayInfoMaterialRes (which part of the body each belongs to) and CharComponentTextureSections (where
that part is on the skin); shapes (sleeves, skirts, cuffs, boot tops) from ItemDisplayInfo's geoset groups, as tools/render does for NPCs."""
import csv, gzip, io, json, math, os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, "..", "..")); CACHE = os.path.join(ROOT, "tools", "harness", ".cache")
sys.path[:0] = [os.path.join(ROOT, "tools", "arcade"), os.path.join(ROOT, "tools", "render")]
import art_packmodels2 as A, modeldata as MD, model as R
OUT = os.path.join(CACHE, "items"); num = MD.num
SLOT = {4: "chest", 5: "chest", 20: "chest", 6: "belt", 7: "legs", 8: "boots", 9: "wrist", 10: "hands", 16: "back"}
GROUPS = {"chest": MD.CHEST, "belt": MD.BELT, "legs": MD.LEGS, "boots": MD.BOOTS, "hands": MD.HANDS, "back": MD.BACK, "wrist": None}
# (an item lists more parts than the game draws for its slot)
PARTS = {"chest": (0, 1, 3, 4, 5, 6), "belt": (4, 5), "legs": (5, 6), "boots": (6, 7), "wrist": (1,), "hands": (1, 2), "back": ()}
#        crop of the standing figure (left, top, right, bottom of the square picture), which way it is turned
VIEW = {"chest": ((.20, .10, .80, .62), .42), "robe": ((.06, .10, .94, .99), .42), "belt": ((.345, .30, .605, .52), .42), "legs": ((.18, .42, .82, 1.0), .42), "boots": ((.31, .72, .69, 1.01), .55),
        "wrist": ((.24, .32, .47, .55), .42), "hands": ((.205, .44, .425, .66), .42), "back": ((.10, .10, .90, .98), math.pi + .45), "bare": ((.24, .07, .76, .46), math.pi + .45)}
SKIN = (.165, .172, .205); LIT = dict(amb=.56, key=(1.28, 1.18, 1.03), rim=(.85, .95, 1.25))      # the mannequin's own grey, and the light on it
def newest(n): return A._newest(n)
_c = {}
def tab():
    if _c: return _c
    ap = {r["ID"]: r["ItemDisplayInfoID"] for r in MD.table("ItemAppearance")}; im = {}
    for r in MD.table("ItemModifiedAppearance"): im.setdefault(int(r["ItemID"]), r["ItemAppearanceID"])
    mr = {}
    for r in newest("ItemDisplayInfoMaterialRes"): mr.setdefault(r["ItemDisplayInfoID"], []).append((int(r["ComponentSection"]), r["MaterialResourcesID"]))
    tf = {}
    for r in newest("TextureFileData"): tf.setdefault(r["MaterialResourcesID"], []).append(int(r["FileDataID"]))
    ct = {int(r["ID"]): (int(r["RaceID"]), int(r["GenderIndex"])) for r in newest("ComponentTextureFileData")}
    rect = {}
    for r in newest("CharComponentTextureSections"): rect.setdefault(int(r["CharComponentTextureLayoutID"]), {})[int(r["SectionType"])] = tuple(int(r[k]) for k in ("X", "Y", "Width", "Height"))
    slot = {int(r["ID"]): int(r["InventoryType"]) for r in MD.table("Item")}
    _c.update(ap=ap, im=im, di={r["ID"]: r for r in MD.table("ItemDisplayInfo")}, mr=mr, tf=tf, ct=ct, rect=rect, slot=slot); return _c
def tex(res, sex=0):
    T = tab(); best = None
    for f in T["tf"].get(res, []):
        race, g = T["ct"].get(f, (0, 3)); s = (2 if race == 1 else 1 if race == 0 else -9) + (.5 if g == sex else 0 if g > 1 else -9)
        if s > 0 and (best is None or s > best[0]): best = (s, f)
    return best and best[1]
def body(d, sl):
    """The mannequin's skin with the item's own textures laid over it, 2048 x 1024"""
    T = tab(); W = np.empty((1024, 2048, 4), np.float32); W[..., :3] = SKIN; W[..., 3] = 1; n = 0
    for sec, res in sorted(T["mr"].get(d, []), key=lambda s: s[0]):
        r = T["rect"][2].get(sec); f = tex(res)
        if not r or not f or sec not in PARTS[sl]: continue
        t = R.load_tex(f)
        if t is None: continue
        X, Y, w, h = r; t = t.copy()
        if not t[..., 3].any():                             # (no alpha at all: a solid piece; a belt's has the trousers under it too)
            t[..., 3] = 1
            if sl == "belt" and sec == 5: t[t.shape[0] // 4:, :, 3] = 0
        t = np.asarray(Image.fromarray((t * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS), np.float32) / 255; a = t[..., 3:]
        W[Y:Y + h, X:X + w, :3] = t[..., :3] * a + W[Y:Y + h, X:X + w, :3] * (1 - a); n += 1
    return W, n
def display():
    D = R.data()
    for k, v in D["display"].items():
        ex = D["extra"].get(v.get("extra"))
        if ex and ex["race"] == 1 and ex["sex"] == 0 and v.get("scale") == 1.0: return v
def wear(i):
    T = tab(); d = T["ap"].get(T["im"].get(i, "")); row = T["di"].get(d); sl = SLOT.get(T["slot"].get(i))
    if not row or not sl: return None
    G = {}; s = GROUPS[sl]
    if s is not None:
        for k, g in enumerate(MD.ITEM_GROUPS[s]):
            v = num(row["GeosetGroup_%d" % k])
            if v: G[g] = 1 + v
    if sl == "boots": G[20] = num(row["GeosetGroup_1"]) or 2
    cape = tex(row["ModelMaterialResourcesID_0"]) if sl == "back" else None
    bare = i == 11930                                       # (The Emperor's New Cape: there is nothing to see, and that is the picture)
    if sl == "back" and not cape and not bare: return None
    if sl == "back" and cape: G[15] = max(2, G.get(15, 2))
    skin, n = body(d, sl)
    if not n and not cape and not bare: return None
    base = display(); K = 900000000 + i; D = R.data(); D["display"][K] = dict(base, extra=K); D["extra"][K] = dict(race=1, sex=0, geo={"0": 0}, tex={}, items=dict(geo=G, hide=[0, 1, 2, 3], att=[], cape=cape), hdbake="worn")
    D["texfile"]["worn"] = -K; R._tex[-K] = skin
    robe = sl == "chest" and G.get(13, 0) > 1; box, yaw = VIEW["robe" if robe else "bare" if bare else sl]; size = int(np.clip(420 / (box[2] - box[0]), 640, 1100))
    im = A.draw(str(K), size=size, yaw=yaw, pitch=.05, anim=0, fx=0, persp=.25, **LIT); R._tex.pop(-K)
    l, t, r, b = [q * size for q in box]; w = max(r - l, b - t); cx, cy = (l + r) / 2, (t + b) / 2; c = Image.new("RGBA", (int(w), int(w))); c.paste(im, (int(-(cx - w / 2)), int(-(cy - w / 2))))
    c = np.asarray(c.resize((384, 384), Image.LANCZOS), np.float32).copy()
    if sl in ("wrist", "hands"):                            # (only the arm: the hip beside it is another piece of the picture)
        m = Image.fromarray(np.where(c[..., 3] > 40, 255, 0).astype(np.uint8)); best = 0
        for x, y in [(x, y) for y in (190, 150, 240) for x in range(60, 324, 12)]:
            if m.getpixel((x, y)) != 255: continue
            ImageDraw.floodfill(m, (x, y), 128); n = int((np.asarray(m)[60:324, 60:324] == 128).sum())
            if n > best: best, arm = n, m.point(lambda v: 255 if v == 128 else 0)
            m = m.point(lambda v: 0 if v == 128 else v)
        if best: c[..., 3] *= np.asarray(arm.filter(ImageFilter.MaxFilter(5))) > 0
    q = np.linspace(0, 1, 384); fade = np.clip(np.minimum(q, 1 - q) / .09, 0, 1); fade = fade * fade * (3 - 2 * fade)
    v = np.ones(384) if robe or sl in ("back",) and not bare else fade.copy()
    if sl == "boots": v[200:] = 1
    if sl == "legs": v[200:] = 1
    c[..., 3] *= v[:, None] * fade[None, :]; return Image.fromarray(c.astype(np.uint8), "RGBA")
if __name__ == "__main__":
    a = sys.argv[1]; ids = [int(x) for x in a.split(",")] if re.fullmatch(r"[\d,]+", a) else [int(l.split("\t")[16]) for l in open(a, encoding="utf-8") if l.split("\t")[1] == "1" and l.split("\t")[17] == ""]
    p, q = map(int, (sys.argv[2] if len(sys.argv) > 2 else "0/1").split("/")); os.makedirs(OUT, exist_ok=True)
    looks = {}
    for i in ids: looks.setdefault((tab()["ap"].get(tab()["im"].get(i, "")), SLOT.get(tab()["slot"].get(i))), set()).add(i)      # (two items that look the same are drawn once)
    for k in sorted(looks, key=str)[p::q]:
        i, *same = sorted(looks[k]); o = os.path.join(OUT, "worn-%d.png" % i)
        try: im = wear(i)
        except Exception as e: print(i, repr(e)[:160]); continue
        if im: [im.save(os.path.join(OUT, "worn-%d.png" % j)) for j in (i, *same)]
        else: print(i, "nothing to wear", tab()["slot"].get(i))
