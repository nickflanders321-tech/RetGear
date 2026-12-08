"""One character's run to 60, mapped: where its hours went, and where weaving could spare a trip. From one log of
tools/harness/weave/measure.sh (run.lua --play --card --verbose: its "Turn:" and "TRIP" lines).

  python3 tools/harness/zones/routemap.py LOG [--top 40] [--from 1] [--to 59] [--errand 20] [--soon 4]

  - level by level: the hours, of them between zones, walking, the rest, and out of the route entry's zone; a level
    that took 30% longer than the levels around it is marked
  - each quest against the pace of its own levels: the hours it took less the hours its XP is worth there (the way
    back from a quest done out of its zone is that quest's). Suspects, not savings: without the quest the route does
    something else in that time, and a quest goes with what follows it
  - each route entry: hours, levels, hours a level, how many separate times the guide came to it
  - the trips between zones by what they were for and where they went, and the crossings of the sea
  - errands: a short stay in a zone (under --errand minutes there) the run went to and left again, with what getting
    there cost (and back, when it went straight back), what was done, and when the run is next in that zone anyway.
    Those to a zone it is in again within --soon levels are what weaving could spare (RG.TRY.visit, Smart.lua)"""
import sys, collections

args = sys.argv[1:]
def opt(name, default):
    if name in args:
        i = args.index(name); v = args[i + 1]; del args[i:i + 2]; return type(default)(v)
    return default
TOP, LO, HI = opt('--top', 40), opt('--from', 1), opt('--to', 59)
log = args[0]

rows = []
for line in open(log, errors='replace'):
    if not line.startswith('  Turn: '): continue
    p = line[8:].rstrip('\n').split(' | ')
    if len(p) != 11: continue
    rows.append(dict(level=int(p[0]), key=p[1], act=p[2], id=int(p[3]), name=p[4], zone=p[5], secs=int(p[6]), moved=int(p[7]),
                     far=int(p[8]), xp=int(p[9]), part=float(p[10])))

# each route entry's home zones: named in its key, or where an eighth or more of its turns end
seen = collections.defaultdict(collections.Counter)
for r in rows: seen[r['key']][r['zone']] += 1
home = {}
for k, c in seen.items():
    tot = sum(c.values())
    home[k] = {z for z, n in c.items() if n * 8 >= tot} | {z for z in c if z in k}

# who pays: a turn's time is its quest's; the way back home from a quest done away is that quest's, not the next one's
def who(r): return (r['id'], r['name']) if r['id'] else (0, r['act'] + ': ' + r['key'])
led = collections.defaultdict(lambda: dict(secs=0.0, far=0.0, moved=0.0, xp=0, part=0.0, lvl=99, last=0, away=0.0, key='', n=0))
prev = None
for r in rows:
    w = who(r)
    back = 0
    if prev is not None and r['far'] > 0 and r['zone'] in home[r['key']] and prev['zone'] not in home[r['key']] and prev['key'] == r['key']:
        back = r['far']
        L = led[who(prev)]; L['secs'] += back; L['far'] += back; L['away'] += back
    L = led[w]
    L['secs'] += r['secs'] - back; L['far'] += r['far'] - back; L['moved'] += r['moved'] - back
    L['xp'] += r['xp']; L['part'] += r['part']; L['lvl'] = min(L['lvl'], r['level']); L['last'] = max(L['last'], r['level'])
    L['key'] = r['key']; L['n'] += 1
    if r['zone'] not in home[r['key']]: L['away'] += r['secs'] - back
    prev = r

# the run's own pace, level by level: hours and levels gained; smoothed over five levels
bylvl = collections.defaultdict(lambda: dict(secs=0.0, far=0.0, moved=0.0, part=0.0, away=0.0, xp=0))
for r in rows:
    b = bylvl[r['level']]
    b['secs'] += r['secs']; b['far'] += r['far']; b['moved'] += r['moved']; b['part'] += r['part']; b['xp'] += r['xp']
    if r['zone'] not in home[r['key']]: b['away'] += r['secs']
