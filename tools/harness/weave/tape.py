"""A run's tape, put in a better order without the game: where could the same quests' hand-ins and pick-ups have been
done on the way, and how many hours is that? (tools/harness/README.md, "The tape")

  lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Orc --class MAGE --tape run.tape     # ~6 min: the guide plays
  python3 tools/harness/weave/tape.py run.tape --out woven.tape [--report 40] [--passes 6] [--gain 20]   # seconds to minutes
  lua5.1 tools/harness/run.lua --play --until-level 60 --race Orc --class MAGE --replay woven.tape        # ~5 s: the world's own clock

The tape is everything the bot did to the world, cut into turns (a T line ends each: one thing the guide had it do).
A turn that only talks (takes quests, hands quests in) is a "talk" turn; every other turn (work on an objective, a
dungeon, a step walked to) is an anchor. The anchors keep their order: what a kill takes and gives depends on the level
and on what else is in the log, and only the world knows that. The talk turns are moved, alone or as a stop (talk
turns one after another at one place), to where getting to them costs least, as long as the game would allow it:

  - a quest is taken before it is worked on or handed in, at its level or above, after the quests it needs
  - it is handed in after its last work, and before a quest that needs it is taken
  - it is in the log for every turn that moved it on (a kill counts for every quest that wants the mob; the tape
    says which turns did: its "prog" and "done" lines)
  - a work turn is at the level it was done at (hand-ins moved later take their XP along), a quest taken at its level,
    a hand-in isn't moved to where the quest has gone grey, and the log never holds more than --log quests (38)

Getting from one place to the next is the bot's own model (travel.lua) on the tape's numbers: on foot or the mount,
by the flight paths walked up to so far, by zeppelin or boat. What a turn takes once there, and its XP, are taken as
on the tape. So the hours it prints are an estimate: the replay is the measure."""
import sys, math, collections

args = sys.argv[1:]
def opt(name, default):
    if name in args:
        i = args.index(name); v = args[i + 1]; del args[i:i + 2]; return type(default)(v)
    return default
OUT, REPORT, PASSES, GAIN, MAXLOG, STOP_YD = opt('--out', ''), opt('--report', 30), opt('--passes', 6), opt('--gain', 20.0), opt('--log', 38), opt('--stop', 400.0)
SPARE = opt('--spare', 0.08)   # a turn that comes with less XP than on the tape must be this far into its level (a part of the level)
ERRANDS = opt('--errands', 0)   # minutes: a stay in a zone with at most this much to do there moves whole, its work turns too (0: only talk turns move)
FLOOR = opt('--floor', 0)       # 1: only say how little getting there the tape's places need at the very least, and stop
BUILD = opt('--build', 0)       # 1: the order is built from nothing first: always to where the most XP an hour is to be had now (and --errands is on)
HOP_SECS = opt('--hop', 120.0)   # ...--build 3: up to this many seconds away the nearest thing wins
CELL = opt('--cell', 700.0)      # ...in squares of this many yards
EARLY = opt('--early', 0)        # ...a work turn may come this many levels before the level it was done at
ACC_EARLY = opt('--acc-early', 2)   # ...a quest is taken at most this many levels before it was
CREDIT = opt('--credit', 0.3)    # ...taking a quest counts for this share of the XP its turns give
SEG = opt('--seg', 14)           # ...and at most this many turns
OVER = opt('--over', 3)          # a work turn moved comes at most this many levels over the level it was done at
if not args: sys.exit(__doc__)
path = args[0]

def ints(s): return [int(v) for v in s.split(',') if v]

