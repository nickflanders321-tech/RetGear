"""The Ordered Guide's zones, measured: where the hours of a stretch of levels went, from the logs of
tools/harness/weave/measure.sh (run.lua --verbose writes a "Turn:" line for everything the bot did: the route entry it
was for, where it ended up, the seconds, of them to another zone, the XP).

  python3 tools/harness/zones/zones.py OUTDIR config [config ...] [--from 48] [--to 59] [--side A|H] [--trips N] [--path Race-CLASS]

For each config and side, the mean over its characters:
  - the hours in the zone the guide was working on, away on trips out of it (a hand-in, a pick-up or an objective in
    another zone, and the way back) and getting to the next zone, each with the levels its XP was worth: what a level
    costs at home and away
  - each route entry: hours for it, of them travelling to another zone, the levels, hours a level, and how many
    separate times the guide came to it (a zone left and come back to is two)
  - --trips N: the N quests that kept a character away longest, with the levels their XP away was worth
  - --path Race-CLASS: that character's zones in order, with the levels and the hours of each stay"""
import sys, glob, os, collections

args = sys.argv[1:]
def opt(name, default=None):
    if name in args:
        i = args.index(name); v = args[i + 1]; del args[i:i + 2]; return v
    return default
lo, hi = int(opt('--from', 48)), int(opt('--to', 59))
side, ntrips, path = opt('--side'), int(opt('--trips', 0)), opt('--path')
out, cfgs = args[0], args[1:]
HORDE = ('Orc', 'Undead', 'Tauren', 'Troll')
PARTS = {'Western & Eastern Plaguelands': ('Western Plaguelands', 'Eastern Plaguelands')}

def turns(f):
    rows = []
    for line in open(f, errors='replace'):
        if not line.startswith('  Turn: '): continue
        p = line[8:].rstrip('\n').split(' | ')
        if len(p) != 11: continue
        rows.append(dict(level=int(p[0]), key=p[1], act=p[2], id=int(p[3]), name=p[4], zone=p[5], secs=int(p[6]), moved=int(p[7]), far=int(p[8]),
                         xp=int(p[9]), part=float(p[10])))
    return rows

def homes(rows):
    """each route entry's own zones: the ones it is named for, or (an area without a map of its own) where most of it happens"""
    seen = collections.defaultdict(collections.Counter)
    for r in rows: seen[r['key']][r['zone']] += 1
    home = {}
    for key, c in seen.items():
        z = key.split('|')[0]
        named = [n for n in PARTS.get(z, (z,)) if c[n]]
        home[key] = set(named) if named else {c.most_common(1)[0][0]}
    return home

def chars(cfg, s):
    res = []
    for f in sorted(glob.glob('%s/%s.*.log' % (out, cfg))):
        ch = os.path.basename(f)[len(cfg) + 1:-4]
        if (s == 'H') == (ch.split('-')[0] in HORDE): res.append((ch, f))
    return res

