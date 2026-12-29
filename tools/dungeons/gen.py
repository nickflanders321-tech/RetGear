#!/usr/bin/env python3
"""The dungeon pages' data (DungeonPage.lua, DungeonLoot.lua) -> DungeonData.lua.

  python3 tools/dungeons/gen.py <classic.sql> <addon dir> [--wago <dir>] [--itemdb <dir>]

For every dungeon the add-on lists (tools/routes/dungeon_lists.py):
  bosses   in the order you meet them (the client's DungeonEncounter table, then the bosses our loot sources and card
           packs name), each with its level, creature display id (for its portrait) and loot
  loot     what our gear lists (Classes/*Gear.lua: WoW Forever's sources) and tools/gear/boss_loot.json say drops
           there; for Classic dungeons also the boss's blue and purple drops from cMaNGOS classic-db, whose drop
           chances are shown (WoW Forever's own may differ)
  other    drops from the dungeon's other creatures that our gear lists name
  rewards  each dungeon quest's reward items (cMaNGOS for Classic quests, our gear lists for WoW Forever's own)
--wago / --itemdb: folders holding the data/wago and data/itemdb branches' files (default: read from git).
"""
import collections, csv, gzip, io, json, os, re, subprocess, sys

args = sys.argv[1:]
opts = {}
for flag in ("--wago", "--itemdb"):
    if flag in args:
        i = args.index(flag)
        opts[flag] = args[i + 1]
        del args[i:i + 2]
SQL, ADDON = args[0], os.path.abspath(args[1])
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ADDON, "tools", "routes"))
from dungeon_lists import DUNGEON_LISTS

sql = open(SQL, encoding="utf-8", errors="replace").read()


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


def branch_file(flag, branch, path):
    if opts.get(flag):
        return open(os.path.join(opts[flag], path), "rb").read()
    return subprocess.run(["git", "-C", ADDON, "show", "origin/%s:%s" % (branch, path)], capture_output=True, check=True).stdout


def wago(name):
    raw = branch_file("--wago", "data/wago", name + ".csv.gz")
    return csv.DictReader(io.StringIO(gzip.decompress(raw).decode("utf-8")))


def read(path):
    return open(os.path.join(ADDON, path), encoding="utf-8").read()


# --------------------------------------------------------------------------- items: name and quality
names, quality = {}, {}
for r in rows("item_template"):
    names[int(r["entry"])], quality[int(r["entry"])] = r["name"], int(r["Quality"])
idb_names = branch_file("--itemdb", "data/itemdb", "Forever/enUS/Names.lua").decode("utf-8")
forever_names = {int(a): b.replace('\\"', '"') for a, b in re.findall(r'^\[(\d+)\]="((?:[^"\\]|\\.)*)",', idb_names, re.M)}
for cls in ("Armor", "Weapon"):
    t = branch_file("--itemdb", "data/itemdb", "Forever/_core/%s.lua" % cls).decode("utf-8")
    for i, q in re.findall(r'^\[(\d+)\]="(\d)', t, re.M):
        quality[int(i)] = int(q)
names.update(forever_names)
for r in wago("ItemSparse"):
    i = int(r["ID"])
    if r.get("Display_lang"):
        names[i] = r["Display_lang"]
    quality[i] = int(r["OverallQualityID"] or 0)
by_name = collections.defaultdict(list)
for i, n in forever_names.items():
    by_name[n].append(i)

# --------------------------------------------------------------------------- creatures
templates = {}                      # name -> the creature template of that name (the highest level one)
by_entry = {}
for r in rows("creature_template"):
    e = int(r["Entry"])
    by_entry[e] = r
    old = templates.get(r["Name"])
    if not old or int(r["MaxLevel"]) > int(old["MaxLevel"]):
        templates[r["Name"]] = r
spawns = collections.defaultdict(set)        # map id -> creature entries standing there
for r in rows("creature"):
    spawns[int(r["map"])].add(int(r["id"]))
here_template = {}                           # (map, name) -> the template spawned there
for m, ids in spawns.items():
    for e in ids:
        t = by_entry.get(e)
        if t:
            here_template[(m, t["Name"])] = t

# who shares a spot with an ordinary creature, one of them there at a time; who only stands there during a world event;
# who stands there by a spawn group (no spawn of its own name)
guid_map, guid_entry = {}, {}
for r in rows("creature"):
    guid_map[int(r["guid"])], guid_entry[int(r["guid"])] = int(r["map"]), int(r["id"])