# ---------------------------------------------------------------------------------------------------------------------
# the tape
M, XPMAX, FL, RIDES, Q, WHO = {}, [], [], [], {}, []
HUBS = []   # (the capitals a teleport goes between: P lines, travel.lua T.HUBS)
blocks, cur, tail = [], [], []
WORKOPS = ('work', 'dungeon', 'farm', 'buy', 'fill', 'grind', 'xp')
for line in open(path, encoding='utf-8', errors='replace'):
    line = line.rstrip('\n')
    if not line: continue
    f = line.split('\t')
    op = f[0]
    if op == 'M': M[f[1]] = float(f[2])
    elif op == 'X': XPMAX = [int(v) for v in f[1].split(',')]
    elif op == 'F': FL.append((int(f[2]), float(f[3]), float(f[4]), f[1]))
    elif op == 'P': HUBS.append((int(f[1]), float(f[2]), float(f[3])))
    elif op == 'R': RIDES.append(((int(f[1]), float(f[2]), float(f[3])), (int(f[4]), float(f[5]), float(f[6]))))
    elif op == 'Q': Q[int(f[1])] = dict(r=int(f[2]), l=int(f[3]), pg=ints(f[4]), ps=ints(f[5]), x=ints(f[6]), nx=int(f[7]), cq=f[8] == '1', dq=f[9] == '1', n=f[10])
    elif op == 'C': WHO = f[1:]
    elif op == 'T':
        b = dict(lines=cur, T=line, level=int(f[1]), key=f[2], act=f[3], id=int(f[4]), name=f[5], zone=f[6], secs=float(f[7]), moved=float(f[8]),
                 xp=int(f[10]), exit=(int(f[11]), float(f[12]), float(f[13])), acc=[], hin=[], wrk=[], ab=[], prog=[], done=[], n=len(blocks))
        gos = []
        anchor = False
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
            elif g[0] == 'dungeon': b['wrk'] += ints(g[3] if len(g) > 3 else ''); anchor = True; b['dungeon'] = True
            elif g[0] in WORKOPS: anchor = True
        b['entry'] = gos[0] if gos else b['exit']
        b['inner'] = gos[1:] + [b['exit']] if len(gos) > 1 else []
        b['talk'] = (not anchor) and bool(b['acc'] or b['hin']) and not b['ab']
        blocks.append(b); cur = []
    else: cur.append(line)
tail = cur
if not blocks: sys.exit('no turns on this tape (made with an older run.lua?)')
N = len(blocks)

import bisect
LEVEL_AT = [0]   # LEVEL_AT[i]: the XP in all at which you're level i + 1
START_XP = 0
def level_of(xp):
    if len(LEVEL_AT) == 1:
        for need in XPMAX: LEVEL_AT.append(LEVEL_AT[-1] + need)
    return min(60, bisect.bisect_right(LEVEL_AT, xp))

# ---------------------------------------------------------------------------------------------------------------------
# getting around (travel.lua, on world yards)
RUN, MOUNT, MOUNTLVL, PATHF, FLY, FLYFIX, RIDE, FAR = M.get('run', 7), M.get('mount', 11.2), M.get('mountLevel', 40), M.get('path', 1.15), M.get('fly', 28), M.get('flyFixed', 25), M.get('ride', 240), M.get('far', 600)
PORTAL = M.get('portal', 0)
LEARN = 120.0
def dist(a, b): return math.hypot(a[1] - b[1], a[2] - b[2])
FP_BY_C = collections.defaultdict(list)
for i, fp in enumerate(FL): FP_BY_C[fp[0]].append(i)
HOP = {}
for c, idx in FP_BY_C.items():
    for i in idx:
        for j in idx:
            if i != j: HOP[(i, j)] = FLYFIX + dist(FL[i], FL[j]) / FLY
near_memo = {}
def near_fps(p):
    """the flight masters of p's continent, nearest first: (yards, index)"""
    v = near_memo.get(p)
    if v is None:
        v = sorted((dist(p, FL[i]), i) for i in FP_BY_C.get(p[0], ()))
        near_memo[p] = v
    return v
K_NEAR = 5
memo = {}
def overland(a, b, sp, known):
    """seconds on one continent, with the flight paths in `known` (a frozenset of indexes; its id is part of the memo key)"""
    d = dist(a, b)
    best = d * PATHF / sp
    na = [x for x in near_fps(a) if x[1] in known][:K_NEAR]
    nb = [x for x in near_fps(b) if x[1] in known][:K_NEAR]
    for da, i in na:
        ta = da * PATHF / sp
        if ta >= best: break
        for db, j in nb:
            if i == j: continue
            t = ta + db * PATHF / sp + HOP[(i, j)]
            if t < best: best = t
    return best
