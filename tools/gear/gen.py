#!/usr/bin/env python3
"""Build Classes/<Class>Gear.lua for every class: leveling gear upgrades for every slot,
levels 5-60, scored with that class's own stat weights and limited to what it can wear
and wield (both read from Classes/<Class>.lua, so the add-on and this list agree).

Stats come from LibItemDB's scan of the WoW Forever game client when it has the item (--itemdb: WoW Forever's
own items, and Classic items Forever changed), otherwise from the cMaNGOS classic database (item_template + spell_template),
sources from QuestieDB's merged WoW Forever data (quest rewards, dungeon boss drops,
vendors), so only items that exist in Forever and that a Horde character of that class
can get are listed. Crafted gear (Blacksmithing, Leatherworking, Tailoring, Engineering) joins
when it clearly beats everything else by then: its recipe must come from a trainer, a vendor of
your faction, a quest or a dungeon boss (prof = profession, sk = skill, boe = Bind on Equip).

It also builds Classes/SpecGear.lua: for every spec a 2nd spec can be (Classes/Specs.lua)
that isn't the class's leveling spec, the gear to start collecting from level 30, scored with
that spec's weights, weapon model and weapons (tanks get shields, defense, dodge, parry, block
and armor; healers get +healing, mp5 and Intellect).

Usage:
  git clone --depth 1 https://github.com/cmangos/classic-db.git /tmp/cdb
  zcat /tmp/cdb/Full_DB/*.sql.gz > /tmp/classic.sql
  lua5.1 dump.lua /tmp/qdb/src/corrections/Forever/combined /tmp/forever_gear.json
  lua5.1 specs_dump.lua <Waypath+ folder> /tmp/specs.json
  git clone --depth 1 -b data/itemdb https://github.com/nickflanders321-tech/RetGear.git /tmp/itemdb   (LibItemDB, MIT)
  git clone --depth 1 -b data/wago https://github.com/nickflanders321-tech/RetGear.git /tmp/wago   (the client's DB2 tables, .github/workflows/fetch-wago.yml)
  python3 gen.py /tmp/classic.sql /tmp/forever_gear.json /tmp/qdb <Waypath+ folder> [Class ...] [--specs /tmp/specs.json] [--itemdb /tmp/itemdb] [--wago /tmp/wago] [--sims /tmp/wowsims [--wowsims-bis /tmp/wowsims/assets/database/db.json]]

With --wowsims <wowsims/forever assets/database/db.json> (MIT, (c) the wowsims team), what that simulator's item database says about
where an item comes from fills the gaps in QuestieDB's: a piece QuestieDB lists no source for, but wowsims says drops from a
5-player dungeon boss or its trash, is sold by a Horde (or Alliance) vendor, or is a quest reward a Horde (Alliance) character can
take, joins the candidates. QuestieDB's sources always win; PvP, raid and reputation entries are left to the other sources.
--wowsims-bis <db.json> does the same for the best-in-slot pieces of --sims's presets only (the rest of the lists stay as
QuestieDB has them): see tools/gear/README.md, "Best in slot".

With --wago, WoW Forever's own recipes join: the game client's tables say which craft makes which item, which recipe
item teaches it and the skill it needs (a craft no recipe item teaches is learned from the trainer). Where a recipe
comes from is QuestieDB's (vendors, drops, quests), including the Merchant's Favor vendors of the Waylaid Crates
(Durotar Supply and Logistics / Azeroth Commerce Authority).
"""
import json, re, sys
from collections import defaultdict

args = sys.argv[1:]
SPECS_JSON = None
ITEMDB = None
WAGO = None
WOWSIMS = None
SIMS = None   # the wowsims/forever checkout: its gear presets (a class's sim "best" sets) keep their raid pieces on the raid lists
if "--sims" in args:
    i = args.index("--sims"); SIMS = args[i + 1]; del args[i:i + 2]
# a piece of armor below the class's best type (leather for a Warrior, cloth for a Hunter) loses armor: damage and tank specs skip it, healer
# and caster specs keep it, and so does any piece a damage or tank spec's own wowsims set (--sims) wears
CASTER_SPECS = {("paladin", "holy"), ("shaman", "elemental"), ("shaman", "restoration"), ("druid", "balance"), ("druid", "restoration")}
CASTER_CLASSES = {"priest", "mage", "warlock"}
import glob, json, os, re
from collections import defaultdict

# wowsims/forever's gear presets, in either of its formats: { cls, spec (its spec folder), stem, items }, items in the
# order of SIM_SLOTS below (None for an empty slot). Its JSON presets (ui/specs/<class>/<spec>/gear_sets/**/*.gear.json,
# the Rogue's a folder deeper since 2026-12) list items by id in that order. Its SIML ones (*.gear.siml, the hunter's,
# Druids', Paladins' Protection and Retribution, Shadow's and the Shamans' since 2026-12) are rows of "<slot> <item>
# [<suffix>] [+ <enchant>]", the item by name, which sim/siml/names.json's "items" turns into its id (the table
# wowsims itself reads them with). A spec's defaults.siml has the gear its sim starts in, under "gear:" (stem "defaults":
# Shadow's, Balance's and the Shamans' are their Phase 1 raid sets).
SIML_SLOTS = ["head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "finger1", "finger2",
              "trinket1", "trinket2", "main_hand", "off_hand", "ranged"]
def _siml_items(path, names, section=None):
    """a .siml file's gear rows as a list in SIML_SLOTS order; section: only the rows under that section ("gear")"""
    items, inside = [None] * len(SIML_SLOTS), section is None
    for line in open(path, encoding="utf-8"):
        s = line.split("#")[0].split("//")[0].rstrip()
        if not s.strip(): continue
        if section is not None and not line[:1].isspace():
            inside = s.strip() == section + ":"
            continue
        if not inside: continue
        w = s.split()
        if len(w) < 2 or w[0] not in SIML_SLOTS: continue
        name, iid = w[1], None
        if name.isdigit(): iid = int(name)
        elif name.startswith("`"):
            m = re.search(r'"id"\s*:\s*(\d+)', s)
            iid = m and int(m.group(1))
        else: iid = names.get(name)
        if not iid:
            print("wowsims: %s: no item id for %s (sim/siml/names.json)" % (path, name), file=sys.stderr)
            continue
        items[SIML_SLOTS.index(w[0])] = int(iid)
    return items
def sim_presets():
    if not SIMS: return []
    base = os.path.join(SIMS, "ui", "specs")
    try: names = json.load(open(os.path.join(SIMS, "sim", "siml", "names.json"))).get("items", {})
    except (OSError, ValueError): names = {}
    out = []
    for f in sorted(glob.glob(os.path.join(base, "*", "*", "**", "*.*"), recursive=True)):
        rel = os.path.relpath(f, base).replace("\\", "/").split("/")
        cls, spec, fn = rel[0], rel[1], rel[-1]
        if spec == "shared": continue
        if "gear_sets" in rel and fn.endswith(".gear.json"):
            stem = fn[:-len(".gear.json")]
            items = [int(it["id"]) if it.get("id") else None for it in json.load(open(f)).get("items", [])]
        elif "gear_sets" in rel and fn.endswith(".gear.siml"):
            if not names: print("wowsims: no sim/siml/names.json, %s left out" % f, file=sys.stderr); continue
            stem, items = fn[:-len(".gear.siml")], _siml_items(f, names)
        elif len(rel) == 3 and fn == "defaults.siml" and names:
            stem, items = "defaults", _siml_items(f, names, "gear")
            if not any(items): continue
        else: continue
        out.append({"cls": cls, "spec": spec, "stem": stem, "items": items})
    return out
SIM_PRESETS = sim_presets()

# wowsims/forever's gear presets are its best in slot for a spec (its pre-raid sets and its raid sets): which of our specs
# (Classes/Specs.lua keys) each preset is for. A preset that isn't here is reported and left out, so a new one gets its
# spec before it counts. Rogue and Warlock presets are builds: each goes with the spec it's built in. A key's second part
# is the file's name, or "<spec folder>/<name>" where two spec folders use the same name (the Paladin's "default"s).
# The Hunter's sets are play styles: Turret is BM's and MM's (wowsims's BM and MM builds wear it), Melee and Weave are
# Survival's (its SV Melee and SV Weave builds).
SIM_SPEC = {
    ("warrior", "prebis_arms"): "arms", ("warrior", "p1_arms"): "arms", ("warrior", "prebis_fury"): "fury", ("warrior", "prebis_fury_2h"): "fury",
    ("warrior", "p1_fury"): "fury", ("warrior", "preraid"): "prot", ("warrior", "prebis_balanced"): "prot", ("warrior", "prebis_offensive"): "prot",
    ("warrior", "p1_bis"): "prot",
    ("warrior", "bis_arms"): "arms", ("warrior", "bis_fury"): "fury", ("warrior", "bis_fury_2h"): "fury",
    ("warrior", "bis_balanced"): "prot", ("warrior", "bis_offensive"): "prot",
    ("mage", "preraid"): "arcane", ("mage", "preraidFire"): "fire", ("mage", "preraidFrost"): "frost",
    ("mage", "raidArcane"): "arcane", ("mage", "raidFire"): "fire", ("mage", "raidFrost"): "frost",
    ("priest", "preraid"): "holy disc", ("priest", "dps/pre_raid"): "shadow", ("priest", "dps/defaults"): "shadow",
    ("paladin", "holy/default"): "holy", ("paladin", "protection/default"): "prot", ("paladin", "balanced_bis"): "prot",
    ("paladin", "offensive_bis"): "prot", ("paladin", "retribution/default"): "ret", ("paladin", "holy_shock"): "ret",
    ("paladin", "p1_unsealed_wrath"): "ret",
    ("rogue", "muti"): "assassination", ("rogue", "sinister"): "combat", ("rogue", "backstab"): "combat", ("rogue", "hemo"): "subtlety",
    ("rogue", "muti_preraid"): "assassination", ("rogue", "sinister_preraid"): "combat", ("rogue", "sinister_ar"): "combat",
    ("rogue", "backstab_preraid"): "combat", ("rogue", "hemo_preraid"): "subtlety",
    ("hunter", "prebis_turret"): "bm mm", ("hunter", "prebis_melee"): "sv", ("hunter", "prebis_weave"): "sv",
    ("hunter", "bis_turret"): "bm mm", ("hunter", "bis_melee"): "sv", ("hunter", "bis_weave"): "sv",
    ("druid", "balance/pre_raid"): "balance", ("druid", "balance/defaults"): "balance", ("druid", "bear"): "bear", ("druid", "cat"): "feral",
    ("shaman", "elemental/pre_raid"): "ele", ("shaman", "elemental/defaults"): "ele",
    ("shaman", "enhancement/pre_raid"): "enh", ("shaman", "enhancement/defaults"): "enh",
    ("warlock", "aff_wrack"): "aff", ("warlock", "sm_ruin"): "aff destro", ("warlock", "demo_fire_brand"): "demo", ("warlock", "demo_shadow_brand"): "demo",
    ("warlock", "destro"): "destro",
    ("warlock", "aff_wrack_preraid"): "aff", ("warlock", "demo_fire_brand_preraid"): "demo", ("warlock", "demo_shadow_brand_preraid"): "demo",
    ("warlock", "destro_preraid"): "destro",
}
# presets that aren't a spec's best: cheaper stand-ins (Hunter, Elemental), a bear-and-cat compromise (Druid), the one
# weapon Retribution swaps to, a set wowsims itself doesn't offer (the Rogue's Venom set is commented out of its presets)
SIM_SKIP = {("hunter", "prebis_melee_cheap"), ("hunter", "prebis_turret_cheap"), ("hunter", "prebis_weave_cheap"),
            ("shaman", "pre_raid_budget"), ("druid", "hybrid"), ("paladin", "holy_shock_item_swap"), ("rogue", "sinister_venom")}
def sim_spec(ps):
    """the Classes/Specs.lua keys a preset is for ("" for one left out on purpose), None for one not mapped yet"""
    if (ps["cls"], ps["stem"]) in SIM_SKIP: return ""
    sp = SIM_SPEC.get((ps["cls"], ps["spec"] + "/" + ps["stem"])) or SIM_SPEC.get((ps["cls"], ps["stem"]))
    if sp is None and ps["stem"] == "defaults": return ""   # (the gear a spec's sim starts in: only where it's mapped above)
    return sp
SIM_LOW = defaultdict(set)   # class token -> item ids that a non-caster spec's sim set wears
for _ps in SIM_PRESETS:
    if not sim_spec(_ps) or _ps["cls"] in CASTER_CLASSES or (_ps["cls"], _ps["spec"]) in CASTER_SPECS: continue
    for _i in _ps["items"]:
        if _i: SIM_LOW[_ps["cls"].upper()].add(_i)
# a preset's own name for the Raid BiS menu, where a spec has more than one (Classes/RaidGear.lua RAID_BIS)
SIM_LABEL = {("warrior", "bis_fury_2h"): "Two-handed", ("warrior", "bis_fury"): "Dual wield", ("warrior", "bis_balanced"): "Balanced",
             ("warrior", "bis_offensive"): "Offensive", ("warlock", "demo_fire_brand"): "Fire", ("warlock", "demo_shadow_brand"): "Shadow",
             ("hunter", "bis_melee"): "Melee", ("hunter", "bis_weave"): "Weave", ("hunter", "bis_turret"): "Turret",
             ("paladin", "balanced_bis"): "Balanced", ("paladin", "offensive_bis"): "Offensive",
             ("rogue", "backstab"): "Backstab", ("rogue", "sinister_ar"): "Sinister Strike"}
if "--wowsims" in args:
    i = args.index("--wowsims"); WOWSIMS = args[i + 1]; del args[i:i + 2]
# --wowsims-bis <db.json>: the same, for the best-in-slot pieces of --sims's presets only (where they come from, when
# QuestieDB doesn't say)
WS_BIS_ONLY = False
if "--wowsims-bis" in args:
    i = args.index("--wowsims-bis"); WOWSIMS = args[i + 1]; WS_BIS_ONLY = True; del args[i:i + 2]
# WoW Forever's raids by wowsims's zone names (FOREVER_RAIDS below has the same three): a preset that wears three or more
# pieces from them is a raid set, the rest are pre-raid sets
WS_RAID_NAMES = {"The Barrow Deeps", "Hyjal Summit", "Onyxia's Lair"}
WS_RAID_ITEMS = set()
if WOWSIMS:
    _w = json.load(open(WOWSIMS))
    _rz = {int(z["id"]) for z in _w.get("zones", []) if z.get("name") in WS_RAID_NAMES}
    for _it in _w.get("items", []):
        if any((x.get("drop") or {}).get("zoneId") in _rz for x in _it.get("sources") or []): WS_RAID_ITEMS.add(int(_it["id"]))
    del _w
# wowsims's slots, in the order of a preset's items -> the game's inventory slots
SIM_SLOTS = [1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18]
SIM_BIS = defaultdict(lambda: defaultdict(set))   # class token -> item id -> the specs one of its sets (pre-raid or raid) wears it for: kept on the lists
SIM_TAG = defaultdict(lambda: defaultdict(set))   # the same for its pre-raid sets only: the lists' "bis" mark (Pre-raid BiS)
SIM_RAID = defaultdict(lambda: defaultdict(list)) # class token -> spec -> [(label, { inventory slot: item id })]: its raid sets (Raid BiS)
SIM_SETS_SEEN = []
for _ps in SIM_PRESETS:
    _cls, _stem = _ps["cls"], _ps["stem"]
    _sp = sim_spec(_ps)
    if _sp is None:
        print("wowsims: no spec for the preset %s/%s/%s (add it to SIM_SPEC or SIM_SKIP in tools/gear/gen.py)" % (_cls, _ps["spec"], _stem), file=sys.stderr)
        continue
    if not _sp: continue
    _items = _ps["items"]
    _ids = [_i for _i in _items if _i]
    _raid = sum(1 for _i in _ids if _i in WS_RAID_ITEMS) >= 3
    # (the gear a spec's sim starts in counts only as a raid set: its pre-raid sets are in gear_sets)
    if _stem == "defaults" and not _raid: continue
    SIM_SETS_SEEN.append("%s/%s%s" % (_cls, _stem, " (raid)" if _raid else ""))
    for _i in _ids:
        for _s in _sp.split():
            SIM_BIS[_cls.upper()][_i].add(_s)
            if not _raid: SIM_TAG[_cls.upper()][_i].add(_s)
    if _raid:
        _by = {SIM_SLOTS[_k]: _i for _k, _i in enumerate(_items) if _i and _k < len(SIM_SLOTS)}
        for _s in _sp.split(): SIM_RAID[_cls.upper()][_s].append((SIM_LABEL.get((_cls, _stem)), _by))
BIS_ANY = set()
for _b in SIM_BIS.values(): BIS_ANY.update(_b.keys())
if "--wago" in args:
    i = args.index("--wago"); WAGO = args[i + 1]; del args[i:i + 2]
if "--itemdb" in args:
    i = args.index("--itemdb"); ITEMDB = args[i + 1]; del args[i:i + 2]
if "--specs" in args:
    i = args.index("--specs"); SPECS_JSON = args[i + 1]; del args[i:i + 2]
FOREVERDB = None   # ForeverDB (foreverfraddons/forever-db): what WoW Forever's raid bosses drop (forever_raid_drops)
if "--foreverdb" in args:
    i = args.index("--foreverdb"); FOREVERDB = args[i + 1]; del args[i:i + 2]
sql_path, json_path, qdb_dir, addon_dir = args[0:4]
import os, glob
ONLY = set(args[4:])
if addon_dir.endswith('.lua'): addon_dir = os.path.dirname(os.path.dirname(os.path.abspath(addon_dir)))  # old usage: path to PaladinGear.lua

# ---------------------------------------------------------------------------
# SQL parsing (only the tables we need)
# ---------------------------------------------------------------------------
def columns(sql, table):
    m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % table, sql, re.S)
    return re.findall(r"^\s*`(\w+)`", m.group(1), re.M)

def rows(sql, table):
    out = []
    for m in re.finditer(r"INSERT INTO `%s` VALUES " % table, sql):
        i = m.end()
        n = len(sql)
        while i < n:
            if sql[i] != '(':
                break
            i += 1
            row, cur, inq = [], [], False
            while True:
                c = sql[i]
                if inq:
                    if c == '\\':
                        cur.append(sql[i + 1]); i += 2; continue
                    if c == "'":
                        if i + 1 < n and sql[i + 1] == "'":
                            cur.append("'"); i += 2; continue
                        inq = False; i += 1; continue
                    cur.append(c); i += 1; continue
                if c == "'":
                    inq = True; i += 1; continue
                if c == ',':
                    row.append(''.join(cur)); cur = []; i += 1; continue
                if c == ')':
                    row.append(''.join(cur)); i += 1; break
                cur.append(c); i += 1
            out.append(row)
            if sql[i] == ',':
                i += 1
            elif sql[i] == ';':
                break
    return out

