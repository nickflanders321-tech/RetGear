#!/usr/bin/env python3
"""The dungeon pages' maps (DungeonMap.lua) -> Media/Maps/*.tga and DungeonMapData.lua.

  python3 tools/dungeons/maps.py <classic.sql> <addon dir> [--preview <dir>]

The game has no dungeon map pictures for these, so each is drawn from where cMaNGOS classic-db's creatures and
objects stand and walk: a patch of floor round each, patches close together joined into passages, stray bits left
off. North is up, as on the minimap. Pins: the entrance, each boss's spawn, and the places a dungeon quest sends you
(only where it's one spot, not creatures met all over). A new WoW Forever dungeon has no creature data, so no map.
Every map is looked at by a person before it ships: one that doesn't read as a place goes in LEFT_OUT.
Run after gen.py (it reads DungeonData.lua). --preview also writes each as a PNG with its pins marked.
"""
import collections, os, re, sys
import numpy as np
from PIL import Image, ImageDraw

args = sys.argv[1:]
PREVIEW = None
if "--preview" in args:
    i = args.index("--preview")
    PREVIEW = args[i + 1]
    del args[i:i + 2]
SQL, ADDON = args[0], os.path.abspath(args[1])
sql = open(SQL, encoding="utf-8", errors="replace").read()

# dungeons whose creature positions don't draw a readable map (looked at one by one), and why
LEFT_OUT = {}
# dungeons whose floors lie over each other (seen from above all at once, one shapeless area): a drawing for each band
# of heights, top first. (name, from height, up to height); a single band only cuts its wing out of a shared map.
LOW, HIGH = -1e9, 1e9
FLOORS = {
    "Blackrock Depths": [("Upper", -63, HIGH), ("Lower", LOW, -63)],
    "Lower Blackrock Spire": [("Top", 55, 93), ("Middle", 15, 55), ("Bottom", LOW, 15)],
    "Upper Blackrock Spire": [("", 93, HIGH)],
    "Scholomance": [("Top", 100, HIGH), ("Second", 89, 100), ("Third", 79, 89), ("Bottom", LOW, 79)],
    "The Temple of Atal'Hakkar": [("Upper", -78, HIGH), ("Middle", -120, -78), ("Lower", LOW, -120)],
}
# a boss who isn't standing there himself: he shows up where this one is
ARRIVES_WITH = {"Sneed": "Sneed's Shredder"}
# yards of floor round each creature, where the usual amount runs a dungeon's rooms together
NARROW = { "Shadowfang Keep": 3.5, "The Stockade": 5.0 }

W, H = 512, 328          # the drawn picture, in the top of a 512x512 texture (the client wants powers of two)
SS = 2                   # drawn at twice that, then shrunk: smooth edges
PAD = 30
REACH = 8.0              # yards of floor round each creature
JOIN = 36.0              # creatures this close (in yards) stand in the same passage
LINK = 130.0             # areas this close are joined by a narrow passage (a stretch with no one standing in it)
FLOOR = (168, 138, 90)
GROUND = (30, 23, 14)
EDGE = (92, 70, 40)


def rows(table):
    """the rows of a table in the SQL dump, as dictionaries of strings"""
    m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % table, sql, re.S)
    cols = re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
    value = re.compile(r"'(?:[^'\\]|\\.|'')*'|[^,()]+")
    for ins in re.finditer(r"INSERT INTO `%s` VALUES " % table, sql):
        i = ins.end()
        while i < len(sql) and sql[i] == "(":
            j, depth, inq = i + 1, 1, False
            while depth:
                c = sql[j]
                if inq:
                    if c == "\\":
                        j += 1
                    elif c == "'":
                        if sql[j + 1] == "'":
                            j += 1
                        else:
                            inq = False
                elif c == "'":
                    inq = True
                elif c == "(":
                    depth += 1
                elif c == ")":
                    depth -= 1
                j += 1
            vals = [v.strip() for v in value.findall(sql[i + 1:j - 1])]
            if len(vals) == len(cols):
                yield {k: (v[1:-1].replace("\\'", "'").replace("''", "'") if v.startswith("'") else v) for k, v in zip(cols, vals)}
            i = j
            while i < len(sql) and sql[i] in ",\n\r ":
                i += 1


def unlua(s):
    return s.replace('\\"', '"').replace("\\\\", "\\")


