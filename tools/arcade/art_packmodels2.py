"""Creatures for the pack fronts: any creature of the game as a lit, see-through cut-out (used by art_packfronts.py).

    python3 tools/arcade/art_packmodels2.py OUT.png "Edwin VanCleef" "Hogger|yaw=.5|anim=26" ...     a contact sheet

Reads the game files through tools/render (model.py, modeldata.py) and differs from its model frame in what a poster needs:
  hair, skin and eyes: each humanoid's own choices (hair style and colour, beard, face, eye colour), so heads aren't bald
    and grey, and the glowing eyes only a death knight has stay off. models.json has them only when wago.tools' customization
    tables could be read when it was made; here they come from the tables already in the cache, of any build.
  weapons: what the creature holds (cMaNGOS' creature_equip_template), or any item given by name
  any moment of any animation, light with a warm key, a cool fill, a coloured rim and soft shadow in the folds
"""
import csv, glob, gzip, io, json, math, os, re, struct, subprocess, sys
import numpy as np
from PIL import Image
def gaussian_filter(a, s):
    """Three box blurs, near enough to a Gaussian (scipy isn't always there)"""
    r = max(1, int(round(s))); a = a.astype(float)
    for _ in range(3):
        for ax in (0, 1):
            c = np.cumsum(np.concatenate([np.zeros_like(np.take(a, [0], ax)), np.pad(a, [(r, r) if k == ax else (0, 0) for k in (0, 1)], "edge")], ax), ax); n = a.shape[ax]
            a = (np.take(c, np.arange(2 * r + 1, n + 2 * r + 1), ax) - np.take(c, np.arange(n), ax)) / (2 * r + 1)
    return a
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, "..", "..")); CACHE = os.path.join(ROOT, "tools", "harness", ".cache")
WORK = os.path.join(CACHE, "t", "packart"); sys.path.insert(0, os.path.join(ROOT, "tools", "render"))
import model as R, modeldata as MD, particles as PT

# ---- the tables ----------------------------------------------------------------------------------------------------------
_T = None
def _newest(name):
    fs = sorted(glob.glob(os.path.join(CACHE, "wago", name + "-*.csv")))
    return list(csv.DictReader(open(fs[-1], encoding="utf-8")))
def _sql_rows(sql, table):
    """Every row of a cMaNGOS table: lists of strings"""
    val = re.compile(r"'((?:[^'\\]|\\.|'')*)'|([^,()]+)")
    for m in re.finditer(r"INSERT INTO `%s` VALUES (.*?);\n" % table, sql, re.S):
        for row in re.finditer(r"\((?:'(?:[^'\\]|\\.|'')*'|[^'()])*\)", m.group(1)):
            yield [a.replace("\\'", "'").replace("''", "'") if a or not b else b for a, b in val.findall(row.group(0))]
