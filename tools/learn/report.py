#!/usr/bin/env python3
"""What the collected play logs say, as markdown (first version: numbers to look at, no route suggestions yet).

    python3 tools/learn/report.py DIR [--min-runs 20] [--out report.md]

DIR holds the runs ingest.py wrote. For the harness bot's runs use --min-runs 1 (one run is enough to see the
numbers, not to trust them). Quest and zone names come from Objectives.lua (needs lua5.1) and the harness's map
cache (tools/harness/.cache/UiMap.csv); without them the report shows IDs.

Sections:
  Runs            how many, by class, race, add-on version, server and guide mode
  Zones           time spent and levels gained per hour in each zone, deaths
  Quests          how long each quest takes (taken -> objectives done -> handed in), how often it's abandoned
  What comes next after handing in a quest, what players took next, where they don't agree
  Stalls          the longest gaps between two events (where players got stuck)
"""
import argparse
import collections
import csv
import glob
import json
import os
import statistics
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))

NAMES_LUA = r'''
local RG = {}
assert(loadfile(os.getenv("WP_ROOT") .. "/Objectives.lua"))("Waypath", RG)
for id, d in pairs(RG.QDATA) do if d.n then io.write(id, "\t", d.n, "\n") end end
'''


def quest_names():
    try:
        out = subprocess.run(['lua5.1', '-e', NAMES_LUA], capture_output=True, text=True, timeout=120,
                             env=dict(os.environ, WP_ROOT=ROOT))
    except (OSError, subprocess.TimeoutExpired):
        return {}
    names = {}
    for line in out.stdout.splitlines():
        q, _, n = line.partition('\t')
        if q.isdigit():
            names[int(q)] = n
    return names


def map_names():
    p = os.path.join(ROOT, 'tools', 'harness', '.cache', 'UiMap.csv')
    names = {}
    try:
        with open(p, encoding='utf-8') as f:
            for row in csv.DictReader(f):
                names[int(row['ID'])] = row['Name_lang']
    except (OSError, KeyError, ValueError):
        pass
    return names


def load(d):
    runs = []
    for p in sorted(glob.glob(os.path.join(d, '*.json'))):
        with open(p, encoding='utf-8') as f:
            runs.append(json.load(f))
    return runs


def sane(run):
    """Drop runs that can't be real: a turn-in before the accept, levels going down, impossible speed."""
    taken, last_level, t = set(), 0, 0
    first20 = None            # (seconds, level) at the first event from level 20 up: low levels really are quick
    for e in run['events']:
        t += e['dt']
        if first20 is None and (e['level'] or 0) >= 20:
            first20 = (t, e['level'])
        if e['kind'] == 'A':
            taken.add(e['quest'])
        if e['kind'] == 'T' and e['quest'] not in taken and run.get('lvl', 1) <= 1:
            return 'a quest handed in before it was taken'
        if e['level'] is not None:
            if e['level'] < last_level:
                return 'its level goes down'
            last_level = e['level']
    if first20:
        gained, secs = last_level - first20[1], t - first20[0]
        if gained >= 3 and secs > 0 and gained / (secs / 3600) > 2:
            return f'{gained} levels from level {first20[1]} in {secs / 3600:.1f} hours'
    return None


def mins(s):
    return f"{s / 60:.0f}m" if s < 3600 else f"{s / 3600:.1f}h"