# --------------------------------------------------------------------------- the dungeons and their bosses (gen.py's)
data = open(os.path.join(ADDON, "DungeonData.lua"), encoding="utf-8").read()
dungeons = {}                                   # name -> { m, bosses = [ (name, creature id) ] }
cur = None
for line in re.split(r"(?m)^RG\.DUNGEON_ITEMS = ", data)[0].split("\n"):
    m = re.match(r'  \["((?:[^"\\]|\\.)*)"\] = \{ m = (\d+)', line)
    if m:
        cur = dungeons[unlua(m.group(1))] = {"m": int(m.group(2)), "bosses": []}
        continue
    m = re.match(r'    \{ "((?:[^"\\]|\\.)*)", \d+, \d+, \d+, (\d+),', line)
    if m and cur is not None:
        cur["bosses"].append((unlua(m.group(1)), int(m.group(2))))
maps = {d["m"] for d in dungeons.values()}

# --------------------------------------------------------------------------- where things stand
names = {}                                       # creature entry -> name
quest_loot_id = {}
for r in rows("creature_template"):
    e = int(r["Entry"])
    names[e] = r["Name"]
    quest_loot_id[e] = int(r["LootId"])
spawn_entry = collections.defaultdict(list)      # guid -> the creatures that may stand there
for r in rows("creature_spawn_entry"):
    spawn_entry[int(r["guid"])].append(int(r["entry"]))
group_entry = collections.defaultdict(list)
for r in rows("spawn_group_entry"):
    group_entry[int(r["Id"])].append(int(r["Entry"]))
for r in rows("spawn_group_spawn"):
    g = int(r["Guid"])
    if not spawn_entry.get(g):
        spawn_entry[g] = group_entry.get(int(r["Id"]), [])
creatures = collections.defaultdict(list)        # map -> [ (entries, x, y, z) ]
guid_map = {}
for r in rows("creature"):
    m = int(r["map"])
    if m in maps:
        g, e = int(r["guid"]), int(r["id"])
        guid_map[g] = (m, e)
        creatures[m].append(([e] if e else spawn_entry.get(g, []), float(r["position_x"]), float(r["position_y"]), float(r["position_z"])))
ways = collections.defaultdict(list)             # map -> [ (x, y, z) ] : points creatures walk through
for r in rows("creature_movement"):
    g = int(r["Id"])
    if g in guid_map:
        ways[guid_map[g][0]].append((float(r["PositionX"]), float(r["PositionY"]), float(r["PositionZ"])))
entry_maps = collections.defaultdict(set)
for m, list_ in creatures.items():
    for es, *_ in list_:
        for e in es:
            entry_maps[e].add(m)
for r in rows("creature_movement_template"):
    e = int(r["Entry"])
    for m in entry_maps.get(e, ()):
        ways[m].append((float(r["PositionX"]), float(r["PositionY"]), float(r["PositionZ"])))
objects = collections.defaultdict(list)          # map -> [ (entry, x, y, z) ]
for r in rows("gameobject"):
    m = int(r["map"])
    if m in maps:
        objects[m].append((int(r["id"]), float(r["position_x"]), float(r["position_y"]), float(r["position_z"])))
object_name, object_loot = {}, {}
for r in rows("gameobject_template"):
    e = int(r["entry"])
    object_name[e] = r["name"]
    if int(r["type"]) == 3:                      # a chest (what you loot or gather): data1 is its loot list
        object_loot[e] = int(r["data1"])
doors = collections.defaultdict(list)            # map -> [ (trigger name, x, y, z) ] : where you arrive
for r in rows("areatrigger_teleport"):
    m = int(r["target_map"])
    if m in maps:
        doors[m].append((r["name"], float(r["target_position_x"]), float(r["target_position_y"]), float(r["target_position_z"])))

# which arrival point is each dungeon's front door
DOOR = {
    "Scarlet Monastery Graveyard": "Graveyard", "Scarlet Monastery Armory": "Armory",
    "Scarlet Monastery Library": "Library", "Scarlet Monastery Cathedral": "Cathedral",
    "Dire Maul East": "East - Entering$", "Dire Maul West": "West - Entering$", "Dire Maul North": "North - Entering",
    "Stratholme Living": "Front", "Stratholme Undead": "Back Door", "Maraudon": "Orange",
}