print("reading SQL...", file=sys.stderr)
sql = open(sql_path, encoding="utf-8", errors="replace").read()
icol = columns(sql, "item_template")
items = {}
for r in rows(sql, "item_template"):
    d = dict(zip(icol, r))
    items[int(d["entry"])] = d
scol = columns(sql, "spell_template")
want = ["Id", "SpellName", "EffectItemType1", "EffectTriggerSpell1"] + ["EffectApplyAuraName%d" % k for k in (1, 2, 3)] + ["EffectBasePoints%d" % k for k in (1, 2, 3)] + ["EffectMiscValue%d" % k for k in (1, 2, 3)] + ["Effect%d" % k for k in (1, 2, 3)]
idx = [scol.index(w) for w in want]
spells = {}
for r in rows(sql, "spell_template"):
    spells[int(r[idx[0]])] = {w: r[j] for w, j in zip(want, idx)}
# profession trainers: which crafts they teach and at what skill
TRAINER = {}
for t in ("npc_trainer", "npc_trainer_template"):
    tcol = columns(sql, t)
    for r in rows(sql, t):
        d = dict(zip(tcol, r))
        sk, val = int(d["reqskill"] or 0), int(d["reqskillvalue"] or 0)
        if sk: TRAINER.setdefault(int(d["spell"]), (sk, val))
# who sells what (cMaNGOS): adds vendors QuestieDB doesn't list, like reputation quartermasters
VEND = defaultdict(set)
for t in ("npc_vendor", "npc_vendor_template"):
    try: vcol = columns(sql, t)
    except AttributeError: continue
    for r in rows(sql, t):
        dv = dict(zip(vcol, r))
        VEND[int(dv["item"])].add(int(dv["entry"]))
VTEMPLATE = defaultdict(set)   # creatures that use a vendor template
ccol = columns(sql, "creature_template")
if "VendorTemplateId" in ccol:
    for r in rows(sql, "creature_template"):
        dc = dict(zip(ccol, r))
        if int(dc.get("VendorTemplateId") or 0): VTEMPLATE[int(dc["VendorTemplateId"])].add(int(dc["Entry"]))
for it, ents in list(VEND.items()):
    for e in list(ents):
        if e in VTEMPLATE: ents |= VTEMPLATE[e]
# a dungeon NPC QuestieDB's WoW Forever data gives rank 0 (normal) though it's a boss there: Ras Frostwhisper in
# Scholomance, who drops Magister's Mantle. cMaNGOS's rank for the same creature, and the names in the game client's
# own boss list (DungeonEncounter, with --wago), count too (see boss_rank)
CM_RANK = {}
for r in rows(sql, "creature_template"):
    dc = dict(zip(ccol, r))
    if int(dc.get("Rank") or 0): CM_RANK[int(dc["Entry"])] = int(dc["Rank"])
ENCOUNTER_NAMES = set()
if WAGO:
    import csv as _csv, gzip as _gzip
    _p = os.path.join(WAGO, "DungeonEncounter.csv")
    try:
        with (open(_p, encoding="utf-8") if os.path.exists(_p) else _gzip.open(_p + ".gz", "rt", encoding="utf-8")) as _fh:
            ENCOUNTER_NAMES = {r["Name_lang"] for r in _csv.DictReader(_fh) if r.get("Name_lang")}
    except OSError:
        pass
# (raid loot: WoW Forever's raids are FOREVER_RAIDS below; the Classic ones aren't in WoW Forever)
del sql
print("items %d, spells %d, trainer crafts %d, vendor items %d" % (len(items), len(spells), len(TRAINER), len(VEND)), file=sys.stderr)
CLASSIC_IDS = set(items)   # Classic's items (cMaNGOS), before WoW Forever's own join

# ---------------------------------------------------------------------------
# WoW Forever's own item data (LibItemDB, from the game client): its stats win, and WoW Forever's own items
# (new zones, scaling quest rewards) join with the fields eligible() and pick() read
# ---------------------------------------------------------------------------
IDB = {}
if ITEMDB:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import itemdb
    IDB = itemdb.load(ITEMDB)
    added = changed = 0
    FACTION_RACES = {"A": 1 | 4 | 8 | 64, "H": 2 | 16 | 32 | 128}
    for iid, it in IDB.items():
        if iid in items:
            d = items[iid]
            d["_idb"] = it
            # (WoW Forever's own name: it renamed some, Diana's Pearl Necklace 22403 is its Nacreous Shell Necklace)
            if it.get("name"): d["name"] = it["name"]
            if it["q"]: d["Quality"] = str(it["q"])
            if it["req"]: d["RequiredLevel"] = str(it["req"])
            changed += 1
            continue
        if it["inv"] == 0: continue
        items[iid] = {"entry": str(iid), "name": it["name"], "class": str(it["cls"]), "subclass": str(it["sub"]),
                      "InventoryType": str(it["inv"]), "Quality": str(it["q"]), "RequiredLevel": str(it["req"]),
                      "ItemLevel": str(it["ilvl"]), "AllowableClass": str(it["classes"] or -1),
                      "AllowableRace": str(FACTION_RACES.get(it["faction"], -1)), "RandomProperty": "0", "requiredhonorrank": "0",
                      "RequiredReputationFaction": "0", "RequiredReputationRank": "0", "bonding": "0", "_idb": it}
        added += 1
    print("LibItemDB (WoW Forever client data): %d items, stats used for %d Classic items, %d WoW Forever items added" % (len(IDB), changed, added), file=sys.stderr)
IDB_PLACES = itemdb.places(ITEMDB) if ITEMDB else {}   # where each item comes from by LibItemDB (see idb_extra)

def _sorted_pairs(kv):
    """Dicts from the Lua dumps come in random order; sort keys (numbers first) so every run picks the same spawn."""
    def k(x):
        s = x[0]
        return (0, int(s), '') if s.lstrip('-').isdigit() else (1, 0, s)
    return dict(sorted(kv, key=k))
fv = json.load(open(json_path), object_pairs_hook=_sorted_pairs)
FI, FN, FQ = fv["items"], fv["npcs"], fv["quests"]
# Tier 0.5 (Dungeon Set 2): whose set each piece is. The four quests of the chain reward a class's set, and Mokvar, Deliana,
# the Kor'kron Elite and the Ironforge Guards sell WoW Forever's versions of every class's set (one per spec for the hybrids:
# Battleboots and Sabatons of Heroism) to everyone. The game's tooltip says each is for one class ("Classes: Priest"), but
# the item data doesn't, so the set's name decides. (By the quests' and sellers' names, not their ids: Forever gave
# Mokvar and Deliana new ones.)
T05_MARK = (("Heroism", "WARRIOR"), ("Soulforge", "PALADIN"), ("Beastmaster", "HUNTER"), ("Darkmantle", "ROGUE"), ("Virtuous", "PRIEST"),
            ("Five Thunders", "SHAMAN"), ("Sorcerer's", "MAGE"), ("Deathmist", "WARLOCK"), ("Feralheart", "DRUID"))
T05_QUESTS = {"An Earnest Proposition", "Just Compensation", "Saving the Best for Last", "Anthion's Parting Words"}
T05_SELLERS = {"Mokvar", "Deliana", "Anthion Harmon", "Kor'kron Elite", "Ironforge Guard"}
T05_SET_NAME = {"WARRIOR": "Battlegear of Heroism", "PALADIN": "Soulforge Armor", "HUNTER": "Beastmaster Armor", "ROGUE": "Darkmantle Armor",
                "PRIEST": "Vestments of the Virtuous", "SHAMAN": "The Five Thunders", "MAGE": "Sorcerer's Regalia", "WARLOCK": "Deathmist Raiment",
                "DRUID": "Feralheart Raiment"}
T05_CLASS = {}      # item id -> the class token whose Tier 0.5 set it belongs to
T05_REWARD = set()  # the pieces the chain's quests give (its "set"; the vendors' versions are the rest)
# WoW Forever made the four hand-ins again (new quest ids from a new Mokvar 230317 and Deliana 230319, Anthion Harmon's own,
# and the Horde Paladin's and Alliance Shaman's, which Classic never had), and they give WoW Forever's pieces, the ones
# Mokvar, Deliana and the guards also sell (the user handed in Magister's Bindings for Sorcerer's Bindings 226929 on
# 2026-12-04, not Classic's 22063). QuestieDB has no rewards for the new quests: each gives the class's Forever pieces for
# the slots its Classic namesake (same name, same class) gave, and Classic's pieces lose those quests (no one can get them
# now). The newest quest of a name, class and side is WoW Forever's; some Forever pieces were renamed (Sorcerer's Boots
# are Sorcerer's Sandals), so it goes by slot, and a hybrid's versions (one per spec) are all the slot's.
T05_GONE = set()   # Classic's pieces, which only the old quests gave: no source at all (not LibItemDB's, which names them)
T05_BIT = {1: "WARRIOR", 2: "PALADIN", 4: "HUNTER", 8: "ROGUE", 16: "PRIEST", 64: "SHAMAN", 128: "MAGE", 256: "WARLOCK", 1024: "DRUID"}
def _t05_tok(name):
    for _mark, _tok in T05_MARK:
        if _mark in (name or ""): return _tok
    return None
def _t05_slot(iid):
    d = items.get(int(iid))
    inv = int(d["InventoryType"]) if d else 0
    return 5 if inv == 20 else inv   # (a robe is a chest)
def _t05_forever():
    newest, quests = {}, defaultdict(list)
    for qid, q in FQ.items():
        if q.get("name") not in T05_QUESTS or q.get("classes") not in T05_BIT: continue
        quests[(q["name"], q["classes"])].append(int(qid))
        k = (q["name"], q["classes"], q.get("races"))
        newest[k] = max(newest.get(k, 0), int(qid))
    forever = set(newest.values())
    gave = defaultdict(set)   # (quest name, class bit) -> the slots its Classic quests gave
    classic = []              # (item id, its Classic chain quests)
    for iid, it in FI.items():
        if it.get("class") != 4 or not _t05_tok(it.get("name")): continue
        qs = [q for q in it.get("questRewards") or [] if q not in forever and (FQ.get(str(q)) or {}).get("name") in T05_QUESTS]
        if not qs: continue
        classic.append((iid, qs))
        for q in qs: gave[(FQ[str(q)]["name"], FQ[str(q)].get("classes"))].add(_t05_slot(iid))
    sold = defaultdict(list)  # (class token, slot) -> WoW Forever's pieces
    for iid, it in FI.items():
        if it.get("class") != 4 or int(iid) < 200000: continue
        tok = _t05_tok(it.get("name"))
        if tok and any((FN.get(str(v)) or {}).get("name") in T05_SELLERS for v in it.get("vendors") or []): sold[(tok, _t05_slot(iid))].append(iid)
    given = 0
    for (name, bit), ids in quests.items():
        for qid in ids:
            if qid not in forever: continue
            for slot in gave.get((name, bit), ()):
                for iid in sold.get((T05_BIT[bit], slot), ()):
                    FI[iid]["questRewards"] = sorted(set(FI[iid].get("questRewards") or []) | {qid}); given += 1
    for iid, qs in classic:
        FI[iid]["questRewards"] = [q for q in FI[iid]["questRewards"] if q not in qs]
        T05_GONE.add(int(iid))
    print("Tier 0.5: WoW Forever's quests give %d pieces (%d quest rewards); %d Classic pieces left out" % (
        len({i for v in sold.values() for i in v if FI[i].get("questRewards")}), given, len(classic)), file=sys.stderr)
_t05_forever()
for _iid, _it in FI.items():
    if _it.get("class") != 4: continue
    _quest = any((FQ.get(str(_q)) or {}).get("name") in T05_QUESTS for _q in _it.get("questRewards") or [])
    _sold = any((FN.get(str(_v)) or {}).get("name") in T05_SELLERS for _v in _it.get("vendors") or [])
    if not (_quest or _sold): continue
    for _mark, _tok in T05_MARK:
        if _mark in (_it.get("name") or ""):
            T05_CLASS[int(_iid)] = _tok
            if _quest: T05_REWARD.add(int(_iid))
            break
# two Blackrock Spire bosses QuestieDB has no zone for: Gizrul the Slavener (Halycon's lair, Lower) and Gyth (Rend's mount, Upper); they drop Tier 0 shoulders
for _nid in ("10268", "10339"):
    if _nid in FN and not FN[_nid].get("zone"): FN[_nid]["zone"] = 1583
FO = fv.get("objects") or {}

WS = {}   # wowsims: item id -> its sources, for the pieces QuestieDB has no source for (see --wowsims above)
WS_ZONE = {}
WS_NPC = {}
if WOWSIMS:
    _w = json.load(open(WOWSIMS))
    WS_ZONE = {int(z["id"]): z["name"] for z in _w.get("zones", [])}
    WS_NPC = {int(n["id"]): n for n in _w.get("npcs", [])}
    WS_SET = {}   # item id -> (item set id, set name): wowsims's, from the client's ItemSparse
    WS_NAME = {int(_it["id"]): _it.get("name") for _it in _w.get("items", []) if _it.get("name")}
    _cls_fixed = 0
    for _it in _w.get("items", []):
        WS[int(_it["id"])] = _it.get("sources") or []
        if _it.get("setId"): WS_SET[int(_it["id"])] = (int(_it["setId"]), _it.get("setName") or "")
        # (the classes a piece is for, where LibItemDB has none: its class list is from a client build older than the
        # raids, so Forever's raid tier sets would be every cloth wearer's)
        _d = items.get(int(_it["id"]))
        if _d and _it.get("classAllowlist") and int(_d.get("AllowableClass") or -1) in (-1, 0):
            _d["AllowableClass"] = str(sum(1 << (int(c) - 1) for c in _it["classAllowlist"]))
            _cls_fixed += 1
    print("wowsims: the classes of %d pieces LibItemDB has none for" % _cls_fixed, file=sys.stderr)
else:
    WS_SET, WS_NAME = {}, {}

def L(v):
    """Questie lists can arrive as dicts with string keys."""
    if v is None: return []
    if isinstance(v, dict): return [v[k] for k in sorted(v, key=lambda x: int(x))]
    return v

# ---------------------------------------------------------------------------
# Zones and dungeons
# ---------------------------------------------------------------------------
AREA = {1: "Dun Morogh", 3: "Badlands", 4: "Blasted Lands", 8: "Swamp of Sorrows", 10: "Duskwood", 11: "Wetlands", 12: "Elwynn Forest",
  14: "Durotar", 15: "Dustwallow Marsh", 16: "Azshara", 17: "The Barrens", 28: "Western Plaguelands", 33: "Stranglethorn Vale",
  36: "Alterac Mountains", 38: "Loch Modan", 40: "Westfall", 41: "Deadwind Pass", 44: "Redridge Mountains", 45: "Arathi Highlands",
  46: "Burning Steppes", 47: "The Hinterlands", 51: "Searing Gorge", 85: "Tirisfal Glades", 130: "Silverpine Forest",
  139: "Eastern Plaguelands", 141: "Teldrassil", 148: "Darkshore", 215: "Mulgore", 267: "Hillsbrad Foothills", 331: "Ashenvale",
  357: "Feralas", 361: "Felwood", 400: "Thousand Needles", 405: "Desolace", 406: "Stonetalon Mountains", 440: "Tanaris",
  490: "Un'Goro Crater", 493: "Moonglade", 618: "Winterspring", 1377: "Silithus", 1497: "Undercity", 1519: "Stormwind City",
  1537: "Ironforge", 1769: "Timbermaw Hold", 1637: "Orgrimmar", 1638: "Thunder Bluff", 1657: "Darnassus", 2597: "Alterac Valley"}
DUNGEON = {}
dsrc = open(qdb_dir + "/support/Forever/Zones/dungeons.lua", encoding="utf-8").read()
for m in re.finditer(r'\[(\d+)\] = \{"([^"]+)",(?:\{([\d,]*)\}|nil)', dsrc):
    DUNGEON[int(m.group(1))] = m.group(2)
    for alt in (m.group(3) or "").split(","):
        if alt: DUNGEON[int(alt)] = m.group(2)
RAIDS = {"Molten Core", "Blackwing Lair", "Onyxia's Lair", "Zul'Gurub", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj", "Naxxramas",
         "The Barrow Deeps", "Barrow Deeps", "Hyjal Summit", "Scarlet Enclave",
         "Utgarde Keep"}  # (raid loot is never leveling gear; Utgarde: not a classic-level dungeon)
HORDE_FAR = {"The Stockade"}  # inside Stormwind
# Alliance home zones: no quest rewards, rare mobs or vendors from there for the Horde
ALLIANCE_ZONES = {"Dun Morogh", "Elwynn Forest", "Teldrassil", "Darkshore", "Westfall", "Loch Modan", "Redridge Mountains",
                  "Duskwood", "Stormwind City", "Ironforge", "Darnassus"}
# Horde home zones and Horde-only dungeons: nothing from there for the Alliance
HORDE_ZONES = {"Durotar", "Mulgore", "Tirisfal Glades", "Silverpine Forest", "Orgrimmar", "Thunder Bluff", "Undercity"}
HORDE_FAR_A = {"Ragefire Chasm", "Ruins of Lordaeron", "Krol'dok Stronghold"}
# WoW Forever's new zones (their quests are filed under the zone's sub-areas) and sub-areas of the old ones
_UI = {int(a): int(b) for a, b in re.findall(r'\[(\d+)\]\s*=\s*(\d+)', open(qdb_dir + "/support/Forever/Zones/areaIdToUiMapId.lua").read())}
NEW_ZONE_BY_MAP = {2548: "Riverglades", 2482: "Mount Hyjal", 2652: "Shen'dralas"}
NEW_AREA = {16593: "Zephras Isle", 616: "Mount Hyjal", 16651: "Shen'dralas"}
try:
    PARENT = {int(a): int(b) for a, b in re.findall(r'\[(\d+)\]\s*=\s*(\d+)', open(qdb_dir + "/support/Forever/Zones/subZoneToParentZone.lua").read())}
except OSError: PARENT = {}
def zone_name(z):
    if z is None: return None
    n = DUNGEON.get(z) or AREA.get(z) or NEW_AREA.get(z) or NEW_ZONE_BY_MAP.get(_UI.get(z))
    if not n and z in PARENT: n = DUNGEON.get(PARENT[z]) or AREA.get(PARENT[z]) or NEW_AREA.get(PARENT[z]) or NEW_ZONE_BY_MAP.get(_UI.get(PARENT[z]))
    return n

# ---------------------------------------------------------------------------
# Classes: weights, weapon model and proficiencies come from Classes/<Class>.lua
# ---------------------------------------------------------------------------
def lua_table(src, name):
    # a one-line table first ("P.weapons = { 0, 1, 4 }"), then a multi-line one closed by a "}" line
    m = re.search(r'^\w\.%s = \{([^\n]*)\}[^\n]*$' % name, src, re.M) or re.search(r'^\w\.%s = \{(.*?)^\}' % name, src, re.S | re.M)
    return m.group(1) if m else ''
