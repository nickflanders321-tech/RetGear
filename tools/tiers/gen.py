#!/usr/bin/env python3
"""Where every tier set piece comes from, in the detail the Tier sets page shows (RaidTiers.lua) -> TierData.lua.

  python3 tools/tiers/gen.py <classic.sql> <addon dir>

For every piece of every class's tier sets (Classes/RaidGear.lua), from cMaNGOS classic-db:
  drops    the raid bosses that drop the piece, or the token it is bought with, each with its Classic drop chance
  trash    the chance from a raid's other creatures, where only they drop it
  world    for a piece that drops from creatures in several places (the Tier 0 belts and bracers): which, and where
  turn-in  for a token piece: the quest, who takes it and where, the reputation it asks and everything you hand over
WoW Forever may differ from Classic; the page says so. Where a piece's own boss or quest is named by the add-on's gear
lists (WoW Forever's), those names are what the page shows; this only adds to them. Run after tools/gear/gen.py.
"""
import collections, os, re, sys

SQL, ADDON = sys.argv[1], os.path.abspath(sys.argv[2])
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


INSTANCES = {409: "Molten Core", 249: "Onyxia's Lair", 469: "Blackwing Lair", 309: "Zul'Gurub", 509: "Ruins of Ahn'Qiraj",
             531: "Temple of Ahn'Qiraj", 533: "Naxxramas", 229: "Blackrock Spire", 230: "Blackrock Depths", 289: "Scholomance",
             329: "Stratholme", 429: "Dire Maul"}
RAIDS = {409, 249, 469, 309, 509, 531, 533}
FACTIONS = {529: "Argent Dawn", 270: "Zandalar Tribe", 910: "Brood of Nozdormu", 609: "Cenarion Circle", 59: "Thorium Brotherhood"}
STANDING = [(42000, "Exalted"), (21000, "Revered"), (9000, "Honored"), (3000, "Friendly"), (0, "Neutral")]
# the Argent Dawn's own turn-ins (Naxxramas's tokens, a different person for some classes) all stand at Light's Hope
# Chapel in the Eastern Plaguelands: where that is, and the add-on's waypoint for it (as the leveling route has it)
ARGENT_DAWN, LIGHTS_HOPE = 529, ("Light's Hope Chapel, Eastern Plaguelands", (1423, 70.5, 47.5))
EASTERN_KINGDOMS = 0

gear = open(os.path.join(ADDON, "Classes", "RaidGear.lua"), encoding="utf-8").read()
pieces = {}                                  # item id -> tier
for tier, ids in re.findall(r'\{ tier = "([^"]+)", name = "[^"]+",(?: raid = "[^"]+",)? ids = \{ ([\d, ]+) \} \}', gear):
    for i in ids.split(","):
        pieces[int(i)] = tier
bosses = {}                                  # boss name -> raid
for raid, lst in re.findall(r'\{ raid = "([^"]+)", size = \d+, bosses = \{ (.*?) \} \}', gear):
    for b in re.findall(r'"((?:[^"\\]|\\.)*)"', lst):
        bosses[b] = raid
tokens = {int(a): int(b) for a, b in re.findall(r'\{ id = (\d+),.*?\btk = (\d+)', gear)}

item_name, item_set = {}, {}
for r in rows("item_template"):
    item_name[int(r["entry"])] = r["name"]
creature = {}
for r in rows("creature_template"):
    creature[int(r["Entry"])] = r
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
stands = collections.defaultdict(set)        # creature entry -> maps it stands on
for r in rows("creature"):
    e = int(r["id"])
    for x in ([e] if e else spawn_entry.get(int(r["guid"]), [])):
        stands[x].add(int(r["map"]))

loot_rows, ref_rows = collections.defaultdict(list), collections.defaultdict(list)
for r in rows("creature_loot_template"):
    loot_rows[int(r["entry"])].append(r)
for r in rows("reference_loot_template"):
    ref_rows[int(r["entry"])].append(r)
memo = {}


def drops(loot_id):
    """item id -> drop chance in percent (quest drops left out)"""
    if loot_id in memo:
        return memo[loot_id]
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
    memo[loot_id] = out
    return out


# what each wanted item drops from: item -> [ (creature entry, chance) ]
wanted = set(pieces) | {tokens[i] for i in pieces if i in tokens}
from_ = collections.defaultdict(list)
for e, c in creature.items():
    loot = int(c["LootId"])
    if loot:
        for i, ch in drops(loot).items():
            if i in wanted and ch > 0:
                from_[i].append((e, ch))

# a token piece's quest
quest = {}
for r in rows("quest_template"):
    got = [int(r.get("RewItemId%d" % k) or 0) for k in range(1, 5)]
    for i in got:
        if i in pieces and i in tokens:
            needs = [(int(r.get("ReqItemId%d" % k) or 0), int(r.get("ReqItemCount%d" % k) or 0)) for k in range(1, 5)]
            quest[i] = {"id": int(r["entry"]), "title": r["Title"], "needs": [n for n in needs if n[0]],
                        "rep": (int(r.get("RequiredMinRepFaction") or 0), int(r.get("RequiredMinRepValue") or 0))}
