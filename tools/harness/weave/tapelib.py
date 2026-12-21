"""What the tape tools share (zones.py): a tape read into turns, the bot's travel model and the clock's formulas in
Python, on the tape's own numbers (tools/harness/README.md, "The tape"; world.lua and travel.lua are the originals)."""
import math, collections, bisect

WORKOPS = ('work', 'dungeon', 'farm', 'buy', 'fill', 'grind', 'xp')

def ints(s): return [int(v) for v in s.split(',') if v]


class Tape:
    """blocks: one for each turn (a T line and the lines before it). A block's fields:
    lines, T, level, key, act, id, name, zone, secs, moved, far, xp, entry, exit, inner (the places gone to after the
    first), acc / hin / wrk / ab / prog / done (quest ids), talk (it only takes or hands in), dungeon,
    pools ([(spawns, kills, [(mob level, rank, kills)])]: the camps fought, from the k lines)"""

    def __init__(self, path):
        self.path = path
        self.M, self.XPMAX, self.FL, self.RIDES, self.Q, self.WHO = {}, [], [], [], {}, []
        self.HUBS = []   # (the capitals a teleport goes between: P lines, travel.lua T.HUBS)
        self.head, self.blocks, self.tail = [], [], []
        cur = []
        for line in open(path, encoding='utf-8', errors='replace'):
            line = line.rstrip('\n')
            if not line: continue
            f = line.split('\t')
            op = f[0]
            if op in ('C', 'M', 'X', 'F', 'R', 'P', 'Q'): self.head.append(line)
            if op == 'P': self.HUBS.append((int(f[1]), float(f[2]), float(f[3])))
            if op == 'M': self.M[f[1]] = float(f[2])
            elif op == 'X': self.XPMAX = [int(v) for v in f[1].split(',')]
            elif op == 'F': self.FL.append((int(f[2]), float(f[3]), float(f[4]), f[1]))
            elif op == 'R': self.RIDES.append(((int(f[1]), float(f[2]), float(f[3])), (int(f[4]), float(f[5]), float(f[6]))))
            elif op == 'Q':
                self.Q[int(f[1])] = dict(r=int(f[2]), l=int(f[3]), pg=ints(f[4]), ps=ints(f[5]), x=ints(f[6]), nx=int(f[7]), cq=f[8] == '1',
                                         dq=f[9] == '1', n=f[10], xp=int(f[11]) if len(f) > 11 else -1)
            elif op == 'C': self.WHO = f[1:]
            elif op == 'T':
                b = dict(lines=cur, T=line, level=int(f[1]), key=f[2], act=f[3], id=int(f[4]), name=f[5], zone=f[6], secs=float(f[7]), moved=float(f[8]),
                         far=float(f[9]), xp=int(f[10]), exit=(int(f[11]), float(f[12]), float(f[13])), acc=[], hin=[], wrk=[], ab=[], prog=[], done=[],
                         pools=[], other=0.0, n=len(self.blocks), dungeon=False, wasted=0.0)
                gos, anchor = [], False
                for l in cur:
                    g = l.split('\t')
                    if g[0] == 'go':
                        if len(g) >= 7: gos.append((int(g[4]), float(g[5]), float(g[6])))
                    elif g[0] == 'accept': b['acc'].append(int(g[1]))
                    elif g[0] == 'handin': b['hin'].append(int(g[1]))
                    elif g[0] == 'abandon': b['ab'].append(int(g[1]))
                    elif g[0] == 'prog': b['prog'].append(int(g[1]))
                    elif g[0] == 'done': b['done'].append(int(g[1]))
                    elif g[0] == 'work': b['wrk'].append(int(g[1])); anchor = True
                    elif g[0] == 'k':
                        mobs = [(float(m.split(':')[0]), int(m.split(':')[1]), int(m.split(':')[2])) for m in g[3].split(';') if m]
                        b['pools'].append((int(g[1]), int(g[2]), mobs))
                    elif g[0] == 'o': b['other'] += float(g[1])
                    elif g[0] == 'wait' and len(g) > 2 and g[2] == 'wasted': b['wasted'] += float(g[1])
                    elif g[0] == 'dungeon': b['wrk'] += ints(g[3] if len(g) > 3 else ''); anchor = True; b['dungeon'] = True
                    elif g[0] in WORKOPS: anchor = True
                b['entry'] = gos[0] if gos else b['exit']
                b['inner'] = gos[1:] + [b['exit']] if len(gos) > 1 else []
                b['talk'] = (not anchor) and bool(b['acc'] or b['hin']) and not b['ab']
                self.blocks.append(b); cur = []
            elif op not in ('C', 'M', 'X', 'F', 'R', 'Q'): cur.append(line)
        self.tail = cur
        if not self.blocks: raise SystemExit('no turns on this tape (made with an older run.lua?)')
        self.LEVEL_XP = [0]   # LEVEL_XP[i]: the XP in all at which you're level i + 1
        for need in self.XPMAX: self.LEVEL_XP.append(self.LEVEL_XP[-1] + need)
        self.XP60 = self.LEVEL_XP[59]
        self.clock = Clock(self.M)
        self.travel = Travel(self)

    def level_of(self, xp): return min(60, bisect.bisect_right(self.LEVEL_XP, xp))

    def write(self, out, order):
        with open(out, 'w', encoding='utf-8') as fh:
            for l in self.head: fh.write(l + '\n')
            for bi in order:
                b = self.blocks[bi]
                for l in b['lines']: fh.write(l + '\n')
                fh.write(b['T'] + '\n')
            for l in self.tail: fh.write(l + '\n')


