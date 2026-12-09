"""The order of the zones, worked out without the game: a run's tape played zone by zone ("do everything that can be
done here, then go to the next zone on the list"), and a search for the list of zones that reaches 60 soonest. The
bot's replay is the judge (tools/harness/README.md, "Zone by zone").

  # ~7 min: the guide plays with every XP gain at 90%, so the tape has a tenth more quests than 60 takes (a plain
  # tape ends on the turn that reaches 60, and any other order of it lands short)
  lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Orc --class MAGE --model xpScale=0.9 --tape s90.tape
  # minutes: the search, the bot's replay of the result (~5 s), what the world refused learned, planned again
  python3 tools/harness/weave/zones.py s90.tape --search 60 --out plan.tape --verify 1 --learn plan.learn [--jobs 32]
  # the plan's list of zones and its quests, for the guide itself to follow (run.lua --zone-list, --zone-quests)
  python3 tools/harness/weave/visits.py plan.tape.re --zones-out plan.zones --quests-out plan.quests

The plan is a list of zones. Playing it: in the zone you're in, the nearest thing the game allows is done (a quest
taken, an objective worked on, a quest handed in), again and again until nothing there is allowed; then on to the next
zone of the list that has something allowed, and when the list is over, to the zone the default rule picks (--fb).
What the game allows is the tape's own story of each quest (taken, worked on, handed in, in that order; a quest after
the one it needs; in the log for every turn that moved it on) and a level for each turn:

  - a quest is taken at its level or above, and not more than --gate levels under its own (the guide's gate)
  - a camp is fought when none of its mobs is 5 levels above you (an elite: 3 under you), and not more than --wgate
    levels above you (a kill takes 1.15, 1.35, 1.7 times as long for a mob 1, 2, 3 levels above); what the tape did
    sooner than that stays allowed at the tape's level
  - the log holds --log quests at most
  - a class quest of the tape left for after 60 costs the plan --class-quests seconds (1800): they stay in the guide

What a turn takes and gives at the level it comes at is worked out from the tape's k lines (the mobs of each camp,
their levels, the kills) by the world's own formulas, and a hand-in gives the quest's XP at that level. The clock stops
when the XP for 60 is there: what the order leaves for after that isn't done.

--search N: N rounds of changing the list (a visit taken out, a visit put in, two swapped), each change played, the
best kept. --verify 1: the result is played by the bot (from a repo on WSL's own disk) and its hours printed."""
import sys, os, math, collections, subprocess, time, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tapelib

args = sys.argv[1:]
def opt(name, default):
    if name in args:
        i = args.index(name); v = args[i + 1]; del args[i:i + 2]; return type(default)(v)
    return default
