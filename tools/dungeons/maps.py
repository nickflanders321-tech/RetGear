#!/usr/bin/env python3
"""The dungeon pages' maps (DungeonMap.lua) -> DungeonMapData.lua.

  python3 tools/dungeons/maps.py <classic.sql> <addon dir> [--cache <dir>] [--preview <dir>]

The pictures are Blizzard's own dungeon maps. The game files of WoW Forever hold them though its own tables don't list
them, so the tables of a later client that does (Mists of Pandaria Classic: it keeps the original layouts, the old
Scholomance and Scarlet Monastery among them) say which picture files make up each floor and where it lies in the
world. Nothing is shipped: the add-on shows the files the player's game already has.

Where each boss stands comes from cMaNGOS classic-db: its spawn, or for one that is summoned or turns up in an event,
what brings it (PLACED below: the thing in the data it appears at). Which floor that spot is on comes from the
building's own model: the room whose floor lies under it, matched to the floor the map tables give that room.

WoW Forever's own dungeons have no such map, and where their bosses stand isn't in any data: none here.

Run by hand when the maps change (it downloads the tables and models from wago.tools into the cache). --preview draws
each floor with its pins, to be looked at by a person before shipping.
"""
import collections, csv, io, os, re, sys, urllib.request
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import wmo

ART_BUILD = "5.5.4.71089"       # the client whose tables list the maps
GAME_BUILD = "1.60.1.71139"     # WoW Forever, for its list of maps and their world files

args = sys.argv[1:]


def option(name, default=None):
    if name in args:
        i = args.index(name)
        v = args[i + 1]
        del args[i:i + 2]
        return v
    return default


PREVIEW = option("--preview")
CACHE = option("--cache", os.path.join(HERE, "..", "harness", ".cache", "mapart"))
SQL, ADDON = args[0], os.path.abspath(args[1])
sql = open(SQL, encoding="utf-8", errors="replace").read()

W, H, TILE, COLS = 1002, 668, 256, 4        # a floor's picture: 4 x 3 tiles, this much of them used

# a map of a dungeon whose floor the tables don't type as a dungeon's
EXTRA_FLOORS = {209: [219]}
# floors the tables give no name, or one their picture contradicts (Scholomance's third floor is labelled the
# Headmaster's Study on the picture, and its fourth holds the vaults)
FLOOR_NAMES = {230: "Hall of the Keepers", 231: "Khaz'Goroth's Seat", 308: "Headmaster's Study", 309: "The Vaults"}
# floors whose newer picture is the one that matches the building: Scholomance's older ones don't line up with its rooms
NEWER_BUILD = "12.1.7.71138"
NEWER_ART = (306, 307, 308, 309)
# a dungeon with maps of its own in a later client, in the same place in the world: those floors, and which one each
# boss stands on (the later building differs, so rooms can't say). Upper Blackrock Spire: Dragonspire Hall (616), the
# Hall of Binding and the Rookery (617), and above them the stadium, the furnace and the throne (618).
OWN_FLOORS = {"Upper Blackrock Spire": {
    "from": 1358, "floors": (616, 617, 618), "names": {616: "Dragonspire Hall", 617: "Hall of Binding", 618: "Spire Throne"},
    "door": 616,
    "bosses": {"Pyroguard Emberseer": 617, "Solakar Flamewreath": 617, "Jed Runewatcher": 617, "Goraluk Anvilcrack": 617,
               "Warchief Rend Blackhand": 618, "The Beast": 618, "General Drakkisath": 618, "Lord Valthalak": 618}}}
# a map that leaves part of the dungeon out: that part is drawn from the building's model (as WoW Forever has it) in the
# map's own colours, a picture of ours laid over Blizzard's (Media/Maps). Wailing Caverns' eastern branch.
EXTEND = {279: "WailingCavernsEast"}

