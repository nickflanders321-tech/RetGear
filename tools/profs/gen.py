#!/usr/bin/env python3
"""Build Professions/Generated.lua: the data the Professions tab uses to count materials
and to send you somewhere (double-click a place and the arrow takes you there).

  RG.RECIPES[craft name]  = { s = spell, i = item made, y = how many per craft, r = { {itemID, count}, ... }, c = { yellow, grey },
                              p = profession, l = skill to learn it, t = trainer's fee (copper), tl = level the trainer wants,
                              v = what a vendor pays for one of what it makes (copper) }
                            (c: the skill where it turns yellow and grey, from WoW Forever's tables, with --wago; with --wago
                            it also holds every recipe of the crafting professions that something teaches)
  RG.PROF_TRAINER_SPOTS[profession] = { {uiMapID, x, y, label, faction, highest skill taught}, ... }
  RG.RECIPE_SRC[craft name] = { item = recipe item, rank = skill to learn, price = vendor price, lim = limited stock,
                               v = { vendor spots, faction "A"/"H"/"AH" last }, d = { drop spots, chance last }, q = { quest ids } }
                            for every craft in Professions/*.lua plans, plus the recipes for crafted
                            reagents (bars, bolts, elixirs, ...)
  RG.MAT_INFO[itemID]     = { name, kind, p = vendor price per item (copper), b = sold in bundles of }   kind: vendor, herb, ore, stone, gem, cloth,
                            leather, meat, fish, elemental, enchant, crafted, drop
  RG.MAT_SPOTS[itemID]    = { {uiMapID, x, y, label, lvl, score}, ... }   mobs that drop it (Horde-safe,
                            not in dungeons, not elite), best first
  RG.MAT_VENDORS[itemID]  = { {uiMapID, x, y, label, faction}, ... }   vendors that sell it (both factions)
  RG.MAT_NODES[itemID]    = { node name, ... }               herb or ore nodes it comes from
  RG.GATHER_SPOTS[node]   = { {uiMapID, x, y, label}, ... }   the densest clusters of that herb/vein
  RG.SKIN_SPOTS           = { {uiMapID, x, y, label, lvl}, ... }  skinnable beasts by level
  RG.FISH_SPOTS[uiMapID]  = { x, y, label }                  fishing pools, when the zone has them
  RG.PROF_TRAINERS[name]  = { uiMapID, x, y, label }        every trainer named in the plans
  RG.ZONE_MAPS[zone name] = uiMapID

Inputs: the cMaNGOS classic DB (recipes, loot tables, vendors), QuestieDB's merged Forever data
(NPC and object spawns in Forever's map coordinates, levels, factions) and NodeData.lua.

Usage:
  lua5.1 tools/waypoints/dump.lua $C/foreverNpcDB.lua /tmp/npcs.tsv
  lua5.1 tools/nodes/dump.lua $C/foreverObjectDB.lua /tmp/objects.tsv     (all objects)
  lua5.1 tools/profs/items_dump.lua $C /tmp/items.tsv
  python3 tools/profs/gen.py /tmp/classic.sql /tmp/forever_gear.json /tmp/qdb /tmp/npcs.tsv /tmp/objects.tsv . /tmp/items.tsv
"""
import json, math, os, re, sys, glob
from collections import defaultdict

W_RANK, W_COL, W_SELL = {}, {}, {}
WAGO = None   # --wago <dir>: WoW Forever's own crafting tables (the data/wago branch): Forever's reagents win over Classic's
if '--wago' in sys.argv:
    k = sys.argv.index('--wago'); WAGO = sys.argv[k + 1].rstrip('/') + '/'; del sys.argv[k:k + 2]
sql_path, gear_json, qdb, npcs_tsv, objs_tsv, addon = sys.argv[1:7]
fitems_tsv = sys.argv[7] if len(sys.argv) > 7 else None   # Forever item names (tools/profs/items_dump.lua)
qdb = qdb.rstrip('/') + '/'

# ---------------------------------------------------------------------------
# SQL
# ---------------------------------------------------------------------------
print("reading SQL...", file=sys.stderr)
sql = open(sql_path, encoding="utf-8", errors="replace").read()
def columns(table):
    m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % table, sql, re.S)
    return re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
def rows(table):
    cols = columns(table)
    out = []
    for m in re.finditer(r"INSERT INTO `%s` VALUES " % table, sql):
        i, n = m.end(), len(sql)
        while i < n and sql[i] == '(':
            i += 1
            row, cur, inq = [], [], False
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
            out.append(dict(zip(cols, row)))
            if sql[i] == ',': i += 1
            else: break
    return out

items = {int(r["entry"]): r for r in rows("item_template")}
spells = rows("spell_template")
creatures = {int(r["Entry"]): r for r in rows("creature_template")}
cloot, rloot, sloot, vend = rows("creature_loot_template"), rows("reference_loot_template"), rows("skinning_loot_template"), rows("npc_vendor")
try: trainer_rows_direct = rows("npc_trainer")
except Exception: trainer_rows_direct = []
try: rows_tmpl = rows("npc_trainer_template")
except Exception: rows_tmpl = []
trainer_rows = trainer_rows_direct + rows_tmpl
try: quest_rows = rows("quest_template")
except Exception: quest_rows = []
gobj = {int(r["entry"]): r for r in rows("gameobject_template")}
try: gloot = rows("gameobject_loot_template")
except Exception: gloot = []
try: floot = rows("fishing_loot_template")
except Exception: floot = []
del sql
print("items %d spells %d creatures %d" % (len(items), len(spells), len(creatures)), file=sys.stderr)

# ---------------------------------------------------------------------------
# Forever data (QuestieDB): NPC levels/factions, spawns, zones
# ---------------------------------------------------------------------------
def _sorted_pairs(kv):
    """Dicts from the Lua dumps come in random order; sort keys (numbers first) so every run picks the same spawn."""
    def k(x):
        s = x[0]
        return (0, int(s), '') if s.lstrip('-').isdigit() else (1, 0, s)
    return dict(sorted(kv, key=k))
FN = json.load(open(gear_json), object_pairs_hook=_sorted_pairs)["npcs"]
ui = {int(a): int(b) for a, b in re.findall(r'\[(\d+)\]\s*=\s*(\d+)', open(qdb + 'support/Forever/Zones/areaIdToUiMapId.lua').read())}
DUNGEON_AREAS = set()
for m in re.finditer(r'\[(\d+)\] = \{"([^"]+)",(?:\{([\d,]*)\}|nil)', open(qdb + "support/Forever/Zones/dungeons.lua", encoding="utf-8").read()):
    DUNGEON_AREAS.add(int(m.group(1)))
    for a in (m.group(3) or "").split(","):
        if a: DUNGEON_AREAS.add(int(a))