def travel(a, b, lvl, known, kid):
    if a == b: return 0.0
    sp = MOUNT if lvl >= MOUNTLVL else RUN
    key = (a, b, sp, kid)
    v = memo.get(key)
    if v is not None: return v
    v = direct(a, b, sp, known)
    # a teleport from one capital to another (travel.lua T.seconds): get into one, PORTAL seconds, out of another
    if HUBS and PORTAL > 0 and a[0] >= 0 and b[0] >= 0:
        for h1 in HUBS:
            t1 = direct(a, h1, sp, known)
            if t1 >= FAR or t1 + PORTAL >= v: continue
            for h2 in HUBS:
                if h2 == h1: continue
                t2 = direct(h2, b, sp, known)
                if t2 < FAR and t1 + PORTAL + t2 < v: v = t1 + PORTAL + t2
    memo[key] = v
    return v
def direct(a, b, sp, known):
    if a == b: return 0.0
    if a[0] < 0 or b[0] < 0: return FAR
    if a[0] == b[0]: return overland(a, b, sp, known)
    v = None
    for e1, e2 in RIDES:
        for x, y in ((e1, e2), (e2, e1)):
            if x[0] == a[0] and y[0] == b[0]:
                t = overland(a, x, sp, known) + RIDE + overland(y, b, sp, known)
                if v is None or t < v: v = t
    return FAR if v is None else v

# ---------------------------------------------------------------------------------------------------------------------
# a sequence, weighed: the seconds getting from turn to turn, and what each turn finds (level, flight paths, log)
def learn_at(p, known):
    new = None
    for d, i in near_fps(p):
        if d > LEARN: break
        if i not in known:
            new = new or set(known); new.add(i)
    return frozenset(new) if new else known
KSETS = {}
def kid_of(known):
    k = KSETS.get(known)
    if k is None: k = len(KSETS); KSETS[known] = k
    return k

def simulate(order, detail=False):
    pos = blocks[order[0]]['entry']
    known = frozenset()
    xp, t_travel, t_all, log = START_XP, 0.0, 0.0, 0
    st = []   # per position: (level before, known before, kid, log before, pos before, xp before)
    for bi in order:
        b = blocks[bi]
        lvl = level_of(xp)
        kid = kid_of(known)
        st.append((lvl, known, kid, log, pos, xp))
        tr = travel(pos, b['entry'], lvl, known, kid)
        p = b['entry']
        known2 = learn_at(p, known)
        for q in b['inner']:
            tr += travel(p, q, lvl, known2, kid_of(known2)); p = q
            known2 = learn_at(p, known2)
        known = learn_at(b['exit'], known2)
        pos = b['exit']
        t_travel += tr
        t_all += tr + max(0.0, b['secs'] - b['moved'])
        xp += b['xp']
        log += len(b['acc']) - len(b['hin']) - len(b['ab'])
    return t_all, t_travel, st

# ---------------------------------------------------------------------------------------------------------------------
# what the game allows: checked on a whole sequence
orig_level = [b['level'] for b in blocks]
followers = collections.defaultdict(set)   # quest -> the quests on the tape that need it
for q, d in Q.items():
    for p in d['pg'] + d['ps']: followers[p].add(q)

def index_maps(order):
    acc, hin, first_w, last_w = {}, {}, {}, {}
    for p, bi in enumerate(order):
        b = blocks[bi]
        for q in b['acc']: acc.setdefault(q, p)
        for q in b['hin']: hin[q] = p
        for q in b['wrk']:
            first_w.setdefault(q, p); last_w[q] = p
    return acc, hin, first_w, last_w

# the order things came in on the tape, kept where the game needs it: (earlier turn, later turn) pairs by block index
must = collections.defaultdict(set)    # block -> blocks that must come after it
acc0, hin0, fw0, lw0 = index_maps(list(range(N)))
def before(a, b):
    if a != b: must[a].add(b)