# Bosses with no spawn of their own, and what in the data they appear at:
#   ("npc" | "go", name)   that creature or object (several: their middle); a floor after it: the floor it's drawn on
#   ("event",)             where a database script summons them
#   ("art", map, x, y)     the room the picture itself names for them, where the data has no spot
ARENA = ("go", "Arena Spoils", 243)       # (the Ring of the Law is drawn on the city's floor)
PLACED = {
    "Gorosh the Dervish": ARENA, "Anub'shiah": ARENA, "Eviscerator": ARENA,
    "Grizzle": ARENA, "Hedrum the Creeper": ARENA, "Ok'thor the Breaker": ARENA,
    "Baron Aquanis": ("go", "Fathom Stone"),
    "Darkmaster Gandling": ("art", 308, 0.725, 0.465),      # the Headmaster's Study
    "Dreamscythe": ("npc", "Morphaz"), "Weaver": ("npc", "Morphaz"),   # (the corridor's four dragonkin)
    "Hurley Blackbreath": ("go", "Dark Iron Ale Mug"), "Watchman Doomgrip": ("go", "Secret Safe"), "Dark Guard": ("event",),
    "Grubbis": ("npc", "Blastmaster Emi Shortfuse"),
    "Tuten'kash": ("go", "Gong"),
    "Mutanus the Devourer": ("npc", "Naralex"),
    "Kormok": ("go", "Kormok Brazier Spell Focus"), "Death Knight Darkreaver": ("event",), "Kirtonos the Herald": ("event",),
    "Balnazzar": ("npc", "Grand Crusader Dathrohan"), "Ramstein the Gorger": ("go", "Slaughter Square Gate"), "Black Guard Swordsmith": ("event",),
    "Postmaster Malown": ("go", "King's Square Postbox"),
    "Warchief Rend Blackhand": ("go", "Doodad_Drake_Rider_portcullis"), "Solakar Flamewreath": ("go", "Father Flame"),
    "Lord Valthalak": ("go", "Lord Valthalak Brazier Spell Focus"), "Urok Doomhowl": ("event",), "Gizrul the Slavener": ("npc", "Halycon"),
    "Lord Hel'nurath": ("go", "Warlock Mount Ritual Circle"),
    "Atal'alarion": ("go", "Atal'ai Statue"),
    "Avatar of Hakkar": ("art", 220, 0.239, 0.455),       # the Sanctum of the Fallen God
    "Ironaya": ("event",), "Gahz'rilla": ("event",), "Nekrum Gutchewer": ("event",), "Shadowpriest Sezz'ziz": ("event",),
}
# a boss who isn't standing there himself: he shows up where this one is
ARRIVES_WITH = {"Sneed": "Sneed's Shredder"}


def fetch(url, path):
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        data = urllib.request.urlopen(req, timeout=180).read()
        with open(path + ".part", "wb") as f:
            f.write(data)
        os.replace(path + ".part", path)
    return open(path, "rb").read()


def table(name, build=ART_BUILD):
    data = fetch("https://wago.tools/db2/%s/csv?build=%s" % (name, build), os.path.join(CACHE, build, name + ".csv"))
    return list(csv.DictReader(io.StringIO(data.decode("utf-8"))))


class Files:
    """the game files of one build (by default the map tables': its building models carry the room numbers they use)"""
    def __init__(self, build=None):
        self.build = build or ART_BUILD

    def read(self, fid):
        try:
            data = fetch("https://wago.tools/api/casc/%d?version=%s" % (int(fid), self.build), os.path.join(CACHE, self.build, "files", str(int(fid))))
        except Exception as e:                      # a file this build doesn't have
            print("  (no file %s: %s)" % (fid, e), file=sys.stderr)
            return None
        return data or None


def rows(table_name):
    """the rows of a table in the SQL dump, as dictionaries of strings"""
    m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % table_name, sql, re.S)
    cols = re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
    value = re.compile(r"'(?:[^'\\]|\\.|'')*'|[^,()]+")
    for ins in re.finditer(r"INSERT INTO `%s` VALUES " % table_name, sql):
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


def s(x):
    return '"' + x.replace("\\", "\\\\").replace('"', '\\"') + '"'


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
names, quest_loot_id = {}, {}
for r in rows("creature_template"):
    e = int(r["Entry"])
    names[e] = r["Name"]
    quest_loot_id[e] = int(r["LootId"])