one_of = {int(r["entry"]) for r in rows("pool_template") if int(r["max_limit"]) == 1}
in_pool = collections.defaultdict(set)
for r in rows("pool_creature"):
    if int(r["pool_entry"]) in one_of:
        in_pool[int(r["pool_entry"])].add(int(r["guid"]))
pooled, by_event, grouped = set(), set(), set()      # (map, name)
name_of = {e: r["Name"] for e, r in by_entry.items()}
for guids in in_pool.values():
    who_here = {(guid_map[x], name_of.get(guid_entry[x])) for x in guids if x in guid_map}
    if len(who_here) > 1 or any(guid_entry.get(x) == 0 for x in guids):
        pooled |= who_here
for r in rows("game_event_creature"):
    x = int(r["guid"])
    if int(r["event"]) > 0 and x in guid_map:
        by_event.add((guid_map[x], name_of.get(guid_entry[x])))
for r in rows("spawn_group_entry"):
    grouped.add(name_of.get(int(r["Entry"])))

loot_rows, ref_rows = collections.defaultdict(list), collections.defaultdict(list)
for r in rows("creature_loot_template"):
    loot_rows[int(r["entry"])].append(r)
for r in rows("reference_loot_template"):
    ref_rows[int(r["entry"])].append(r)


def drops(loot_id):
    """item id -> drop chance in percent (quest drops left out)"""
    out = {}

    def take(rs_all, scale, depth):
        groups = collections.defaultdict(list)
        for r in rs_all:
            groups[int(r["groupid"])].append(r)
        for g, rs in groups.items():
            explicit = sum(abs(float(r["ChanceOrQuestChance"])) for r in rs)
            zero = sum(1 for r in rs if float(r["ChanceOrQuestChance"]) == 0)
            for r in rs:
                ch = float(r["ChanceOrQuestChance"])
                if ch < 0:
                    continue
                if ch == 0 and g and zero:
                    ch = max(0.0, 100 - explicit) / zero
                m = int(r["mincountOrRef"])
                if m < 0:
                    if depth < 3:
                        take(ref_rows.get(-m, []), scale * ch / 100, depth + 1)
                else:
                    i = int(r["item"])
                    out[i] = out.get(i, 0) + scale * ch
    take(loot_rows.get(loot_id, []), 1.0, 0)
    return out


# --------------------------------------------------------------------------- the card game's lists (names, ids, levels)
cards = read("ArcadeDungeons.lua")
card_level = {n: int(l) for n, l in re.findall(r'\{ 2, "([^"]+)", \d, \d+, "Dungeon (?:boss|elite|creature), level (\d+)', cards)}
card_boss = {n for n in re.findall(r'\{ 2, "([^"]+)", \d, \d+, "Dungeon boss', cards)}
display, creature_id = {}, {}
for f in ("ArcadeArt.lua", "ArcadeDungeons.lua", "ArcadeField.lua", "ArcadeRaids.lua", "ArcadeHolidays.lua"):
    t = read(f)
    for block in re.findall(r"RG\.ARCADE_NPC = \{(.*?)\n\}", t, re.S):
        display.update({n: int(v) for n, v in re.findall(r'\["([^"]+)"\]\s*=\s*(\d+)', block)})
    for block in re.findall(r"RG\.ARCADE_DUNGEON_CREATURE = \{(.*?)\n\}", t, re.S):
        creature_id.update({n: int(v) for n, v in re.findall(r'\["([^"]+)"\]\s*=\s*(\d+)', block)})
card_sets = {}
for n, m, rest in re.findall(r'\{ "([^"]+)", (\d+), \d+, \d+, \{(.*?)\} \}', cards):
    card_sets[n] = (int(m), re.findall(r'"([^"]+)"', rest))