def read_class(path):
    src = open(path, encoding='utf-8').read()
    tok = re.search(r'RG\.RegisterClass\("(\w+)"', src).group(1)
    name = re.search(r'name = "([^"]+)"', src).group(1)
    spec = re.search(r'spec = "([^"]+)"', src).group(1)
    w = {k: float(v) for k, v in re.findall(r'^\s*(\w+)\s*=\s*(-?[\d.]+),', lua_table(src, 'weights'), re.M)}
    model = re.search(r'\w\.model = "(\w+)"', src).group(1)
    weapons = {int(x) for x in re.findall(r'\d+', lua_table(src, 'weapons'))}
    armor = {int(a): int(b) for a, b in re.findall(r'\[(\d+)\]\s*=\s*(\d+)', lua_table(src, 'armor'))}
    bit = int(re.search(r'\w\.classBit = (\d+)', src).group(1))
    rel = re.search(r'\w\.relic = (\d+)', src)   # librams (7), idols (8), totems (9)
    shield = re.search(r'\w\.shield = true', src) is not None   # (can wear a shield: for ItemIndex.lua's classes, not the lists)
    # the levelling spec's weights from wowsims/forever (tools/sims/wowsims.py) go over the class file's own
    sim = os.path.join(os.path.dirname(path), "..", "tools", "sims", "weights.json")
    if os.path.exists(sim):
        sj = json.load(open(sim))
        key = sj.get("main", {}).get(tok)
        for k, v in (sj.get("weights", {}).get(tok, {}).get(key) or {}).items(): w[k] = float(v)
    return dict(tok=tok, name=name, spec=spec, w=w, model=model, weapons=weapons, armor=armor, bit=bit, relic=int(rel.group(1)) if rel else None,
                can_shield=shield)

STAT = {3: "AGI", 4: "STR", 5: "INT", 6: "SPI", 7: "STA"}
SCHOOL = {2: "SP_HOLY", 4: "SP_FIRE", 8: "SP_NATURE", 16: "SP_FROST", 32: "SP_SHADOW", 64: "SP_ARCANE"}
def stats_of(d):
    if d.get("_idb"): return defaultdict(float, d["_idb"]["stats"])
    s = defaultdict(float)
    for k in range(1, 11):
        t, v = int(d["stat_type%d" % k]), int(d["stat_value%d" % k])
        if t in STAT and v: s[STAT[t]] += v
    if int(d.get("armor") or 0) > 0: s["ARMOR"] += int(d["armor"])
    if int(d.get("block") or 0) > 0: s["BLOCKVAL"] += int(d["block"])
    for k in range(1, 6):
        sid, trig = int(d["spellid_%d" % k]), int(d["spelltrigger_%d" % k])
        if not sid or trig != 1: continue
        sp = spells.get(sid)
        if not sp: continue
        for e in (1, 2, 3):
            aura, bp, misc = int(sp["EffectApplyAuraName%d" % e]), int(sp["EffectBasePoints%d" % e]) + 1, int(sp["EffectMiscValue%d" % e])
            if aura == 99: s["AP"] += bp
            elif aura == 124: s["RAP"] += bp
            # WoW Forever merges melee and spell crit (and hit) into one stat: an item with both counts it once
            elif aura in (52, 57): s["CRIT"] = max(s["CRIT"], bp)
            elif aura in (54, 55): s["HIT"] = max(s["HIT"], bp)
            elif aura == 135: s["HEAL"] += bp
            elif aura == 85 and misc == 0: s["MP5"] += bp
            elif aura == 30 and misc == 95: s["DEF"] += bp     # Defense skill
            elif aura == 49: s["DODGE"] += bp
            elif aura == 47: s["PARRY"] += bp
            elif aura == 51: s["BLOCK"] += bp
            elif aura == 158: s["BLOCKVAL"] += bp
            elif aura == 13 and misc:
                if (misc & 126) == 126: s["SP"] += bp
                else:
                    for bitv, key in SCHOOL.items():
                        if misc & bitv: s[key] += bp
    return s

def weapon(d):
    if d.get("_idb"):
        it = d["_idb"]
        if it["dps"] > 0: return it["dps"], it["speed"] or (int(d.get("delay") or 0) / 1000.0)
        if "delay" not in d: return 0, 0
    delay = int(d["delay"]) / 1000.0
    if delay <= 0: return 0, 0
    dmg = sum((float(d["dmg_min%d" % k]) + float(d["dmg_max%d" % k])) / 2 for k in range(1, 6))
    return dmg / delay, delay

MULT_2H = {"2H": 1, "DW": 0.75, "ranged": 1, "caster": 0, "feral": 1, "tank": 0.6}
MULT_1H = {"2H": 0.55, "DW": 1, "ranged": 0.55, "caster": 0, "feral": 0.55, "tank": 1}
# Level scaling, as RG.LevelFactor in Core.lua: the weights are level-60 values, and crit, hit, haste, dodge... are worth
# less Strength or Attack Power lower down, in step with a typical character's Attack Power plus 14 x weapon DPS
LEVEL_SCALED = {"CRIT", "HIT", "HASTE", "RHASTE", "EXPERTISE", "SCRIT", "DODGE", "PARRY", "BLOCK", "DEF"}
def level_factor(lvl):
    return max(0.15, min(1.0, (lvl + 4) / 64.0))

# Agility and Intellect, as RG.EffWeight in Core.lua: for a damage spec most of their worth is the crit they give, so
# that part scales with level too; the Attack Power Agility gives (Rogue 1, Cat 1, Hunter 2 ranged) stays
AGI_AP = {"ROGUE": {"AP": 1}, "DRUID": {"AP": 1}, "HUNTER": {"RAP": 2}}
def eff_weight(W, k, f, cls):
    v = W.get(k, 0)
    if k in LEVEL_SCALED: return v * f
    if k in ("AGI", "INT") and v > 0 and (W.get("AP") == 1 or W.get("RAP") == 1):
        flat = sum(per * W.get(st, 0) for st, per in AGI_AP.get(cls or "", {}).items()) if k == "AGI" else 0
        flat = min(v, flat)
        return flat + (v - flat) * f
    return v

def score(d, slot, C, lvl=60, f=None):
    """Same formula as RG.Score in Core.lua, for a character of level lvl (or with level factor f)."""
    W, model = C["w"], C["model"]
    s = stats_of(d)
    if f is None: f = level_factor(lvl)
    v = sum(eff_weight(W, k, f, C.get("tok")) * s[k] for k in s)
    # what the item gives beyond its armor value (and, except for tanks, beyond Stamina)
    stat_only = v - W.get("ARMOR", 0) * s.get("ARMOR", 0)
    if C.get("kind") != "tank": stat_only -= W.get("STA", 0) * s.get("STA", 0)
    # a relic's effect changes one of your spells, which no stat weight measures: rank relics by item level
    # (RG.Score in Core.lua does the same for the relic slot)
    if slot == "Relic" and v <= 0:
        v = int(d.get("ItemLevel") or 0) * 0.5
        stat_only = v
    dps, speed = weapon(d)
    if dps > 0:
        if slot == "Ranged": v += dps * W.get("RANGED_DPS", 0)
        elif slot == "2H":
            v += dps * W.get("WEAPON_DPS", 0) * MULT_2H[model]
            if model == "2H" and speed > 3.0: v += (speed - 3.0) * 10 * W.get("SLOW_BONUS", 0)
        elif slot == "Off Hand": v += dps * W.get("WEAPON_DPS", 0) * (0.5 if model == "DW" else 0)
        else:
            v += dps * W.get("WEAPON_DPS", 0) * MULT_1H[model]
            if model == "DW" and speed > 2.6: v += (speed - 2.6) * 10 * W.get("SLOW_BONUS", 0)
    return v, s, stat_only

ARMOR_INV = {1: "Head", 2: "Neck", 3: "Shoulder", 5: "Chest", 20: "Chest", 6: "Waist", 7: "Legs", 8: "Feet", 9: "Wrist",
             10: "Hands", 11: "Ring", 12: "Trinket", 16: "Back"}
# Which weapon slots each model gets a list for
MODEL_SLOTS = {"2H": {"2H"}, "DW": {"Main Hand", "Off Hand"}, "ranged": {"Ranged", "2H"},
               "caster": {"2H", "Main Hand", "Off Hand", "Ranged"}, "feral": {"2H"}, "tank": {"Main Hand", "Off Hand"}}

RAID_RULE = False
def lower_armor(d, C, sub, eff):
    """Is this armor a lower type than the class could wear at that item level, for a spec that should skip it?"""
    if C["model"] == "caster": return False
    if int(d["entry"]) in SIM_LOW.get(C["tok"], ()): return False
    return any(t > sub and (lv or 1) <= max(1, eff) for t, lv in C["armor"].items())

def eligible(d, C):
    cls, sub, inv = int(d["class"]), int(d["subclass"]), int(d["InventoryType"])
    slots = MODEL_SLOTS[C["model"]]
    slot = None
    if cls == 2:
        if sub == 20: return None   # fishing poles are never a weapon upgrade
        if sub not in C["weapons"]: return None
        if inv == 17: slot = "2H"
        elif inv in (13, 21): slot = "Main Hand"
        elif inv == 22: slot = "Off Hand"
        elif inv in (15, 25, 26): slot = "Ranged"
        else: return None
        # (a Warrior's or Rogue's bow, gun or crossbow is listed only when it's in one of wowsims's best-in-slot sets for
        # the class: pick() keeps it off the upgrade path)
        if slot not in slots and not (slot == "Ranged" and int(d["entry"]) in (SIM_BIS.get(C.get("tok")) or {})): return None
    elif cls == 4 and inv == 28:   # a relic: the class's own kind (librams, idols, totems)
        if not C.get("relic") or sub != C["relic"]: return None
        slot = "Relic"
    elif cls == 4:
        if inv == 23:   # held in off-hand
            if "Off Hand" not in slots or C["model"] != "caster": return None
            slot = "Off Hand"
        elif inv == 14 and sub == 6:   # shield
            if not C.get("shield") or "Off Hand" not in slots: return None
            slot = "Off Hand"
        elif inv in ARMOR_INV:
            if sub in (1, 2, 3, 4) and inv != 16:
                lvl_from = C["armor"].get(sub)
                if lvl_from is None: return None
                # (a piece with no level requirement is judged by its item level, as pick() does: Tier 0.5's plate and mail has none)
                eff = int(d["RequiredLevel"]) or max(1, int(d["ItemLevel"]) - 5)
                if lvl_from > 1 and eff < lvl_from: return None
                # level 60 raid gear only: a lower armor type than the class wears (leather for a Warrior, cloth for a Hunter) loses armor,
                # so damage and tank specs skip it; healer and caster specs keep cloth and leather spell gear. (Levelling lists keep
                # lower types: mail and plate pieces are scarce, and early armor values are small.)
                if RAID_RULE and lower_armor(d, C, sub, eff): return None
            elif sub not in (0, 1): return None
            slot = ARMOR_INV[inv]
        else: return None
    else:
        return None
    ac, ar = int(d["AllowableClass"]), int(d["AllowableRace"])
    if ac not in (-1, 0) and not (ac & C["bit"]): return None
    # another class's Tier 0.5 piece (the item data has no class on them: see T05_CLASS)
    t5 = T05_CLASS.get(int(d["entry"]))
    if t5 and t5 != C["tok"]: return None
    if ar not in (-1, 0) and not (ar & 178): return None
    if int(d["Quality"]) < 2 or int(d["RandomProperty"]) != 0 or int(d["requiredhonorrank"]) != 0: return None
    return slot

RAID_ZONES = {2717, 2677, 2159, 1977, 3429, 3428, 3456, 19}  # MC, BWL, Onyxia, ZG, AQ, Naxx
def givers_of(q):
    st = q.get("start") or []
    if isinstance(st, dict): return L(st.get("1")), L(st.get("3"))
    st = L(st)
    return (L(st[0]) if len(st) > 0 else []), (L(st[2]) if len(st) > 2 else [])

def raid_item(iid):
    f = FI.get(str(iid))
    for nid in L(f and f.get("npcDrops")):
        n = FN.get(str(nid))
        if n and (n.get("zone") in RAID_ZONES or DUNGEON.get(n.get("zone")) in RAIDS): return True
    return False

def classic_raid_item(iid):
    """only raids WoW Forever lacks drop it (any other drop, or none known: no)"""
    f = FI.get(str(iid))
    drops = L(f and f.get("npcDrops"))
    if not drops: return False
    for nid in drops:
        n = FN.get(str(nid))
        if not n: return False
        z = n.get("zone")
        if not ((z in RAID_ZONES or DUNGEON.get(z) in RAIDS) and z != 2159 and DUNGEON.get(z) != "Onyxia's Lair"): return False
    return True

# quests that need a raid boss's drop to start or finish
RAID_QUESTS = {"The Lord of Blackrock", "The Nightmare Manifests", "Victory for the Horde", "The Savior of Kalimdor",
               "For All To See", "Celebrating Good Times",   # (the last two: after the Head of Onyxia's turn-in, Onyxia Tooth Pendant)
               "The Wrath of Neptulon"}   # (Darkwater Robes: its chain needs Elementium Ore, which only Blackwing Lair drops)
ANACHRONOS = 15192
LEGENDARY = -344   # QuestieDB's "Legendary" quests: Atiesh (Naxxramas, Ahn'Qiraj) and Thunderfury (Molten Core), raids WoW Forever lacks
HORDE = 2 | 16 | 32 | 128 | 8589934592   # Orc, Undead, Tauren, Troll, Skyborne (Horde)
ALLY = 1 | 4 | 8 | 64 | 4294967296       # Human, Dwarf, Night Elf, Gnome, Skyborne (Alliance)
CLASS_BIT = 2   # set per class below
def horde_quest(qid, ally=False):
    q = FQ.get(str(qid))
    if not q or q["name"] in RAID_QUESTS: return None
    races = q.get("races") or 0
    if races and not (int(races) & (ALLY if ally else HORDE)): return None
    classes = q.get("classes") or 0
    if classes and not (int(classes) & CLASS_BIT): return None
    z = q.get("zone")
    if z in RAID_ZONES or DUNGEON.get(z) in RAIDS or z == LEGENDARY: return None
    if z == 1377 and (q.get("reqLevel") or 0) >= 60: return None  # Silithus: Ahn'Qiraj war quests
    givers, starters = givers_of(q)
    if any(raid_item(i) for i in starters): return None  # e.g. Head of Nefarian / Onyxia
    # Anachronos (Tanaris): the Signet Ring of the Bronze Dragonflight's ranks need Brood of Nozdormu reputation, which only
    # Ahn'Qiraj gives
    if ANACHRONOS in givers: return None
    # an objective item only a raid WoW Forever lacks drops (The Qiraji Conqueror's Qiraji Lord's Insignia, Ahn'Qiraj);
    # Onyxia's Lair is one of WoW Forever's raids
    if any(classic_raid_item(o[0] if isinstance(o, list) else o) for o in L(q.get("objItems"))): return None
    if givers:
        ok = False
        for g in givers:
            n = FN.get(str(g))
            # (a giver with no faction in the data talks to both sides, Highlord Taelan Fordring or Princess Moira say: the
            # quest's races decide)
            if n and (("A" if ally else "H") in (n.get("faction") or "") or not n.get("faction")): ok = True
        if not ok: return None
    return q

def ws_extra(iid):
    """What wowsims knows about a piece QuestieDB lists no source for (--wowsims): quest ids, NPC ids that drop it (normal
    difficulty only, a named NPC) and NPC ids that sell it. They go through the very same checks as QuestieDB's own (a Horde
    (Alliance) quest the class can take, a 5-player dungeon boss, a vendor of your faction that isn't a PvP or reputation
    quartermaster), so wowsims only widens what is known, never what is allowed. A piece wowsims lists as PvP or a reputation
    reward is left alone."""
    srcs = WS.get(iid) or []
    if not srcs or any("pvp" in x or "rep" in x for x in srcs): return None
    ex = {"quests": [], "drops": [], "vendors": [], "dz": {}}
    for x in srcs:
        if "quest" in x and x["quest"].get("id"): ex["quests"].append(int(x["quest"]["id"]))
        elif "soldBy" in x and x["soldBy"].get("npcId"): ex["vendors"].append(int(x["soldBy"]["npcId"]))
        elif "drop" in x and x["drop"].get("npcId") and x["drop"].get("difficulty") in (1, None):
            ex["drops"].append(int(x["drop"]["npcId"]))
            # (where it drops: QuestieDB has no zone for a summoned boss, Lord Valthalak in Blackrock Spire say)
            if x["drop"].get("zoneId"): ex["dz"][int(x["drop"]["npcId"])] = int(x["drop"]["zoneId"])
    return ex if (ex["quests"] or ex["drops"] or ex["vendors"]) else None

def boss_rank(nid, n):
    """an NPC's rank, for telling a dungeon's bosses (and elites) from its trash: QuestieDB's, else cMaNGOS's for the same
    creature, else 1 for a name the game client lists as a dungeon boss"""
    r = (n or {}).get("rank") or 0
    if r: return r
    r = CM_RANK.get(int(nid), 0)
    if r: return r
    return 1 if (n or {}).get("name") in ENCOUNTER_NAMES else 0
def idb_extra(iid):
    """What LibItemDB's place data knows about a piece neither QuestieDB nor wowsims lists a source for (--itemdb): the
    quests that reward it (WoW Forever's new rewards for old quests: Bad Hat from Deadliest Catch), the vendors and, for
    WoW Forever's own items, the NPCs that drop it, through the very same checks as QuestieDB's own (see ws_extra), for
    the NPCs and quests QuestieDB knows. (A Classic item's drops are QuestieDB's to say: LibItemDB's count the world-drop
    tables in, every Colossus in Silithus "dropping" a choker. A drop under 1% is left out too.)"""
    ex = {"quests": [], "drops": [], "vendors": [], "dz": {}}
    for kind, xid, n in IDB_PLACES.get(int(iid)) or ():
        if kind == "q" and n and str(n) in FQ: ex["quests"].append(n)
        elif kind == "v" and str(xid) in FN: ex["vendors"].append(xid)
        elif kind == "d" and int(iid) >= 200000 and str(xid) in FN and (n is None or n >= 1): ex["drops"].append(xid)
    return ex if (ex["quests"] or ex["drops"] or ex["vendors"]) else None

# boss_loot.json (next to this script): boss drops of WoW Forever's newest dungeons that neither QuestieDB nor wowsims
# has a source for yet, taken from a published loot table and checked item by item against the game's own item data
# (every name must be exactly one item). {dungeon: {boss: [item names]}}
BOSS_LOOT = {}
_bl = os.path.join(os.path.dirname(os.path.abspath(__file__)), "boss_loot.json")
if os.path.exists(_bl):
    _byname = defaultdict(list)
    for _i, _d in items.items(): _byname[_d["name"].lower()].append(_i)
    for _dn, _bosses in json.load(open(_bl, encoding="utf-8")).items():
        for _b, _names in _bosses.items():
            for _n in _names:
                _ids = _byname.get(_n.lower(), [])
                if len(_ids) != 1: sys.exit("boss_loot.json: %r matches %d items" % (_n, len(_ids)))
                BOSS_LOOT.setdefault(_ids[0], (_dn, _b))

