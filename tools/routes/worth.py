"""Build Routes/NotWorth.lua: the quests the Ordered Guide may leave out, because by the route bot's own runs they
cost its route more time than their XP is worth. (The Ordered Guide is the fastest route and may leave quests out;
Zone Quests goes for every quest: the add-on only asks this list in the Ordered Guide.)

Usage: python3 tools/routes/worth.py [--ratio 0.5] [--min 8] [--keep Routes/NotWorth.lua] [--lua Routes/NotWorth.lua]
                                     <dump.json> [<dump.json> ...]
The dumps are the bot's (tools/harness/README.md), by the step card, to 60, with the route as it is to be used:
  lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Orc --class MAGE --wide --same-mob --stay 3 \
      --gate 4 --solo-elite 3 --play-dump orc.json
Several characters of each side: a chain is judged within its side, and only when half that side's runs did it.

How a quest is judged. A dump lists everything the bot did: seconds so far, level, XP so far, route entry, step, what,
quest, map. The time between one event and the next is the later event's quest's, with two exceptions: the time before
the first event of another route entry is the route's own (the way to a new zone), and the trip back from a quest done
away from its entry's maps is that quest's too. The XP gained by an event is its quest's (the hand-in, and the kills
on the way to it). A quest is judged together with the quests that need it and were done (its chain): leaving it out
leaves them out. Against the run's own XP an hour at the levels around it, a chain that gives less than --ratio of
that and takes --min minutes or more is listed. Chains that begin under level 10 (a starting zone has nothing else) or
from 58 (the run ends at 60 with them half done) are not.

--keep FILE adds the quests an earlier list has (runs made with a list no longer do its quests, so they can't be
judged again). Without --lua the list is only printed."""
import collections, json, os, re, sys

args = sys.argv[1:]
def opt(name, default):
    if name in args:
        i = args.index(name); v = args[i + 1]; del args[i:i + 2]
        return type(default)(v)
    return default
RATIO, MINMIN, LUA, KEEP = opt('--ratio', 0.5), opt('--min', 8.0), opt('--lua', ''), opt('--keep', '')
dumps = args
if not dumps: sys.exit(__doc__)
# quests that are never listed, whatever the clock says (worth_keep.json: what they give isn't XP)
ALWAYS = {int(k): v for k, v in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'worth_keep.json'),
                                               encoding='utf-8')).items() if not k.startswith('_')}

names, levels = {}, {}
needs = collections.defaultdict(set)
runs = collections.defaultdict(list)
for p in dumps:
    d = json.load(open(p, encoding='utf-8'))
    if not d.get('quests'): sys.exit('%s has no "quests": make the dump with this tree\'s run.lua' % p)
    for q in d['quests']:
        names[q['id']], levels[q['id']] = q.get('n'), q.get('l')
        for x in q.get('needs') or []: needs[q['id']].add(int(x))
    runs[d.get('faction') or '?'].append(d)

