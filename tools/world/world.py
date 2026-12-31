"""The game's outdoor world, read from the local install, as plain arrays: terrain tiles (ADT), buildings (WMO), trees and
props (M2) and textures (BLP). Local use, for tools/world/serve.py; nothing read here is ever committed.

World coordinates are the game's: x north, y west, z up, in yards."""
import os, sys, struct, csv, io, json, threading
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "render"))
from casc import Casc
import model as m2mod
CACHE = os.path.join(HERE, "..", "harness", ".cache", "world")
C0 = 17066.0 + 2.0 / 3.0
TILE, CHUNK = 1600.0 / 3.0, 100.0 / 3.0
_lock = threading.RLock()
_casc = None

class Slim:
    """the install's file index as sorted arrays (about 50 MB, where casc.Casc's dictionaries take 2 GB)"""
    def __init__(self):
        import glob
        from casc import DEFAULT_DIRS, blte, name_hash
        self.blte, self.hash = blte, name_hash; self.dir = os.environ.get("WOW_DIR") or next(d for d in DEFAULT_DIRS if os.path.isdir(d))
        tag = str(int(os.path.getmtime(os.path.join(self.dir, ".build.info")))); p = os.path.join(CACHE, "slim-%s.npz" % tag)
        if not os.path.exists(p):
            c = Casc(); rows = []
            for f, ck in c.fdid.items():
                e = c.enc.get(ck); i = c.index.get(e[:9]) if e else None
                if i: rows.append((f, *i))
            rows.sort(); a = np.array(rows, "i8"); nm = sorted((h, f) for h, f in c.names.items())
            np.savez(p + ".tmp.npz", a=a, h=np.array([h for h, _ in nm], "u8"), f=np.array([f for _, f in nm], "u4")); os.replace(p + ".tmp.npz", p)
        z = np.load(p); a = z["a"]; self.id, self.arch, self.off, self.size = a[:, 0].astype("u4"), a[:, 1].astype("u2"), a[:, 2].astype("u4"), a[:, 3].astype("u4")
        self.h, self.f = z["h"], z["f"]; self._files = {}
    def file_id(self, path):
        k = np.uint64(self.hash(path)); i = int(np.searchsorted(self.h, k)); return int(self.f[i]) if i < len(self.h) and self.h[i] == k else None
    def read(self, fid):
        if not isinstance(fid, (int, np.integer)): fid = self.file_id(fid)
        if fid is None: return None
        i = int(np.searchsorted(self.id, fid))
        if i >= len(self.id) or self.id[i] != fid: return None
        n = int(self.arch[i]); f = self._files.get(n)
        if not f: f = self._files[n] = open(os.path.join(self.dir, "Data", "data", "data.%03d" % n), "rb")
        f.seek(int(self.off[i])); raw = f.read(int(self.size[i]))
        try: return self.blte(raw[30:])
        except (KeyError, PermissionError): return None

def casc():
    global _casc
    with _lock:
        if _casc is None: _casc = Slim()
        return _casc
m2mod.casc = casc

def read(fid, keep=True):
    if not fid: return None
    with _lock:
        return casc().read(int(fid))

def chunks(d):
    o, n = 0, len(d)
    while o + 8 <= n:
        s = struct.unpack_from("<I", d, o + 4)[0]
        yield d[o:o + 4][::-1].decode("latin1"), d[o + 8:o + 8 + s]
        o += 8 + s

def table(name):
    return list(csv.DictReader(open(os.path.join(CACHE, name + ".csv"), encoding="utf-8")))

_wdt = {}
def wdt(mapid):
    if mapid not in _wdt:
        row = next(r for r in table("Map") if int(r["ID"]) == mapid)
        ch = dict(chunks(read(int(row["WdtFileDataID"]))))
        flags = struct.unpack_from("<I", ch["MPHD"])[0]
        ids = np.frombuffer(ch["MAID"], "<u4").reshape(64, 64, 8) if "MAID" in ch else np.zeros((64, 64, 8), "u4")
        _wdt[mapid] = {"flags": flags, "ids": ids, "modf": ch.get("MODF")}
    return _wdt[mapid]

