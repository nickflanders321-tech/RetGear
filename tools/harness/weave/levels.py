"""The Ordered Guide's dungeons: where two runs of one character part ways, level by level (minutes each level took,
and the running difference), from the logs of tools/harness/weave/measure.sh. To find the zone or the chain behind a
difference in the totals that the dungeons' ledgers don't explain.

  python3 tools/harness/weave/levels.py OUTDIR cfgA cfgB Race-CLASS [Race-CLASS ...]"""
import sys, re
out, a, b, chars = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
def levels(path):
    mins = {}
    for line in open(path, errors='replace'):
        m = re.match(r'\s+(\d+) -> +(\d+)\s+([\d.]+) min \(walk +([\d.]+), travel +([\d.]+), kills +([\d.]+)\)', line)
        if m: mins[int(m.group(1))] = tuple(float(m.group(i)) for i in (3, 4, 5, 6))
    return mins
for ch in chars:
    A, B = levels('%s/%s.%s.log' % (out, a, ch)), levels('%s/%s.%s.log' % (out, b, ch))
    print('== %s: %s -> %s (minutes a level: total, of them travel; the difference, and its running sum in hours)' % (ch, a, b))
    run = 0.0
    for lv in sorted(set(A) & set(B)):
        d = B[lv][0] - A[lv][0]
        run += d
        mark = '  <--' if abs(d) >= 30 else ''
        print('  %2d  %6.0f (%4.0f)  %6.0f (%4.0f)  %+6.0f  %+6.1f h%s' % (lv, A[lv][0], A[lv][2], B[lv][0], B[lv][2], d, run / 60, mark))
