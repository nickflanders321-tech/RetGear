"""Item cards' pictures: the item's own 3D model from the local game install, lit like the place cards -> .cache/items/<item id>.png
    python3 tools/items/draw.py <items.json> [part/parts] [item id ...]
items.json: tools/items/list.py. Weapons lie on the diagonal, tip up; shields face you; helms and shoulders stand at three quarters."""
import os, sys, json
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, "..", "world"), os.path.join(HERE, "..", "render")]
import world as W, model as R
R.casc = W.casc
OUT = os.path.join(HERE, "..", "harness", ".cache", "items"); N, SS = 384, 2
norm = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9)
def frame(P, kind):
    """rows: what points right, up and towards you"""
    if kind in ("weapon", "staff", "pole", "shield", "held"):
        c = P.mean(0); w, V = np.linalg.eigh(np.cov((P - c).T)); a, b, n = V[:, 2], V[:, 1], V[:, 0]
        lo, hi = P.min(0), P.max(0); mid = (lo + hi) / 2
        if kind == "shield":
            up = np.array([0, 0, 1.0]); up = up - n * (up @ n); up = norm(up) if np.linalg.norm(up) > .3 else a
            if n @ mid < 0: n = -n                       # (the hand is behind it, at the origin)
            up = -np.cross(up, n); r = np.cross(up, n); F = np.stack([r, up, n]); t = .42          # (a shield is held on its side)
            return np.array([[np.cos(t), 0, -np.sin(t)], [0, 1, 0], [np.sin(t), 0, np.cos(t)]]) @ F
        if a @ mid < 0: a = -a                           # (the grip is at the origin, so the tip is the far end)
        q = P @ a; L = q.max() - q.min()
        if kind == 'staff' and -q.min() > .3 * q.max():                      # (a staff or a spear is held at its middle: its ornate end is the wide one)
            wide = lambda e: np.linalg.norm(np.ptp((P - np.outer(q, a))[e], axis=0)) if e.any() else 0
            if wide(q < q.min() + .3 * L) > 1.15 * wide(q > q.max() - .3 * L): a = -a
        r = np.cross(a, n); F = np.stack([r, a, n]); t, s = (-.25 if kind == "held" else -.72), .38
        turn = np.array([[np.cos(s), 0, -np.sin(s)], [0, 1, 0], [np.sin(s), 0, np.cos(s)]]); tilt = np.array([[np.cos(t), -np.sin(t), 0], [np.sin(t), np.cos(t), 0], [0, 0, 1]])
        return tilt @ turn @ F
    yaw, pit = (.6, .12) if kind == "helm" else (.5, .1) if kind == "creature" else (.85, .22); side = 1 if kind == "helm" or P[:, 1].mean() >= 0 else -1
    f = np.array([np.cos(yaw) * np.cos(pit), side * np.sin(yaw) * np.cos(pit), np.sin(pit)]); r = norm(np.cross([0, 0, 1.0], f)); return np.stack([r, np.cross(f, r), f])
