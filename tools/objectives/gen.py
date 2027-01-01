"""Build Objectives.lua: for every quest a Horde character can take (any race, any class),
who gives it, where to finish it and where its objectives are (kill / loot / use), from
QuestieDB's merged WoW Forever data (see tools/qdb). Race- and class-only quests carry
ra = race letters and cl = class letters; the add-on filters them for your character.
Objective spots: each mob's real spawns are grouped into a few hunting areas per zone (nearest area wins in game),
and for "collect an item" objectives the mobs that drop it most often come first (drop chances from the cMaNGOS
loot tables when --sql is given).
Hand-checked fixes from Polestar's forever-db (its corrections layer, CC BY 4.0, each fix backed by players' recordings,
live client data or an in-game check) go on top of QuestieDB's data when --fixes <forever-db folder> is given: who can
take a quest (races, classes), what comes first, levels, givers, turn-ins, objectives, and quests not in the game.
Usage: python3 gen.py <QuestieDB checkout> <forever.json from dump.lua> [Waypath+ folder] [--sql classic.sql] [--fixes forever-db]
       [--guides <Polestar>/guides]: where Polestar's guides (GPL-3.0) do objectives none of the data shows
       [--foreverdb <foreverfraddons/forever-db checkout>]: drop rates the other two sources don't have"""
import json, re, sys, os
SQL = None
FIXES = None
GUIDES = None   # Polestar's guides folder: where they do objectives the data has no spot for
if '--guides' in sys.argv:
    i = sys.argv.index('--guides'); GUIDES = sys.argv[i + 1]; del sys.argv[i:i + 2]
if '--fixes' in sys.argv:
    i = sys.argv.index('--fixes'); FIXES = sys.argv[i + 1]; del sys.argv[i:i + 2]
if '--sql' in sys.argv:
    i = sys.argv.index('--sql'); SQL = sys.argv[i + 1]; del sys.argv[i:i + 2]
WAGO = None   # --wago <dir>: WoW Forever's own client tables (the data/wago branch): how its items are bound
if '--wago' in sys.argv:
    i = sys.argv.index('--wago'); WAGO = sys.argv[i + 1]; del sys.argv[i:i + 2]
FDB = None    # --foreverdb <dir>: a foreverfraddons/forever-db checkout (GPL-3.0): drop rates neither source above has
if '--foreverdb' in sys.argv:
    i = sys.argv.index('--foreverdb'); FDB = sys.argv[i + 1]; del sys.argv[i:i + 2]
QDB = sys.argv[1].rstrip('/') + '/'
def _sorted_pairs(kv):
    """Dicts from the Lua dumps come in random order; sort keys (numbers first) so every run picks the same spawn."""
    def k(x):
        s = x[0]
        return (0, int(s), '') if s.lstrip('-').isdigit() else (1, 0, s)
    return dict(sorted(kv, key=k))
D = json.load(open(sys.argv[2], encoding='utf-8'), object_pairs_hook=_sorted_pairs)
# Hand-checked NPC facts QuestieDB has wrong (npcs.json): a giver's faction, which makes their quests one faction's;
# zones a spawn is listed in that the NPC isn't in
for _nid, _fix in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'npcs.json'), encoding='utf-8')).items():
    _e = D['npcs'].get(_nid)
    if _nid.startswith('_') or _e is None: continue
    if 'notIn' in _fix:   # zones QuestieDB lists a spawn in that the NPC isn't in (area IDs)
        _sp = _e.get('2') if isinstance(_e, dict) else (_e[1] if len(_e) > 1 else None)
        if isinstance(_sp, dict):
            for _z in _fix['notIn']: _sp.pop(str(_z), None)
    if 'faction' not in _fix: continue
    if isinstance(_e, dict): _e['3'] = _fix['faction']
    else: _e = list(_e) + [None] * max(0, 3 - len(_e)); _e[2] = _fix['faction']; D['npcs'][_nid] = _e