# --------------------------------------------------------------------------- which map, which wing
MAP_NAMES = {r["MapName_lang"]: int(r["ID"]) for r in wago("Map")}
WINGS = {
    "Scarlet Monastery Graveyard": ["Interrogator Vishas", "Azshir the Sleepless", "Fallen Champion", "Ironspine", "Bloodmage Thalnos"],
    "Scarlet Monastery Library": ["Houndmaster Loksey", "Arcanist Doan"],
    "Scarlet Monastery Armory": ["Herod"],
    "Scarlet Monastery Cathedral": ["High Inquisitor Fairbanks", "Scarlet Commander Mograine", "High Inquisitor Whitemane"],
    "Stratholme Living": ["Skul", "Hearthsinger Forresten", "The Unforgiven", "Postmaster Malown", "Timmy the Cruel", "Cannon Master Willey",
                          "Malor the Zealous", "Archivist Galford", "Balnazzar", "Instructor Galford", "Fras Siabi", "Cannon Master Willey", "Dathrohan", "Grand Crusader Dathrohan", "Jarien", "Sothos"],
    "Stratholme Undead": ["Stonespine", "Baroness Anastari", "Nerub'enkan", "Maleki the Pallid", "Magistrate Barthilas", "Ramstein the Gorger", "Baron Rivendare", "Black Guard Swordsmith"],
}
core = read("Core.lua")
for wing, block in re.findall(r'\["((?:Upper Blackrock Spire|Dire Maul [A-Za-z]+))"\] = \{(.*?)\}', core, re.S):
    WINGS[wing] = re.findall(r'"([^"]+)"', block)
WHOLE = {"Upper Blackrock Spire": "Blackrock Spire", "Lower Blackrock Spire": "Blackrock Spire",
         "Dire Maul East": "Dire Maul", "Dire Maul West": "Dire Maul", "Dire Maul North": "Dire Maul"}
# bosses the encounter table leaves out: dungeon -> (name, the boss it comes after)
EXTRA = {"The Deadmines": [("Miner Johnson", "Rhahk'Zor"), ("Sneed's Shredder", "Miner Johnson")],
         "Lower Blackrock Spire": [("Mor Grayhoof", "War Master Voone")],
         "Stratholme Living": [("Jarien", "Archivist Galford"), ("Sothos", "Jarien")]}
# Rares: a boss whose spot classic-db shares out between him and ordinary creatures (a spawn pool of one). Its ranks
# don't say: Edwin VanCleef and Quartermaster Zigris are "rare elite" there and always there, Tsu'zee and Ragglesnout are
# plain elites and rares. One its pools leave out: Forresten ("(Rare)" in Wowhead's list of Stratholme's bosses).
SOMETIMES = {"Hearthsinger Forresten"}
# Bosses with no spawn in classic-db who are summoned or brought by an event, and aren't on our maps (maps.py's PLACED has
# the others): the Brazier of Beckoning's (warcraft.wiki.gg), Theldren (the Ring of the Law's challenge), Plaguemaw
# (Extinguishing the Idol), Timmy (once his square is cleared).
SUMMONED = {"Mor Grayhoof", "Isalien", "Jarien", "Sothos", "Theldren", "Plaguemaw the Rotting", "Timmy the Cruel"}


def parent(name):
    return re.sub(r" (Graveyard|Library|Armory|Cathedral|Living|Undead)$", "", WHOLE.get(name, name))


def zones_of(name):
    """the zone names our loot sources file a dungeon under"""
    p = parent(name)
    out = {name, p, "The " + p, name.replace("The ", "")}
    if name == "Excavation Site":
        out.add("Excavation Site: Wetlands")
    return out


def map_of(name):
    for key in zones_of(name) | {name}:
        if key in card_sets:
            return card_sets[key][0]
    for key in zones_of(name):
        if key in MAP_NAMES:
            return MAP_NAMES[key]
    return 0


def in_wing(dungeon, boss):
    """a boss of a shared map belongs to one wing: the listed one; an unlisted Spire boss is Lower's"""
    p = parent(dungeon)
    wings = [w for w in WINGS if parent(w) == p]
    if not wings and dungeon not in WHOLE:
        return True
    owner = next((w for w in wings if boss in WINGS[w]), None)
    if owner:
        return owner == dungeon
    return dungeon == "Lower Blackrock Spire"


encounters = collections.defaultdict(list)
for r in sorted(wago("DungeonEncounter"), key=lambda r: int(r["OrderIndex"] or 0)):
    if r["Name_lang"] not in encounters[int(r["MapID"])]:
        encounters[int(r["MapID"])].append(r["Name_lang"])