PANE = {'Kalimdor\'s Revenge'}; ALL = {'Shard of the Defiler'}     # (a see-through sheen round the blade; a body that is all see-through)
def draw(fid, tex, kind, name='', show=None):
    m = R.load_model(fid); P, Nn = m.pos.astype(float), m.normal.astype(float)
    try:
        p2, n2, _ = R.pose(m)
        if np.isfinite(p2).all() and np.ptp(p2, 0).max() < 4 * np.ptp(P, 0).max(): P, Nn = p2.astype(float), n2.astype(float)
    except Exception: pass
    vmap, idx, subs, batches = m.skin; solid = []
    for b in sorted(batches, key=lambda b: (b["layer"], b["prio"])):
        s = subs[b["sub"]]
        if show is not None and s["id"] not in show: continue
        tri = vmap[idx[s["istart"]:s["istart"] + s["icount"]]].reshape(-1, 3); fl, bl = m.materials[b["mat"]] if b["mat"] < len(m.materials) else (0, 0)
        ti = m.texture_combos[b["tcombo"]] if b["tcombo"] < len(m.texture_combos) else 0; ti = max(0, min(ti, len(m.textures) - 1)); t = m.textures[ti]
        f = tex(m, ti) if callable(tex) else (m.txid[ti] if ti < len(m.txid) else 0) if t["type"] == 0 else tex; T = R.load_tex(f) if f else None
        if T is None: continue
        a = 1.0
        if b["wcombo"] < len(m.weight_combos) and m.weight_combos[b["wcombo"]] < len(m.weights):
            v = m.weights[m.weight_combos[b["wcombo"]]]; v = v[0] if isinstance(v, (tuple, list)) else v
            if v is not None: a = max(0, min(1, v))
        col = np.ones(3)
        if b["color"] < len(m.colors):
            c, ca = m.colors[b["color"]]
            if c: col = np.array(c[:3], float)
            if ca is not None: a *= max(0, min(1, ca[0] if isinstance(ca, (tuple, list)) else ca))
        if a > .02 and len(tri): solid.append((bl, fl, tri, T, a, col, b["layer"]))
    if not solid: raise ValueError("nothing to draw")
    if name in PANE: solid = [s for s in solid if s[0] < 2] or solid
    body = [s for s in solid if s[0] <= 2 and name not in ALL] or solid; used = np.unique(np.concatenate([s[2].ravel() for s in body])); F = frame(P[used], kind); Q, NN = P @ F.T, norm(Nn @ F.T)
    lo, hi = Q[used].min(0), Q[used].max(0); S = N * SS; k = .9 * S / max(hi[0] - lo[0], hi[1] - lo[1]); mid = (lo + hi) / 2; thin = False
    if kind in ("staff", "pole"):                       # (a staff would be a hair across the card: closer in on its head, its foot fading out)
        d = Q[used][:, :2] - mid[:2]; u = np.array([np.sin(.72), np.cos(.72)]); al_, ac = d @ u, d @ np.array([u[1], -u[0]])
        if np.ptp(ac) < .24 * np.ptp(al_): thin = True; z = 1.55; mid = mid.copy(); mid[:2] = hi[:2] - (hi[:2] - lo[:2]) / z / 2 * [1, 1]; k *= z
    X = (Q[:, 0] - mid[0]) * k + S / 2; Y = S / 2 - (Q[:, 1] - mid[1]) * k; Z = Q[:, 2]; zb = np.full((S, S), -1e9); rgb = np.zeros((S, S, 3)); al = np.zeros((S, S))
    key, fill = norm(np.array([-.5, .75, .65])), norm(np.array([.8, -.1, .5])); half = norm(key + np.array([0, 0, 1.0]))
    for bl, fl, tri, T, a, col, layer in sorted(solid, key=lambda s: (s[0] > 1, s[6])):
        th, tw = T.shape[:2]; add = bl >= 3
        for t in tri:
            x, y = X[t], Y[t]; d = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
            if abs(d) < 1e-6: continue
            x0, x1, y0, y1 = int(max(0, x.min())), int(min(S - 1, x.max())) + 1, int(max(0, y.min())), int(min(S - 1, y.max())) + 1
            if x1 <= x0 or y1 <= y0: continue
            gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); w1 = ((gx - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (gy - y[0])) / d; w2 = ((x[1] - x[0]) * (gy - y[0]) - (gx - x[0]) * (y[1] - y[0])) / d; w0 = 1 - w1 - w2
            z = w0 * Z[t[0]] + w1 * Z[t[1]] + w2 * Z[t[2]]; ok = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4) & (z >= zb[y0:y1, x0:x1] - (1e-4 if layer == 0 else 2e-3))
            if not ok.any(): continue
            w = np.stack([w0[ok], w1[ok], w2[ok]], 1); uv = w @ m.uv[t]; u, v = (uv[:, 0] % 1) * tw - .5, (uv[:, 1] % 1) * th - .5; iu, iv = np.floor(u).astype(int), np.floor(v).astype(int); fu, fv = (u - iu)[:, None], (v - iv)[:, None]
            c = (T[iv % th, iu % tw] * (1 - fu) + T[iv % th, (iu + 1) % tw] * fu) * (1 - fv) + (T[(iv + 1) % th, iu % tw] * (1 - fu) + T[(iv + 1) % th, (iu + 1) % tw] * fu) * fv
            n = norm(w @ NN[t]); n[n[:, 2] < 0] *= -1; base = c[:, :3] * col; ta = c[:, 3] * a
            if not (fl & 1) and not add:
                L = .34 + .95 * np.clip(n @ key, 0, None)[:, None] * [1.08, 1.0, .88] + .3 * np.clip(n @ fill, 0, None)[:, None] * [.6, .8, 1.15]
                rim = np.clip(1 - n[:, 2], 0, 1)[:, None] ** 3 * [.35, .42, .55]; sp = np.clip(n @ half, 0, None)[:, None] ** 28 * (.15 + .75 * base.mean(1, keepdims=True)); base = base * L + rim * (.25 + base) + sp * [1, .96, .85]
            yy, xx = np.nonzero(ok); yy += y0; xx += x0
            if add: rgb[yy, xx] += base * ta[:, None]; al[yy, xx] = np.maximum(al[yy, xx], np.clip(base.max(1) * ta, 0, 1) * .85); continue
            if bl == 0: ta = np.ones_like(ta)
            elif bl == 1: g = ta > .5; yy, xx, base, ta, z2 = yy[g], xx[g], base[g], np.ones(g.sum()), z[ok][g]; rgb[yy, xx] = base; al[yy, xx] = 1; zb[yy, xx] = z2; continue
            rgb[yy, xx] = base * ta[:, None] + rgb[yy, xx] * (1 - ta[:, None]); al[yy, xx] = ta + al[yy, xx] * (1 - ta)
            if bl == 0: zb[yy, xx] = z[ok]
    rgb = np.clip(rgb, 0, None); rgb = rgb / (1 + np.maximum(rgb - .75, 0) * .6); rgb = np.clip(rgb, 0, 1) ** .9
    if thin:
        gy, gx = np.mgrid[0:S, 0:S] / S; al = al * np.clip(((gx + 1 - gy) / 2 - .1) / .22, 0, 1)
    im = np.dstack([rgb * al[..., None], al]).reshape(N, SS, N, SS, 4).mean((1, 3)); A = im[..., 3:]; im[..., :3] = np.where(A > 1e-3, im[..., :3] / np.maximum(A, 1e-3), 0)
    return Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA")
