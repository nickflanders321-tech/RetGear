"""Item cards' pictures for what the game has no model of: rings, necklaces, gems and trinkets, sculpted here (distance fields, ray
marched) and laid on a velvet cushion, in the metals and stones of the item's icon -> .cache/items/worn-<item id>.png
    python3 tools/items/jewel.py [part/parts] [item id ...]        (reads tools/harness/.cache/t/cards.tsv for the items still without a picture)
SPEC says what each one looks like; one that isn't there sits in a glass-fronted case that shows its icon."""
import os, sys, math, zlib
import numpy as np
from PIL import Image, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); A0 = sys.argv; sys.argv = ["x", "1"]
import wear as WR
sys.argv = A0; OUT = WR.OUT; norm = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9)
METAL = dict(gold=(1, .74, .32), pale=(1, .86, .56), silver=(.86, .89, .95), iron=(.48, .5, .55), dark=(.24, .23, .29), copper=(.95, .52, .32), bone=(.93, .87, .74), blood=(.6, .1, .12), ice=(.62, .88, 1), violet=(.55, .32, .72), green=(.38, .62, .3), bronze=(.72, .52, .26))
GEM = dict(green=(.1, .85, .25), blue=(.12, .35, 1), purple=(.6, .15, .95), red=(1, .08, .1), white=(.92, .96, 1), amber=(1, .6, .08), teal=(.08, .85, .85), pink=(1, .35, .7), black=(.07, .06, .1), fire=(1, .32, .05), none=None)
# rings: metal, stone, style (band: runes or an inlay; crown: one stone held up; signet: a flat table; row: stones round it; twist; spikes; gear; nut; plates), inlay colour
SPEC = {
 "Bonescythe Ring": ("dark", "purple", "crown3"), "Frostfire Ring": ("silver", "teal", "crown3"), "Plagueheart Ring": ("violet", "green", "crown3"), "Ring of Faith": ("pale", "white", "crown3"), "Ring of Redemption": ("gold", "red", "crown3"),
 "Ring of The Dreamwalker": ("gold", "green", "crown3"), "Ring of the Cryptstalker": ("copper", "amber", "crown3"), "Ring of the Dreadnaught": ("iron", "red", "crown3"), "Ring of the Earthshatterer": ("bronze", "blue", "crown3"),
 "Ring of the Fallen God": ("violet", "amber", "crown"), "Ring of the Godslayer": ("blood", "pink", "spikes"), "Band of Unnatural Forces": ("pale", "purple", "row"), "Ring of Spiritual Fervor": ("pale", "purple", "crown3"), "Seal of the Damned": ("pale", "teal", "band", "teal"),
 "Archimtiros' Ring of Reckoning": ("gold", "red", "twist"), "Band of Reanimation": ("pale", "blue", "row"), "Band of Unanswered Prayers": ("pale", None, "band", "teal"), "Band of the Inevitable": ("gold", "green", "signet"), "Hailstone Band": ("ice", None, "band", "blue"),
 "Pure Elementium Band": ("gold", "white", "crown"), "Ring of the Eternal Flame": ("gold", None, "band", "fire"), "Signet of the Fallen Defender": ("pale", "blue", "signet"), "Ring of Emperor Vek'lor": ("violet", "green", "signet"), "Ramaladni's Icy Grasp": ("ice", "teal", "spikes"),
 "Signet Ring of the Bronze Dragonflight": ("bronze", "amber", "twist"), "Band of Accuria": ("silver", None, "twist"), "Band of Sulfuras": ("silver", "fire", "crown"), "Ring of the Devoured": ("blood", None, "spikes"), "Ring of the Martyr": ("violet", None, "band", "red"),
 "Ring of the Qiraji Fury": ("violet", "red", "row"), "Band of Icy Depths": ("ice", None, "twist"), "Deep Fathom Ring": ("silver", "blue", "row"), "Lavishly Jeweled Ring": ("silver", "pink", "crown3"), "Silverlaine's Family Seal": ("silver", "purple", "signet"),
 "Charged Gear": ("iron", None, "gear"), "Electrocutioner Lagnut": ("bone", None, "nut"), "Agamaggan's Clutch": ("bone", None, "spikes"), "Ring of Saviors": ("gold", "white", "signet"), "Brainlash": ("violet", None, "plates"), "Emperor's Seal": ("dark", "white", "signet"),
 "Naglering": ("iron", None, "spikes"), "Mark of the Dragon Lord": ("copper", "black", "signet"), "Band of Rumination": ("dark", "blue", "crown"), "Band of the Ogre King": ("iron", "amber", "signet"), "Seal of Rivendare": ("dark", "purple", "signet"),
 "Don Mauricio's Band of Domination": ("dark", "red", "crown"), "Ring of Power Regulation": ("silver", None, "band", "teal"), "Runemender's Seal": ("silver", "teal", "signet"), "Bonebinder's Signet": ("bone", "teal", "signet"), "Zarmok's Plated Signet": ("copper", "black", "plates"),
 "Wrex's Pinky Ring": ("green", "green", "crown"), "Venomvessel Ring": ("green", "green", "twist"),
 # necklaces: "chain" with a stone, "beads", "fangs", "disc"
 "Talisman of Binding Fragment": ("gold", "blue", "n-disc"), "Talisman of Binding Shard": ("gold", "teal", "n-disc"), "Gem of Trapped Innocents": ("gold", "purple", "n-stone"), "Life Channeling Necklace": ("copper", "teal", "n-stone"), "Stormrage's Talisman of Seething": ("copper", "purple", "n-beads"),
 "Amulet of the Fallen God": ("dark", "amber", "n-fangs"), "Mark of C'Thun": ("bronze", "purple", "n-disc"), "Pendant of Forgotten Names": ("copper", "blue", "n-beads"), "Gluth's Missing Collar": ("pale", "green", "n-beads"), "Malice Stone Pendant": ("gold", "purple", "n-stone"),
 "Master Dragonslayer's Medallion": ("gold", "red", "n-disc"), "Necklace of Necropsy": ("copper", "purple", "n-beads"), "Prestor's Talisman of Connivery": ("dark", "red", "n-stone"), "Sadist's Collar": ("gold", "red", "n-fangs"), "Touch of Frost": ("silver", "blue", "n-stone"),
 "Amulet of Vek'nilash": ("gold", "red", "n-disc"), "Choker of the Fire Lord": ("copper", "fire", "n-beads"), "Amulet of Shadow Shielding": ("dark", "purple", "n-disc"), "Barbed Choker": ("dark", None, "n-fangs"), "Drake Tooth Necklace": ("bone", None, "n-fangs"),
 "Stygian Bone Amulet": ("bone", "teal", "n-fangs"), "Triune Amulet": ("gold", "purple", "n-three"), "Glowing Eye of Mordresh": ("dark", "pink", "n-stone"), "Lifeblood Amulet": ("gold", "red", "n-stone"), "Imperial Jewel": ("silver", "blue", "n-stone"), "Ephemeral Choker": ("bronze", "green", "n-stone"),
 "Chain of the Corruptor": ("bone", "red", "n-beads"), "Sentimental Locket": ("silver", "teal", "n-disc"), "Titanosaur Scale Pendant": ("bone", None, "n-fangs"), "Drakefire Amulet": ("gold", "fire", "n-disc"),
 # loose stones and globes
 "Vessel of Rebirth": (None, "white", "shard"), "Black Qiraji Resonating Crystal": (None, "black", "shard"), "Splinter of Atiesh": (None, "amber", "stone"), "Eye of Sulfuras": (None, "fire", "globe"), "Archaedic Stone": (None, "black", "stone"), "Neltharion's Tear": (None, "black", "shard"),
 "Arcane Infused Gem": (None, "blue", "stone"), "Heart of Noxxion": (None, "green", "globe"), "Darkspear Gumdrop": (None, "amber", "globe"), "Gnomeregan Gumdrop": (None, "amber", "globe"), "Force of Will": ("gold", "purple", "n-three"), "Elementium Bar": ("violet", None, "bar"), "Coin of Ancestry": ("pale", None, "coin"),
 "Shard of the Scale": ("gold", "red", "stone"),
}
CUSHION = [(.38, .05, .09), (.08, .1, .34), (.24, .07, .34), (.05, .24, .15), (.2, .17, .16)]
def box2(x, y, a, b, r): qx, qy = np.abs(x) - a + r, np.abs(y) - b + r; return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
def ball(p, c, r): return np.linalg.norm(p - np.array(c), axis=1) - r
def capsule(p, a, b, r0, r1):
    a, b = np.array(a), np.array(b); d = b - a; t = np.clip(((p - a) @ d) / (d @ d), 0, 1); return np.linalg.norm(p - a - t[:, None] * d, axis=1) - (r0 + (r1 - r0) * t)