def pace(l):   # hours a level around level l
    s = sum(bylvl[x]['secs'] for x in range(l - 2, l + 3) if x in bylvl)
    p = sum(bylvl[x]['part'] for x in range(l - 2, l + 3) if x in bylvl)
    return s / 3600 / p if p else 0

tot = sum(r['secs'] for r in rows) / 3600
print('%s: %.1f h, %d turns' % (log.split('/')[-1], tot, len(rows)))
print('\nLevel by level: hours, of them between zones, walking in a zone, the rest (kills, talk); hours spent out of the entry\'s zone; the pace around it')
print(' lvl  hours  zones  walk   work   away | h/level (5-level mean)')
for l in sorted(bylvl):
    b = bylvl[l]
    if not (LO <= l <= HI): continue
    h = b['secs'] / 3600
    flag = ''
    if l > 3 and l < 59:
        nb = (pace(l - 1) + pace(l + 1)) / 2
        hpl = h / b['part'] if b['part'] else 0
        if nb and hpl > nb * 1.3: flag = '  <-- slow: %.1f h for the level against %.1f around it' % (hpl, nb)
    print('%4d %6.2f %6.2f %5.2f %6.2f %6.2f | %5.2f%s' % (l, h, b['far'] / 3600, (b['moved'] - b['far']) / 3600, (b['secs'] - b['moved']) / 3600,
                                                      b['away'] / 3600, pace(l), flag))

# each quest against the pace of its levels: the hours it took less the hours its XP is worth
out = []
for w, L in led.items():
    if not (LO <= L['lvl'] <= HI): continue
    mid = (L['lvl'] + L['last']) // 2
    worth = L['part'] * pace(mid)
    out.append((L['secs'] / 3600 - worth, w, L, worth))
out.sort(key=lambda x: -x[0])
print('\nWhat cost most over what it gave (hours taken, of them between zones; the hours its XP is worth at the pace of its levels; the loss):')
print('  loss  took  zones worth  levels  what')
lost = 0
for loss, w, L, worth in out[:TOP]:
    lost += loss
    print('%6.2f %5.2f %6.2f %5.2f  %2d-%2d   %s  [%s]' % (loss, L['secs'] / 3600, L['far'] / 3600, worth, L['lvl'], L['last'], w[1], L['key']))
print('  the %d above: %.1f h over what their XP is worth' % (min(TOP, len(out)), lost))
pos = sum(x[0] for x in out if x[0] > 0); n = sum(1 for x in out if x[0] > 0)
print('  every quest that took longer than its XP is worth: %d of %d, %.1f h over' % (n, len(out), pos))
# how the loss is spread: the share of all quests' hours by how they rate against the pace
bands = collections.Counter(); bh = collections.Counter()
for loss, w, L, worth in out:
    h = L['secs'] / 3600
    r = worth / h if h > 0 else 9
    b = '< 0.25x' if r < .25 else '0.25-0.5x' if r < .5 else '0.5-1x' if r < 1 else '1-2x' if r < 2 else '> 2x'
    bands[b] += 1; bh[b] += h
print('\nQuests by what they give against the pace (how many, hours):')
for b in ('< 0.25x', '0.25-0.5x', '0.5-1x', '1-2x', '> 2x'): print('  %-10s %4d  %6.1f h' % (b, bands[b], bh[b]))

print('\nThe best (most hours ahead of the pace):')
for loss, w, L, worth in sorted(out, key=lambda x: x[0])[:15]:
    print('%6.2f %5.2f %6.2f %5.2f  %2d-%2d   %s  [%s]' % (loss, L['secs'] / 3600, L['far'] / 3600, worth, L['lvl'], L['last'], w[1], L['key']))

