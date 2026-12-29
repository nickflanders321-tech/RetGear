"""Where every item card with no dungeon of its own comes from -> ArcadeItemHomes.lua: the place picture shown behind it.
    python3 tools/items/homes.py <classic.sql> <npcs.tsv> <places.json> <world dir> <cards.tsv> <addon dir>        (the same files as tools/arcade/homes.py)
The place most of its chance to drop is at (a raid's or dungeon's boss, a creature in the open), else who sells it or rewards it, else HAND by name."""
import os, sys, csv, re, collections
HERE = os.path.dirname(os.path.abspath(__file__)); p = os.path.join(HERE, "..", "arcade", "homes.py"); code = open(p, encoding="utf-8").read(); __file__ = p
exec(code[:code.index("out, how, lost = {}")])
NAMED = [("Naxxramas", r"^(Dreadnaught|Bonescythe|Cryptstalker|Dreamwalker|Earthshatter|Frostfire|Plagueheart|Redemption) |of Faith$|^Atiesh|Corrupted Ashbringer|^(Glacial|Icebane|Icy Scale|Polar) "),
         ("Temple of Ahn'Qiraj", r"^(Conqueror's|Deathdealer's|Striker's|Genesis|Stormcaller's|Enigma|Avenger's|Doomcaller's) |of the Oracle$|Qiraji"), ("Blackwing Lair", r"^(Netherwind|Bloodfang|Dragonstalker|Judgement|Nemesis|Stormrage) |of Wrath$|of Transcendence$|of Ten Storms$"),
         ("Molten Core", r"^(Arcanist|Cenarion|Earthfury|Felheart|Giantstalker|Lawbringer|Nightslayer) |of Prophecy$|of Might$|^Sulfuras|^Thunderfury"), ("Stormwind City", r"^(Grand Marshal|Marshal|Field Marshal|Knight-|Lieutenant Commander)"), ("Orgrimmar", r"^(High Warlord|Warlord|General|Legionnaire|Champion|Blood Guard)'s|^(Warlord|General)"),
         ("Eastern Plaguelands", r"^Ashbringer$|^Worm(hide|scale) |of the Unrelenting$|^(Bracers of (Eternal|the Fallen)|Wristguards of )|^Glaive of the Defender"), ("Naxxramas", r"^Andonisus|of the Defiler$|^Frame of Atiesh"),
         ("Molten Core", r"^Talisman of Binding|^Vessel of Rebirth|^Elementium Bar"), ("Dire Maul", r"^Foror's"), ("Zul'Gurub", r"^Life Channeling"), ("Loch Modan", r"^The 1 Ring"), ("Hyjal Summit", r"Azzinoth"), ("Stratholme", r"^Deathcharger"), ("Zul'Gurub", r"^(Swift Zulian|Swift Razzashi)"), ("Onyxia's Lair", r"Onyxia")]
ref = collections.defaultdict(list)
for e, i, ch, g, m in rows("reference_loot_template", ["entry", "item", "ChanceOrQuestChance", "groupid", "mincountOrRef"]): ref[int(e)].append((int(i), abs(float(ch)), int(m)))
for l in ref.values():                                    # (0: an equal share of what its group has left)
    z = [k for k, r in enumerate(l) if not r[1]]
    for k in z: l[k] = (l[k][0], 100 / len(z), l[k][2])
cards_ = [r for r in csv.DictReader(open(cards, encoding="utf-8"), delimiter="\t", quoting=csv.QUOTE_NONE) if r["kind"] == "1"]
picture = lambda d: d in screen or d in known or d in RAIDS.values()
want = {int(r["ref"]): r["name"] for r in cards_ if not picture(r["dun"])}
memo = {}
def inside(e, deep=0):
    if e in memo or deep > 6: return memo.get(e, {})
    c = collections.Counter()
    for i, ch, m in ref[e]:
        if m < 0:
            for a, b in inside(-m, deep + 1).items(): c[a] += b * ch / 100
        elif i in want: c[i] += ch
    memo[e] = c; return c
names = {i: n for n, l in ent.items() for i in l}; loot = {int(e): int(l) for e, l in rows("creature_template", ["Entry", "LootId"]) if int(l)}; by = collections.defaultdict(list)
for e, l in loot.items(): by[l].append(e)
def stands(e): return HAND.get(names.get(e)) or where(at.get(e, []))
got = collections.defaultdict(collections.Counter)
for l, i, ch, m in rows("creature_loot_template", ["entry", "item", "ChanceOrQuestChance", "mincountOrRef"]):
    i, ch, m = int(i), abs(float(ch)) or 20, int(m); c = {i: ch} if m >= 0 else {a: b * ch / 100 for a, b in inside(-m).items()}
    for a, b in c.items():
        if a in want:
            for e in by[int(l)]:
                p = stands(e)
                if p: got[a][p] += b