_oct = [norm(np.array([math.cos(t), math.sin(t), 0.])) for t in np.arange(8) * math.pi / 4 + .2]
FACES = np.array([n * .93 + np.array([0, 0, .37]) for n in _oct] + [norm(n * .62 + np.array([0, 0, .78])) for n in _oct[::2]] + [norm(n * .75 + np.array([0, 0, -.66])) for n in _oct] + [np.array([0, 0, 1.])]); FACES = norm(FACES); FD = np.r_[np.ones(8), np.full(4, .93), np.full(8, .95), [.72]]
def gem(p, c, r, R=None, long=1.0):
    q = p - np.array(c); q = q @ R.T if R is not None else q; q = q / np.array([1, long, 1.]); return (q @ FACES.T - FD * r).max(1) * min(1, 1 / max(long, 1)) 
def rot(ax, t):
    c, s = math.cos(t), math.sin(t); i, j = [(1, 2), (2, 0), (0, 1)][ax]; M = np.eye(3); M[i, i] = M[j, j] = c; M[i, j] = -s; M[j, i] = s; return M
def scene(metal, stone, style, inlay=None, icon=None):
    """-> function p -> (distance, material 0 cushion 1 metal 2 stone 3 inlay 4 glass picture), and the icon's plane"""
    TILT = rot(0, -.42) @ rot(1, .5); wide = 1.28 if style.startswith('n-') else 1.0
    def cushion(p):
        q = p - np.array([0, -.62, 0]); r = np.hypot(q[:, 0], q[:, 2]); a = np.maximum(np.abs(q[:, 0]), np.abs(q[:, 2])); puff = .26 * np.clip(1 - (a / (wide + .04)) ** 2, 0, 1) ** .55 - .07 * np.exp(-(r / .3) ** 2)
        return np.maximum(np.maximum(np.abs(q[:, 1]) - puff - .05, a - wide), -9) * .55
    parts = []
    if style.startswith("n-"):
        kind = style[2:]; N = 30 if kind != "beads" else 21; t = np.linspace(-2.62, 2.62, N); X, Z = np.sin(t) * .86, np.cos(t) * .72 - .06; Y = -.29 - .23 * (np.abs(X) / 1.0) ** 2.4 - .05 * np.abs(Z)
        Y = Y + .02; C = np.stack([X, Y, Z], 1); big = kind == "beads"
        def chain(p):
            # (only the links nearest along the loop are measured)
            near = np.rint((np.arctan2(p[:, 0] / .86, (p[:, 2] + .06) / .72) + 2.62) / 5.24 * (N - 1)).astype(int); d = np.full(len(p), 9.)
            for o in (-1, 0, 1):
                k = np.clip(near + o, 0, N - 1); q = p - C[k]
                if big: d = np.minimum(d, np.linalg.norm(q, axis=1) - (.085 - .03 * np.abs(t[k]) / 2.62)); continue
                a, odd = t[k], k % 2 == 1; ca, sa = np.cos(a), np.sin(a); x, y, z = q[:, 0] * ca - q[:, 2] * sa, q[:, 1], q[:, 0] * sa + q[:, 2] * ca
                w = np.hypot(np.maximum(np.abs(x) - .045, 0), np.where(odd, y, z)) - .056; d = np.minimum(d, np.hypot(w, np.where(odd, z, y)) - .026)
            return d
        parts.append((1, chain)); F = rot(0, -1.02); c0 = np.array([0, -.2, .74])
        if kind == "beads":
            for k in range(2, N - 2, 3): parts.append((2 if stone else 1, lambda p, c=C[k]: ball(p, c + np.array([0, .025, 0]), .092)))
            parts += [(1, lambda p: np.hypot(np.hypot(*((p - c0) @ F.T)[:, :2].T) - .2, ((p - c0) @ F.T)[:, 2]) - .045), (2, lambda p: gem(p, c0, .18, F))]
        elif kind == "fangs":
            for k in range(6, N - 6, 3): parts.append((1, lambda p, c=C[k], a=t[k]: capsule(p, c, c + np.array([math.sin(a) * .3, .03, math.cos(a) * .3]) * (1.25 - .25 * abs(a)), .055, .006)))
            if stone: parts += [(2, lambda p: gem(p, c0 - np.array([0, -.02, .02]), .13, F)), (1, lambda p: np.hypot(np.hypot(*((p - c0) @ F.T)[:, :2].T) - .14, ((p - c0) @ F.T)[:, 2]) - .035)]
        elif kind == "disc":
            f = lambda p: (p - c0 - np.array([0, .0, .06])) @ F.T
            parts += [(1, lambda p: box2(np.hypot(*f(p)[:, :2].T), f(p)[:, 2], .31, .045, .03)), (1, lambda p: np.hypot(np.hypot(*f(p)[:, :2].T) - .29, f(p)[:, 2] - .04) - .04), (3, lambda p: np.hypot(np.abs(np.hypot(*f(p)[:, :2].T) - .2), f(p)[:, 2] - .035) - .022)]
            parts.append((2 if stone else 1, lambda p: gem(p, c0 + np.array([0, .05, .08]), .12, F)))
        elif kind == "three":
            for dx, dz in ((-.17, -.04), (.17, -.04), (0, .24)):
                c = c0 + np.array([dx, .02, dz]); parts += [(1, lambda p, c=c: np.hypot(np.hypot(*((p - c) @ F.T)[:, :2].T) - .14, ((p - c) @ F.T)[:, 2]) - .045), (2, lambda p, c=c: gem(p, c, .125, F))]
        else:
            c1 = c0 + np.array([0, .04, .08]); L = 1.35
            parts += [(2, lambda p: gem(p, c1, .24, F, L)), (1, lambda p: np.hypot((np.hypot(((p - c1) @ F.T)[:, 0], ((p - c1) @ F.T)[:, 1] / L) - .24), ((p - c1) @ F.T)[:, 2]) - .04)]
            for a in (.78, 2.36, 3.92, 5.5): parts.append((1, lambda p, a=a: ball((p - c1) @ F.T, (math.cos(a) * .24, math.sin(a) * .24 * L, .05), .06)))
    elif style in ("shard", "stone", "globe", "bar", "coin", "case"):
        if style == "shard":
            for (x, z, h, w, l) in ((0, 0, 1.5, .23, .1), (.3, .12, .8, .14, -.5), (-.28, .1, .95, .15, .45), (.08, .3, .55, .12, -.1)):
                R = rot(2, l); parts.append((2, lambda p, x=x, z=z, h=h, w=w, R=R: np.maximum((np.abs(((p - np.array([x, -.4, z])) @ R.T)[:, [0, 2]] @ np.array([[1, .5, -.5], [0, .866, .866]]))).max(1) - w, ((p - np.array([x, -.4, z])) @ R.T)[:, 1] + 1.4 * np.hypot(((p - np.array([x, -.4, z])) @ R.T)[:, 0], ((p - np.array([x, -.4, z])) @ R.T)[:, 2]) - h) * .55))
        elif style == "stone":
            G = rot(0, -.45) @ rot(2, .3); parts.append((2, lambda p: gem(p, (0, .16, .1), .55, G, 1.18)))
            if metal: parts.append((1, lambda p: np.hypot(np.hypot(((p - np.array([0, .16, .1])) @ G.T)[:, 0], ((p - np.array([0, .16, .1])) @ G.T)[:, 1] / 1.18) - .57, ((p - np.array([0, .16, .1])) @ G.T)[:, 2]) - .07))
        elif style == "globe": parts.append((5, lambda p: ball(p, (0, .16, .05), .52)))
        elif style == "coin":
            G = rot(0, -.35) @ rot(1, .35); f = lambda p: (p - np.array([0, .18, 0])) @ G.T
            parts += [(1, lambda p: np.maximum(box2(np.hypot(*f(p)[:, :2].T), f(p)[:, 2], .56, .055, .03), .13 - np.maximum(np.abs(f(p)[:, 0]), np.abs(f(p)[:, 1])))), (1, lambda p: np.hypot(np.hypot(*f(p)[:, :2].T) - .52, np.abs(f(p)[:, 2]) - .05) - .035), (3, lambda p: np.hypot(np.hypot(*f(p)[:, :2].T) - .32, np.abs(f(p)[:, 2]) - .05) - .022)]
        elif style == "bar":
            G = rot(1, .55); parts.append((1, lambda p: np.maximum(np.maximum(np.abs(((p - np.array([0, -.08, .05])) @ G.T)[:, 1]) - .2, np.abs(((p - np.array([0, -.08, .05])) @ G.T)[:, 0]) - .78 + .5 * ((p - np.array([0, -.08, .05])) @ G.T)[:, 1]), np.abs(((p - np.array([0, -.08, .05])) @ G.T)[:, 2]) - .36 + .5 * ((p - np.array([0, -.08, .05])) @ G.T)[:, 1]) * .8 - .02))
        else:
            G = rot(0, -.3) @ rot(1, .32); f = lambda p: (p - np.array([0, .34, -.05])) @ G.T
            rb = lambda q, a, b, r: box2(np.hypot(np.maximum(np.abs(q[:, 0]) - a + r, 0), np.maximum(np.abs(q[:, 1]) - a + r, 0)) + np.minimum(np.maximum(np.abs(q[:, 0]), np.abs(q[:, 1])) - a + r, 0) - r + 1, q[:, 2], 1, b, .02)
            parts += [(1, lambda p: np.maximum(rb(f(p), .74, .11, .14), -rb(f(p) - np.array([0, 0, .12]), .6, .1, .08))), (4, lambda p: rb(f(p), .62, .035, .06))]
            for sx in (-1, 1):
                for sy in (-1, 1): parts.append((1, lambda p, sx=sx, sy=sy: ball(f(p), (sx * .67, sy * .67, .1), .09)))
            scene.plane = f
    else:
        c0 = np.array([0, .16, 0]); f = lambda p: (p - c0) @ TILT.T; Rr = .56
        def band(p, a=.055, b=.13):
            q = f(p); r = np.hypot(q[:, 0], q[:, 1]); ang = np.arctan2(q[:, 0], q[:, 1]); top = np.clip(np.cos(ang), 0, 1) ** 3
            if style == "twist": k = ang * 5; u, v = r - Rr, q[:, 2]; return np.minimum(np.hypot(u - .055 * np.cos(k), v - .055 * np.sin(k)), np.hypot(u + .055 * np.cos(k), v + .055 * np.sin(k))) * .75 - .06
            if style == "gear": n = np.cos(ang * 10); return box2(r - Rr, q[:, 2], .13 + .06 * np.clip(n * 3, -1, 1), .1, .02) * .6
            if style == "nut": h = np.max(np.abs(np.stack([q[:, 0] * math.cos(t) + q[:, 1] * math.sin(t) for t in (0, math.pi / 3, 2 * math.pi / 3)])), 0); return np.maximum(np.maximum(h - .68, np.abs(q[:, 2]) - .2), .4 - r + .015 * np.cos(q[:, 2] * 60)) * .8 - .02
            if style == "plates": n = np.abs(((ang * 8 / (2 * math.pi)) % 1) - .5); return box2(r - Rr, q[:, 2], .07 + .04 * (n < .42), .17 + .03 * (n < .42), .03) * .6
            return box2(r - Rr, q[:, 2], a + (.03 * top if "crown" in style or style == "signet" else 0), b * (1 + (.5 * top if style == "signet" else .15 * top)), .045)
        parts.append((1, band))
        if style == "band":
            parts.append((3, lambda p: np.maximum(box2(np.hypot(*f(p)[:, :2].T) - Rr - .035, f(p)[:, 2], .03, .075, .02), .0 * p[:, 0] - .5)))
            for s in (-1, 1): parts.append((1, lambda p, s=s: np.hypot(np.hypot(*f(p)[:, :2].T) - Rr - .055, f(p)[:, 2] - s * .1) - .024))
        if "crown" in style:
            UP = rot(0, math.pi / 2); at = lambda x, y, z: (x, y, z)
            g = lambda p, c, r: gem(np.stack([(f(p) - np.array(c))[:, 0], -(f(p) - np.array(c))[:, 2], (f(p) - np.array(c))[:, 1]], 1), (0, 0, 0), r)
            parts += [(2, lambda p: g(p, (0, Rr + .24, 0), .23)), (1, lambda p: np.maximum(np.abs(np.hypot(f(p)[:, 0], f(p)[:, 2]) - .17 - .35 * (f(p)[:, 1] - Rr - .1)) - .025, np.abs(f(p)[:, 1] - Rr - .1) - .09))]
            for a in (.78, 2.36, 3.92, 5.5): parts.append((1, lambda p, a=a: capsule(f(p), (math.cos(a) * .17, Rr + .08, math.sin(a) * .17), (math.cos(a) * .22, Rr + .33, math.sin(a) * .22), .035, .028)))
            if style == "crown3":
                for s in (-1, 1): c = (s * .36, Rr - .05 + .03, 0); parts += [(2, lambda p, c=c: g(p, c, .11)), (1, lambda p, c=c: np.hypot(np.hypot(f(p)[:, 0] - c[0], f(p)[:, 2]) - .11, f(p)[:, 1] - c[1] + .02) - .03)]
        if style == "signet":
            parts += [(1, lambda p: box2(np.hypot(f(p)[:, 0], f(p)[:, 2] * 1.05), f(p)[:, 1] - Rr - .1, .3, .06, .03)), (1, lambda p: np.hypot(np.hypot(f(p)[:, 0], f(p)[:, 2] * 1.05) - .28, f(p)[:, 1] - Rr - .16) - .03)]
            if stone: parts.append((2, lambda p: gem(np.stack([f(p)[:, 0], -f(p)[:, 2], f(p)[:, 1] - Rr - .14], 1), (0, 0, 0), .2)))
        if style in ("row", "spikes"):
            n = 11 if style == "row" else 9
            for k in range(n):
                a = 2 * math.pi * k / n; d = (math.sin(a), math.cos(a))
                if style == "row": parts.append((2 if stone else 1, lambda p, d=d: gem(f(p), (d[0] * (Rr + .05), d[1] * (Rr + .05), 0), .1)))
                else: parts.append((1, lambda p, d=d, a=a: capsule(f(p), (d[0] * Rr, d[1] * Rr, 0), (d[0] * (Rr + .27) + .1 * d[1], d[1] * (Rr + .27) - .1 * d[0], .04), .065, .006)))
            if style == "spikes" and stone: parts.append((2, lambda p: gem(np.stack([f(p)[:, 0], -f(p)[:, 2], f(p)[:, 1] - Rr - .06], 1), (0, 0, 0), .16)))
    parts.append((0, cushion)); return parts
