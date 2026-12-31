#!/usr/bin/env python3
"""What each faction sells you at each standing -> RepRewards.lua (Reputation > All Reputations reads it).

  python3 tools/reps/gen.py <addon dir> [--itemdb <dir>] [--wago <dir>]

--itemdb / --wago: folders holding the data/itemdb and data/wago branches' files (default: read from git).

Sources, WoW Forever's own:
  LibItemDB's reward lists (data/itemdb, Forever/_core/RepLoot.lua): AtlasLoot's lists, and for the factions it
    doesn't know the client's item table and AllTheThings' vendors
  the client's item table (data/wago, ItemSparse's MinFactionID and MinReputation): what those lists miss, when
    LibItemDB knows a vendor for it (without one it's a leftover nobody sells)
Left out: what belongs to a raid that isn't out (Forever/_core/Availability.lua) and EXCLUDE below. The two supply
factions aren't in it: Reputation.lua says what they give. The cities' rewards are by hand there too: they're no items.
"""
import collections, csv, gzip, io, os, re, subprocess, sys

args = sys.argv[1:]
opts = {}
for flag in ("--itemdb", "--wago"):
    if flag in args:
        k = args.index(flag)
        opts[flag] = args[k + 1]
        del args[k:k + 2]
ADDON = os.path.abspath(args[0])


def branch_file(flag, branch, path):
    if opts.get(flag):
        return open(os.path.join(opts[flag], path), "rb").read()
    return subprocess.run(["git", "-C", ADDON, "show", "origin/%s:%s" % (branch, path)], capture_output=True, check=True).stdout


def idb(name):
    return branch_file("--itemdb", "data/itemdb", "Forever/%s.lua" % name).decode("utf-8")


# LibItemDB's name for a source -> the game's faction IDs and names (the client's Faction table, build 1.60.2.71567):
# one for both sides, or the Horde's and the Alliance's
FACTIONS = {
    "Argent Dawn": (529, "Argent Dawn"),
    "Barkskin Burrow": (2747, "Barkskin Burrow"),
    "Bloodsail Buccaneers": (87, "Bloodsail Buccaneers"),
    "Booty Bay": (21, "Booty Bay"),
    "Brood of Nozdormu": (910, "Brood of Nozdormu"),
    "Cenarion Circle": (609, "Cenarion Circle"),
    "Darkspear Raiders": (2798, "Darkspear Raiders"),
    "Earthen Ring": (2787, "Earthen Ring"),
    "Everlook": (577, "Everlook"),
    "Gadgetzan": (369, "Gadgetzan"),
    "Guardians of Hyjal": (2765, "Guardians of Hyjal"),
    "Hydraxian Waterlords": (749, "Hydraxian Waterlords"),
    "Kirin Tor": (2740, "Kirin Tor"),
    "Nightclaw Druids": (2758, "Nightclaw Druids"),
    "Powderfuse": (2827, "Powderfuse"),
    "Ratchet": (470, "Ratchet"),
    "The Watchers": (2819, "The Watchers"),
    "Theramore Expeditionary Force": (2799, "Theramore Expeditionary Force"),
    "Thorium Brotherhood": (59, "Thorium Brotherhood"),
    "Timbermaw": (576, "Timbermaw Hold"),
    "Wintersaber Trainers": (589, "Wintersaber Trainers"),
    "Zandalar Tribe": (270, "Zandalar Tribe"),
    "Alterac Valley": {"H": (729, "Frostwolf Clan"), "A": (730, "Stormpike Guard")},
    "Arathi Basin": {"H": (510, "The Defilers"), "A": (509, "The League of Arathor")},
    "Warsong Gulch": {"H": (889, "Warsong Outriders"), "A": (890, "Silverwing Sentinels")},
}
# the supply factions (Reputation.lua's SUPPLY_GIVES)
SUPPLY = {"Durotar Supply and Logistics", "Azeroth Commerce Authority"}
EXCLUDE = {
    17333, 22754,   # the two Quintessences: they only douse Molten Core's runes, and Molten Core isn't out
    22705,          # Plans: Icebane Bracers: Naxxramas' frost resistance set
    1164, 4996,     # the client's own test items
}
STAND = {"Friendly": 5, "Honored": 6, "Revered": 7, "Exalted": 8}   # Reputation.lua's R.STAND
PROF = {1: "Leatherworking", 2: "Tailoring", 3: "Engineering", 4: "Blacksmithing", 5: "Cooking", 6: "Alchemy",
        7: "First Aid", 8: "Enchanting", 9: "Fishing"}   # a recipe's item subclass

names = {int(a): b.replace('\\"', '"') for a, b in re.findall(r'^\[(\d+)\]="((?:[^"\\]|\\.)*)",', idb("enUS/Names"), re.M)}
quality, recipe, ilvl = {}, {}, {}
CORE = "Armor Weapon Recipe Consumable Container Miscellaneous TradeGoods Quest Reagent Projectile Quiver Key".split()
for cls in CORE:
    # quality <sep> subclass <sep> slot <sep> item level <sep> stats
    for i, q, sub, il in re.findall(r'^\[(\d+)\]="(\d+)\\031(\d+)\\031\w*\\031(\d+)', idb("_core/" + cls), re.M):
        quality[int(i)], ilvl[int(i)] = int(q), int(il)
        if cls == "Recipe":
            recipe[int(i)] = PROF.get(int(sub))