listed = {}      # quest -> the first quest of its chain
report = []
for side in sorted(runs):
    agg = collections.defaultdict(lambda: dict(n=0, secs=0.0, xp=0.0, save=0.0, lvl=0, members=set(), ratio=[]))
    for d in runs[side]:
        ev = d['events']
        by_lvl = collections.defaultdict(lambda: [0.0, 0.0])
        per = collections.defaultdict(lambda: [0.0, 0.0, 99])
        # where each route entry is at home: the maps a good share of its events happen on
        maps = collections.defaultdict(collections.Counter)
        for t, lvl, xp, key, step, act, q, m in ev: maps[key][m] += 1
        home = {k: {m for m, n in c.items() if n * 8 >= sum(c.values())} for k, c in maps.items()}
        pt, px, pkey, away = 0, 0, None, None
        for t, lvl, xp, key, step, act, q, m in ev:
            dt, dx = t - pt, xp - px
            by_lvl[lvl][0] += dt; by_lvl[lvl][1] += dx
            at_home = m in home.get(key, ())
            who = q
            if key != pkey: who, away = 0, None                      # (a new zone: the way there is the route's)
            elif at_home and away: who, away = away, None            # (back from a quest elsewhere: its trip)
            if who:
                e = per[who]; e[0] += dt; e[2] = min(e[2], lvl)
            if q:
                e = per[q]; e[1] += dx; e[2] = min(e[2], lvl)
            if q and not at_home: away = q
            pt, px, pkey = t, xp, key
        def rate(lvl):
            s = sum(by_lvl[l][0] for l in range(lvl - 2, lvl + 3)); x = sum(by_lvl[l][1] for l in range(lvl - 2, lvl + 3))
            return x / s if s > 0 and x > 0 else 1
        done = set(per)
        kids = collections.defaultdict(set)
        for q in done:
            for p_ in needs.get(q, ()):
                if p_ in done: kids[p_].add(q)
        def chain(q, seen):
            if q in seen: return
            seen.add(q)
            for k in kids.get(q, ()): chain(k, seen)
        for q in done:
            if any(p_ in done for p_ in needs.get(q, ())): continue  # (not the first of its chain: judged with it)
            mem = set(); chain(q, mem)
            secs = sum(per[x][0] for x in mem); xp = sum(per[x][1] for x in mem)
            lvl = per[q][2]
            if lvl >= 58 or lvl < 10: continue
            r = rate(lvl)
            a = agg[q]
            a['n'] += 1; a['secs'] += secs; a['xp'] += xp; a['lvl'] = lvl; a['members'] |= mem
            a['ratio'].append((xp / secs) / r if secs > 0 else 9)
            a['save'] += secs - xp / r
    rows = []
    for q, a in agg.items():
        if a['n'] * 2 < len(runs[side]): continue
        ratio = sorted(a['ratio'])[len(a['ratio']) // 2]
        mins = a['secs'] / a['n'] / 60
        if ratio < RATIO and mins >= MINMIN:
            always = sorted(a['members'] & set(ALWAYS))
            if always:
                print('kept whatever it costs (worth_keep.json): %s (%d), %.0f minutes for %.0f XP' % (names.get(q), q, mins, a['xp'] / a['n']))
                continue
            rows.append((a['save'] / a['n'] / 60, q, a, ratio, mins))
    rows.sort(reverse=True)
    report.append('%s, %d runs: %d chains (%.1f h a character, were their XP earned elsewhere at the run\'s own rate)'
                  % (side, len(runs[side]), len(rows), sum(r[0] for r in rows) / 60))
    print('\n' + report[-1])
    print('  %7s %6s %5s %7s %5s  %s' % ('saves', 'takes', 'ratio', 'XP', 'level', 'quest (and how many with it)'))
    for save, q, a, ratio, mins in rows:
        print('  %5.1f m %4.0f m %5.2f %7.0f %5d  %s (%d)%s' % (save, mins, ratio, a['xp'] / a['n'], a['lvl'], names.get(q), q,
              (' +%d' % (len(a['members']) - 1)) if len(a['members']) > 1 else ''))
        for x in a['members']: listed.setdefault(x, q)

kept = 0
if KEEP and os.path.exists(KEEP):
    for m in re.finditer(r'\[(\d+)\]\s*=\s*(\d+),(?:\s*--\s*(.*))?', open(KEEP, encoding='utf-8').read()):
        q, root = int(m.group(1)), int(m.group(2))
        if q in ALWAYS or root in ALWAYS: continue
        if q not in listed:
            listed[q] = root; kept += 1
            if m.group(3) and q not in names: names[q] = m.group(3).strip()
print('\n%d quests in the list%s' % (len(listed), (' (%d kept from %s)' % (kept, KEEP)) if kept else ''))

if LUA:
    def lstr(s): return ' '.join(str(s or '?').replace('--', '-').split())
    lines = ['-- GENERATED by tools/routes/worth.py from the route bot\'s own runs: do not edit by hand.',
             '-- Quests the Ordered Guide may leave out: by the bot\'s clock they cost its route more time than their XP is worth',
             '-- (under %.0f%% of the run\'s XP an hour at those levels, %g minutes or more), each with the quests that need it.' % (RATIO * 100, MINMIN),
             '-- Only the Ordered Guide asks (Profile.lua RG.QuestLeftOut), and it keeps a quest that rewards something in your',
             '-- gear guide. Zone Quests goes for every quest.']
    lines += ['-- ' + r for r in report]
    lines += ['-- RG.NOT_WORTH[quest id] = the first quest of its chain', 'local _, RG = ...', 'RG.NOT_WORTH = {']
    for q in sorted(listed, key=lambda q: (listed[q], q != listed[q], q)):
        lines.append('  [%d] = %d,   -- %s' % (q, listed[q], lstr(names.get(q))))
    lines.append('}')
    open(LUA, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
    print('written to ' + LUA)
