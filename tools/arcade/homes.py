"""Where every creature card lives -> ArcadeHomes.lua: the place picture shown behind its model.

  python3 tools/arcade/homes.py <classic.sql> <npcs.tsv> <places.json> <world dir> <cards.tsv> <addon dir>

npcs.tsv: tools/waypoints/dump.lua (from QuestieDB data/Forever/foreverNpcDB.lua). places.json: tools/world/places.py (where each place card stands). world dir: the
client tables UiMapAssignment, Map and LoadingScreens (.csv). cards.tsv: every card (tools/arcade/dumpcards.lua).
  - a creature that spawns in the open: the place card nearest to where it stands (its zone's own card if none is near)
  - one that spawns inside a dungeon or raid: that dungeon's or raid's own picture
  - one that is summoned, or that no table places: HAND below; else its set's place (SET)
A creature whose set is a dungeon needs no row: the card uses the set.
"""
import csv, json, os, re, sys, math, collections
sql_path, npcs, places, world, cards, addon = sys.argv[1:7]
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, "gen.py"), encoding="utf-8").read()
saved = sys.argv; sys.argv = ["gen.py", sql_path, "x/", addon]
ns = {}; exec(src[:src.index("BAD = re.compile")], ns); sys.argv = saved
rows = ns["rows"]
C = lambda n: list(csv.DictReader(open(os.path.join(world, n + ".csv"), encoding="utf-8")))

# raids with no place card: their loading screens
RAIDS = {409: "Molten Core", 469: "Blackwing Lair", 309: "Zul'Gurub", 509: "Ruins of Ahn'Qiraj", 531: "Temple of Ahn'Qiraj", 533: "Naxxramas"}
MAPS = {33: "Shadowfang Keep", 34: "The Stockade", 36: "The Deadmines", 43: "Wailing Caverns", 47: "Razorfen Kraul", 48: "Blackfathom Deeps", 70: "Uldaman",
        90: "Gnomeregan", 109: "The Temple of Atal'Hakkar", 129: "Razorfen Downs", 189: "Scarlet Monastery", 209: "Zul'Farrak", 229: "Blackrock Spire",
        230: "Blackrock Depths", 249: "Onyxia's Lair", 289: "Scholomance", 329: "Stratholme", 349: "Maraudon", 389: "Ragefire Chasm", 429: "Dire Maul"}
MAPS.update(RAIDS); MAPS.update({30: "Dun Baldar", 489: "Silverwing Grove"})
MC, BWL, ZG, AQ20, AQ40, NAX, BRS, BRD = "Molten Core", "Blackwing Lair", "Zul'Gurub", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj", "Naxxramas", "Blackrock Spire", "Blackrock Depths"
HAND = {}
def hand(place, *names):
    for n in names: HAND[n] = place
hand("Plaguewood", "Gish the Unmoving")   # (grey on the grey chapel, you could not see him)
hand(MC, "Ragnaros", "Majordomo Executus", "Baron Geddon", "Garr", "Gehennas", "Golemagg the Incinerator", "Lucifron", "Magmadar", "Shazzrah", "Sulfuron Harbinger")
hand(BWL, "Nefarian", "Lord Victor Nefarius", "Chromaggus", "Ebonroc", "Firemaw", "Flamegor", "Broodlord Lashlayer", "Razorgore the Untamed", "Vaelastrasz the Corrupt")
hand(ZG, "Hakkar", "Gahz'ranka", "Gri'lek", "Hazza'rah", "Renataki", "Wushoolay", "Ohgan", "Bloodlord Mandokir", "Jin'do the Hexxer", "High Priest Thekal", "High Priest Venoxis", "High Priestess Arlokk", "High Priestess Jeklik", "High Priestess Mar'li", "Swift Razzashi Raptor", "Swift Zulian Tiger")
hand(AQ20, "Ayamiss the Hunter", "Buru the Gorger", "General Rajaxx", "Kurinnaxx", "Moam", "Ossirian the Unscarred", "Qiraji Lieutenant General", "Lieutenant General Nokhor", "Massive Infernal")
hand(AQ40, "C'Thun", "Eye of C'Thun", "The Master's Eye", "Ouro", "Viscidus", "Vem", "Lord Kri", "Princess Yauj", "Princess Huhuran", "The Prophet Skeram", "Battleguard Sartura", "Fankriss the Unyielding", "Emperor Vek'lor", "Emperor Vek'nilash", "Arygos", "Caelestrasz", "Merithra of the Dream",
     "Black Qiraji Battle Tank", "Blue Qiraji Battle Tank", "Red Qiraji Battle Tank", "Yellow Qiraji Battle Tank", "Green Qiraji Battle Tank")
hand(NAX, "Kel'Thuzad", "Anub'Rekhan", "Atiesh", "Feugen", "Stalagg", "Thaddius", "Gluth", "Gothik the Harvester", "Grand Widow Faerlina", "Grobbulus", "Heigan the Unclean", "Highlord Mograine", "Instructor Razuvious", "Lady Blaumeux", "Loatheb", "Maexxna", "Noth the Plaguebringer",
     "Patchwerk", "Sapphiron", "Sir Zeliek", "Thane Korth'azz", "Spirit of Blaumeux", "Spirit of Korth'azz", "Spirit of Mograine", "Spirit of Zeliek", "Dreadlord Malganis")
