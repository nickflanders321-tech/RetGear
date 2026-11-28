"""Prismatic chase meter and Vault pack: the numbers (design sheet, not shipped).  python3 economy.py
Values use the shipped formula (ArcadeGrading.lua): sell = (finish sell + 4*min(7,tier) + 4) * grade multiplier, 10:8x 9:4x 8:2x.
Card tiers are drawn with the pack weights of Arcade.lua's TIER table (Mundane 44 .. Artifact 3); Mythics are tier 7."""
import random
random.seed(7)
TIERW = [44, 26, 14, 12, 4, 3]
FIN = {4: 15, 5: 40, 6: 50}           # Full art, Gilded, Prismatic (new: its sell price is a proposal)
MULT = {10: 8, 9: 4, 8: 2}
def card_tier(): return random.choices(range(1, 7), TIERW)[0]
def base(f, tier): return FIN[f] + 4 * min(7, tier) + 4
PACKS = {
 # name: price, grade table, print table (non-mythic), mythic chance, share of Mythics that are Prismatic
 "Summit":   dict(price=120, grades={10: .14, 9: .36, 8: .50}, prints={4: .94, 5: .06}, myth=1/60,  pris=1/12),
 "Pinnacle": dict(price=200, grades={10: .32, 9: .68},         prints={4: .80, 5: .20}, myth=1/18,  pris=1/8),
 "Vault":    dict(price=400, grades={10: 1.0},                 prints={4: .62, 5: .38}, myth=1/5,   pris=1/3),
}
def pull(p):
    g = random.choices(list(p["grades"]), list(p["grades"].values()))[0]
    if random.random() < p["myth"]:
        f = 6 if random.random() < p["pris"] else 4
        return base(f, 7) * MULT[g], True, f == 6
    f = random.choices(list(p["prints"]), list(p["prints"].values()))[0]
    return base(f, card_tier()) * MULT[g], False, False
def ev(name, n=400000):
    p = PACKS[name]; tot = 0; mc = 0; pc = 0
    for _ in range(n):
        v, m, pr = pull(p); tot += v; mc += m; pc += pr
    return tot / n, mc / n, pc / n
print("%-9s %5s %8s %7s %9s %12s" % ("pack", "price", "EV sell", "EV/price", "Mythic", "Prismatic 1 in"))
res = {}
for k, p in PACKS.items():
    e, m, pr = ev(k); res[k] = (e, m, pr)
    print("%-9s %5d %8.0f %7.2f %8.1f%% %12.0f" % (k, p["price"], e, e / p["price"], m * 100, 1 / pr if pr else 0))
# chase meter: Summit +1, Pinnacle +3, Vault +8 points per pack; 120 points = a Prismatic Mythic you do not own yet
PTS = {"Summit": 4, "Pinnacle": 8, "Vault": 24}; CAP = 240
print()
print("chase meter (cap %d points): packs to a guaranteed Prismatic, and what the meter adds on top of the natural rolls" % CAP)
for k, p in PACKS.items():
    n = -(-CAP // PTS[k]); nat = 1 / res[k][2]
    # simulate: natural Prismatic empties the meter too
    packs = []
    for _ in range(4000):
        pts = 0; c = 0
        while True:
            c += 1; pts += PTS[k]
            _, _, pr = pull(p)
            if pr or pts >= CAP: break
        packs.append(c)
    mean = sum(packs) / len(packs)
    print("  %-9s +%d/pack: guaranteed by pack %3d (%6d coins) | natural 1 in %5.0f | average with meter %5.1f packs (%6.0f coins)" % (k, PTS[k], n, n * p["price"], nat, mean, mean * p["price"]))
# what a Prismatic is worth and what the average chase costs against it
pv = base(6, 7) * 8
print("\nPrismatic Mythic, grade 10: %d coins to sell (Full art Mythic grade 10: %d)" % (pv, base(4, 7) * 8))

# ---- value of a pack WITH the meter (the pack that fills the bar is a Prismatic Mythic, its grade rolled as usual)
def ev_meter(name, n=600000):
    p = PACKS[name]; pts = 0; tot = 0
    for _ in range(n):
        pts += PTS[name]
        if pts >= CAP:
            g = random.choices(list(p["grades"]), list(p["grades"].values()))[0]
            tot += base(6, 7) * MULT[g]; pts = 0; continue
        v, m, pr = pull(p); tot += v
        if pr: pts = 0
    return tot / n
print()
print("with the meter: sell-back per coin spent (Prismatic sell price base = %d)" % FIN[6])
for k, p in PACKS.items(): print("  %-9s %.2f" % (k, ev_meter(k) / p["price"]))

# ---- regular packs (Arcade.lua PACKS: Pack 52 coins x1, Jumbo 84 x2, Super Jumbo 120 x3; a point per unit of weight)
import math
ODDS = {10: 1/15, 9: .18, 8: .24}; rest = 1 - sum(ODDS.values())
graded = sum(MULT[g] * q for g, q in ODDS.items()) + rest          # average grade multiplier of a graded copy (about 2.25)
raw = base(6, 7); worth = raw * graded - 40                           # a Prismatic Mythic sent to Standard grading, minus its 40-coin fee
print("\nregular packs (bar of %d points):" % CAP)
for nm, price, w in (("Pack", 52, 1), ("Jumbo", 84, 2), ("Super Jumbo", 120, 3)):
    n = CAP / w
    print("  %-12s +%d: full after %3d packs (%5d coins); the free Prismatic is worth about %d coins graded (raw %d), %.1f%% of what was spent" % (nm, w, n, n * price, worth, raw, 100 * (worth - 10) / (n * price)))