# Each quest's own story on the tape, in order: taken, worked on or moved on, finished, dropped (the bot gives up on
# a quest and takes it again levels later), handed in. A turn that takes it, drops it or hands it in keeps its place
# among all the quest's turns: it is in the log for every turn that worked on it or moved it on (a kill counts for
# every quest that wants the mob), handed in after the last of them, and taken again only after it was dropped.
story = collections.defaultdict(list)   # quest -> [(block, changes the log?)]
for bi, b in enumerate(blocks):
    for q in set(b['acc'] + b['hin'] + b['ab']): story[q].append((bi, True))
    for q in set(b['wrk'] + b['prog'] + b['done']):
        if not (story[q] and story[q][-1][0] == bi): story[q].append((bi, False))
for q, ev in story.items():
    last_change = None
    since = []          # the turns that only worked on it since the last change
    for bi, change in ev:
        if change:
            if last_change is not None: before(last_change, bi)
            for w in since: before(w, bi)
            last_change, since = bi, []
        else:
            if last_change is not None: before(last_change, bi)
            since.append(bi)
# handed in before what needs it is taken (the ones that were, on the tape)
for q, h in hin0.items():
    for fq in followers.get(q, ()):
        fa = acc0.get(fq)
        if fa is not None and h < fa: before(h, fa)
# the anchors keep their order (--errands: not theirs; each keeps its level, valid(), and its quests' stories)
prev_anchor = None
for bi, b in enumerate(blocks):
    if not b['talk'] and not ERRANDS and not BUILD:
        if prev_anchor is not None: before(prev_anchor, bi)
        prev_anchor = bi
pred = collections.defaultdict(set)
for a, bs in must.items():
    for b in bs: pred[b].add(a)

LEVEL_XP = [0]
for need in XPMAX: LEVEL_XP.append(LEVEL_XP[-1] + need)   # XP to be level i+1 is LEVEL_XP[i]
def valid(order, st, why=False):
    """the level and log rules, on a weighed sequence"""
    for p, bi in enumerate(order):
        b = blocks[bi]
        lvl, _, _, log, _, _ = st[p]
        if log + len(b['acc']) > MAXLOG and b['acc']: return (False, 'log full at %d' % p) if why else False
        xp = st[p][5]
        # (at the level it was done at, or the quest's own to take it, with a little to spare when it comes with less
        # XP than on the tape: the world's XP won't be the tape's to the point, and a level short is a mob too many
        # levels above you, or a giver who won't give)
        if not b['talk'] and lvl > orig_level[bi] + OVER: return (False, 'work far over its level at %d' % p) if why else False
        if xp < orig_xp[bi]:
            L = orig_level[bi]
            if not b['talk'] and L > 1 and L <= 60 and xp < LEVEL_XP[L - 1] + SPARE * XPMAX[min(L, 59) - 1]:
                return (False, 'work under its level at %d' % p) if why else False
            for q in b['acc']:
                d = Q.get(q)
                if d and d['r'] > 1 and xp < LEVEL_XP[d['r'] - 1] + SPARE * XPMAX[min(d['r'], 59) - 1]: return (False, 'accept under its level') if why else False
        for q in b['hin']:
            d = Q.get(q)
            if d and d['l'] > 0 and lvl > d['l'] + 5 and lvl > orig_level[bi]: return (False, 'handed in grey') if why else False
    return (True, '') if why else True

# ---------------------------------------------------------------------------------------------------------------------
# the search: a stop (talk turns one after another at one place) or one talk turn, moved to where it costs least
order = list(range(N))
base_all, base_travel, st = simulate(order)
orig_xp = [x[5] for x in st]
print('%s: %d turns (%d talk, %d anchors), %s' % (path.split('/')[-1], N, sum(1 for b in blocks if b['talk']), sum(1 for b in blocks if not b['talk']), ' '.join(WHO)))
tape_all, tape_moved = sum(b['secs'] for b in blocks), sum(b['moved'] for b in blocks)
print('on the tape: %.1f h, %.1f h of it getting there. By this model, the same order: %.1f h, %.1f h getting there' % (tape_all / 3600, tape_moved / 3600, base_all / 3600, base_travel / 3600))