RET = (sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')).rstrip('/') + '/'
ui = {int(a): int(b) for a, b in re.findall(r'\[(\d+)\]\s*=\s*(\d+)', open(QDB + 'support/Forever/Zones/areaIdToUiMapId.lua').read())}
# Horde races: Orc, Undead, Tauren, Troll, Skyborne (Windshaper)
RACES = [(2, 'O'), (16, 'U'), (32, 'T'), (128, 'R'), (8589934592, 'S'), (1, 'H'), (4, 'D'), (8, 'N'), (64, 'G'), (4294967296, 'A')]
HORDE = sum(b for b, _ in RACES)   # every playable race, both factions
HORDE_BITS = 2 | 16 | 32 | 128 | 8589934592      # Orc, Undead, Tauren, Troll, Skyborne (Horde)
ALLY_BITS = 1 | 4 | 8 | 64 | 4294967296           # Human, Dwarf, Night Elf, Gnome, Skyborne (Alliance)
CLASSES = [(1, 'W'), (2, 'P'), (4, 'H'), (8, 'R'), (16, 'I'), (64, 'S'), (128, 'M'), (256, 'L'), (1024, 'D')]
ALL_CLASSES = sum(b for b, _ in CLASSES)

# QuestieDB's quest categories (zoneOrSort, negative) for world events: their quests are only there while the event is on
HOLIDAYS = {-22: 'Seasonal', -284: "Children's Week", -364: 'Darkmoon Faire', -366: 'Lunar Festival', -369: 'Midsummer'}
# ...but -284 is the game's "Special", which also holds the library books' quests: theirs start with the librarians
# (Owen Thadd, Garion Wendell) and the mage trainers beside them (Oran Snakewrithe, Jennea Cannon), and no event is on
LIBRARY = {211022, 211033, 7825, 5497}
def at(arr, i):  # 1-based access to a Lua array that may have been encoded as a dict
    if arr is None: return None
    if isinstance(arr, dict): return arr.get(str(i))
    return arr[i - 1] if 0 < i <= len(arr) else None
def spawns_of(kind, id_):
    e = D['npcs' if kind == 'npc' else 'objects'].get(str(id_))
    if not e: return (None, {})
    sp = at(e, 2) or {}
    if isinstance(sp, list): sp = {}
    return (at(e, 1), sp)
# The Darkmoon Faire's people: there one week in four, at its grounds in Elwynn Forest or Mulgore, and Lhara sells her
# leather a few at a time. Not a vendor to send anyone to for what a quest has you bring: that comes from the auction
# house instead (a Horde mage in Orgrimmar was sent to Elwynn for 20 Enchanted Leather, with 2367 on the auction house:
# the user's call, 2026-12-06). Known as the ones who stand only where Silas Darkmoon does, on both grounds (a box
# around one ground alone takes in Goldshire's innkeeper and trade supplier).
def _faire_people():
    silas = spawns_of('npc', 14823)[1]
    if not silas: return set()
    def on_grounds(sp):
        if not sp or set(sp) != set(silas): return False
        for z, pts in sp.items():
            sx, sy = silas[z][0][:2]
            if any(not p or p[0] is None or abs(p[0] - sx) > 4 or abs(p[1] - sy) > 4 for p in pts): return False
        return True
    return {int(k) for k in D['npcs'] if on_grounds(spawns_of('npc', k)[1])}
FAIRE = _faire_people()
def rep_points(sp, prefer_zone, maxzones=3):
    """One representative point per zone: the real spawn closest to that zone's centroid."""
    out = []
    zones = sorted(sp.items(), key=lambda kv: (0 if int(kv[0]) == prefer_zone else 1, -len(kv[1])))
    for z, pts in zones:
        z = int(z)
        if z not in ui: continue
        pts = [p for p in pts if p and p[0] is not None and p[0] >= 0]
        if not pts: continue
        cx = sum(p[0] for p in pts) / len(pts); cy = sum(p[1] for p in pts) / len(pts)
        x, y = min(pts, key=lambda p: (p[0] - cx) ** 2 + (p[1] - cy) ** 2)[:2]   # (a spawn can carry a phase after x, y)
        out.append((ui[z], round(x, 1), round(y, 1)))
        if len(out) >= maxzones: break
    return out
def cluster_points(sp, prefer_zone, maxzones=2, per_zone=4):
    """Hunting areas: each zone's spawns grouped (k-means) into up to per_zone areas, biggest first; each area is
    the real spawn nearest its middle. Returned biggest areas first across zones."""
    out = []
    zones = sorted(sp.items(), key=lambda kv: (0 if int(kv[0]) == prefer_zone else 1, -len(kv[1])))
    nz = 0
    for z, pts in zones:
        z = int(z)
        if z not in ui: continue
        pts = sorted([(p[0], p[1]) for p in pts if p and p[0] is not None and p[0] >= 0])
        if not pts: continue
        k = max(1, min(per_zone, len(pts) // 5 or 1))
        # deterministic start: spread the seeds along the sorted list
        cent = [pts[int(i * (len(pts) - 1) / max(1, k - 1))] if k > 1 else (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)) for i in range(k)]
        for _ in range(12):
            groups = [[] for _ in cent]
            for p in pts:
                j = min(range(len(cent)), key=lambda j: (p[0] - cent[j][0]) ** 2 + (p[1] - cent[j][1]) ** 2)
                groups[j].append(p)
            cent = [(sum(q[0] for q in g) / len(g), sum(q[1] for q in g) / len(g)) if g else cent[j] for j, g in enumerate(groups)]
        areas = []
        for c, g in zip(cent, groups):
            if not g: continue
            if len(g) < 2 and len(pts) >= 6: continue   # a lone spawn far from the rest is not a hunting area
            x, y = min(g, key=lambda p: (p[0] - c[0]) ** 2 + (p[1] - c[1]) ** 2)
            areas.append((len(g), ui[z], round(x, 1), round(y, 1)))
        if not areas:
            c = (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))
            x, y = min(pts, key=lambda p: (p[0] - c[0]) ** 2 + (p[1] - c[1]) ** 2)
            areas = [(len(pts), ui[z], round(x, 1), round(y, 1))]
        areas.sort(key=lambda a: -a[0])
        out += [a[1:] for a in areas]
        nz += 1
        if nz >= maxzones: break
    return out
# drop chances: creature entry -> loot id -> {item: chance %}
DROP = {}
# How often an item drops, from forever-db's item sources (CC BY 4.0): (item, 'npc' or 'object', id) -> percent.
# Read before the cMaNGOS tables: it knows Forever's own items too. SURE_DROP: the same as tools/routes/gen.py's.
CHANCE = {}
REQ = {}   # quest -> {item: how many} (cMaNGOS quest_template, with --sql)
SRC_ITEM = {}   # quest -> the item its giver hands you to use (cMaNGOS quest_template's SrcItemId, with --sql)
ITEM_NAME = {}  # item -> its name (cMaNGOS item_template, with --sql; Polestar forever-db's items, with --fixes)
BOND = {}  # item -> 1 bound when picked up, 4 a quest item... (cMaNGOS item_template with --sql; the client's, with --wago): only 0, 2, 3 can be bought
SURE_DROP = 90
OBJ_USED = set()   # every object a quest starts from, asks you to use or is handed in at
GO_DISPLAY = {}    # object -> its display (cMaNGOS gameobject_template, with --sql)
GO_TYPE = {}       # object -> its type (Polestar forever-db's objects, which know WoW Forever's new ones; else cMaNGOS)
GO_FILE = {}       # display -> the model file the game draws (the client's GameObjectDisplayInfo, with --wago)
if FIXES and os.path.exists(os.path.join(FIXES, 'data', 'object.jsonl')):
    for _line in open(os.path.join(FIXES, 'data', 'object.jsonl'), encoding='utf-8'):
        _r = json.loads(_line)
        if _r.get('type') is not None: GO_TYPE[int(_r['id'])] = int(_r['type'])
if FIXES and os.path.exists(os.path.join(FIXES, 'data', 'item_source.jsonl')):
    for _line in open(os.path.join(FIXES, 'data', 'item_source.jsonl'), encoding='utf-8'):
        _r = json.loads(_line)
        if _r.get('chance') is not None: CHANCE[(_r['item'], _r['kind'], _r['id'])] = _r['chance']
# How often an item drops, from ForeverDB (foreverfraddons/forever-db: the median of VMaNGOS, cMaNGOS, pfQuest and
# AllTheThings, replaced by WoW Forever players' own counts where they have them): item -> {('npc' or 'object', id): percent}.
# Read last, only for what forever-db's item sources and the cMaNGOS tables don't have. The add-on's files are Lua
# tables written by its tools/slice.py; they're read here as text, never run.
FDB_CHANCE = {}
if FDB:
    import glob
    _tab = None
    for _f in sorted(glob.glob(os.path.join(FDB, 'ForeverDB_Full', 'ForeverDB_Full*.lua'))):
        for _line in open(_f, encoding='utf-8'):
            _m = re.search(r'local t = D\.(\w+)', _line)
            if _m: _tab = {'drop': 'npc', 'odrop': 'object'}.get(_m.group(1)); continue
            if not _tab: continue
            _m = re.match(r't\[(\d+)\]=\{([-\d,]*)\}', _line)
            if not _m: continue
            _v = [int(x) for x in _m.group(2).split(',') if x]
            for _j in range(0, len(_v) - 1, 2):
                if _v[_j + 1] > 0: FDB_CHANCE.setdefault(int(_m.group(1)), {})[(_tab, _v[_j])] = _v[_j + 1] / 100.0   # (per 10000)
    print('ForeverDB drop rates for %d items' % len(FDB_CHANCE), file=sys.stderr)
# Which of those rates WoW Forever players counted (ForeverDB's `seen`, in its ForeverDB folder): {(item, 'npc' or
# 'object', id)}. A counted rate is drops per corpse looted by anyone, with the quest or without, so a quest item that
# only drops while you're on the quest comes out far too low (Head of Rend Blackhand 4%, 1 in 25): it never lowers a
# rate. The others are the median of the server databases, which lower a 100 that is only a placeholder.
FDB_COUNTED = set()
if FDB:
    _tab = None
    for _f in sorted(glob.glob(os.path.join(FDB, 'ForeverDB', 'ForeverDB*.lua'))):
        for _line in open(_f, encoding='utf-8'):
            _m = re.search(r'local t = D\.(\w+)', _line)
            if _m: _tab = _m.group(1) == 'seen'; continue
            if not _tab: continue
            _m = re.match(r't\["([co])(\d+)"\]=\{(.*)\}\s*$', _line)
            if not _m: continue
            for _i in re.findall(r'\[(\d+)\]=\{', _m.group(3)):
                FDB_COUNTED.add((int(_i), 'npc' if _m.group(1) == 'c' else 'object', int(_m.group(2))))
    print('ForeverDB counted rates: %d' % len(FDB_COUNTED), file=sys.stderr)
    if not FDB_COUNTED: print('warning: ForeverDB has no counts (its ForeverDB folder): no 100% is lowered', file=sys.stderr)
if SQL:
    print('reading drop chances...', file=sys.stderr)
    sqltxt = open(SQL, encoding='utf-8', errors='replace').read()
    def _cols(t):
        m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % t, sqltxt, re.S)
        return re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
    def _rows(t):
        """every row of a table's INSERTs, honouring quoted strings (names hold commas and brackets)"""
        for m in re.finditer(r"INSERT INTO `%s` VALUES " % t, sqltxt):
            i, n = m.end(), len(sqltxt)
            while i < n and sqltxt[i] == '(':
                i += 1; row, cur, inq = [], [], False
                while True:
                    c = sqltxt[i]
                    if inq:
                        if c == '\\': cur.append(sqltxt[i + 1]); i += 2; continue
                        if c == "'":
                            if sqltxt[i + 1] == "'": cur.append("'"); i += 2; continue
                            inq = False; i += 1; continue
                        cur.append(c); i += 1; continue
                    if c == "'": inq = True; i += 1; continue
                    if c == ',': row.append(''.join(cur)); cur = []; i += 1; continue
                    if c == ')': row.append(''.join(cur)); i += 1; break
                    cur.append(c); i += 1
                yield row
                if sqltxt[i] == ',': i += 1
                else: break
    cc = _cols('creature_template'); ie, il = cc.index('Entry'), cc.index('LootId')
    lootof = {}
    for r in _rows('creature_template'):
        try: lootof[int(r[ie])] = int(r[il])
        except Exception: pass
    lc = _cols('creature_loot_template'); le, li, lch = lc.index('entry'), lc.index('item'), lc.index('ChanceOrQuestChance')
    byloot = {}
    for r in _rows('creature_loot_template'):
        try: byloot.setdefault(int(r[le]), {})[int(r[li])] = abs(float(r[lch]))
        except Exception: pass
    for e, l in lootof.items():
        if l and l in byloot: DROP[e] = byloot[l]
    # how many of each item a quest asks for (QuestieDB's objectives don't say): for quests you can only take once you
    # have the items (see bi below)
    qc = _cols('quest_template'); qe = qc.index('entry')
    qi = [(qc.index('ReqItemId%d' % n), qc.index('ReqItemCount%d' % n)) for n in range(1, 5)]
    qs_ = qc.index('SrcItemId')
    for r in _rows('quest_template'):
        try: REQ[int(r[qe])] = {int(r[a]): int(r[b]) for a, b in qi if int(r[a]) > 0}
        except Exception: pass
        try:
            if int(r[qs_]) > 0: SRC_ITEM[int(r[qe])] = int(r[qs_])
        except Exception: pass
    ic = _cols('item_template'); ii, ib, inm = ic.index('entry'), ic.index('bonding'), ic.index('name')
    for r in _rows('item_template'):
        try: BOND[int(r[ii])] = int(r[ib]); ITEM_NAME.setdefault(int(r[ii]), r[inm])
        except Exception: pass
    # what each object looks like (its display), and what kind it is (chest, quest giver, book...): ObjectModels.lua
    gc = _cols('gameobject_template'); ge, gd, gt = gc.index('entry'), gc.index('displayId'), gc.index('type')
    for r in _rows('gameobject_template'):
        try: GO_DISPLAY[int(r[ge])] = int(r[gd]); GO_TYPE.setdefault(int(r[ge]), int(r[gt]))
        except Exception: pass
    del sqltxt
    print('drop tables for %d creatures' % len(DROP), file=sys.stderr)
# How each item is bound, from the client's own item table: it knows WoW Forever's new items, which cMaNGOS doesn't
# (Mote of Unstable Magic, bound when picked up, was sent to the auction house). It wins over cMaNGOS.
# (0 not bound, 1 when picked up, 2 when equipped, 3 when used, 4 a quest item, others: account-bound)
if WAGO:
    import csv, gzip
    _p = os.path.join(WAGO, 'ItemSparse.csv.gz')
    with (gzip.open(_p, 'rt', encoding='utf-8') if os.path.exists(_p) else open(os.path.join(WAGO, 'ItemSparse.csv'), encoding='utf-8')) as _f:
        for _r in csv.DictReader(_f):
            try: BOND[int(_r['ID'])] = int(_r['Bonding'] or 0)
            except (KeyError, ValueError): pass
    print('bonding for %d items from the client' % len(BOND), file=sys.stderr)
    _p = os.path.join(WAGO, 'GameObjectDisplayInfo.csv.gz')
    if not os.path.exists(_p): _p = os.path.join(WAGO, 'GameObjectDisplayInfo.csv')
    if os.path.exists(_p):
        with (gzip.open(_p, 'rt', encoding='utf-8') if _p.endswith('.gz') else open(_p, encoding='utf-8')) as _f:
            for _r in csv.DictReader(_f):
                try:
                    if int(_r['FileDataID'] or 0) > 0: GO_FILE[int(_r['ID'])] = int(_r['FileDataID'])
                except (KeyError, ValueError): pass
        print('models for %d object displays from the client' % len(GO_FILE), file=sys.stderr)
def L(o):  # objective entry as a 1-based list
    if isinstance(o, dict): return [o.get(str(i)) for i in range(1, 5)]
    return list(o) + [None] * 4