AREA = {1: "Dun Morogh", 3: "Badlands", 4: "Blasted Lands", 8: "Swamp of Sorrows", 10: "Duskwood", 11: "Wetlands", 12: "Elwynn Forest",
  14: "Durotar", 15: "Dustwallow Marsh", 16: "Azshara", 17: "The Barrens", 28: "Western Plaguelands", 33: "Stranglethorn Vale",
  36: "Alterac Mountains", 38: "Loch Modan", 40: "Westfall", 41: "Deadwind Pass", 44: "Redridge Mountains", 45: "Arathi Highlands",
  46: "Burning Steppes", 47: "The Hinterlands", 51: "Searing Gorge", 85: "Tirisfal Glades", 130: "Silverpine Forest",
  139: "Eastern Plaguelands", 141: "Teldrassil", 148: "Darkshore", 215: "Mulgore", 267: "Hillsbrad Foothills", 331: "Ashenvale",
  357: "Feralas", 361: "Felwood", 400: "Thousand Needles", 405: "Desolace", 406: "Stonetalon Mountains", 440: "Tanaris",
  490: "Un'Goro Crater", 493: "Moonglade", 618: "Winterspring", 1377: "Silithus", 1497: "Undercity", 1519: "Stormwind City",
  1537: "Ironforge", 1637: "Orgrimmar", 1638: "Thunder Bluff", 1657: "Darnassus"}
# Forever zones the table above doesn't know: name them from QuestieDB's zone enum
for m in re.finditer(r'^\s*([A-Z_0-9]+)\s*=\s*(\d+),', open(qdb + 'src/corrections/enum/zones.lua').read(), re.M):
    a = int(m.group(2))
    if a not in AREA and a in ui and a not in DUNGEON_AREAS:
        AREA[a] = m.group(1).replace("_", " ").title().replace("'S", "'s")
MAPNAME = {}
for a, nm in AREA.items():
    if a in ui and ui[a] not in MAPNAME: MAPNAME[ui[a]] = nm
ALLIANCE_ZONES = {1, 12, 38, 40, 141, 148, 1519, 1537, 1657, 44, 10}  # where the Horde rarely goes to farm

npc_spawns, npc_name = {}, {}
for line in open(npcs_tsv, encoding="utf-8"):
    nid, name, friend, flags, sub, spawns = line.rstrip("\n").split("\t")
    nid = int(nid)
    npc_name[nid] = name
    sp = {}
    if spawns:
        for part in spawns.split("|"):
            z, pts = part.split(":")
            sp.setdefault(int(z), []).extend(tuple(map(float, p.split(","))) for p in pts.split(";") if p)
    npc_spawns[nid] = (sp, friend, sub, int(flags or 0))