spawn_entry = collections.defaultdict(list)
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
for r in rows("creature"):
    m = int(r["map"])
    if m in maps:
        g, e = int(r["guid"]), int(r["id"])
        creatures[m].append(([e] if e else spawn_entry.get(g, []), float(r["position_x"]), float(r["position_y"]), float(r["position_z"])))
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
summoned = collections.defaultdict(list)         # creature entry -> [ (x, y, z) ] : where database scripts summon it
for t in re.findall(r"CREATE TABLE `(dbscripts_on_[a-z_]+)`", sql):
    for r in rows(t):
        if int(r.get("command") or 0) == 10:
            summoned[int(r["datalong"])].append((float(r["x"]), float(r["y"]), float(r["z"])))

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
                sp = spots(here_c[t])
                if sp:
                    found[names[t]] = sp
            elif t < 0 and -t in here_o:
                sp = spots(here_o[-t])
                if sp:
                    found[object_name[-t]] = sp
        for k in range(1, 7):
            item = int(r.get("ReqItemId%d" % k) or 0)
            if not item:
                continue
            droppers = {e for l in loot_of_item.get(item, ()) for e in loot_creatures.get(l, ())}
            wanted = object_of_item.get(item, set())
            objs = {e for e in here_o if object_loot.get(e) in wanted}
            pts, who = [], []
            for e in sorted(droppers):
                if e in here_c:
                    pts += here_c[e]
                    who.append(names[e])
            for e in sorted(objs):
                if e in here_o:
                    pts += here_o[e]
                    who.append(object_name[e])
            # (an item that also drops out in the world, or from many kinds of creature, has no one place)
            if who and len(droppers) + len(objs) <= 3:
                sp = spots(pts)
                if sp:
                    found[who[0]] = sp
        for what, (x, y, z) in found.items():
            out.append((q, what, x, y, z))
    return out


# --------------------------------------------------------------------------- the maps, their pictures and their rooms
uimap = {int(r["ID"]): r for r in table("UiMap")}
art_of = {}
for r in table("UiMapXMapArt"):
    if int(r["PhaseID"] or 0) == 0:
        art_of.setdefault(int(r["UiMapID"]), int(r["UiMapArtID"]))
tiles_of = collections.defaultdict(list)
for r in table("UiMapArtTile"):
    if int(r["LayerIndex"] or 0) == 0:
        tiles_of[int(r["UiMapArtID"])].append((int(r["RowIndex"]), int(r["ColIndex"]), int(r["FileDataID"])))
group_members = table("UiMapGroupMember")
floor_name = {int(r["UiMapID"]): r["Name_lang"] for r in group_members if r["Name_lang"]}
floor_index = {int(r["UiMapID"]): int(r["FloorIndex"]) for r in group_members}
uimap.update({int(r["ID"]): r for r in table("UiMap", NEWER_BUILD) if int(r["ID"]) in
              {u for o in OWN_FLOORS.values() for u in o["floors"]}})
newer_art = {int(r["UiMapID"]): int(r["UiMapArtID"]) for r in table("UiMapXMapArt", NEWER_BUILD) if int(r["PhaseID"] or 0) == 0}
newer_tiles = collections.defaultdict(list)
for r in table("UiMapArtTile", NEWER_BUILD):
    if int(r["LayerIndex"] or 0) == 0:
        newer_tiles[int(r["UiMapArtID"])].append((int(r["RowIndex"]), int(r["ColIndex"]), int(r["FileDataID"])))
for r in table("UiMapGroupMember", NEWER_BUILD):
    if int(r["UiMapID"]) in NEWER_ART and r["Name_lang"]:
        floor_name[int(r["UiMapID"])] = r["Name_lang"]
own = {u for o in OWN_FLOORS.values() for u in o["floors"]}
for u in list(NEWER_ART) + sorted(own):
    art_of[u] = newer_art[u]
    tiles_of[newer_art[u]] = newer_tiles[newer_art[u]]


class Row:
    def __init__(self, r):
        self.map = int(r["UiMapID"])
        self.group, self.placement = int(r["WMOGroupID"] or 0), int(r["WMODoodadPlacementID"] or 0)
        self.x0, self.y0, self.z0 = float(r["Region_0"]), float(r["Region_1"]), float(r["Region_2"])
        self.x1, self.y1, self.z1 = float(r["Region_3"]), float(r["Region_4"]), float(r["Region_5"])
        self.full = (float(r["UiMin_0"]), float(r["UiMin_1"]), float(r["UiMax_0"]), float(r["UiMax_1"])) == (0, 0, 1, 1)

    def project(self, x, y):
        """a world spot as parts of the picture's width and height (north up)"""
        return (self.y1 - y) / (self.y1 - self.y0), (self.x1 - x) / (self.x1 - self.x0)


