"""The Ordered Guide's dungeons: hours to 60 for each character and config, each config against the first, from the
logs of tools/harness/weave/measure.sh. One character's hours move by a few either way when a quest chain falls
differently, so read the means.

  python3 tools/harness/weave/summary.py OUTDIR basecfg cfg [cfg ...]"""
import sys, re, os, glob
out, cfgs = sys.argv[1], sys.argv[2:]
ALLY = ['Human', 'Dwarf', 'NightElf', 'Gnome']
res, chars = {}, []
for f in sorted(glob.glob(out + '/*.log')):
    cfg, ch = os.path.basename(f)[:-4].rsplit('.', 1)
    hrs = None
    for line in open(f, errors='replace'):
        m = re.search(r'Played from level \d+ to (\d+) in \d+ actions \(([\d.]+) hours', line)
        if m: hrs = (int(m.group(1)), float(m.group(2))); break
    res[(cfg, ch)] = hrs
    if ch not in chars: chars.append(ch)
chars.sort(key=lambda c: (0 if c.split('-')[0] in ALLY else 1, c))
def val(cfg, ch):
    r = res.get((cfg, ch))
    return r[1] if r and r[0] >= 60 else None
print('%-22s' % 'character' + ''.join('%14s' % c for c in cfgs))
tot = {c: [0.0, 0.0, 0, 0] for c in cfgs}   # ally sum of deltas, horde sum, counts
for ch in chars:
    b = val(cfgs[0], ch)
    row = '%-22s' % ch
    for c in cfgs:
        v = val(c, ch)
        if v is None: row += '%14s' % '?'
        elif c == cfgs[0] or b is None: row += '%14.1f' % v
        else:
            row += '%8.1f %+5.1f' % (v, v - b)
            i = 0 if ch.split('-')[0] in ALLY else 1
            tot[c][i] += v - b; tot[c][2 + i] += 1
    print(row)
for label, i in (('Alliance mean', 0), ('Horde mean', 1)):
    print('%-22s' % label + ''.join('%14s' % ('' if c == cfgs[0] else ('%+.2f (%d)' % (tot[c][i] / tot[c][2 + i], tot[c][2 + i]) if tot[c][2 + i] else '?')) for c in cfgs))
print('%-22s' % 'all mean' + ''.join('%14s' % ('' if c == cfgs[0] else ('%+.2f (%d)' % ((tot[c][0] + tot[c][1]) / (tot[c][2] + tot[c][3]), tot[c][2] + tot[c][3]) if tot[c][2] + tot[c][3] else '?')) for c in cfgs))