def lstr(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'

# ---------------------------------------------------------------------------
# Polestar forever-db's hand-checked quest fixes (CC BY 4.0), on top of QuestieDB's data
# (fields of the dumped quest: 1 name, 2 givers, 3 turn-ins, 4 required level, 5 level, 6 races, 7 objectives,
# 10 classes, 11 all-of prerequisites, 12 any-of prerequisites, 13 exclusive with, 17 next, 19 breadcrumb for)
# ---------------------------------------------------------------------------
FIXED = 0
TALK_FIX = set()      # (quest, NPC) a fix calls someone to talk to, applied or not (a creature you interact with, below)
SKILL_EVENTS = {}     # quest -> its objectives' words, when they are only a skill to raise ("Raise your first aid skill to 20")
EVENT_WORDS = {}      # quest -> {the fix's words its "Credit" creature objectives took: the creature's name} (said as they are)
SKILL_RAISE = re.compile(r'Raise your [\w ]+ skill to \d+$')
def _arr(v): return [] if v is None else [v[x] for x in sorted(v, key=int)] if isinstance(v, dict) else list(v)
if FIXES and os.path.exists(os.path.join(FIXES, 'data', 'item.jsonl')):
    for _line in open(os.path.join(FIXES, 'data', 'item.jsonl'), encoding='utf-8'):
        try:
            _j = json.loads(_line)
            if _j.get('name'): ITEM_NAME.setdefault(int(_j['id']), _j['name'])
        except (ValueError, KeyError): pass
if FIXES and os.path.exists(os.path.join(FIXES, 'corrections', 'quests.json')):
    corr = json.load(open(os.path.join(FIXES, 'corrections', 'quests.json'), encoding='utf-8'))
    Q = D['quests']
    def qlist(q):
        if isinstance(q, dict): return [q.get(str(i)) for i in range(1, 28)]
        return list(q) + [None] * (27 - len(q))
    gone = {k for k, v in corr.items() if v.get('remove')}
    for k in gone: Q.pop(k, None)
    for k, v in corr.items():
        st = v.get('set')
        if not st or k not in Q: continue
        q = qlist(Q[k])
        def put(i, val): q[i - 1] = val
        if 'title' in st: put(1, st['title'])
        if 'minLevel' in st: put(4, st['minLevel'])
        if 'level' in st: put(5, st['level'])
        if 'races' in st: put(6, st['races'])
        if 'classes' in st: put(10, st['classes'])
        if 'preAll' in st or 'preAny' in st:
            if 'preAll' in st: put(11, st['preAll'] or None)
            if 'preAny' in st: put(12, st['preAny'] or None)
        elif 'pre' in st: put(11, None); put(12, st['pre'] or None)
        if 'excl' in st: put(13, st['excl'] or None)
        if 'next' in st: put(17, st['next'])
        if 'breadcrumbFor' in st: put(19, st['breadcrumbFor'])
        if 'start' in st:
            s_ = st['start']; put(2, [s_.get('npc') or [], s_.get('object') or [], s_.get('item') or []])
        if 'end' in st:
            e_ = st['end']; put(3, [e_.get('npc') or [], e_.get('object') or []])
        if 'objectives' in st:
            objs = st['objectives']
            for o in objs:
                if o.get('type') == 'talk' and o.get('id'): TALK_FIX.add((int(k), int(o['id'])))
            have = [o for o in objs if o.get('type') in ('kill', 'object', 'item')]
            # (a profession quest's one objective, raising the skill: Camping 101's "Raise your first aid skill to 20".
            # The data's creature objective was the trainer you hand it in to, and the add-on said "Kill Nurse Neela".
            # It has no spot: the objective goes, and the skill to raise is written as an event of its own, below)
            skill = [o.get('text') for o in objs if o.get('type') == 'event' and SKILL_RAISE.match(o.get('text') or '')]
            if not have and objs and len(skill) == len(objs):
                old = qlist(q[6]) if q[6] else [None] * 24
                put(7, [None, None, None, old[3], None])
                SKILL_EVENTS[k] = skill
            # (talking to someone or an event has no spot to show: those fixes keep the objectives the map can show)
            elif have or not objs:
                old = qlist(q[6]) if q[6] else [None] * 24
                # (a creature the data marks with Questie's interact icon, 17, keeps it: you use something on it, not
                # kill it. Kodo Roundup's Aged Kodo, tamed with the Kodo Kombobulator)
                icon = {}
                for c in _arr(old[0]):
                    c = L(c)
                    if c[2] == 17: icon[c[0]] = 17
                for c in _arr(old[4]):
                    c = L(c)
                    if c[3] == 17:
                        for i in _arr(c[0]): icon[i] = 17
                # (someone to talk to among them keeps its place, with Questie's talk icon, 5, as QuestieDB marks its own:
                # it was dropped, Aamelia Windfield's in 92693 among five)
                kills = [[o['id'], o.get('text')] + ([5] if o.get('type') == 'talk' else [icon[o['id']]] if o['id'] in icon else [])
                         for o in objs if o.get('type') in ('kill', 'talk')]
                obs = [[o['id'], o.get('text')] for o in objs if o.get('type') == 'object']
                its = [[o['id'], o.get('text')] for o in objs if o.get('type') == 'item']
                put(7, [kills or None, obs or None, its or None, old[3], None])
            else:
                # (the game's own words for creature objectives the data names only by a placeholder "Credit" creature:
                # Valuable Vantages' three vials read "Kill Credit"; the log says "Western vial placed". Only when there
                # are as many as the fix's lines, in their order; the creatures keep their spots)
                old = qlist(q[6]) if q[6] else None
                words = [o.get('text') for o in objs]
                if old and all(words):
                    slots = [(0, i, 1) for i in range(len(_arr(old[0])))] + [(4, i, 2) for i in range(len(_arr(old[4])))]
                    def cname(f, i, t):
                        c = L(_arr(old[f])[i])
                        if c[t]: return c[t]
                        ids = c[0] if isinstance(c[0], list) else [c[0]]
                        return ' '.join(str(at(D['npcs'].get(str(x)) or [], 1) or '') for x in ids)
                    if len(slots) == len(words) and all(re.search(r'credit', cname(*s), re.I) for s in slots):
                        was = [cname(*s_) for s_ in slots]
                        lists = {0: [L(c) for c in _arr(old[0])], 4: [L(c) for c in _arr(old[4])]}
                        for (f, i, t), w in zip(slots, words): lists[f][i][t] = w
                        old[0] = lists[0] or None; old[4] = lists[4] or None
                        put(7, old)
                        EVENT_WORDS[k] = dict(zip(words, was))
        Q[k] = q
        FIXED += 1
    # quests not in the game: nothing else waits for them
    for k, q in Q.items():
        ql = qlist(q)
        for i in (11, 12):
            pre = ql[i - 1]
            if isinstance(pre, (list, dict)):
                vals = list(pre.values()) if isinstance(pre, dict) else pre
                keep = [x for x in vals if str(x) not in gone]
                if len(keep) != len(vals): ql[i - 1] = keep or None; Q[k] = ql
    print('forever-db fixes: %d quests changed, %d taken out (not in the game)' % (FIXED, len(gone)), file=sys.stderr)

# Hand-checked places for quests QuestieDB has no spot for (an event, somewhere to go): places.json, each with where it
# was checked
PLACES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'places.json'), encoding='utf-8'))
PLACES = {k: v for k, v in PLACES.items() if not k.startswith('_')}
# Hand-checked requirements the data lacks (requires.json): quests handed in first, and a faction's standing by name
REQUIRES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'requires.json'), encoding='utf-8'))
REQUIRES = {k: v for k, v in REQUIRES.items() if not k.startswith('_')}
# (a quest seen to be repeatable that the data doesn't flag, Beads for Brerufa: the flag QuestieDB uses for them, so it
# is one everywhere below; tools/routes/gen.py does the same)
for _k, _v in REQUIRES.items():
    _q = D['quests'].get(_k)
    if not (_v.get('repeatable') and _q is not None): continue
    if isinstance(_q, dict): _q['9'] = (_q.get('9') or 0) | 1
    else: _q = list(_q) + [None] * max(0, 9 - len(_q)); _q[8] = (_q[8] or 0) | 1; D['quests'][_k] = _q
# Drop rates seen in play (rates.json), for items no source has a rate for: read before every source. Each entry says
# who saw it and when; "each" is how many one drop gives on average (Wormwing Pinfeathers: one or two)
RATES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'rates.json'), encoding='utf-8'))
RATES = {int(k): v for k, v in RATES.items() if not k.startswith('_')}
def seen_rate(item, npc):
    r = RATES.get(int(item)) if item else None
    if not r or (r.get('npcs') and int(npc) not in r['npcs']): return None
    return float(r['chance'])
# The capitals: a kill objective whose mobs are only there, for a quest given and handed in elsewhere, matched a
# creature somewhere else entirely (Memory Mist's "Wisp" in Mount Hyjal took Darnassus's wisps)
CAPITALS = {1453, 1454, 1455, 1456, 1457, 1458}   # Stormwind, Orgrimmar, Ironforge, Thunder Bluff, Darnassus, Undercity
def giver_point(q, prefer_zone):
    """Where a quest's first giver with a known spot stands, or None."""
    for gi in (at(at(q, 2), 1) or []):
        p = rep_points(spawns_of('npc', gi)[1] or {}, prefer_zone, 1)
        if p: return p[0]
    return None
# Hand-checked quest items you make from another item that drops (made.json): Coagulated Rot from 7 Living Rot
INTERACT = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'interact.json'), encoding='utf-8'))
INTERACT = {int(k): v for k, v in INTERACT.items() if not k.startswith('_')}
UNSURE = []   # creatures to interact with whose deed no source says: "Interact with" (listed when the run ends)
# Objects the data gives one name where the game's own objective tells them apart ("Ruined Ballista reclaimed", Violence Into
# Verdure in Mount Hyjal, all three "Ruined War Machinery" in the data): places of their own, in words the game's count is
# matched to, so that the one left is the one shown
OBJ_CALLED = {642327: 'Use Bag of Enchanted Seeds: the Ruined Ballista', 642498: 'Use Bag of Enchanted Seeds: the Ruined Catapult',
              642501: 'Use Bag of Enchanted Seeds: the Ruined Flying Machine'}
def common_name(names):
    """The words every one of these names shares at its start or its end: "Deathguard" for Deathguard Linnea, Deathguard
    Dillinger..., "Devilsaur" for Devilsaur, Ironhide Devilsaur and Tyrant Devilsaur. None when they share none."""
    ws = [n.split() for n in names if n]
    if not ws: return None
    def lead(lists):
        got = []
        for words in zip(*lists):
            if len(set(words)) > 1: break
            got.append(words[0])
        return got
    start = lead(ws)
    if start: return ' '.join(start)
    end = lead([w[::-1] for w in ws])
    return ' '.join(reversed(end)) if end else None
MADE = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'made.json'), encoding='utf-8'))
MADE = {int(k): v for k, v in MADE.items() if not k.startswith('_')}
# Hand-checked items to get before an objective can be done, and objectives QuestieDB leaves out (first.json): GetFirst.lua
FIRST = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'first.json'), encoding='utf-8'))
FIRST = {int(k): v for k, v in FIRST.items() if not k.startswith('_')}
FIRST_OUT = {}
# PvP quests (pvp.json: the ones the server database calls PvP; and every quest of a battleground zone): marked
# pvp=true, and the add-on leaves them out of every plan and list (RG.QuestForMe). Keep tools/routes/gen.py the same.
PVP = set(json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'pvp.json'), encoding='utf-8'))['quests'])
PVP_ZONES = (2597, 3277, 3358)   # Alterac Valley, Warsong Gulch, Arathi Basin
STANDING = {'Hated': -42000, 'Hostile': -6000, 'Unfriendly': -3000, 'Neutral': 0, 'Friendly': 3000, 'Honored': 9000,
            'Revered': 21000, 'Exalted': 42000}