hand(BRS, "Lord Valthalak", "Warchief Rend Blackhand", "Christmas Warchief Rend Blackhand", "General Drakkisath", "The Beast", "Pyroguard Emberseer", "Crystal Fang", "Urok Doomhowl", "Bannok Grimaxe", "Ghok Bashguud", "Jed Runewatcher", "Quartermaster Zigris", "Spirestone Battle Lord", "Spirestone Lord Magus", "Spirestone Butcher", "Burning Felguard", "Scarshield Quartermaster")
hand(BRD, "Lord Roccor", "Panzor the Invincible", "Warder Stilgiss", "Verek", "Pyromancer Loregrain")
hand("Onyxia's Lair", "Onyxia", "Lady Onyxia")
hand("Dun Baldar", "Ivus the Forest Lord", "Lokholar the Ice Lord", "Frostwolf Howler", "Black War Ram", "Black War Wolf")
hand("Silverwing Grove", "Black War Tiger", "Black War Raptor")
hand("Dire Maul", "Mushgog", "Skarr the Unbreakable", "The Razza", "Dreadsteed")
hand("Stratholme", "Skul", "Stonespine", "Timmy the Cruel", "Hearthsinger Forresten")
hand("Shadowfang Keep", "Deathsworn Captain"); hand("Maraudon", "Meshlok the Harvester")
hand("Scarlet Monastery", "Azshir the Sleepless", "Fallen Champion", "Ironspine"); hand("Zul'Farrak", "Dustwraith", "Sandarr Dunereaver", "Zerillis")
hand("The Temple of Atal'Hakkar", "Veyzhak the Cannibal"); hand("Gnomeregan", "Dark Iron Ambassador")
hand("Razorfen Kraul", "Blind Hunter", "Earthcaller Halmgar", "Razorfen Spearhide")
hand("Silithus", "Baron Kazum", "High Marshal Whirlaxis", "Lord Skwol", "Prince Skaldrenox", "Prince Thunderaan", "Duke Landressar", "Colossus of Ashi", "Colossus of Regal", "Colossus of Zora", "Emissary Roman'khan", "Sandworm")
hand("Moonglade", "Omen", "Malfurion Stormrage", "Eranikus the Redeemed", "Eranikus, Tyrant of the Dream", "Dream Fog")
hand("Tanaris", "Anachronos the Ancient", "Soul of Tanaris"); hand("Karazhan", "Medivh"); hand("Duskwood", "Emeriss", "Twilight Corrupter"); hand("Ashenvale", "Lethon", "Shade of Taerar")
hand("The Hinterlands", "Taerar"); hand("Feralas", "Ysondre", "Jade"); hand("Darnassus", "Fandral Staghelm", "Tyrande", "Priestess of Elune"); hand("Undercity", "The Banshee Queen")
hand("Loch Modan", "Nessy"); hand("City of Dalaran", "Rhonin"); hand("Orgrimmar", "Black War Kodo"); hand("Stormwind City", "Black War Steed")
hand("Eastern Plaguelands", "Bone Witch", "Lumbering Horror", "Spirit of the Damned", "Baron Bloodbane", "Duke Ragereaver", "Death Knight Soulbearer")
hand("Azshara", "Maws", "Felendor the Accuser"); hand("Winterspring", "Berylgos"); hand("Deadwind Pass", "Gash'nak the Cannibal", "Rezrelek", "Tatterhide", "Ushalac the Gloomdweller"); hand("Feralas", "Sleeping Dragon")
hand("Swamp of Sorrows", "Dreamwatcher Forktongue"); hand("Desolace", "Kelemis the Lifeless", "Staggon"); hand("Alterac Mountains", "Dreadwhisper"); hand("Stranglethorn Vale", "Tepolar"); hand("Thousand Needles", "Scillia Daggerquil")
hand("Arathi Highlands", "Yor"); hand("Badlands", "Wep"); hand("Elwynn Forest", "The Wanderer")
SET = {"Lunar Festival": "Moonglade", "Hallow's End": "Tirisfal Glades", "Feast of Winter Veil": "Dun Morogh", "Love is in the Air": "Stormwind City", "Children's Week": "Orgrimmar", "Midsummer Fire Festival": "The Barrens"}

place = json.load(open(places)); known = {p["name"] for p in place}
spots = [(p["name"], p["map"], p["at"][0], p["at"][1], p["zone"], p["chunks"]) for p in place if p.get("at")]
zones = {p["zone"] for p in place}
screen = set(re.findall(r'^  \["([^"]+)"\] = \{ \d+, [01] \},', open(os.path.join(addon, "ArcadeArtFix.lua"), encoding="utf-8").read().split("ARCADE_PLACE_FILE = {")[1], re.M))
ui = {}
for r in C("UiMapAssignment"):
    if int(r["OrderIndex"]) == 0 and int(r["AreaID"]): ui.setdefault(int(r["AreaID"]), (int(r["MapID"]), *(float(r["Region_%d" % i]) for i in (0, 1, 3, 4))))