# --------------------------------------------------------------------------- what drops where, from our own lists
source = collections.defaultdict(lambda: collections.defaultdict(set))     # zone -> source creature -> item ids
reward = collections.defaultdict(dict)                                      # quest id -> { item id: True }
for f in sorted(os.listdir(os.path.join(ADDON, "Classes"))):
    if not f.endswith("Gear.lua"):
        continue
    for line in read("Classes/" + f).split("\n"):
        m = re.match(r"\s*\{ id = (\d+),", line)
        if not m:
            continue
        i = int(m.group(1))
        nm = re.search(r'name = "((?:[^"\\]|\\.)*)"', line)
        if nm and i not in names:
            names[i] = nm.group(1)
        for how, src, zone in re.findall(r'how = "([^"]+)", src = "((?:[^"\\]|\\.)*)", zone = "((?:[^"\\]|\\.)*)"', line):
            zone = zone.replace("Auction House · ", "")
            if how in ("Dungeon", "BoE", "Chest"):
                source[zone][re.sub(r"^Drops from ", "", src)].add(i)
            elif how == "Quest":
                q = re.search(r"\bq = (\d+)", line)
                if q:
                    reward[int(q.group(1))][i] = True
boss_loot = json.load(open(os.path.join(ADDON, "tools", "gear", "boss_loot.json"), encoding="utf-8"))

# --------------------------------------------------------------------------- each dungeon
out, used = {}, set()
for dungeon in sorted(DUNGEON_LISTS):
    m = map_of(dungeon)
    zones = zones_of(dungeon)
    src = collections.defaultdict(set)
    for z in zones:
        for who, ids in source.get(z, {}).items():
            src[who] |= ids
    listed = collections.defaultdict(set)
    for z in zones:
        for who, items in boss_loot.get(z, {}).items():
            for n in items:
                if by_name.get(n):
                    listed[who].add(max(by_name[n]))
    order = list(encounters.get(m, []))
    for who in listed:
        if who not in order:
            order.append(who)
    for z in zones:
        for n in card_sets.get(z, (0, []))[1]:
            if n in card_boss and n not in order:
                order.append(n)
    for who, after in EXTRA.get(dungeon, []):
        if who in order:
            order.remove(who)
        order.insert(order.index(after) + 1 if after in order else len(order), who)
    # a rare creature standing there that our lists say drops something is a boss too
    for who in sorted(src):
        t = here_template.get((m, who))
        if t and int(t["Rank"]) in (2, 4) and who not in order and (int(t["Rank"]) == 4 or len(src[who]) >= 2):
            order.append(who)
    # (WoW Forever's own dungeons have no creatures in classic-db: one of the same name there is another creature)
    classic = bool(spawns.get(m))
    bosses = []
    for who in order:
        if not in_wing(dungeon, who):
            continue
        t = here_template.get((m, who)) or (templates.get(who) if classic and (who in encounters.get(m, []) or who in card_boss or who in SUMMONED) else None)
        items = {}
        for i in src.get(who, set()) | listed.get(who, set()):
            items[i] = None
        if t:
            chances = drops(int(t["LootId"]))
            for i, ch in chances.items():
                if i in items:
                    items[i] = ch
                elif quality.get(i, 0) >= 3 and ch >= 1:
                    items[i] = ch
        items = {i: ch for i, ch in items.items() if quality.get(i, 0) >= 2 and i in names}
        level = int(t["MaxLevel"]) if t else card_level.get(who, 0)
        shown = (int(t["ModelId1"]) if t else 0) or display.get(who, 0)
        cid = creature_id.get(who, 0)
        # (an encounter with nothing to show for it, no loot, no creature and no card, is an event, not a boss)
        if not items and not t and not shown and not cid and who not in card_boss:
            continue
        # how he's there: 1 a rare, 2 summoned or part of an event, 3 not known (WoW Forever's own), 0 always
        if who in SOMETIMES or (m, who) in pooled or (t and int(t["Rank"]) == 4):
            there = 1
        elif classic and (who in SUMMONED or (m, who) in by_event):
            there = 2
        elif not classic or not t or ((m, who) not in here_template and who not in grouped):
            there = 3
        else:
            there = 0
        loot = sorted(items.items(), key=lambda x: (-quality.get(x[0], 0), -(x[1] or 0), names[x[0]]))
        bosses.append((who, level, shown, there, cid, loot))
        used.update(items)
    # one level for every boss of a new dungeon is the card packs' stand-in for "not known": say none
    if not classic and len({b[1] for b in bosses if b[1]}) == 1:
        bosses = [(b[0], 0) + b[2:] for b in bosses]
    boss_names = {b[0] for b in bosses} | {b for w in WINGS for b in WINGS[w]}
    other = {}
    for who, ids in sorted(src.items()):
        if who not in boss_names and who not in order:
            for i in sorted(ids):
                if quality.get(i, 0) >= 2 and i in names and i not in other:
                    other[i] = who
    used.update(other)
    out[dungeon] = (m, bosses, sorted(other.items(), key=lambda x: (-quality.get(x[0], 0), names[x[0]])))