# --floor: every place of the tape joined by the shortest net of legs (a spanning tree, with every flight path known and
# each leg at the speed of the later of its two levels): no order can visit them all for less. What the tape spends
# above it goes on coming back: to a zone again at a later level, to a giver for the next quest of a chain.
if FLOOR:
    allfp = frozenset(range(len(FL))); akid = kid_of(allfp)
    pts = {}
    for b in blocks:
        for p in (b['entry'], b['exit']):
            k = (p[0], round(p[1] / 40), round(p[2] / 40))
            if k not in pts or b['level'] < pts[k][1]: pts[k] = (p, b['level'])
    P = list(pts.values())
    n = len(P)
    INF = float('inf')
    best = [INF] * n; used = [False] * n; best[0] = 0.0; total = 0.0
    for _ in range(n):
        i = min((k for k in range(n) if not used[k]), key=lambda k: best[k])
        used[i] = True; total += best[i]
        for k in range(n):
            if not used[k]:
                w = travel(P[i][0], P[k][0], max(P[i][1], P[k][1]), allfp, akid)
                if w < best[k]: best[k] = w
    print('the floor: %d places, %.1f h to join them all once; the tape spends %.1f h getting there' % (n, total / 3600, tape_moved / 3600))
    sys.exit(0)

def stops_of(order):
    """runs of talk turns one after another, each within STOP_YD of the one before: (first position, last position)"""
    out, p = [], 0
    while p < len(order):
        if blocks[order[p]]['talk']:
            q = p
            while q + 1 < len(order) and blocks[order[q + 1]]['talk'] and blocks[order[q + 1]]['entry'][0] == blocks[order[q]]['exit'][0] \
                    and dist(blocks[order[q + 1]]['entry'], blocks[order[q]]['exit']) <= STOP_YD: q += 1
            out.append((p, q)); p = q + 1
        else: p += 1
    return out

def stays_of(order):
    """--errands: runs of turns in one zone, short enough to be an errand: (first position, last position)"""
    out, p = [], 0
    while p < len(order):
        z, q = blocks[order[p]]['zone'], p
        while q + 1 < len(order) and blocks[order[q + 1]]['zone'] == z: q += 1
        if q - p + 1 <= SEG and any(not blocks[order[k]]['talk'] for k in range(p, q + 1))                 and sum(max(0.0, blocks[order[k]]['secs'] - blocks[order[k]]['moved']) for k in range(p, q + 1)) <= ERRANDS * 60:
            out.append((p, q))
        p = q + 1
    return out

def window(order, posn, seg):
    """the positions a segment (a list of block indexes, in order) may be put before: lo..hi in the order without it"""
    inside = set(seg)
    lo, hi = 0, len(order) - len(seg)
    rest_pos = {}
    k = 0
    for bi in order:
        if bi not in inside: rest_pos[bi] = k; k += 1
    for bi in seg:
        for a in pred.get(bi, ()):
            if a not in inside: lo = max(lo, rest_pos[a] + 1)
        for b in must.get(bi, ()):
            if b not in inside: hi = min(hi, rest_pos[b])
    return lo, hi

def leg(order, st, at, n_seg, k, seg_entry, seg_exit):
    """what putting the segment (now at position `at`, n_seg turns long) before position k of the order without it adds:
    there and on, less the leg it breaks. The level and flight paths are the ones the order as it is finds there."""
    j = k if k < at else k + n_seg           # the turn it would come before, in the order as it is
    if k == at: j = at + n_seg
    if j < len(order):
        lvl, known, kid = st[j][0], st[j][1], st[j][2]
        nxt = blocks[order[j]]['entry']
    else:
        lvl, known, kid = st[-1][0], st[-1][1], st[-1][2]
        nxt = None
    # where you'd be coming from: the turn before j that isn't the segment's own
    i = (at - 1) if (at <= j - 1 < at + n_seg) else j - 1
    if j >= len(order) and at + n_seg == len(order): i = at - 1
    pos = blocks[order[i]]['exit'] if i >= 0 else seg_entry
    add = travel(pos, seg_entry, lvl, known, kid)
    if nxt is not None: add += travel(seg_exit, nxt, lvl, known, kid) - travel(pos, nxt, lvl, known, kid)
    return add