def tables():
    """{npc: name -> display, extra: display extra -> looks, weapon: name -> [item..], item: item -> (model, texture, kind)}"""
    global _T
    if _T: return _T
    p = os.path.join(WORK, "tables.json")
    if not os.path.exists(p):
        os.makedirs(WORK, exist_ok=True); D = R.data(); extra = {k: dict(v) for k, v in D["extra"].items()}
        real, MD.wago_table = MD.wago_table, _newest
        try: MD.customizations(extra, D["texfile"])
        finally: MD.wago_table = real
        sql = open(os.path.join(CACHE, "classic.sql"), encoding="utf-8", errors="replace").read()
        def cols(t): return re.findall(r"^\s*`(\w+)`", re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % t, sql, re.S).group(1), re.M)
        c = cols("creature_template"); iE, iN, iQ = c.index("Entry"), c.index("Name"), c.index("EquipmentTemplateId"); npc, eq = {}, {}
        for r in _sql_rows(sql, "creature_template"):
            if len(r) != len(c): continue
            d = D["creature"].get(int(r[iE]))
            if d: npc.setdefault(r[iN], d); eq.setdefault(r[iN], int(r[iQ]))
        for r in MD.table("Creature"):
            if MD.num(r["DisplayID_0"]): npc.setdefault(r["Name_lang"], MD.num(r["DisplayID_0"]))
        lua = "".join(open(f, encoding="utf-8").read() for f in sorted(glob.glob(os.path.join(ROOT, "Arcade*.lua"))))
        for b in re.findall(r"RG\.ARCADE_NPC = \{(.*?)\n\}", lua, re.S):
            for n, d in re.findall(r'\["((?:[^"\\]|\\.)+)"\] *= *(\d+)', b): npc[n.replace('\\"', '"')] = int(d)
        for b in re.findall(r"ARCADE_DUNGEON_CREATURE = \{(.*?)\n\}", lua, re.S):
            for n, d in re.findall(r'\["((?:[^"\\]|\\.)+)"\] *= *(\d+)', b):
                if int(d) in D["creature"]: npc.setdefault(n, D["creature"][int(d)])
        hold = {int(r[0]): [int(x) for x in r[1:4]] for r in _sql_rows(sql, "creature_equip_template")}
        weapon = {n: hold[q] for n, q in eq.items() if q in hold}
        ap = {r["ID"]: r["ItemDisplayInfoID"] for r in MD.table("ItemAppearance")}; im, mf, tf = {}, {}, {}
        for r in MD.table("ItemModifiedAppearance"): im.setdefault(int(r["ItemID"]), r["ItemAppearanceID"])
        for r in _newest("ModelFileData"): mf.setdefault(r["ModelResourcesID"], int(r["FileDataID"]))
        for r in _newest("TextureFileData"): tf.setdefault(r["MaterialResourcesID"], int(r["FileDataID"]))
        di = {r["ID"]: r for r in MD.table("ItemDisplayInfo")}; ic = cols("item_template"); a, b, k = ic.index("entry"), ic.index("name"), ic.index("InventoryType"); item, iname = {}, {}
        for r in _sql_rows(sql, "item_template"):
            if len(r) != len(ic) or int(r[k]) not in (13, 14, 15, 17, 21, 22, 23, 26): continue
            d = di.get(ap.get(im.get(int(r[a]), ""), ""))
            if d and mf.get(d["ModelResourcesID_0"]): item[int(r[a])] = [mf[d["ModelResourcesID_0"]], tf.get(d["ModelMaterialResourcesID_0"], 0), int(r[k])]; iname.setdefault(r[b], int(r[a]))
        json.dump(dict(npc=npc, extra=extra, weapon=weapon, item=item, iname=iname), open(p, "w"))
    _T = json.load(open(p)); _T["item"] = {int(k): v for k, v in _T["item"].items()}
    D = R.data()
    for k, v in _T["extra"].items(): D["extra"][int(k)] = v
    return _T

# ---- posing ----------------------------------------------------------------------------------------------------------------
def _track(m, anim, off, si, fmt, size, t):
    """A track's value at time t (ms) of sequence si"""
    d = m.raw; interp, gs = struct.unpack_from("<Hh", d, off); nt, ot = struct.unpack_from("<II", d, off + 4); nv, ov = struct.unpack_from("<II", d, off + 12); i = 0 if gs >= 0 else si
    if i >= nv: return None
    n, o = struct.unpack_from("<II", d, ov + 8 * i); src = anim if anim is not None and gs < 0 else d
    if not n: return None
    try:
        v = lambda k: struct.unpack_from("<" + fmt, src, o + size * k)
        if n == 1 or i >= nt: return v(0)
        k, q = struct.unpack_from("<II", d, ot + 8 * i); ts = struct.unpack_from("<%dI" % min(k, n), src, q); j = int(np.searchsorted(ts, t, "right")) - 1
        if j < 0: return v(0)
        if j >= len(ts) - 1 or not interp: return v(min(j, len(ts) - 1))
        f = (t - ts[j]) / max(1, ts[j + 1] - ts[j]); a, b = v(j), v(j + 1)
        if fmt == "4h":
            a, b = np.array(R._quat(a)), np.array(R._quat(b)); b = -b if a @ b < 0 else b; q = a + (b - a) * f; return tuple(q / np.linalg.norm(q))
        return tuple(x + (y - x) * f for x, y in zip(a, b))
    except struct.error: return None
