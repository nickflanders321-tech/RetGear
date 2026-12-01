# Read a dungeon's building models (WMO): floor triangles per room (WMO group), placed in the world. The files come
# from whatever reader is passed in (an object with read(file data id) -> bytes)
import struct, math, collections
import numpy as np

def chunks(data, start=0):
    p = start
    while p + 8 <= len(data):
        tag = data[p:p + 4][::-1].decode("latin1")
        n = struct.unpack_from("<I", data, p + 4)[0]
        yield tag, data[p + 8:p + 8 + n]
        p += 8 + n

def load_wmo(c, fid):
    """[ (group unique id, triangles (n,3,3) in the model's own space) ]"""
    root = c.read(fid)
    gfid = []
    n_groups = 0
    for tag, body in chunks(root):
        if tag == "MOHD":
            n_groups = struct.unpack_from("<I", body, 4)[0]
        if tag == "GFID":
            gfid = list(struct.unpack("<%dI" % (len(body) // 4), body))
    out = []
    for g in gfid[:n_groups]:
        data = c.read(g)
        if not data:
            continue
        for tag, body in chunks(data):
            if tag != "MOGP":
                continue
            uid = struct.unpack_from("<I", body, 56)[0]
            verts = idx = None
            for t2, b2 in chunks(body, 68):
                if t2 == "MOVT":
                    verts = np.frombuffer(b2, np.float32).reshape(-1, 3)
                elif t2 == "MOVI":
                    idx = np.frombuffer(b2, np.uint16)
                elif t2 == "MOVX":
                    idx = np.frombuffer(b2, np.uint32)
            if verts is None or idx is None or not len(idx):
                continue
            tri = verts[idx.reshape(-1, 3)].astype(np.float64)
            normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            length = np.linalg.norm(normal, axis=1)
            flat = (length > 1e-9) & (np.abs(normal[:, 2]) > 0.6 * np.maximum(length, 1e-9))   # floors (and ceilings)
            out.append((uid, tri[flat]))
    return out

def placements(c, wdt_fid):
    """[ (file id, unique id, position, rotation) ]: the world's one building, or those standing on its terrain"""
    wdt = c.read(wdt_fid)
    found, obj = [], []
    for tag, body in chunks(wdt):
        if tag == "MODF" and body:
            for k in range(len(body) // 64):
                nid, uid = struct.unpack_from("<II", body, k * 64)
                found.append((nid, uid, struct.unpack_from("<3f", body, k * 64 + 8), struct.unpack_from("<3f", body, k * 64 + 20), True))
        if tag == "MAID":
            for k in range(len(body) // 32):
                ids = struct.unpack_from("<8I", body, k * 32)
                if ids[1]:
                    obj.append(ids[1])
    for o in obj:
        data = c.read(o)
        if not data:
            continue
        for tag, body in chunks(data):
            if tag == "MODF":
                for k in range(len(body) // 64):
                    nid, uid = struct.unpack_from("<II", body, k * 64)
                    found.append((nid, uid, struct.unpack_from("<3f", body, k * 64 + 8), struct.unpack_from("<3f", body, k * 64 + 20), False))
    seen, out = set(), []
    for f in found:
        if f[1] not in seen or f[4]:
            seen.add(f[1]); out.append(f)
    return out

MID = 17066.66666

def world(tri, pos, yaw, mirror, glob):
    """the model's triangles in server coordinates: turned by yaw (degrees), and moved to where it stands"""
    t = math.radians(yaw)
    x, y, z = tri[..., 0], tri[..., 1] * mirror, tri[..., 2]
    wx = x * math.cos(t) - y * math.sin(t)
    wy = x * math.sin(t) + y * math.cos(t)
    if glob:
        ox, oy, oz = 0.0, 0.0, 0.0
        if any(abs(v) > 1 for v in pos):
            ox, oy, oz = MID - pos[2], MID - pos[0], pos[1]
    else:
        ox, oy, oz = MID - pos[2], MID - pos[0], pos[1]
    return np.stack([wx + ox, wy + oy, z + oz], axis=-1)

def below(tris, p, up=2.5, down=12.0):
    """how far under p the nearest floor triangle is (None: none)"""
    if not len(tris):
        return None
    a, b, c = tris[:, 0], tris[:, 1], tris[:, 2]
    px, py, pz = p
    lo = np.minimum(np.minimum(a, b), c); hi = np.maximum(np.maximum(a, b), c)
    near = (lo[:, 0] <= px) & (hi[:, 0] >= px) & (lo[:, 1] <= py) & (hi[:, 1] >= py) & (lo[:, 2] <= pz + up) & (hi[:, 2] >= pz - down)
    if not near.any():
        return None
    a, b, c = a[near], b[near], c[near]
    d = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1])
    ok = np.abs(d) > 1e-9
    a, b, c, d = a[ok], b[ok], c[ok], d[ok]
    l1 = ((b[:, 1] - c[:, 1]) * (px - c[:, 0]) + (c[:, 0] - b[:, 0]) * (py - c[:, 1])) / d
    l2 = ((c[:, 1] - a[:, 1]) * (px - c[:, 0]) + (a[:, 0] - c[:, 0]) * (py - c[:, 1])) / d
    l3 = 1 - l1 - l2
    inside = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
    if not inside.any():
        return None
    z = l1 * a[:, 2] + l2 * b[:, 2] + l3 * c[:, 2]
    z = z[inside]
    z = z[(z <= pz + up) & (z >= pz - down)]
    return None if not len(z) else float(pz - z.max())