floors = collections.defaultdict(lambda: collections.defaultdict(list))   # instance -> floor map -> [ Row ]
for r in table("UiMapAssignment"):
    m, u = int(r["MapID"]), int(r["UiMapID"])
    if m in maps and u in uimap and (uimap[u]["Type"] == "4" or u in EXTRA_FLOORS.get(m, [])):
        row = Row(r)
        if row.full:
            floors[m][u].append(row)

own_rows = {}                                    # floor map -> its row (the whole picture)
for r in table("UiMapAssignment", NEWER_BUILD):
    u = int(r["UiMapID"])
    if u in {u for o in OWN_FLOORS.values() for u in o["floors"]} and u not in own_rows:
        row = Row(r)
        if row.full:
            own_rows[u] = row

files = Files()
wdt_of = {int(r["ID"]): int(r["WdtFileDataID"] or 0) for r in table("Map", GAME_BUILD)}
_rooms = {}


def rooms(m):
    """[ (room id, floor triangles in the world) ] of the instance's buildings"""
    if m not in _rooms:
        out, loaded = [], {}
        wanted = {row.group for rs in floors[m].values() for row in rs if row.group}
        placed = {row.placement for rs in floors[m].values() for row in rs}
        for fid, uid, pos, rot, whole in wmo.placements(files, wdt_of[m]):
            if not (whole or uid in placed):
                continue
            if fid not in loaded:
                loaded[fid] = wmo.load_wmo(files, fid)
            for group, tri in loaded[fid]:
                if group in wanted and len(tri):
                    out.append((group, wmo.world(tri, pos, rot[1] + 180, 1, whole)))
        _rooms[m] = out
    return _rooms[m]


problems = []


def floor_of(m, p, what):
    """the floor map a world spot is on, and the row to place it with"""
    here = floors[m]
    x, y, z = p
    if len(here) == 1:
        u = next(iter(here))
        return u, here[u][0]
    found = []                                   # (how far aside, how far below, room)
    for reach in (0.0, 3.0, 8.0):
        for dx, dy in ((0, 0), (reach, 0), (-reach, 0), (0, reach), (0, -reach)):
            for group, tri in rooms(m):
                d = wmo.below(tri, (x + dx, y + dy, z), up=3.0, down=14.0 if reach < 8 else 40.0)
                if d is not None:
                    found.append((reach, abs(d), group))
        if found:
            break
    for reach, d, group in sorted(found):
        match = [row for rs in here.values() for row in rs if row.group == group and row.z0 <= z + 1.5 and z <= row.z1]
        if match:
            row = max(match, key=lambda r: r.z0)
            u, v = row.project(x, y)
            if -0.02 <= u <= 1.02 and -0.02 <= v <= 1.02:
                return row.map, row
    inside = [row for rs in here.values() for row in rs if row.x0 <= x <= row.x1 and row.y0 <= y <= row.y1 and row.z0 <= z <= row.z1]
    if inside:
        row = max(inside, key=lambda r: r.z0)
        problems.append("%d %s: no room under it, took floor %d by its box" % (m, what, row.map))
        return row.map, row
    problems.append("%d %s at (%.0f, %.0f, %.0f): on no floor" % (m, what, x, y, z))
    return None, None


def boss_spot(m, name, cid):
    """((x, y, z), how it was found: "spawn", or "appears"), or None"""
    # (its own spawns first: a spot where one of several creatures may stand is the last resort)
    here = sorted(((len(es), x, y, z) for es, x, y, z in creatures[m] if any(e == cid or names.get(e) == name for e in es)), key=lambda h: h[0])
    if here:
        return here[0][1:], "spawn"
    if name in ARRIVES_WITH:
        other = boss_spot(m, ARRIVES_WITH[name], 0)
        if other:
            return other[0], "appears"
    how = PLACED.get(name)
    if not how:
        return None
    if how[0] in ("npc", "go"):
        pts = ([(x, y, z) for es, x, y, z in creatures[m] if any(names.get(e) == how[1] for e in es)] if how[0] == "npc"
               else [(x, y, z) for e, x, y, z in objects[m] if object_name.get(e) == how[1]])
        if pts:
            return tuple(float(v) for v in np.mean(np.array(pts), axis=0)), "appears"
    elif how[0] == "event":
        ids = [e for e, n in names.items() if n == name] + ([cid] if cid else [])
        pts = [p for e in ids for p in summoned.get(e, [])]
        if pts:
            return pts[0], "appears"
    return None