takers = collections.defaultdict(list)
for r in rows("creature_involvedrelation"):
    takers[int(r["quest"])].append(int(r["id"]))


def s(x):
    return '"' + x.replace("\\", "\\\\").replace('"', '\\"') + '"'


def pct(ch):
    return "%d" % round(ch) if ch >= 1 else ("%.1f" % max(0.1, ch))


L = ["-- GENERATED by tools/tiers/gen.py: do not edit by hand.",
     "-- Where each tier set piece comes from, from cMaNGOS classic-db (WoW Forever may differ):",
     "--   RG.TIER_INFO[item id] = {",
     "--     drops = { { boss, raid, Classic chance %, creature display id }, ... }   (of the piece, or of its token)",
     "--     trash = { raid, chance %, creature }    world = { { place, chance %, creatures }, ... }",
     "--     turnin = { quest id, title, npc, where, rep = { faction id, name, value, standing }, needs = { { id, count, name }, ... },",
     "--       wp = { map, x, y } } }",
     "local _, RG = ...",
     "RG.TIER_INFO = {"]
counts = collections.Counter()
for i in sorted(pieces):
    token = tokens.get(i)
    want = token or i
    boss_rows, trash, world = {}, {}, {}
    for e, ch in from_.get(want, []):
        c = creature[e]
        name = c["Name"]
        if name in bosses:
            if name not in boss_rows or ch > boss_rows[name][0]:
                boss_rows[name] = (ch, int(c["ModelId1"]))
            continue
        for m in stands.get(e, ()):
            if m in RAIDS:
                old = trash.get(INSTANCES[m])
                if not old or ch > old[0]:
                    trash[INSTANCES[m]] = (ch, name)
            elif m in INSTANCES:
                w = world.setdefault(INSTANCES[m], [0.0, []])
                w[0] = max(w[0], ch)
                if name not in w[1]:
                    w[1].append(name)
    parts = []
    if boss_rows:
        order = sorted(boss_rows.items(), key=lambda b: (-b[1][0], b[0]))
        parts.append("drops = { %s }" % ", ".join("{ %s, %s, %s, %d }" % (s(n), s(bosses[n]), pct(ch), d) for n, (ch, d) in order))
        counts["boss"] += 1
    elif trash:
        raid, (ch, who) = max(trash.items(), key=lambda t: t[1][0])
        parts.append("trash = { %s, %s, %s }" % (s(raid), pct(ch), s(who)))
        counts["trash"] += 1
    elif world and not token:
        order = sorted(world.items(), key=lambda w: (-w[1][0], w[0]))
        parts.append("world = { %s }" % ", ".join("{ %s, %s, %s }" % (s(p), pct(ch), s(", ".join(sorted(who)[:3]))) for p, (ch, who) in order))
        counts["world"] += 1
    q = quest.get(i)
    if q:
        who = [creature[e]["Name"] for e in takers.get(q["id"], []) if e in creature]
        npc = who[0] if who else ""
        where, wp = "", None
        if q["rep"][0] == ARGENT_DAWN and any(EASTERN_KINGDOMS in stands.get(e, ()) for e in takers.get(q["id"], [])):
            where, wp = LIGHTS_HOPE
        else:
            for e in takers.get(q["id"], []):
                for m in stands.get(e, ()):
                    if m in INSTANCES:
                        where = "inside " + ("the " if m == 531 else "") + INSTANCES[m]
        t = ["%d, %s, %s, %s" % (q["id"], s(q["title"]), s(npc), s(where))]
        f, v = q["rep"]
        if f and v > 0:
            standing = next(n for at, n in STANDING if v >= at)
            t.append("rep = { %d, %s, %d, %s }" % (f, s(FACTIONS.get(f, "faction %d" % f)), v, s(standing)))
        t.append("needs = { %s }" % ", ".join("{ %d, %d, %s }" % (a, max(1, n), s(item_name.get(a, "item %d" % a))) for a, n in q["needs"]))
        if wp:
            t.append("wp = { %d, %s, %s }" % wp)
        parts.append("turnin = { %s }" % ", ".join(t))
        counts["turnin"] += 1
    if parts:
        L.append("  [%d] = { %s }," % (i, ", ".join(parts)))
L.append("}")
open(os.path.join(ADDON, "TierData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(L) + "\n")
print("tier pieces %d: from bosses %d, raid trash %d, several places %d, with a turn-in %d" %
      (len(pieces), counts["boss"], counts["trash"], counts["world"], counts["turnin"]))
by = collections.defaultdict(collections.Counter)
for i, tier in pieces.items():
    by[tier]["pieces"] += 1
    if not any(l.startswith("  [%d] =" % i) for l in L):
        by[tier]["without"] += 1
for tier in sorted(by):
    print("  %-9s %s" % (tier, dict(by[tier])))
