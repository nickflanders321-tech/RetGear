#!/usr/bin/env python3
"""Collect play logs (PlayLog.lua) from saved-variables files into one JSON file per run.

    python3 tools/learn/ingest.py WTF/Account/<ACCOUNT>/SavedVariables/Waypath.lua [more files] --out DIR

Each run becomes DIR/<runId>.json: { "id", "v", "race", "class", "fac", "lvl", "realm", "day", "played",
"events": [ { "kind", "quest", "dt", "level", "xp", "map", "x", "y", "guide" }, ... ] }; a quest's drop counts (kind I)
also have "item", "npc", "kills", "drops", "looted" (tools/learn/drops.py adds them up).
Running it again with newer saved variables only adds to what's there: a run keeps whichever copy has more
events. The harness bot's saved variables work too (run.lua --play --save-sv FILE).
See README.md in this folder for the design.
"""
import argparse
import json
import os
import re
import sys


# ---------------------------------------------------------------------------------------------------------------------
# A small reader for the Lua tables WoW writes into saved variables (strings, numbers, booleans, nil, tables)
# ---------------------------------------------------------------------------------------------------------------------
class LuaReader:
    TOKEN = re.compile(r'\s*(?:--[^\n]*\n\s*)*')
    ESC = {'n': '\n', 't': '\t', 'r': '\r', '\\': '\\', '"': '"', "'": "'", '\n': '\n', 'a': '\a', 'b': '\b',
           'f': '\f', 'v': '\v'}

    def __init__(self, text):
        self.s, self.i = text, 0

    def ws(self):
        m = self.TOKEN.match(self.s, self.i)
        self.i = m.end()

    def peek(self):
        self.ws()
        return self.s[self.i:self.i + 1]

    def expect(self, c):
        self.ws()
        if self.s[self.i:self.i + len(c)] != c:
            raise ValueError(f"expected {c!r} at {self.i}: {self.s[self.i:self.i + 40]!r}")
        self.i += len(c)

    def string(self):
        q = self.s[self.i]
        self.i += 1
        out = []
        while True:
            c = self.s[self.i]
            if c == q:
                self.i += 1
                return ''.join(out)
            if c == '\\':
                n = self.s[self.i + 1]
                if n.isdigit():
                    m = re.match(r'\d{1,3}', self.s[self.i + 1:])
                    out.append(chr(int(m.group())))
                    self.i += 1 + len(m.group())
                    continue
                out.append(self.ESC.get(n, n))
                self.i += 2
                continue
            out.append(c)
            self.i += 1

    def value(self):
        c = self.peek()
        if c in '"\'':
            return self.string()
        if c == '{':
            return self.table()
        m = re.compile(r'-?(?:0x[0-9a-fA-F]+|\d+\.?\d*(?:[eE][-+]?\d+)?|\.\d+)').match(self.s, self.i)
        if m:
            self.i = m.end()
            t = m.group()
            if t.lower().startswith(('0x', '-0x')):
                return int(t, 16)
            v = float(t)
            return int(v) if v.is_integer() and 'e' not in t.lower() and '.' not in t else v
        for word, v in (('true', True), ('false', False), ('nil', None)):
            if self.s.startswith(word, self.i):
                self.i += len(word)
                return v
        raise ValueError(f"can't read a value at {self.i}: {self.s[self.i:self.i + 40]!r}")

    def table(self):
        self.expect('{')
        arr, d, n = [], {}, 0
        while True:
            c = self.peek()
            if c == '}':
                self.i += 1
                break
            if c == '[':
                self.i += 1
                k = self.value()
                self.expect(']')
                self.expect('=')
                d[k] = self.value()
            else:
                m = re.compile(r'([A-Za-z_]\w*)\s*=(?!=)').match(self.s, self.i)
                if m:
                    self.i = m.end()
                    d[m.group(1)] = self.value()
                else:
                    n += 1
                    d[n] = self.value()
            if self.peek() in ',;':
                self.i += 1
        # a table whose keys are exactly 1..n is a list
        if d and all(isinstance(k, int) for k in d) and sorted(d) == list(range(1, len(d) + 1)):
            return [d[k] for k in range(1, len(d) + 1)]
        return d if d else arr

    def globals(self):
        out = {}
        while True:
            self.ws()
            if self.i >= len(self.s):
                return out
            m = re.compile(r'([A-Za-z_]\w*)\s*=').match(self.s, self.i)
            if not m:
                raise ValueError(f"expected NAME = at {self.i}: {self.s[self.i:self.i + 40]!r}")
            self.i = m.end()
            out[m.group(1)] = self.value()


