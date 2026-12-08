"""A tape's zones: how often the run came to each, the hours there and the hours getting to it; two tapes side by
side (the guide's own and a planned one: tools/harness/README.md, "Zone by zone").

  python3 tools/harness/weave/visits.py run.tape [planned.tape.re] [--list 1] [--until 60] [--zones-out FILE] [--quests-out FILE]

A visit is the turns one after another that end in the same zone. --list 1: the first tape's visits in order (zone,
levels, minutes, of them getting there, XP, turns). A tape with quests to spare (--model "xpScale=0.9") is read up to
the turn that reaches 60 by the world's own XP. --zones-out FILE: the first tape's zones in the order it came to them,
one a line with the level it came at after a tab (a list for zones.py --tokens, or for the bot's --zone-list). --quests-out FILE: the quests it took on the
way to 60, an id a line with the level it was taken at and the level it was first worked on at (the bot's
--zone-quests: the guide on the list takes no other, and with --zone-early N none sooner than N levels before that)."""
import sys, os, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tapelib

args = sys.argv[1:]
def opt(name, default):
    if name in args:
        i = args.index(name); v = args[i + 1]; del args[i:i + 2]; return type(default)(v)
    return default
LIST, UNTIL, ZOUT, QOUT = opt('--list', 0), opt('--until', 60), opt('--zones-out', ''), opt('--quests-out', '')
if not args: sys.exit(__doc__)

TOOK = {}
def read(path):
    T = tapelib.Tape(path)
    xs = T.M.get('xpScale', 1.0)
    need = T.LEVEL_XP[UNTIL - 1]
    vis, xp = [], 0.0
    took = TOOK.setdefault(path, {})   # quest -> [the level it was taken at, the level it was first worked on at]
    for b in T.blocks:
        if xp >= need: break
        lv = T.level_of(int(xp))
        for q in b['acc']: took.setdefault(q, [lv, None])
        for q in b['wrk']:
            if q in took and took[q][1] is None: took[q][1] = lv
        if not vis or vis[-1]['zone'] != b['zone']:
            vis.append(dict(zone=b['zone'], l0=T.level_of(int(xp)), secs=0.0, moved=0.0, far=0.0, xp=0, n=0))
        v = vis[-1]
        xp += b['xp'] / xs
        v['l1'] = T.level_of(int(xp)); v['secs'] += b['secs']; v['moved'] += b['moved']; v['far'] += b['far']; v['xp'] += int(b['xp'] / xs); v['n'] += 1
    return vis

def by_zone(vis):
    z = collections.defaultdict(lambda: dict(n=0, secs=0.0, far=0.0, moved=0.0, xp=0, lv=[]))
    for v in vis:
        d = z[v['zone']]; d['n'] += 1; d['secs'] += v['secs']; d['far'] += v['far']; d['moved'] += v['moved']; d['xp'] += v['xp']; d['lv'].append(v['l0'])
    return z

tapes = [read(p) for p in args[:2]]
for p, vis in zip(args, tapes):
    print('%s: %.1f h, %d visits to %d zones; %.1f h getting somewhere, %.1f h of it to another zone or by flight' % (
        os.path.basename(p), sum(v['secs'] for v in vis) / 3600, len(vis), len(set(v['zone'] for v in vis)),
        sum(v['moved'] for v in vis) / 3600, sum(v['far'] for v in vis) / 3600))
if ZOUT:
    with open(ZOUT, 'w', encoding='utf-8') as fh:
        for v in tapes[0]: fh.write('%s\t%d\n' % (v['zone'], v['l0']))
if QOUT:
    with open(QOUT, 'w', encoding='utf-8') as fh:
        for q, (a, w) in sorted(TOOK[args[0]].items()): fh.write('%d\t%d\t%d\n' % (q, a, w if w is not None else a))
if LIST:
    print('\nThe visits of %s in order (zone, levels, minutes, of them getting there, XP, turns):' % os.path.basename(args[0]))
    for i, v in enumerate(tapes[0]):
        print('%4d  %-26s %2d-%2d  %6.1f  %5.1f  %7d  %3d' % (i + 1, v['zone'], v['l0'], v['l1'], v['secs'] / 60, v['far'] / 60, v['xp'], v['n']))
Z = [by_zone(v) for v in tapes]
names = sorted(set().union(*[set(z) for z in Z]), key=lambda k: -max(z[k]['secs'] if k in z else 0 for z in Z))
if len(Z) == 1:
    print('\nzone: visits, hours, of them getting to it, XP, the level each visit began at')
    for k in names:
        d = Z[0][k]
        print('  %-26s %3d  %5.1f h  %4.1f h  %7d  %s' % (k, d['n'], d['secs'] / 3600, d['far'] / 3600, d['xp'], ' '.join(map(str, d['lv']))))
else:
    print('\nzone: visits, hours, of them getting to it (the first tape > the second), and the levels the second\'s visits began at')
    for k in names:
        a, b = Z[0].get(k), Z[1].get(k)
        f = lambda d: ('%3d %5.1f h %4.1f h' % (d['n'], d['secs'] / 3600, d['far'] / 3600)) if d else '  -     -      -   '
        print('  %-26s %s  >  %s   %s' % (k, f(a), f(b), ' '.join(map(str, b['lv'])) if b else ''))