class Clock:
    """world.lua's formulas: what a kill takes and gives at a level, what a quest gives"""
    ABOVE = (1.15, 1.35, 1.7, 2.2, 3, 4.5, 7, 10)

    def __init__(self, M):
        self.kill, self.perLevel = M.get('kill', 12), M.get('killPerLevel', 0.5)
        self.below, self.belowMin, self.elite = M.get('below', 0.07), M.get('belowMin', 0.6), M.get('elite', 3.5)
        self.respawn, self.tooHigh, self.eliteUnder = M.get('respawn', 300), M.get('tooHigh', 5), M.get('eliteUnder', 3)

    def kill_secs(self, mlvl, plvl, rank):
        d = math.floor(mlvl - plvl + 0.5)
        t = self.kill + self.perLevel * plvl
        if d > 0: t *= self.ABOVE[min(d, len(self.ABOVE)) - 1]
        elif d < 0: t *= max(self.belowMin, 1 + self.below * d)
        if rank in (1, 2, 3): t *= self.elite
        return t

    @staticmethod
    def grey(pl):
        if pl <= 5: return 0
        if pl <= 39: return pl - 5 - pl // 10
        return pl - 1 - pl // 5

    @staticmethod
    def zero_diff(pl):
        for top, v in ((7, 5), (9, 6), (11, 7), (15, 8), (19, 9), (29, 11), (39, 12), (44, 13), (49, 14), (54, 15), (59, 16)):
            if pl <= top: return v
        return 17

    def kill_xp(self, mlvl, plvl, rank):
        base = 45 + 5 * plvl
        if mlvl >= plvl: xp = base * (1 + 0.05 * min(mlvl - plvl, 4))
        elif mlvl > self.grey(plvl): xp = base * (1 - (plvl - mlvl) / self.zero_diff(plvl))
        else: xp = 0
        if rank in (1, 2, 3): xp *= 2
        return max(0, math.floor(xp + 0.5))

    @staticmethod
    def quest_xp(base, qlvl, plvl):
        diff = plvl - qlvl
        if diff <= 5: return base
        share = {6: 0.8, 7: 0.6, 8: 0.4, 9: 0.2}.get(diff, 0.1)
        return math.floor(base * share / 5 + 0.5) * 5

    def hard_level(self, mlvl, rank):
        """the level from which a player alone fights this mob (world.lua's camp)"""
        if rank in (1, 2, 3): return math.ceil(mlvl + self.eliteUnder)
        return math.floor(mlvl - self.tooHigh) + 1

    def pools_secs(self, pools, plvl):
        s = 0.0
        for spawns, n, mobs in pools:
            over = max(0, n - spawns) / n if n else 0.0
            floor_t = self.respawn / spawns if spawns else 0.0
            for mlvl, rank, killed in mobs:
                t = self.kill_secs(mlvl, plvl, rank)
                s += killed * ((1 - over) * t + over * max(t, floor_t))
        return s

    def pools_xp(self, pools, plvl):
        x = 0
        for spawns, n, mobs in pools:
            for mlvl, rank, killed in mobs: x += killed * self.kill_xp(mlvl, plvl, rank)
        return x