def vals(v):   # a Lua array from the dump (a list, or a dict when it had holes), as a list
    if v is None: return []
    if isinstance(v, dict): return [v[k] for k in sorted(v, key=lambda k: int(k) if k.isdigit() else 0)]
    return list(v)
def places(spawn, prefer_zone):
    """QuestieDB's {[areaID] = {{x, y}, ...}} as {(uiMapID, x, y, 0), ...}, the preferred zone first."""
    out = []
    if isinstance(spawn, list): spawn = {str(i + 1): v for i, v in enumerate(spawn) if v}   # (area 1 alone dumps as a list)
    if not isinstance(spawn, dict): return out
    for z, pts in sorted(spawn.items(), key=lambda kv: 0 if str(kv[0]) == str(prefer_zone) else 1):
        if not str(z).lstrip('-').isdigit() or int(z) not in ui: continue
        for p in vals(pts):
            p = vals(p)
            if len(p) >= 2 and p[0] is not None and p[1] is not None and p[0] >= 0:
                pt = (ui[int(z)], round(p[0], 1), round(p[1], 1), 0)
                if pt not in out: out.append(pt)
    return out

# Where Polestar's guides (GPL-3.0, like Waypath+; by the Polestar authors) do a quest's objective: for quests none of
# the data above has a spot for. Their lines give the spot (@x,y, on the step's or guide's zone unless "map N" says), the
# objective (quest N.k) and a note ("-- fill the gourd"). Guides on other coordinates ("coords era": exploration and
# professions) are left out, and so are items you bring rather than go somewhere for ("in your bags", "made by", "bought").
PS = {}
# (and, spot or none, the item a quest's line says to use and the NPCs it says to talk to: for creatures you do
# something to rather than kill, below)
PS_USE, PS_TALK = {}, {}   # quest -> {item IDs} / {NPC IDs}
PS_VERBS = ('complete', 'use', 'interact', 'explore', 'kill', 'collect', 'talk')
PS_SKIP = re.compile(r'in your bags|made by|bought|\bbuy\b|vendor|auction house|raid of|play (a )?games?|\binside\b|\braid\b', re.I)
PS_BRING = re.compile(r'\s*(Bring|Obtain|Acquire|Deliver|Turn in|Earn|Gain)\b')
PS_NOMAP = {1459, 1460, 1461}   # (the battlegrounds: Alterac Valley, Warsong Gulch, Arathi Basin)
PS_DUNGEON = set()   # (the area IDs of dungeons and raids: their quests are done inside, where the arrow rests)
DUNGEON_AREAS = set()   # (the same, whatever the arguments: for the objectives' mobs)
for _m in re.finditer(r'^\s*\[(\d+)\]\s*=\s*\{"[^"]*",(\{[\d,]*\}|nil)', open(QDB + 'support/Forever/Zones/dungeons.lua', encoding='utf-8').read(), re.M):
    DUNGEON_AREAS.add(int(_m.group(1)))
    DUNGEON_AREAS |= {int(x) for x in re.findall(r'\d+', _m.group(2))}
for _m in re.finditer(r'\[(\d+)\]\s*=\s*(\d+),\s*--\s*Referenced dungeon area', open(QDB + 'support/Forever/Zones/areaIdToUiMapId.lua').read()):
    DUNGEON_AREAS.add(int(_m.group(1)))
if GUIDES and os.path.isdir(GUIDES):
    dsrc = open(QDB + 'support/Forever/Zones/dungeons.lua', encoding='utf-8').read()
    for m in re.finditer(r'^\s*\[(\d+)\]\s*=\s*\{"[^"]*",(\{[\d,]*\}|nil)', dsrc, re.M):
        PS_DUNGEON.add(int(m.group(1)))
        PS_DUNGEON |= {int(x) for x in re.findall(r'\d+', m.group(2))}
    for m in re.finditer(r'\[(\d+)\]\s*=\s*(\d+),\s*--\s*Referenced dungeon area', open(QDB + 'support/Forever/Zones/areaIdToUiMapId.lua').read()):
        PS_DUNGEON.add(int(m.group(1)))
    zname = {}
    for m in re.finditer(r'\[(\d+)\]\s*=\s*(\d+),\s*--\s*([^\n]+?)\s*$', open(QDB + 'support/Forever/Zones/areaIdToUiMapId.lua').read(), re.M):
        zname.setdefault(m.group(3).split(' -> ')[0].strip(), int(m.group(2)))
    # (WoW Forever's own zones, which QuestieDB's area table doesn't name: their uiMapIDs in the client's UiMap table)
    zname.update({'Mount Hyjal': 2482, 'Zephras Isle': 2521, 'Riverglades': 2548, "Shen'dralas": 2652, 'Darkspear Islands': 2524})
    nozone = set()
    # (the folders in name order too: os.walk lists them as the disk has them, and two machines put Pamela's Doll's spots
    # from two guides in a different order)
    for root, dirs, files in os.walk(GUIDES):
        dirs.sort()
        for fn in sorted(files):
            if not fn.endswith('.guide') or fn.startswith('dungeon-set') or 'collectibles' in root: continue   # (armour sets, mounts and pets)
            path = os.path.join(root, fn)
            text = open(path, encoding='utf-8').read()
            if re.search(r'^coords era', text, re.M): continue
            gzone = szone = None
            # A step with no zone line before a spot: the guide's own zone, as a rule. But some guides leave the zone
            # line out of a step that goes on where the step before was (Undercity reputation: Corin's Crossing, after
            # Nathanos's step in the Eastern Plaguelands), or put it after the spot. Those zones are kept as other
            # choices, and the quest's own data picks between them (ps_places)
            lines = text.splitlines()
            own, cur = {}, None   # step's first line -> the zone it names, wherever in the step
            for n, raw in enumerate(lines, 1):
                s = raw.strip()
                if not raw.startswith((' ', '\t')):
                    if s.startswith('step'): cur = n
                elif cur and s.startswith('zone ') and cur not in own: own[cur] = s[5:].strip()
            step, carried = None, None
            for n, raw in enumerate(lines, 1):
                s = raw.strip()
                if not s or s.startswith('#'): continue
                if not raw.startswith((' ', '\t')):
                    if s.startswith('zone '): gzone = s[5:].strip()
                    if s.startswith('step'):
                        if step in own: carried = own[step]
                        szone, step = None, n
                    continue
                if s.startswith('zone '): szone = s[5:].strip(); continue
                verb = s.split(' ', 1)[0]
                if verb not in PS_VERBS: continue
                code, _, note = s.partition('--')
                mu = re.match(r'(use|talk) (\d+) .*?\bquest (\d+)', code)
                if mu: (PS_USE if mu.group(1) == 'use' else PS_TALK).setdefault(int(mu.group(3)), set()).add(int(mu.group(2)))
                pos = re.search(r'@([\d.]+),([\d.]+)', code)
                if not pos or PS_SKIP.search(note): continue
                qs = [(int(a), int(b) if b else 0) for a, b in re.findall(r'quest (\d+)(?:\.(\d+))?', code)]
                m = re.match(r'complete (\d+)', s)
                if m: qs.append((int(m.group(1)), 0))
                mm = re.search(r'\bmap (\d+)', code)
                zn = szone or gzone or ''
                zm = re.match(r'map (\d+)$', zn)   # (a zone given by its map: "zone map 2521")
                mp = int(mm.group(1)) if mm else (int(zm.group(1)) if zm else zname.get(zn))
                if not mp: nozone.add(szone or gzone); continue
                if mp in PS_NOMAP: continue
                alts = ()
                if not (mm or szone):
                    alts = tuple(a for a in (zname.get(own.get(step) or ''), zname.get(carried or '')) if a and a != mp)
                for q, k in qs:
                    PS.setdefault(q, []).append((k, verb, note.strip(), (mp, round(float(pos.group(1)), 1), round(float(pos.group(2)), 1), 0), alts))
    print('Polestar guides: spots for %d quests%s' % (len(PS), ('; zones not known: ' + ', '.join(sorted(z for z in nozone if z))) if nozone else ''), file=sys.stderr)
def ps_label(verb, note, qname):
    note = re.split(r'\s*\(', note)[0].strip().rstrip(',.;:')
    if not note: return qname
    # (a note that names something, "Tree Sprouting Kit", gets the line's verb; one that already says what to do,
    # "grind the eight cones into the Pine Salve", is the label as it is)
    pre = {'talk': 'Talk to ', 'kill': 'Kill ', 'use': 'Use ', 'collect': 'Collect '}.get(verb, '') if note[0].isupper() else ''
    return pre + note if pre else note[0].upper() + note[1:]
def ps_places(qid, qname, maps=()):
    """A quest's spots in Polestar's guides as places: one per objective (quest N.k), in the objectives' order, the
    spots of the lines that only say where it's finished last; the same spot from several guides once.
    maps: the maps the quest's own data is on (giver, turn-in, objectives). A spot whose zone was only the guide's
    own, on none of them, goes on the step before's zone (or the one named later in its step) when that one is."""
    groups = {}
    for k, verb, note, pt, alts in PS.get(qid, []):
        if maps and pt[0] not in maps:
            alt = next((a for a in alts if a in maps), None)
            if alt: pt = (alt,) + pt[1:]
        g = groups.setdefault(k, {'label': None, 'pts': []})
        if not g['label'] and note: g['label'] = ps_label(verb, note, qname)
        if not any(p[0] == pt[0] and abs(p[1] - pt[1]) < 1 and abs(p[2] - pt[2]) < 1 for p in g['pts']): g['pts'].append(pt)
    return [(g['label'] or qname, g['pts'][:8]) for k, g in sorted(groups.items(), key=lambda kv: (kv[0] == 0, kv[0]))]