# creatures this game client won't draw (RG.ARCADE_BAD_MODEL, Arcade.lua), or left blank on players' cards (Onyxia): their pictures stand in for the model
CREATURES = {"Onyxia": 8570, "Ragnaros": 11121, "Hakkar": 15295, "Sorrow Wing": 11012}      # (its two treants have no bark texture in the files)
def creatures():
    for n, d in CREATURES.items():
        disp = R.data()["display"][d]; m = R.load_model(disp["file"]); draw(disp["file"], lambda mm, ti: R.texture_for(mm, ti, disp), "creature", n, R.visible_subs(m.skin[2], {})).save(os.path.join(OUT, "npc-%s.png" % n)); print(n)
if __name__ == "__main__" and sys.argv[1] == "creatures": creatures()
elif __name__ == "__main__":
    items = json.load(open(sys.argv[1])); part, parts = map(int, (sys.argv[2] if len(sys.argv) > 2 else "0/1").split("/")); want = set(map(int, sys.argv[3:])); os.makedirs(OUT, exist_ok=True)
    looks = sorted({(o["model"], o["tex"], o["kind"]): (o["item"], n) for n, o in items.items() if not want or o["item"] in want}.items()); bad = []
    for (f, t, kind), (item, name) in looks[part::parts]:
        try: draw(f, t, kind, name).save(os.path.join(OUT, "%d-%d.png" % (f, t)))
        except Exception as e: bad.append((item, f, t, repr(e)[:90]))
    print("part", part, "drew", len(looks[part::parts]) - len(bad), "failed", bad)