class Travel:
    """travel.lua on world yards: on foot or the mount, by the flight paths known, by zeppelin or boat"""
    LEARN, K_NEAR = 120.0, 5

    def __init__(self, tape):
        M = tape.M
        self.RUN, self.MOUNT, self.MOUNTLVL, self.PATHF = M.get('run', 7), M.get('mount', 11.2), M.get('mountLevel', 40), M.get('path', 1.15)
        self.FLY, self.FLYFIX, self.RIDE, self.FAR = M.get('fly', 28), M.get('flyFixed', 25), M.get('ride', 240), M.get('far', 600)
        self.FL, self.RIDES, self.HUBS, self.PORTAL = tape.FL, tape.RIDES, tape.HUBS, M.get('portal', 0)
        self.by_c = collections.defaultdict(list)
        for i, fp in enumerate(self.FL): self.by_c[fp[0]].append(i)
        self.HOP = {}
        for c, idx in self.by_c.items():
            for i in idx:
                for j in idx:
                    if i != j: self.HOP[(i, j)] = self.FLYFIX + math.hypot(self.FL[i][1] - self.FL[j][1], self.FL[i][2] - self.FL[j][2]) / self.FLY
        self.near_memo, self.memo, self.ksets, self.learn_memo = {}, {}, {}, {}

    @staticmethod
    def dist(a, b): return math.hypot(a[1] - b[1], a[2] - b[2])

    def near_fps(self, p):
        v = self.near_memo.get(p)
        if v is None:
            v = sorted((self.dist(p, self.FL[i]), i) for i in self.by_c.get(p[0], ()))
            self.near_memo[p] = v
        return v

    def kid(self, known):
        k = self.ksets.get(known)
        if k is None: k = len(self.ksets); self.ksets[known] = k
        return k

    def learn_at(self, p, known):
        key = (p, self.kid(known))
        v = self.learn_memo.get(key)
        if v is None:
            new = None
            for d, i in self.near_fps(p):
                if d > self.LEARN: break
                if i not in known:
                    new = new or set(known); new.add(i)
            v = frozenset(new) if new else known
            self.learn_memo[key] = v
        return v

    def overland(self, a, b, sp, known):
        d = self.dist(a, b)
        best = d * self.PATHF / sp
        if best < self.FLYFIX: return best
        na = [x for x in self.near_fps(a) if x[1] in known][:self.K_NEAR]
        nb = [x for x in self.near_fps(b) if x[1] in known][:self.K_NEAR]
        for da, i in na:
            ta = da * self.PATHF / sp
            if ta >= best: break
            for db, j in nb:
                if i == j: continue
                t = ta + db * self.PATHF / sp + self.HOP[(i, j)]
                if t < best: best = t
        return best

    def secs(self, a, b, lvl, known):
        if a == b: return 0.0
        sp = self.MOUNT if lvl >= self.MOUNTLVL else self.RUN
        key = (a, b, sp, self.kid(known))
        v = self.memo.get(key)
        if v is not None: return v
        v = self.direct(a, b, sp, known)
        # a teleport from one capital to another (travel.lua T.seconds): get into one, PORTAL seconds, out of another
        if self.HUBS and self.PORTAL > 0 and a[0] >= 0 and b[0] >= 0:
            for h1 in self.HUBS:
                t1 = self.direct(a, h1, sp, known)
                if t1 >= self.FAR or t1 + self.PORTAL >= v: continue
                for h2 in self.HUBS:
                    if h2 == h1: continue
                    t2 = self.direct(h2, b, sp, known)
                    if t2 < self.FAR and t1 + self.PORTAL + t2 < v: v = t1 + self.PORTAL + t2
        self.memo[key] = v
        return v

    def direct(self, a, b, sp, known):
        if a == b: return 0.0
        if a[0] < 0 or b[0] < 0: v = self.FAR
        elif a[0] == b[0]: v = self.overland(a, b, sp, known)
        else:
            v = None
            for e1, e2 in self.RIDES:
                for x, y in ((e1, e2), (e2, e1)):
                    if x[0] == a[0] and y[0] == b[0]:
                        t = self.overland(a, x, sp, known) + self.RIDE + self.overland(y, b, sp, known)
                        if v is None or t < v: v = t
            if v is None: v = self.FAR
        return v