def build(name, d):
    """the floors of a dungeon page: [ { u, name, tiles, door, pins, appears, quests } ]"""
    m = d["m"]
    if m not in floors:
        return None
    mine_only = OWN_FLOORS.get(name)
    placed = []                                  # (spot, floor): for a dungeon with floors of its own

    def place(p, what, forced=None, boss=None):
        if mine_only:
            if boss:
                u = mine_only["bosses"].get(boss)
            elif what.endswith("entrance"):
                u = mine_only["door"]
            else:                                # (a quest spot: with whatever stands nearest it)
                u = min(placed, key=lambda q: sum((a - b) ** 2 for a, b in zip(q[0], p)))[1] if placed else mine_only["floors"][0]
            if not u:
                problems.append("%s: which floor is %s on?" % (name, what))
                return None, None
            placed.append((p, u))
            return u, own_rows[u]
        if forced:
            return forced, floors[m][forced][0]
        return floor_of(m, p, what)
    out = {u: {"u": u, "pins": {}, "appears": [], "quests": [], "door": None}
           for u in (mine_only["floors"] if mine_only else floors[m])}
    mine = set()
    for boss, cid in d["bosses"]:
        art = PLACED.get(boss)
        if art and art[0] == "art":
            out[art[1]]["pins"][boss] = (art[2], art[3])
            out[art[1]]["appears"].append(boss)
            mine.add(art[1])
            continue
        spot = boss_spot(m, boss, cid)
        if not spot:
            problems.append("%s: no spot for %s" % (name, boss))
            continue
        u, row = place(spot[0], name + ": " + boss, art[2] if art and len(art) == 3 and art[0] != "art" else None, boss)
        if u:
            out[u]["pins"][boss] = row.project(spot[0][0], spot[0][1])
            if spot[1] != "spawn":
                out[u]["appears"].append(boss)
            mine.add(u)
    door = front_door(name, m)
    if door:
        u, row = place(door, name + ": entrance")
        if u:
            out[u]["door"] = row.project(door[0], door[1])
            mine.add(u)
    # a place with several pages (wings): each keeps the floors its bosses and door are on
    shared = sum(1 for o in dungeons.values() if o["m"] == m) > 1
    keep = [u for u in out if (u in mine or not shared or mine_only)]
    for q, what, x, y, z in quest_places(m):
        u, row = place((x, y, z), "quest " + what)
        if u in keep:
            a, b = row.project(x, y)
            if 0 <= a <= 1 and 0 <= b <= 1:
                out[u]["quests"].append((q, what, a, b))
    got = []
    for u in sorted(keep, key=lambda u: (floor_index.get(u, 0), u)):
        f = out[u]
        tiles = [t[2] for t in sorted(tiles_of[art_of[u]])]
        if len(tiles) != 12:
            problems.append("%s: floor %d has %d tiles" % (name, u, len(tiles)))
            continue
        f["tiles"] = tiles
        f["name"] = (mine_only["names"].get(u) if mine_only else None) or FLOOR_NAMES.get(u) or floor_name.get(u) or ""
        if u in EXTEND:
            f["over"] = EXTEND[u]
        got.append(f)
    return got


def kept(mask, spots_):
    """the joined areas of a mask that hold any of these pixels"""
    from PIL import ImageDraw
    work = mask.point(lambda v: 255 if v > 127 else 0)
    for x, y in spots_:
        if 0 <= x < work.width and 0 <= y < work.height and work.getpixel((x, y)) == 255:
            ImageDraw.floodfill(work, (x, y), 128)
    return work.point(lambda v: 255 if v == 128 else 0)