out, nq, nobj, npts = [], 0, 0, 0
for qid, q in sorted(D['quests'].items(), key=lambda kv: int(kv[0])):
    name, starts, ends, reqlvl, qlvl, races, objectives, zone, sflags, classes, preG, preS, excl = [at(q, i) for i in range(1, 14)]
    reqSkill, minRep, maxRep, nextQ, parentQ, crumbFor, reqSpell, maxLvl, untilDone, startWith, disabledBy = [at(q, i) for i in range(14, 25)]
    req = REQUIRES.get(str(qid))
    if req and req.get('minLevel'): reqlvl = max(reqlvl or 1, int(req['minLevel']))
    if req and req.get('after'):
        preG = sorted(set(int(x) for x in (vals(preG) if preG else [])) | set(int(x) for x in req['after']))
    trigger, extras, otext = at(q, 25), at(q, 26), ' '.join(str(t) for t in vals(at(q, 27)) if t)
    races = int(races or 0); classes = int(classes or 0)
    if races and not (races & HORDE): continue
    if qlvl and qlvl > 62: continue
    if qlvl is not None and qlvl < 0: qlvl = None   # -1 = scales with you
    ra = ''.join(c for b, c in RACES if races & b) if races and (races & HORDE) != HORDE else ''
    cl = ''.join(c for b, c in CLASSES if classes & b) if classes and (classes & ALL_CLASSES) != ALL_CLASSES else ''
    if classes and not cl and (classes & ALL_CLASSES) == 0: continue
    zone = zone if isinstance(zone, int) else 0
    # where to turn it in
    end = None
    for kind, ids in (('npc', at(ends, 1)), ('obj', at(ends, 2))):
        for i in ids or []:
            n, sp = spawns_of(kind, i)
            pts = rep_points(sp, zone, 1)
            if pts: end = (pts[0], n, i if kind == 'npc' else None, int(i) if kind == 'obj' else None); break
        if end: break
    objs = []
    def add(kind, label, sources, thing=None, item=None, more=None, made=None):
        """thing = the item or object the objective is about (its ID, for its icon); item = the item to loot, for the
        drop chance of each mob (Polestar forever-db's item sources first, else the cMaNGOS loot tables); made = an item
        you make from the one you loot (made.json): (item looted, how many, item used to make it, their names)."""
        global npts
        pts, mobs, ids, chances = [], [], [], []
        # (up to 8 mobs that drop it, for the step card's list of sources; the spots are still the first 4's, so adding
        # the rest moved nothing the route goes to. more(kind, id): which sources past the 4th may be added)
        taken = 0
        for skind, sid in sources:
            if taken >= 8: break
            if taken >= 4 and more and not more(skind, sid): continue
            si = taken; taken += 1
            if si == 4 and not (pts or mobs): break   # (nothing known about the first 4: no objective, as before)
            sname, sp = spawns_of(skind, sid)
            if not sname: continue
            if skind == 'npc' and sname not in mobs:
                mobs.append(sname); ids.append(int(sid))
                # (a rate seen in play, rates.json, is kept as it is)
                ch = item and seen_rate(item, sid)
                if item and ch is None:
                    ch = CHANCE.get((int(item), 'npc', int(sid)))
                    if ch is None: ch = DROP.get(sid, {}).get(int(item))
                    fdb = FDB_CHANCE.get(int(item), {}).get(('npc', int(sid)))
                    if ch is None: ch = fdb
                    # a 100% that ForeverDB's median of the server databases puts lower is a quest item's "always while
                    # on the quest" placeholder (Fire Tar: 100 in Polestar and cMaNGOS, 25 there); not a rate players
                    # counted (FDB_COUNTED: corpses looted without the quest count too)
                    elif ch >= 100 and fdb is not None and fdb < ch and FDB_COUNTED and (int(item), 'npc', int(sid)) not in FDB_COUNTED: ch = fdb
                chances.append(ch or 0)
            if si >= 4: continue
            for p in cluster_points(sp, zone, 2, 4 if si == 0 else 2): pts.append(p + (len(mobs) if skind == 'npc' else 0,))
        if pts or mobs:
            each = item and (RATES.get(int(item)) or {}).get('each')
            objs.append((kind, label, mobs, pts[:8], ids, thing, chances if item and any(chances) else None, made, each))
    how = {}   # objective's place in objs -> what you do to its creatures, when it isn't killing them (the add-on's v / w)
    def interact(npcs):
        """A creature objective with Questie's interact icon (17): you use, cast or do something on them, and the add-on
        said "Kill" (Discipline's "Kill 5 ?s": the Executor's Motivator, used on idle Deathguards). (kind, what you do):
        the hand-checked deed (interact.json), else a talk when a fix or Polestar's guide talks to them, else "Use <item>
        on" with the item the quest gives you (Polestar's guide line, else cMaNGOS), else "Interact with"."""
        h = INTERACT.get(int(qid))
        if h and (h.get('line') or h.get('do')): return 'kill', ({'w': h['line']} if h.get('line') else {'v': h['do']})
        # (the item first: Kodo Roundup's kodos are tamed with the Kodo Kombobulator, then talked to at the camp)
        used = PS_USE.get(int(qid)) or set()
        it = next(iter(used)) if len(used) == 1 else SRC_ITEM.get(int(qid))
        iname = it and (at(D['items'].get(str(it)) or [], 1) or ITEM_NAME.get(it))
        if iname: return 'kill', {'v': 'Use %s on' % iname}
        if any((int(qid), int(n)) in TALK_FIX or int(n) in PS_TALK.get(int(qid), ()) for n in npcs): return 'talk', None
        # (no source says: what Questie's icon says, which "Kill" never was)
        UNSURE.append('%s %s' % (qid, name))
        return 'kill', {'v': 'Interact with'}
    # (the quest log's own words for its one creature objective, by hand, when QuestieDB has only the creature's name:
    # "Ysida Freed", not "Kill Ysida Harmon")
    label = (INTERACT.get(int(qid)) or {}).get('label')
    for o in map(L, at(objectives, 1) or []):          # kill, or someone to talk to
        # (QuestieDB's creature objective with its talk icon, 5: Lady Katrana Prestor, Kharan Mighthammer. The quest log
        # counts them as creatures; the add-on said "Kill" them)
        kind, h = ('talk' if o[2] == 5 else 'kill'), None
        if o[2] == 17: kind, h = interact([o[0]])
        n, _ = spawns_of('npc', o[0]); n0 = len(objs)
        add(kind, label or (o[1] if len(o) > 1 and o[1] else n) or '?', [('npc', o[0])])
        if not h and o[1] in EVENT_WORDS.get(str(qid), ()): h = {'w': o[1]}   # (the game's words: "Western vial placed")
        if h and len(objs) > n0: how[n0] = h
    for o in map(L, at(objectives, 2) or []):          # use / interact with an object
        n, _ = spawns_of('obj', o[0]); n0 = len(objs); add('object', (o[1] if len(o) > 1 and o[1] else n) or '?', [('obj', o[0])], thing=o[0])
        if o[0] in OBJ_CALLED and len(objs) > n0: objs[n0] = ('event', OBJ_CALLED[o[0]], [], objs[n0][3], [], None, None)
    for o in map(L, at(objectives, 3) or []):          # loot an item
        # (one nothing drops that you make from one that does, made.json: Coagulated Rot from 7 Living Rot. Its objective
        # keeps the quest's item name, as the quest log says it, and is done where the other item drops)
        mk = MADE.get(int(o[0]))
        loot = int(mk['from']) if mk else int(o[0])
        it = D['items'].get(str(loot))
        if not it: continue
        made = None
        if mk:
            made = (loot, int(mk['n']), int(mk['use']), at(it, 1) or '?', at(D['items'].get(str(mk['use'])) or [], 1) or '?')
        npcs = list(at(it, 2) or [])
        # the mobs that drop it most often first; the rarely-dropping ones only if nothing better is known. "Most often"
        # counts how many of them there are, up to what the quest asks for (at least 5): one named mob that always drops
        # it isn't a better place for 12 Raptor Heads than the Sunscale raptors at 80% all over (Ishamuhale, one spawn,
        # six levels above the quest, was its first spot). For a single item it still comes first at a high enough rate.
        ch = {n: DROP.get(n, {}).get(loot) for n in npcs}
        known = [c for c in ch.values() if c]
        if known:
            best = max(known)
            need = max(5, REQ.get(int(qid), {}).get(int(o[0])) or 1)
            def many(n):
                sp = spawns_of('npc', n)[1] or {}
                return sum(len(v) for v in sp.values() if isinstance(v, (list, dict)))
            npcs = sorted([n for n in npcs if ch[n] and ch[n] >= best * 0.35], key=lambda n: -ch[n] * min(need, many(n))) + [n for n in npcs if not ch[n]]
        # (and the ones in the quest's own zone before those elsewhere: Barbecued Buzzard Wings is the Badlands
        # buzzards', though Tanaris's rocs drop the wing a little more often)
        # (not for a quest filed under a dungeon: its own mobs are inside, with no spot outside. Red Silk Bandanas)
        def home(n):
            sp = at(D['npcs'].get(str(n)) or [], 2)
            return isinstance(sp, dict) and str(zone) in sp
        more = None
        if zone in ui and zone not in DUNGEON_AREAS and any(home(n) for n in npcs):
            npcs = [n for n in npcs if home(n)] + [n for n in npcs if not home(n)]
            # (past the first 4, only the quest zone's own mobs: Pie for Billy's boars, not Durotar's)
            more = lambda k, i, home=home: k == 'npc' and home(i)
        srcs = [('npc', i) for i in npcs] + [('obj', i) for i in (at(it, 3) or [])]
        iname = at(D['items'].get(str(o[0])) or [], 1) if mk else at(it, 1)
        add('item', iname or '?', srcs, thing=loot, item=loot, more=more, made=made)
    for o in map(L, at(objectives, 5) or []):          # kill credit (several mobs count)
        ids = o[0] if isinstance(o[0], list) else []
        kind, h = ('talk' if o[3] == 5 else 'kill'), None   # (Questie's talk icon: A Taste of Flame's Cyrus Therepentous)
        if o[3] == 17: kind, h = interact(ids)
        n0 = len(objs)
        add(kind, label or (o[2] if len(o) > 2 and o[2] else '?'), [('npc', i) for i in ids])
        if not h and o[2] in EVENT_WORDS.get(str(qid), ()): h = {'w': o[2]}
        if len(objs) > n0:
            if h: how[n0] = h
            # (no words for them in the data: what their names share, "Deathguard", not "?"; or the one mob's name)
            mobs = objs[n0][2]
            if objs[n0][1] == '?':
                objs[n0] = (objs[n0][0], common_name(mobs) or (mobs[0] if len(mobs) == 1 else '?')) + objs[n0][2:]
    # (a profession quest whose only objective is a skill to raise: no spot, its words as the game says them)
    for text in SKILL_EVENTS.get(str(qid), []): objs.append(('event', text, [], [], [], None, None))
    # An item to loot before the objects can be used, which the quest log doesn't count (QuestieDB's requiredSourceItems):
    # Samuel's Remains from Samuel Fipps, then buried at Marla's Grave. Only for a quest whose objectives are all objects
    # and that needs one such item, one that drops and isn't the item its giver hands you: each object objective gets
    # it as a 10th value, and the add-on sends you for the item while it isn't in your bags. (The Rescue needs two keys
    # for its two cages, and the data doesn't say which is whose: left as it was.)
    fetchIds = [int(i) for i in vals(at(q, 28)) if i and int(i) != (at(q, 29) or 0)]
    fetchIds = [i for i in fetchIds if (at(D['items'].get(str(i)) or [], 2) or at(D['items'].get(str(i)) or [], 3))]
    if len(fetchIds) == 1 and objs and all(ob[0] == 'object' for ob in objs):
        fi = fetchIds[0]
        it = D['items'][str(fi)]
        n = len(objs)
        add('item', at(it, 1) or '?', [('npc', i) for i in (at(it, 2) or [])] + [('obj', i) for i in (at(it, 3) or [])], thing=fi, item=fi)
        if len(objs) > n:
            fetch = objs.pop()
            # (the same spot once: The Demon Seed's Flawed Power Stone is three objects in one place)
            fpts = []
            for p in fetch[3]:
                if not any(r[0] == p[0] and abs(r[1] - p[1]) < 0.5 and abs(r[2] - p[2]) < 0.5 for r in fpts): fpts.append(p)
            fetch = fetch[:3] + (fpts,) + fetch[4:]
            objs = [ob[:7] + (None, None, fetch) for ob in objs]
    # (first.json: each item's places and drop mobs as an objective of its own would have them, written to GetFirst.lua)
    if int(qid) in FIRST:
        fj, npts0, saved = FIRST[int(qid)], npts, list(objs)
        def lua_item(iid, srcs, label=None):
            '''an item's name, drop mobs, spots, mob IDs and rates, as the add-on's tables hold them'''
            objs.clear()
            add('item', label or '?', srcs, thing=iid, item=iid)
            ob = objs[0] if objs else ('item', label or '?', [], [], [], iid, None)
            return (','.join(lstr(m) for m in ob[2]), ob[3], ','.join(str(i) for i in ob[4]), ','.join('%g' % round(c, 1) for c in (ob[6] or [])))
        def iname_of(i): return at(D['items'].get(str(i)) or [], 1) or ITEM_NAME.get(i) or '?'
        def spots_lua(pts, who=None): return ','.join('{%d,%.1f,%.1f,%s}' % (p[0], p[1], p[2], lstr(who) if who else p[3]) for p in pts)
        entries, adds = [], []
        for en in fj['list']:
            its = []
            for f in en['items']:
                d = D['items'].get(str(f['id'])) or []
                npcs_, objs_, who = [i for i in vals(at(d, 2))], [i for i in vals(at(d, 3))], None
                if f.get('who'): npcs_, objs_, who = [f['who']], [], spawns_of('npc', f['who'])[0]
                elif f.get('mobs'): npcs_, objs_ = f['mobs'], []
                elif f.get('objs'): npcs_, objs_ = [], f['objs']
                m, pts, ids_, ch = lua_item(f['id'], [('npc', i) for i in npcs_] + [('obj', i) for i in objs_])
                if not pts: print('first.json: no place for %s of quest %s' % (f['id'], qid), file=sys.stderr)
                x = '%d,%s,{%s},{%s},{%s},{%s}' % (f['id'], lstr(iname_of(f['id'])), '' if who else m, spots_lua(pts, who), '' if who else ids_, '' if who else ch)
                if f.get('n') == 'left': x += ',left=true'
                elif f.get('n', 1) != 1: x += ',n=%d' % f['n']
                if f.get('per'): x += ',per=%d' % f['per']
                if who: x += ',who=%s,npc=%d' % (lstr(who), f['who'])
                its.append('{%s}' % x)
            x = ['items={%s}' % ','.join(its)]
            if en.get('for'): x.insert(0, 'label=%s' % lstr(en['for']))
            if en.get('use'): x.append('use={%s}' % ','.join(str(i) for i in en['use']))
            for key in ('make', 'card'):
                if en.get(key): x.append('%s=%s' % (key, lstr(en[key])))
            for key in ('made', 'need', 'stays'):
                if en.get(key) is not None: x.append('%s=%d' % (key, en[key]))
            for key in ('chain', 'keep'):
                if en.get(key): x.append(key + '=true')
            entries.append('{%s}' % ','.join(x))
        for a in fj.get('add', []):
            m = ids_ = ''
            pts = [tuple(a['at']) + (0,)] if a.get('at') else []
            if a.get('from'):
                d = D['items'].get(str(a['from'])) or []
                m, pts, ids_, _ = lua_item(a['from'], [('npc', i) for i in vals(at(d, 2))] + [('obj', i) for i in vals(at(d, 3))])
            # (no rates: they're the other item's, and only some of those become this one)
            adds.append('{"i",%s,{%s},{%s},{%s},%d}' % (lstr(iname_of(a['item'])), m, spots_lua(pts), ids_, a['item']))
        objs[:] = saved
        npts = npts0
        x = ['list={%s}' % ','.join(entries)]
        if adds: x.append('add={%s}' % ','.join(adds))
        for key in ('replace', 'nobr'):
            if fj.get(key): x.append(key + '=true')
        FIRST_OUT[int(qid)] = '[%d]={%s}' % (int(qid), ','.join(x))
    # Spots that aren't this quest's, though its objectives' data names them. "own": the maps the quest is given and
    # handed in on, the giver's first.
    gp = giver_point(q, zone)
    own = [m for m in ((gp[0] if gp else None), (end[0][0] if end else None)) if m]
    # (1) another version's place: quests that exclude each other (x) and share an object, each version given in its own
    # starting zone. The Great Outdoors' Basic Campfire has spots only beside the Dun Morogh and Elwynn givers, in every
    # version, so an Orc was sent from Durotar to Dun Morogh. A spot beside another version's giver, on a map this one
    # isn't given or handed in on, goes: the objective may be left with no place, as when no source has one.
    sib = []
    for x in (vals(excl) if excl else []):
        xq = D['quests'].get(str(x))
        p = xq and giver_point(xq, at(xq, 8) if isinstance(at(xq, 8), int) else 0)
        if p: sib.append(p)
    def theirs(p):
        return p[0] not in own and any(s[0] == p[0] and abs(s[1] - p[1]) <= 3 and abs(s[2] - p[2]) <= 3 for s in sib)
    for i, ob in enumerate(objs):
        pts = [p for p in ob[3] if not (sib and theirs(p))]
        # (2) a kill objective whose mobs are only in capitals, for a quest given and handed in outside every capital
        # (Exploring the Horde is given in Orgrimmar and done in the other capitals: kept)
        if ob[0] == 'kill' and own and pts and not any(m in CAPITALS for m in own) and all(p[0] in CAPITALS for p in pts): pts = []
        # (3) the spots on the giver's map first, then the hand-in's: a mage of the Alliance was sent to Undercity for
        # Investigate the Blue Recluse's items, the Horde version's spot, though Stormwind's was the second
        pts.sort(key=lambda p: own.index(p[0]) if p[0] in own else len(own))
        objs[i] = ob[:3] + (pts,) + ob[4:]
        npts += len(pts)
    # places: an event or somewhere to reach, which the objectives above can't show (release the kitten at the moonwell,
    # scout the mine). In the order they're done: what to do first (QuestieDB's extraObjectives, only for a quest with
    # no other spot to show), then the place the quest's event ends (triggerEnd). A hand-checked place replaces them.
    hand = PLACES.get(str(qid))
    if str(qid) in SKILL_EVENTS: pass   # (a skill to raise is done anywhere: no place, the trainer is where it's handed in)
    elif hand:
        # ("replace": the entry is the whole quest, the data's own objectives go: Corrupted Sabers' "Common Kitten" to
        # talk to, at Winna Hazzard's own spot, would have sent you to her before the moonwell)
        if hand.get('replace'):
            objs, how = [], {}
        for h in hand['o']:
            pts = [(int(h['map']), round(float(x), 1), round(float(y), 1), 0) for x, y in h['pts']][:8]
            objs.append(('event', h['text'], [], pts, [], h.get('item'), None)); npts += len(pts)
    else:
        if not any(o[3] for o in objs):
            for e in map(lambda e: [at(e, i) for i in range(1, 6)], vals(extras)):
                spawn, text, refs = e[0], e[2], e[4]
                pts = places(spawn, zone)
                for r in vals(refs):
                    if pts: break
                    kind, rid = at(r, 1), at(r, 2)
                    if kind in ('object', 'monster') and rid:
                        _, sp = spawns_of('obj' if kind == 'object' else 'npc', rid)
                        pts = [p + (0,) for p in cluster_points(sp, zone, 2, 4)]
                if pts and text:
                    objs.append(('event', text, [], pts[:8], [], None, None)); npts += len(pts[:8])
        if trigger:
            text, pts = at(trigger, 1), places(at(trigger, 2), zone)
            if pts and text:
                objs.append(('event', text, [], pts[:8], [], None, None)); npts += len(pts[:8])
        # nothing in the data shows where: Polestar's guides (not for a quest that asks you to bring something, where their
        # line is only where they had it: armour set pieces, crafted goods, raid drops)
        if not any(o[3] for o in objs) and not PS_BRING.match(otext) and zone not in PS_DUNGEON:
            maps = set(p[0] for o in objs for p in o[3])
            if end: maps.add(end[0][0])
            for gi in (at(starts, 1) or []):
                maps |= set(p[0] for p in (rep_points(spawns_of('npc', gi)[1] or {}, zone, 3) or []))
            for text, pts in ps_places(int(qid), name or '?', maps):
                objs.append(('event', text, [], pts, [], None, None)); npts += len(pts)
    # (an event of the quest's own with the same words, Destruction in Deadmines' "Explosives placed": the creature
    # objective keeps its name, as before, so the game's one line isn't said twice)
    ew = EVENT_WORDS.get(str(qid))
    if ew:
        evs = {o[1] for o in objs if o[0] == 'event'}
        for i, o in enumerate(objs):
            if o[0] != 'event' and o[1] in ew and o[1] in evs:
                objs[i] = (o[0], ew[o[1]]) + o[2:]
                how.pop(i, None)
    # who gives it (NPC only; item-started quests show up by themselves)
    start = None
    givers = at(starts, 1) or []
    # a quest only one faction's NPCs hand out is that faction's: its race letters say so (Alliance quests used to be
    # left out here, from when the add-on was Horde-only; Horde ones carried no letters, so Alliance characters were
    # told they could take them). The add-on drops the other faction's quests at load (RG.PruneQuests).
    gfac = None
    if givers:
        facs = {(at(D['npcs'].get(str(i)) or [], 3) or 'AH') for i in givers}
        if facs == {'A'}: gfac = ALLY_BITS
        elif facs == {'H'}: gfac = HORDE_BITS
    if gfac:
        eff = (races or HORDE) & gfac
        if not eff: continue                      # e.g. an Alliance giver for a Horde-race quest: nobody can take it
        ra = ''.join(c for b, c in RACES if eff & b)
    for i in givers:
        n, sp = spawns_of('npc', i)
        pts = rep_points(sp, zone, 1)
        if pts: start = (pts[0], n, i); break
    # givers on both sides (Theldurin the Lost: Gerrig Bonegrip in Ironforge, Zaruk in Hammerfall): each side's own
    # (sf), and the add-on makes yours the giver at load (Profile.lua)
    sides = []
    if givers:
        gf = {i: (at(D['npcs'].get(str(i)) or [], 3) or 'AH') for i in givers}
        if 'A' in gf.values() and 'H' in gf.values():
            for side in ('A', 'H'):
                for i in givers:
                    if gf[i] != side: continue
                    n, sp = spawns_of('npc', i)
                    pts = rep_points(sp, zone, 1)
                    if pts: sides.append((side, pts[0], n, i)); break
    # where a quest no NPC hands out begins: an object to click, or an item from a mob or a chest (si; sure = it
    # always drops there, so the route can send you; otherwise the add-on shows the quest once you have it)
    si = None
    if not givers:
        for oid in (at(starts, 2) or []):
            n, sp = spawns_of('obj', oid)
            pts = rep_points(sp, zone, 2)
            if pts: si = ('o', n or '?', [], [p + (0,) for p in pts], 1, [], oid, None); break
        for iid in ([] if si else (at(starts, 3) or [])):
            it = D['items'].get(str(iid))
            if not it: continue
            srcs = []
            for kind, sid in [('npc', n) for n in (at(it, 2) or [])] + [('object', o) for o in (at(it, 3) or [])]:
                ch = CHANCE.get((int(iid), kind, int(sid)))
                if ch is None and kind == 'npc': ch = DROP.get(sid, {}).get(int(iid))
                if ch is None: ch = FDB_CHANCE.get(int(iid), {}).get((kind, int(sid)))
                srcs.append((-(ch or 0), kind, sid))
            srcs.sort(key=lambda x: x[0])
            mobs, pts, ids, chances = [], [], [], []
            for ch, kind, sid in srcs[:3]:
                n, sp = spawns_of('npc' if kind == 'npc' else 'obj', sid)
                if not n: continue
                if kind == 'npc' and n not in mobs: mobs.append(n); ids.append(int(sid)); chances.append(-ch)
                for p in cluster_points(sp, zone, 2, 2): pts.append(p + (len(mobs) if kind == 'npc' else 0,))
            if pts:
                si = ('i', at(it, 1) or '?', mobs, pts[:4], 1 if srcs and -srcs[0][0] >= SURE_DROP else 0, ids, int(iid),
                      chances if any(chances) else None); break
    if not objs and not end and not start and not name: continue
    nq += 1; nobj += len(objs)
    parts = []
    if end: parts.append('e={%d,%.1f,%.1f,%s%s}' % (end[0][0], end[0][1], end[0][2], lstr(end[1] or ''), (',%d' % end[2]) if end[2] else ''))
    if end and end[3]: parts.append('eo=%d' % end[3]); OBJ_USED.add(end[3])
    if si and si[0] == 'o' and si[6]: OBJ_USED.add(int(si[6]))
    for o in objs:
        if o[0] == 'object' and o[5]: OBJ_USED.add(int(o[5]))
    # s = where to pick it up (only for quests offered as "new": not repeatables)
    chance = req and req.get('chance')
    if start and not ((sflags or 0) & 1) and not chance:
        parts.append('s={%d,%.1f,%.1f,%s,%d}' % (start[0][0], start[0][1], start[0][2], lstr(start[1] or ''), start[2]))
        if len(sides) == 2:
            parts.append('sf={%s}' % ','.join('{"%s",%d,%.1f,%.1f,%s,%d}' % (f, p[0], p[1], p[2], lstr(n or ''), i) for f, p, n, i in sides))
    # name, levels and prerequisites for every quest, even ones that start from an
    # item or object or whose giver has no map position (steps, chains and dungeon
    # lists still need to know them)
    if name:
        parts.append('n=%s' % lstr(name))
        parts.append('r=%d' % (reqlvl or 1))
        parts.append('l=%d' % (qlvl or reqlvl or 1))
        if preG: parts.append('pg={%s}' % ','.join(str(x) for x in preG))
        if preS: parts.append('ps={%s}' % ','.join(str(x) for x in preS))
        if excl: parts.append('x={%s}' % ','.join(str(x) for x in excl))
        # the rest of what decides whether the giver offers it (QuestieDB's quest fields 18-36)
        def pair(v):
            v = [at(v, 1), at(v, 2)] if v is not None else None
            return v if v and v[0] is not None and v[1] is not None else None
        if pair(reqSkill): parts.append('sk={%d,%d}' % tuple(pair(reqSkill)))
        if pair(minRep): parts.append('rp={%d,%d}' % tuple(pair(minRep)))
        if req and req.get('rep'): parts.append('rn={%s,%d}' % (lstr(req['rep'][0]), STANDING[req['rep'][1]]))
        if req and req.get('unknown'): parts.append('uk=%s' % lstr(req['unknown']))
        if pair(maxRep): parts.append('rx={%d,%d}' % tuple(pair(maxRep)))
        if isinstance(nextQ, int) and nextQ > 0: parts.append('nx=%d' % nextQ)
        if isinstance(parentQ, int) and parentQ > 0: parts.append('pa=%d' % parentQ)
        if isinstance(crumbFor, int) and crumbFor > 0: parts.append('bc=%d' % crumbFor)
        if isinstance(reqSpell, int) and reqSpell != 0: parts.append('sp=%d' % reqSpell)
        if isinstance(maxLvl, int) and maxLvl > 0: parts.append('mx=%d' % maxLvl)
        if isinstance(untilDone, int) and untilDone > 0: parts.append('uc=%d' % untilDone)
        if isinstance(startWith, int) and startWith > 0: parts.append('sw=%d' % startWith)
        dis = [disabledBy] if isinstance(disabledBy, int) else [x for x in (disabledBy.values() if isinstance(disabledBy, dict) else disabledBy or []) if isinstance(x, int)]
        if dis: parts.append('dq={%s}' % ','.join(str(x) for x in dis))
    if si and not ((sflags or 0) & 1):
        parts.append('si={%s,%s,{%s},{%s},%d,{%s},%d%s}' % (lstr(si[0]), lstr(si[1]), ','.join(lstr(m) for m in si[2]),
                     ','.join('{%d,%.1f,%.1f,%d}' % p for p in si[3]), si[4], ','.join(str(i) for i in si[5]), si[6],
                     (',{%s}' % ','.join('%g' % round(c, 1) for c in si[7])) if si[7] else ''))
    # (requires.json "chance": its giver only turns up now and then, after killing something: a source that doesn't
    # always appear, like an item that may drop; the guide shows the quest once it's in your log)
    if chance and start:
        parts.append('si={"n",%s,{%s},{{%d,%.1f,%.1f,0}},0,{},%d}' % (lstr(start[1] or ''), ','.join(lstr(m) for m in chance['after_killing']),
                     start[0][0], start[0][1], start[0][2], start[2]))
    if (sflags or 0) & 1: parts.append('rep=true')
    if int(qid) in PVP or zone in PVP_ZONES: parts.append('pvp=true')
    # a quest you can only take once you have its items: items to bring and no words for its objectives (Salve via
    # Hunting, cloth donations, library books: talking to the giver opens the hand-in, Continue greyed out without them)
    bring = [L(o)[0] for o in (at(objectives, 3) or [])]
    if bring and not (at(objectives, 1) or at(objectives, 2) or at(objectives, 5)) and not otext.strip():
        parts.append('bi={%s}' % ','.join('{%d,%d}' % (int(i), REQ.get(int(qid), {}).get(int(i), 1)) for i in bring))
    # what it asks you to bring that nothing drops out in the world: bought from a vendor (v: where, and for which
    # faction), or crafted and sold on the auction house (a); not quest items, nor ones bound when picked up (they come
    # from the quest itself), and not for repeatable or donation quests (only reputation)
    br = []
    # (nor where the quest has you gather or fish them yourself: "Gather 10 Nightmare Moss in the Duskwood Nightmare
    # Incursions", "Fish up 10 Winter Squid"; nor quests no longer in the game)
    gather = re.match(r'\s*(Gather|Fish|Collect|Mine|Loot|Kill|Recover|Search|Hunt|Slay)\b', otext)
    # (but an item the same text has you buy or bring besides still counts: "Gather 40 Blackrock Bracers and acquire a
    # Flask of Supreme Power", "... along with a Hallowed Brazier", "Search for an imp ..., purchase a Fel Elemental Rod")
    def bought(it):
        nm = str(at(it, 1) or '')
        return bool(nm) and re.search(r'\b(acquire|purchase|buy|along with)\s+(an?\s+|the\s+)?(\d+\s+)?' + re.escape(nm), otext, re.I)
    if not ((sflags or 0) & 1) and 'no longer available' not in otext and not re.match(r'(A Donation of|Additional Runecloth)', name or ''):
        for i in bring:
            it = D['items'].get(str(i))
            if not it or at(it, 2) or at(it, 3): continue
            if gather and not bought(it): continue
            n = REQ.get(int(qid), {}).get(int(i))
            if n is None:   # (a quest cMaNGOS doesn't have, WoW Forever's own: "Bring 2 Dense Sharpening Stones")
                m = re.search(r'(\d+)\s+' + re.escape(str(at(it, 1) or '')[:12]), otext)
                n = int(m.group(1)) if m else 1
            # one vendor per faction, the one on the quest's own map when there is one
            target = end[0][0] if end else ui.get(zone)
            byfac = {}
            for v in vals(at(it, 5)):
                if int(v) in FAIRE: continue   # (the Darkmoon Faire's: the auction house instead)
                vn, sp = spawns_of('npc', v)
                pts = rep_points(sp, zone, 1)
                fac = at(D['npcs'].get(str(v)) or [], 3) or 'AH'
                if pts and vn and (fac not in byfac or (byfac[fac][0][0] != target and pts[0][0] == target)):
                    byfac[fac] = (pts[0], vn, fac)
            vend = sorted(byfac.values(), key=lambda x: (x[0][0] != target, x[2]))
            if vend:
                for (m, x, y), vn, fac in vend[:2]:
                    br.append('{%d,%d,"v",%d,%.1f,%.1f,%s,"%s"}' % (int(i), n, m, x, y, lstr(vn), fac))
            elif at(it, 4) != 12 and BOND.get(int(i), 0) in (0, 2, 3):   # (only what can be traded is on the auction house)
                br.append('{%d,%d,"a"}' % (int(i), n))
    if br: parts.append('br={%s}' % ','.join(br))
    if ra: parts.append('ra="%s"' % ra)
    if cl: parts.append('cl="%s"' % cl)
    if cl and len(cl) <= 4: parts.append('cq=true')   # a real class quest (not a "most classes" variant)
    if zone == -284 and start and start[2] and int(start[2]) in LIBRARY: parts.append('lib=true')   # a library book's, or Friend of the Library
    elif zone in HOLIDAYS: parts.append('ho=%s' % lstr(HOLIDAYS[zone]))   # only while that world event is on
    if objs:
        os_ = []
        for oi, ob in enumerate(objs):
            kind, label, mobs, pts, ids, thing, chances = ob[:7]
            made = ob[7] if len(ob) > 7 else None
            each = ob[8] if len(ob) > 8 else None
            fetch = ob[9] if len(ob) > 9 else None
            extra = ''
            if ids or thing or chances or made or each or fetch:
                extra = ',{%s},%s' % (','.join(str(i) for i in ids), str(int(thing)) if thing else 'nil')
                if chances or made or each or fetch: extra += (',{%s}' % ','.join('%g' % round(c, 1) for c in chances)) if chances else ',nil'
                if made: extra += ',{%d,%d,%d,%s,%s}' % (made[0], made[1], made[2], lstr(made[3]), lstr(made[4]))
                elif each or fetch: extra += ',nil'
                if each: extra += ',%g' % float(each)
                elif fetch: extra += ',nil'
                if fetch:
                    f_mobs, f_pts, f_ids, f_thing, f_ch = fetch[2], fetch[3], fetch[4], fetch[5], fetch[6]
                    extra += ',{%d,%s,{%s},{%s},{%s},{%s}}' % (int(f_thing), lstr(fetch[1]), ','.join(lstr(m) for m in f_mobs),
                             ','.join('{%d,%.1f,%.1f,%d}' % p for p in f_pts), ','.join(str(i) for i in f_ids),
                             ','.join('%g' % round(c, 1) for c in (f_ch or [])))
            # (what you do to the creatures, when it isn't killing them: v goes before them, w is the whole line)
            h = how.get(oi)
            if h: extra += ''.join(',%s=%s' % (key, lstr(h[key])) for key in ('v', 'w') if h.get(key))
            os_.append('{%s,%s,{%s},{%s}%s}' % (lstr(kind[0]), lstr(label), ','.join(lstr(m) for m in mobs),
                       ','.join('{%d,%.1f,%.1f,%d}' % p for p in pts), extra))
        parts.append('o={' + ','.join(os_) + '}')
    out.append('[%s]={%s}' % (qid, ','.join(parts)))