def front_door(name, m):
    want = DOOR.get(name)
    for trig in doors.get(m, []):
        if (re.search(want, trig[0]) if want else not trig[0].endswith("Exit")):
            return trig[1:]
    return None


# --------------------------------------------------------------------------- what the dungeon quests want inside
quests = {}
for r in rows("quest_template"):
    quests[int(r["entry"])] = r
loot_of_item = collections.defaultdict(set)      # item -> loot list ids of creatures that drop it
for r in rows("creature_loot_template"):
    loot_of_item[int(r["item"])].add(int(r["entry"]))
object_of_item = collections.defaultdict(set)
for r in rows("gameobject_loot_template"):
    object_of_item[int(r["item"])].add(int(r["entry"]))
loot_creatures = collections.defaultdict(set)
for e, l in quest_loot_id.items():
    if l:
        loot_creatures[l].add(e)


def spots(points, spread=30.0):
    """the centre of the points if they're all one place, else None"""
    if not points:
        return None
    a = np.array([(p[0], p[1]) for p in points])
    c = a.mean(axis=0)
    if np.hypot(*(a - c).T).max() > spread:
        return None
    return float(c[0]), float(c[1]), float(np.median([p[2] for p in points]))


def quest_places(m):
    """[ (quest id, what's there, x, y, height) ] for every quest with one clear spot in this map"""
    here_c = collections.defaultdict(list)
    for es, x, y, z in creatures[m]:
        for e in es:
            here_c[e].append((x, y, z))
    here_o = collections.defaultdict(list)
    for e, x, y, z in objects[m]:
        here_o[e].append((x, y, z))
    out = []
    for q, r in sorted(quests.items()):
        found = {}
        for k in range(1, 5):
            t = int(r.get("ReqCreatureOrGOId%d" % k) or 0)
            if t > 0 and t in here_c:
                s = spots(here_c[t])
                if s:
                    found[names[t]] = s
            elif t < 0 and -t in here_o:
                s = spots(here_o[-t])
                if s:
                    found[object_name[-t]] = s
        for k in range(1, 7):
            item = int(r.get("ReqItemId%d" % k) or 0)
            if not item:
                continue
            droppers = {e for l in loot_of_item.get(item, ()) for e in loot_creatures.get(l, ())}
            wanted = object_of_item.get(item, set())
            objs = {e for e in here_o if object_loot.get(e) in wanted}
            # (an item that also drops out in the world, or from many kinds of creature, has no one place)
            pts, who = [], []
            for e in sorted(droppers):
                if e in here_c:
                    pts += here_c[e]
                    who.append(names[e])
            for e in sorted(objs):
                if e in here_o:
                    pts += here_o[e]
                    who.append(object_name[e])
            if who and len(droppers) + len(objs) <= 3:
                s = spots(pts)
                if s:
                    found[who[0]] = s
        for what, (x, y, z) in found.items():
            out.append((q, what, x, y, z))
    return out


# --------------------------------------------------------------------------- drawing
def blur(a, sigma):
    r = int(4 * sigma + 0.5)
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    for axis in (0, 1):
        pad = [(r, r) if ax == axis else (0, 0) for ax in (0, 1)]
        p = np.pad(a, pad, mode="symmetric")
        out = np.zeros_like(a)
        n = a.shape[axis]
        for i, w in enumerate(k):
            out += w * (p[i:i + n, :] if axis == 0 else p[:, i:i + n])
        a = out
    return a


def parts(walk):
    """labels of the joined areas of a mask, and their sizes"""
    lab = np.zeros(walk.shape, np.int32)
    sizes = [0]
    h, w = walk.shape
    grid = walk.tolist()
    seen = lab.tolist()
    for y0, x0 in zip(*np.nonzero(walk)):
        y0, x0 = int(y0), int(x0)
        if seen[y0][x0]:
            continue
        n = len(sizes)
        stack, count = [(y0, x0)], 0
        seen[y0][x0] = n
        while stack:
            y, x = stack.pop()
            count += 1
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < h and 0 <= xx < w and grid[yy][xx] and not seen[yy][xx]:
                    seen[yy][xx] = n
                    stack.append((yy, xx))
        sizes.append(count)
    return np.array(seen, np.int32), sizes


