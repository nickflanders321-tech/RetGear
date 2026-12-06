"""The mobs inside each dungeon, for the simulated world's dungeon runs (world.lua Wd.runDungeon, the Ordered Guide's
dungeons: DungeonWeave.lua): each hostile mob's level, rank, XP multiplier and number of spawns, by the route's name for
the dungeon. The data keeps no spawns inside instances (Polestar's forever-db has none), so they come from the cMaNGOS
classic world database: the original game's dungeons (Forever's own aren't in it). Dungeons that share one map
(Scarlet Monastery's wings, Dire Maul's, Stratholme's two sides, Lower and Upper Blackrock Spire) are split by the
nearest of each wing's bosses.

Usage: python3 dungeons.py <classic.sql> <out.lua>   (tools/harness/facts.sh runs it when classic.sql is there)
"""
import collections, re, sys

SQL, OUT = sys.argv[1], sys.argv[2]
s = open(SQL, encoding='utf-8', errors='replace').read()
BS = chr(92)

def cols(t):
    m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % t, s, re.S)
    return re.findall(r"^\s*`(\w+)`", m.group(1), re.M)

def table(t):
    """every row of a table's INSERTs, honouring quoted strings (as facts.py reads them)"""
    for m in re.finditer(r"INSERT INTO `%s` VALUES " % t, s):
        i, n = m.end(), len(s)
        while i < n and s[i] == '(':
            i += 1; row, cur, inq = [], [], False
            while True:
                c = s[i]
                if inq:
                    if c == BS: cur.append(s[i + 1]); i += 2; continue
                    if c == "'":
                        if s[i + 1] == "'": cur.append("'"); i += 2; continue
                        inq = False; i += 1; continue
                    cur.append(c); i += 1; continue
                if c == "'": inq = True; i += 1; continue
                if c == ',': row.append(''.join(cur)); cur = []; i += 1; continue
                if c == ')': row.append(''.join(cur)); i += 1; break
                cur.append(c); i += 1
            yield row
            if s[i] == ',': i += 1
            else: break

# the route's dungeons: their map, and for the ones that share a map, the bosses that mark each part
DUN = {
    'Ragefire Chasm': (389, None), 'Wailing Caverns': (43, None), 'The Deadmines': (36, None), 'Shadowfang Keep': (33, None),
    'Blackfathom Deeps': (48, None), 'The Stockade': (34, None), 'Gnomeregan': (90, None), 'Razorfen Kraul': (47, None),
    'Razorfen Downs': (129, None), 'Uldaman': (70, None), "Zul'Farrak": (209, None), 'Maraudon': (349, None),
    "The Temple of Atal'Hakkar": (109, None), 'Blackrock Depths': (230, None), 'Scholomance': (289, None),
    'Scarlet Monastery Graveyard': (189, ['Interrogator Vishas', 'Bloodmage Thalnos']),
    'Scarlet Monastery Library': (189, ['Houndmaster Loksey', 'Arcanist Doan']),
    'Scarlet Monastery Armory': (189, ['Herod']),
    'Scarlet Monastery Cathedral': (189, ['Scarlet Commander Mograine', 'High Inquisitor Whitemane', 'High Inquisitor Fairbanks']),
    'Dire Maul East': (429, ['Alzzin the Wildshaper', 'Hydrospawn', 'Lethtendris', 'Zevrim Thornhoof']),
    'Dire Maul West': (429, ['Tendris Warpwood', "Immol'thar", 'Prince Tortheldrin', 'Magister Kalendris', 'Illyanna Ravenoak']),
    'Dire Maul North': (429, ['King Gordok', "Guard Mol'dar", 'Stomper Kreeg', 'Guard Fengus', "Guard Slip'kik", 'Captain Kromcrush']),
    'Stratholme Living': (329, ['Balnazzar', 'Timmy the Cruel', 'Cannon Master Willey', 'Archivist Galford', 'Hearthsinger Forresten', 'The Unforgiven']),
    'Stratholme Undead': (329, ['Baron Rivendare', 'Ramstein the Gorger', "Nerub'enkan", 'Maleki the Pallid', 'Baroness Anastari', 'Magistrate Barthilas']),
    'Lower Blackrock Spire': (229, ['Highlord Omokk', "Shadow Hunter Vosh'gajin", 'War Master Voone', 'Mother Smolderweb', 'Quartermaster Zigris', 'Halycon', 'Gizrul the Slavener', 'Overlord Wyrmthalak']),
    'Upper Blackrock Spire': (229, ['Pyroguard Emberseer', 'Solakar Flamewreath', 'Warchief Rend Blackhand', 'Gyth', 'The Beast', 'General Drakkisath', 'Goraluk Anvilcrack', 'Jed Runewatcher']),
}
MAPS = {m for m, _ in DUN.values()}

