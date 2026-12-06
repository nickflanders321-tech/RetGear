"""The Ordered Guide's dungeons: each dungeon's ledger (a run with dungeons) against the route's own pace (the same
character's run without), from the logs of tools/harness/weave/measure.sh.

  python3 tools/harness/weave/ledger.py OUTDIR basecfg cfg [Race-CLASS ...]

saved = the hours the dungeon's XP takes on the route at that level (the base run: the level it ran at and the ones
beside it) minus the hours everything for the dungeon took (with the trip back). The last table is each dungeon's
mean over the characters of a side: what to keep in RG.WEAVE (DungeonWeave.lua)."""
import sys, re, os, glob
out, basecfg, cfg = sys.argv[1], sys.argv[2], sys.argv[3]
order = ['Human', 'Dwarf', 'NightElf', 'Gnome', 'Orc', 'Undead', 'Tauren', 'Troll']
chars = sys.argv[4:] or sorted(os.path.basename(f)[:-4].split('.', 1)[1] for f in glob.glob('%s/%s.*.log' % (out, cfg)))

def levels(path):
    mins = {}
    for line in open(path, errors='replace'):
        m = re.match(r'\s+(\d+) -> +(\d+)\s+([\d.]+) min', line)
        if m: mins[int(m.group(1))] = float(m.group(3))
    return mins
def ledgers(path):
    rows = []
    for line in open(path, errors='replace'):
        m = re.match(r'\s+Ledger: (.*?) \| from (\d+), run at (\w+) \| ([\d.]+) h \(collecting ([\d.]+), to the door ([\d.]+), group and run ([\d.-]+), handing in ([\d.]+)\) \+ ([\d.]+) back \| (\d+) XP = ([\d.]+) levels', line)
        if m:
            rows.append(dict(name=m.group(1), frm=int(m.group(2)), ran=m.group(3), h=float(m.group(4)), collect=float(m.group(5)), go=float(m.group(6)),
                             inside=float(m.group(7)), after=float(m.group(8)), back=float(m.group(9)), xp=int(m.group(10)), levels=float(m.group(11))))
    return rows
def total(path):
    for line in open(path, errors='replace'):
        m = re.search(r'Played from level \d+ to (\d+) in \d+ actions \(([\d.]+) hours', line)
        if m: return int(m.group(1)), float(m.group(2))
    return None, None

agg = {}
for ch in chars:
    b, a = '%s/%s.%s.log' % (out, basecfg, ch), '%s/%s.%s.log' % (out, cfg, ch)
    if not (os.path.exists(b) and os.path.exists(a)): continue
    mins = levels(b)
    lb, hb = total(b); la, ha = total(a)
    print('\n== %s: %s %.1f h, %s %.1f h (%+.1f)' % (ch, basecfg, hb or 0, cfg, ha or 0, (ha or 0) - (hb or 0)))
    print('   %-42s %4s %4s %6s %6s %6s %6s %6s %6s %7s %6s %7s' % ('dungeon', 'from', 'ran', 'coll', 'door', 'run', 'after', 'back', 'total', 'levels', 'worth', 'saved'))
    tot = 0
    for r in ledgers(a):
        lv = int(r['ran']) if r['ran'].isdigit() else r['frm']
        near = [mins[x] for x in (lv - 1, lv, lv + 1) if x in mins]
        pace = sum(near) / len(near) / 60 if near else 0   # hours a level
        worth = r['levels'] * pace
        spent = r['h'] + r['back']
        saved = worth - spent
        tot += saved
        print('   %-42s %4d %4s %6.2f %6.2f %6.2f %6.2f %6.2f %6.2f %7.3f %6.2f %+7.2f' % (r['name'][:42], r['frm'], r['ran'], r['collect'], r['go'], r['inside'], r['after'], r['back'], spent, r['levels'], worth, saved))
        side = 'A' if ch.split('-')[0] in order[:4] else 'H'
        g = agg.setdefault((side, r['name']), [])
        g.append((ch, saved, r['collect'], r['go'] + r['inside'], r['after'] + r['back'], r['levels'], worth, r['ran']))
    print('   %-42s %s %+7.2f' % ('sum of the ledgers', ' ' * 68, tot))

print('\n== by dungeon (mean over the characters of a side): saved h | collecting, door+run, after+back | levels, worth')
for (side, name), g in sorted(agg.items(), key=lambda kv: (kv[0][0], sum(x[1] for x in kv[1]) / len(kv[1]))):
    n = len(g)
    ran = sum(1 for x in g if x[7].isdigit())
    print('  %s %-42s %+6.2f | %5.2f %5.2f %5.2f | %5.2f %5.2f | ran %d/%d | %s' % (side, name[:42], sum(x[1] for x in g) / n, sum(x[2] for x in g) / n, sum(x[3] for x in g) / n,
          sum(x[4] for x in g) / n, sum(x[5] for x in g) / n, sum(x[6] for x in g) / n, ran, n, ' '.join('%+.1f' % x[1] for x in g)))