head = ['-- Waypath+ quest objectives: where to finish each quest and where its objectives are.',
        "-- Generated from QuestieDB's WoW Forever data (coordinates already converted to Forever's maps), with the hand-checked",
        "-- fixes of Polestar's forever-db (corrections layer, CC BY 4.0, by the Polestar authors) on top, and the places where",
        "-- Polestar's guides (GPL-3.0, by the Polestar authors) do objectives the data has no spot for:",
        '-- https://github.com/Questie/QuestieDB  ·  rebuild with tools/objectives.',
        '-- [questID] = { e = {uiMapID, x, y, finisher}, s = {uiMapID, x, y, giver}, n = name, r = required level, l = quest level,',
        '--   pg = {all of these first}, ps = {any of these first}, x = {done one of these: this one is gone},',
        '--   sk = {skill, rank}, rp = {faction, min rep}, rx = {faction, max rep}, nx = next in chain (taken or done: this one is gone),',
        '--   pa = parent quest (only while it is in your log), bc = breadcrumb for (that one taken or done: gone), sp = spell known (negative: not known),',
        '--   mx = max level, uc = gone once this is done, sw = only once this is taken or done, dq = {not while these are in your log},',
        '--   bi = {{item, how many}, ...}: taken only with these items in your bags (talking to the giver hands them in),',
        '--   br = {{item, how many, "a"}, {item, how many, "v", uiMapID, x, y, vendor, factions}, ...}: what it asks you to bring that',
        '--     nothing drops: bought on the auction house (a) or from a vendor (v; factions A/H/AH),',
        '--   ra = only these races (Horde: O Orc, U Undead, T Tauren, R Troll, S Skyborne; Alliance: H Human, D Dwarf, N Night Elf, G Gnome, A Skyborne), cl = only these classes',
        '--   (W Warrior, P Paladin, H Hunter, R Rogue, I Priest, S Shaman, M Mage, L Warlock, D Druid), cq = a class quest,',
        '--   ho = a quest of a world event (only while the event is on: Lunar Festival, Darkmoon Faire...),',
        '--   lib = a library book\'s quest (Library.lua has them, not the guides),',
        '--   (e and s: a 5th value is the NPC\'s ID), eo = the object you hand it in at (its ID),',
        '--   o = { {kind k/o/i, label, {mob names}, {{uiMapID, x, y, mob#}, ...}, {mob NPC IDs}, item or object ID, {drop % per mob}}, ... },',
        '--     (kind t: someone to talk to, as k: the quest log counts them as a creature)',
        '--     (kind k, v = what you do to them when it isn\'t killing them, "Use Executor\'s Motivator on": "Use Executor\'s',
        '--     Motivator on 5 Deathguards"; w = the whole line instead. tools/objectives/interact.json)',
        '--     (kind e: an event or a place to reach, its label says what to do there; done in the order listed.',
        '--     With no spots: something done anywhere, "Raise your first aid skill to 20")',
        '--     (kind i, an 8th value: the item is made from another, {item looted, how many, item used to make it, their names}:',
        '--     the item ID and drop rates are the looted one\'s. tools/objectives/made.json)',
        '--     (kind i, a 9th value: how many one drop gives on average, when it is more than one: tools/objectives/rates.json)',
        '--     (kind o, a 10th value: an item to loot first, which the quest log doesn\'t count, {item ID, its name, {mob names},',
        '--     {{uiMapID, x, y, mob#}, ...}, {mob NPC IDs}, {drop % per mob}}: Samuel\'s Remains, before Marla\'s Grave)',
        '--   si = {o/i, object or item that starts it, {mob names}, {{uiMapID, x, y, mob#}, ...}, 1 = always drops there / 0 = only sometimes,',
        '--         {mob NPC IDs}, item or object ID, {drop % per mob}} }',
        'local _, RG = ...', 'RG.QDATA = {']