cc = cols('creature_template')
ix = {k: cc.index(k) for k in ('Entry', 'Name', 'MinLevel', 'MaxLevel', 'Rank', 'Faction', 'UnitFlags', 'NpcFlags', 'ExperienceMultiplier')}
T = {}
for r in table('creature_template'):
    try:
        T[int(r[ix['Entry']])] = (r[ix['Name']], int(r[ix['MinLevel']]), int(r[ix['MaxLevel']]), int(r[ix['Rank']]),
                                  int(r[ix['Faction']]), int(r[ix['UnitFlags']]), int(r[ix['NpcFlags']]), float(r[ix['ExperienceMultiplier']]))
    except (ValueError, IndexError): pass
alt = collections.defaultdict(list)   # a spawn that can be one of several mobs
for r in table('creature_spawn_entry'): alt[int(r[0])].append(int(r[1]))
c = cols('creature'); G, I, M, X, Y, Z = (c.index(k) for k in ('guid', 'id', 'map', 'position_x', 'position_y', 'position_z'))
spawns = collections.defaultdict(list)   # map -> [(entry, x, y, z, weight)]
for r in table('creature'):
    m = int(r[M])
    if m not in MAPS: continue
    e = int(r[I])
    es = [(e, 1.0)] if e else [(a, 1.0 / len(alt[int(r[G])])) for a in alt.get(int(r[G]), [])]
    for e, w in es: spawns[m].append((e, float(r[X]), float(r[Y]), float(r[Z]), w))
del s

def hostile(e):
    t = T.get(e)
    if not t: return None
    name, l1, l2, rank, fac, uf, nf, xpm = t
    if l2 <= 1 or fac == 35 or nf != 0 or uf & 2: return None   # critters, friendly NPCs, the unattackable
    return t

def part(name):
    mp, bosses = DUN[name]
    sp = spawns[mp]
    if not bosses: return sp
    marks = [(w, x, y, z) for w, (m2, b2) in DUN.items() if m2 == mp for e, x, y, z, _ in sp if T.get(e, ('',))[0] in b2]
    return [p for p in sp if min(marks, key=lambda k: (k[1] - p[1]) ** 2 + (k[2] - p[2]) ** 2 + (k[3] - p[3]) ** 2)[0] == name]

with open(OUT, 'w', encoding='utf-8', newline='\n') as f:
    f.write('-- GENERATED by tools/harness/dungeons.py from the cMaNGOS classic world database: the mobs inside each dungeon,\n')
    f.write('-- for the simulated world\'s dungeon runs (world.lua Wd.runDungeon).\n')
    f.write('-- [dungeon] = { { level (the middle of its range), rank (0 normal, 1 elite, 2 rare elite, 3 boss), XP multiplier, spawns }, ... }\n')
    f.write('return {\n')
    for name in sorted(DUN):
        cnt = collections.Counter()
        for e, *_r, w in part(name):
            if hostile(e): cnt[e] += w
        rows = []
        for e, n in sorted(cnt.items()):
            t = T[e]
            rows.append('{%g,%d,%g,%g}' % ((t[1] + t[2]) / 2, t[3], t[7], round(n, 2)))
        f.write('  [%s] = { %s },\n' % ('"' + name.replace('"', '\\"') + '"', ', '.join(rows)))
    f.write('}\n')
print('dungeons: %d' % len(DUN), file=sys.stderr)