def pose(m, anim=0, at=0.0):
    """Vertices, normals and bone matrices at a fraction (0..1) of an animation"""
    si = R.find_sequence(m, anim)
    if si is None or not m.bones: return m.pos.astype(float), m.normal.astype(float), None
    sq = m.sequences[si]; ex = None
    if not sq["flags"] & 0x20:
        f = m.afid.get((sq["id"], sq["var"])); raw = f and R.casc().read(f)
        if not raw: return pose(m, 0, at) if anim else (m.pos.astype(float), m.normal.astype(float), None)
        ex = raw[8:8 + struct.unpack_from("<I", raw, 4)[0]] if raw[:4] == b"AFM2" else raw
    t = at * sq["dur"]; mats = []
    for i, b in enumerate(m.bones):
        q = _track(m, ex, b["rot"], si, "4h", 8, t)
        q = (0, 0, 0, 1) if q is None else R._quat(q) if all(float(x).is_integer() for x in q) and max(map(abs, q)) > 1.01 else q
        M = R._mat_trs(_track(m, ex, b["trans"], si, "3f", 12, t) or (0, 0, 0), q, _track(m, ex, b["scale"], si, "3f", 12, t) or (1, 1, 1), b["pivot"])
        mats.append(mats[b["parent"]] @ M if 0 <= b["parent"] < i else M)
    A = np.array(mats); P = np.c_[m.pos, np.ones(len(m.pos))]; w = m.bw / 255.0; bi = np.minimum(m.bi.astype(int), len(A) - 1); p, n = np.zeros((len(P), 3)), np.zeros((len(P), 3))
    for k in range(4):
        Mk = A[bi[:, k]]; p += w[:, k:k + 1] * np.einsum("nij,nj->ni", Mk[:, :3], P); n += w[:, k:k + 1] * np.einsum("nij,nj->ni", Mk[:, :3, :3], m.normal)
    z = w.sum(1) < 1e-3; p[z], n[z] = m.pos[z], m.normal[z]
    return p, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6), A

# ---- drawing ----------------------------------------------------------------------------------------------------------------
norm = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9)
def _pixels(tri, X, Y, S, cull):
    """Every pixel of every triangle: triangle number, x, y and the three weights, in pieces"""
    a, b, c = tri.T; ax, ay, bx, by, cx, cy = X[a], Y[a], X[b], Y[b], X[c], Y[c]; ar = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay); ok = np.abs(ar) > 1e-6
    if cull: ok &= ar < 0
    x0 = np.clip(np.floor(np.minimum(np.minimum(ax, bx), cx)), 0, S).astype(int); x1 = np.clip(np.ceil(np.maximum(np.maximum(ax, bx), cx)), 0, S).astype(int)
    y0 = np.clip(np.floor(np.minimum(np.minimum(ay, by), cy)), 0, S).astype(int); y1 = np.clip(np.ceil(np.maximum(np.maximum(ay, by), cy)), 0, S).astype(int)
    W = x1 - x0; cnt = np.where(ok, np.maximum(W, 0) * np.maximum(y1 - y0, 0), 0); ids = np.nonzero(cnt)[0]; s = 0
    while s < len(ids):
        e = s + max(1, int(np.searchsorted(np.cumsum(cnt[ids[s:]]), 3_000_000))); q = ids[s:e]; s = e; n = cnt[q]; t = np.repeat(q, n); o = np.arange(n.sum()) - np.repeat(np.cumsum(n) - n, n)
        px, py = x0[t] + o % W[t], y0[t] + o // W[t]; gx, gy = px + .5, py + .5
        w0 = ((bx[t] - gx) * (cy[t] - gy) - (cx[t] - gx) * (by[t] - gy)) / ar[t]; w1 = ((cx[t] - gx) * (ay[t] - gy) - (ax[t] - gx) * (cy[t] - gy)) / ar[t]; w2 = 1 - w0 - w1; i = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
        if i.any(): yield t[i], px[i], py[i], np.stack([w0[i], w1[i], w2[i]], 1)
def _sample(T, uv):
    h, w = T.shape[:2]; u, v = (uv[:, 0] % 1) * w - .5, (uv[:, 1] % 1) * h - .5; iu, iv = np.floor(u).astype(int), np.floor(v).astype(int); fu, fv = (u - iu)[:, None], (v - iv)[:, None]
    return (T[iv % h, iu % w] * (1 - fu) + T[iv % h, (iu + 1) % w] * fu) * (1 - fv) + (T[(iv + 1) % h, iu % w] * (1 - fu) + T[(iv + 1) % h, (iu + 1) % w] * fu) * fv