def sources(iid, ally=False):
    if int(iid) in T05_GONE: return []
    out = _sources(iid, ally)
    # (--wowsims-bis: wowsims's sources for its own best-in-slot pieces only, the rest of the lists as QuestieDB has them)
    if not out and WS and (not WS_BIS_ONLY or int(iid) in BIS_ANY):
        ex = ws_extra(iid)
        if ex: out = _sources(iid, ally, ex)
    if not out and IDB_PLACES:
        ex = idb_extra(iid)
        if ex: out = _sources(iid, ally, ex)
    if not out and int(iid) in BOSS_LOOT:
        dn, b = BOSS_LOOT[int(iid)]
        if not (ally and dn in HORDE_FAR_A): out = [{"how": "Dungeon", "lvl": 0, "src": b, "zone": dn}]
    return out

def _sources(iid, ally=False, ex=None):
    other = HORDE_ZONES if ally else ALLIANCE_ZONES
    far = HORDE_FAR_A if ally else HORDE_FAR
    f = FI.get(str(iid))
    if ex:
        f = dict(f or {}); f["questRewards"] = L(f.get("questRewards")) + [q for q in ex["quests"] if q not in L(f.get("questRewards"))]
        f["npcDrops"] = L(f.get("npcDrops")) + [n for n in ex["drops"] if n not in L(f.get("npcDrops"))]
        f["vendors"] = L(f.get("vendors")) + [v for v in ex["vendors"] if v not in L(f.get("vendors"))]
    if not f: return []
    out = []
    for qid in L(f.get("questRewards")):
        q = horde_quest(qid, ally)
        if q:
            z = q.get("zone")
            zname = zone_name(z) if isinstance(z, int) and z > 0 else None
            giver = None
            gv, _ = givers_of(q)
            if gv:
                n = FN.get(str(gv[0])); giver = n and n.get("name")
            if zname in other: continue
            out.append({"how": "Quest", "lvl": q.get("level") or q.get("reqLevel") or 0, "req": q.get("reqLevel") or 0,
                        "src": q["name"] + (" (" + giver + ")" if giver else ""), "zone": zname or "", "quest": q["name"], "q": int(qid)})
    drops = L(f.get("npcDrops"))
    # a chest inside a dungeon that holds it (only a few chests: not the random loot of every strongbox in the world)
    objs = L(f.get("objectDrops"))
    if 0 < len(objs) <= 3:
        for oid in objs:
            o = FO.get(str(oid))
            d = o and DUNGEON.get(o.get("zone"))
            if not d or d in RAIDS or d in far: continue
            out.append({"how": "Chest", "lvl": 0, "src": o["name"], "zone": d})
            break
    if 0 < len(drops) <= 4:
        for nid in drops:
            n = FN.get(str(nid))
            if not n: continue
            # (QuestieDB lists a supply officer's or quartermaster's wares as drops too: that is a purchase, shown below)
            if int(nid) in set(int(v) for v in L(f.get("vendors"))) and re.search(r"Supply Officer|Quartermaster", n.get("sub") or ""): continue
            z = n.get("zone") or (ex["dz"].get(int(nid)) if ex else None)
            d = DUNGEON.get(z)
            if d:
                if d in RAIDS or d in far: continue
                # (QuestieDB gives some bosses rank 0; a named NPC wowsims lists for the item counts as the boss)
                if boss_rank(nid, n) < 1 and not (ex and int(nid) in ex["drops"]): continue
                out.append({"how": "Dungeon", "lvl": n.get("maxLevel") or 0, "src": n["name"], "zone": d, "bl": n.get("maxLevel") or 0})
            elif (n.get("rank") or 0) in (1, 2, 4) and len(drops) <= 2 and AREA.get(z) and AREA.get(z) not in other:
                out.append({"how": "Rare mob", "lvl": n.get("maxLevel") or 0, "src": n["name"], "zone": zone_name(z) or "", "bl": n.get("maxLevel") or 0})
    d = items.get(int(iid)) or {}
    # a Bind on Equip piece that drops (green or better): anyone can sell it, so it's on the Auction House too.
    # Many mobs: a world drop. A few: named after them (and still an Auction House find). Not raid loot, and not
    # random-enchant pieces ("of the Bear"): those are many items in one, and the add-on finds them on the
    # Auction House itself.
    if drops and str(d.get("bonding")) == "2" and int(d.get("Quality") or 0) >= 2 and int(d.get("RandomProperty") or 0) == 0:
        zs = [FN.get(str(n), {}).get("zone") for n in drops]
        if not any(z in RAID_ZONES or DUNGEON.get(z) in RAIDS for z in zs):
            if len(drops) > 4: out.append({"how": "BoE", "lvl": 0, "src": "World drop", "zone": "Auction House"})
            else:
                n0 = FN.get(str(drops[0])) or {}
                zn = DUNGEON.get(n0.get("zone")) or zone_name(n0.get("zone")) or ""
                if zn not in other:
                    out.append({"how": "BoE", "lvl": 0, "src": "Drops from " + (n0.get("name") or "a mob") + (" and others" if len(drops) > 1 else ""),
                                "zone": "Auction House" + (" · " + zn if zn else "")})
    rep_rank = int(d.get("RequiredReputationRank") or 0) if int(d.get("RequiredReputationFaction") or 0) else 0
    for vid in sorted(set(int(v) for v in L(f.get("vendors"))) | VEND.get(int(iid), set())):
        n = FN.get(str(vid))
        sub = (n.get("sub") or "") if n else ""
        # (a neutral reputation's quartermaster, like the Timbermaw's, has no faction in the data: open to both)
        fac = (n.get("faction") or ("AH" if (rep_rank and not n.get("sub")) else "")) if n else ""
        if not (n and ("A" if ally else "H") in fac and (zone_name(n.get("zone")) or "") not in other): continue
        # PvP: ranks and battleground reputations are not leveling gear
        if re.search(r"Legionnaire|Battlemaster|Warsong|Defilers|League of Arathor|Silverwing", sub): continue
        if rep_rank or re.search(r"Quartermaster", sub):
            # a reputation reward: bought once you're friendly enough with them
            if not rep_rank: continue
            out.append({"how": "Reputation", "lvl": 0, "src": n["name"], "zone": (sub or "Quartermaster") + " · " + REP_RANK.get(rep_rank, "Friendly") + " · " + (zone_name(n.get("zone")) or "")})
        else:
            out.append({"how": "Vendor", "lvl": 0, "src": n["name"], "zone": zone_name(n.get("zone")) or ""})
    return out
REP_RANK = {3: "Neutral", 4: "Friendly", 5: "Honored", 6: "Revered", 7: "Exalted"}

# ---------------------------------------------------------------------------
# Crafted gear: what the gear professions make, the skill it takes and where the recipe comes from
# (a trainer, a vendor of your faction, a quest, or a dungeon boss; recipes that are only a rare
# world drop are left out, since nobody can plan on them)
# ---------------------------------------------------------------------------
PROF = {164: "Blacksmithing", 165: "Leatherworking", 197: "Tailoring", 202: "Engineering", 333: "Enchanting"}
# The Merchant's Favor recipe vendors (Waylaid Crates): Horde at the Crossroads, Alliance at Three Corners (Redridge).
# What a recipe costs there and the standing it needs, by profession and skill (method.gg and wowhandbook.com,
# November 2026: "Azeroth Commerce Authority and Durotar Supply and Logistics Reputation Guide", "Merchant's Favor")
MF_VENDORS = {248197, 248201, 248202, 248199, 248200, 256730, 256734, 256735, 256732, 256733}
MF_PRICE = {   # profession: [(highest skill, favor, standing), ...]
    "Blacksmithing": [(125, 30, None), (210, 60, "Friendly"), (250, 90, "Honored"), (300, 120, "Honored")],
    "Leatherworking": [(125, 30, None), (210, 60, "Friendly"), (300, 90, "Honored")],
    "Tailoring": [(125, 30, None), (215, 60, "Friendly"), (300, 90, "Honored")],
    "Enchanting": [(140, 45, None), (220, 120, "Friendly"), (275, 180, "Honored"), (300, 240, "Honored")],
    "Engineering": [(145, 45, None), (200, 180, "Friendly"), (285, 270, "Honored"), (300, 360, "Honored")],
}
def mf_note(prof, sk):
    for top, cost, rank in MF_PRICE.get(prof, []):
        if sk <= top: return "%d favor%s" % (cost, (" at " + rank) if rank else "")
    return "Merchant's Favor"
FR = fv.get("recipes") or {}
def craft_of(spell_id, depth=0):
    """The item a spell makes, following 'learn' spells to the craft they teach."""
    sp = spells.get(spell_id)
    if not sp or depth > 2: return None
    if int(sp["Effect1"]) == 24 and int(sp["EffectItemType1"] or 0): return int(sp["EffectItemType1"])
    if int(sp["Effect1"]) == 36 and int(sp["EffectTriggerSpell1"] or 0): return craft_of(int(sp["EffectTriggerSpell1"]), depth + 1)
    return None
CRAFT = defaultdict(list)   # item made -> [ {prof, sk, spec, rec, recA(lliance-ok), recH} ]
for sid, (sk, val) in TRAINER.items():
    it = craft_of(sid)
    if it and sk in PROF: CRAFT[it].append({"prof": PROF[sk], "sk": val, "spec": None, "rec": "Trainer", "H": True, "A": True})
def recipe_source(rid, ally, prof=None, sk=0):
    f = FR.get(str(rid))
    if not f: return None
    other = HORDE_ZONES if ally else ALLIANCE_ZONES
    for vid in L(f.get("vendors")):
        n = FN.get(str(vid))
        # (not reputation quartermasters: those plans take raid materials or exalted standing)
        if n and ("A" if ally else "H") in (n.get("faction") or "") and (zone_name(n.get("zone")) or "") not in other \
           and not re.search(r"Quartermaster|Supply Officer|Brotherhood|Argent Dawn|Cenarion|Zandalar|Timbermaw|Brood", n.get("sub") or ""):
            z = zone_name(n.get("zone"))
            if int(vid) in MF_VENDORS:   # Waylaid Crates: paid in Merchant's Favor
                return "Merchant's Favor: " + n["name"] + (" (" + z + ")" if z else "") + " · " + mf_note(prof, sk)
            return "Vendor: " + n["name"] + (" (" + z + ")" if z else "")
    for qid in L(f.get("questRewards")):
        q = horde_quest(qid, ally)
        if q: return "Quest: " + q["name"]
    drops = L(f.get("npcDrops"))
    if 0 < len(drops) <= 3:
        for nid in drops:
            n = FN.get(str(nid))
            d = n and DUNGEON.get(n.get("zone"))
            if d and d not in RAIDS and boss_rank(nid, n) >= 1: return "Dungeon: " + n["name"] + " (" + d + ")"
    elif drops:
        return dungeon_bosses(drops, ally)
    return None
def dungeon_bosses(drops, ally):
    """WoW Forever's own patterns (the Filigreed robes, leggings and circlets) drop from the bosses of several dungeons of
    about the same level: named by those dungeons, lowest first. Not when any mob outside a dungeon drops it (a world drop)."""
    far = HORDE_FAR_A if ally else HORDE_FAR
    lvl = {}
    for nid in drops:
        n = FN.get(str(nid))
        if not n or not n.get("zone"): continue
        d = DUNGEON.get(n.get("zone"))
        if not d or d in RAIDS or boss_rank(nid, n) < 1: return None
        if d in far: continue
        lvl[d] = min(lvl.get(d, 99), n.get("maxLevel") or 99)
    if not lvl: return None
    ds = sorted(lvl, key=lambda d: (lvl[d], d))
    return "Dungeon: bosses of " + (" and ".join(ds) if len(ds) <= 2 else ", ".join(ds[:2]) + " and %d more" % (len(ds) - 2))
for rid, d in items.items():
    if int(d["class"]) != 9: continue
    sk = int(d["RequiredSkill"] or 0)
    if sk not in PROF: continue
    made = None
    for k in range(1, 6):
        sid = int(d["spellid_%d" % k] or 0)
        if sid and sid != 483: made = made or craft_of(sid)
    if not made: continue
    spec = int(d.get("requiredspell") or 0)
    spec_name = spells[spec]["SpellName"] if spec in spells else None
    CRAFT[made].append({"prof": PROF[sk], "sk": int(d["RequiredSkillRank"] or 0), "spec": spec_name, "rid": rid})
# WoW Forever's own crafts, from the game client's tables (--wago)
WAGO_CRAFTS = 0
IMBUE = {}   # item -> (the item you use, the piece you use it on)
# ---------------------------------------------------------------------------
# WoW Forever's raids (Blizzard: The Barrow Deeps, Hyjal Summit and Onyxia's Lair open on December 9, 2026; the Scarlet
# Enclave later, no date yet). Molten Core, Blackwing Lair, Zul'Gurub, Ahn'Qiraj and Naxxramas are not in WoW Forever:
# their Classic loot is on no list. A raid's bosses come from the game client's own "Conqueror"
# achievement for it (--wago); its loot only from WoW Forever's own data: a piece the game client has (LibItemDB) that
# QuestieDB or LibItemDB says one of those bosses drops. (None of Classic Onyxia's pieces is in the client: its loot
# waits for WoW Forever's data like the others'.)
# ---------------------------------------------------------------------------
FOREVER_RAIDS = [   # name, players, where, the client's achievement for beating it, the day it opens
    ("The Barrow Deeps", 10, "Mount Hyjal", "Conqueror of the Deeps", "2026-12-09"),
    ("Hyjal Summit", 20, "Mount Hyjal", "Conqueror of the Wilds", "2026-12-09"),
    ("Onyxia's Lair", 40, "Dustwallow Marsh", "Conqueror of the Lair", "2026-12-09"),
]
RAIDS_LATER = [("Scarlet Enclave", "Confirmed for later: no date yet")]
F_RAID_BOSSES = {"Onyxia's Lair": ["Onyxia"]}   # raid -> its bosses, in the achievement's order (the client's, with --wago)
F_RAID_BOSS_ID = {10184: ("Onyxia's Lair", "Onyxia")}   # creature id -> (raid, boss)
# a boss the achievement leaves out: shown on the Raids page with its loot (RAID_ORDER's `optional`), never asked for to
# call the raid cleared (the user, 2026-12-28). Umbrinoth: wowsims/forever has the fight from logs and his 23 drops,
# ForeverDB names him as their source.
F_RAID_OPTIONAL = {"The Barrow Deeps": [(259913, "Umbrinoth")]}
TRASH = "Raid trash"   # RAID_DROPS' key for what the raid's other creatures drop (RaidsPage.lua reads the same name)
if WAGO:
    import csv, gzip
    def _wago(name):
        path = os.path.join(WAGO, name + ".csv")
        fh = open(path, encoding="utf-8") if os.path.exists(path) else gzip.open(path + ".gz", "rt", encoding="utf-8")
        return csv.DictReader(fh)
    makes = defaultdict(set)                     # craft spell -> items it creates
    for r in _wago("SpellEffect"):
        if r["Effect"] == "24" and int(r["EffectItemType"] or 0): makes[int(r["SpellID"])].add(int(r["EffectItemType"]))
    effect_spell = {r["ID"]: int(r["SpellID"] or 0) for r in _wago("ItemEffect")}
    item_class = {int(r["ID"]): int(r["ClassID"] or 0) for r in _wago("Item")}
    sparse = {int(r["ID"]): r for r in _wago("ItemSparse")}
    taught_by = defaultdict(list)                # craft spell -> recipe items that teach it
    for r in _wago("ItemXItemEffect"):
        it = int(r["ItemID"])
        if item_class.get(it) == 9: taught_by[effect_spell.get(r["ItemEffectID"], 0)].append(it)
    for it, r in sparse.items():               # the client knows each item's binding
        if it in items and items[it].get("_idb") and int(r.get("Bonding") or 0): items[it]["bonding"] = str(r["Bonding"])
    for r in _wago("SkillLineAbility"):
        sk_line, spell = int(r["SkillLine"] or 0), int(r["Spell"] or 0)
        if sk_line not in PROF: continue
        for made in makes.get(spell, ()):
            if made not in items: continue
            known = CRAFT.get(made, [])
            recs = [rid for rid in taught_by.get(spell, []) if int(sparse.get(rid, {}).get("RequiredSkill") or 0) == sk_line]
            if recs:
                for rid in recs:
                    if any(c.get("rid") == rid for c in known): continue
                    CRAFT[made].append({"prof": PROF[sk_line], "sk": int(sparse[rid].get("RequiredSkillRank") or 0), "spec": None, "rid": rid})
                    WAGO_CRAFTS += 1
            elif int(r["MinSkillLineRank"] or 0) > 1 and not any(c.get("rec") == "Trainer" for c in known):
                # no recipe item teaches it: the trainer does
                CRAFT[made].append({"prof": PROF[sk_line], "sk": int(r["MinSkillLineRank"]), "spec": None, "rec": "Trainer", "H": True, "A": True})
                WAGO_CRAFTS += 1
    print("wago (WoW Forever client tables): %d more ways to craft gear" % WAGO_CRAFTS, file=sys.stderr)
    # gear made by using an item on another piece (a Mage's Scroll of Wit on a Witchblade makes Wit's Edge; the Eye of
    # Sulfuras on the Sulfuron Hammer makes Sulfuras): for ItemIndex.lua's where. (Not a recipe: those are crafts.)
    used_by = defaultdict(list)                  # spell -> the items whose use casts it
    for r in _wago("ItemXItemEffect"):
        it = int(r["ItemID"])
        if item_class.get(it) != 9: used_by[effect_spell.get(r["ItemEffectID"], 0)].append(it)
    for r in _wago("SpellReagents"):
        sid = int(r["SpellID"] or 0)
        users = [u for u in used_by.get(sid, []) if not int((items.get(u) or {}).get("InventoryType") or 0)]
        if not users: continue
        reag = [int(r["Reagent_%d" % k] or 0) for k in range(8)]
        reag = [x for x in reag if x in items and int(items[x].get("InventoryType") or 0)]
        for made in makes.get(sid, ()):
            if made in items and reag and made not in reag: IMBUE[made] = (min(users), reag[0])
    print("wago: %d pieces made by using an item on another" % len(IMBUE), file=sys.stderr)
    # each WoW Forever raid's bosses: the game client's "Conqueror" achievement for it lists them (name and creature)
    _ach = [a for a in _wago("Achievement")]
    _crit = {r["ID"]: r for r in _wago("Criteria")}
    _kids = defaultdict(list)
    for r in _wago("CriteriaTree"): _kids[r["Parent"]].append(r)
    for _name, _size, _where, _title, _opens in FOREVER_RAIDS:
        for a in _ach:
            if a["Title_lang"] != _title: continue
            # (in the achievement's own order: the file's order put the Barrow Deeps' last boss first)
            for r in sorted(_kids.get(a["Criteria_tree"], []), key=lambda r: int(r.get("OrderIndex") or 0)):
                c, nm = _crit.get(r["CriteriaID"]), (r.get("Description_lang") or "").strip()
                if not c or not nm: continue
                F_RAID_BOSSES.setdefault(_name, [])
                if nm not in F_RAID_BOSSES[_name]: F_RAID_BOSSES[_name].append(nm)
                if c["Type"] == "0" and int(c["Asset"] or 0): F_RAID_BOSS_ID[int(c["Asset"])] = (_name, nm)
    print("wago: WoW Forever's raids: %s" % ", ".join("%s %d bosses" % (n, len(F_RAID_BOSSES.get(n, []))) for n, *_ in FOREVER_RAIDS), file=sys.stderr)
