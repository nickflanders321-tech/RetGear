"""Flight masters -> FlightPaths.lua.

  python3 tools/flights/gen.py <classic.sql> <qdb dir> <npcs.tsv> <addon dir>

cMaNGOS classic.sql (creature_template NpcFlags & 8 = flight master), QuestieDB's
Forever areaId -> uiMapID table, and the NPC spawn zone/percent coordinates from npcs.tsv.
Output: RG.FLIGHTS = { {node, zone, uiMapID, x, y, faction, npcID, npcName}, ... }
"""
import re, sys, os
sql_path, qdb, npcs, addon = sys.argv[1:5]
if not qdb.endswith('/'): qdb += '/'
sql = open(sql_path, encoding='utf-8', errors='replace').read()

def columns(t):
    m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % t, sql, re.S)
    return re.findall(r"^\s*`(\w+)`", m.group(1), re.M)

def rows(t, want):
    cols = columns(t); idx = [cols.index(w) for w in want]; out = []
    for m in re.finditer(r"INSERT INTO `%s` VALUES " % t, sql):
        i, n = m.end(), len(sql)
        while i < n and sql[i] == '(':
            i += 1; row = []; cur = []; inq = False
            while True:
                c = sql[i]
                if inq:
                    if c == '\\': cur.append(sql[i + 1]); i += 2; continue
                    if c == "'":
                        if sql[i + 1] == "'": cur.append("'"); i += 2; continue
                        inq = False; i += 1; continue
                    cur.append(c); i += 1; continue
                if c == "'": inq = True; i += 1; continue
                if c == ',': row.append(''.join(cur)); cur = []; i += 1; continue
                if c == ')': row.append(''.join(cur)); i += 1; break
                cur.append(c); i += 1
            out.append([row[j] for j in idx])
            if sql[i] == ',': i += 1
            else: break
    return out

fm = {int(r[0]): (r[1], int(r[3])) for r in rows('creature_template', ['Entry', 'Name', 'SubName', 'Faction', 'NpcFlags']) if int(r[4]) & 8}
ui = {int(a): int(b) for a, b in re.findall(r'\[(\d+)\]\s*=\s*(\d+)', open(qdb + 'support/Forever/Zones/areaIdToUiMapId.lua').read())}
src = open(os.path.join(os.path.dirname(__file__), '..', 'fishloot', 'gen.py'), encoding='utf-8').read()
a = src.index("AREA = {"); b = src.index("for m in re.finditer", a)
ns = {}; exec(src[a:b], ns); AREA = ns['AREA']
# zones Classic doesn't have (WoW Forever's new ones) by QuestieDB's zone names, and by their map, with the
# spelling the route uses
for m in re.finditer(r'^\s*([A-Z_0-9]+)\s*=\s*(\d+),', open(qdb + 'src/corrections/enum/zones.lua').read(), re.M):
    z = int(m.group(2))
    if z not in AREA and z in ui: AREA[z] = m.group(1).replace("_", " ").title().replace("'S", "'s")
NEW_ZONE_BY_MAP = {2548: "Riverglades", 2482: "Mount Hyjal", 2652: "Shen'dralas"}

# the flight path's own name, by flight master NPC: the start of the game's own name for it ("Tarren Mill, Hillsbrad"),
# which is how a learned one is recognised (RG.KnowsFP). Moonglade's is "Moonglade" alone: its flight masters stand
# outside Nighthaven, and "Nighthaven, Moonglade" is the druids' own flight
NODE = {352: "Stormwind", 523: "Sentinel Hill", 931: "Lakeshire", 1387: "Grom'gol", 1571: "Menethil Harbor", 1572: "Thelsamar", 1573: "Ironforge",
  2226: "The Sepulcher", 2299: "Morgan's Vigil", 2389: "Tarren Mill", 2409: "Darkshire", 2432: "Southshore", 2835: "Refuge Pointe", 2851: "Hammerfall",
  2858: "Booty Bay", 2859: "Booty Bay", 2861: "Kargath", 2941: "Thorium Point", 2995: "Thunder Bluff", 3305: "Thorium Point", 3310: "Orgrimmar",
  3615: "Crossroads", 3838: "Rut'theran Village", 3841: "Auberdine", 4267: "Astranaar", 4312: "Sun Rock Retreat", 4314: "Revantusk Village",
  4317: "Freewind Post", 4319: "Thalanaar", 4321: "Theramore", 4407: "Stonetalon Peak", 4551: "Undercity", 6026: "Stonard", 6706: "Nijel's Point",
  6726: "Shadowprey Village", 7823: "Gadgetzan", 7824: "Gadgetzan", 8018: "Aerie Peak", 8019: "Feathermoon Stronghold", 8020: "Camp Mojache",
  8609: "Nethergarde Keep", 8610: "Valormok", 10378: "Camp Taurajo", 10583: "Marshal's Refuge", 10897: "Moonglade", 11138: "Everlook", 11139: "Everlook",
  11899: "Brackenwall Village", 11900: "Bloodvenom Post", 11901: "Splintertree Post", 12577: "Talrendis Point", 12578: "Talonbranch Glade",
  12596: "Chillwind Camp", 12616: "Zoram'gar Outpost", 12617: "Light's Hope", 12636: "Light's Hope", 12740: "Moonglade",
  13177: "Flame Crest", 15177: "Cenarion Hold", 15178: "Cenarion Hold", 16227: "Ratchet"}