def _parts(m, disp, ex, mats, hold, hide, add):
    """The body, its helmet and shoulders, and what it holds: (model, matrix, texture picker, geosets shown)"""
    show = R.visible_subs(m.skin[2], {}, ex) if ex else R.visible_subs(m.skin[2], {}); show = {s for s in show if s not in hide and (s < 100 or s // 100 * 100 not in hide)} | set(add)
    out = [(m, None, lambda mm, ti: R.texture_for(mm, ti, disp), show)]
    def worn(f, t, at, mirror=False):
        try: am = R.load_model(f)
        except Exception as e: print("  no model", f, e); return
        M = R.attachment_matrix(m, mats, at)
        if M is not None: out.append((am, M, lambda mm, ti: (mm.txid[ti] if ti < len(mm.txid) else None) if mm.textures[ti]["type"] == 0 else t or None, R.visible_subs(am.skin[2], {})))
    for at, f, t in ((ex or {}).get("items") or {}).get("att") or []: worn(f, t, at)
    for at, it in hold: worn(tables()["item"][it][0], tables()["item"][it][1], at)
    return out
def look(name):
    """name -> (display, weapons it holds as [(hand, item)])"""
    T = tables(); d = int(name) if str(name).isdigit() else T["npc"].get(name)
    h = [] if str(name).isdigit() else T["weapon"].get(name) or []
    return d, [((0 if T["item"][i][2] == 14 else at), i) for at, i in zip((1, 2), h) if i in T["item"]]
def draw(name, size=640, yaw=.45, pitch=.06, anim=0, at=.0, hold=None, rim=(.55, .7, 1.0), key=(1.14, 1.02, .86), fill=(.55, .72, 1.05), amb=.36, hide=(), add=(), persp=.35, tint=None, fx=1.0, sat=1.0, gain=1.0, roll=0., nz=None):
    """-> RGBA size x size, the creature filling it. hold: [(1 right or 2 left hand, item name or number)] instead of its own."""
    T = tables(); disp_id, held = look(name)
    if not disp_id: raise KeyError("no display for " + str(name))
    if hold is not None: held = [(h, i if isinstance(i, int) else T["iname"][i]) for h, i in hold]
    disp = R.data()["display"][disp_id]; ex = R.extra_for(disp); m = R.load_model(disp["file"]); p, n, mats = pose(m, anim, at); parts = _parts(m, disp, ex, mats, held, hide, add); S = size * 2
    f = np.array([math.cos(yaw) * math.cos(pitch), math.sin(yaw) * math.cos(pitch), math.sin(pitch)]); r = norm(np.cross([0, 0, 1.0], f)); u = np.cross(f, r)
    if roll: r, u = r * math.cos(roll) + u * math.sin(roll), u * math.cos(roll) - r * math.sin(roll)
    F = np.stack([r, u, f]); geo = []
    for k, (pm, M, tex, show) in enumerate(parts):
        if k: q, qn, _ = pose(pm); q = q @ M[:3, :3].T + M[:3, 3]; qn = norm(qn @ M[:3, :3].T)
        else: q, qn = p, n
        geo.append([q @ F.T, qn @ F.T])
    jobs = []
    for k, (pm, M, tex, show) in enumerate(parts):
        vm, ix, subs, bats = pm.skin
        for bi, b in enumerate(bats):
            s = subs[b["sub"]]
            if s["id"] not in show or not s["icount"]: continue
            fl, bl = pm.materials[b["mat"]] if b["mat"] < len(pm.materials) else (0, 0); ti = pm.texture_combos[b["tcombo"]] if b["tcombo"] < len(pm.texture_combos) else -1; X = R.load_tex(tex(pm, ti)) if 0 <= ti < len(pm.textures) else None
            if X is None:
                if bl or pm.textures[ti]["type"] in (6, 8, 19) or not 0 <= ti < len(pm.textures): continue
                X = np.full((2, 2, 4), .5, np.float32); X[..., 3] = 1
            a = 1.0; w = pm.weight_combos[b["wcombo"]] if b["wcombo"] < len(pm.weight_combos) else 9999
            if w < len(pm.weights) and pm.weights[w] is not None: a = float(np.clip(pm.weights[w], 0, 1))
            col = np.ones(3)
            if b["color"] < len(pm.colors):
                c, ca = pm.colors[b["color"]]; col = np.array(c, float) if c else col; a *= float(np.clip(ca, 0, 1)) if ca is not None else 1
            if a > .02: jobs.append((bl > 1, b["prio"], b["layer"], k, bi, bl, fl, vm[ix[s["istart"]:s["istart"] + s["icount"]]].reshape(-1, 3), X, a, col))
    jobs.sort(key=lambda j: j[:5]); solid = [j for j in jobs if j[5] <= 2] or jobs
    pts = np.concatenate([geo[j[3]][0][np.unique(j[7])] for j in solid]); lo, hi = pts.min(0), pts.max(0); L = max(hi[0] - lo[0], hi[1] - lo[1]); mid = (lo + hi) / 2; dist = L / max(persp, 1e-3)
    def proj(q):
        w = dist / np.maximum(dist - (q[:, 2] - mid[2]), 1e-3); return (q[:, 0] - mid[0]) * w, (q[:, 1] - mid[1]) * w, q[:, 2]
    x, y, _ = proj(pts); bx = (x.min(), x.max(), y.min(), y.max()); sc = .94 * S / max(bx[1] - bx[0], bx[3] - bx[2]); ox, oy = (bx[0] + bx[1]) / 2, (bx[2] + bx[3]) / 2
    zb = np.full((S, S), -1e9); rgb = np.zeros((S, S, 3)); al = np.zeros((S, S)); nb = np.zeros((S, S, 3)); lit = np.zeros((S, S), bool); glow = np.zeros((S, S, 3))
    kd, fd = norm(np.array([-.55, .72, .62])), norm(np.array([.85, -.05, .45])); half = norm(kd + np.array([0, 0, 1.0])); key, fill, rim = map(np.array, (key, fill, rim))
    def shade(base, nn):
        nn = np.where(nn[:, 2:] < 0, -nn, nn); kl = np.clip(nn @ kd * .85 + .15, 0, None)[:, None]; L = amb + .92 * kl * key + .34 * np.clip(nn @ fd, 0, None)[:, None] * fill
        rm = np.clip(1 - nn[:, 2:], 0, 1) ** 2.6 * np.clip(.45 + .8 * nn[:, 1:2], .1, 1); sp = np.clip(nn @ half, 0, None)[:, None] ** 26 * (.08 + .7 * base.mean(1, keepdims=True)); return base * L + rm * rim * (.22 + .9 * base) + sp * [1, .96, .86]
    eps = L * 2e-3
    for bld, _, layer, k, _, bl, fl, tri, X, a, col in jobs:
        q, qn = geo[k]; sx, sy, Z = proj(q); sx = (sx - ox) * sc + S / 2; sy = S / 2 - (sy - oy) * sc; U = parts[k][0].uv
        for t, px, py, w in _pixels(tri, sx, sy, S, not fl & 4):
            v = tri[t]; z = (w * Z[v]).sum(1); ok = z >= zb[py, px] - (eps if bld or layer else 0)
            if not ok.any(): continue
            px, py, w, v, z = px[ok], py[ok], w[ok], v[ok], z[ok]; c = _sample(X, np.einsum("nk,nkj->nj", w, U[v])); ta = c[:, 3] * a; base = c[:, :3] * col; nn = norm(np.einsum("nk,nkj->nj", w, qn[v]))
            if bl == 1: g = ta > .5; px, py, z, base, nn, ta = px[g], py[g], z[g], base[g], nn[g], ta[g]
            if not len(px): continue
            if bl <= 1:
                o = np.lexsort((-z, py * S + px)); ky = (py * S + px)[o]; first = np.r_[True, ky[1:] != ky[:-1]]; o = o[first]; px, py, z, base, nn = px[o], py[o], z[o], base[o], nn[o]
                rgb[py, px] = base if fl & 1 else shade(base, nn); al[py, px] = 1; zb[py, px] = z; nb[py, px] = nn; continue
            o = np.lexsort((z, py * S + px)); px, py, base, nn, ta, z = px[o], py[o], base[o], nn[o], ta[o], z[o]; ky = py * S + px; st = np.r_[0, np.nonzero(ky[1:] != ky[:-1])[0] + 1]; rank = np.arange(len(ky)) - np.repeat(st, np.diff(np.r_[st, len(ky)]))
            c3 = base if fl & 1 or bl > 2 else shade(base, nn)
            for rk in range(min(int(rank.max()) + 1, 12)):
                g = rank == rk; X_, Y_, C, A = px[g], py[g], c3[g], ta[g][:, None]
                if bl in (3, 4, 7): glow[Y_, X_] += C * A * fx
                elif bl in (5, 6): rgb[Y_, X_] *= C * (2 if bl == 6 else 1) * A + 1 - A
                else: rgb[Y_, X_] = C * A + rgb[Y_, X_] * (1 - A); al[Y_, X_] = A[:, 0] + al[Y_, X_] * (1 - A[:, 0]); s = A[:, 0] > .6; zb[Y_[s], X_[s]] = np.maximum(zb[Y_[s], X_[s]], z[g][s])
    # soft shadow where something nearer stands close by (folds, chins, between the legs)
    if amb < 1:
        occ = np.zeros((S, S)); on = al > .5; zz = np.where(on, zb, np.nan); zf = np.where(on, zb, 0.); wf = on.astype(float)
        for sg, st in ((S / 160, .5), (S / 50, .55)):
            bz = gaussian_filter(zf, sg) / np.maximum(gaussian_filter(wf, sg), 1e-3); occ += st * np.clip((bz - np.nan_to_num(zz, nan=1e9)) / (L * sg / S * 3.2), 0, 1)
        rgb *= (1 - np.clip(occ, 0, .72))[..., None]
    if fx:
        for em, cen, hf, pc, cells in PT.spawn(m, mats, seed=int(disp["file"])) if m.raw else ():
            pv, puv, pcol, tri = PT.quads(em, cen, hf, pc, cells, r, u); q = pv @ F.T; sx, sy, Z = proj(q); sx = (sx - ox) * sc + S / 2; sy = S / 2 - (sy - oy) * sc; X = R.load_tex(R.texture_for(m, em["tex"], disp)) if em["tex"] < len(m.textures) else None; X = PT.blob() if X is None else X
            for t, px, py, w in _pixels(tri.astype(int), sx, sy, S, False):
                v = tri[t]; ok = (w * Z[v]).sum(1) >= zb[py, px]; px, py, w, v = px[ok], py[ok], w[ok], v[ok]
                if not len(px): continue
                c = _sample(X, np.einsum("nk,nkj->nj", w, puv[v])) * np.einsum("nk,nkj->nj", w, pcol[v]); lum = c[:, :3] * c[:, 3:] * fx
                if em["blend"] in (3, 4, 7): np.add.at(glow, (py, px), lum * .8)
                else: A = c[:, 3:]; rgb[py, px] = c[:, :3] * A + rgb[py, px] * (1 - A); al[py, px] = np.maximum(al[py, px], A[:, 0])
    if tint is not None: g = rgb.mean(-1, keepdims=True); rgb = rgb * (1 - tint[3]) + g * np.array(tint[:3]) * tint[3]
    glow = 1 - np.exp(-glow * 1.15); ga = np.clip(glow.max(-1), 0, 1); P = rgb * al[..., None]; P = 1 - (1 - np.clip(P, 0, None)) * (1 - glow) if False else P + glow * (1 - .35 * np.clip(P, 0, 1)); A = np.maximum(al, ga)
    P *= gain; P = np.where(P > .8, .8 + (1 - np.exp(-(P - .8) * 2.2)) * .2, P); g = P.mean(-1, keepdims=True); P = np.clip(g + (P - g) * sat, 0, None)
    im = np.dstack([P, A]).reshape(size, 2, size, 2, 4).mean((1, 3)); A = im[..., 3:]; im[..., :3] = np.where(A > 1e-3, im[..., :3] / np.maximum(A, 1e-3), 0)
    return Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8), "RGBA")