# LibItemDB's boss drops for WoW Forever's own instances (SourcesATT.lua): the Barrow Deeps' and Hyjal Summit's bosses by
# creature. A creature the achievement names by encounter instead (Time-Lost Battalion, Council of Thorns) is matched by
# the encounter's name, else by its place in the list, which follows the achievement's order.
ATT_DROPS = {}
if ITEMDB:
    ATT_DROPS, _att_bosses, _att_names = itemdb.att_sources(ITEMDB)
    for _raid, _npcs in _att_bosses.items():
        _ours = F_RAID_BOSSES.get(_raid)
        if not _ours: continue
        for _i, _nid in enumerate(_npcs):
            if _nid in F_RAID_BOSS_ID: continue
            _nm = _att_names.get(_nid)
            if _nm not in _ours: _nm = _ours[_i] if len(_npcs) == len(_ours) else None
            if _nm: F_RAID_BOSS_ID[_nid] = (_raid, _nm)
for _raid, _l in F_RAID_OPTIONAL.items():
    for _nid, _nm in _l: F_RAID_BOSS_ID[_nid] = (_raid, _nm)   # (after the match by place above, which counts the bosses)
# wowsims/forever's item database (MIT): every raid boss's loot with its creature, or the chest a boss leaves. A creature
# the achievement doesn't name is matched by its name ("Kathris" is Kathris the Haunted, "Ravus" Ravus and Darlissa).
# A chest goes with its boss: "Del'lynar's Effects" with Del'lynar Songwood, and the Cache of the Warden with Sonya
# Darkhallow (ForeverDB's drop table, 2026-12-22: the one container 651023 holds Sonya's Darkened Glaive, the Signet of
# Darkhallow and the leggings tokens, the leggings wowsims lists under the Cache of the Warden).
WS_CHEST = {"Cache of the Warden": "Sonya Darkhallow"}
# a creature of an encounter the achievement names by the encounter (Vaelorian is one of the Time-Lost Battalion: the
# Battalion's loot is his in ForeverDB, 2026-12-21).
WS_MEMBER = {"Vaelorian": "Time-Lost Battalion"}
WS_RAID = defaultdict(list)   # item id -> [(raid, boss)]
if WOWSIMS:
    _unmatched = set()
    def _ws_boss(raid, dr):
        bosses = F_RAID_BOSSES.get(raid, [])
        nid, other = int(dr.get("npcId") or 0), dr.get("otherName") or ""
        if nid in F_RAID_BOSS_ID and F_RAID_BOSS_ID[nid][0] == raid: return F_RAID_BOSS_ID[nid][1]
        if other == "Trash": return TRASH
        name = (WS_NPC.get(nid) or {}).get("name") or ""
        name = WS_MEMBER.get(name, name)
        if other:
            if other in WS_CHEST: name = WS_CHEST[other]
            elif other.endswith("'s Effects"): name = other[:-len("'s Effects")]
            elif not name: name = other   # (an encounter by its name: the Council of Thorns)
        if not name: return None
        for b in bosses:
            if b == name or b.startswith(name + " ") or b.endswith(" " + name): return b
        _unmatched.add("%s: %s" % (raid, name))
        return None
    for _iid, _srcs in WS.items():
        for _x in _srcs:
            _dr = _x.get("drop") or {}
            _raid = WS_ZONE.get(_dr.get("zoneId"))
            if _raid not in WS_RAID_NAMES: continue
            _b = _ws_boss(_raid, _dr)
            if _b and (_raid, _b) not in WS_RAID[_iid]: WS_RAID[_iid].append((_raid, _b))
    print("wowsims: %d raid drops%s" % (len(WS_RAID), (", bosses not matched: " + ", ".join(sorted(_unmatched))) if _unmatched else ""), file=sys.stderr)
def craft_source(iid, ally=False):
    """The easiest way to learn to make this item, or None."""
    best = None
    for c in CRAFT.get(iid, []):
        if c.get("rid"):
            rec = recipe_source(c["rid"], ally, c["prof"], c["sk"])
            if not rec: continue
        else: rec = c["rec"]
        cand = dict(c, rec=rec)
        if not best or (cand["rec"] == "Trainer") > (best["rec"] == "Trainer") or cand["sk"] < best["sk"]: best = cand
    if not best: return None
    # taught by a recipe from the Waylaid Crate vendors (Merchant's Favor)?
    mf = any(c.get("rid") and (recipe_source(c["rid"], ally, c["prof"], c["sk"]) or "").startswith("Merchant's Favor") for c in CRAFT.get(iid, []))
    d = items[iid]
    boe = int(d["bonding"]) != 1
    return {"how": "Crafted", "lvl": 0, "src": best["prof"] + (" (" + best["spec"] + ")" if best["spec"] else ""),
            "zone": ("Bind on Equip" if boe else "Bind on Pickup") + " · " + best["rec"],
            "prof": best["prof"], "sk": best["sk"], "boe": boe, "mf": mf}

# wowsims's professions (its proto Profession enum), for a crafted piece our recipe data doesn't know
WS_PROF = {2: "Blacksmithing", 3: "Enchanting", 4: "Engineering", 8: "Leatherworking", 11: "Tailoring"}
def recipe_word(prof): return {"Blacksmithing": "Plans", "Engineering": "Schematic", "Enchanting": "Formula"}.get(prof, "Pattern")
def recipe_anywhere(rid, ally, prof, sk):
    """Where a recipe comes from, reputation rewards and rare drops too (for a best-in-slot piece only: see bis_fallback)"""
    rec = recipe_source(rid, ally, prof, sk)
    if rec: return rec
    f = FR.get(str(rid)) or {}
    d = items.get(rid) or {}
    rank = int(d.get("RequiredReputationRank") or 0) if int(d.get("RequiredReputationFaction") or 0) else 0
    for vid in L(f.get("vendors")):
        n = FN.get(str(vid))
        if n and (("A" if ally else "H") in (n.get("faction") or "") or not n.get("faction")):
            z = zone_name(n.get("zone")) or DUNGEON.get(n.get("zone"))
            return "Vendor: " + n["name"] + (" (" + z + ")" if z else "") + \
                   ((" · " + ((n.get("sub") + ", ") if n.get("sub") else "") + REP_RANK.get(rank, "Friendly")) if rank else "")
    return recipe_word(prof) + ": a rare drop"
def bis_fallback(iid, ally):
    """A source for one of wowsims's best-in-slot pieces that the lists' rules give none: made from plans that are a rare drop
    or a reputation reward (someone of that profession makes it; on the Auction House when it binds on equip), or a piece
    that binds on equip and only drops at random (the Auction House)"""
    d = items.get(iid) or {}
    best = None
    for c in CRAFT.get(iid, []):
        rec = recipe_anywhere(c["rid"], ally, c["prof"], c["sk"]) if c.get("rid") else c["rec"]
        cand = dict(c, rec=rec)
        if not best or cand["sk"] < best["sk"]: best = cand
    if not best:
        for x in WS.get(iid) or []:
            p = WS_PROF.get((x.get("crafted") or {}).get("profession"))
            if p:
                best = {"prof": p, "sk": 0, "spec": None, "rec": recipe_word(p) + ": a rare drop"}
                break
    if best:
        boe = int(d.get("bonding") or 0) != 1
        return [{"how": "Crafted", "lvl": 0, "src": best["prof"] + (" (" + best["spec"] + ")" if best.get("spec") else ""),
                 "zone": ("Bind on Equip" if boe else "Bind on Pickup") + " · " + best["rec"],
                 "prof": best["prof"], "sk": best["sk"], "boe": boe, "mf": False}]
    # a battleground's or another reputation's quartermaster of your side (the lists leave PvP out of leveling gear)
    rank = int(d.get("RequiredReputationRank") or 0) if int(d.get("RequiredReputationFaction") or 0) else 0
    for vid in L((FI.get(str(iid)) or {}).get("vendors")):
        n = FN.get(str(vid))
        if n and ("A" if ally else "H") in (n.get("faction") or ""):
            return [{"how": "Reputation", "lvl": 0, "src": n["name"],
                     "zone": (n.get("sub") or "Quartermaster") + " · " + REP_RANK.get(rank, "Friendly") + " · " + (zone_name(n.get("zone")) or "")}]
    if str(d.get("bonding")) == "2" and int(d.get("RandomProperty") or 0) == 0:
        return [{"how": "BoE", "lvl": 0, "src": "World drop", "zone": "Auction House"}]
    m = many_drops(iid, ally)
    return [m] if m else []
def many_drops(iid, ally):
    """A piece many mobs drop, all in one place: a dungeon's bosses (Scholomance's Burial Shawl), or one zone's elites"""
    ids = [int(n) for n in L((FI.get(str(iid)) or {}).get("npcDrops"))]
    ex = ws_extra(int(iid)) if WS else None
    dz = ex["dz"] if ex else {}
    if ex: ids += [n for n in ex["drops"] if n not in ids]
    if len(ids) <= 4: return None
    ns = [FN.get(str(nid)) or {} for nid in ids]
    # (a mob with no zone in the data doesn't count against the others' one place)
    zs = {n.get("zone") or dz.get(nid) for n, nid in zip(ns, ids)} - {None, 0}
    if len(zs) != 1: return None
    z = zs.pop()
    dn = DUNGEON.get(z)
    if dn:
        if dn in RAIDS or dn in (HORDE_FAR_A if ally else HORDE_FAR): return None
        boss = all(boss_rank(nid, n) >= 1 for n, nid in zip(ns, ids))
        return {"how": "Dungeon", "lvl": 0, "src": "Several bosses" if boss else "Several mobs", "zone": dn,
                "bl": max(n.get("maxLevel") or 0 for n in ns) or None}
    zn = zone_name(z) if isinstance(z, int) else None
    if not zn or zn in (HORDE_ZONES if ally else ALLIANCE_ZONES): return None
    first = next((n["name"] for n in ns if n.get("name")), None)
    return {"how": "Rare mob", "lvl": 0, "src": (first + " and others") if first else "Elites", "zone": zn,
            "bl": max(n.get("maxLevel") or 0 for n in ns) or None}

# ---------------------------------------------------------------------------
# Pick the upgrades, class by class
# ---------------------------------------------------------------------------
def lua_str(s): return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'
ORDER = {"Quest": 0, "Dungeon": 1, "Vendor": 2, "Chest": 3, "Rare mob": 4, "Reputation": 5, "Crafted": 6, "BoE": 7}
# Tier sets: Tier 0 is each class's own dungeon set (item sets 181-189); Tier 0.5 is the Anthion Harmon / Mokvar / Deliana questline's
# and vendors' sets. Both are listed whole (every piece the class can get), not only where they beat the route's other gear.
T0_SETS = {"MAGE": 181, "PRIEST": 182, "WARLOCK": 183, "ROGUE": 184, "DRUID": 185, "HUNTER": 186, "SHAMAN": 187, "PALADIN": 188, "WARRIOR": 189}
T05_GIVERS = ("Anthion Harmon", "Mokvar", "Deliana")
# Pix Xizzix (Booty Bay) sells for Tarnished Undermine Real; WoW Forever's prices (every piece is listed, none is cut)
REAL_PRICE = {"Waist": 100, "Relic": 50, "Ring": 75, "Back": 75, "Trinket": 125}
PIX = "Pix Xizzix"
EXTRA = ("Crafted", "BoE")   # only listed when clearly better than what your route gives
src_cache = {}
# The Gear tab's "best from each source" view: every source falls in one of these groups
SRC_GROUP = {"Quest": "Quest", "Dungeon": "Dungeon", "Crafted": "Crafted", "BoE": "BoE"}
SRC_GROUPS = ("Quest", "Dungeon", "Crafted", "BoE", "Other")
# Weapon setups a leveling character can pick on the Gear tab besides the class's own (Classes/<Class>.lua
# model): two weapons, or a one-hander and a shield. Their weapon lists are generated with that setup's scoring.
SETUPS = {"WARRIOR": ("DW", "SB"), "PALADIN": ("SB",), "SHAMAN": ("SB",), "HUNTER": ("DW",)}
SETUP_MODEL = {"DW": "DW", "SB": "tank"}
WEAPON_SLOTS = {"2H", "Main Hand", "Off Hand"}

def at(c, lvl):
    """a candidate's score for a character of level lvl"""
    if "B" not in c: return c["score"]
    return c["A"] + c["B"] * level_factor(lvl)