def read_saved(path):
    with open(path, encoding='utf-8', errors='replace') as f:
        return LuaReader(f.read()).globals()


# ---------------------------------------------------------------------------------------------------------------------
FIELDS = ('kind', 'quest', 'dt', 'level', 'xp', 'map', 'x', 'y', 'guide')


def b36(s):
    return int(s, 36) if s else None


def parse_event(e):
    parts = e.split(',')
    f = (parts + [''] * 9)[:9]
    kind = f[0]
    out = {
        'kind': kind,
        'quest': f[1] if kind == 'V' else b36(f[1]),
        'dt': b36(f[2]) or 0,
        'level': int(f[3]) if f[3] else None,
        'xp': int(f[4]) if f[4] else None,
        'map': b36(f[5]),
        'x': int(f[6]) if f[6] else None,
        'y': int(f[7]) if f[7] else None,
        'guide': f[8] or None,
    }
    # a quest's drop counts (PlayLog.lua's I): item, creature, kills while the quest needed it, kills that dropped it, items
    if kind == 'I':
        d = (parts[9:] + [''] * 5)[:5]
        try:
            out.update(zip(('item', 'npc', 'kills', 'drops', 'looted'), (b36(x) or 0 for x in d)))
        except ValueError:
            out['kind'] = 'I?'   # (malformed: kept, never counted)
    return out


def carried_runs(learn):
    """Runs rebuilt from the chunks a copy carries for others or a collector kept (PlayShare.lua): chunk 0 is the header
    "H,version,race,class,faction,start level,server,day", chunk c holds events (c-1)*20+1 .. c*20."""
    for rid, chunks in (learn.get('carry') or {}).items():
        if not isinstance(rid, str):
            continue
        if isinstance(chunks, list):  # (chunks 1..n with no header: the reader made it a list)
            chunks = {i + 1: c for i, c in enumerate(chunks)}
        if not isinstance(chunks, dict):
            continue
        h = (chunks.get(0) or '').split(',')
        out = {'id': rid, 'v': None, 'race': None, 'class': None, 'fac': None, 'lvl': None, 'realm': None, 'day': None,
               'played': None, 'done': None}
        if len(h) >= 8 and h[0] == 'H':
            out.update({'v': h[1], 'race': h[2], 'class': h[3], 'fac': h[4], 'lvl': int(h[5]) if h[5].isdigit() else None,
                        'realm': ('server ' + h[6]) if h[6] else None, 'day': int(h[7]) if h[7].isdigit() else None})
        nums = sorted(c for c in chunks if isinstance(c, int) and c >= 1)
        events, gaps = [], 0
        for i, c in enumerate(nums):
            if c != (nums[i - 1] + 1 if i else 1):
                gaps += 1
            events += [parse_event(e) for e in str(chunks[c]).split(';') if e]
        out['events'], out['gaps'] = events, gaps
        out['carried'] = True
        yield out


def runs_in(saved):
    db = saved.get('WaypathDB') or {}
    learn = db.get('learn') or {}
    yield from carried_runs(learn)
    runs = learn.get('runs') or {}
    for rid, r in runs.items():
        if not isinstance(r, dict) or not isinstance(rid, str):
            continue
        ev = r.get('ev') or []
        if isinstance(ev, dict):  # (an empty or odd table)
            ev = [ev[k] for k in sorted(ev)]
        out = {k: r.get(k) for k in ('v', 'race', 'class', 'fac', 'lvl', 'realm', 'day', 'played', 'done')}
        out['id'] = rid
        out['events'] = [parse_event(e) for e in ev if isinstance(e, str)]
        yield out


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('saved', nargs='+', help='saved-variables files (Waypath.lua)')
    ap.add_argument('--out', required=True, help='folder for the runs (one JSON file each)')
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    new = grew = same = 0
    for path in a.saved:
        try:
            saved = read_saved(path)
        except (OSError, ValueError) as e:
            print(f"{path}: can't read it ({e})", file=sys.stderr)
            continue
        for run in runs_in(saved):
            dest = os.path.join(a.out, run['id'] + '.json')
            if os.path.exists(dest):
                with open(dest, encoding='utf-8') as f:
                    old = json.load(f)
                # (a run with chunks missing in the middle isn't better just for being longer)
                if (len(old.get('events', [])), -old.get('gaps', 0)) >= (len(run['events']), -run.get('gaps', 0)):
                    same += 1
                    continue
                grew += 1
            else:
                new += 1
            with open(dest, 'w', encoding='utf-8', newline='\n') as f:
                json.dump(run, f, separators=(',', ':'))
    print(f"{new} new runs, {grew} grew, {same} unchanged -> {a.out}")


if __name__ == '__main__':
    main()