def env(d):
    """What the metal mirrors: a dark room, a tall warm window, a cool one behind, a strip of light above"""
    x, y, z = d.T; s = lambda v, a, b: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1)); e = np.full((len(d), 3), .05) + np.clip(y, 0, 1)[:, None] * np.array([.16, .17, .22]) + np.clip(-y, 0, 1)[:, None] * np.array([.05, .03, .03])
    w = s(-x, .25, .55) * s(y, -.15, .15) * s(z, -.2, .2); e += w[:, None] * np.array([2.0, 1.75, 1.4]); w = s(x, .6, .85) * s(y, -.3, .1); e += w[:, None] * np.array([.35, .5, .95]); w = s(y, .72, .9); return e + w[:, None] * np.array([1.3, 1.3, 1.35])
def draw(name, spec, icon=None, size=256, ss=2):
    metal, stone, style, *rest = spec; S = size * ss; parts = scene(metal, stone, style); M = np.array(METAL[metal or "gold"]); G = np.array(GEM[stone] if stone else (1, 1, 1.)); IN = np.array(GEM.get(rest[0]) if rest else M * .35); seed = zlib.crc32(name.encode()); cu = np.array(CUSHION[seed % len(CUSHION)])
    yy, xx = np.mgrid[:S, :S]; u, v = (xx.ravel() + .5) / S * 2 - 1, 1 - (yy.ravel() + .5) / S * 2; pit = .5 if not style.startswith("n-") else .82; f = np.array([0, -math.sin(pit), -math.cos(pit)]); up = np.array([0, math.cos(pit), -math.sin(pit)]); eye = -f * 5.2 + np.array([0, .02 if not style.startswith("n-") else -.3, .0]); zoom = .29 if style.startswith('n-') else .232; D = norm(f + (u * zoom)[:, None] * np.array([1., 0, 0]) + (v * zoom)[:, None] * up)
    def dist(p):
        d = parts[0][1](p)
        for _, g in parts[1:]: np.minimum(d, g(p), out=d)
        return d
    def march(D, t, live, steps, eps):
        hit = np.zeros(len(D), bool)
        for _ in range(steps):
            p = eye + D[live] * t[live, None]; d = dist(p); t[live] += d * .9; done = d < eps; hit[live[done]] = True; live = live[~done & (t[live] < 8)]
            if not len(live): break
        return hit
    # (first every eighth ray, stopping a little short of whatever it finds: the others start from there)
    K = 8; q = S // K; at = (np.arange(q) * K + K // 2); ci = (at[:, None] * S + at[None]).ravel(); tc = np.full(len(ci), 3.3); h = march(D[ci], tc, np.arange(len(ci)), 70, .034); tc = np.where(h, tc - .1, 9.).reshape(q, q)
    P9 = np.pad(tc, 1, constant_values=9.); tc = np.min([P9[1 + a:q + 1 + a, 1 + b:q + 1 + b] for a in (-1, 0, 1) for b in (-1, 0, 1)], 0); t = np.repeat(np.repeat(tc, K, 0), K, 1).ravel(); hit = march(D, t, np.nonzero(t < 8)[0], 60, 9e-4)
    h = np.nonzero(hit)[0]; p = eye + D[h] * t[h, None]; al = np.zeros(S * S); al[h] = 1; m = np.array([k for k, _ in parts])[np.argmin([g(p) for _, g in parts], 0)]
    e = 1.2e-3; n = norm(np.stack([dist(p + np.array(o) * e) - dist(p - np.array(o) * e) for o in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1)); I = D[h]; rf = I - 2 * (I * n).sum(1, keepdims=True) * n; nv = np.clip(-(I * n).sum(1), 0, 1); L = norm(np.array([-.55, .75, .5])); k = np.clip(n @ L, 0, 1)
    ao = np.clip(sum((dist(p + n * s)) / s for s in (.05, .13, .3)) / 3, .12, 1); sh = np.ones(len(p)); tt = np.full(len(p), .04)
    for _ in range(14): d = dist(p + L * tt[:, None]); sh = np.minimum(sh, np.clip(7 * d / tt, 0, 1)); tt += np.clip(d, .03, .3)
    sh = .3 + .7 * sh; c = np.zeros((len(p), 3)); rng = np.random.default_rng(seed)
    q = m == 1; hm = .5 + .5 * np.sin(p[q] @ np.array([31., 17, 23]) + 2 * np.sin(p[q] @ np.array([13., 29, 7]))); c[q] = M * (env(rf[q]) * (.72 + .1 * hm[:, None]) + (.12 + .5 * (k * sh)[q])[:, None] * .7) * ao[q][:, None] ** .7 + ((1 - nv[q]) ** 4)[:, None] * .3
    q = m == 3; c[q] = IN * (.5 + 1.1 * (k * sh)[q])[:, None] + (env(rf[q]) * .12) + IN * .25
    for mm in (2, 5):
        q = m == mm
        if not q.any(): continue
        eta = 1 / 1.6; ci = nv[q]; k2 = 1 - eta ** 2 * (1 - ci ** 2); T = eta * I[q] + (eta * ci - np.sqrt(k2))[:, None] * n[q]; b = T.copy(); b[:, 2] *= -1; b[:, 0] = np.sin(b[:, 0] * 5 + p[q][:, 0] * 6); b[:, 1] = np.sin(b[:, 1] * 6 + p[q][:, 1] * 5); inner = env(norm(b)); dark = G.max() < .3; F = (.05 + .95 * (1 - ci) ** 5)[:, None]
        if mm == 5: r = np.linalg.norm((p[q] - np.array([0, .16, .05]))[:, :2], axis=1); inner = (1.5 * np.exp(-(r / .28) ** 2) + .55 + .35 * np.sin(p[q][:, 0] * 9 + 3 * np.sin(p[q][:, 1] * 7)))[:, None] * np.ones(3)
        c[q] = G * (.22 + .95 * inner) + (G ** .5) * (.12 * (1 - ci))[:, None] + env(rf[q]) * (F + (.18 if dark else .1)) + G * .25 * ao[q][:, None]
    q = m == 0; w = .9 + .2 * np.sin(p[q][:, 0] * 90) * np.sin(p[q][:, 2] * 90); seam = np.exp(-((p[q][:, 1] + .62) / .028) ** 2); c[q] = cu * ((.28 + 1.1 * (k * sh)[q]) * w * ao[q] ** 1.2)[:, None] * 1.5 + (cu ** .6) * (((1 - nv[q]) ** 2.2) * .55 * ao[q])[:, None]; c[q] = c[q] * (1 - seam[:, None]) + seam[:, None] * np.array([.8, .58, .24]) * (.35 + .8 * k[q])[:, None]
    q = m == 4
    if q.any() and icon is not None:
        s = scene.plane(p[q]); ic = np.asarray(Image.fromarray((np.clip(icon[3:-3, 3:-3, :3], 0, 1) * 255).astype(np.uint8)).resize((464, 464), Image.BICUBIC).filter(ImageFilter.UnsharpMask(4, 90, 0)), np.float32) / 255
        X, Y = np.clip((s[:, 0] / .6 + 1) / 2 * 463, 0, 463).astype(int), np.clip((1 - s[:, 1] / .6) / 2 * 463, 0, 463).astype(int); glare = np.clip(1 - np.abs(s[:, 0] * .8 + s[:, 1] - .42) / .13, 0, 1) * .1 + np.clip(1 - np.abs(s[:, 0] * .8 + s[:, 1] - .12) / .04, 0, 1) * .07; edge = np.clip((.6 - np.maximum(np.abs(s[:, 0]), np.abs(s[:, 1]))) / .09, 0, 1); c[q] = ic[Y, X] ** 1.05 * (.45 + .6 * edge)[:, None] * 1.05 + glare[:, None]
    c = np.where(c > .75, .75 + (1 - np.exp(-(c - .75) * 1.6)) * .25, c); im = np.zeros((S * S, 4)); im[h, :3] = np.clip(c, 0, 1) ** .92; im[:, 3] = al; im[:, :3] *= al[:, None]
    im = im.reshape(size, ss, size, ss, 4).mean((1, 3)); a = im[..., 3:]; im[..., :3] = np.where(a > 1e-3, im[..., :3] / np.maximum(a, 1e-3), 0); return Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8), "RGBA")