def pick(C, lvl_from=5, ally=False, only_slots=None, alts=True):
    """The upgrade path for every slot plus the best quest reward and dungeon drop per
    5-level window, from lvl_from to 60. alts: also the best piece from each kind of source per
    window (marked alt, for the Gear tab's by-source view)."""
    global CLASS_BIT
    CLASS_BIT = C["bit"]
    cands = defaultdict(list)
    for iid, d in items.items():
        slot = eligible(d, C)
        if not slot: continue
        if only_slots and slot not in only_slots: continue
        # (not in the game: a piece LibItemDB's scan of the WoW Forever client doesn't have never loads there, "Loading
        # item 23126" on the 2nd spec's Gear Guide, the user's report of 2026-12-04: Classic's Scourge Invasion and Silithus
        # Templar drops. Forever's raid loot is held to the same rule in forever_raid_loot)
        if IDB and not d.get("_idb"): continue
        key = (iid, CLASS_BIT, ally)
        if key not in src_cache: src_cache[key] = sources(iid, ally)
        src = [dict(x) for x in src_cache[key]]
        ck = ("craft", iid, ally)
        if ck not in src_cache: src_cache[ck] = craft_source(iid, ally) if str(iid) in FI else None
        craft = src_cache[ck]
        if craft and src: src.append(dict(craft))       # also craftable: shown as another source
        if not src and craft: src = [dict(craft)]
        # (a best-in-slot piece of wowsims's stays though its stats score nothing: its worth is a proc or a use, which
        # the simulator counts and the weights can't, Heart of Wyrmthalak say; and it gets a source though its plans are
        # rare or it only drops at random)
        sim_pick = iid in (SIM_BIS.get(C["tok"]) or {})
        if not src and sim_pick:
            fk = ("bisfb", iid, ally)
            if fk not in src_cache: src_cache[fk] = bis_fallback(iid, ally)
            src = [dict(x) for x in src_cache[fk]]
        if not src: continue
        # (a melee class's bow or gun, let in for wowsims's sets alone: never on the upgrade path)
        bis_only = slot == "Ranged" and slot not in MODEL_SLOTS[C["model"]]
        tier = None
        if int(d.get("itemset") or 0) == T0_SETS.get(C["tok"]): tier = "Tier 0"
        elif T05_CLASS.get(iid) == C["tok"]: tier = "Tier 0.5"
        # (a Tier 0.5 vendor sells its pieces once you've finished the chain)
        if tier == "Tier 0.5":
            for x in src:
                if x["how"] == "Vendor" and x["src"] in T05_SELLERS and "Tier 0.5" not in (x.get("zone") or ""):
                    x["zone"] = (x.get("zone") or "") + "  ·  after the Tier 0.5 chain"
        av = any(x["how"] == "Reputation" and re.search(r"Stormpike|Frostwolf", x["zone"] or "") for x in src)   # Alterac Valley's reputation vendors
        real = None
        if any(x["how"] == "Vendor" and x["src"] == PIX for x in src):
            real = REAL_PRICE.get(slot) if 272000 <= iid < 273000 else 0
        req = int(d["RequiredLevel"]) or max(1, int(d["ItemLevel"]) - 5)
        # Pix Xizzix's belts and cloaks have no level in the client's item table but need level 60 (QuestieDB and the vendor lists agree)
        if real is not None and not int(d["RequiredLevel"]) and int((FI.get(str(iid)) or {}).get("reqLevel") or 0): req = int(FI[str(iid)]["reqLevel"])
        # (a set piece with no level requirement but a high item level, like Tier 0.5's legs, is a level 60 piece, and so is
        # a best-in-slot piece of wowsims's like that: Band of Piety)
        if req > 60 and (tier or sim_pick) and not int(d["RequiredLevel"]): req = 60
        if req > 60: continue
        src.sort(key=lambda x: ORDER.get(x["how"], 9))
        s0 = src[0]
        lvl = max(req, int(s0.get("req") or 0)) if s0["how"] == "Quest" else req
        # the score is A + B x level factor (B: the level-scaled stats), so a piece can be weighed at any level
        a0, _, _ = score(d, slot, C, f=0.0)
        a1, _, _ = score(d, slot, C, f=1.0)
        sc, st, stat_only = score(d, slot, C, lvl)
        if sc <= 0 and not sim_pick: continue
        # armor and jewelry must carry stats this class wants, not only Stamina
        if slot in ARMOR_INV.values() and stat_only <= 1.0 and not sim_pick: continue
        if lvl < max(5, lvl_from - 2): continue
        cands[slot].append({"id": iid, "name": d["name"], "slot": slot, "lvl": lvl, "score": sc, "A": a0, "B": a1 - a0, "q": int(d["Quality"]),
                            "tier": tier, "real": real, "av": av,
                            "how": s0["how"], "src": s0["src"], "zone": s0["zone"], "q": s0.get("q"), "bl": s0.get("bl"),
                            "prof": s0.get("prof"), "sk": s0.get("sk"), "boe": s0.get("boe"), "onah": any(x["how"] == "BoE" for x in src),
                            "mf": s0.get("mf"), "bis_only": bis_only or None,
                            "also": [x for x in src[1:3] if x["how"] != "Crafted"]})
    picked = []
    start = (lvl_from // 5) * 5
    for slot, all_c in cands.items():
        all_c.sort(key=lambda c: (c["lvl"], -c["score"]))
        # (a slot the class's lists don't keep, a Warrior's ranged slot say: wowsims's best-in-slot pieces only, as alternatives)
        if all(c.get("bis_only") for c in all_c):
            if alts: picked += [dict(c, alt=True) for c in all_c]
            continue
        lst = [c for c in all_c if c["how"] not in EXTRA]
        by_id = {}
        # 1) the upgrade path: anything better than everything available at its level or below (each weighed at
        #    the new piece's level: crit on an older piece is worth more by then too)
        path = []
        for c in lst:
            best = max([at(p, c["lvl"]) for p in path] or [0])
            if c["score"] > best * 1.05:
                by_id[c["id"]] = c; path.append(c)
        # 2) per 5-level window: the best quest reward and the best dungeon drop (easy alternatives)
        for lo in range(start, 61, 5):
            win = [c for c in lst if lo <= c["lvl"] < lo + 5]
            for how in ("Quest", "Dungeon"):
                w = [c for c in win if c["how"] == how]
                if w:
                    top = max(w, key=lambda c: c["score"])
                    prior = max([at(c, top["lvl"]) for c in by_id.values() if c["lvl"] <= lo - 3] or [0])
                    if top["score"] > prior * 1.05: by_id[top["id"]] = top
        # 3) crafted gear and Auction House world drops, only when they clearly beat everything else you can get by
        #    then (15% or more) and the last such piece picked for the slot (10%), so they don't crowd out your
        #    route's rewards
        for how in EXTRA:
            best_x = 0
            for c in all_c:
                if c["how"] != how: continue
                other = max([at(x, c["lvl"]) for x in lst if x["lvl"] <= c["lvl"]] or [0])
                if c["score"] > other * 1.15 and c["score"] > best_x * 1.10:
                    by_id[c["id"]] = c; best_x = c["score"]
        picked += [c for c in by_id.values() if c["lvl"] >= lvl_from - 2]
        # 4) the best piece from each kind of source per 5-level window (the Gear tab's by-source view)
        if alts:
            extra = {}
            for lo in range(start, 61, 5):
                win = [c for c in all_c if lo <= c["lvl"] < lo + 5]
                for grp in SRC_GROUPS:
                    w = [c for c in win if SRC_GROUP.get(c["how"], "Other") == grp]
                    if not w: continue
                    top = max(w, key=lambda c: c["score"])
                    if top["id"] not in by_id and top["id"] not in extra and top["lvl"] >= lvl_from - 2:
                        extra[top["id"]] = dict(top, alt=True)
            picked += list(extra.values())
            # 6) Tier 0 and 0.5 sets whole, everything Pix Xizzix sells for Tarnished Undermine Real, and everything Alterac Valley's reputation vendors sell
            for c in all_c:
                if (c.get("tier") or c.get("av") or c.get("real") is not None) and c["id"] not in by_id and c["id"] not in extra and c["lvl"] >= lvl_from - 2:
                    extra[c["id"]] = dict(c, alt=True)
                    picked.append(extra[c["id"]])
            # 5) every piece a Waylaid Crate recipe makes (bought with Merchant's Favor): the game shows the ones that are
            #    upgrades to players of that profession, so none of them is cut here
            for c in all_c:
                if c["how"] == "Crafted" and c.get("mf") and c["id"] not in by_id and c["id"] not in extra and c["lvl"] >= lvl_from - 2:
                    extra[c["id"]] = dict(c, alt=True)
                    picked.append(extra[c["id"]])
            # 7) every piece of wowsims/forever's best-in-slot sets for this class (--sims), with where it comes from: the
            #    level 60 list follows them (bis on the entry, written by the caller)
            bis = SIM_BIS.get(C["tok"]) or {}
            for c in all_c:
                if c["id"] in bis and c["id"] not in by_id and c["id"] not in extra:
                    extra[c["id"]] = dict(c, alt=True)
                    picked.append(extra[c["id"]])
    picked.sort(key=lambda c: (c["lvl"], c["slot"]))
    return picked

def entry(c):
    extra = ""
    if c.get("q"): extra += ", q = %d" % c["q"]
    if c.get("bl"): extra += ", bl = %d" % c["bl"]
    if c.get("prof"):
        extra += ", prof = %s, sk = %d" % (lua_str(c["prof"]), c["sk"] or 0)
        if c.get("boe"): extra += ", boe = true, ah = true"
    elif c["how"] == "BoE" or c.get("onah"): extra += ", ah = true"
    # other places it comes from (a second quest, a dungeon boss, a vendor)
    also = []
    for x in c.get("also") or []:
        if x["how"] == c["how"] and x["src"] == c["src"]: continue
        also.append("{ how = %s, src = %s, zone = %s%s%s }" % (lua_str(x["how"]), lua_str(x["src"]), lua_str(x.get("zone") or ""),
                    (", q = %d" % x["q"]) if x.get("q") else "", (", bl = %d" % x["bl"]) if x.get("bl") else ""))
    if also: extra += ", also = { " + ", ".join(also) + " }"
    if c.get("tier"): extra += ", tier = %s" % lua_str(c["tier"])
    if c.get("real"): extra += ", real = %d" % c["real"]
    if c.get("alt"): extra += ", alt = true"
    if c.get("tk"): extra += ", tk = %d" % c["tk"]
    if c.get("tq"): extra += ", tq = %d" % c["tq"]   # (the quest that takes the token: Objectives.lua has who and what else)
    if c.get("low"): extra += ", low = true"
    if c.get("ws"): extra += ", ws = %s" % lua_str(c["ws"])
    if c.get("bis"): extra += ", bis = %s" % lua_str(c["bis"])
    # the name too: the game never sends some items' details (the list shows this name instead of "Loading item")
    return "  { id = %d, slot = %s, lvl = %d, how = %s, src = %s, zone = %s, score = %d%s, name = %s, gen = true },\n" % (
        c["id"], lua_str(c["slot"]), c["lvl"], lua_str(c["how"]), lua_str(c["src"]), lua_str(c["zone"] or ""), round(c["score"]), extra, lua_str(c["name"]))

# ---------------------------------------------------------------------------
# Raid gear: what WoW Forever's raid bosses drop (FOREVER_RAIDS), for level 60, and the tier sets
# ---------------------------------------------------------------------------
# class token -> (tier label, set name, item set id): the game's own item sets (cMaNGOS item_template.itemset)
TIER_SETS = {
    "Tier 0": {"WARRIOR": ("Battlegear of Valor", 189), "PALADIN": ("Lightforge Armor", 188), "HUNTER": ("Beastmaster's Garb", 186), "ROGUE": ("Shadowcraft Armor", 184),
               "PRIEST": ("Devout Raiment", 182), "SHAMAN": ("The Elements", 187), "MAGE": ("Magister's Regalia", 181), "WARLOCK": ("Dreadmist Raiment", 183), "DRUID": ("Wildheart Raiment", 185)},
    "Tier 1": {"WARRIOR": ("Battlegear of Might", 209), "PALADIN": ("Lawbringer Armor", 208), "HUNTER": ("Giantstalker Armor", 206), "ROGUE": ("Nightslayer Armor", 204),
               "PRIEST": ("Vestments of Prophecy", 202), "SHAMAN": ("Earthfury", 207), "MAGE": ("Arcanist Regalia", 201), "WARLOCK": ("Felheart Raiment", 203), "DRUID": ("Cenarion Raiment", 205)},
    "Tier 2": {"WARRIOR": ("Battlegear of Wrath", 218), "PALADIN": ("Judgement Armor", 217), "HUNTER": ("Dragonstalker Armor", 215), "ROGUE": ("Bloodfang Armor", 213),
               "PRIEST": ("Vestments of Transcendence", 211), "SHAMAN": ("The Ten Storms", 216), "MAGE": ("Netherwind Regalia", 210), "WARLOCK": ("Nemesis Raiment", 212), "DRUID": ("Stormrage Raiment", 214)},
    "Tier 2.5": {"WARRIOR": ("Conqueror's Battlegear", 496), "PALADIN": ("Avenger's Battlegear", 505), "HUNTER": ("Striker's Garb", 509), "ROGUE": ("Deathdealer's Embrace", 497),
                 "PRIEST": ("Vestments of the Oracle", 507), "SHAMAN": ("Stormcaller's Garb", 501), "MAGE": ("Enigma Vestments", 503), "WARLOCK": ("Doomcaller's Attire", 499), "DRUID": ("Genesis Raiment", 493)},
    "Tier 3": {"WARRIOR": ("Dreadnaught's Battlegear", 523), "PALADIN": ("Redemption Armor", 528), "HUNTER": ("Cryptstalker Armor", 530), "ROGUE": ("Bonescythe Armor", 524),
               "PRIEST": ("Garb of Faith", 525), "SHAMAN": ("The Earthshatterer", 527), "MAGE": ("Frostfire Regalia", 526), "WARLOCK": ("Plagueheart Raiment", 529), "DRUID": ("Dreamwalker Raiment", 521)},
}
SET_TIER = {v[1]: t for t, cl in TIER_SETS.items() for v in cl.values()}
FOREVER_TIERS = {"Tier 0"}   # the Classic tier sets WoW Forever has (Tier 0.5 follows Tier 0); its own raid sets are F_SETS below
TIER_RAID = {"Tier 1": "Molten Core", "Tier 2": "Blackwing Lair", "Tier 2.5": "Temple of Ahn'Qiraj", "Tier 3": "Naxxramas"}

# WoW Forever's own raid tier sets (the first, of the Barrow Deeps, Hyjal Summit and Onyxia's Lair): every item set one of
# whose pieces drops in those raids by wowsims's data, with the pieces from them (one a slot: head from Onyxia; shoulders,
# chest and boots from Hyjal Summit; gloves and legs from the Barrow Deeps) and its crafted versions of four of them.
# "Tier 1" is Waypath+'s label (WoW Forever has given the sets no tier name).
F_TIER = "Tier 1"
F_SETS = {}     # item set id -> {"name", "raid": [piece ids], "other": [its other pieces: the crafted versions]}
F_SET_OF = {}   # piece id -> item set id
for _iid, (_sid, _sn) in sorted(WS_SET.items()):
    if _iid in WS_RAID and _sid not in F_SETS: F_SETS[_sid] = {"name": _sn, "raid": [], "other": []}
for _iid, (_sid, _sn) in sorted(WS_SET.items()):
    if _sid in F_SETS and _iid in items:
        F_SETS[_sid]["raid" if _iid in WS_RAID else "other"].append(_iid)
# (a tier set has a piece for five or more slots: Onyxia's Spirit of Eskhandar and Scale of the Gods are two or four
# pieces anyone can wear)
F_SETS = {k: v for k, v in F_SETS.items() if len(v["raid"]) >= 5}
F_SET_OF = {i: k for k, v in F_SETS.items() for i in v["raid"] + v["other"]}
# A piece comes from a token (Corrupted Helm of the Warden, of the Sentinel, of the Harbinger: each for three classes) that
# its raid boss drops, handed in to Loren Ravenlock in Mount Hyjal with two items from a level 60 dungeon. QuestieDB names
# the quests, their classes and what they take, not what they give: the piece is the token's slot of the set of a class
# the quest is for.
F_SET_BONUS = {}   # item set id -> { pieces: { stat: value } } (LibItemDB's Sets.lua)
if ITEMDB:
    _sets = itemdb.sets(ITEMDB)
    F_SET_BONUS = {sid: (_sets.get(sid) or {}).get("bonus") or {} for sid in F_SETS}
TOKEN_SLOT = {"Helm": 1, "Pauldrons": 3, "Chestguard": 5, "Gloves": 10, "Leggings": 7, "Boots": 8}
TOKEN_OF = {}   # piece id -> (token id, token name, quest id)
if ITEMDB and F_SETS:
    _names = itemdb.names(ITEMDB)
    for _qid, _q in sorted(FQ.items(), key=lambda kv: int(kv[0])):
        _bits = int(_q.get("classes") or 0)
        if not _bits: continue
        for _o in L(_q.get("objItems")):
            _tid = int(L(_o)[0]) if L(_o) else 0
            _m = re.match(r"^Corrupted (\w+) of the \w+$", _names.get(_tid) or "")
            if not (_m and _m.group(1) in TOKEN_SLOT) or _tid in items: continue
            _inv = TOKEN_SLOT[_m.group(1)]
            for _sid, _st in F_SETS.items():
                for _pid in _st["raid"]:
                    _d = items[_pid]
                    if not (int(_d.get("AllowableClass") or -1) & _bits) or int(_d.get("AllowableClass") or -1) in (-1, 0): continue
                    if (5 if int(_d["InventoryType"]) == 20 else int(_d["InventoryType"])) != _inv: continue
                    TOKEN_OF[_pid] = (_tid, _names[_tid], int(_qid))
    print("WoW Forever's raid tier sets: %d sets, %d pieces from the raids (%d with their token's quest), %d other versions" % (
        len(F_SETS), sum(len(v["raid"]) for v in F_SETS.values()), len(TOKEN_OF), sum(len(v["other"]) for v in F_SETS.values())), file=sys.stderr)

F_RAID_SRC = None
def forever_raid_loot():
    """item id -> [(raid, boss)]: what WoW Forever's raid bosses drop, by WoW Forever's own data (see FOREVER_RAIDS)"""
    global F_RAID_SRC
    if F_RAID_SRC is not None: return F_RAID_SRC
    F_RAID_SRC = defaultdict(list)
    def add(iid, nid):
        rb = F_RAID_BOSS_ID.get(int(nid))
        d = items.get(int(iid))
        if not rb or not d or not d.get("_idb") or int(d.get("Quality") or 0) < 3: return
        if rb not in F_RAID_SRC[int(iid)]: F_RAID_SRC[int(iid)].append(rb)
    for _iid, _f in FI.items():
        for _n in L(_f.get("npcDrops")): add(_iid, _n)
    for _iid, _ps in IDB_PLACES.items():
        for _k, _x, _n in _ps:
            if _k == "d": add(_iid, _x)
    for _iid, _ns in ATT_DROPS.items():
        for _n in _ns: add(_iid, _n)
    for _iid, _rbs in WS_RAID.items():
        d = items.get(_iid)
        if not d or not d.get("_idb") or int(d.get("Quality") or 0) < 3: continue
        for rb in _rbs:
            if rb not in F_RAID_SRC[_iid]: F_RAID_SRC[_iid].append(rb)
    print("WoW Forever's raids: %d pieces of loot known" % len(F_RAID_SRC), file=sys.stderr)
    return F_RAID_SRC

RAID_SIDE = {}   # a raid drop for one side only: item id -> "H" / "A" (forever_raid_drops)
def forever_raid_drops():
    """raid -> boss -> [(item id, name)]: everything WoW Forever's data says a raid boss drops, gear or not (tier tokens,
    quest items, tomes), for the Raids page; an item the game client has (LibItemDB's names), grey junk left out"""
    names = itemdb.names(ITEMDB) if ITEMDB else {}
    qual = {int(r["ID"]): int(r.get("OverallQualityID") or 0) for r in _wago("ItemSparse")} if WAGO else {}
    client = {int(r["ID"]) for r in _wago("Item")} if WAGO else set()
    out = defaultdict(lambda: defaultdict(list))
    def add(iid, nid, chance=None, named=True, rb=None):
        rb, iid = rb or F_RAID_BOSS_ID.get(int(nid)), int(iid)
        if not rb or (named and iid not in names) or qual.get(iid, 1) < 1: return
        lst = out[rb[0]][rb[1]]
        for k, e in enumerate(lst):
            if e[0] == iid:
                if chance and not e[2]: lst[k] = (iid, e[1], chance)
                return
        lst.append((iid, names.get(iid) or (WS_NAME.get(iid) if iid not in CLASSIC_IDS else None), chance))
    for _iid, _f in FI.items():
        for _n in L(_f.get("npcDrops")): add(_iid, _n)
    for _iid, _ps in IDB_PLACES.items():
        for _k, _x, _n in _ps:
            if _k == "d": add(_iid, _x)
    for _iid, _ns in ATT_DROPS.items():
        for _n in _ns: add(_iid, _n)
    # wowsims's raid loot (a tier piece is its token's: the boss drops the token, the piece is handed out for it)
    # (by the boss's name: the Council of Thorns has no creature of its own, nor has a raid's trash)
    for _iid, _rbs in WS_RAID.items():
        _t = TOKEN_OF.get(_iid)
        for rb in _rbs:
            if _t: add(_t[0], 0, named=False, rb=rb)
            elif _iid not in F_SET_OF: add(_iid, 0, named=False, rb=rb)
    # ForeverDB's drop table (WoW Forever players' loot counts and AllTheThings): most of the raids' loot is in no client
    # file (the server sends it), so it has no name here and the add-on asks the game for it. A drop counts when the item
    # is in WoW Forever's client, isn't a Classic item LibItemDB doesn't have (Classic Onyxia's loot, from the old
    # servers' tables) and no creature outside that raid drops it (world drops, Season of Discovery's recipe plans).
    # A creature inside the raid that isn't one of its bosses (an encounter's other members, the raid's trash: Vaelorian
    # with the Time-Lost Battalion's loot, ForeverDB 2026-12-21) is in that raid, not outside it; it isn't listed itself.
    _raid_zone = {}
    for _n, (_r, _b) in F_RAID_BOSS_ID.items():
        _z = (FN.get(str(_n)) or {}).get("zone")
        if _z: _raid_zone[int(_z)] = _r
    def _raid_of(n):
        if n in F_RAID_BOSS_ID: return F_RAID_BOSS_ID[n][0]
        return _raid_zone.get(int((FN.get(str(n)) or {}).get("zone") or 0))
    for _iid, _ds in fdb_drops().items():
        if _iid not in client or (_iid in CLASSIC_IDS and _iid not in names): continue
        _raids = {_raid_of(_n) for _n, _c in _ds}
        if len(_raids) != 1 or None in _raids or not any(_n in F_RAID_BOSS_ID for _n, _c in _ds): continue
        for _n, _c in _ds: add(_iid, _n, round(_c / 100.0, 1) if _c > 0 else None, named=False)
    for bosses in out.values():
        for lst in bosses.values(): lst.sort(key=lambda e: e[0])
    # one side's only (Head of Onyxia is two items, each starting its own side's quest): the client's races for the item,
    # else those of the quest it starts (QuestieDB's)
    if WAGO:
        sp = {int(r["ID"]): r for r in _wago("ItemSparse")}
        for bosses in out.values():
            for lst in bosses.values():
                for e in lst:
                    r = sp.get(e[0]) or {}
                    races = int(r.get("AllowableRace_0") or r.get("AllowableRace") or -1)
                    if races in (-1, 0):
                        races = int((FQ.get(str(int(r.get("StartQuestID") or 0))) or {}).get("races") or 0)
                    if races > 0:
                        h, a = bool(races & HORDE), bool(races & ALLY)
                        if h != a: RAID_SIDE[e[0]] = "H" if h else "A"
    print("WoW Forever's raids: %s" % ", ".join("%s %d drops (%d named)" % (r, sum(len(l) for l in b.values()), sum(1 for l in b.values() for e in l if e[1]))
                                                for r, b in sorted(out.items())), file=sys.stderr)
    return out

def fdb_drops():
    """ForeverDB's drop table: item id -> [(npc id, chance per 10000, 0 when it has no rate)]. Its files are Lua tables
    written by its tools/slice.py, read here as text, never run."""
    out = {}
    if not FOREVERDB: return out
    tab = None
    for f in sorted(glob.glob(os.path.join(FOREVERDB, "ForeverDB_Full", "ForeverDB_Full*.lua"))):
        for line in open(f, encoding="utf-8", errors="replace"):
            m = re.search(r"local t = D\.(\w+)", line)
            if m: tab = m.group(1); continue
            if tab != "drop": continue
            m = re.match(r"t\[(\d+)\]=\{([-\d,]*)\}", line)
            if not m: continue
            v = [int(x) for x in m.group(2).split(",") if x]
            out[int(m.group(1))] = [(v[j], v[j + 1]) for j in range(0, len(v) - 1, 2)]
    return out
def raid_sources(iid):
    """(raid, boss, token name, token id) for every WoW Forever raid boss that drops it (forever_raid_loot): a tier piece's
    boss drops its token"""
    t = TOKEN_OF.get(iid)
    return [(raid, boss, t and t[1], t and t[0]) for raid, boss in forever_raid_loot().get(iid, [])]

def raid_entries(C, model=None, ws=None):
    """Level 60 raid gear for the class (default weapon setup, or the weapons of another setup when ws is given)"""
    global CLASS_BIT
    CLASS_BIT = C["bit"]
    global RAID_RULE
    C2 = C if model is None else dict(C, model=model, shield=(ws == "SB"))
    out = []
    for iid in forever_raid_loot():
        d = items[iid]
        RAID_RULE = True
        try: slot = eligible(d, C2)
        finally: RAID_RULE = False
        if not slot: continue
        if ws and slot not in WEAPON_SLOTS: continue
        if int(d["Quality"]) < 3: continue
        srcs = raid_sources(iid)
        if not srcs: continue
        sc, st, stat_only = score(d, slot, C2, 60)
        if sc <= 0: continue
        if slot in ARMOR_INV.values() and stat_only <= 1.0: continue
        raid, boss, tokn, tokid = srcs[0]
        tier = SET_TIER.get(int(d.get("itemset") or 0))
        if tier and TIER_SETS[tier].get(C["tok"], (None, 0))[1] != int(d["itemset"]): tier = None
        if iid in F_SET_OF: tier = F_TIER
        also = []
        for r2, b2, t2, _t in srcs[1:4]:
            also.append({"how": "Raid", "src": (b2 or "Raid trash") + ((" (" + t2 + ")") if t2 else ""), "zone": r2})
        req = min(60, int(d["RequiredLevel"]) or 60)
        low = False
        if int(d["class"]) == 4 and int(d["subclass"]) in (1, 2, 3, 4) and slot in ARMOR_INV.values() and int(d["InventoryType"]) != 16:
            low = any(t > int(d["subclass"]) and (lv or 1) <= 60 for t, lv in C["armor"].items()) and int(d["entry"]) not in SIM_LOW.get(C["tok"], ())
        out.append({"id": iid, "name": d["name"], "slot": slot, "lvl": max(req, 58), "score": sc, "how": "Raid", "low": low or None,
                    "src": (boss or "Raid trash") + ((" (" + tokn + ")") if tokn else ""), "zone": raid, "tier": tier, "also": also, "ws": ws, "alt": True, "tk": tokid,
                    "tq": TOKEN_OF[iid][2] if iid in TOKEN_OF else None})
    out.sort(key=lambda c: (c["zone"], c["slot"], -c["score"]))
    return out

RAID_KEEP = set()
for _ps in SIM_PRESETS:
    if sim_spec(_ps):
        for _i in _ps["items"]:
            if _i: RAID_KEEP.add(_i)
RAID_OUT = {}
RAID_SPECS = json.load(open(SPECS_JSON)) if SPECS_JSON else {}
def prune_raid(lst):
    """Keep what could matter: every piece of the class's own tier sets, and per slot (and weapon setup) the best few
    pieces within 60% of the slot's best score (the Gear tab weighs each against what you wear)"""
    keep, by = [], defaultdict(list)
    for c in lst:
        if c.get("tier") or c["id"] in RAID_KEEP: keep.append(c)
        else: by[(c["slot"], c.get("ws"))].append(c)
    for k, cs in by.items():
        cs.sort(key=lambda c: -c["score"])
        top = cs[0]["score"]
        keep += [c for c in cs[:10] if c["score"] >= top * 0.6]
    keep.sort(key=lambda c: (c["zone"], c["slot"], -c["score"]))
    return keep

def tag_bis(lst, tok):
    """bis = the specs (Classes/Specs.lua keys) whose wowsims/forever pre-raid best-in-slot set wears the piece (its raid
    sets are Raid BiS: RAID_BIS in Classes/RaidGear.lua)"""
    bis = SIM_TAG.get(tok) or {}
    for c in lst:
        if c["id"] in bis: c["bis"] = " ".join(sorted(bis[c["id"]]))

# wowsims names one item where the two sides get twins, the same piece from each side's version of a quest (Songstone of
# Ironforge for the Alliance, Eye of Orgrimmar for the Horde): an item with the very same stats, slot and item level as a
# best-in-slot piece, and no third one like them, is best in slot for the same specs
def twin_sig(d):
    dps, speed = weapon(d)
    return (int(d["class"]), int(d["subclass"]), int(d["InventoryType"]), int(d["Quality"]), int(d["ItemLevel"]),
            tuple(sorted((k, v) for k, v in stats_of(d).items() if v)), round(dps, 1), round(speed, 2))
TWINS = set()   # (class token, item id): a twin added here (a class version of Royal Seal of Eldre'Thalas is one too, which the
                # class can't get: the lists find no source for it, and the report below leaves twins out)
if SIM_BIS:
    _by_sig = defaultdict(list)
    for _iid, _d in items.items():
        if not int(_d.get("RandomProperty") or 0): _by_sig[twin_sig(_d)].append(_iid)
    for _tok, _bis in list(SIM_BIS.items()) + list(SIM_TAG.items()):
        for _iid in list(_bis):
            _same = _by_sig.get(twin_sig(items[_iid]), []) if _iid in items else []
            if len(_same) == 2:
                _other = _same[0] if _same[1] == _iid else _same[1]
                if _other not in _bis:
                    _bis[_other] = set(_bis[_iid]); TWINS.add((_tok, _other))
    BIS_ANY.update(i for _b in SIM_BIS.values() for i in _b)
    print("wowsims: %d best-in-slot pieces have a twin for the other side" % len(TWINS), file=sys.stderr)

# ---------------------------------------------------------------------------
# Raid BiS: each spec's best gear once the raids are open. wowsims/forever's raid sets where it has one (SIM_RAID);
# else worked out here from the spec's weights: the best piece for each slot among the raid loot and the spec's own gear
# list at 60 (dungeons, quests, reputation, crafts anyone can buy), then the tier set pieces that, with their set
# bonuses, beat what they'd replace. Weights can't see a bonus that is an effect (a proc, a cheaper spell): only its
# stats count.
# ---------------------------------------------------------------------------
SPEC_FROM = 30
SPEC_PICKS = {}   # (class token, spec key, Alliance?) -> pick() of that spec: the 2nd-spec lists use the same
def spec_dict(C, sp):
    S = dict(C)
    S["w"] = {k: float(v) for k, v in (sp.get("weights") or {}).items()}
    S["model"] = sp.get("model") or C["model"]
    if sp.get("weapons"): S["weapons"] = set(sp["weapons"])
    S["shield"] = bool(sp.get("shield"))
    S["kind"] = sp.get("kind")
    return S
def spec_pick(C, sp, ally):
    k = (C["tok"], sp["key"], ally)
    if k not in SPEC_PICKS: SPEC_PICKS[k] = pick(spec_dict(C, sp), SPEC_FROM, ally, alts=False)
    return SPEC_PICKS[k]
BIS_INV = {"Head": [1], "Neck": [2], "Shoulder": [3], "Back": [15], "Chest": [5], "Wrist": [9], "Hands": [10], "Waist": [6],
           "Legs": [7], "Feet": [8], "Ring": [11, 12], "Trinket": [13, 14], "Ranged": [18], "Relic": [18]}
def set_bonus_value(S, sid, n):
    """what n pieces of a WoW Forever raid set add by their bonuses' stats, with the spec's weights"""
    b = (F_SET_BONUS.get(sid) or {})
    return sum(eff_weight(S["w"], k, 1.0, S.get("tok")) * v for at, st in b.items() if at <= n for k, v in st.items())
def raid_bis(S, lists, ranged=None):
    """{ inventory slot: item id } for spec S (spec_dict) from its gear lists' entries and the raid loot. ranged: (a spec
    whose weapons include a bow, its lists) for a spec whose own have none (a Survival hunter's two-hander lists)"""
    global RAID_RULE
    pool = {}   # item id -> (slot, score)
    def take(iid, S2=S, only=None):
        d = items.get(iid)
        if not d or iid in pool: return
        RAID_RULE = True
        try: slot = eligible(d, S2)
        finally: RAID_RULE = False
        if not slot or (only and slot != only): return
        sc = score(d, slot, S2, 60)[0]
        if sc > 0: pool[iid] = (slot, sc)
    def usable(c):
        if c.get("ws") or c["lvl"] < 45: return False
        return not (c.get("prof") and not c.get("boe"))   # (made only by its crafter: not for everyone)
    for lst in lists:
        for c in lst:
            if usable(c): take(c["id"])
    for c in raid_entries(S):
        if not c.get("ws"): take(c["id"])
    if ranged:
        R, rlists = ranged
        R = dict(S, model=R["model"], weapons=R["weapons"])
        for lst in rlists:
            for c in lst:
                if usable(c): take(c["id"], R, "Ranged")
        for c in raid_entries(R):
            if not c.get("ws"): take(c["id"], R, "Ranged")
    by = defaultdict(list)
    for iid, (slot, sc) in pool.items(): by[slot].append((sc, iid))
    for l in by.values(): l.sort(key=lambda x: (-x[0], x[1]))
    def best_for(slot, skip=(), only=None):
        for sc, iid in by.get(slot, []):
            if iid in skip: continue
            if only is not None and iid not in only: continue
            return sc, iid
        return 0, None
    # the tier set worth the most with its bonuses: for each of the class's sets, its pieces in the slots where they
    # (with the bonus they bring) beat the best other piece
    best = (0, None, ())
    for sid, st in F_SETS.items():
        mine = [i for i in st["raid"] + st["other"] if i in pool]
        if not mine: continue
        per = {}
        for i in mine:
            sl = pool[i][0]
            if sl not in per or pool[i][1] > pool[per[sl]][1]: per[sl] = i
        deltas = sorted(((pool[i][1] - best_for(sl, skip=set(st["raid"] + st["other"]))[0], sl, i) for sl, i in per.items()), reverse=True)
        for n in range(1, len(deltas) + 1):
            v = sum(x[0] for x in deltas[:n]) + set_bonus_value(S, sid, n)
            if v > best[0]: best = (v, sid, tuple((sl, i) for _, sl, i in deltas[:n]))
    out = {}
    set_ids = set(F_SETS[best[1]]["raid"] + F_SETS[best[1]]["other"]) if best[1] else set()
    for sl, i in best[2]: out[BIS_INV[sl][0]] = i
    for slot, invs in BIS_INV.items():
        if slot in ("Ranged", "Relic") and 18 in out: continue
        used = set(out.values())
        for inv in invs:
            if inv in out: continue
            sc, iid = best_for(slot, skip=used | set_ids)
            if iid: out[inv] = iid; used.add(iid)
    # weapons: a two-hander, or a main hand and an off hand (a one-hander's score as an off hand for two weapons), whichever is more
    two = best_for("2H")
    mh = best_for("Main Hand")
    oh = best_for("Off Hand", skip={mh[1]})
    if S["model"] == "DW":
        for sc, iid in by.get("Main Hand", []):
            if iid == mh[1] or int(items[iid]["InventoryType"]) != 13: continue
            o = score(items[iid], "Off Hand", S, 60)[0]
            if o > oh[0]: oh = (o, iid)
    if two[1] and two[0] >= mh[0] + oh[0]: out[16] = two[1]
    else:
        if mh[1]: out[16] = mh[1]
        if oh[1]: out[17] = oh[1]
    return out
RAID_BIS = {}   # class token -> spec key -> [ {"label", "src": "wowsims" | "calc", "items": { inv: id }, "a": { inv: id } (the Alliance's own)} ]

CLASSES = {}
LISTED = defaultdict(set)   # class token -> every item id its lists hold (for the report of best-in-slot pieces with no source)
for path in sorted(glob.glob(os.path.join(addon_dir, 'Classes', '*.lua'))):
    if path.endswith('Gear.lua') or path.endswith('Specs.lua') or path.endswith('SimWeights.lua'): continue
    C = read_class(path)
    CLASSES[C["tok"]] = C
    if ONLY and C["name"] not in ONLY and C["tok"] not in ONLY: continue
    picked = pick(C)
    picked_a = pick(C, ally=True)
    # weapon lists for the other weapon setups the Gear tab offers this class
    for setup in SETUPS.get(C["tok"], ()):
        C2 = dict(C, model=SETUP_MODEL[setup], shield=(setup == "SB"))
        for lst, ally in ((picked, False), (picked_a, True)):
            ws = [dict(c, ws=setup) for c in pick(C2, ally=ally, only_slots=WEAPON_SLOTS) if c["slot"] in MODEL_SLOTS[C2["model"]]]
            lst += ws
            lst.sort(key=lambda c: (c["lvl"], c["slot"]))
    # level 60: the raid gear (for both factions), for the class's own weapon setup and every other setup's weapons
    raid = raid_entries(C)
    for setup in SETUPS.get(C["tok"], ()):
        raid += raid_entries(C, SETUP_MODEL[setup], setup)
    RAID_OUT[C["tok"]] = prune_raid(raid)
    # every other spec of the class (Feral druids want other pieces than Balance): a piece joins when it is one of that spec's best too
    for sp in RAID_SPECS.get(C["tok"], []):
        if sp.get("main"): continue
        S = dict(C)
        S["w"] = {k: float(v) for k, v in (sp.get("weights") or {}).items()}
        S["model"] = sp.get("model") or C["model"]
        if sp.get("weapons"): S["weapons"] = set(sp["weapons"])
        S["shield"] = bool(sp.get("shield"))
        S["kind"] = sp.get("kind")
        have = {(c["id"], c.get("ws")) for c in RAID_OUT[C["tok"]]}
        more = [c for c in prune_raid(raid_entries(S)) if (c["id"], c.get("ws")) not in have]
        RAID_OUT[C["tok"]] += more
    RAID_OUT[C["tok"]].sort(key=lambda c: (c["zone"], c["slot"], -c["score"]))
    for lst in (picked, picked_a, RAID_OUT[C["tok"]]):
        tag_bis(lst, C["tok"])
        LISTED[C["tok"]].update(c["id"] for c in lst)
    # Raid BiS for each spec: wowsims's sets where it has them, else worked out (raid_bis)
    RAID_BIS[C["tok"]] = {}
    for sp in RAID_SPECS.get(C["tok"], []):
        sims = SIM_RAID.get(C["tok"], {}).get(sp["key"])
        if sims:
            RAID_BIS[C["tok"]][sp["key"]] = [{"label": lb, "src": "wowsims", "items": dict(by), "a": {}} for lb, by in sims]
            continue
        S = C if sp.get("main") else spec_dict(C, sp)
        # (a hunter always has a bow: a spec whose lists have none takes the class's own lists' bows)
        rng = C["tok"] == "HUNTER" and "Ranged" not in MODEL_SLOTS[S["model"]] and "Ranged" in MODEL_SLOTS[C["model"]]
        h = raid_bis(S, [picked] if sp.get("main") else [spec_pick(C, sp, False)], (C, [picked]) if rng else None)
        a = raid_bis(S, [picked_a] if sp.get("main") else [spec_pick(C, sp, True)], (C, [picked_a]) if rng else None)
        RAID_BIS[C["tok"]][sp["key"]] = [{"label": None, "src": "calc", "items": h, "a": {k: v for k, v in a.items() if h.get(k) != v}}]
        for inv in set(h) | set(a):
            if inv not in a and inv in h: RAID_BIS[C["tok"]][sp["key"]][0]["a"][inv] = 0   # (the Alliance has nothing better there: none)
    # the raid pieces those sets wear, on the raid list though its pruning left them out (scored with the class's weights)
    have = {c["id"] for c in RAID_OUT[C["tok"]] if not c.get("ws")}
    want = {i for sets in RAID_BIS[C["tok"]].values() for st in sets for m in (st["items"], st["a"]) for i in m.values() if i}
    want |= {i for st in F_SETS.values() for i in st["raid"]}
    for c in raid:
        if not c.get("ws") and c["id"] in want and c["id"] not in have:
            RAID_OUT[C["tok"]].append(c); have.add(c["id"])
    RAID_OUT[C["tok"]].sort(key=lambda c: (c["zone"], c["slot"], -c["score"]))
    print("%-8s raid pieces %d of %d" % (C["name"], len(RAID_OUT[C["tok"]]), len(raid)), file=sys.stderr)
    for _k, _sets in RAID_BIS[C["tok"]].items():
        for _st in _sets:
            print("%-8s Raid BiS %-14s %-8s %2d slots%s" % (C["name"], _k, _st["src"], len(_st["items"]), (" (Alliance: %d differ)" % len(_st["a"])) if _st["a"] else ""), file=sys.stderr)
    cnt = defaultdict(int)
    for c in picked: cnt[c["slot"]] += 1
    print("%-8s %-14s picked %3d (Alliance %3d): %s" % (C["name"], C["spec"], len(picked), len(picked_a), dict(sorted(cnt.items()))), file=sys.stderr)
    out_path = os.path.join(addon_dir, 'Classes', C["name"] + 'Gear.lua')
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("-- GENERATED by tools/gear/gen.py: do not edit by hand.\n")
        f.write("-- %s %s upgrades for every slot, levels 5-60: quest rewards a %s can get,\n" % (C["spec"], C["name"].lower(), C["name"].lower()))
        f.write("-- dungeon boss drops, and vendors, scored with Classes/%s.lua's weights. CLASS_GEAR is for the Horde, CLASS_GEAR_A for the Alliance.\n" % C["name"])
        f.write("-- Stats: cMaNGOS classic DB; sources: QuestieDB merged Forever data.\n")
        f.write("local _, RG = ...\n")
        f.write("RG.CLASS_GEAR = RG.CLASS_GEAR or {}\n")
        f.write("RG.CLASS_GEAR.%s = {\n" % C["tok"])
        for c in picked: f.write(entry(c))
        f.write("}\n")
        f.write("RG.CLASS_GEAR_A = RG.CLASS_GEAR_A or {}\n")
        f.write("RG.CLASS_GEAR_A.%s = {\n" % C["tok"])
        for c in picked_a: f.write(entry(c))
        f.write("}\n")

# ---------------------------------------------------------------------------
# Classes/RaidGear.lua: level 60 raid gear per class, the raids' boss order, and every class's tier sets
# ---------------------------------------------------------------------------
if not ONLY:
    SLOT_ORDER = ["Head", "Shoulder", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Ring"]
    out = ["-- GENERATED by tools/gear/gen.py: do not edit by hand.",
           "-- WoW Forever's raids (their bosses from the game client's achievements), what their bosses drop for every class (WoW",
           "-- Forever's own data and wowsims/forever's), the raids announced for later, each class's tier sets (Tier 0 and 0.5, and",
           "-- WoW Forever's own raid sets, Waypath+'s \"Tier 1\": Classic's Tiers 1 to 3 are from raids WoW Forever doesn't have) and",
           "-- each spec's Raid BiS.",
           "-- Scored with Classes/<Class>.lua's weights; the same list serves both factions.",
           "local _, RG = ...",
           "-- (optional: a boss its achievement leaves out, not asked for to call the raid cleared)",
           "RG.RAID_ORDER = {"]
    for raid, size, where, _title, opens in FOREVER_RAIDS:
        opt = [nm for _n, nm in F_RAID_OPTIONAL.get(raid, [])]
        out.append("  { raid = %s, size = %d, where = %s, opens = %s, bosses = { %s }%s }," % (lua_str(raid), size, lua_str(where), lua_str(opens),
                   ", ".join(lua_str(b) for b in F_RAID_BOSSES.get(raid, [])),
                   (", optional = { %s }" % ", ".join(lua_str(b) for b in opt)) if opt else ""))
    out.append("}")
    out.append("-- raids WoW Forever has announced without a date")
    out.append("RG.RAID_LATER = {")
    for raid, note in RAIDS_LATER: out.append("  { raid = %s, note = %s }," % (lua_str(raid), lua_str(note)))
    out.append("}")
    # everything each boss drops, gear or not (the Raids page lists what isn't gear for you under the boss: tokens, tomes)
    out.append("-- each raid boss's drops by WoW Forever's data, gear or not: { [raid] = { [boss] = { { id, name, c = drop chance % }, ... } } }")
    out.append("-- (no name: the game client hasn't it, the add-on asks the server; no c: the rate isn't known; side: one side's only)")
    out.append("RG.RAID_DROPS = {")
    for raid, bosses in sorted(forever_raid_drops().items()):
        out.append("  [%s] = {" % lua_str(raid))
        for boss in F_RAID_BOSSES.get(raid, []) + [nm for _n, nm in F_RAID_OPTIONAL.get(raid, [])] + [TRASH]:
            if bosses.get(boss):
                out.append("    [%s] = { %s }," % (lua_str(boss), ", ".join(
                    "{ %d%s%s%s }" % (i, (", " + lua_str(n)) if n else "", (", c = %g" % c) if c else "",
                                      (", side = \"%s\"" % RAID_SIDE[i]) if i in RAID_SIDE else "") for i, n, c in bosses[boss])))
        out.append("  },")
    out.append("}")
    out.append("RG.RAID_GEAR = RG.RAID_GEAR or {}")
    out.append("RG.TIER_SETS = RG.TIER_SETS or {}")
    for tok in sorted(RAID_OUT):
        out.append("RG.RAID_GEAR.%s = {" % tok)
        for c in RAID_OUT[tok]: out.append(entry(c).rstrip("\n"))
        out.append("}")
        out.append("RG.TIER_SETS.%s = {" % tok)
        for tier, cl in TIER_SETS.items():
            # (Tiers 1 to 3 are Molten Core's, Blackwing Lair's, Ahn'Qiraj's and Naxxramas's: not in WoW Forever)
            if tok not in cl or tier not in FOREVER_TIERS: continue
            name, sid = cl[tok]
            ps = [i for i, d in items.items() if int(d.get("itemset") or 0) == sid and int(d["class"]) == 4]
            ps.sort(key=lambda i: (SLOT_ORDER.index(ARMOR_INV.get(int(items[i]["InventoryType"]), "Ring")) if ARMOR_INV.get(int(items[i]["InventoryType"])) in SLOT_ORDER else 99, i))
            out.append("  { tier = %s, name = %s,%s ids = { %s } }," % (lua_str(tier), lua_str(name),
                       (" raid = %s," % lua_str(TIER_RAID[tier])) if tier in TIER_RAID else "", ", ".join(str(i) for i in ps)))
            # Tier 0.5 after Tier 0: the pieces the chain's four quests give (the vendors' versions are on the gear lists)
            if tier == "Tier 0":
                p5 = [i for i in T05_REWARD if T05_CLASS.get(i) == tok and i in items]
                p5.sort(key=lambda i: (SLOT_ORDER.index(ARMOR_INV.get(int(items[i]["InventoryType"]), "Ring")) if ARMOR_INV.get(int(items[i]["InventoryType"])) in SLOT_ORDER else 99, i))
                if p5:
                    out.append("  { tier = \"Tier 0.5\", name = %s, chain = true, ids = { %s } }," % (lua_str(T05_SET_NAME[tok]), ", ".join(str(i) for i in p5)))
        # WoW Forever's own raid sets for the class (a hybrid has one for each role): the raid pieces, then a crafted
        # version of a slot where the class's lists say where it comes from
        bit = CLASSES[tok]["bit"]
        for sid, st in sorted(F_SETS.items()):
            if not any(int(items[i].get("AllowableClass") or -1) not in (-1, 0) and int(items[i]["AllowableClass"]) & bit for i in st["raid"]): continue
            ps = list(st["raid"]) + [i for i in st["other"] if i in LISTED.get(tok, ())]
            ps.sort(key=lambda i: (SLOT_ORDER.index(ARMOR_INV.get(int(items[i]["InventoryType"]), "Ring")) if ARMOR_INV.get(int(items[i]["InventoryType"])) in SLOT_ORDER else 99, i not in st["raid"], i))
            out.append("  { tier = %s, name = %s, raid = %s, ids = { %s } }," % (lua_str(F_TIER), lua_str(st["name"]),
                       lua_str(", ".join(sorted({r for i in st["raid"] for r, _b in WS_RAID.get(i, [])}))), ", ".join(str(i) for i in ps)))
        out.append("}")
    # Raid BiS: { [class] = { [spec] = { { label, src = "wowsims" | "calc", items = { [slot] = id }, a = { [slot] = id } } } } }
    out.append("-- each spec's Raid BiS: wowsims/forever's raid sets (src = \"wowsims\"), else Waypath+'s own pick from the spec's weights")
    out.append("-- (src = \"calc\"); items by inventory slot, a = the Alliance's own pick where it differs (0: none)")
    out.append("RG.RAID_BIS = {")
    for tok in sorted(RAID_BIS):
        out.append("  %s = {" % tok)
        for key in sorted(RAID_BIS[tok]):
            parts = []
            for st in RAID_BIS[tok][key]:
                its = ", ".join("[%d] = %d" % (k, v) for k, v in sorted(st["items"].items()))
                a = ", ".join("[%d] = %d" % (k, v) for k, v in sorted(st["a"].items()))
                parts.append("{ %ssrc = %s, items = { %s }%s }" % (("label = %s, " % lua_str(st["label"])) if st["label"] else "", lua_str(st["src"]), its,
                                                                   (", a = { %s }" % a) if a else ""))
            out.append("    %s = { %s }," % (key, ", ".join(parts)))
        out.append("  },")
    out.append("}")
    with open(os.path.join(addon_dir, "Classes", "RaidGear.lua"), "w", encoding="utf-8") as f: f.write("\n".join(out) + "\n")
    print("wrote Classes/RaidGear.lua", file=sys.stderr)

# ---------------------------------------------------------------------------
# ItemIndex.lua: every piece a character can wear (green or better, level 60 or lower, in the game's own item data:
# --itemdb), for the Best in Slot picker's search and for where a piece off the gear lists comes from
# ---------------------------------------------------------------------------
INDEX_INV = {1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 20, 21, 22, 23, 25, 26, 28}
INDEX_JUNK = re.compile(r"^Monster - |\[PH\]|\[DNT\]|Deprecated|DEPRECATED|\(DND\)|\bTEST\b|\bOLD\b|^zz|Placeholder")
def index_classes(d):
    """the classes that can wear it at 60 (Classes/<Class>.lua's weapons, armor, shield and relic), as class bits"""
    cls, sub, inv = int(d["class"]), int(d["subclass"]), int(d["InventoryType"])
    ac = int(d.get("AllowableClass") or -1)
    t5 = T05_CLASS.get(int(d["entry"]))
    m = 0
    for C in CLASSES.values():
        if ac not in (-1, 0) and not (ac & C["bit"]): continue
        if t5 and t5 != C["tok"]: continue
        if cls == 2:
            if sub not in C["weapons"]: continue
        elif inv == 28:
            if C.get("relic") != sub: continue
        elif inv == 14:
            if not C.get("can_shield"): continue
        elif sub in (1, 2, 3, 4) and inv != 16 and sub not in C["armor"]: continue
        m |= C["bit"]
    return m
def index_text(x):
    """one source of sources() or craft_source() as a short line"""
    how, src, zone = x["how"], x.get("src") or "", x.get("zone") or ""
    if how == "Quest": return "Quest: " + (x.get("quest") or src) + (" · " + zone if zone else "")
    if how == "Reputation": return "Reputation: " + src + (" · " + zone if zone else "")
    if how == "Crafted":
        rec = zone.split(" · ", 1)[1] if " · " in zone else ""
        return "Crafted: " + (x.get("prof") or src) + (" %d" % x["sk"] if x.get("sk") else "") + \
               ((" · " + ("from a trainer" if rec == "Trainer" else rec)) if rec else "")
    if how == "BoE": return src + (" · " + zone if zone else "")
    return how + ": " + src + (" (" + zone + ")" if zone else "")
LOC_ORDER = {"quest": 0, "drop": 1, "vendor": 2, "reputation": 3, "crafted": 4, "pvp": 5}
NOT_IN_FOREVER = {"Molten Core", "Blackwing Lair", "Zul'Gurub", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj", "Ahn'Qiraj", "Naxxramas"}
def index_loc(iid):
    """LibItemDB's own label when nothing else knows: the most telling one (never a Classic raid WoW Forever doesn't have)"""
    best = None
    for label, kind in LOCS.get(iid) or ():
        if kind not in LOC_ORDER or label in NOT_IN_FOREVER: continue
        k = (label in ("World Drop", "Vendor", "Crafted"), LOC_ORDER[kind], label)
        if best is None or k < best[0]: best = (k, label, kind)
    if not best: return ""
    _, label, kind = best
    if kind == "drop": return "World drop" if label == "World Drop" else "Drops in " + label
    if kind == "quest": return "A quest in " + label
    if kind == "vendor": return "A vendor" if label == "Vendor" else "A vendor in " + label
    if kind == "crafted": return "Crafted" if label == "Crafted" else "Crafted: " + label
    if kind == "pvp": return "PvP reward" if label == "PvP" else "PvP: " + label
    return "Reputation: " + label
def index_where(iid, ally):
    """(where it comes from for that side, whether the side's own sources said so)"""
    rs = raid_sources(iid)
    if rs:
        raid, boss, _, _ = rs[0]
        return "Raid: " + ("trash" if boss == TRASH else boss) + " (" + raid + ")", True
    src = list(sources(iid, ally))
    craft = craft_source(iid, ally) if str(iid) in FI else None
    if craft: src.append(craft)
    if not src:
        m = many_drops(iid, ally)
        if m: src = [m]
    if src: return index_text(sorted(src, key=lambda x: ORDER.get(x["how"], 9))[0]), True
    if iid in IMBUE:
        u, r = IMBUE[iid]
        return "Use " + (NAMES.get(u) or "an item") + " on " + (index_name(r) or "a piece"), True
    return index_loc(iid), False
def index_name(iid):
    d = items.get(iid) or {}
    return ((d.get("_idb") or {}).get("name") or d.get("name") or "").strip()
if not ONLY and IDB:
    NAMES = itemdb.names(ITEMDB)
    LOCS = itemdb.locations(ITEMDB)
    ALL_BITS = 0
    for C in CLASSES.values(): ALL_BITS |= C["bit"]
    CLASS_BIT = ALL_BITS   # (a class's own quests count: the classes column says who can wear it)
    where_ix, lines = {}, []
    def wix(w):
        if not w: return ""
        if w not in where_ix: where_ix[w] = len(where_ix) + 1
        return str(where_ix[w])
    # (the game's item data as LibItemDB has it, and WoW Forever's raid loot)
    for iid in sorted(set(IDB) | set(forever_raid_loot())):
        d = items.get(iid)
        if not d or int(d["class"]) not in (2, 4) or int(d["InventoryType"]) not in INDEX_INV: continue
        q, req, ilvl = int(d["Quality"]), int(d["RequiredLevel"] or 0), int(d["ItemLevel"] or 0)
        name = index_name(iid)
        if q < 2 or req > 60 or ilvl > 100 or not name or INDEX_JUNK.search(name) or "\n" in name: continue
        m = index_classes(d)
        if not m: continue
        (hw, hk), (aw, ak) = index_where(iid, False), index_where(iid, True)
        # (one side's quest or vendor only: the other side is told whose it is)
        if hk and not ak: aw = "Horde: " + hw
        elif ak and not hk: hw = "Alliance: " + aw
        h, a = wix(hw), wix(aw)
        lines.append("%d;%d;%d;%d;%s;%s;%s" % (iid, int(d["InventoryType"]), ilvl, q, "" if m == ALL_BITS else str(m),
                                               h if h == a else h + "," + a, name))
    body = "\n".join(lines)
    eq = "=" * 1
    while ("]" + eq + "]") in body: eq += "="
    with open(os.path.join(addon_dir, "ItemIndex.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("-- GENERATED by tools/gear/gen.py: do not edit by hand.\n")
        f.write("-- Every piece a character can wear in WoW Forever (green or better, level 60 or lower), for the Best in Slot picker's\n")
        f.write("-- search and for where a piece off the gear lists comes from. One line an item: id;inventory type;item level;quality;\n")
        f.write("-- classes (class bits; empty: every class that can wear its kind);where (an index into where: the Horde's,\n")
        f.write("-- then the Alliance's when they differ);name. Sources: QuestieDB, cMaNGOS, LibItemDB (WoW Forever's client data).\n")
        f.write("local _, RG = ...\n")
        f.write("RG.ITEM_INDEX = {\n  where = {\n")
        for w, _ in sorted(where_ix.items(), key=lambda kv: kv[1]): f.write("    " + lua_str(w) + ",\n")
        f.write("  },\n  items = [" + eq + "[\n" + body + "\n]" + eq + "],\n}\n")
    CLASS_BIT = 2
    print("wrote ItemIndex.lua: %d items, %d places" % (len(lines), len(where_ix)), file=sys.stderr)

# wowsims/forever's best-in-slot pieces the lists couldn't take: no source in the data, or not for this class (a report)
if SIMS:
    print("wowsims presets: %s" % ", ".join(SIM_SETS_SEEN), file=sys.stderr)
    for _tok, _bis in sorted(SIM_BIS.items()):
        _miss = sorted(i for i in _bis if i not in LISTED.get(_tok, set()) and (_tok, i) not in TWINS)
        if _miss and (not ONLY or _tok in ONLY):
            print("%-8s best in slot, not on the lists (no source in the data): %s" % (_tok, ", ".join(
                "%s (%d)" % (items[i]["name"] if i in items else "?", i) for i in _miss)), file=sys.stderr)

# ---------------------------------------------------------------------------
# 2nd specs: gear to collect from level 30 for every other spec
# ---------------------------------------------------------------------------
if SPECS_JSON:
    specs = json.load(open(SPECS_JSON))
    out = ["-- GENERATED by tools/gear/gen.py --specs: do not edit by hand.",
           "-- Gear to start collecting for every 2nd spec (Classes/Specs.lua), levels %d-60: quest rewards" % SPEC_FROM,
           "-- a character of that class can get, dungeon boss drops and vendors, scored with",
           "-- the spec's own weights. SPEC_GEAR is for the Horde, SPEC_GEAR_A for the Alliance.",
           "-- Stats: cMaNGOS classic DB; sources: QuestieDB merged Forever data.",
           "-- Leveling specs use their class's gear guide instead (Classes/<Class>Gear.lua).",
           "local _, RG = ..."]
    for var, ally in (("RG.SPEC_GEAR", False), ("RG.SPEC_GEAR_A", True)):
        out.append("%s = %s or {}" % (var, var))
        for tok in sorted(specs):
            C = CLASSES.get(tok)
            if not C: continue
            out.append("%s.%s = {" % (var, tok))
            for sp in specs[tok]:
                if sp.get("main"): continue
                picked = spec_pick(C, sp, ally)
                tag_bis(picked, tok)
                cnt = defaultdict(int)
                for c in picked: cnt[c["slot"]] += 1
                print("%-8s %-14s %s picked %3d: %s" % (C["name"], sp["name"], "Alliance" if ally else "Horde", len(picked), dict(sorted(cnt.items()))), file=sys.stderr)
                out.append("  %s = {" % sp["key"])
                for c in picked: out.append("  " + entry(c).rstrip("\n"))
                out.append("  },")
            out.append("}")
    with open(os.path.join(addon_dir, 'Classes', 'SpecGear.lua'), "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")

# ---------------------------------------------------------------------------
# --wowsims: what wowsims lists as a 5-player dungeon boss drop that the guide still has no source for, and why (a report)
# ---------------------------------------------------------------------------
if WOWSIMS and os.environ.get("WS_REPORT"):
    DUNGEON_NAMES = set(DUNGEON.values())
    import collections
    why = collections.defaultdict(list)
    for iid, srcs in WS.items():
        it = items.get(iid)
        if not it: continue
        for x in srcs:
            if "drop" not in x: continue
            dr = x["drop"]
            zn = WS_ZONE.get(dr.get("zoneId")) or ""
            if zn not in DUNGEON_NAMES or zn in RAIDS: continue
            if dr.get("difficulty") not in (1, None): continue
            n = WS_NPC.get(dr.get("npcId"))
            if sources(iid) or sources(iid, True): continue
            r = "no npc" if not n else ("npc unknown to QuestieDB" if str(dr["npcId"]) not in FN else
                 ("npc is trash (rank<1)" if (FN[str(dr["npcId"])].get("rank") or 0) < 1 else "other"))
            why[r].append("%s (%d) %s | %s | %s | req %s q%s" % (it["name"], iid, it.get("InventoryType"), zn, n and n["name"], it.get("RequiredLevel"), it.get("Quality")))
    for r, l in why.items():
        print("== %s: %d" % (r, len(l)), file=sys.stderr)
        for t in l[:400]: print("   " + t, file=sys.stderr)

# CHECK=<file of item names>: for each name, where the guide's data says it comes from (a loot table from a guide site is checked this way)
if os.environ.get("CHECK"):
    CLASS_BIT = -1
    byname = defaultdict(list)
    for iid, d in items.items(): byname[d["name"].lower()].append(iid)
    for ln in open(os.environ["CHECK"], encoding="utf-8"):
        nm = ln.strip()
        if not nm: continue
        ids = byname.get(nm.lower(), [])
        if not ids: print("MISSING   %s: not in the item data" % nm, file=sys.stderr); continue
        for iid in ids:
            sr = sources(iid) or (sources(iid, True) and [dict(x, a=1) for x in sources(iid, True)])
            print("%-9s %s (%d): %s" % ("ok" if sr else "NO SOURCE", nm, iid, "; ".join("%s %s%s" % (x["how"], x["src"], " (Alliance)" if x.get("a") else "") for x in (sr or [])[:3])), file=sys.stderr)