def extension(u, m, name):
    """a floor's missing part, drawn from WoW Forever's own building model in the map's colours, as a picture with
    nothing where the map already draws: Media/Maps/<name>.tga (the 1002 x 668 map at half size in a 512 square)"""
    from PIL import Image, ImageDraw, ImageFilter
    row = floors[m][u][0]
    game = Files(GAME_BUILD)

    def mask(tris):
        pic = Image.new("L", (W, H), 0)
        dr = ImageDraw.Draw(pic)
        for tri in tris:
            a_, b_, c_ = tri[:, 0], tri[:, 1], tri[:, 2]
            up = np.cross(b_ - a_, c_ - a_)[:, 2] > 0      # floors, not ceilings
            for t in tri[up]:
                dr.polygon([(row.project(v[0], v[1])[0] * W, row.project(v[0], v[1])[1] * H) for v in t], fill=255, outline=255)
        return pic

    whole = []
    for fid, uid, pos, rot, glob in wmo.placements(game, wdt_of[m]):
        for group, tri in wmo.load_wmo(game, fid):
            if len(tri):
                whole.append(wmo.world(tri, pos, rot[1] + 180, 1, glob))
    drawn_rooms = mask([tri for g, tri in rooms(m)])
    drawn = drawn_rooms.filter(ImageFilter.MaxFilter(9))
    full = mask(whole).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(3))
    new = np.asarray(full, np.float32) / 255.0 * (1 - np.asarray(drawn, np.float32) / 255.0)
    new = Image.fromarray((new * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5))
    new = new.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))      # (the model's pinholes)
    # only what someone stands in: stray shells of the model are no part of the dungeon
    stand = [(int(a_ * W), int(b_ * H)) for a_, b_ in (row.project(x, y) for es, x, y, z in creatures[m])]
    new = kept(new, stand)
    # the map's own look: its floors' colour, darker toward the sides, a brown wall round it with a soft shadow
    art = Image.new("RGB", (W, H))
    for i, t in enumerate(sorted(tiles_of[art_of[u]])):
        raw = files.read(t[2])
        if raw:
            art.paste(Image.open(io.BytesIO(raw)).convert("RGB"), ((i % COLS) * TILE, (i // COLS) * TILE))
    inner = np.asarray(drawn_rooms.filter(ImageFilter.MinFilter(9))) > 127
    sandy = np.median(np.asarray(art, np.float32)[inner], axis=0) if inner.any() else np.array((190, 150, 90), np.float32)
    wall = new.filter(ImageFilter.MaxFilter(11))
    keep_off = 1 - np.asarray(drawn.filter(ImageFilter.GaussianBlur(1)), np.float32) / 255.0
    wall_a = np.clip(np.asarray(wall.filter(ImageFilter.GaussianBlur(2)), np.float32) / 255.0 * keep_off, 0, 1)
    floor_a = np.asarray(new.filter(ImageFilter.GaussianBlur(0.8)), np.float32) / 255.0
    depth = np.asarray(new.filter(ImageFilter.GaussianBlur(7)), np.float32) / 255.0
    rng = np.random.RandomState(1)
    grain = np.asarray(Image.fromarray((rng.rand(H // 4, W // 4) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), np.float32) / 255.0
    sand = sandy * (0.72 + 0.36 * np.clip(depth, 0, 1))[..., None] + (grain[..., None] - 0.5) * 16
    rgb = np.zeros((H, W, 3), np.float32)
    rgb[...] = sandy * 0.42
    rgb = rgb * (1 - floor_a[..., None]) + sand * floor_a[..., None]
    alpha = np.maximum(wall_a * 0.9, floor_a)
    out = np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8)
    small = Image.fromarray(out, "RGBA").resize((W // 2, H // 2), Image.LANCZOS)
    sheet = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    sheet.paste(small, (0, 0))
    media = os.path.join(ADDON, "Media", "Maps")
    os.makedirs(media, exist_ok=True)
    sheet.save(os.path.join(media, name + ".tga"))
    return sheet


def at(p):
    return "{ %.3f, %.3f }" % (min(1, max(0, p[0])), min(1, max(0, p[1])))


L = ["-- GENERATED by tools/dungeons/maps.py: do not edit by hand.",
     "-- The dungeon maps (DungeonMap.lua draws them): Blizzard's own map pictures, shown from the player's game files.",
     "-- Places are parts of the picture's width and height.",
     "--   RG.DUNGEON_MAPS[name] = { floors = { { name, tiles = { 12 file ids, row by row }, door = { x, y },",
     "--     pins = { [boss name] = { x, y } }, appears = { [boss name] = true (summoned or event: it appears there) },",
     "--     quests = { { quest id, what's there, x, y }, ... }, over = a picture of ours in Media/Maps for what the map",
     "--     leaves out }, ... } }",
     "local _, RG = ...",
     "RG.DUNGEON_ART = { width = %d, height = %d, tile = %d, columns = %d }" % (W, H, TILE, COLS),
     "RG.DUNGEON_MAPS = {"]
report, built = [], {}
for name in sorted(dungeons):
    got = build(name, dungeons[name])
    if not got:
        report.append("  %-30s no map" % name)
        continue
    built[name] = got
    L.append("  [%s] = { floors = {" % s(name))
    for f in got:
        L.append("    { name = %s, tiles = { %s }," % (s(f["name"]), ", ".join(str(t) for t in f["tiles"])))
        if f.get("over"):
            extension(f["u"], dungeons[name]["m"], f["over"])
            L.append("      over = %s," % s(f["over"]))
        if f["door"]:
            L.append("      door = %s," % at(f["door"]))
        L.append("      pins = { %s }," % ", ".join("[%s] = %s" % (s(b), at(p)) for b, p in sorted(f["pins"].items())))
        if f["appears"]:
            L.append("      appears = { %s }," % ", ".join("[%s] = true" % s(b) for b in sorted(f["appears"])))
        L.append("      quests = { %s } }," % ", ".join("{ %d, %s, %.3f, %.3f }" % (q, s(w), x, y) for q, w, x, y in f["quests"]))
    L.append("  } },")
    pinned = sum(len(f["pins"]) for f in got)
    report.append("  %-30s floors %d  bosses %2d / %2d  door %s  quest places %d" % (
        name, len(got), pinned, len(dungeons[name]["bosses"]), "yes" if any(f["door"] for f in got) else "no ", sum(len(f["quests"]) for f in got)))
L.append("}")
open(os.path.join(ADDON, "DungeonMapData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(L) + "\n")
print("\n".join(report))
print("\n".join(sorted(set(p for p in problems if "quest " not in p))))

if PREVIEW:
    from PIL import Image, ImageDraw
    os.makedirs(PREVIEW, exist_ok=True)
    for name, got in sorted(built.items()):
        order = [b[0] for b in dungeons[name]["bosses"]]
        for f in got:
            pic = Image.new("RGB", (W, H), (20, 14, 8))
            for i, fid in enumerate(f["tiles"]):
                raw = (Files(NEWER_BUILD) if f["u"] in NEWER_ART or f["u"] in own_rows else files).read(fid)
                if raw:
                    im = Image.open(io.BytesIO(raw)).convert("RGBA")
                    pic.paste(im, ((i % COLS) * TILE, (i // COLS) * TILE), im)
            if f.get("over"):
                top = Image.open(os.path.join(ADDON, "Media", "Maps", f["over"] + ".tga")).convert("RGBA").crop((0, 0, W // 2, H // 2)).resize((W, H))
                pic.paste(top, (0, 0), top)
            dr = ImageDraw.Draw(pic)
            for b, (x, y) in f["pins"].items():
                u, v = x * W, y * H
                col = (150, 30, 30) if b in f["appears"] else (20, 24, 60)
                dr.ellipse([u - 11, v - 11, u + 11, v + 11], fill=col, outline=(255, 230, 140), width=2)
                dr.text((u - 5, v - 5), str(order.index(b) + 1), fill=(255, 255, 255))
                dr.text((u + 13, v - 5), b, fill=(0, 0, 0))
            if f["door"]:
                u, v = f["door"][0] * W, f["door"][1] * H
                dr.rectangle([u - 8, v - 8, u + 8, v + 8], fill=(40, 170, 80))
            for q in f["quests"]:
                u, v = q[2] * W, q[3] * H
                dr.polygon([(u, v - 4), (u + 4, v), (u, v + 4), (u - 4, v)], fill=(60, 120, 255))
            dr.text((8, 8), name + "  " + f["name"], fill=(255, 255, 255))
            pic.save(os.path.join(PREVIEW, "%s %d.png" % (re.sub(r"[^A-Za-z0-9]", "", name), f["u"])))