# where the auction houses are: an auctioneer per map and faction (for the guide's shopping stop before a zone)
ahs = {}
for nid, npc in sorted(D['npcs'].items(), key=lambda kv: int(kv[0])):
    n = at(npc, 1)
    if not (isinstance(n, str) and n.startswith('Auctioneer ')): continue
    _, sp = spawns_of('npc', nid)
    pts = rep_points(sp, 0, 1)
    fac = at(npc, 3) or 'AH'
    if pts and (pts[0][0], fac) not in ahs: ahs[(pts[0][0], fac)] = (pts[0], n, fac)
tail = ["-- the auction houses: { uiMapID, x, y, auctioneer, factions (A, H or AH) }", 'RG.AUCTIONEERS = {']
tail += ['  {%d,%.1f,%.1f,%s,"%s"},' % (p[0], p[1], p[2], lstr(n), fac) for (p, n, fac) in sorted(ahs.values())]
tail.append('}')
open(RET + 'Objectives.lua', 'w', encoding='utf-8').write('\n'.join(head) + '\n' + ',\n'.join(out) + '\n}\n' + '\n'.join(tail) + '\n')
open(RET + 'GetFirst.lua', 'w', encoding='utf-8', newline='\n').write('\n'.join([
    '-- Waypath+ items to get before an objective can be done, which the quest log never lists, and objectives QuestieDB leaves',
    '-- out (generated by tools/objectives/gen.py from tools/objectives/first.json, checked by hand: do not edit).',
    '-- Places and drop mobs from the same sources as Objectives.lua. Put on the quests by RG.LinkGetFirst (Profile.lua).',
    '-- [quest ID] = { list = { { label = the objective they are for (nil: every one), items = { { item ID, name, {mob names},',
    '--   {{uiMapID, x, y, mob# or who hands it out}, ...}, {mob NPC IDs}, {drop % per mob}, n = how many (1), left = as many as the',
    '--   objective still wants, per = times this for each, who, npc = hands it out or sells it }, ... }, and as first.json says:',
    '--   use, need, make, made, chain, keep, stays, card }, ... }, add = objectives, as in Objectives.lua, replace, nobr }',
    'local _, RG = ...', 'RG.GET_FIRST = {']) + '\n' + ''.join(FIRST_OUT[k] + ',\n' for k in sorted(FIRST_OUT)) + '}\n')