def neighbours(pts):
    """pts sorted by x; the pairs close enough to share a passage; and which area each point is then in"""
    pts = pts[np.argsort(pts[:, 0])]
    root = list(range(len(pts)))

    def find(i):
        while root[i] != i:
            root[i] = root[root[i]]
            i = root[i]
        return i
    near_pairs = []
    for i, a in enumerate(pts):
        lo = np.searchsorted(pts[:, 0], a[0] - JOIN)
        hi = np.searchsorted(pts[:, 0], a[0] + JOIN, side="right")
        dist = np.hypot(*(pts[lo:hi] - a).T)
        for j in [j for j in np.argsort(dist) if 0 < dist[j] < JOIN][:4]:
            near_pairs.append((a, pts[lo + j]))
            root[find(i)] = find(lo + j)
    return pts, near_pairs, root, find


def without_strays(pts, anchors):
    """leaves out one or two creatures standing off on their own, unless a boss or the door is there"""
    pts, _, _, find = neighbours(pts)
    size = collections.Counter(find(i) for i in range(len(pts)))
    held = set()
    for i, a in enumerate(pts):
        if len(anchors) and np.hypot(*(anchors - a).T).min() < JOIN:
            held.add(find(i))
    return pts[[size[find(i)] > 2 or find(i) in held for i in range(len(pts))]]


def passages(pts):
    """pairs of points to join: each with its near neighbours, then areas still apart by their narrowest gap"""
    pts, near_pairs, root, find = neighbours(pts)
    gaps = []
    for i, a in enumerate(pts):
        lo = np.searchsorted(pts[:, 0], a[0] - LINK)
        hi = np.searchsorted(pts[:, 0], a[0] + LINK, side="right")
        dist = np.hypot(*(pts[lo:hi] - a).T)
        gaps += [(float(dist[j]), i, int(lo + j)) for j in range(len(dist)) if dist[j] < LINK and find(int(lo + j)) != find(i)]
    links = []
    for _, i, j in sorted(gaps):
        if find(i) != find(j):
            root[find(i)] = find(j)
            links.append((pts[i], pts[j]))
    return near_pairs, links