# ---------------------------------------------------------------------------------------------------------------------
# --build: the order from nothing. At every turn: of everything the game would allow now (what it needs is done, the
# level is there, the log has room), go to the square of the world where the XP to be had for the time it takes, the
# way there included, is highest, and do the nearest thing in it. What has been left behind three levels comes first.
def build():
    need = {bi: len(pred.get(bi, ())) for bi in range(N)}
    avail = set(bi for bi in range(N) if need[bi] == 0)
    credit = collections.Counter()   # what taking a quest is worth: a share of the XP of the turns of its story
    for q, ev in story.items():
        tot = sum(blocks[bi]['xp'] for bi, _ in ev)
        for bi, change in ev:
            if q in blocks[bi]['acc']: credit[bi] += CREDIT * tot
    def cell(p): return (p[0], int(p[1] // CELL), int(p[2] // CELL))
    pos, xp, known, log = blocks[0]['entry'], START_XP, frozenset(), 0
    out, forced = [], 0
    while avail:
        lvl = level_of(xp)
        kid = kid_of(known)
        cands = []
        for bi in avail:
            b = blocks[bi]
            if b['acc'] and log + len(b['acc']) > MAXLOG: continue
            L = orig_level[bi]
            if not b['talk']:
                if lvl < L - EARLY: continue
            elif b['acc']:
                r = max([Q[q]['r'] for q in b['acc'] if q in Q] or [1])
                if lvl < max(r, L - ACC_EARLY) or (r > 1 and xp < LEVEL_XP[r - 1] + SPARE * XPMAX[min(r, 59) - 1] and xp < orig_xp[bi]): continue
            cands.append(bi)
        if not cands:
            # (nothing the level allows: the one that asks least of it, and the model is a level short there)
            bi = min(avail, key=lambda x: (orig_level[x], x)); forced += 1
        else:
            urgent = [bi for bi in cands if lvl >= orig_level[bi] + OVER]
            pool = urgent or cands
            V, T = collections.Counter(), collections.Counter()
            for bi in pool:
                b = blocks[bi]; c = cell(b['entry'])
                V[c] += b['xp'] + credit[bi] + 1
                T[c] += max(0.0, b['secs'] - b['moved']) + 45
            best, bi = None, None
            for x in pool:
                b = blocks[x]; c = cell(b['entry'])
                tr = travel(pos, b['entry'], lvl, known, kid)
                rate = V[c] / (tr + T[c])
                # (--build 2: simply the nearest thing the game allows; --build 3: the nearest, but a place further than
                # FAR_YD seconds away is weighed by what its square has)
                key = (-rate, tr, x) if BUILD == 1 else (tr, x) if BUILD == 2 or tr <= HOP_SECS else (HOP_SECS + (tr + T[c]) / max(V[c], 1.0) * 1000.0, tr, x)
                if best is None or key < best: best, bi = key, x
        b = blocks[bi]
        out.append(bi); avail.discard(bi)
        known = learn_at(b['exit'], learn_at(b['entry'], known))
        pos = b['exit']; xp += b['xp']; log += len(b['acc']) - len(b['hin']) - len(b['ab'])
        for nb in must.get(bi, ()):
            need[nb] -= 1
            if need[nb] == 0: avail.add(nb)
    if len(out) != N: sys.exit('the order could not be built: %d of %d turns (a loop in what needs what?)' % (len(out), N))
    return out, forced

if BUILD:
    ERRANDS = ERRANDS or 20
    order, forced = build()
    b_all, b_tr, st = simulate(order)
    ok, why = valid(order, st, True)
    print('built from nothing: %.1f h by this model, %.1f h getting there (%d turns the level was short for)%s' % (b_all / 3600, b_tr / 3600, forced, '' if ok else '  not valid: ' + why))
    base_all = b_all

moves = []
cur_all = base_all
LOOSE = BUILD   # (a built order isn't held to the tape's levels turn by turn: the replay says what it's worth)
for pas in range(PASSES):
    improved = 0
    tried = set()
    while True:
        segs = stops_of(order)
        cands = []
        for a, z in segs:
            if z > a: cands.append(tuple(order[a:z + 1]))
            for p in range(a, z + 1): cands.append((order[p],))
        if ERRANDS:
            for a, z in stays_of(order): cands.append(tuple(order[a:z + 1]))
        cands = [c for c in cands if c not in tried]
        if not cands: break
        did = False
        for seg in cands:
            tried.add(seg)
            posn = {bi: p for p, bi in enumerate(order)}
            if any(posn[seg[i + 1]] != posn[seg[i]] + 1 for i in range(len(seg) - 1)): continue   # (moved apart since)
            at = posn[seg[0]]
            rest = order[:at] + order[at + len(seg):]
            lo, hi = window(order, posn, seg)
            if hi < lo: continue
            ent, ext = blocks[seg[0]]['entry'], blocks[seg[-1]]['exit']
            here = leg(order, st, at, len(seg), at, ent, ext)
            best_k, best = at, here
            for k in range(lo, hi + 1):
                v = leg(order, st, at, len(seg), k, ent, ext)
                if v < best - 1e-6: best_k, best = k, v
            if best_k == at or here - best < GAIN: continue
            new = rest[:best_k] + list(seg) + rest[best_k:]
            new_all, new_tr, new_st = simulate(new)
            if new_all < cur_all - GAIN / 2 and (LOOSE or valid(new, new_st)):
                moves.append((cur_all - new_all, seg, at, best_k, st[at][0] if at < len(st) else 60, new_st[best_k][0]))
                order, cur_all, st = new, new_all, new_st
                improved += 1; did = True
                break   # (the stops have changed: look again)
        if not did: break
    _, tr, _ = simulate(order)
    print('  pass %d: %d moves, %.1f h (%.1f h getting there)' % (pas + 1, improved, cur_all / 3600, tr / 3600))
    if improved == 0: break

final_all, final_travel, st = simulate(order)
ok, why = valid(order, st, True)
print('woven: %.1f h by this model, %.1f h getting there: %.1f h less than the tape\'s order (%d stops moved)%s' % (
    final_all / 3600, final_travel / 3600, (base_all - final_all) / 3600, len(moves), '' if ok else '  NOT VALID: ' + why))
if REPORT:
    print('\nThe moves that gave most (hours; what; from level > to level):')
    for gain, seg, at, k, l0, l1 in sorted(moves, key=lambda m: -m[0])[:REPORT]:
        what = []
        for bi in seg:
            b = blocks[bi]
            what += ['hand in ' + Q[q]['n'] for q in b['hin'] if q in Q] + ['take ' + Q[q]['n'] for q in b['acc'] if q in Q]
        print('  %5.2f  %s  [%s]  %d > %d' % (gain / 3600, '; '.join(what[:4]) + (' ...' if len(what) > 4 else ''), blocks[seg[0]]['zone'], l0, l1))
if OUT:
    with open(OUT, 'w', encoding='utf-8') as fh:
        for line in open(path, encoding='utf-8', errors='replace'):
            if line.split('\t')[0] in ('C', 'M', 'X', 'F', 'R', 'Q'): fh.write(line)
        for bi in order:
            for l in blocks[bi]['lines']: fh.write(l + '\n')
            fh.write(blocks[bi]['T'] + '\n')
        for l in tail: fh.write(l + '\n')
    print('\nwritten: %s (lua5.1 tools/harness/run.lua --play --until-level 60 --race %s --class %s --replay %s)' % (OUT, WHO[0] if WHO else 'Orc', WHO[1] if len(WHO) > 1 else 'MAGE', OUT))