gt = {int(d): int(e) for e, t, d in rows("gameobject_template", ["entry", "type", "data1"]) if int(t) == 3 and int(d)}; gat = collections.defaultdict(list)
for i, m, x, y in rows("gameobject", ["id", "map", "position_x", "position_y"]): gat[int(i)].append((int(m), float(x), float(y)))
for l, i, ch, m in rows("gameobject_loot_template", ["entry", "item", "ChanceOrQuestChance", "mincountOrRef"]):
    i, ch, m = int(i), abs(float(ch)) or 20, int(m); c = {i: ch} if m >= 0 else {a: b * ch / 100 for a, b in inside(-m).items()}
    for a, b in c.items():
        if a in want and int(l) in gt:
            p = where(gat[gt[int(l)]])
            if p: got[a][p] += b
sell = collections.defaultdict(collections.Counter)
for e, i in rows("npc_vendor", ["entry", "item"]):
    if int(i) in want and stands(int(e)): sell[int(i)][stands(int(e))] += 1
q = {}; cols = ["entry"] + ["RewItemId%d" % k for k in range(1, 5)] + ["RewChoiceItemId%d" % k for k in range(1, 7)]
for r in rows("quest_template", cols):
    for i in r[1:]:
        if int(i) in want: q.setdefault(int(r[0]), []).append(int(i))
for e, k in rows("creature_involvedrelation", ["id", "quest"]):
    for i in q.get(int(k), []):
        if stands(int(e)): sell[i][stands(int(e))] += 1
out, how, lost = {}, collections.Counter(), []
for i, n in want.items():
    p, w = next(((a, "by name") for a, rx in NAMED if re.search(rx, n)), (None, None))
    if not p and got[i]: p, w = got[i].most_common(1)[0][0], "drops there"
    if not p and sell[i]: p, w = sell[i].most_common(1)[0][0], "sold or rewarded there"
    r = next(r for r in cards_ if int(r["ref"]) == i)
    if not p and r["dun"] in SET: p, w = SET[r["dun"]], "its holiday"
    if p and picture(p): out[i] = p; how[w] += 1
    else: lost.append(n + (" @" + p if p else ""))
pl = sorted(set(out.values())); L = ["-- GENERATED by tools/items/homes.py: do not edit by hand.", "-- Where an item card with no dungeon of its own comes from: the picture behind it (place -> item numbers)", "local _, RG = ...", "RG.ARCADE_ITEM_HOME = {}", "for place, l in pairs({"]
for p in pl: L.append('  ["%s"] = { %s },' % (p, ", ".join(str(i) for i in sorted(out) if out[i] == p)))
L.append("}) do for _, id in ipairs(l) do RG.ARCADE_ITEM_HOME[id] = place end end"); # what each item is (the rules a card rolls follow it: Battle.lua): its letter -> names
LET = {1: "head", 2: "neck", 3: "shoulder", 5: "chest", 20: "chest", 6: "waist", 7: "legs", 8: "feet", 9: "wrist", 10: "hands", 11: "finger", 12: "trinket", 14: "shield", 16: "back", 23: "held", 28: "trinket", **{k: "weapon" for k in (13, 15, 17, 21, 22, 25, 26)}}
kind = {int(i): LET.get(int(t)) for i, t in rows("item_template", ["entry", "InventoryType"])}; sl = collections.defaultdict(set)
for r in cards_:
    if kind.get(int(r["ref"])): sl[kind[int(r["ref"])]].add(r["name"])
# (what the item table doesn't know, quest things and toys, keeps the slot it was given by hand: "toy" = nothing you wear)
now = {n: k for k, l in re.findall(r'^  (\w+) = "((?:[^"\\]|\\.)*)",?$', open(os.path.join(addon, "ArcadeItemHomes.lua"), encoding="utf-8").read(), re.M) for n in l.replace('\\"', '"').split("|")}
for r in cards_:
    if not kind.get(int(r["ref"])) and now.get(r["name"]): sl[now[r["name"]]].add(r["name"])
L += ["-- what each item is: the rules its card rolls follow it (Battle.lua)", "RG.ARCADE_ITEM_SLOT = {}", "for slot, l in pairs({"] + ['  %s = "%s",' % (k, "|".join(sorted(v)).replace('"', '\\"')) for k, v in sorted(sl.items())] + ["}) do for n in l:gmatch(\"[^|]+\") do RG.ARCADE_ITEM_SLOT[n] = slot end end"]
open(os.path.join(addon, "ArcadeItemHomes.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(L) + "\n")
print(dict(how), len(out), "of", len(want), "over", len(pl), "places; without:", len(lost), lost)