def draw(name, d, band=None):
    m = d["m"]
    reach = NARROW.get(name, REACH)
    zlo, zhi = band or (LOW, HIGH)

    def level(z):
        return zlo <= z < zhi
    pts = [(x, y, z) for es, x, y, z in creatures[m]]
    walked = [p for p in ways[m] if level(p[2])]
    chest = [(x, y, z) for e, x, y, z in objects[m] if level(z)]
    door = front_door(name, m)
    if len(pts) < 40:
        return None
    pts = [p for p in pts if level(p[2])]
    if len(pts) < 8:
        return None
    if door and not level(door[2]):
        door = None
    bosses = {}                                  # boss index (1..) -> (x, y)
    for i, (bn, cid) in enumerate(d["bosses"]):
        where = [(x, y, z) for es, x, y, z in creatures[m] if any(e == cid or names.get(e) == bn for e in es)]
        if where and level(where[0][2]):
            bosses[i + 1] = (where[0][0], where[0][1])
    for i, (bn, _) in enumerate(d["bosses"]):
        if bn in ARRIVES_WITH:
            other = [k for k, b in enumerate(d["bosses"]) if b[0] == ARRIVES_WITH[bn]]
            if other and other[0] + 1 in bosses:
                bosses[i + 1] = bosses[other[0] + 1]
    allp = pts + walked + chest + ([door] if door else [])
    # a dungeon with wings in one map: the areas holding this wing's bosses and door are its own
    world = np.array([(p[0], p[1]) for p in allp])
    anchors = list(bosses.values()) + ([(door[0], door[1])] if door else [])
    wing = band is None and sum(1 for o in dungeons.values() if o["m"] == m) > 1
    world = without_strays(world, np.array(anchors) if anchors else np.empty((0, 2)))

    def render(keep_points):
        sx, sy = -keep_points[:, 1], -keep_points[:, 0]          # north up
        w, h = W * SS, H * SS
        pad = PAD * SS
        scale = min((w - 2 * pad) / max(1.0, sx.max() - sx.min()), (h - 2 * pad) / max(1.0, sy.max() - sy.min()))
        ox = (w - scale * (sx.max() + sx.min())) / 2
        oy = (h - scale * (sy.max() + sy.min())) / 2

        def at(x, y):
            return (-y * scale + ox, -x * scale + oy)
        mask = Image.new("L", (w, h), 0)
        dr = ImageDraw.Draw(mask)
        r = max(3.5 * SS, reach * scale)
        for x, y in world:
            u, v = at(x, y)
            dr.ellipse([u - r, v - r, u + r, v + r], fill=255)
        near_pairs, links = passages(world)
        for a, b in near_pairs:                                 # points close enough to be the same passage
            dr.line([at(*a), at(*b)], fill=255, width=max(2, int(r * 1.5)))
        for a, b in links:                                      # areas apart: a narrow way between them
            dr.line([at(*a), at(*b)], fill=255, width=max(7 * SS, int(r * 0.7)))
        soft = blur(np.asarray(mask, np.float32) / 255.0, 3.0 * SS)
        walk = soft > 0.40
        lab, sizes = parts(walk)
        keep = set()
        for x, y in anchors:
            u, v = at(x, y)
            ui, vi = int(round(u)), int(round(v))
            if 0 <= vi < h and 0 <= ui < w and lab[vi, ui]:
                keep.add(int(lab[vi, ui]))
        biggest = max(sizes[1:] or [0])
        for n in range(1, len(sizes)):
            if not wing and (sizes[n] >= max(1200 * SS * SS, biggest * 0.12)):
                keep.add(n)
        return walk & np.isin(lab, list(keep)), lab, keep, at, scale

    walk, lab, keep, at, scale = render(world)
    if wing:
        # draw again, fitted to the areas kept
        inside = []
        for k, (x, y) in enumerate(world):
            u, v = at(x, y)
            ui, vi = int(round(u)), int(round(v))
            if 0 <= vi < H * SS and 0 <= ui < W * SS and int(lab[vi, ui]) in keep:
                inside.append((x, y))
        if len(inside) < 20:
            return None
        world = np.array(inside)
        walk, lab, keep, at, scale = render(world)
    else:
        inside = []
        for x, y in world:
            u, v = at(x, y)
            ui, vi = int(round(u)), int(round(v))
            if 0 <= vi < H * SS and 0 <= ui < W * SS and walk[vi, ui]:
                inside.append((x, y))
        if len(inside) >= 20 and len(inside) < len(world):
            world = np.array(inside)
            walk, lab, keep, at, scale = render(world)

    floor = blur(walk.astype(np.float32), 0.9)
    edge = np.clip((blur(walk.astype(np.float32), 2.6 * SS) > 0.07).astype(np.float32) - walk, 0, 1)
    edge = blur(edge, 0.9)
    h, w = walk.shape
    yy, xx = np.mgrid[0:h, 0:w]
    vig = 1 - 0.45 * np.clip(((xx / w - 0.5) ** 2 + (yy / h - 0.5) ** 2) * 2, 0, 1)
    img = np.empty((h, w, 3), np.float32)
    img[...] = GROUND
    img *= vig[..., None]
    for layer, color in ((edge, EDGE), (floor, FLOOR)):
        c = np.array(color, np.float32)[None, None, :] * (vig[..., None] * 0.35 + 0.65)
        img = img * (1 - layer[..., None]) + c * layer[..., None]
    # (flat steps of colour: the file packs far smaller, and it looks the same)
    img = np.clip(np.round(img / 3.0) * 3, 0, 255).astype(np.uint8)
    pic = Image.fromarray(img).resize((W, H), Image.BOX)
    pic = Image.fromarray((np.round(np.asarray(pic, np.float32) / 3.0) * 3).clip(0, 255).astype(np.uint8))

    def frac(x, y):
        u, v = at(x, y)
        u, v = u / (W * SS), v / (H * SS)
        if 0.0 <= u <= 1.0 and 0.0 <= v <= 1.0:
            return round(u, 3), round(v, 3)
        return None

    def on_floor(x, y):
        u, v = at(x, y)
        ui, vi = int(round(u)), int(round(v))
        if not (0 <= vi < h and 0 <= ui < w):
            return False
        return bool(walk[max(0, vi - 10):vi + 11, max(0, ui - 10):ui + 11].any())
    pins = {i: frac(*p) for i, p in bosses.items() if on_floor(*p)}
    out = {"pic": pic, "pins": {i: p for i, p in pins.items() if p}, "bosses": len(d["bosses"]),
           "door": frac(door[0], door[1]) if door and on_floor(door[0], door[1]) else None, "quests": []}
    for q, what, x, y, z in quest_places(m):
        if level(z) and on_floor(x, y) and frac(x, y):
            out["quests"].append((q, what) + frac(x, y))
    return out