OUT, SEARCH, JOBS, VERIFY = opt('--out', ''), opt('--search', 0), opt('--jobs', os.cpu_count() or 4), opt('--verify', 0)
GATE, WGATE, MAXLOG = opt('--gate', 4), opt('--wgate', 2), opt('--log', 38)
INZONE = opt('--inzone', 'near')     # in a zone: the nearest thing first (near), or in the tape's own order (tape)
FB = opt('--fb', 'near')             # past the list: the zone with the most XP for the time (rate), or of the nearest thing (near)
TOKENS = opt('--tokens', 'tape')     # the list to start from: the tape's own visits (tape), none, or a file of zone names
CREDIT = opt('--credit', 0.3)        # (--fb rate) taking a quest counts for this share of the XP of its turns
STAY = opt('--stay', 0.0)            # (--fb rate) seconds a change of zone is charged on top of the way there
KEEPDEAD = opt('--keep-dead', 0)     # 1: the quests the bot took, gave up on and dropped are played as on the tape
REPORT = opt('--report', 1)
COMPARE = opt('--compare', 12)        # (--verify) the turns the model and the world differ most on: how many are listed
WX = opt('--world-xp', 1.0)          # the plan is for a world where every XP gain is times this (rested XP); the replay gets the same
CQPEN = opt('--class-quests', 1800.0)   # seconds a class quest of the tape left for after 60 costs a plan (they stay in the guide: the user); 0: free to leave
SPARE = opt('--spare', 0.08)         # a turn that waits for a level waits until this part of the level is done (the world's XP isn't the model's to the point)
SEED = opt('--seed', 1)
TOKOUT = opt('--tokens-out', '')
LEARN = opt('--learn', '')           # a file of what the world refused of earlier plans (TURN LEVEL a line): read, and added to by --verify
SLOW = opt('--slow', 5)              # (--search) rounds that gain under three minutes between them count as none
MARGIN = opt('--margin', 8)          # (--search) changes this many places apart in the list are tried together
KICKS = opt('--kicks', 6)             # (--search) with no single change left that gains: this many tries from the best list with a few changes at random
REPAIR = opt('--repair', 4)          # (--verify) the plan is played, what the world refused is learned, and it's planned again: at most this often
REPO = opt('--repo', os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..')))
if not args: sys.exit(__doc__)
T = tapelib.Tape(args[0])
B, Q, CL, TR = T.blocks, T.Q, T.clock, T.travel
N = len(B)
XS = T.M.get('xpScale', 1.0)   # (a tape made with --model "xpScale=0.9": its XP is the world's times that)
# (--world-xp F: the plan is for a world where every XP gain is times F, a character with rested XP: a list planned for
# plain XP is no good to one, tools/harness/README.md. The replay runs with the same number.)
if XS != WX:
    for b in B: b['xp'] = int(round(b['xp'] * WX / XS))

# ---------------------------------------------------------------------------------------------------------------------
# what the bot took, found too hard, and dropped: a player who knows the plan doesn't take it then. A quest's turns from
# a taking to the dropping, when nothing came of them (no XP, no other quest moved on), are left out.
dead = set()
if not KEEPDEAD:
    ev = collections.defaultdict(list)
    for bi, b in enumerate(B):
        for q in set(b['acc'] + b['hin'] + b['ab'] + b['wrk']): ev[q].append(bi)
    for q, bis in ev.items():
        run = []
        for bi in bis:
            b = B[bi]
            if q in b['acc']: run = [bi]
            elif run: run.append(bi)
            if q in b['hin']: run = []
            if q in b['ab'] and run:
                ok = all(B[x]['xp'] == 0 and not (set(B[x]['prog'] + B[x]['done'] + B[x]['acc'] + B[x]['hin'] + B[x]['wrk'] + B[x]['ab']) - {q}) for x in run)
                if ok: dead.update(run)
                run = []
LIVE = [bi for bi in range(N) if bi not in dead]

# ---------------------------------------------------------------------------------------------------------------------
# the order the game needs (as tape.py: each quest's own story, and a quest after the one it needs)
must = collections.defaultdict(set)
def before(a, b):
    if a != b: must[a].add(b)
story = collections.defaultdict(list)   # quest -> [(block, changes the log?)]
for bi in LIVE:
    b = B[bi]
    for q in set(b['acc'] + b['hin'] + b['ab']): story[q].append((bi, True))
    for q in set(b['wrk'] + b['prog'] + b['done']):
        if not (story[q] and story[q][-1][0] == bi): story[q].append((bi, False))
for q, evs in story.items():
    last_change, since = None, []
    for bi, change in evs:
        if change:
            if last_change is not None: before(last_change, bi)
            for w in since: before(w, bi)
            last_change, since = bi, []
        else:
            if last_change is not None: before(last_change, bi)
            since.append(bi)
acc0, hin0 = {}, {}
for bi in LIVE:
    for q in B[bi]['acc']: acc0.setdefault(q, bi)
    for q in B[bi]['hin']: hin0[q] = bi
followers = collections.defaultdict(set)
for q, d in Q.items():
    for p in d['pg'] + d['ps']: followers[p].add(q)
for q, h in hin0.items():
    for fq in followers.get(q, ()):
        fa = acc0.get(fq)
        if fa is not None and h < fa: before(h, fa)
# (a quest that only sends you to the next one's giver is gone once the next one is taken)
for q, d in Q.items():
    if d['nx'] and q in acc0 and d['nx'] in acc0 and acc0[q] < acc0[d['nx']]: before(acc0[q], acc0[d['nx']])
MUST = [sorted(must.get(bi, ())) for bi in range(N)]
NEED0 = [0] * N
for a in range(N):
    for b in MUST[a]: NEED0[b] += 1

# ---------------------------------------------------------------------------------------------------------------------
# each turn: where, what it takes and gives at each level, the level it's allowed from
ZN = sorted(set(b['zone'] for b in B))
ZI = {z: i for i, z in enumerate(ZN)}
ZONE = [ZI[b['zone']] for b in B]
ENTRY, EXIT, INNER = [b['entry'] for b in B], [b['exit'] for b in B], [b['inner'] for b in B]
ORIG = [b['level'] for b in B]
NACC = [len(b['acc']) for b in B]
DLOG = [len(b['acc']) - len(b['hin']) - len(b['ab']) for b in B]
SECS, XPT, MINLVL = [None] * N, [None] * N, [0] * N
for bi, b in enumerate(B):
    L0 = b['level']
    work = max(0.0, b['secs'] - b['moved'])
    hq = [Q[q] for q in b['hin'] if q in Q]
    known_xp = all(d['xp'] >= 0 for d in hq) and len(hq) == len(b['hin'])
    if b['pools'] and not b['dungeon']:
        fixed = max(0.0, work - CL.pools_secs(b['pools'], L0))
        SECS[bi] = [fixed + CL.pools_secs(b['pools'], l) for l in range(61)]
    else: SECS[bi] = [work] * 61
    kx0 = CL.pools_xp(b['pools'], L0) if not b['dungeon'] else 0
    qx0 = sum(CL.quest_xp(d['xp'], d['l'] or L0, L0) for d in hq) if known_xp else 0
    fx = b['xp'] - WX * (kx0 + qx0)
    XPT[bi] = [max(0, int(fx + WX * ((CL.pools_xp(b['pools'], l) if not b['dungeon'] else 0) + (sum(CL.quest_xp(d['xp'], d['l'] or L0, l) for d in hq) if known_xp else 0)))) for l in range(61)]
    # the level it's allowed from
    hard = 1
    for q in b['acc']:
        if q in Q: hard = max(hard, Q[q]['r'])
    top = 0.0
    for spawns, n, mobs in b['pools']:
        for mlvl, rank, killed in mobs:
            hard = max(hard, CL.hard_level(mlvl, rank)); top = max(top, mlvl)
    ql = max([Q[q]['l'] for q in b['acc'] + b['wrk'] if q in Q] or [0])
    if b['talk'] and not b['acc']: soft = 1                            # a hand-in: whenever
    elif b['dungeon'] or not (b['acc'] or b['wrk']): soft = L0         # a dungeon's run, a step walked to: at its level
    elif b['wrk'] and not b['pools'] and not b['acc'] and not any('k' == l.split('\t')[0] for l in b['lines']):
        soft = min(L0, ql - GATE) if any(l.startswith('o\t') for l in b['lines']) else L0   # (an old tape, or a work the tape says nothing of)
    else: soft = min(L0, max(math.ceil(top) - WGATE, ql - GATE))
    MINLVL[bi] = max(hard, soft, 1)
# ...as XP: a little into that level, or the XP the tape had when it did it, whichever is less
NEEDXP, cum = [0] * N, 0
for bi, b in enumerate(B):
    L = MINLVL[bi]
    NEEDXP[bi] = min(cum, T.LEVEL_XP[L - 1] + int(SPARE * T.XPMAX[min(L, 59) - 1])) if L > 1 else 0
    cum += b['xp']
# ...and what the world refused of an earlier plan (--learn): that turn at the level the world named, whatever the tape did
LEARNED = {}
def learn(bi, L):
    if L <= LEARNED.get(bi, 0): return False
    LEARNED[bi] = L
    NEEDXP[bi] = T.LEVEL_XP[L - 1] + int(2 * SPARE * T.XPMAX[min(L, 59) - 1]) if L <= 60 else 10 ** 12
    return True
if LEARN and os.path.exists(LEARN):
    for line in open(LEARN, encoding='utf-8'):
        w = line.split()
        if len(w) >= 2: learn(int(w[0]), int(w[1]))
# what a turn is worth to the default rule: its XP, and for taking a quest a share of what its turns give
VAL = [float(b['xp']) for b in B]
for q, evs in story.items():
    tot = sum(B[bi]['xp'] for bi, _ in evs)
    for bi, change in evs:
        if q in B[bi]['acc']: VAL[bi] += CREDIT * tot
START = B[LIVE[0]]['entry']
XP60 = T.XP60
level_of = T.level_of
tsecs, learn_at, dist = TR.secs, TR.learn_at, TR.dist
NZ = len(ZN)
# the class quests of the tape: a plan that leaves one for after 60 pays for it (--class-quests SECONDS each; 0: free to)
CQH = [sum(1 for q in b['hin'] if q in Q and Q[q]['cq']) for b in B]
N_CQ = sum(CQH[bi] for bi in LIVE)
GRIND = 3.0   # seconds an XP short of 60 at the end: far more than questing takes (about 0.9 at 59), so a plan never ends short

def decode(tokens, detail=False):
    """the list of zones played: (seconds to 60, the visits made, [the order, seconds getting there, forced, levels])"""
    need = NEED0[:]
    ready = [[] for _ in range(NZ)]
    for bi in LIVE:
        if need[bi] == 0: ready[ZONE[bi]].append(bi)
    pos, xp, known, log, t, t_tr = START, 0, frozenset(), 0, 0.0, 0.0
    cur = ZONE[LIVE[0]]
    order, visits, ti, forced, left = [], [cur], 0, 0, len(LIVE)
    late = 0   # (turns forced after 60: nothing to the plan)
    ncq = 0    # (class quests handed in so far)
    t60, n60, tr60, cq60 = None, 0, 0.0, 0
    vis = [] if detail else None
    v_t0, v_l0, v_n = 0.0, 1, 0
    ntok = len(tokens)
    while left:
        lvl = level_of(xp)
        best, bk = -1, None
        rc = ready[cur]
        if INZONE == 'near':
            px, py, pc = pos[1], pos[2], pos[0]
            for bi in rc:
                if xp >= NEEDXP[bi] and (NACC[bi] == 0 or log + NACC[bi] <= MAXLOG):
                    e = ENTRY[bi]
                    k = (e[1] - px) ** 2 + (e[2] - py) ** 2 if e[0] == pc else 1e18
                    if bk is None or k < bk: best, bk = bi, k
        else:
            for bi in rc:
                if xp >= NEEDXP[bi] and (NACC[bi] == 0 or log + NACC[bi] <= MAXLOG) and (bk is None or bi < bk): best, bk = bi, bi
        if best < 0:
            # nothing allowed here: the next zone of the list with something allowed, else the default rule's
            nz = -1
            while ti < ntok:
                z = tokens[ti]; ti += 1
                if z != cur:
                    for bi in ready[z]:
                        if xp >= NEEDXP[bi] and (NACC[bi] == 0 or log + NACC[bi] <= MAXLOG): nz = z; break
                    if nz >= 0: break
            if nz < 0:
                bestk = None
                for z in range(NZ):
                    if z == cur or not ready[z]: continue
                    val, work, near = 0.0, 0.0, None
                    for bi in ready[z]:
                        if xp >= NEEDXP[bi] and (NACC[bi] == 0 or log + NACC[bi] <= MAXLOG):
                            tr = tsecs(pos, ENTRY[bi], lvl, known)
                            if near is None or tr < near: near = tr
                            val += VAL[bi]; work += SECS[bi][lvl] + 30.0
                    if near is None: continue
                    k = near if FB == 'near' else -(val + 1.0) / (near + STAY + work)
                    if bestk is None or k < bestk: bestk, nz = k, z
            if nz < 0:
                # nothing is allowed anywhere (the level is short for all that's left, or the log is full): the turn that
                # asks least is done all the same, and counted
                bi = min((x for z in range(NZ) for x in ready[z]), key=lambda x: (MINLVL[x], x), default=-1)
                if bi < 0: break   # (what's left waits on something that never comes: a loop in the tape's story)
                forced += 1; nz = ZONE[bi]
                if t60 is not None: late += 1
                if nz == cur: best = bi
            if best < 0:
                if detail: vis.append((cur, v_l0, lvl, t - v_t0, v_n)); v_t0, v_l0, v_n = t, lvl, 0
                cur = nz; visits.append(nz)
                if not forced or any(xp >= NEEDXP[x] for x in ready[cur]): continue
                best = min(ready[cur], key=lambda x: (MINLVL[x], x))
        bi = best
        tr = tsecs(pos, ENTRY[bi], lvl, known)
        p = ENTRY[bi]; known = learn_at(p, known)
        for q in INNER[bi]:
            tr += tsecs(p, q, lvl, known); p = q; known = learn_at(p, known)
        pos = EXIT[bi]; known = learn_at(pos, known)
        t += tr + SECS[bi][lvl]; t_tr += tr
        xp += XPT[bi][lvl]; log += DLOG[bi]
        order.append(bi); left -= 1; v_n += 1
        ncq += CQH[bi]
        ready[cur].remove(bi)
        for nb in MUST[bi]:
            need[nb] -= 1
            if need[nb] == 0: ready[ZONE[nb]].append(nb)
        if t60 is None and xp >= XP60:
            t60, n60, tr60, cq60 = t, len(order), t_tr, ncq
            if not detail: break
    forced -= late
    if t60 is None: t60 = t + (XP60 - xp) * GRIND + 3600.0 * forced
    else: t60 += 3600.0 * forced + CQPEN * (N_CQ - cq60)
    if detail:
        vis.append((cur, v_l0, level_of(xp), t - v_t0, v_n))
        return t60, visits, dict(order=order, travel=t_tr, forced=forced, vis=vis, xp=xp, t=t, left=left, n60=n60, tr60=tr60, cq60=cq60)
    return t60, visits

def tape_tokens():
    out = []
    for bi in LIVE:
        if not out or out[-1] != ZONE[bi]: out.append(ZONE[bi])
    return out[1:]

def evaluate(tokens):
    return decode(tokens)[0]

# ---------------------------------------------------------------------------------------------------------------------
def replay(path, who, keep=False):
    """the bot plays a tape: (hours, level reached, refused, gave up, went back); keep: its log is PATH.log and the
    tape of what it did, with the world's own numbers for this order, PATH.re"""
    cmd = ['lua5.1', 'tools/harness/run.lua', '--play', '--until-level', '60', '--race', who[0], '--class', who[1], '--replay', path]
    if len(who) > 2 and who[2] in ('Alliance', 'Horde'): cmd += ['--faction', who[2]]   # (a Skyborne is of either side)
    if WX != 1.0: cmd += ['--model', 'xpScale=%g' % WX]
    if len(who) > 3 and who[3]: cmd += ['--date', who[3]]   # (the day the tape's run began on: holiday quests go by it)
    if keep: cmd += ['--verbose', '--tape', path + '.re']
    out = subprocess.run(cmd, cwd=REPO, capture_output=True, text=True).stdout
    if keep: open(path + '.log', 'w', encoding='utf-8').write(out)
    hours = lvl = refused = gave = back = None
    for line in out.split('\n'):
        if line.startswith('Played from'):
            w = line.split()
            lvl = int(w[5]); hours = float(line.split('(')[1].split()[0])
        elif line.startswith('Replay:'):
            import re
            m = re.search(r'refused (\d+) things, the player gave up on (\d+), and went back to finish (\d+)', line)
            if m: refused, gave, back = int(m.group(1)), int(m.group(2)), int(m.group(3))
    return hours, lvl, refused, gave, back

def show(tag, tokens):
    t, visits, d = decode(tokens, True)
    if d['n60']:
        left_cq = N_CQ - d['cq60']
        print('%s: %.2f h to 60 by this model (%.1f h getting there), %d of %d turns, %d of %d class quests%s' % (
            tag, (t - CQPEN * left_cq) / 3600, d['tr60'] / 3600, d['n60'], len(LIVE), d['cq60'], N_CQ, (', %d forced' % d['forced']) if d['forced'] else ''), flush=True)
    else:
        print('%s: not 60 with all %d turns done in %.2f h (%.1f h getting there): %d XP short (%.1f%% of what 60 takes)%s' % (
            tag, len(d['order']), d['t'] / 3600, d['travel'] / 3600, XP60 - d['xp'], 100.0 * (XP60 - d['xp']) / XP60, (', %d forced' % d['forced']) if d['forced'] else ''), flush=True)
    return t, visits, d

def edits(tokens, wide=True):
    """the changes to try: a visit taken out, two swapped, a visit moved, a visit put in: (kind, place, place or zone)"""
    n = len(tokens)
    out = []
    for i in range(n): out.append(('del', i, i))
    for i in range(n - 1):
        if tokens[i] != tokens[i + 1]: out.append(('swap', i, i + 1))
    for i in range(n):
        for dlt in ((-12, -8, -6, -4, -3, -2, 2, 3, 4, 6, 8, 12) if wide else (-3, -2, 2, 3)):
            j = i + dlt
            if 0 <= j < n: out.append(('move', i, j))
    zs = sorted(set(tokens)) if wide else []
    for i in range(n + 1):
        for z in zs:
            if (i == 0 or tokens[i - 1] != z) and (i >= n or tokens[i] != z): out.append(('ins', i, z))
    return out

def apply(tokens, e):
    kind, a, b = e
    if kind == 'del': return tokens[:a] + tokens[a + 1:]
    if kind == 'swap':
        c = tokens[:]; c[a], c[b] = c[b], c[a]; return c
    if kind == 'move':
        c = tokens[:a] + tokens[a + 1:]; c.insert(b, tokens[a]); return c
    return tokens[:a] + [b] + tokens[a:]

def span(e): return (min(e[1], e[2]), max(e[1], e[2])) if e[0] in ('swap', 'move') else (e[1], e[1])

def search(tokens, pool, rounds, t_cur):
    """every single change is played; the best is kept, and with it the others that gain and are far enough from it in
    the list not to touch what it changed, as many of them as still gain together. When no change gains, a few are
    made at random from the best list (--kicks times at most). The best list seen is what comes back."""
    rng = random.Random(SEED)
    best_t, best = t_cur, tokens
    t0 = time.time()
    stale = 0
    hist = []
    for rnd in range(rounds):
        es = edits(tokens)
        res = pool.map(evaluate, [apply(tokens, e) for e in es], chunksize=max(1, len(es) // (JOBS * 6)))
        ranked = sorted(range(len(es)), key=lambda x: res[x])
        hist.append(t_cur)
        slow = len(hist) > SLOW and hist[-SLOW - 1] - t_cur < 180.0   # (the last rounds gave three minutes between them: as good as none)
        if res[ranked[0]] < t_cur - 20.0 and not slow:
            picked = []
            for x in ranked:
                if res[x] >= t_cur - 20.0 or len(picked) >= 24: break
                lo, hi = span(es[x])
                if all(lo > phi + MARGIN or hi < plo - MARGIN for plo, phi in (span(p) for p in picked)): picked.append(es[x])
            combos = []
            for k in sorted(set([1, 2, 3, 4, 6, 8, 12, 16, 24, len(picked)])):
                if k > len(picked): continue
                c = tokens
                for e in sorted(picked[:k], key=lambda e: -span(e)[0]): c = apply(c, e)
                combos.append(c)
            res2 = pool.map(evaluate, combos)
            k2 = min(range(len(combos)), key=lambda x: res2[x])
            new_t, new_vis = decode(combos[k2])
            tokens, t_cur = new_vis[1:], new_t
            print('  round %d: %.2f h (%d lists tried, %d changes kept, %d visits, %.0f s)' % (rnd + 1, t_cur / 3600, len(es), sorted(set([1, 2, 3, 4, 6, 8, 12, 16, 24, len(picked)]))[k2], len(tokens), time.time() - t0), flush=True)
            if t_cur < best_t - 1.0: best_t, best, stale = t_cur, tokens, 0
        else:
            stale += 1
            if stale > KICKS:
                print('  round %d: nothing better among %d lists, and %d kicks gave nothing' % (rnd + 1, len(es), KICKS), flush=True); break
            # a kick: from the best list, a few visits taken out or moved at random
            tokens = list(best)
            hist = []
            for _ in range(rng.randint(2, 6)):
                if len(tokens) < 4: break
                i = rng.randrange(len(tokens))
                z = tokens.pop(i)
                if rng.random() < 0.6: tokens.insert(max(0, min(len(tokens), i + rng.randint(-10, 10))), z)
            t_cur, vis = decode(tokens)
            tokens = vis[1:]
            print('  round %d: nothing better among %d lists; a kick from the best (%.2f h) to %.2f h' % (rnd + 1, len(es), best_t / 3600, t_cur / 3600), flush=True)
    return best, best_t

def read_refusals(log, order):
    """what the world refused of a played plan, as (turn of the tape, level it wants) for --learn, and the lines"""
    import re
    out, lines = [], []
    for line in open(log, encoding='utf-8'):
        if 'gives up on' in line:
            m = re.search(r'^\s*\[\s*(\d+)\].*\[turn (\d+), again at (\d+)\]', line)
            if m:
                at, k, again = int(m.group(1)), int(m.group(2)), int(m.group(3))
                if k < len(order):
                    bi = order[k]
                    # (a level the world names; with none, the tape's own if that is later, else one more than now)
                    L = again if again < 99 else (ORIG[bi] if ORIG[bi] > at else 99 if again >= 99 and ORIG[bi] <= at and 'elite' in line else at + 1)
                    out.append((bi, L))
            lines.append(line.rstrip())
        elif line.startswith('  refused:'):
            m = re.search(r'needs level (\d+) .*\[turn (\d+)\]', line)
            if m and int(m.group(2)) < len(order): out.append((order[int(m.group(2))], int(m.group(1))))
            lines.append(line.rstrip())
    return out, lines

def compare(re_path, order, d):
    R = tapelib.Tape(re_path)
    if len(R.blocks) > len(order): return
    xp = 0
    dt = dx = 0.0
    rows = []
    for k, rb in enumerate(R.blocks):
        bi = order[k]
        lvl = level_of(xp)
        ms, mx = SECS[bi][lvl], XPT[bi][lvl]
        ws, wx = rb['secs'] - rb['moved'], rb['xp']
        rows.append((abs(ws - ms) + abs(wx - mx) * 0.5, k, bi, lvl, rb['level'], ms, ws, mx, wx))
        dt += ws - ms; dx += wx - mx
        xp += mx
    print('  model against world over %d turns: the world\'s turns took %+.2f h and gave %+d XP against the model\'s (the way there: model %.1f h, world %.1f h)' % (
        len(R.blocks), dt / 3600, dx, d['travel'] / 3600, sum(rb['moved'] for rb in R.blocks) / 3600))
    for _, k, bi, lvl, wl, ms, ws, mx, wx in sorted(rows, reverse=True)[:COMPARE]:
        print('    turn %4d %-6s %-34s level %d (world %d): %5.0f s for %5.0f, %6d XP for %6d' % (k, B[bi]['act'], B[bi]['name'][:34], lvl, wl, ws, ms, wx, mx))

if __name__ == '__main__':
    tape_h = sum(b['secs'] for b in B) / 3600
    print('%s: %d turns, %.1f h on the tape (%.1f h getting there); %d turns of quests taken and dropped left out (%.1f h)%s' % (
        os.path.basename(args[0]), N, tape_h, sum(b['moved'] for b in B) / 3600, len(dead), sum(B[bi]['secs'] for bi in dead) / 3600,
        ('; its XP was the world\'s times %g: %.0f%% of what 60 takes is on it' % (XS / WX, 100 * sum(b['xp'] for b in B) / XP60)) if XS != WX else ''))
    if TOKENS == 'tape': tokens = tape_tokens()
    elif TOKENS == 'none': tokens = []
    else: tokens = [ZI[z] for z in (l.split('\t')[0].strip() for l in open(TOKENS, encoding='utf-8')) if z in ZI]
    t, visits, d = show('the list as given (%d zones)' % len(tokens), tokens)
    tokens = visits[1:]
    pool = None
    if SEARCH:
        from multiprocessing import Pool
        pool = Pool(JOBS)
        tokens, t = search(tokens, pool, SEARCH, t)
        t, visits, d = show('the list found', tokens)
    for attempt in range(max(1, REPAIR if VERIFY else 1)):
        if OUT:
            inorder = set(d['order'])
            order = d['order'] + [bi for bi in LIVE if bi not in inorder]
            T.write(OUT, order)
            print('written: %s' % OUT)
        if not (OUT and VERIFY): break
        h, lvl, refused, gave, back = replay(OUT, T.WHO or ['Orc', 'MAGE'], True)
        print('the bot\'s replay: %s h, level %s at the end; the game refused %s things, the player gave up on %s, went back for %s' % (h, lvl, refused, gave, back), flush=True)
        new, lines = read_refusals(OUT + '.log', order)
        for l in lines: print('   ' + l.strip()[:200])
        compare(OUT + '.re', order, d)
        fresh = [(bi, L) for bi, L in new if learn(bi, L)]
        if LEARN and fresh:
            with open(LEARN, 'a', encoding='utf-8') as fh:
                for bi, L in fresh: fh.write('%d %d %s\n' % (bi, L, B[bi]['name']))
        if not fresh or attempt + 1 >= REPAIR: break
        print('learned from the world: %d turns kept for a later level; planned again' % len(fresh))
        if pool:
            # (the workers know the tape as it was read: new ones, with what was learned)
            pool.close(); pool = Pool(JOBS)
            tokens, t = search(tokens, pool, max(3, SEARCH // 4), decode(tokens)[0])
        t, visits, d = show('the list, planned again', tokens)
        tokens = visits[1:]
    if pool: pool.close()
    if REPORT:
        print('\nThe visits (zone, levels, hours, turns):')
        for z, l0, l1, secs, n in d['vis']:
            if n: print('  %-26s %2d-%2d  %5.2f h  %3d' % (ZN[z], l0, l1, secs / 3600, n))
    if TOKOUT:
        with open(TOKOUT, 'w', encoding='utf-8') as fh:
            for z in tokens: fh.write(ZN[z] + '\n')