def icons():
    T = WR.tab(); ap = {r["ID"]: int(r["DefaultIconFileDataID"] or 0) for r in WR.MD.table("ItemAppearance")}; it = {int(r["ID"]): int(r["IconFileDataID"] or 0) for r in WR.MD.table("Item")}
    return lambda i: WR.R.load_tex(ap.get(T["im"].get(i, ""), 0) or it.get(i, 0) or 0)
if __name__ == "__main__":
    k, n = map(int, (sys.argv[1] if len(sys.argv) > 1 else "0/1").split("/")); only = set(map(int, sys.argv[2:])); T = WR.tab(); icon = icons(); todo = []
    for l in open(os.path.join(WR.CACHE, "t", "cards.tsv"), encoding="utf-8"):
        r = l.rstrip("\n").split("\t")
        if r[1] != "1" or r[17] or r[18] == "mythic": continue
        i = int(r[16])
        if (i in only) if only else (r[4] in SPEC or T["slot"].get(i) not in WR.SLOT): todo.append((i, r[4]))
    for i, name in sorted(todo)[k::n]:
        try:
            ic = icon(i); s = SPEC.get(name) or ("gold" if zlib.crc32(name.encode()) % 2 else "silver", None, "case")
            if s[2] == "case" and ic is None: print(i, name, "no icon"); continue
            draw(name, s, ic).save(os.path.join(OUT, "worn-%d.png" % i))
        except Exception as e: import traceback; traceback.print_exc(limit=-1); print(i, name, repr(e)[:150])