# each route entry
ent = collections.defaultdict(lambda: dict(secs=0.0, far=0.0, part=0.0, away=0.0, first=99, last=0, visits=0))
pk = None
for r in rows:
    e = ent[r['key']]
    e['secs'] += r['secs']; e['far'] += r['far']; e['part'] += r['part']; e['first'] = min(e['first'], r['level']); e['last'] = max(e['last'], r['level'])
    if r['zone'] not in home[r['key']]: e['away'] += r['secs']
    if r['key'] != pk: e['visits'] += 1
    pk = r['key']
print('\nRoute entries (hours, between zones, out of its zone, levels gained, hours a level, times come to):')
for k, e in sorted(ent.items(), key=lambda x: x[1]['first']):
    if e['secs'] < 600: continue
    print('  %-42s %2d-%2d %6.2f h %5.2f %5.2f  %5.2f lv  %5.2f h/lv  x%d' % (k, e['first'], e['last'], e['secs'] / 3600, e['far'] / 3600, e['away'] / 3600,
                                                                     e['part'], e['secs'] / 3600 / e['part'] if e['part'] else 0, e['visits']))

# the trips between zones, by what they were for (TRIP lines)
import re
trips = []
for line in open(log, errors='replace'):
    m = re.match(r'\s*\[(\d+)\]\s+TRIP (\w+) (\d+)s (.+?) -> (.+?) \| (.*)$', line.rstrip('\n'))
    if not m: continue
    t = dict(level=int(m.group(1)), how=m.group(2), secs=int(m.group(3)), a=m.group(4), b=m.group(5), key='', act='other', q='')
    w = re.match(r'(.+?) step (\d+): (\w+) ?(.*)$', m.group(6))
    if w: t['key'], t['act'], t['q'] = w.group(1), w.group(3), w.group(4)
    elif m.group(6).startswith('class quest'): t['key'], t['act'], t['q'] = 'class quests', 'a class quest', m.group(6).split(': ', 1)[-1]
    trips.append(t)
if trips:
    T = sum(t['secs'] for t in trips) / 3600
    print('\nTrips between zones: %d, %.1f h' % (len(trips), T))
    by = collections.defaultdict(lambda: [0, 0.0])
    for t in trips:
        inhome = t['b'] in home.get(t['key'], ()) or t['b'] in t['key']
        k = ('to the entry\'s zone, to ' if inhome else 'out of the entry\'s zone, to ') + {'turnin': 'hand in', 'pickup': 'pick up', 'doing': 'do an objective'}.get(t['act'], t['act'])
        by[k][0] += 1; by[k][1] += t['secs'] / 3600
    for k, v in sorted(by.items(), key=lambda x: -x[1][1]): print('  %-55s %4d  %5.1f h' % (k, v[0], v[1]))
    by = collections.defaultdict(lambda: [0, 0.0])
    for t in trips: by[t['b']][0] += 1; by[t['b']][1] += t['secs'] / 3600
    print('  by where they went:')
    for k, v in sorted(by.items(), key=lambda x: -x[1][1])[:14]: print('    %-28s %4d  %5.1f h' % (k, v[0], v[1]))
    by = collections.defaultdict(lambda: [0, 0.0])
    for t in trips: by[(t['a'], t['b']) if t['a'] < t['b'] else (t['b'], t['a'])][0] += 1; by[(t['a'], t['b']) if t['a'] < t['b'] else (t['b'], t['a'])][1] += t['secs'] / 3600
    print('  the pairs of zones gone between most:')
    for k, v in sorted(by.items(), key=lambda x: -x[1][1])[:14]: print('    %-50s %4d  %5.1f h' % (k[0] + ' <-> ' + k[1], v[0], v[1]))
    # crossings of the sea (a zeppelin or a boat), level by level
    sea = collections.Counter(t['level'] for t in trips if t['how'] == 'ride')
    print('  by zeppelin or boat: %d; the levels with three or more: %s' % (sum(sea.values()), ', '.join('%d (%d)' % (l, n) for l, n in sorted(sea.items()) if n >= 3) or 'none'))

