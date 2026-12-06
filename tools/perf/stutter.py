#!/usr/bin/env python3
"""Which of Waypath+'s functions made the stutters StutterAlert charged to it.

    python3 tools/perf/stutter.py "<WoW>/_forever_/WTF/Account/<ACCOUNT>/SavedVariables"

StutterAlert (another author's add-on, in the user's game) saves every felt hitch (a frame of 50 ms or more) in
StutterAlertDB.log: when, how long, the add-on the game's profiler charged, the events on that frame and the window
clicked just before. Waypath+ keeps its own calls of RG.PERF_SLOW_MS or more in WaypathDB.perfSlow (Core.lua,
RG.PerfWrap). Both have the time to the second, so each stutter is shown with the Waypath+ calls of that second and
the one before.

A stutter's events are only what the game sent on that frame: a timer (C_Timer.After) is no event. A tracker redraw
0.4 s after a quest log update shows as whatever other add-on's message came in on the same frame.
Both files are written on /reload or logout.
"""
import os
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'learn'))
from ingest import read_saved  # noqa: E402

ADDON = 'Waypath'


def when(t):
    return time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(t)) if t else '?'


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sv = sys.argv[1]
    sa_path, wp_path = os.path.join(sv, 'StutterAlert.lua'), os.path.join(sv, 'Waypath.lua')
    if not os.path.exists(sa_path):
        sys.exit(f'No {sa_path}: StutterAlert writes it on /reload or logout.')
    sa = read_saved(sa_path).get('StutterAlertDB') or {}
    wp = read_saved(wp_path).get('WaypathDB') or {} if os.path.exists(wp_path) else {}
    slow = wp.get('perfSlow') or []
    log = sa.get('log') or []

    ours = [r for r in log if isinstance(r, dict) and r.get('culprit') == ADDON]
    print(f'StutterAlert log: {len(log)} stutters, {len(ours)} charged to Waypath+.')
    agg = (sa.get('aggregates') or {}).get(ADDON) or {}
    over = agg.get('peakOver')
    if over:
        print('Profiler (session of the worst one): frames over 50 / 100 / 500 / 1000 ms: '
              + ' / '.join(str(x) for x in over))
    print(f'Waypath+ slow calls kept: {len(slow)}\n')

    used = set()
    for r in ours:
        t = r.get('t') or 0
        ctx = r.get('ctx') or {}
        ev = r.get('ev') or {}
        evs = ', '.join(f"{e.get('name')} x{e.get('n')}" for e in ev.get('list') or [])
        pre = ', '.join(sorted((ev.get('prefixes') or {}).keys()))
        print(f"{when(t)}  {r.get('ms')} ms frame, Waypath+ {r.get('culpritMs')} ms  ({r.get('culpritVer')})")
        print(f"   where: {ctx.get('zone')}, {r.get('ctxKey')}, combat={ctx.get('inCombat')}, moving={ctx.get('moving')}, "
              f"group={ctx.get('groupSize')}, fps={ctx.get('fps')}")
        if evs:
            print(f'   events on that frame: {evs}' + (f' (add-on message prefixes: {pre})' if pre else ''))
        if ev.get('clicked'):
            print(f"   clicked just before: {ev['clicked']}")
        near = [(i, s) for i, s in enumerate(slow) if isinstance(s, dict) and t - 2 <= (s.get('t') or 0) <= t + 1]
        if near:
            for i, s in near:
                used.add(i)
                print(f"   Waypath+ call: {s.get('n')}  {s.get('ms')} ms  at {when(s.get('t'))}")
        else:
            print('   no Waypath+ call of that second was kept: not one RG.PerfWrap covers, or before this logging')
        print()

    rest = [s for i, s in enumerate(slow) if i not in used and isinstance(s, dict)]
    if rest:
        print('Other slow Waypath+ calls (no stutter of StutterAlert\'s at that time, or before its log):')
        for s in rest:
            print(f"   {when(s.get('t'))}  {s.get('n'):<26} {s.get('ms')} ms  ({s.get('v')})")
        by = {}
        for s in slow:
            if isinstance(s, dict):
                b = by.setdefault(s.get('n'), [0, 0.0, 0.0])
                b[0] += 1
                b[1] += s.get('ms') or 0
                b[2] = max(b[2], s.get('ms') or 0)
        print('\nBy function: count, total ms, worst ms')
        for n, (c, tot, worst) in sorted(by.items(), key=lambda x: -x[1][1]):
            print(f'   {n:<26} {c:>3}  {tot:>8.0f}  {worst:>6.0f}')


if __name__ == '__main__':
    main()