def slug(name):
    return re.sub(r"[^A-Za-z0-9]", "", name)


def s(x):
    return '"' + x.replace("\\", "\\\\").replace('"', '\\"') + '"'


media = os.path.join(ADDON, "Media", "Maps")
os.makedirs(media, exist_ok=True)
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
L = ["-- GENERATED by tools/dungeons/maps.py: do not edit by hand.",
     "-- The dungeon maps (Media/Maps; DungeonMap.lua draws them). Places are parts of the picture's width and height:",
     "--   RG.DUNGEON_MAPS[name] = { file, door = { x, y }, pins = { [boss name] = { x, y } },",
     "--     quests = { { quest id, what's there, x, y }, ... } }",
     "-- One whose floors lie over each other: { floors = { { name, file, door, pins, quests }, ... } }, the top one first.",
     "local _, RG = ...",
     "RG.DUNGEON_MAPS = {"]
written = set()
report = []
for name in sorted(dungeons):
    if name in LEFT_OUT:
        report.append("  %-30s left out: %s" % (name, LEFT_OUT[name]))
        continue
    drawn = []                                   # (floor name, picture file, what draw() found)
    for floor_name, zlo, zhi in FLOORS.get(name) or [(None, None, None)]:
        got = draw(name, dungeons[name], None if floor_name is None else (zlo, zhi))
        if got:
            drawn.append((floor_name, slug(name) + slug(floor_name or "") + ".tga", got))
    if not drawn:
        report.append("  %-30s no creature data" % name)
        continue
    for floor_name, fn, got in drawn:
        sheet = Image.new("RGB", (W, 512), GROUND)
        sheet.paste(got["pic"], (0, 0))
        sheet.save(os.path.join(media, fn))
        written.add(fn)
        label = name + (" " + floor_name if floor_name else "")
        if PREVIEW:
            p = got["pic"].copy()
            dr = ImageDraw.Draw(p)
            for i, (x, y) in got["pins"].items():
                u, v = x * W, y * H
                dr.ellipse([u - 9, v - 9, u + 9, v + 9], fill=(20, 24, 40), outline=(255, 220, 120))
                dr.text((u - 3 if i < 10 else u - 6, v - 5), str(i), fill=(255, 240, 200))
            if got["door"]:
                u, v = got["door"][0] * W, got["door"][1] * H
                dr.rectangle([u - 6, v - 6, u + 6, v + 6], fill=(90, 200, 110))
            for q in got["quests"]:
                u, v = q[2] * W, q[3] * H
                dr.polygon([(u, v - 6), (u + 6, v), (u, v + 6), (u - 6, v)], fill=(110, 170, 255))
            dr.text((6, 4), label, fill=(255, 240, 200))
            p.save(os.path.join(PREVIEW, fn[:-4] + ".png"))
        report.append("  %-36s pins %2d of %2d bosses  door %s  quest places %d" %
                      (label, len(got["pins"]), got["bosses"], "yes" if got["door"] else "no ", len(got["quests"])))

    boss_names = [b[0] for b in dungeons[name]["bosses"]]

    def entry(got):
        out = []
        if got["door"]:
            out.append("door = { %s, %s }," % got["door"])
        out.append("pins = { %s }," % ", ".join("[%s] = { %s, %s }" % ((s(boss_names[i - 1]),) + p) for i, p in sorted(got["pins"].items())))
        out.append("quests = { %s } }," % ", ".join("{ %d, %s, %s, %s }" % (q, s(w), x, y) for q, w, x, y in got["quests"]))
        return out
    if len(drawn) == 1:
        L.append("  [%s] = { file = %s," % (s(name), s(drawn[0][1][:-4])))
        L.extend("    " + line for line in entry(drawn[0][2]))
    else:
        L.append("  [%s] = { floors = {" % s(name))
        for floor_name, fn, got in drawn:
            L.append("    { name = %s, file = %s," % (s(floor_name), s(fn[:-4])))
            L.extend("      " + line for line in entry(got))
        L.append("  } },")
L.append("}")
for fn in os.listdir(media):
    if fn.endswith(".tga") and fn not in written:
        os.remove(os.path.join(media, fn))
open(os.path.join(ADDON, "DungeonMapData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(L) + "\n")
print("dungeon maps: %d drawn" % len(written))
print("\n".join(report))