# --------------------------------------------------------------------------- quest rewards
quest_ids = {q for v in DUNGEON_LISTS.values() for q, _ in v[2]}
for block in re.findall(r"RG\.GEN_DUNGEONS[A-Z_]* = \{(.*?)\n\}", read("Routes/Generated.lua"), re.S):
    quest_ids |= {int(x) for x in re.findall(r"\bid = (\d+)", block)}
rewards = {}
for r in rows("quest_template"):
    q = int(r["entry"])
    if q not in quest_ids:
        continue
    got = {}
    for k in range(1, 7):
        i = int(r.get("RewChoiceItemId%d" % k) or 0)
        if i:
            got[i] = 1
    for k in range(1, 5):
        i = int(r.get("RewItemId%d" % k) or 0)
        if i:
            got.setdefault(i, 0)
    rewards[q] = got
for q in sorted(quest_ids):
    for i in reward.get(q, {}):
        got = rewards.setdefault(q, {})
        if i not in got:
            # (an item WoW Forever adds to a quest's choices: a choice if the quest already has them, or several do)
            got[i] = 1 if (any(got.values()) or len(reward[q]) > 1) else 0
rewards = {q: {i: c for i, c in v.items() if i in names} for q, v in rewards.items()}
rewards = {q: v for q, v in rewards.items() if v}
for v in rewards.values():
    used.update(v)


def s(x):
    return '"' + x.replace("\\", "\\\\").replace('"', '\\"') + '"'


def chance(ch):
    if ch is None or ch <= 0:
        return "0"
    return "%d" % round(ch) if ch >= 1 else "0.5"


L = ["-- GENERATED by tools/dungeons/gen.py: do not edit by hand.",
     "-- The dungeon pages' data (DungeonLoot.lua reads it).",
     "--   RG.DUNGEON_DATA[name] = { m = map id,",
     "--     b = bosses in order { name, level, display id, there (0 always, 1 a rare, 2 summoned or an event, 3 not known), creature id, { item id, Classic drop chance (0: not known), ... } },",
     "--     o = other drops { item id, the creature, ... } }",
     "--   RG.DUNGEON_ITEMS[item id] = { name, quality };  RG.DUNGEON_QUEST_REWARDS[quest id] = { item id, 1 if one of a choice, ... }",
     "local _, RG = ...",
     "RG.DUNGEON_DATA = {"]
for dungeon, (m, bosses, other) in out.items():
    L.append("  [%s] = { m = %d, b = {" % (s(dungeon), m))
    for who, level, shown, there, cid, loot in bosses:
        L.append("    { %s, %d, %d, %d, %d, { %s } }," % (s(who), level, shown, there, cid,
                                                   ", ".join("%d, %s" % (i, chance(ch)) for i, ch in loot)))
    L.append("  }, o = { %s } }," % ", ".join("%d, %s" % (i, s(who)) for i, who in other))
L.append("}")
L.append("RG.DUNGEON_ITEMS = {")
for i in sorted(used):
    L.append("  [%d] = { %s, %d }," % (i, s(names[i]), quality.get(i, 1)))
L.append("}")
L.append("RG.DUNGEON_QUEST_REWARDS = {")
for q, v in sorted(rewards.items()):
    L.append("  [%d] = { %s }," % (q, ", ".join("%d, %d" % (i, c) for i, c in sorted(v.items()))))
L.append("}")
open(os.path.join(ADDON, "DungeonData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(L) + "\n")
print("dungeon pages: %d dungeons, %d bosses, %d items, %d quests with rewards" %
      (len(out), sum(len(v[1]) for v in out.values()), len(used), len(rewards)))
for dungeon, (m, bosses, other) in out.items():
    print("  %-30s map %4d  bosses %2d (with loot %2d, portrait %2d)  other drops %d" %
          (dungeon, m, len(bosses), sum(1 for b in bosses if b[5]), sum(1 for b in bosses if b[2] or b[4]), len(other)))