FAC = {}
for f in (29, 68, 104): FAC[f] = "H"
for f in (12, 55, 80, 894, 694): FAC[f] = "A"
# WoW Forever's own flight masters (new zones) aren't in cMaNGOS: take any NPC in the Forever data with the
# flight master flag (npcFlags & 8). Their faction comes from the NPC's friendliness (H, A, or both = neutral),
# the flight path's name from its subtitle ("Rog'mar Flight Master") or else its zone.
NOT_FP = {11798, 11800}   # Moonglade's druid-only flight masters
FRIEND = {"H": "H", "A": "A"}
FORE = {}                 # npcID -> faction, for the Forever-only ones
FM_TITLE = re.compile(r'^(.* )?(Flight Master|Flight Mistress|Gryphon Master|Wind Rider Master|Hippogryph Master|Bat Handler)$')
# names of WoW Forever's own flight paths whose flight master's subtitle doesn't say it (Bind on Forever's client
# files: Rog'mar node 3203, Farholde Keep node 3276, Tainted Foothills node 3242; Summit of Eternity as a player's
# own flight map names it); the rest fall back to their zone's name, which the game's own taxi node names contain
# too ("<place>, <zone>"). A zone with two flight paths needs both named here: under the zone's name either one
# learned would tick off both.
NODE.update({255993: "Rog'mar", 257087: "Farholde Keep", 260626: "Tainted Foothills", 41861: "Summit of Eternity"})
out = []
for l in open(npcs, encoding='utf-8', errors='replace'):
    p = l.rstrip('\n').split('\t')
    try: i = int(p[0])
    except ValueError: continue
    if i not in fm and i not in NOT_FP and len(p) >= 6:
        try: flags = int(p[3] or 0)
        except ValueError: flags = 0
        sub = p[4] or ""
        # WoW Forever's own flight masters come with npcFlags 0 in QuestieDB's Forever data (Grakna in Rog'mar,
        # Gretchen Mayberry in Farholde Keep, Bluebell and Fayran Elthas in Mount Hyjal): their subtitle says what
        # they are. Not only the new NPC numbers: Fayran Elthas (41861) has a number from a later expansion.
        if flags & 8 or FM_TITLE.match(sub):
            node = sub[:-len(" Flight Master")] if sub.endswith(" Flight Master") else ""
            fm[i] = (p[1], None)
            if node: NODE.setdefault(i, node)
            FORE[i] = FRIEND.get(p[2], "N")
    if i not in fm: continue
    z, c = p[-1].split(';')[0].split(':'); x, y = c.split(',')
    z = int(z)
    if z not in ui: print("no uiMap for", i, fm[i][0], z); continue
    fac = FORE[i] if i in FORE else FAC.get(fm[i][1], "N")
    zone = NEW_ZONE_BY_MAP.get(ui[z]) if i in FORE and ui[z] in NEW_ZONE_BY_MAP else AREA.get(z, "?")
    out.append((NODE.get(i, zone), zone, ui[z], float(x), float(y), fac, i, fm[i][0]))
out.sort(key=lambda t: (t[1], t[0], t[5]))
L = ["-- GENERATED by tools/flights/gen.py: do not edit by hand.",
     "-- Every Classic flight master: { flight path, zone, uiMapID, x, y, faction (H/A/N), npcID, npc }",
     "local _, RG = ...", "RG.FLIGHTS = {"]
for n, zn, m, x, y, f, i, nm in out:
    L.append('  { %s, %s, %d, %.1f, %.1f, "%s", %d, %s },' % ('"%s"' % n.replace('"', '\\"'), '"%s"' % zn.replace('"', '\\"'), m, x, y, f, i, '"%s"' % nm.replace('"', '\\"')))
L.append("}")
open(os.path.join(addon, "FlightPaths.lua"), "w", encoding="utf-8").write("\n".join(L) + "\n")
print(len(out), "flight masters")
