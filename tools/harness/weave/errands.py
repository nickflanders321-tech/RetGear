"""The Ordered Guide's dungeons: each dungeon quest's own cost and gain, from the bot's "Errand:" rows in the logs of
tools/harness/weave/measure.sh (run.lua --play --card --dungeons --verbose).

  python3 tools/harness/weave/errands.py OUTDIR basecfg cfg [--leave FILE.A FILE.H]

A trip = the errands of one dungeon done in a row in one zone; the time getting there is shared by the quests of the
trip. A quest's steps count for the dungeon's own quest its chain leads to (they're left out together). Its cost = its
share of its trips + what its own steps took; its gain = the XP of its steps (its hand-in, and for a quest that leads
to one, its kills). saved = the hours that XP takes on the route at that level (the run without dungeons) minus the
cost: means over the characters of a side that did it. Each dungeon's first line is the run alone: its time (the way
to the door, the group, the run) against its mobs' XP; a dungeon is worth it when its quests make up for that.

--leave writes the quests that cost more than they give, a side a file, for run.lua --weave-leave. Read them before
trying them: a quest handed in inside the dungeon shows no XP here (the bot hands nothing in inside), and a quest
that only one class gets is judged on that class's characters."""
import sys, re, os, glob
XPMAX = [400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400, 16000,
  17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400, 50800, 54500,
  58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800, 117500, 123200, 129100,
  135100, 141200, 147500, 153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800]
args = sys.argv[1:]
leave_out = None
if '--leave' in args:
    i = args.index('--leave'); leave_out = (args[i + 1], args[i + 2]); del args[i:i + 3]
out, basecfg, cfg = args[0], args[1], args[2]
ALLY = ['Human', 'Dwarf', 'NightElf', 'Gnome']

def levels(path):
    mins = {}
    for line in open(path, errors='replace'):
        m = re.match(r'\s+(\d+) -> +(\d+)\s+([\d.]+) min', line)
        if m: mins[int(m.group(1))] = float(m.group(3))
    return mins
def pace(mins, lv):
    """the route's XP an hour around a level (the level and the ones beside it)"""
    near = [(XPMAX[x - 1], mins[x]) for x in (lv - 1, lv, lv + 1) if x in mins and 1 <= x <= 59]
    if not near: return None
    return sum(a for a, _ in near) / (sum(b for _, b in near) / 60)

chain = {}    # the dungeon's quest -> the names of the quests that lead to it (seen in the errands)
quests = {}   # (side, visit, id) -> { name, rows: [ (char, cost h, xp, worth h) ] }
runs = {}     # (side, visit) -> [ (char, run secs, run xp, worth h, level) ]
nchars = {'A': 0, 'H': 0}
for f in sorted(glob.glob('%s/%s.*.log' % (out, cfg))):
    ch = os.path.basename(f)[:-4].split('.', 1)[1]
    b = '%s/%s.%s.log' % (out, basecfg, ch)
    if not os.path.exists(b): continue
    mins = levels(b)
    side = 'A' if ch.split('-')[0] in ALLY else 'H'
    rows = []
    for line in open(f, errors='replace'):
        m = re.match(r'\s+Errand: (.*?) \| (\w+) \| (\d+) \| (.*?) \| (.*?) \| (\d+) s, (\d+) getting there \| (-?\d+) XP \| level (\d+) \| for (\d+) (.*)', line)
        if m:
            # (a quest's steps count for the dungeon's own quest its chain leads to: they're left out together)
            rows.append(dict(visit=m.group(1), act=m.group(2), own=int(m.group(3)), ownname=m.group(4), zone=m.group(5), secs=int(m.group(6)),
                             moved=int(m.group(7)), xp=int(m.group(8)), level=int(m.group(9)), id=int(m.group(10)) or int(m.group(3)), name=m.group(11).strip()))
    if not rows: continue
    nchars[side] += 1
    # trips
    per = {}   # (visit, id) -> [cost secs, xp, worth h, name]
    i = 0
    while i < len(rows):
        r = rows[i]
        if r['act'] == 'run':
            p = pace(mins, r['level'])
            runs.setdefault((side, r['visit']), []).append((ch, r['secs'], r['xp'], r['xp'] / p if p else 0, r['level']))
            i += 1; continue
        j = i
        while j < len(rows) and rows[j]['act'] != 'run' and rows[j]['visit'] == r['visit'] and rows[j]['zone'] == r['zone']: j += 1
        trip = rows[i:j]
        ids = sorted(set(x['id'] for x in trip))
        share = sum(x['moved'] for x in trip) / len(ids)
        for q in ids:
            e = per.setdefault((r['visit'], q), [0.0, 0, 0.0, ''])
            e[0] += share
        for x in trip:
            e = per[(r['visit'], x['id'])]
            e[0] += x['secs'] - x['moved']; e[1] += x['xp']; e[3] = x['name']
            if x['own'] != x['id']: chain.setdefault(x['id'], set()).add(x['ownname'])
            p = pace(mins, x['level'])
            e[2] += x['xp'] / p if p else 0
        i = j
    for (visit, q), e in per.items():
        d = quests.setdefault((side, visit, q), {'name': e[3], 'rows': []})
        d['rows'].append((ch, e[0] / 3600, e[1], e[2]))

leave = {'A': [], 'H': []}
for side in ('A', 'H'):
    print('\n===== %s (%d characters): each dungeon quest: saved h (worth - cost) | cost h | XP | characters that did it' % ('Alliance' if side == 'A' else 'Horde', nchars[side]))
    visits = sorted(set(k[1] for k in quests if k[0] == side))
    for v in visits:
        rr = runs.get((side, v), [])
        if rr:
            print('%s: run %.2f h, %.0f XP from mobs, worth %.2f h -> %+.2f before its quests (%d ran it, level %.0f)' % (v, sum(x[1] for x in rr) / len(rr) / 3600,
                  sum(x[2] for x in rr) / len(rr), sum(x[3] for x in rr) / len(rr), sum(x[3] - x[1] / 3600 for x in rr) / len(rr), len(rr), sum(x[4] for x in rr) / len(rr)))
        else: print('%s: never run' % v)
        items = [(k[2], d) for k, d in quests.items() if k[0] == side and k[1] == v]
        tot = 0
        def mean(d, i): return sum(x[i] for x in d['rows']) / len(d['rows'])
        for q, d in sorted(items, key=lambda it: mean(it[1], 3) - mean(it[1], 1)):
            cost, xp, worth = mean(d, 1), mean(d, 2), mean(d, 3)
            n = len(d['rows'])
            tot += (worth - cost) * n / max(1, nchars[side])
            flag = ''
            if worth - cost < -0.03 and n >= 2: flag = '  <-- costs more than it gives'; leave[side].append((q, d['name'], v, worth - cost))
            print('   %+6.2f | %5.2f | %6.0f | %d  %s (%d)%s%s' % (worth - cost, cost, xp, n, d['name'], q, flag,
                  ('\n            with: ' + ', '.join(sorted(chain[q]))) if q in chain else ''))
        print('   %+6.2f   its quests together, a character' % tot)
if leave_out:
    for side, path in zip(('A', 'H'), leave_out):
        with open(path, 'w') as fh:
            for q, name, v, s in leave[side]: fh.write('%d  %s (%s) %+.2f h\n' % (q, name, v, s))
        print('wrote %s: %d quests' % (path, len(leave[side])))
