"""What the simulated world (run.lua --play) needs to tell how long a quest takes and what it's worth, which the
add-on's own quest data doesn't carry: each quest's XP and how many of each thing its objectives ask for, and each
mob's level, rank and number of spawns.

From Polestar's forever-db (GPL-3.0, by the Polestar authors: https://github.com/fitzforge/polestar), the same
checkout tools/watch/regenerate.sh uses for its fixes. What it doesn't have comes from the cMaNGOS classic world
database when one is given (quests that are in the original game: their XP is the same in WoW Forever).

Usage: python3 facts.py <forever-db folder> <out.lua> [--sql classic.sql]
(tools/harness/facts.sh does the download and writes tools/harness/.cache/facts.lua.)
"""
import json, os, re, sys

SQL = None
if '--sql' in sys.argv:
    i = sys.argv.index('--sql'); SQL = sys.argv[i + 1]; del sys.argv[i:i + 2]
FDB, OUT = sys.argv[1].rstrip('/'), sys.argv[2]

def rows(name):
    with open('%s/data/%s.jsonl' % (FDB, name), encoding='utf-8') as f:
        for line in f:
            if line.strip(): yield json.loads(line)

quests = {}      # id -> {'xp': n, 'l': level, 'o': [(kind letter, target, count), ...]}
for r in rows('quest'):
    quests[r['id']] = {'xp': r.get('xp'), 'l': r.get('level'), 'o': []}
KIND = {'kill': 'k', 'item': 'i', 'object': 'o', 'event': 'e', 'talk': 't'}
for r in sorted(rows('quest_objective'), key=lambda r: (r['quest'], r['n'])):
    q = quests.setdefault(r['quest'], {'xp': None, 'l': None, 'o': []})
    q['o'].append((KIND.get(r['kind'], 'e'), r.get('target') or 0, r.get('count') or 0))
npcs = {}        # id -> [level min, level max, rank, spawns]
for r in rows('npc'):
    if r.get('level_min') or r.get('rank'):
        npcs[r['id']] = [r.get('level_min') or r.get('level_max') or 0, r.get('level_max') or r.get('level_min') or 0, r.get('rank') or 0, 0]
objects = {}     # id -> spawns
for r in rows('spawn'):
    if r['kind'] == 'npc':
        if r['id'] in npcs: npcs[r['id']][3] += 1
    elif r['kind'] == 'object':
        objects[r['id']] = objects.get(r['id'], 0) + 1

# cMaNGOS (the original game's quests): XP and counts forever-db has no value for
filled_xp = filled_n = filled_lvl = 0
if SQL and os.path.exists(SQL):
    sqltxt = open(SQL, encoding='utf-8', errors='replace').read()
    def cols(t):
        m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % t, sqltxt, re.S)
        return re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
    def table(t):
        """every row of a table's INSERTs, honouring quoted strings (as tools/objectives/gen.py reads them)"""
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
    qc = cols('quest_template')
    qe, ql, qm = qc.index('entry'), qc.index('QuestLevel'), qc.index('RewMoneyMaxLevel')
    kills = [(qc.index('ReqCreatureOrGOId%d' % n), qc.index('ReqCreatureOrGOCount%d' % n)) for n in range(1, 5)]
    items = [(qc.index('ReqItemId%d' % n), qc.index('ReqItemCount%d' % n)) for n in range(1, 5)]
    for r in table('quest_template'):
        try: qid = int(r[qe])
        except ValueError: continue
        q = quests.setdefault(qid, {'xp': None, 'l': None, 'o': []})
        # (the original game's rule: a quest's XP is its money at the level cap / 0.6, up to quest level 60)
        money = int(r[qm] or 0)
        if not q['xp'] and money > 0 and 0 < int(r[ql]) <= 60:
            q['xp'] = int(-(-money // 0.6)); filled_xp += 1
        if not q['l'] and int(r[ql]) > 0: q['l'] = int(r[ql]); filled_lvl += 1
        have = {(k, t): n for k, t, n in q['o']}
        def fill(kind, target, count):
            global filled_n
            if count <= 0 or target == 0: return
            if (kind, target) in have:
                if not have[(kind, target)]:
                    q['o'] = [(k, t, count if (k, t) == (kind, target) else n) for k, t, n in q['o']]; filled_n += 1
            elif kind == 'k' and ('t', target) in have: return   # (someone to talk to, counted as a creature)
            else: q['o'].append((kind, target, count)); filled_n += 1
        for a, b in kills:
            t, n = int(r[a] or 0), int(r[b] or 0)
            fill('k' if t > 0 else 'o', abs(t), n)
        for a, b in items: fill('i', int(r[a] or 0), int(r[b] or 0))
    cc = cols('creature_template')
    ce, c1, c2, cr = cc.index('Entry'), cc.index('MinLevel'), cc.index('MaxLevel'), cc.index('Rank')
    added = 0
    for r in table('creature_template'):
        try: nid = int(r[ce])
        except ValueError: continue
        if nid not in npcs and int(r[c1] or 0) > 0:
            npcs[nid] = [int(r[c1]), int(r[c2] or r[c1]), int(r[cr] or 0), 0]; added += 1
    del sqltxt
    print('from the classic database: XP for %d quests, level for %d, %d objective counts, %d mobs' % (filled_xp, filled_lvl, filled_n, added), file=sys.stderr)

# A quest with no XP in either: the median of the quests of its level that have one (so a route isn't judged on a zero)
by_level = {}
for q in quests.values():
    if q['xp'] and q['l']: by_level.setdefault(q['l'], []).append(q['xp'])
median = {l: sorted(v)[len(v) // 2] for l, v in by_level.items()}

with open(OUT, 'w', encoding='utf-8') as f:
    f.write("-- GENERATED by tools/harness/facts.py from Polestar's forever-db (GPL-3.0) and the cMaNGOS classic database:\n")
    f.write('-- what the simulated world needs to tell how long a quest takes and what it gives.\n')
    f.write('-- quests[id] = { xp (at the quest\'s level), { {kind k/i/o/e/t, npc/item/object ID, how many}, ... } }\n')
    f.write('-- npcs[id] = { lowest level, highest level, rank (0 normal, 1 elite, 2 rare elite, 3 boss, 4 rare), spawns }\n')
    f.write('-- objects[id] = spawns; xpByLevel[quest level] = the median XP of that level\'s quests\n')
    f.write('return { quests = {\n')
    n = nxp = 0
    for qid in sorted(quests):
        q = quests[qid]
        if not q['xp'] and not q['o']: continue
        n += 1; nxp += 1 if q['xp'] else 0
        f.write('[%d]={%d,{%s}},\n' % (qid, q['xp'] or 0, ','.join('{"%s",%d,%d}' % o for o in q['o'])))
    f.write('}, npcs = {\n')
    for nid in sorted(npcs):
        f.write('[%d]={%d,%d,%d,%d},\n' % tuple([nid] + npcs[nid]))
    f.write('}, objects = {\n')
    for oid in sorted(objects): f.write('[%d]=%d,\n' % (oid, objects[oid]))
    f.write('}, xpByLevel = {\n')
    for l in sorted(median): f.write('[%d]=%d,\n' % (l, median[l]))
    f.write('} }\n')
print('%d quests (%d with XP), %d mobs, %d objects' % (n, nxp, len(npcs), len(objects)), file=sys.stderr)