def nearest(m, x, y):
    best = None
    for n, pm, px, py, z, k in spots:
        if pm != m: continue
        d = math.hypot(px - x, py - y) + (250 if n in zones else 0)   # (a spot of its own before the zone's wide view)
        if not best or d < best[0]: best = (d, n, z)
    if not best: return None
    if best[0] > 900 and best[2] in known: return best[2]
    return best[1]
ent, byname = {}, collections.defaultdict(list)
for e, n in rows("creature_template", ["Entry", "Name"]): ent[n.strip()] = ent.get(n.strip(), []) + [int(e)]
at = collections.defaultdict(list)
for i, m, x, y in rows("creature", ["id", "map", "position_x", "position_y"]): at[int(i)].append((int(m), float(x), float(y)))
for i, e in rows("creature_spawn_entry", ["guid", "entry"]): pass
def where(l):
    """the place most of these spawns stand at"""
    c = collections.Counter()
    for m, x, y in l[:60]:
        p = MAPS.get(m) if m in MAPS else nearest(m, x, y)
        if p: c[p] += 1
    return c.most_common(1)[0][0] if c else None
forever = {}
for l in open(npcs, encoding="utf-8"):
    p = l.rstrip("\n").split("\t")
    if len(p) < 6 or not p[5]: continue
    pts = []
    for part in p[5].split("|"):
        z, _, co = part.partition(":")
        if not z.isdigit() or int(z) not in ui: continue
        m, x0, y0, x1, y1 = ui[int(z)]
        for xy in co.split(";"):
            try: a, b = map(float, xy.split(","))
            except ValueError: continue
            if a > 0: pts.append((m, x1 - b / 100 * (x1 - x0), y1 - a / 100 * (y1 - y0)))
    if pts: forever.setdefault(p[1].strip(), []).extend(pts)
out, how, lost = {}, collections.Counter(), []
for r in csv.DictReader(open(cards, encoding="utf-8"), delimiter="\t", quoting=csv.QUOTE_NONE):
    if r["kind"] != "2": continue
    n, d = r["name"], r["dun"]
    if d in screen or (d in known and not d.startswith("Field")): how["its set"] += 1; continue
    base = re.sub(r"^Witness: ", "", n)
    p, w = HAND.get(base), "by hand"
    if not p and base in forever: p, w = where(forever[base]), "WoW Forever spawn"
    if not p: p, w = where([s for e in ent.get(base, []) for s in at.get(e, [])]), "classic spawn"
    if not p and d.startswith("Field Guide: ") and d[13:] in known: p, w = d[13:], "its zone"
    if not p and d.startswith("Field Guide: "):   # (a new zone with no card of its own name: one of its places, by the creature's name)
        l = sorted(e["name"] for e in place if e["zone"] == d[13:] and e.get("chunks"))
        if l: p, w = l[sum(map(ord, base)) % len(l)], "its zone"
    if not p and d in SET: p, w = SET[d], "its holiday"
    if p and p not in known and p not in screen and p not in RAIDS.values(): lost.append((n, "no picture: " + p)); continue
    if not p: lost.append((n, d or r["text"])); continue
    out[n] = p; how[w] += 1
scr = {r["ID"]: r for r in C("LoadingScreens")}; mp = {int(r["ID"]): r for r in C("Map")}
L = ["-- GENERATED by tools/arcade/homes.py: do not edit by hand.",
     "-- Where each creature card lives: the picture behind its model is that place's own (a place card's painting, or a",
     "-- dungeon's or raid's loading screen). A creature whose set is a dungeon isn't listed: it stands in that dungeon.",
     "local _, RG = ...", "-- raids and battlegrounds with no place card -> { loading screen file, 1 if wide }", "RG.ARCADE_HOME_FILE = {"]
for m, n in sorted(RAIDS.items(), key=lambda e: e[1]):
    s = scr.get(mp[m]["LoadingScreenID"]) if m in mp else None
    if not s: print("no loading screen for", n); continue
    f = [(int(s[k]), w) for k, w in (("NarrowScreenFileDataID", 0), ("WideScreenFileDataID", 1), ("WideScreen169FileDataID", 1), ("MainImageFileDataID", 1)) if int(s[k])]
    if f: L.append('  ["%s"] = { %d, %d },' % (n, *f[0]))
    else: print("empty loading screen for", n)
L += ["}", "RG.ARCADE_HOME = {"] + ['  ["%s"] = "%s",' % (a.replace('"', '\\"'), b) for a, b in sorted(out.items())] + ["}"]
open(os.path.join(addon, "ArcadeHomes.lua"), "w", newline="\n", encoding="utf-8").write("\n".join(L) + "\n")
print(dict(how)); print(len(out), "homes over", len(set(out.values())), "places;", len(lost), "without:", lost)