def med(xs):
    return statistics.median(xs) if xs else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('dir')
    ap.add_argument('--min-runs', type=int, default=20)
    ap.add_argument('--out')
    a = ap.parse_args()
    runs, dropped = [], []
    for r in load(a.dir):
        why = sane(r) or (f"{r['gaps']} chunks missing in the middle" if r.get('gaps') else None)
        (dropped.append((r['id'], why)) if why else runs.append(r))
    qn, mn = quest_names(), map_names()

    def qname(q):
        return f"{qn.get(q, 'quest')} ({q})"

    def mname(m):
        return mn.get(m, f"map {m}") if m is not None else "instance"

    out = []
    w = out.append
    w("# Play log report\n")
    w(f"{len(runs)} runs ({len(dropped)} dropped as impossible). Numbers are shown from {a.min_runs} runs up.\n")
    for rid, why in dropped:
        w(f"- dropped {rid}: {why}")
    if dropped:
        w("")

    # ---- Runs
    w("## Runs\n")
    for label, key in (('Class', 'class'), ('Race', 'race'), ('Version', 'v'), ('Server', 'realm')):
        c = collections.Counter(str(r.get(key)) for r in runs)
        w(f"- {label}: " + ", ".join(f"{k} {n}" for k, n in c.most_common()))
    g = collections.Counter(e['guide'] for r in runs for e in r['events'] if e['kind'] in 'ACT')
    tot = sum(g.values()) or 1
    w("- Guide mode for quest events: " + ", ".join(
        f"{ {'R': 'route', 'Q': 'zone quests', 'L': 'quest log', '-': 'tracker hidden'}.get(k, k)} {100 * n // tot}%"
        for k, n in g.most_common()))
    w("")

    # ---- Zones: time in each map (time up to an event counts for the map of that event), levels gained
    zt = collections.defaultdict(list)       # map -> [seconds per run]
    zl = collections.defaultdict(list)       # map -> [levels gained per run]
    zd = collections.Counter()               # map -> deaths
    zruns = collections.Counter()
    for r in runs:
        secs, lv = collections.Counter(), collections.Counter()
        prev = None
        for e in r['events']:
            m = e['map']
            secs[m] += e['dt']
            if e['level'] is not None and e['xp'] is not None:
                p = e['level'] + e['xp'] / 100
                if prev is not None and p >= prev:
                    lv[m] += p - prev
                prev = p
            if e['kind'] == 'D':
                zd[m] += 1
        for m in secs:
            zt[m].append(secs[m])
            zl[m].append(lv[m])
            zruns[m] += 1
    w("## Zones\n")
    w("| Zone | Runs | Median time | Levels per hour | Deaths per run |")
    w("|---|---|---|---|---|")
    for m in sorted(zt, key=lambda m: -sum(zt[m])):
        if zruns[m] < a.min_runs:
            continue
        hours = sum(zt[m]) / 3600
        lph = sum(zl[m]) / hours if hours > 0 else 0
        w(f"| {mname(m)} | {zruns[m]} | {mins(med(zt[m]))} | {lph:.2f} | {zd[m] / zruns[m]:.1f} |")
    w("")

    # ---- Quests
    took = collections.defaultdict(list)     # quest -> [seconds taken -> done]
    hand = collections.defaultdict(list)     # quest -> [seconds taken -> handed in]
    acc, turned, aband = collections.Counter(), collections.Counter(), collections.Counter()
    nexts = collections.defaultdict(collections.Counter)   # quest -> Counter(next quest taken)
    stalls = []
    for r in runs:
        t, at, done_at, waiting = 0, {}, {}, None
        for e in r['events']:
            t += e['dt']
            q, k = e['quest'], e['kind']
            if e['dt'] >= 900:
                stalls.append((e['dt'], r['id'], e))
            if k == 'A':
                acc[q] += 1
                at[q] = t
                if waiting is not None:
                    nexts[waiting][q] += 1
                    waiting = None
            elif k == 'C' and q in at:
                took[q].append(t - at[q])
            elif k == 'T':
                turned[q] += 1
                if q in at:
                    hand[q].append(t - at.pop(q))
                waiting = q
            elif k == 'X':
                aband[q] += 1
                at.pop(q, None)
    w("## Quests\n")
    w("Slowest first. Time from taking the quest; \"done\" is when its objectives were complete.\n")
    w("| Quest | Taken | Handed in | Abandoned | Median to done | Median to hand-in |")
    w("|---|---|---|---|---|---|")
    for q in sorted(hand, key=lambda q: -med(hand[q])):
        if acc[q] < a.min_runs:
            continue
        w(f"| {qname(q)} | {acc[q]} | {turned[q]} | {aband[q]} | {mins(med(took[q]))} | {mins(med(hand[q]))} |")
    w("")
    ab = [q for q in aband if acc[q] >= a.min_runs and aband[q] / acc[q] >= 0.2]
    if ab:
        w("Abandoned by 20% or more: " + ", ".join(f"{qname(q)} {100 * aband[q] // acc[q]}%" for q in ab) + "\n")

    # ---- What comes next
    w("## What comes next\n")
    w("After handing in a quest, the next quest players took, where they don't all do the same.\n")
    any_next = False
    for q, c in sorted(nexts.items(), key=lambda kv: -sum(kv[1].values())):
        n = sum(c.values())
        if n < a.min_runs or len(c) < 2:
            continue
        any_next = True
        w(f"- {qname(q)}: " + ", ".join(f"{qname(x)} {100 * k // n}%" for x, k in c.most_common(4)))
    if not any_next:
        w("(nothing yet)")
    w("")

    # ---- Stalls
    w("## Stalls\n")
    w("The longest gaps between two events (15 minutes or more, time away not counted).\n")
    for dt, rid, e in sorted(stalls, key=lambda s: -s[0])[:20]:
        what = qname(e['quest']) if isinstance(e['quest'], int) else e['kind']
        w(f"- {mins(dt)} before {e['kind']} {what}, level {e['level']}, {mname(e['map'])} {e['x']},{e['y']} (run {rid})")
    if not stalls:
        w("(none)")

    text = "\n".join(out) + "\n"
    if a.out:
        with open(a.out, 'w', encoding='utf-8', newline='\n') as f:
            f.write(text)
        print(f"report written to {a.out}")
    else:
        sys.stdout.write(text)


if __name__ == '__main__':
    main()