# Errands: a short stay in a zone (under ERRAND minutes of anything but getting there) that the run went to and left
# again. What was it for, what did getting there (and back, when it went straight back) cost, and is the run in that
# zone anyway before long? Those are the trips that weaving could spare: the same things done on the visit the guide
# makes anyway, not on a trip of their own.
ERRAND, SOON = opt('--errand', 20) * 60, opt('--soon', 4)
stays = []
for i, r in enumerate(rows):
    if stays and stays[-1]['zone'] == r['zone']:
        s = stays[-1]
    else:
        s = dict(zone=r['zone'], first=i, level=r['level'], secs_in=r['far'], secs=0.0, did=[], keys=collections.Counter(), xp=0, part=0.0, t0=0.0)
        stays.append(s)
    s['secs'] += r['secs']; s['last'] = r['level']; s['xp'] += r['xp']; s['part'] += r['part']; s['keys'][r['key']] += 1
    what = (r['act'] + ' ' + r['name']) if r['id'] else r['act']
    if what not in s['did']: s['did'].append(what)
clock = 0.0
starts = {}
for i, r in enumerate(rows):
    starts[i] = clock; clock += r['secs']
for s in stays: s['t0'] = starts[s['first']]
def kind(s):
    k = s['keys'].most_common(1)[0][0]
    return 'class quests' if k.startswith('class') else 'a dungeon\'s quests' if k.startswith('dungeon') else 'the route\'s quests'
errands = []
for n, s in enumerate(stays):
    if n == 0 or n == len(stays) - 1: continue
    work = s['secs'] - s['secs_in']
    if work > ERRAND or s['secs_in'] <= 0: continue
    prev, nxt = stays[n - 1], stays[n + 1]
    back = nxt['secs_in'] if nxt['zone'] == prev['zone'] else 0
    later = next((x for x in stays[n + 1:] if x['zone'] == s['zone']), None)
    before = next((x for x in reversed(stays[:n]) if x['zone'] == s['zone']), None)
    errands.append(dict(s=s, prev=prev, nxt=nxt, back=back, stake=s['secs_in'] + back, later=later, before=before, kind=kind(s)))
if errands:
    tot = sum(e['stake'] for e in errands) / 3600
    soon = [e for e in errands if e['later'] and e['later']['level'] - e['s']['level'] <= SOON]
    print('\nErrands: %d short stays in a zone (under %d min there), %.1f h getting to them (and straight back)' % (len(errands), ERRAND / 60, tot))
    print('  of them %d to a zone the run is in again within %d levels: %.1f h of getting there. By what they were for:' % (len(soon), SOON, sum(e['stake'] for e in soon) / 3600))
    by = collections.defaultdict(lambda: [0, 0.0, 0, 0.0])
    for e in errands:
        b = by[e['kind']]; b[0] += 1; b[1] += e['stake'] / 3600
        if e in soon: b[2] += 1; b[3] += e['stake'] / 3600
    for k, b in sorted(by.items(), key=lambda x: -x[1][1]): print('    %-22s %3d errands %5.1f h; back there soon anyway: %3d, %5.1f h' % (k, b[0], b[1], b[2], b[3]))
    print('  the longest (level, from > where > on to; minutes there and straight back; what was done; when the run is next there):')
    for e in sorted(errands, key=lambda e: -e['stake'])[:TOP]:
        s = e['s']
        if not (LO <= s['level'] <= HI): continue
        lt = e['later']
        when = ('next there at %d, %.1f h later (%s)' % (lt['level'], (lt['t0'] - s['t0']) / 3600, lt['keys'].most_common(1)[0][0])) if lt else 'never there again'
        did = '; '.join(s['did'][:4]) + (' ...' if len(s['did']) > 4 else '')
        print('  %2d  %s > %s > %s | %3.0f + %3.0f min | %s | %s' % (s['level'], e['prev']['zone'], s['zone'], e['nxt']['zone'], s['secs_in'] / 60, e['back'] / 60, did, when))