level = {int(a): int(b) for a, b in re.findall(r"^\[(\d+)\]=(\d+)", idb("_core/ReqLevels"), re.M)}
classes = {int(a): int(b) for a, b in re.findall(r"^\[(\d+)\]=(\d+)", idb("_core/Classes"), re.M)}
side = dict((int(a), b) for a, b in re.findall(r'^\[(\d+)\]="([AH])"', idb("_core/Factions"), re.M))
places = {int(a): b for a, b in re.findall(r'^\[(\d+)\]="([^"]*)"', idb("_core/ItemPlaces"), re.M)}
gated = {int(a) for a in re.findall(r"^\[(\d+)\]=\d+", re.search(r"^items=\{(.*?)^\}", idb("_core/Availability"), re.S | re.M).group(1), re.M)}
unreleased = set(re.findall(r'^\["([^"]+)"\]=\d+', idb("_core/Availability"), re.M))   # (a faction whose raid isn't out)

sparse = {}
for r in csv.DictReader(io.StringIO(gzip.decompress(branch_file("--wago", "data/wago", "ItemSparse.csv.gz")).decode("utf-8"))):
    i = int(r["ID"])
    sparse[i] = (int(r["MinFactionID"] or 0), int(r["MinReputation"] or 0) + 1)
    if r.get("Display_lang"):
        names[i] = r["Display_lang"]
        quality[i] = int(r["OverallQualityID"] or 0)
        level[i] = int(r["RequiredLevel"] or 0)

# faction id -> { standing -> set of items }
out = collections.defaultdict(lambda: collections.defaultdict(set))
title, unknown = {}, []


def add(fac, stand, item):
    fid, name = fac
    title[fid] = name
    out[fid][stand].add(item)


listed = set()
text = idb("_core/RepLoot")
for src, body in re.findall(r'^\["([^"]+)"\]=\{(\{.*)', text, re.M):
    if src in SUPPLY or src in unreleased:
        continue
    fac = FACTIONS.get(src)
    if not fac:
        unknown.append(src)
        continue
    # (an item listed at several standings: its own is the lowest)
    at = {}
    for stand, ids in re.findall(r'\{"(\w+)",\{([\d,]+)\}\}', body):
        for i in map(int, ids.split(",")):
            at[i] = min(at.get(i, 9), STAND[stand])
    for i, st in at.items():
        listed.add(i)
        if i in gated or i in EXCLUDE:
            continue
        if isinstance(fac, dict):
            for s, f in fac.items():
                if side.get(i, s) == s:
                    add(f, st, i)
        else:
            add(fac, st, i)
byid = {}
for f in FACTIONS.values():
    for fid, name in (f.values() if isinstance(f, dict) else [f]):
        byid[fid] = name
for i, (fid, st) in sorted(sparse.items()):
    if fid in byid and i not in listed and i not in gated and i not in EXCLUDE and byid[fid] not in unreleased \
            and st in STAND.values() and re.search(r"(^|,)v\d", places.get(i, "")):
        add((fid, byid[fid]), st, i)
if unknown:
    print("RepRewards: left out, not in FACTIONS (add the ID from the client's Faction table): " + ", ".join(unknown), file=sys.stderr)
# the level a piece needs, where the client's table hasn't got it (some of the Darkspear Islands' gear): what the same
# faction asks for its other pieces of that item level
for stands in out.values():
    items = [i for l in stands.values() for i in l if i not in recipe]
    known = {}
    for i in items:
        if level.get(i, 0) > 1 and ilvl.get(i, 0) > 1:
            known.setdefault(ilvl[i], collections.Counter())[level[i]] += 1
    for i in items:
        if not level.get(i) and ilvl.get(i) in known and quality.get(i, 0) >= 3:
            level[i] = known[ilvl[i]].most_common(1)[0][0]

n = 0
lines = []
for fid in sorted(out, key=lambda f: title[f]):
    parts = []
    for st in sorted(out[fid]):
        rows, seen = [], {}
        # (the same recipe twice, Classic's item and WoW Forever's: the one the client's table ties to the faction)
        for i in sorted(out[fid][st], key=lambda i: (names.get(i, ""), sparse.get(i, (0, 0))[0] != fid, i)):
            nm = names.get(i)
            if not nm:
                sys.exit("RepRewards: item %d has no name" % i)
            if i in recipe:
                if nm in seen:
                    continue
                seen[nm] = i
            mask = classes.get(i, 0)
            rows.append("%d;%d;%s;%s;%s;%s" % (i, quality.get(i, 1), level.get(i) if level.get(i, 0) > 1 else "", mask or "", recipe.get(i) or "", nm))
        n += len(rows)
        parts.append('    [%d] = "%s",' % (st, "|".join(rows).replace('"', '\\"')))
    lines.append("  [%d] = { n = \"%s\",\n%s },   -- %s" % (fid, title[fid], "\n".join(parts), title[fid]))
with open(os.path.join(ADDON, "RepRewards.lua"), "w", encoding="utf-8", newline="\n") as f:
    f.write("""-- GENERATED by tools/reps/gen.py: do not edit by hand.
-- What each faction sells you at each standing (Reputation.lua reads it), by the game's faction ID. A standing's number is
-- Reputation.lua's R.STAND (5 Friendly, 6 Honored, 7 Revered, 8 Exalted); its items are one string, id;quality;level it
-- needs;classes (class bits; empty: every class);profession it's a recipe for;name, with | between them.
-- Sources: LibItemDB (MIT; AtlasLoot, AllTheThings) and WoW Forever's client data. Raids that aren't out are left out.
local _, RG = ...
RG.REP_REWARDS = {
""" + "\n".join(lines) + "\n}\n")
print("RepRewards.lua: %d factions, %d items" % (len(out), n))