for cfg in cfgs:
    for s in (['A', 'H'] if not side else [side]):
        cs = chars(cfg, s)
        if not cs: continue
        zone = collections.defaultdict(lambda: dict(secs=0, far=0, part=0.0, visits=0, chars=0, first=0))
        quest = collections.defaultdict(lambda: dict(secs=0, part=0.0, chars=0, name='', key=''))
        T = collections.Counter()
        for ch, f in cs:
            all_rows = turns(f)
            home = homes(all_rows)
            seen, last, qseen, away = set(), None, set(), False
            for r in [r for r in all_rows if lo <= r['level'] <= hi]:
                z = zone[r['key']]
                z['secs'] += r['secs']; z['far'] += r['far']; z['part'] += r['part']
                T['secs'] += r['secs']; T['far'] += r['far']; T['part'] += r['part']
                first = r['key'] != last
                if first: z['visits'] += 1; last = r['key']; T['changes'] += 1
                if r['key'] not in seen: seen.add(r['key']); z['chars'] += 1; z['first'] += r['level']
                if '|' not in r['key']:   # (class quests, a dungeon, no entry)
                    T['other'] += r['secs']; T['otherp'] += r['part']; away = False
                elif r['zone'] in home[r['key']]:
                    if first: T['arrive'] += r['far']; T['home'] += r['secs'] - r['far']
                    elif away: T['away'] += r['far']; T['home'] += r['secs'] - r['far']
                    else: T['home'] += r['secs']
                    T['homep'] += r['part']; away = False
                else:
                    T['away'] += r['secs']; T['awayp'] += r['part']; away = True
                    q = quest[r['id']]
                    q['secs'] += r['secs']; q['part'] += r['part']; q['name'] = r['name']; q['key'] = r['key']
                    if r['id'] not in qseen: qseen.add(r['id']); q['chars'] += 1
        n = len(cs)
        h = lambda x: x / 3600 / n
        pace = lambda secs, part: secs / 3600 / part if part > 1e-9 else 0
        print('== %s, %s, levels %d-%d, %d characters: %.1f h (%.2f h a level), %.1f of them travelling to another zone; the guide changed zone %.0f times' % (
            cfg, 'Alliance' if s == 'A' else 'Horde', lo, hi + 1, n, h(T['secs']), pace(T['secs'], T['part']), h(T['far']), T['changes'] / n))
        print('   in the zone it was working on  %5.1f h  %5.2f levels  %5.2f h a level' % (h(T['home']), T['homep'] / n, pace(T['home'], T['homep'])))
        print('   away on trips out of it        %5.1f h  %5.2f levels  %5.2f h a level' % (h(T['away']), T['awayp'] / n, pace(T['away'], T['awayp'])))
        print('   getting to the next zone       %5.1f h;  class quests, dungeons and the rest %.1f h, %.2f levels' % (h(T['arrive']), h(T['other']), T['otherp'] / n))
        print('   %-36s %5s %6s %6s %6s %7s %6s %5s' % ('route entry', 'chars', 'first', 'hours', 'travel', 'levels', 'h/lvl', 'times'))
        for k, z in sorted(zone.items(), key=lambda kv: -kv[1]['secs']):
            if z['secs'] / n < 300: continue
            print('   %-36s %5d %6.1f %6.2f %6.2f %7.2f %6.2f %5.1f' % (k[:36], z['chars'], z['first'] / max(z['chars'], 1), h(z['secs']), h(z['far']), z['part'] / n,
                                                                    pace(z['secs'], z['part']), z['visits'] / n))
        if ntrips:
            print('   the quests that kept a character away longest (minutes away, a character that went; the levels that gave; how many went):')
            rows = sorted(quest.items(), key=lambda kv: -kv[1]['secs'] / max(kv[1]['chars'], 1))
            for id, q in rows[:ntrips]:
                c = max(q['chars'], 1)
                print('     %5.0f min  %5.3f  %6d %-36s %-30s %d' % (q['secs'] / 60 / c, q['part'] / c, id, q['name'][:36], q['key'][:30], q['chars']))
    if path:
        f = '%s/%s.%s.log' % (out, cfg, path)
        print('== %s, %s: the zones in order (levels, hours there, of them to another zone, levels gained)' % (cfg, path))
        cur = None
        for r in [r for r in turns(f) if lo <= r['level'] <= hi] + [None]:
            if r is None or cur is None or r['key'] != cur['key']:
                if cur: print('   %2d-%2d  %-36s %5.2f h  %5.2f  %5.2f' % (cur['l0'], cur['l1'], cur['key'][:36], cur['secs'] / 3600, cur['far'] / 3600, cur['part']))
                if r is None: break
                cur = dict(key=r['key'], l0=r['level'], l1=r['level'], secs=0, far=0, part=0.0)
            cur['secs'] += r['secs']; cur['far'] += r['far']; cur['part'] += r['part']; cur['l1'] = r['level']