def parse(s):
    """"Name|yaw=.5|anim=26|hold=2:Item+1:Item" -> name, options"""
    n, *o = s.split("|"); d = {}
    for x in o:
        k, v = x.split("=", 1); d[k] = ([] if not v else [(int(h.split(":")[0]), h.split(":")[1]) for h in v.split("+")]) if k == "hold" else tuple(int(q) for q in v.split(",")) if k in ("hide", "add") else tuple(float(q) for q in v.split(",")) if "," in v else int(v) if k in ("anim", "size") else float(v)
    return n, d
if __name__ == "__main__":
    from PIL import ImageDraw
    out, names = sys.argv[1], sys.argv[2:]; c = min(6, len(names)); s = 330; W = Image.new("RGB", (c * s, (len(names) + c - 1) // c * (s + 14)), (74, 72, 88)); d = ImageDraw.Draw(W)
    for i, q in enumerate(names):
        n, o = parse(q); at = (i % c * s, i // c * (s + 14))
        try: im = draw(n, size=s, **o); W.paste(im, at, im)
        except Exception as e: import traceback; traceback.print_exc(limit=-2, file=sys.stdout); print(n, "failed", repr(e)[:200])
        d.text((at[0] + 3, at[1] + s), q[:52], fill="white")
    W.save(out); print(out, W.size)