def tile_of(x, y): return int((C0 - y) // TILE), int((C0 - x) // TILE)

# vertex layout of one chunk: 9 outer, 8 inner, 9 outer ... (145)
_ox, _oy = [], []
for i in range(17):
    for j in range(9 if i % 2 == 0 else 8):
        _ox.append(i * 0.5); _oy.append(j + (0 if i % 2 == 0 else 0.5))
OX = np.array(_ox, "f4") * CHUNK / 8; OY = np.array(_oy, "f4") * CHUNK / 8

def _chunk_idx():
    out = np.zeros((8, 8, 12), "u4")
    for r in range(8):
        for c in range(8):
            a = r * 17 + c; b = a + 1; m = a + 9; d = a + 17; e = d + 1
            out[r, c] = [m, b, a, m, e, b, m, d, e, m, a, d]
    return out
CIDX = _chunk_idx()

def area_scan(mapid, tx, ty):
    """[(areaid, x, y, z)] for each chunk of a tile"""
    f = int(wdt(mapid)["ids"][ty, tx][0])
    d = read(f, keep=False) if f else None
    if not d: return []
    out = []
    for t, b in chunks(d):
        if t != "MCNK": continue
        area = struct.unpack_from("<I", b, 0x34)[0]
        x, y, z = struct.unpack_from("<3f", b, 0x68)
        h = None
        for t2, b2 in chunks(b[128:]):
            if t2 == "MCVT": h = np.frombuffer(b2[:580], "<f4"); break
        out.append((area, x - CHUNK / 2, y - CHUNK / 2, z + (float(h[72]) if h is not None else 0)))
    return out

_liq = None
def liquid_kind(lid):
    """0 water, 1 ocean, 2 magma, 3 slime, 4 tar (the table files its fel water and tar under magma's sounds: told by name)"""
    global _liq
    if _liq is None:
        _liq = {}
        for r in table("LiquidType"):
            k, n = int(r.get("SoundBank") or 0), r["Name"]
            _liq[int(r["ID"])] = k if k != 2 else 4 if "Tar Pit" in n else 3 if "Fel" in n or "Green" in n else 2
    return _liq.get(lid, 0)

def _alpha(b, off, flags, big):
    if flags & 0x200:
        out = np.zeros(4096, "u1"); i = off; o = 0
        while o < 4096 and i < len(b):
            c = b[i]; n = c & 0x7F; i += 1
            if n == 0: continue
            if c & 0x80: out[o:o + n] = b[i]; i += 1
            else:
                s = np.frombuffer(b[i:i + n], "u1")[:4096 - o]; out[o:o + len(s)] = s; i += n
            o += n
        return out.reshape(64, 64)
    if big:
        a = np.frombuffer(b[off:off + 4096], "u1")
        return a.reshape(64, 64) if len(a) == 4096 else np.zeros((64, 64), "u1")
    a = np.frombuffer(b[off:off + 2048], "u1")
    if len(a) < 2048: return np.zeros((64, 64), "u1")
    out = np.zeros(4096, "u1"); out[0::2] = (a & 15) * 17; out[1::2] = (a >> 4) * 17
    out = out.reshape(64, 64).copy(); out[63] = out[62]; out[:, 63] = out[:, 62]
    return out

def place_matrix(pos, rot, scale):
    """an ADT placement (MDDF/MODF) -> the 4x4 model-to-world matrix, world = z up"""
    rx, ry, rz = [np.radians(v) for v in (rot[2] - 90, rot[1] - 270, -rot[0])]
    c, s = np.cos, np.sin
    X = np.array([[1, 0, 0], [0, c(rx), -s(rx)], [0, s(rx), c(rx)]])
    Y = np.array([[c(ry), 0, s(ry)], [0, 1, 0], [-s(ry), 0, c(ry)]])
    Z = np.array([[c(rz), -s(rz), 0], [s(rz), c(rz), 0], [0, 0, 1]])
    A = np.array([[0, 0, 1], [1, 0, 0], [0, 1, 0.0]])
    M = np.eye(4); M[:3, :3] = A @ Y @ Z @ X * scale
    M[:3, 3] = [C0 - pos[2], C0 - pos[0], pos[1]]
    return M

def quat_matrix(pos, q, scale):
    x, y, z, w = q
    M = np.eye(4)
    M[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                          [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * scale
    M[:3, 3] = pos
    return M

def tile_objects(mapid, tx, ty):
    f = int(wdt(mapid)["ids"][ty, tx][1]); d = read(f) if f else None
    dood, wmo = [], []
    if d:
        ch = {}
        for t, b in chunks(d):
            if t != "MCNK": ch[t] = b
        def names(pool, idx):
            if idx not in ch or pool not in ch: return []
            return [ch[pool][o:ch[pool].index(b"\0", o)].decode() for o in struct.unpack("<%dI" % (len(ch[idx]) // 4), ch[idx])]
        mn, wn = names("MMDX", "MMID"), names("MWMO", "MWID")
        b = ch.get("MDDF", b"")
        for i in range(len(b) // 36):
            nid, uid, px, py, pz, rx, ry, rz, sc, fl = struct.unpack_from("<II6fHH", b, i * 36)
            fid = nid if fl & 0x40 else casc().file_id(mn[nid]) if nid < len(mn) else 0
            dood.append((fid, uid, place_matrix((px, py, pz), (rx, ry, rz), sc / 1024.0)))
        wmo = modf(ch.get("MODF", b""), wn)
    return dood, wmo

def modf(b, wn=()):
    out = []
    for i in range(len(b) // 64):
        v = struct.unpack_from("<II6f6f4H", b, i * 64)
        fl, dset, nset, sc = v[14:18]
        fid = v[0] if fl & 0x8 else casc().file_id(wn[v[0]]) if v[0] < len(wn) else 0
        out.append((fid, v[1], place_matrix(v[2:5], v[5:8], sc / 1024.0 if fl & 4 and sc else 1.0), dset))
    return out

def tile(mapid, tx, ty, detail=True):
    w = wdt(mapid); ids = [int(v) for v in w["ids"][ty, tx]]
    d = read(ids[0]) if ids[0] else None
    if not d: return None, {}
    P = np.zeros((256, 3), "f4"); H = np.zeros((256, 145), "f4"); N = np.zeros((256, 145, 3), "i1"); N[..., 2] = 127
    V = np.full((256, 145, 4), 127, "u1"); idx = []; rng = np.zeros((256, 2), "u4"); area = np.zeros(256, "u4"); water = []
    n = 0; total = 0; mh2o = None; hdrs = []
    for t, b in chunks(d):
        if t == "MH2O": mh2o = b
        if t != "MCNK": continue
        fl, ix, iy = struct.unpack_from("<3I", b, 0)
        k = iy * 16 + ix
        P[k] = struct.unpack_from("<3f", b, 0x68); area[k] = struct.unpack_from("<I", b, 0x34)[0]
        holes = np.zeros((8, 8), bool)
        if fl & 0x10000:
            hb = b[0x14:0x1C]
            for r in range(8):
                for c in range(8): holes[r, c] = hb[r] >> c & 1
        else:
            lo = struct.unpack_from("<H", b, 0x3C)[0]
            for r in range(8):
                for c in range(8): holes[r, c] = lo >> ((r // 2) * 4 + c // 2) & 1
        for t2, b2 in chunks(b[128:]):
            if t2 == "MCVT": H[k] = np.frombuffer(b2[:580], "<f4")
            elif t2 == "MCNR": N[k] = np.frombuffer(b2[:435], "i1").reshape(145, 3)
            elif t2 == "MCCV": V[k] = np.frombuffer(b2[:580], "u1").reshape(145, 4)[:, [2, 1, 0, 3]]
        q = CIDX[~holes].reshape(-1) + k * 145
        rng[k] = (total, len(q)); idx.append((k, q)); total += len(q)
    idx = np.concatenate([q for _, q in idx]) if idx else np.zeros(0, "u4")
    # water
    wv, wi, wk = [], [], []
    if mh2o:
        for k in range(256):
            oi, nl, oa = struct.unpack_from("<3I", mh2o, k * 12)
            for l in range(nl):
                lt, lvf, mn, mx, xo, yo, ww, hh, oe, ov = struct.unpack_from("<HHffBBBBII", mh2o, oi + l * 24)
                kind = liquid_kind(lt)
                hs = np.full((hh + 1, ww + 1), mn, "f4")
                if ov and lvf != 2:
                    try:
                        a = np.frombuffer(mh2o, "<f4", (ww + 1) * (hh + 1), ov).reshape(hh + 1, ww + 1)
                        if np.isfinite(a).all() and a.min() > mn - 2 and a.max() < mx + 2: hs = a
                    except ValueError: pass
                bits = None
                if oe: bits = np.unpackbits(np.frombuffer(mh2o, "u1", (ww * hh + 7) // 8, oe), bitorder="little")
                base = len(wv); u = CHUNK / 8
                for r in range(hh + 1):
                    for c in range(ww + 1): wv.append((P[k, 0] - (yo + r) * u + .12 * ((r == 0) - (r == hh)), P[k, 1] - (xo + c) * u + .12 * ((c == 0) - (c == ww)), hs[r, c]))   # (a little past its edge: no gap to the next chunk's water)
                for r in range(hh):
                    for c in range(ww):
                        if bits is not None and not bits[r * ww + c]: continue
                        a = base + r * (ww + 1) + c
                        wi += [a, a + ww + 1, a + 1, a + 1, a + ww + 1, a + ww + 2]; wk.append(kind)
    # layers
    layers = [[] for _ in range(256)]; amap = np.zeros((1024, 1024, 4), "u1"); params = []
    dt = read(ids[3]) if ids[3] and detail else None
    if dt:
        big = w["flags"] & (4 | 0x80); did = hid = (); txp = None; k = 0; tch = []
        for t, b in chunks(dt):
            if t == "MDID": did = struct.unpack("<%dI" % (len(b) // 4), b)
            elif t == "MHID": hid = struct.unpack("<%dI" % (len(b) // 4), b)
            elif t == "MTXP": txp = b
            elif t == "MCNK": tch.append(b)
        for i in range(len(did)):
            f, hsx, ho = struct.unpack_from("<Iff", txp, i * 16) if txp and len(txp) >= (i + 1) * 16 else (0, 0.0, 1.0)
            params.append([int(did[i]), int(hid[i]) if i < len(hid) else 0, 8.0 / (1 << (f >> 4 & 15)), hsx, ho])
        for k, b in enumerate(tch):
            sub = dict(chunks(b)); ly = sub.get("MCLY", b""); al = sub.get("MCAL", b"")
            r, c = divmod(k, 16)
            for i in range(min(4, len(ly) // 16)):
                ti, fl, oa, eff = struct.unpack_from("<4I", ly, i * 16)
                layers[k].append([ti, eff if eff < 0xFFFFFFF0 else 0])
                if i and fl & 0x100: amap[r * 64:r * 64 + 64, c * 64:c * 64 + 64, i - 1] = _alpha(al, oa, fl, big)
    dood, wmo = tile_objects(mapid, tx, ty) if detail or True else ([], [])
    meta = {"layers": layers, "tex": params, "maptex": ids[5],
            "dood": [[int(a or 0), int(u)] for a, u, _ in dood], "wmo": [[int(a or 0), int(u), int(s)] for a, u, _, s in wmo]}
    arr = {"P": P, "H": H, "N": N, "V": V, "idx": idx.astype("u4"), "rng": rng, "area": area,
           "wv": np.array(wv, "f4").reshape(-1, 3), "wi": np.array(wi, "u4"), "wk": np.array(wk, "u1"), "alpha": amap if dt else np.zeros(0, "u1"),
           "dm": np.array([m.T for _, _, m in dood], "f4").reshape(-1, 16), "wm": np.array([m.T for _, _, m, _ in wmo], "f4").reshape(-1, 16)}
    return meta, arr

# ---------------------------------------------------------------- WMO
def wmo(fid):
    d = read(fid)
    if not d: return None, {}
    ch = dict(chunks(d))
    ntex, ngrp, npor, nlgt, ndn, ndd, nds, amb, wid = struct.unpack_from("<7III", ch["MOHD"], 0)
    mflags = struct.unpack_from("<H", ch["MOHD"], 60)[0]
    texn = ch.get("MOTX")
    mats = []
    for i in range(len(ch["MOMT"]) // 64):
        v = struct.unpack_from("<IIIIIIIIII", ch["MOMT"], i * 64)
        t1 = v[3]
        if texn and t1 < len(texn): t1 = casc().file_id(texn[t1:texn.index(b"\0", t1)].decode()) or 0
        mats.append([v[0], v[1], v[2], int(t1), v[4]])
    gids = struct.unpack("<%dI" % (len(ch.get("GFID", b"")) // 4), ch.get("GFID", b""))[:ngrp]
    pos, nor, uv, colr, idx, bat, wv, wi, wk = [], [], [], [], [], [], [], [], []
    base = 0; ib = 0
    for g in gids:
        gd = read(g)
        if not gd: continue
        top = dict(chunks(gd)); mo = top.get("MOGP")
        if not mo: continue
        gfl = struct.unpack_from("<I", mo, 8)[0]; tb, inb, exb = struct.unpack_from("<3H", mo, 40); gliq = struct.unpack_from("<I", mo, 52)[0]
        sub = {}
        for t, b in chunks(mo[68:]): sub.setdefault(t, []).append(b)
        if "MOVT" not in sub: continue
        p = np.frombuffer(sub["MOVT"][0], "<f4").reshape(-1, 3)
        no = np.frombuffer(sub["MONR"][0], "<f4").reshape(-1, 3) if "MONR" in sub else np.tile(np.array([0, 0, 1], "f4"), (len(p), 1))
        t = np.frombuffer(sub["MOTV"][0], "<f4").reshape(-1, 2) if "MOTV" in sub else np.zeros((len(p), 2), "f4")
        c = np.frombuffer(sub["MOCV"][0], "u1").reshape(-1, 4)[:, [2, 1, 0, 3]] if "MOCV" in sub else np.full((len(p), 4), 127, "u1")
        if len(c) != len(p): c = np.full((len(p), 4), 127, "u1")
        ix = np.frombuffer(sub["MOVI"][0], "<u2").astype("u4") if "MOVI" in sub else np.frombuffer(sub["MOVX"][0], "<u4") if "MOVX" in sub else np.zeros(0, "u4")
        for i, bb in enumerate(range(0, len(sub.get("MOBA", [b""])[0]) // 24 * 24, 24)):
            b = sub["MOBA"][0]
            big = struct.unpack_from("<H", b, bb + 10)[0]
            st, cnt, v0, v1, fl, mt = struct.unpack_from("<IHHHBB", b, bb + 12)
            mid = big if fl & 2 else mt
            ext = bool(gfl & 0x8) or (gfl & 0x40) or i >= tb + inb
            bat.append([ib + st, cnt, mid, 1 if ext else 0])
        pos.append(p); nor.append(no); uv.append(t); colr.append(c); idx.append(ix + base); base += len(p); ib += len(ix)
        if "MLIQ" in sub:
            b = sub["MLIQ"][0]; xv, yv, xt, yt = struct.unpack_from("<4I", b, 0); cx, cy, cz = struct.unpack_from("<3f", b, 16)
            hs = np.frombuffer(b, np.dtype([("f", "<u4"), ("h", "<f4")]), xv * yv, 30)["h"]
            tl = np.frombuffer(b, "u1", xt * yt, 30 + 8 * xv * yv)
            if mflags & 4: kind = liquid_kind(gliq)
            else: kind = (gliq - 1) & 3 if 0 < gliq <= 20 else gliq & 3
            b0 = len(wv); u = CHUNK / 8
            for r in range(yv):
                for q in range(xv): wv.append((cx + q * u, cy + r * u, float(hs[r * xv + q])))
            for r in range(yt):
                for q in range(xt):
                    if tl[r * xt + q] & 15 == 15: continue
                    a = b0 + r * xv + q; wi += [a, a + 1, a + xv, a + 1, a + xv + 1, a + xv]; wk.append(kind)
    # doodads by set
    did = struct.unpack("<%dI" % (len(ch.get("MODI", b"")) // 4), ch.get("MODI", b""))
    modn = ch.get("MODN"); dd = ch.get("MODD", b""); dl, dm = [], []
    for i in range(len(dd) // 40):
        n = struct.unpack_from("<I", dd, i * 40)[0] & 0xFFFFFF
        px, py, pz, qx, qy, qz, qw, sc = struct.unpack_from("<8f", dd, i * 40 + 4)
        f = did[n] if did and n < len(did) else casc().file_id(modn[n:modn.index(b"\0", n)].decode()) if modn and n < len(modn) else 0
        dl.append(int(f or 0)); dm.append(quat_matrix((px, py, pz), (qx, qy, qz, qw), sc).T)
    sets = [list(struct.unpack_from("<II", ch["MODS"], i * 32 + 20)) for i in range(len(ch.get("MODS", b"")) // 32)]
    cat = lambda L, t, s: np.concatenate(L).astype(t) if L else np.zeros(s, t)
    arr = {"pos": cat(pos, "f4", (0, 3)), "nor": cat(nor, "f4", (0, 3)), "uv": cat(uv, "f4", (0, 2)), "col": cat(colr, "u1", (0, 4)), "idx": cat(idx, "u4", 0),
           "wv": np.array(wv, "f4").reshape(-1, 3), "wi": np.array(wi, "u4"), "wk": np.array(wk, "u1"), "dm": np.array(dm, "f4").reshape(-1, 16)}
    return {"mats": mats, "bat": bat, "sets": sets, "dood": dl}, arr

# ---------------------------------------------------------------- M2
def m2(fid):
    with _lock:
        try: m = m2mod.load_model(int(fid))
        except Exception as e: return None, {}
    m2mod._models.clear()
    verts, idx, subs, batches = m.skin
    seen, bat = set(), []
    for b in sorted(batches, key=lambda b: b["layer"]):
        if b["layer"] > 0 and b["sub"] in seen: continue
        seen.add(b["sub"]); s = subs[b["sub"]]
        ti = m.texture_combos[b["tcombo"]] if b["tcombo"] < len(m.texture_combos) else -1
        if ti < 0 or ti >= len(m.textures): continue
        tex = m.txid[ti] if ti < len(m.txid) and m.textures[ti]["type"] == 0 else 0
        fl, bl = m.materials[b["mat"]] if b["mat"] < len(m.materials) else (0, 0)
        al = 1.0
        if b["wcombo"] < len(m.weight_combos) and m.weight_combos[b["wcombo"]] < len(m.weights):
            v = m.weights[m.weight_combos[b["wcombo"]]]; al = 1.0 if v is None else v
        cr = [1, 1, 1]
        if b["color"] < len(m.colors):
            cv, ca = m.colors[b["color"]]
            if cv: cr = [float(q) for q in cv]
            if ca is not None: al *= ca
        if tex and al > 0.02: bat.append([int(s["istart"]), int(s["icount"]), int(tex), int(fl), int(bl), float(al), cr, int(m.textures[ti]["flags"])])
    ix = verts[idx].astype("u4")
    em = []
    try:
        d = m.raw; n, o = struct.unpack_from("<II", d, 296)
        for i in range(min(n, 24)):
            q = o + i * 492
            if q + 492 > len(d): break
            em.append([round(float(v), 3) for v in struct.unpack_from("<3f", d, q + 8)] + [d[q + 40]])
    except Exception: em = []
    return {"bat": bat, "box": [float(v) for v in m.bbox], "rad": float(m.radius), "em": em}, {"pos": m.pos, "nor": m.normal, "uv": m.uv, "idx": ix}

# ---------------------------------------------------------------- textures
def tex(fid):
    d = read(fid)
    if not d: return None, {}
    if d[:4] == b"BLP2":
        typ, comp, ad, at, mip, w, h = struct.unpack_from("<IBBBBII", d, 4)
        off = struct.unpack_from("<16I", d, 20); ln = struct.unpack_from("<16I", d, 84)
        if comp == 2 and at in (0, 1, 7):
            kind = {0: "dxt1a" if ad else "dxt1", 1: "dxt3", 7: "dxt5"}[at]; mips = []; data = b""
            for i in range(16):
                if not off[i] or not ln[i]: break
                mw, mh = max(1, w >> i), max(1, h >> i); need = ((mw + 3) // 4) * ((mh + 3) // 4) * (8 if at == 0 else 16)
                if ln[i] < need: break
                mips.append([mw, mh, need]); data += d[off[i]:off[i] + need]
            if mips: return {"kind": kind, "w": w, "h": h, "mips": mips}, {"data": np.frombuffer(data, "u1")}
    from PIL import Image
    try: im = Image.open(io.BytesIO(d)).convert("RGBA")
    except Exception: return None, {}
    return {"kind": "rgba", "w": im.width, "h": im.height}, {"data": np.asarray(im, "u1").reshape(-1)}

# ---------------------------------------------------------------- packing for the page
def pack(meta, arr):
    head = {"m": meta, "a": {}}; body = []; off = 0
    for k, v in arr.items():
        b = np.ascontiguousarray(v).tobytes(); head["a"][k] = [v.dtype.str[1:], off, int(v.size)]
        pad = -len(b) % 8; body.append(b + b"\0" * pad); off += len(b) + pad
    j = json.dumps(head, separators=(",", ":")).encode(); j += b" " * (-(len(j) + 4) % 8)
    return struct.pack("<I", len(j)) + j + b"".join(body)