def centre(pts):
    """The point with the most other points within 8 map units."""
    best, bc = None, -1
    for p in pts:
        c = sum(1 for q in pts if (p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 <= 64)
        if c > bc: best, bc = p, c
    return best, bc

def r1(v): return round(v, 1)
def lua_str(s): return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'

# ---------------------------------------------------------------------------
# Recipes: every craft in the plans, and recipes for crafted reagents
# ---------------------------------------------------------------------------
plan_crafts = set()
plan_text = {}
trainer_names = set()
trainer_ctx = {}
for p in glob.glob(os.path.join(addon, "Professions", "*.lua")):
    if p.endswith("Generated.lua"): continue
    src = open(p, encoding="utf-8").read()
    for c, txt in re.findall(r'craft = "([^"]+)"[^\n]*?mats = "([^"]*)"', src):
        plan_text.setdefault(c.split(",")[0].split(" or ")[0].strip(), txt)
    for c in re.findall(r'craft = "([^"]+)"', src):
        for part in re.split(r",\s*|\s+or\s+", c):
            if part.strip(): plan_crafts.add(part.strip())
    for tm in re.finditer(r'\w\.train[A]? = \{(.*?)^\}', src, re.S | re.M):
        tm = tm
        for nm, ctx in re.findall(r"([A-Z][A-Za-z'\.]+(?: [A-Z][A-Za-z'\.]+){0,3}) \(([^)]*)", tm.group(1)):
            trainer_names.add(nm); trainer_ctx[nm] = ctx
        for nm in re.findall(r'"([A-Z][A-Za-z\']+(?: [A-Z][A-Za-z\']+){0,2}) (?:in|at) ', tm.group(1)):
            trainer_names.add(nm)
by_name = defaultdict(list)
made_by = {}
for s in spells:
    reag = [(int(s["Reagent%d" % k]), int(s["ReagentCount%d" % k])) for k in range(1, 9) if int(s["Reagent%d" % k] or 0) > 0]
    if not reag: continue
    eff = int(s["Effect1"])
    if eff not in (24, 53, 157): continue
    made = int(s["EffectItemType1"] or 0)
    y = int(s["EffectBasePoints1"]) + int(s["EffectBaseDice1"] or 0) if eff == 24 else 0
    rec = {"s": int(s["Id"]), "i": made, "y": max(1, y), "r": reag, "name": s["SpellName"]}
    by_name[s["SpellName"].lower()].append(rec)
    if eff == 24 and made and made not in made_by: made_by[made] = rec
RECIPES = {}
def resolve(name):
    lst = by_name.get(name.lower())
    if not lst:
        # item name differs from the spell name (e.g. "Smelt Copper" makes "Copper Bar")
        for iid, it in items.items():
            if it["name"].lower() == name.lower() and iid in made_by: return made_by[iid]
        return None
    return sorted(lst, key=lambda r: (-len(r["r"]), r["s"]))[0]
missing = []
item_by_name = {}
for iid, it in items.items(): item_by_name.setdefault(it["name"].lower(), iid)
FOREVER_ITEMS = {}
if fitems_tsv:
    for line in open(fitems_tsv, encoding="utf-8"):
        a, nm = line.rstrip("\n").split("\t", 1)
        FOREVER_ITEMS[int(a)] = nm
        item_by_name.setdefault(nm.lower(), int(a))
def from_text(c):
    """Forever-only recipes: read the reagents from the guide's text ("2 Linen Cloth, 1 Coarse Thread each")."""
    txt = plan_text.get(c)
    if not txt: return None
    txt = re.split(r"\(| or |;", txt)[0]
    reag = []
    for cnt, nm in re.findall(r"(\d+)\s+([A-Z][A-Za-z' :-]+?)(?=,| each|\.|$)", txt):
        iid = item_by_name.get(nm.strip().lower())
        if iid: reag.append((iid, int(cnt)))
    if not reag: return None
    return {"s": 0, "i": item_by_name.get(c.lower(), 0), "y": 1, "r": reag, "name": c, "guide": True}
for c in sorted(plan_crafts):
    r = resolve(c) or from_text(c)
    if r: RECIPES[c] = r
    else: missing.append(c)
# crafted reagents, all the way down (bronze bars -> copper and tin bars; bolts, elixirs, oils, rods)
todo = list(RECIPES)
while todo:
    c = todo.pop()
    for iid, _ in RECIPES[c]["r"]:
        if iid in made_by:
            rec = made_by[iid]
            nm = items[iid]["name"] if iid in items else rec["name"]
            if nm not in RECIPES: RECIPES[nm] = rec; todo.append(nm)
# WoW Forever changed many recipes (an Empty Vial in every early elixir, new reagents, other counts): with the game's
# own tables, every recipe takes Forever's reagents, item made and yield; guide-text recipes get the real ones too
if WAGO:
    import csv as _csv, gzip as _gz
    def _w(name):
        p = WAGO + name + '.csv.gz'
        return _csv.DictReader(_gz.open(p, 'rt', encoding='utf-8') if os.path.exists(p) else open(WAGO + name + '.csv', encoding='utf-8'))
    PROF_LINES = {171, 164, 333, 202, 165, 197, 185, 129, 186}
    w_names = {int(r['ID']): r['Name_lang'] for r in _w('SpellName')}
    w_reag = {}
    for r in _w('SpellReagents'):
        rs = [(int(r['Reagent_%d' % k]), int(r['ReagentCount_%d' % k])) for k in range(8) if int(r['Reagent_%d' % k] or 0) > 0 and int(r['ReagentCount_%d' % k] or 0) > 0]
        if rs: w_reag[int(r['SpellID'])] = rs
    w_made = {}
    for r in _w('SpellEffect'):
        if r['Effect'] == '24' and int(r['EffectItemType'] or 0):
            pts = r.get('EffectBasePointsF') or r.get('EffectBasePoints') or '1'
            try: y = max(1, int(round(float(pts))))
            except ValueError: y = 1
            w_made.setdefault(int(r['SpellID']), (int(r['EffectItemType']), y))
    w_by_name = {}
    W_COL = {}   # spell -> (skill where it turns yellow, skill where it turns grey)
    # the skill a recipe item needs in WoW Forever (many high-end patterns need 20-45 points less than in Classic)
    W_RANK, W_SELL = {}, {}
    for r in _w('ItemSparse'):
        if int(r.get('RequiredSkillRank') or 0) > 0: W_RANK[int(r['ID'])] = int(r['RequiredSkillRank'])
        if int(r.get('SellPrice') or 0) > 0: W_SELL[int(r['ID'])] = int(r['SellPrice'])
    for r in _w('SkillLineAbility'):
        if int(r['SkillLine']) in PROF_LINES:
            sp = int(r['Spell']); nm = w_names.get(sp)
            if int(r['TrivialSkillLineRankHigh'] or 0) > 0: W_COL.setdefault(sp, (int(r['TrivialSkillLineRankLow'] or 0), int(r['TrivialSkillLineRankHigh'])))
            if nm and sp in w_reag and int(r['TrivialSkillLineRankHigh'] or 0) > 0: w_by_name.setdefault(nm.lower(), sp)
    changed = 0
    for nm, rec in list(RECIPES.items()):
        sp = rec["s"] if rec["s"] in w_reag else w_by_name.get(nm.lower()) or w_by_name.get(("smelt " + nm).lower())
        if not sp: continue
        new = {"s": sp, "i": w_made.get(sp, (rec["i"], 1))[0] or rec["i"], "y": w_made.get(sp, (0, rec["y"]))[1] if sp in w_made else rec["y"], "r": w_reag[sp], "name": nm}
        if sorted(new["r"]) != sorted(rec["r"]) or new["s"] != rec["s"]: changed += 1
        RECIPES[nm] = new
    for c in list(missing):
        sp = w_by_name.get(c.lower())
        if sp:
            RECIPES[c] = {"s": sp, "i": w_made.get(sp, (0, 1))[0], "y": w_made.get(sp, (0, 1))[1], "r": w_reag[sp], "name": c}
            missing.remove(c); changed += 1
    print("WoW Forever's tables: %d recipes take other reagents than Classic's" % changed, file=sys.stderr)
print("recipes %d, not found: %s" % (len(RECIPES), ", ".join(missing)), file=sys.stderr)

# the materials of the plans' own recipes (these get farming spots; the rest only what they are and who sells them)
plan_mats = set()
for r in RECIPES.values():
    for iid, _ in r["r"]: plan_mats.add(iid)

# ---------------------------------------------------------------------------
# Trainers: what each teaches, for how much, from what skill and level (cMaNGOS npc_trainer, and the templates
# creatures point at)
# ---------------------------------------------------------------------------
spell_by_id = {int(x["Id"]): x for x in spells}
def taught(sid):
    sp = spell_by_id.get(sid)
    if sp and int(sp["Effect1"]) == 36: return int(sp.get("EffectTriggerSpell1") or 0)
    return 0
trainer_taught = set()
TRAIN = {}                         # craft spell -> (fee, skill, level): the cheapest way a trainer teaches it
teaches_by = defaultdict(set)      # creature -> craft spells it teaches
tmpl_rows = defaultdict(list)
try:
    for row in rows_tmpl: tmpl_rows[int(row["entry"])].append(row)
except NameError: pass
def _train_row(row, who=None):
    t = int(row["spell"]); craft = taught(t) or t
    trainer_taught.add(t); trainer_taught.add(craft)
    fee, sk, lv = int(row.get("spellcost") or 0), int(row.get("reqskillvalue") or 0), int(row.get("reqlevel") or 0)
    old = TRAIN.get(craft)
    if not old or fee < old[0]: TRAIN[craft] = (fee, sk, lv)
    if who is not None: teaches_by[who].add(craft)
for row in trainer_rows_direct: _train_row(row, int(row["entry"]))
for cid, c in creatures.items():
    tid = int(c.get("TrainerTemplateId") or 0)
    for row in tmpl_rows.get(tid, []): _train_row(row, cid)
for rl in tmpl_rows.values():
    for row in rl: _train_row(row)
# WoW Forever's own trainer recipes, which the Classic tables don't know (tools/profs/forever_trainers.json, by hand:
# Apothecary Renferrel's Discolored Healing Potions). They count as trainer recipes, and only their own trainers teach
# them: those go to RG.RECIPE_TRAINERS, not to the profession's trainer list (a profession trainer doesn't teach them).
FOREVER_TRAINERS = {}              # craft spell -> [(map, point, label, faction)]
_ft = os.path.join(os.path.dirname(os.path.abspath(__file__)), "forever_trainers.json")
for e in json.load(open(_ft, encoding="utf-8"))["recipes"]:
    sp = int(e["spell"])
    trainer_taught.add(sp)
    old = TRAIN.get(sp)
    if not old or e["fee"] < old[0]: TRAIN[sp] = (int(e["fee"]), int(e["skill"]), int(e.get("level") or 0))
    spots = []
    for nid in e["trainers"]:
        s = npc_spawns.get(nid)
        if not s or nid not in npc_name:
            print("forever_trainers.json: NPC %d (%s) has no spawn in QuestieDB's Forever data" % (nid, e["name"]), file=sys.stderr)
            continue
        fac = "AH" if s[1] in ("AH", "") else s[1]
        for z, pts in sorted(s[0].items()):
            if z in ui and z not in DUNGEON_AREAS:
                spots.append((ui[z], pts[0], "%s (%s)" % (npc_name[nid], AREA.get(z, "?")), fac))
                break
    FOREVER_TRAINERS[sp] = spots
recipe_items = defaultdict(list)   # craft spell -> recipe items
for iid, it in items.items():
    if int(it["class"]) != 9: continue
    for k in (1, 2):
        sid = taught(int(it.get("spellid_%d" % k) or 0))
        if sid: recipe_items[sid].append(iid)

# ---------------------------------------------------------------------------
# Every recipe of the crafting professions you can get (a trainer teaches it, an item does, or you know it from the
# start), so the add-on can pick the cheapest at each skill: p = profession, l = skill to learn it, t = the trainer's
# fee, tl = the level the trainer wants (with --wago: WoW Forever's own recipes and colours)
# ---------------------------------------------------------------------------
CRAFT_LINES = {171: "Alchemy", 164: "Blacksmithing", 333: "Enchanting", 202: "Engineering", 165: "Leatherworking",
               197: "Tailoring", 185: "Cooking", 129: "First Aid", 186: "Mining"}
PROF_OF, LEARN = {}, {}            # spell -> profession, skill to learn it
added = 0
if WAGO:
    for r in _w('SkillLineAbility'):
        sl = int(r['SkillLine'])
        if sl not in CRAFT_LINES: continue
        sp = int(r['Spell'])
        PROF_OF.setdefault(sp, CRAFT_LINES[sl])
        LEARN.setdefault(sp, int(r['MinSkillLineRank'] or 0))
        hi = int(r['TrivialSkillLineRankHigh'] or 0)
        if sl == 186 or hi <= 0 or sp not in w_reag or LEARN[sp] > 300: continue
        nm = w_names.get(sp)
        if not nm or nm in RECIPES: continue
        auto = r['AcquireMethod'] == '1'
        if not (sp in TRAIN or recipe_items.get(sp) or auto): continue   # (nothing teaches it: not in the game)
        made, y = w_made.get(sp, (0, 1))
        RECIPES[nm] = {"s": sp, "i": made, "y": y, "r": w_reag[sp], "name": nm}
        added += 1
print("every recipe you can get: %d more" % added, file=sys.stderr)
PROF_TRAINERS_ALL = defaultdict(list)   # profession -> trainers: (map, point, label, faction, highest skill they teach for)
for cid, crafts in teaches_by.items():
    profs = defaultdict(int)
    for cs in crafts:
        p = PROF_OF.get(cs)
        if p: profs[p] = max(profs[p], TRAIN.get(cs, (0, 0, 0))[1])
    sp = npc_spawns.get(cid)
    if not profs or not sp or cid not in npc_name: continue
    fac = "AH" if sp[1] in ("AH", "") else sp[1]
    for z, pts in sp[0].items():
        if z not in ui or z in DUNGEON_AREAS: continue
        for p, top in profs.items():
            PROF_TRAINERS_ALL[p].append((ui[z], pts[0], "%s (%s)" % (npc_name[cid], AREA.get(z, "?")), fac, top))
        break
# WoW Forever's own trainers (the junior trainers in the starting zones, "Kagil <Junior Skinning Trainer>") aren't in
# the Classic tables: every NPC whose title names a profession's trainer counts, for learning the profession at least
ALL_PROFS = ("Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring", "Cooking", "First Aid",
             "Mining", "Herbalism", "Skinning", "Fishing")
seen_tr = {(p, o[2].split(" (")[0]) for p, l in PROF_TRAINERS_ALL.items() for o in l}
for nid, (sp, friend, sub, flags) in sorted(npc_spawns.items()):
    m = re.match(r"^(Junior |Journeyman |Expert |Artisan |Master )?(.+?) Trainer$", sub or "")
    if not m or m.group(2) not in ALL_PROFS: continue
    p, nm = m.group(2), npc_name.get(nid)
    if not nm or (p, nm) in seen_tr: continue
    fac = "AH" if friend in ("AH", "") else friend
    top = 75 if m.group(1) == "Junior " else 300
    for z, pts in sp.items():
        if z not in ui or z in DUNGEON_AREAS: continue
        PROF_TRAINERS_ALL[p].append((ui[z], pts[0], "%s (%s)" % (nm, AREA.get(z, "?")), fac, top))
        seen_tr.add((p, nm))
        break
for p in PROF_TRAINERS_ALL: PROF_TRAINERS_ALL[p].sort(key=lambda o: (o[2], o[0]))

mats = set()
for r in RECIPES.values():
    for iid, _ in r["r"]: mats.add(iid)

# ---------------------------------------------------------------------------
# Where materials come from
# ---------------------------------------------------------------------------
herb_names = [n.replace("\\'", "'") for n, _ in re.findall(r'\{ "([^"]+)", (\d+) \}', open(os.path.join(addon, "NodeData.lua"), encoding="utf-8").read().split("RG.HERB_TYPES = {")[1].split("\n}\n")[0])]
ore_nodes = [n.replace("\\'", "'") for n, _ in re.findall(r'\{ "([^"]+)", (\d+) \}', open(os.path.join(addon, "NodeData.lua"), encoding="utf-8").read().split("RG.NODE_ORES = {")[1].split("\n}\n")[0])]
node_items = defaultdict(list)    # item -> node names
gobj_by_loot = defaultdict(list)
for e, g in gobj.items():
    nm = g["name"]
    if nm in ore_nodes or nm in herb_names:
        lid = int(g.get("data1") or 0)
        gobj_by_loot[lid].append(nm)
for row in gloot:
    for nm in gobj_by_loot.get(int(row["entry"]), []):
        iid = int(row["item"])
        if int(row["mincountOrRef"]) > 0 and nm not in node_items[iid]: node_items[iid].append(nm)
for nm in herb_names:                       # herb item named like its plant
    for iid, it in items.items():
        if it["name"] == nm and nm not in node_items[iid]: node_items[iid].append(nm)
ORE_OF = {"Copper Ore": "Copper Vein", "Tin Ore": "Tin Vein", "Silver Ore": "Silver Vein", "Iron Ore": "Iron Deposit", "Gold Ore": "Gold Vein",
          "Mithril Ore": "Mithril Deposit", "Truesilver Ore": "Truesilver Deposit", "Thorium Ore": "Small Thorium Vein", "Dark Iron Ore": "Dark Iron Deposit",
          "Rough Stone": "Copper Vein", "Coarse Stone": "Tin Vein", "Heavy Stone": "Iron Deposit", "Solid Stone": "Mithril Deposit", "Dense Stone": "Small Thorium Vein",
          "Incendicite Ore": "Incendicite Mineral Vein", "Lesser Bloodstone Ore": "Lesser Bloodstone Deposit", "Indurium Ore": "Indurium Mineral Vein"}
for iid, it in items.items():
    if it["name"] in ORE_OF and ORE_OF[it["name"]] not in node_items[iid]: node_items[iid].append(ORE_OF[it["name"]])

# creature drops (resolving reference loot tables) and skinning
refs = defaultdict(list)
for row in rloot: refs[int(row["entry"])].append(row)
def expand(rowlist, chance=100.0, depth=0):
    for row in rowlist:
        ch = float(row["ChanceOrQuestChance"])
        mc = int(row["mincountOrRef"])
        if mc < 0:
            if depth < 3: yield from expand(refs.get(-mc, []), chance * (abs(ch) if ch else 100) / 100.0, depth + 1)
        else:
            yield int(row["item"]), chance * (abs(ch) if ch else 10) / 100.0
by_loot = defaultdict(list)
for row in cloot: by_loot[int(row["entry"])].append(row)
by_skin = defaultdict(list)
for row in sloot: by_skin[int(row["entry"])].append(row)
drop_of = defaultdict(dict)   # item -> creature -> chance
skin_of = defaultdict(dict)
for cid, c in creatures.items():
    lid = int(c["LootId"] or 0)
    if lid:
        for iid, ch in expand(by_loot.get(lid, [])):
            if iid in mats and ch >= 3: drop_of[iid][cid] = max(drop_of[iid].get(cid, 0), ch)
    sid = int(c["SkinningLootId"] or 0)
    if sid:
        for iid, ch in expand(by_skin.get(sid, [])):
            if iid in mats and ch >= 10: skin_of[iid][cid] = max(skin_of[iid].get(cid, 0), ch)

def mob_spots(cands, limit=8):
    """cands: {creature: chance} -> best farm spots (Horde-safe, outdoors, not elite)."""
    out = []
    for cid, ch in cands.items():
        n = FN.get(str(cid))
        sp = npc_spawns.get(cid)
        if not n or not sp: continue
        if (n.get("rank") or 0) not in (0,): continue
        # hostile ("") or neutral ("AH") mobs; not one faction's NPCs/guards, not vendors or quest givers
        if sp[1] in ("A", "H") or sp[3]: continue
        for z, pts in sp[0].items():
            if z in DUNGEON_AREAS or z not in ui or z in ALLIANCE_ZONES: continue
            if len(pts) < 4: continue
            p, cnt = centre(pts)
            lo, hi = n.get("minLevel") or 1, n.get("maxLevel") or 1
            score = ch * min(cnt, 20)
            lab = "%s (%s, level %s, %.0f%%)" % (npc_name.get(cid, n["name"]), AREA.get(z, "?"), lo if lo == hi else "%d-%d" % (lo, hi), min(ch, 100))
            out.append((score, ui[z], p, lab, hi))
    out.sort(key=lambda o: -o[0])
    seen, res = set(), []
    for o in out:
        key = (o[1], o[3].split(" (")[0])
        if key in seen: continue
        seen.add(key); res.append(o)
        if len(res) >= limit: break
    return res

# vendors
vendors_of = defaultdict(list)
for row in vend:
    if int(row.get("maxcount") or 0) != 0: continue
    vendors_of[int(row["item"])].append(int(row["entry"]))
CAPITAL_MAPS = {1454: 0, 1458: 0, 1456: 0, 1453: 0, 1455: 0, 1457: 0}   # the capitals first
def vendor_spots(iid, limit=10):
    """Vendors of both factions (the add-on keeps yours): (rank, map, point, label, faction "A"/"H"/"AH")."""
    out = []
    for vid in vendors_of.get(iid, []):
        sp = npc_spawns.get(vid)
        if not sp: continue
        fac = "AH" if sp[1] in ("AH", "") else sp[1]
        for z, pts in sp[0].items():
            if z not in ui or z in DUNGEON_AREAS: continue
            p = pts[0]
            out.append((CAPITAL_MAPS.get(ui[z], 1), ui[z], p, "%s%s (%s)" % (npc_name[vid], (" <" + sp[2] + ">") if sp[2] else "", AREA.get(z, "?")), fac))
    out.sort(key=lambda o: (o[0], o[3]))
    # (both factions get room: the first few of each)
    res, per = [], defaultdict(int)
    for o in out:
        k = "A" if o[4] == "A" else ("H" if o[4] == "H" else "AH")
        if per[k] >= max(1, limit // 2): continue
        per[k] += 1; res.append(o)
    return res

def kind_of(iid):
    it = items.get(iid)
    nm = it["name"] if it else ""
    if vendors_of.get(iid) and vendor_spots(iid, 1): return "vendor"
    if skin_of.get(iid): return "leather"          # skinned, even if a recipe can also make it
    if iid in made_by: return "crafted"
    if any(n in herb_names for n in node_items.get(iid, [])): return "herb"
    if nm.endswith(" Ore"): return "ore"
    if nm.endswith(" Stone"): return "stone"
    if node_items.get(iid): return "gem"
    if nm.lower().endswith("cloth"): return "cloth"
    if skin_of.get(iid) or nm.endswith("Leather") or nm.endswith("Hide") or "Scale" in nm: return "leather"
    if re.search(r"Dust|Essence|Shard|Crystal", nm) and it and int(it["class"]) == 7: return "enchant"
    if re.search(r"Elemental|Essence of|Heart of|Breath of|Core of|Globe of|Ichor", nm): return "elemental"
    if nm.startswith("Raw ") or "Fish" in nm or "Snapper" in nm or "Catfish" in nm: return "fish"
    if re.search(r"Meat|Flank|Egg|Leg|Wing|Steak|Chunk|Tail|Venison|Ribs|Tongue", nm): return "meat"
    return "drop"

# fish: the zones whose fishing loot has it (area -> zone)
fish_in = defaultdict(list)
by_area = defaultdict(list)
for row in floot: by_area[int(row["entry"])].append(row)
for a, rl in by_area.items():
    if a not in AREA or a in ALLIANCE_ZONES: continue
    got = defaultdict(float)
    for iid, ch in expand(rl): got[iid] = max(got[iid], ch)
    for iid, ch in got.items():
        if iid in mats and ch >= 5: fish_in[iid].append((ch, AREA[a]))
MAT_FISH = {iid: [z for _, z in sorted(v, key=lambda t: -t[0])][:3] for iid, v in fish_in.items()}
MAT_INFO, MAT_SPOTS, MAT_VENDORS, MAT_NODES = {}, {}, {}, {}
for iid in sorted(mats):
    it = items.get(iid)
    if not it:
        if iid in FOREVER_ITEMS: MAT_INFO[iid] = (FOREVER_ITEMS[iid], "drop")
        continue
    k = kind_of(iid)
    MAT_INFO[iid] = (it["name"], k)
    if k == "vendor": MAT_VENDORS[iid] = vendor_spots(iid)
    if node_items.get(iid) and iid in plan_mats: MAT_NODES[iid] = node_items[iid]
    if iid in plan_mats and k in ("cloth", "meat", "drop", "elemental", "fish", "leather", "enchant", "gem"):
        cands = dict(drop_of.get(iid, {}))
        for cid, ch in skin_of.get(iid, {}).items(): cands[cid] = max(cands.get(cid, 0), ch * 0.6)
        sp = mob_spots(cands)
        if sp: MAT_SPOTS[iid] = sp

# ---------------------------------------------------------------------------
# Gathering: densest herb/vein clusters, skinnable beasts, fishing pools
# ---------------------------------------------------------------------------
nd = open(os.path.join(addon, "NodeData.lua"), encoding="utf-8").read()
def spots_of(block, names):
    out = defaultdict(lambda: defaultdict(list))   # name -> map -> points
    body = nd.split(block)[1].split("\n}\n")[0]
    for m, s in re.findall(r'\[(\d+)\] = "([^"]*)"', body):
        for p in s.split(";"):
            x, y, mask = p.split(",")
            x, y, mask = float(x), float(y), int(mask)
            if x < 0: continue
            for i, nm in enumerate(names):
                if mask & (1 << i): out[nm][int(m)].append((x, y))
    return out
HORDE_MAPS = set(ui[a] for a in AREA if a in ui and a not in ALLIANCE_ZONES)
GATHER = {}
for block, names in (("RG.NODE_SPOTS = {", ore_nodes), ("RG.HERB_SPOTS = {", herb_names)):
    for nm, maps in spots_of(block, names).items():
        cl = []
        for m, pts in maps.items():
            if m not in HORDE_MAPS: continue
            p, c = centre(pts)
            if c >= 3: cl.append((c, m, p, "%s: %d %s nearby (%d in the zone)" % (MAPNAME.get(m, "?"), c, nm + ("s" if not nm.endswith("s") else ""), len(pts))))
        cl.sort(key=lambda o: -o[0])
        if cl: GATHER[nm] = cl[:8]

skin_spots = []
for cid, c in creatures.items():
    if not int(c["SkinningLootId"] or 0): continue
    n = FN.get(str(cid)); sp = npc_spawns.get(cid)
    if not n or not sp or (n.get("rank") or 0) != 0 or sp[1] in ("A", "H") or sp[3]: continue
    for z, pts in sp[0].items():
        if z in DUNGEON_AREAS or z not in ui or z in ALLIANCE_ZONES or len(pts) < 6: continue
        p, cnt = centre(pts)
        hi = n.get("maxLevel") or 1
        skin_spots.append((hi, cnt, ui[z], p, "%s (%s, level %d)" % (npc_name.get(cid, n["name"]), AREA.get(z, "?"), hi)))
SKIN = []
for lvl in range(1, 64):
    band = sorted([s for s in skin_spots if s[0] == lvl], key=lambda s: -s[1])[:6]
    SKIN += band

fish = defaultdict(list)
POOL = re.compile(r"School|Floating Wreckage|Floating Debris|Shipwreck Debris|Oil Spill|Elemental Water")
for line in open(objs_tsv, encoding="utf-8"):
    nm, z, x, y = line.rstrip("\n").split("\t")
    z = int(z)
    if POOL.search(nm) and z in ui and z not in DUNGEON_AREAS: fish[ui[z]].append((float(x), float(y), nm))
FISH = {}
for m, pts in fish.items():
    p, c = centre([(a, b) for a, b, _ in pts])
    # several pools can share the centre spot: name the fish school, not debris or wreckage,
    # and pick the same one every run
    here = sorted(n for a, b, n in pts if (a, b) == p)
    nm = next((n for n in here if 'School' in n), here[0])
    FISH[m] = (p, "%s (%d pools around here)" % (nm, c))

# dungeon entrances, for trainers who stand inside one (Annora in Uldaman)
dsrc = open(qdb + 'support/Forever/Zones/dungeons.lua', encoding='utf-8').read()
if 'if Expansions.Current' in dsrc: dsrc = dsrc[:dsrc.index('if Expansions.Current')]
ENTRANCE = {}
for dn, z, x, y in re.findall(r'\{"([^"]+)",[^\n]*?\{\{(\d+),\s*([\d.]+),\s*([\d.]+)\}', dsrc):
    if int(z) in ui and dn not in ENTRANCE: ENTRANCE[dn] = (ui[int(z)], (float(x), float(y)))
TRAINERS = {}
for nm in sorted(trainer_names):
    ctx = trainer_ctx.get(nm, "")
    for dn, (m, p) in ENTRANCE.items():
        if ctx.startswith(dn):
            TRAINERS[nm] = (m, p, nm + " (inside " + dn + ")")
    if nm in TRAINERS: continue
    nid = next((i for i, n in npc_name.items() if n == nm), None)
    sp = nid and npc_spawns.get(nid)
    if not sp: continue
    for z, pts in sp[0].items():
        if z in ui:
            TRAINERS[nm] = (ui[z], pts[0], nm); break
print("mats %d (spots %d, vendors %d, nodes %d), gather %d, skin spots %d, fish maps %d, trainers %d/%d" % (
    len(MAT_INFO), len(MAT_SPOTS), len(MAT_VENDORS), len(MAT_NODES), len(GATHER), len(SKIN), len(FISH), len(TRAINERS), len(trainer_names)), file=sys.stderr)

# ---------------------------------------------------------------------------
# Recipes you learn from an item (a pattern, plans, formula...): who sells it, what drops it, which quest gives it
# (recipes a trainer teaches are left out: the trainer lines cover those)
# ---------------------------------------------------------------------------
vend_rows = defaultdict(list)      # item -> (vendor, limited)
for row in vend: vend_rows[int(row["item"])].append((int(row["entry"]), int(row.get("maxcount") or 0) > 0))
quest_rewards = defaultdict(list)  # item -> quests
for q in quest_rows:
    for k in range(1, 7):
        for col in ("RewChoiceItemId%d" % k, "RewItemId%d" % k):
            v = int(q.get(col) or 0)
            if v: quest_rewards[v].append(int(q["entry"]))
recipe_drop = defaultdict(dict)    # recipe item -> creature -> chance
want_items = set()
for nm, r in RECIPES.items():
    if r["s"] and r["s"] not in trainer_taught: want_items.update(recipe_items.get(r["s"], []))
for cid, c in creatures.items():
    lid = int(c["LootId"] or 0)
    if lid:
        for iid, ch in expand(by_loot.get(lid, [])):
            if iid in want_items and ch >= 0.2: recipe_drop[iid][cid] = max(recipe_drop[iid].get(cid, 0), ch)
def recipe_vendor_spots(iid, limit=6):
    out = []
    for vid, lim in vend_rows.get(iid, []):
        sp = npc_spawns.get(vid)
        if not sp: continue
        fac = "AH" if sp[1] in ("AH", "") else sp[1]
        for z, pts in sp[0].items():
            if z not in ui or z in DUNGEON_AREAS: continue
            out.append((CAPITAL_MAPS.get(ui[z], 1), ui[z], pts[0], "%s%s (%s)" % (npc_name[vid], (" <" + sp[2] + ">") if sp[2] else "", AREA.get(z, "?")), fac, lim))
            break
    out.sort(key=lambda o: (o[0], o[3]))
    return out[:limit]
def recipe_drop_spots(iid, limit=3):
    out = []
    for cid, ch in recipe_drop.get(iid, {}).items():
        n = FN.get(str(cid)); sp = npc_spawns.get(cid)
        if not n or not sp: continue
        for z, pts in sp[0].items():
            if z not in ui: continue
            p, cnt = centre(pts)
            lo, hi = n.get("minLevel") or 1, n.get("maxLevel") or 1
            where = AREA.get(z) or next((dn for dn, (m, _) in ENTRANCE.items() if m == ui[z]), "?")
            out.append((ch * min(cnt, 10), ui[z], p, "%s (%s, level %s)" % (npc_name.get(cid, n["name"]), where, lo if lo == hi else "%d-%d" % (lo, hi)), ch))
    out.sort(key=lambda o: (-o[0], o[3]))
    seen, res = set(), []
    for o in out:
        if o[3] in seen: continue
        seen.add(o[3]); res.append(o)
        if len(res) >= limit: break
    return res
RECIPE_SRC = {}
for nm in sorted(RECIPES):
    r = RECIPES[nm]
    if not r["s"] or r["s"] in trainer_taught: continue
    for iid in sorted(recipe_items.get(r["s"], [])):
        it = items[iid]
        v, d, q = recipe_vendor_spots(iid), recipe_drop_spots(iid), sorted(set(quest_rewards.get(iid, [])))[:3]
        if not (v or d or q): continue
        RECIPE_SRC[nm] = {"item": iid, "rank": W_RANK.get(iid) or int(it.get("RequiredSkillRank") or 0), "price": int(it.get("BuyPrice") or 0) if v else 0,
                          "lim": any(o[5] for o in v), "v": v, "d": d, "q": q}
        break
# Weapon masters: who teaches each weapon skill, and where (both factions; the add-on picks yours)
WEAPON_SKILL = {196: "Axes", 197: "Two-Handed Axes", 198: "Maces", 199: "Two-Handed Maces", 200: "Polearms", 201: "Swords",
    202: "Two-Handed Swords", 227: "Staves", 264: "Bows", 266: "Guns", 5011: "Crossbows", 1180: "Daggers", 2567: "Thrown", 15590: "Fist Weapons"}
teaches = defaultdict(set)
for row in trainer_rows:
    sk = WEAPON_SKILL.get(taught(int(row["spell"])))
    if sk and "entry" in row: teaches[int(row["entry"])].add(sk)
WEAPON_MASTERS = defaultdict(list)
for tid in sorted(teaches):
    sp = npc_spawns.get(tid)
    if not sp or tid not in npc_name: continue
    fac = "AH" if sp[1] in ("AH", "") else sp[1]
    for z, pts in sp[0].items():
        if z not in ui or z in DUNGEON_AREAS: continue
        spot = (ui[z], pts[0], "%s (%s)" % (npc_name[tid], AREA.get(z, "?")), fac)
        for sk in teaches[tid]: WEAPON_MASTERS[sk].append(spot)
        break
print("weapon masters: %d trainers, %d skills" % (len(teaches), len(WEAPON_MASTERS)), file=sys.stderr)
# Ammo vendors: everyone who sells the standard arrows or bullets (both factions; the add-on picks yours
# and the nearest on your map). Arrows: Rough, Sharp, Razor, Jagged. Bullets: Light Shot, Heavy Shot, Solid Shot, Accurate Slugs.
AMMO_IDS = [2512, 2515, 3030, 11285, 2516, 2519, 3033, 11284]
ammo_sold = defaultdict(set)
for iid in AMMO_IDS:
    for vid in vendors_of.get(iid, []): ammo_sold[vid].add(iid)
AMMO_VENDORS = []
for vid in sorted(ammo_sold):
    sp = npc_spawns.get(vid)
    if not sp or vid not in npc_name: continue
    fac = "AH" if sp[1] in ("AH", "") else sp[1]
    for z, pts in sp[0].items():
        if z not in ui or z in DUNGEON_AREAS: continue
        label = "%s%s (%s)" % (npc_name[vid], (" <" + sp[2] + ">") if sp[2] else "", AREA.get(z, "?"))
        AMMO_VENDORS.append((ui[z], pts[0], label, fac, sorted(ammo_sold[vid])))
        break
print("ammo vendors: %d" % len(AMMO_VENDORS), file=sys.stderr)
print("recipe sources: %d of %d recipes are learned from an item" % (len(RECIPE_SRC), sum(1 for r in RECIPES.values() if r["s"] and r["s"] not in trainer_taught and recipe_items.get(r["s"]))), file=sys.stderr)

# ---------------------------------------------------------------------------
# Write
# ---------------------------------------------------------------------------
def wp(m, p, label, extra=""): return "{ %d, %s, %s, %s%s }" % (m, r1(p[0]), r1(p[1]), lua_str(label), extra)
L = ["-- GENERATED by tools/profs/gen.py: do not edit by hand.",
     "-- Recipes, where every profession material comes from, and places to gather, skin and fish",
     "-- (Forever coordinates). Sources: cMaNGOS classic DB (recipes, loot, vendors) and QuestieDB's",
     "-- merged WoW Forever data (spawns, levels, factions). In game, opening a profession window",
     "-- replaces these recipes with the ones your client actually shows.",
     "local _, RG = ...", "RG.RECIPES = {"]
for nm in sorted(RECIPES):
    r = RECIPES[nm]
    col = W_COL.get(r["s"]) if WAGO else None
    extra = ""
    if r["s"] in PROF_OF: extra += ", p = %s" % lua_str(PROF_OF[r["s"]])
    tr = TRAIN.get(r["s"])
    # the skill to learn it: what the trainer wants, else what the recipe item wants (the client's own table says 1
    # for most)
    learn = tr and tr[1] or 0
    if not learn:
        for iid in recipe_items.get(r["s"], []):
            learn = W_RANK.get(iid) or int(items[iid].get("RequiredSkillRank") or 0)
            if learn: break
    learn = learn or LEARN.get(r["s"], 0)
    if learn: extra += ", l = %d" % learn
    sell = W_SELL.get(r["i"]) if WAGO else None
    if sell is None and r["i"] in items: sell = int(items[r["i"]].get("SellPrice") or 0)
    if sell: extra += ", v = %d" % sell
    if tr: extra += ", t = %d" % tr[0] + (", tl = %d" % tr[2] if tr[2] > 1 else "")
    L.append("  [%s] = { s = %d, i = %d, y = %d, r = { %s }%s%s%s }," % (lua_str(nm), r["s"], r["i"], r["y"], ", ".join("{ %d, %d }" % x for x in r["r"]),
             ", guide = true" if r.get("guide") else "", (", c = { %d, %d }" % col) if col else "", extra))
L.append("}"); L.append("RG.MAT_INFO = {")
def buy_fields(iid):
    # vendor materials: what one costs at a vendor (p, copper) and how many come in one purchase (b)
    it = items.get(iid)
    if MAT_INFO[iid][1] != "vendor" or not it: return ""
    try: price, cnt = int(it.get("BuyPrice") or 0), max(1, int(it.get("BuyCount") or 1))
    except ValueError: return ""
    if price <= 0: return ""
    return ", p = %s, b = %d" % (round(price / cnt, 2) if price % cnt else price // cnt, cnt)
for iid in sorted(MAT_INFO): L.append("  [%d] = { %s, %s%s }," % (iid, lua_str(MAT_INFO[iid][0]), lua_str(MAT_INFO[iid][1]), buy_fields(iid)))
L.append("}"); L.append("RG.MAT_SPOTS = {")
for iid in sorted(MAT_SPOTS): L.append("  [%d] = { %s }," % (iid, ", ".join(wp(o[1], o[2], o[3], ", %d" % o[4]) for o in MAT_SPOTS[iid])))
L.append("}"); L.append("RG.MAT_VENDORS = {")
for iid in sorted(MAT_VENDORS):
    if MAT_VENDORS[iid]: L.append("  [%d] = { %s }," % (iid, ", ".join(wp(o[1], o[2], o[3], ", %s" % lua_str(o[4])) for o in MAT_VENDORS[iid])))
L.append("}"); L.append("RG.MAT_FISH = {")
for iid in sorted(MAT_FISH):
    if iid in MAT_INFO and MAT_FISH[iid]: L.append("  [%d] = { %s }," % (iid, ", ".join(lua_str(z) for z in MAT_FISH[iid])))
L.append("}"); L.append("RG.MAT_NODES = {")
for iid in sorted(MAT_NODES): L.append("  [%d] = { %s }," % (iid, ", ".join(lua_str(n) for n in MAT_NODES[iid])))
L.append("}"); L.append("RG.GATHER_SPOTS = {")
for nm in sorted(GATHER): L.append("  [%s] = { %s }," % (lua_str(nm), ", ".join(wp(o[1], o[2], o[3]) for o in GATHER[nm])))
L.append("}"); L.append("RG.SKIN_SPOTS = {")
for s in SKIN: L.append("  %s," % wp(s[2], s[3], s[4], ", %d" % s[0]))
L.append("}"); L.append("RG.FISH_SPOTS = {")
for m in sorted(FISH): L.append("  [%d] = %s," % (m, wp(m, FISH[m][0], FISH[m][1])))
L.append("}"); L.append("RG.PROF_TRAINERS = {")
for nm in sorted(TRAINERS): t = TRAINERS[nm]; L.append("  [%s] = %s," % (lua_str(nm), wp(t[0], t[1], t[2])))
L.append("}"); L.append("-- { map, x, y, label, faction, the highest skill a recipe they teach needs }"); L.append("RG.PROF_TRAINER_SPOTS = {")
for p in sorted(PROF_TRAINERS_ALL):
    L.append("  [%s] = { %s }," % (lua_str(p), ", ".join(wp(o[0], o[1], o[2], ", %s, %d" % (lua_str(o[3]), o[4])) for o in PROF_TRAINERS_ALL[p])))
L.append("}"); L.append("-- recipes only their own trainers teach (WoW Forever's, tools/profs/forever_trainers.json): { map, x, y, label, faction }")
L.append("RG.RECIPE_TRAINERS = {")
for nm in sorted(RECIPES):
    spots = FOREVER_TRAINERS.get(RECIPES[nm]["s"])
    if spots: L.append("  [%s] = { %s }," % (lua_str(nm), ", ".join(wp(o[0], o[1], o[2], ", %s" % lua_str(o[3])) for o in spots)))
_lost = set(FOREVER_TRAINERS) - {r["s"] for r in RECIPES.values()}
if _lost: print("forever_trainers.json: not a recipe in the game's tables (needs --wago): %s" % sorted(_lost), file=sys.stderr)
L.append("}"); L.append("RG.RECIPE_SRC = {")
for nm in sorted(RECIPE_SRC):
    x = RECIPE_SRC[nm]
    parts = ["item = %d" % x["item"], "rank = %d" % x["rank"]]
    if x["price"]: parts.append("price = %d" % x["price"])
    if x["lim"]: parts.append("lim = true")
    if x["v"]: parts.append("v = { %s }" % ", ".join(wp(o[1], o[2], o[3], ", %s" % lua_str(o[4])) for o in x["v"]))
    if x["d"]: parts.append("d = { %s }" % ", ".join(wp(o[1], o[2], o[3], ", %s" % r1(o[4])) for o in x["d"]))
    if x["q"]: parts.append("q = { %s }" % ", ".join(str(qq) for qq in x["q"]))
    L.append("  [%s] = { %s }," % (lua_str(nm), ", ".join(parts)))
L.append("}"); L.append("RG.WEAPON_MASTERS = {")
for sk in sorted(WEAPON_MASTERS):
    L.append("  [%s] = { %s }," % (lua_str(sk), ", ".join(wp(o[0], o[1], o[2], ", %s" % lua_str(o[3])) for o in WEAPON_MASTERS[sk])))
L.append("}"); L.append("-- { map, x, y, label, faction, { ammo item ids it sells } }"); L.append("RG.AMMO_VENDORS = {")
for o in AMMO_VENDORS:
    L.append("  %s," % wp(o[0], o[1], o[2], ", %s, { %s }" % (lua_str(o[3]), ", ".join(str(i) for i in o[4]))))
L.append("}"); L.append("RG.ZONE_MAPS = {")
for a in sorted(AREA, key=lambda a: AREA[a]):
    if a in ui and a not in DUNGEON_AREAS: L.append("  [%s] = %d," % (lua_str(AREA[a]), ui[a]))
L.append("}")
open(os.path.join(addon, "Professions", "Generated.lua"), "w", encoding="utf-8").write("\n".join(L) + "\n")