if set(FIRST) - set(FIRST_OUT): print('first.json: quests not in the data: %s' % sorted(set(FIRST) - set(FIRST_OUT)), file=sys.stderr)
print(f'{nq} quests, {nobj} objectives, {npts} points', file=sys.stderr)
if UNSURE: print('creatures to interact with that only say "Interact with" (nothing says what you do; interact.json): ' + ', '.join(sorted(set(UNSURE), key=lambda x: int(x.split()[0]))), file=sys.stderr)

# ObjectModels.lua: what the objects quests use look like, for the current step's picture (StepView.lua). Only written
# when both the display table (--sql) and the client's model files (--wago) were read: otherwise the last one stays.
if GO_DISPLAY and GO_FILE:
    rows, nmodel = [], 0
    for oid in sorted(OBJ_USED):
        fid = GO_FILE.get(GO_DISPLAY.get(oid, 0), 0)
        typ = GO_TYPE.get(oid)   # (neither known: still listed, for the add-on's generic icon)
        nmodel += 1 if fid else 0
        rows.append('[%d]={%d,%d}' % (oid, fid, typ if typ is not None else -1))
    open(RET + 'ObjectModels.lua', 'w', encoding='utf-8').write('\n'.join([
        '-- Waypath+ what the objects quests use look like (generated by tools/objectives/gen.py: do not edit).',
        '-- From the cMaNGOS world database (each object\'s display; GPL-3.0) and the WoW Forever client\'s own',
        '-- GameObjectDisplayInfo table (wago.tools); its type from Polestar\'s forever-db (GPL-3.0), which knows Forever\'s new objects.',
        '-- [object ID] = { model file ID (0: not known: WoW Forever\'s new objects), object type (-1: not known) }',
        'local _, RG = ...',
        'RG.OBJ_LOOK = {']) + '\n' + ',\n'.join(rows) + '\n}\n')
    print(f'object looks: {len(rows)} objects, {nmodel} with a model, of {len(OBJ_USED)} used', file=sys.stderr)
