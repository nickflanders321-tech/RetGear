"""The pack fronts' frames, one per kit of kits.py, and the six broken pieces of each (used by art_packfronts.py).

Everything is drawn in a pack cell's own units: 256 x 384, the frame between y 30 and 354, the tear line at y 62.
frame(kit, place) -> (the svg behind the boss, the svg in front of the boss). bits(kit) -> six svgs of 128 x 128.
"""
import math, random, re, zlib
import xml.etree.ElementTree as ET
from kits import mat, ring, rect, gear, rivets, material
X0, X1, Y0, Y1 = 2, 254, 30, 354; OUT = rect(X0, Y0, X1 - X0, Y1 - Y0)
EXTRA = "".join([
    material("gilt", (206, 152, 62), .06, ".05", 48, k1=.03, bl=1.3, ss=4, sc=1.1, se=18, lc="#fff2c0"), material("argent", (150, 160, 180), .06, ".05", 49, k1=.03, bl=1.3, ss=4, sc=1.1, se=18, lc="#ffffff"),   # materials kits.py doesn't have
    material("leaf", (64, 128, 48), .34, ".04", 31, k1=.5, ss=4, sc=.5, lc="#f0ffb0"), material("vine", (92, 74, 40), .4, ".03 .3", 32, k1=.8, sc=.25, lc="#fff0b0"),
    material("thorn", (110, 72, 46), .4, ".2 .04", 33, k1=.7, sc=.35, lc="#ffe0b8"), material("darkiron", (52, 50, 60), .16, ".6", 34, sc=1.0, lc="#d8c8ff"), material("jade", (62, 138, 112), .2, ".07", 35, k1=.4, sc=1.0, lc="#d8ffe8"),
    material("snow", (232, 242, 255), .1, ".08", 36, k1=.5, ss=3, sc=.3, lc="#ffffff", so=.5), material("ice", (128, 190, 236), .26, ".05", 37, k1=.3, ss=7, sc=1.3, se=22, lc="#ffffff"), material("ember", (232, 108, 24), .5, ".06", 38, k1=.5, sc=.8, lc="#ffe08a"),
    material("pumpkin", (222, 112, 24), .2, ".12 .02", 39, k1=.4, sc=.6, lc="#ffe6b0"), material("rose", (206, 54, 92), .2, ".06", 40, k1=.4, sc=.6, lc="#ffdbe8"), material("lacquer", (170, 28, 30), .1, ".3", 41, sc=1.2, se=26, lc="#ffe0c0"),
    material("coralred", (214, 92, 78), .3, ".12", 42, k1=.8, sc=.7, lc="#ffe6d8"), material("pearl", (228, 222, 236), .12, ".04", 43, k1=.2, ss=7, sc=1.2, se=20, lc="#ffffff"), material("feather", (170, 58, 34), .3, ".02 .3", 44, k1=.4, sc=.3, lc="#ffe0b0"),
    material("pine", (34, 92, 52), .34, ".3", 45, k1=.8, ss=4, sc=.2, lc="#d8ffd8"), material("slate", (84, 92, 104), .34, ".06", 46, k1=.8, sc=.4, lc="#dceaff"), material("redwood", (128, 52, 34), .36, ".012 .22", 47, k1=.5, sc=.35, lc="#ffd0a0"),
])
rnd = lambda seed: random.Random(seed)
def P(pts, close=True): return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in pts) + ("z" if close else "")
def path(d, extra=""): return f'<path d="{d}" {extra}/>'
def line(d, w, extra=""): return f'<path d="{d}" fill="none" stroke="#000" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'
def glow(d, c, w=3, blur=3, o=1): return f'<g fill="none" stroke="{c}" opacity="{o}"><path d="{d}" stroke-width="{w * 2.4}" style="filter:blur({blur}px)"/><path d="{d}" stroke-width="{w}" style="filter:blur(.7px)"/><path d="{d}" stroke="#fff" stroke-opacity=".75" stroke-width="{w * .36}"/></g>'
def at(x, y, s=1, r=0, body="", sx=None): return f'<g transform="translate({x} {y}) rotate({r}) scale({sx if sx is not None else s} {s})">{body}</g>'
def flip(body, w=256):
    """The same thing on the other side. Chrome draws a lit material black inside a mirrored group, so the mirroring goes inside each lit piece."""
    def go(e, w):
        t = re.fullmatch(r"translate\(([-.\d]+) ([-.\d]+)\) rotate\(([-.\d]+)\) scale\(([-.\d]+) ([-.\d]+)\)", e.get("transform") or "")
        if e.tag == "g" and t:
            x, y, r, sx, sy = map(float, t.groups()); e.set("transform", f"translate({w - x:g} {y:g}) rotate({-r:g}) scale({sx:g} {sy:g})"); e[:] = [go(c, 0) for c in e]; return e
        if e.tag == "g" and not e.get("transform") and not e.get("filter"): e[:] = [go(c, w) for c in e]; return e
        if e.tag == "g" and e.get("filter") and not e.get("transform"):
            if e.find(".//*[@filter]") is not None: e[:] = [go(c, w) for c in e]; return e
            g = ET.Element("g", transform=f"translate({w} 0) scale(-1 1)"); g[:] = list(e); e[:] = [g]; return e
        g = ET.Element("g", transform=f"translate({w} 0) scale(-1 1)"); g.append(e); return g
    return "".join(ET.tostring(go(c, w), encoding="unicode") for c in ET.fromstring(f"<r>{body}</r>"))
def both(body): return body + flip(body)
def rough(pts, amp, step, seed):
    """An outline with a stone's broken edge"""
    r = rnd(seed); out = []
    for (x, y), (x2, y2) in zip(pts, pts[1:] + pts[:1]):
        L = math.hypot(x2 - x, y2 - y); n = max(1, int(L / step))
        for i in range(n):
            t = i / n; nx, ny = (y2 - y) / (L or 1), (x - x2) / (L or 1); a = r.uniform(-amp, amp); out.append((x + (x2 - x) * t + nx * a, y + (y2 - y) * t + ny * a))
    return P(out)
def leaf(l=26, w=9): return f"M0 0C{l*.3} {-w} {l*.7} {-w*.9} {l} 0C{l*.7} {w*.9} {l*.3} {w} 0 0z"
def leaves(spots, m="leaf"): return mat(m, "".join(at(x, y, s, a, path(leaf())) for x, y, s, a in spots))
def crystal(h=40, w=12): return P([(-w, 0), (-w * .8, -h * .7), (-w * .1, -h), (w * .8, -h * .62), (w, 0)])
def facets(h=40, w=12): return f'<path d="M{-w*.1} {-h}L{w*.15} {-h*.6}L{w*.1} 0" stroke="#fff" stroke-opacity=".55" stroke-width="1" fill="none"/><path d="M{w*.15} {-h*.6}L{w*.8} {-h*.62}L{w} 0H{w*.1}z" fill="#000" fill-opacity=".22"/>'
def gem(x, y, h, w, r, m="crystal"): return at(x, y, 1, r, mat(m, path(crystal(h, w))) + facets(h, w))
def skull(x, y, s=1, m="bone", r=0): return at(x, y, s, r, mat(m, path("M0 -17C-13 -17 -17 -8 -16 1C-15 8 -10 9 -9 12V18H9V12C10 9 15 8 16 1C17 -8 13 -17 0 -17z")) + '<g fill="#0c0810"><ellipse cx="-6.5" cy="0" rx="4.6" ry="5.2"/><ellipse cx="6.5" cy="0" rx="4.6" ry="5.2"/><path d="M0 4l3 6h-6z"/><path d="M-4 13v5M0 13v5M4 13v5" stroke="#0c0810" stroke-width="1.4"/></g>')
def chain(x0, y0, x1, y1, m="iron", s=1):
    n = max(2, int(math.hypot(x1 - x0, y1 - y0) / (9.5 * s))); a = math.degrees(math.atan2(y1 - y0, x1 - x0)); o = ""
    for i in range(n + 1):
        t = i / n; o += at(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, s, a, '<rect x="-7" y="-4" width="14" height="8" rx="4" fill="none" stroke="#000" stroke-width="3"/>' if i % 2 else path("M-6 -1.6h12v3.2h-12z"))
    return mat(m, o)
def lantern(x, y, c="#ffb84a", s=1): return at(x, y, s, 0, f'<circle cx="0" cy="15" r="22" fill="{c}" opacity=".35" style="filter:blur(8px)"/>' + mat("iron", '<path d="M-1 -14h2v12h-2z M-8 -2h16l3 5h-22z M-9 26h18l-3 4h-12z"/>' + "".join(f'<path d="M{q} 3h2v23h-2z"/>' for q in (-9, -1, 7))) + f'<path d="M-7 4h14v21h-14z" fill="{c}" style="filter:blur(1.5px)" opacity=".9"/><circle cx="0" cy="15" r="4" fill="#fff8d8" style="filter:blur(1px)"/>' + mat("iron", '<path d="M-9 3h2v23h-2z M7 3h2v23h-2z"/>'))
def torch(x, y, c="#ff9a3a", s=1): return at(x, y, s, 0, f'<circle cx="0" cy="-10" r="20" fill="{c}" opacity=".4" style="filter:blur(8px)"/>' + mat("iron", '<path d="M-6 0h12l-3 20h-6z"/>') + f'<path d="M0 -26C8 -14 8 -8 5 0H-5C-9 -8 -3 -12 0 -26z" fill="{c}" style="filter:blur(1px)"/><path d="M0 -15C4 -9 4 -5 2 0H-2C-5 -5 -1 -8 0 -15z" fill="#fff4c0" style="filter:blur(.8px)"/>')
def star(x, y, r, n=5, k=.42, rot=-90): return P([(x + (r if i % 2 == 0 else r * k) * math.cos(math.radians(rot + i * 180 / n)), y + (r if i % 2 == 0 else r * k) * math.sin(math.radians(rot + i * 180 / n))) for i in range(n * 2)])
def heart(x, y, s): return f"M{x} {y+s*.95}C{x-s*1.5} {y-s*.1} {x-s*.75} {y-s*1.15} {x} {y-s*.35}C{x+s*.75} {y-s*1.15} {x+s*1.5} {y-s*.1} {x} {y+s*.95}z"
def flake(x, y, r, c="#fff", w=1.6):
    o = ""
    for i in range(6):
        o += f'<g transform="translate({x} {y}) rotate({i*60})"><path d="M0 0V{-r}M0 {-r*.55}l{r*.28} {-r*.25}M0 {-r*.55}l{-r*.28} {-r*.25}M0 {-r*.8}l{r*.16} {-r*.15}M0 {-r*.8}l{-r*.16} {-r*.15}"/></g>'
    return f'<g stroke="{c}" stroke-width="{w}" stroke-linecap="round" fill="none">{o}</g>'
def branch(x, y, a, L, w, seed, depth=3):
    """A coral's or a dead tree's branching arms"""
    r = rnd(seed); o = []
    def go(x, y, a, L, w, d):
        x2, y2 = x + L * math.cos(a), y + L * math.sin(a); o.append(line(f"M{x:.1f} {y:.1f}Q{(x+x2)/2+r.uniform(-3,3):.1f} {(y+y2)/2+r.uniform(-3,3):.1f} {x2:.1f} {y2:.1f}", w))
        if d:
            for s in (-1, 1): go(x2, y2, a + s * r.uniform(.3, .65), L * r.uniform(.62, .85), w * .72, d - 1)
    go(x, y, a, L, w, depth); return "".join(o)
def spikes(d0, d1, n, h, m="iron"):  # a row of spikes from d0 to d1, pointing h
    return mat(m, "".join(path(P([(d0[0] + (d1[0] - d0[0]) * (i + a) / n + (h[0] if a == .5 else 0), d0[1] + (d1[1] - d0[1]) * (i + a) / n + (h[1] if a == .5 else 0)) for a in (.12, .5, .88)])) for i in range(n)))
def thornvine(pts, w, seed, m="thorn", k=1.0):
    """A thick briar through the points, thorns on both sides"""
    r = rnd(seed); d = f"M{pts[0][0]} {pts[0][1]}" + "".join(f"Q{pts[i][0]} {pts[i][1]} {(pts[i][0]+pts[i+1][0])/2 if i+2 < len(pts) else pts[i+1][0]} {(pts[i][1]+pts[i+1][1])/2 if i+2 < len(pts) else pts[i+1][1]}" for i in range(1, len(pts) - 1)); o = ""
    for i in range(len(pts) - 1):
        (x, y), (x2, y2) = pts[i], pts[i + 1]; a = math.atan2(y2 - y, x2 - x); L = math.hypot(x2 - x, y2 - y)
        for j in range(max(1, int(L / 17))):
            t = (j + r.random() * .6 + .2) / max(1, int(L / 17)); s = r.choice((-1, 1)); q = r.uniform(12, 20) * k; bx, by = x + (x2 - x) * t, y + (y2 - y) * t; na = a + s * math.pi / 2; o += path(P([(bx - 4 * math.cos(a), by - 4 * math.sin(a)), (bx + q * math.cos(na + .35 * s), by + q * math.sin(na + .35 * s)), (bx + 4 * math.cos(a), by + 4 * math.sin(a))]))
    return mat(m, o + line(d, w))
RIM = lambda d, c="#000", o=.75, w=9: f'<path d="{d}" fill="none" stroke="{c}" stroke-opacity="{o}" stroke-width="{w}" style="filter:blur(4px)"/>'      # the frame's shade on the picture

# ---- the sixteen kits ---------------------------------------------------------------------------------------------------------------
def f_timber(p):
    win = "M27 354V92L64 54H192L229 92V354z"
    s = RIM(win) + mat("wood", path("M2 30h25v324h-25z M229 30h25v324h-25z") + path("M27 52V100L74 52z M229 52V100L182 52z") + path("M0 28h256v29h-256z"))
    s += mat("iron", path("M0 88h30v11h-30z M226 88h30v11h-30z M0 262h30v11h-30z M226 262h30v11h-30z")) + mat("brass", rivets([(7, 93), (22, 93), (234, 93), (249, 93), (7, 267), (22, 267), (234, 267), (249, 267), (14, 45), (242, 45), (76, 45), (180, 45)], 2.8))
    if p == "Excavation Site: Wetlands":
        s += leaves([(6, 58, 1, 60), (24, 56, .9, 100), (200, 56, .9, 80), (240, 58, 1.1, 110), (226, 56, .7, 130), (12, 180, .8, -60), (246, 214, .8, -120), (8, 200, .7, 200)]) + mat("moss", path("M0 33q16 -5 34 0q18 -4 30 1l-4 9q-12 6 -20 0q-10 7 -18 1q-12 6 -22 0z M186 33q20 -5 36 0q18 -4 34 0v10q-12 7 -20 0q-14 8 -24 1q-14 4 -22 0z"))
        pick = at(228, 330, 1, 24, mat("wood", path("M-3 -84h6v96h-6z")) + mat("iron", path("M-34 -76Q0 -98 34 -76L30 -72Q0 -84 -30 -72z M-6 -90h12v14h-12z"))); return s, pick + mat("sandstone", path("M0 354V330Q14 318 30 328Q44 334 50 354z")) + '<g fill="none" stroke="#3c2a12" stroke-width="2" opacity=".7"><path d="M12 338q10 -8 20 0q-10 8 -20 0M22 334v10"/></g>'
    return s + chain(200, 58, 200, 74, "iron", .7), lantern(206, 84, "#ffb84a", .8) + at(22, 336, 1, 0, mat("wood", path("M-22 22V-6Q-24 -16 -18 -24H18Q24 -16 22 -6V22z")) + mat("iron", path("M-24 -14h48v6h-48z M-25 6h50v6h-50z")))
def f_gear(p):
    win = "M46 44h164l24 28v282h-212v-282z"
    s = RIM(win) + mat("iron", ring(OUT, win)) + mat("copper", path("M8 92h11v196h-11z M237 84h11v204h-11z")) + mat("brass", path("M5 128h17v9h-17z M5 214h17v9h-17z M234 128h17v9h-17z M234 214h17v9h-17z") + gear(28, 56, 27) + gear(232, 52, 20, 10) + gear(16, 300, 20, 10) + gear(238, 310, 27))
    s += '<g fill="#101820"><circle cx="28" cy="56" r="9"/></g><circle cx="28" cy="56" r="7" fill="#7dffd8" style="filter:blur(1px)" opacity=".85"/>' + mat("brass", rivets([(60, 37), (92, 37), (128, 37), (164, 37), (196, 37)], 2.6)); return s, ""
def f_gothic(p):
    win = "M27 354V172C27 108 84 78 128 46C172 78 229 108 229 172V354z"; wo, wi = "M21 354V170C21 102 80 72 128 38C176 72 235 102 235 170V354z", "M28 354V172C28 109 85 79 128 48C171 79 228 109 228 172V354z"
    m = {"Shadowfang Keep": "slate", "Scholomance": "stone", "Ruins of Lordaeron": "slate"}.get(p, "stone"); s = RIM(win) + mat(m, ring(OUT, win)) + mat({"Scholomance": "gilt", "Ruins of Lordaeron": "argent"}.get(p, "argent"), ring(wo, wi)); f = ""
    if p == "Shadowfang Keep": s += at(38, 66, 1, 0, f'<circle r="15" fill="#cfe0ff" style="filter:blur(6px)" opacity=".7"/>' + mat("silver", path("M6 -13A14 14 0 1 0 6 13A11 11 0 1 1 6 -13z"))) + at(218, 66, 1, 0, mat("silver", path("M-12 -14L-5 -6H5L12 -14L13 2L4 14H-4L-13 2z")) + '<path d="M-7 -1l5 3l-5 1z M7 -1l-5 3l5 1z" fill="#ffe28a"/>'); f = mat("slate", path("M0 354V318h12v8h10v-8h12v36z M256 354V318h-12v8h-10v-8h-12v36z"))
    elif p == "Scholomance":
        c = lambda x, h: f'<circle cx="{x}" cy="{h-10}" r="16" fill="#b6ff7a" opacity=".45" style="filter:blur(6px)"/>' + mat("bone", path(f"M{x-6} 354V{h+4}q3 -5 6 -1q4 -4 6 1V354z")) + f'<path d="M{x} {h-16}C{x+6} {h-6} {x+5} {h} {x} {h+1}C{x-5} {h} {x-5} {h-6} {x} {h-16}z" fill="#c8ff8a"/><path d="M{x} {h-9}C{x+3} {h-4} {x+2} {h} {x} {h}C{x-2} {h} {x-3} {h-4} {x} {h-9}z" fill="#fff"/>'
        s += skull(38, 66, .9) + skull(218, 66, .9); f = c(13, 312) + c(29, 330) + c(243, 306) + c(227, 328)
    elif p == "Ruins of Lordaeron": s += mat("silver", path("M38 50l5 10h11l-9 7l4 11l-11 -7l-11 7l4 -11l-9 -7h11z M218 50l5 10h11l-9 7l4 11l-11 -7l-11 7l4 -11l-9 -7h11z")); f = mat("darkiron", "".join(path(f"M{x} 354V{y}l3 -11l3 11V354z") for x, y in ((3, 312), (14, 318), (25, 324), (225, 324), (236, 318), (247, 312))) + path("M0 328h34v4h-34z M222 328h34v4h-34z"))
    else: s += skull(38, 66, 1, "stone") + skull(218, 66, 1, "stone") + glow("M8 130l6 14l-5 12l8 18l-6 20 M248 120l-7 16l6 14l-8 20l6 14", "#b05cff", 1.6, 3, .9)
    return s, f
def f_scarlet(p):
    win = "M29 354V146A99 92 0 0 1 227 146V354z"; fl = "<path d='M{0} {1}c-7 8-7 14 0 22c7-8 7-14 0-22zM{0} {1}m-3 20c-8-10-16-4-12 4c4 3 9 0 12-4zm6 0c8-10 16-4 12 4c-4 3-9 0-12-4zm-9 6h12v5h-12z'/>"
    s = RIM(win) + mat("crimson", ring(OUT, win)) + mat("gilt", ring("M23 354V146A105 98 0 0 1 233 146V354z", "M30 354V146A98 91 0 0 1 226 146V354z") + fl.format(30, 40) + fl.format(226, 40) + path("M2 31h252v4h-252z"))
    ban = mat("cloth", path("M2 236h22v92l-11 -10l-11 10z")) + mat("gold", path("M1 232h24v5h-24z M10 250h6v12h9v6h-9v26h-6v-26h-9v-6h9z")); return s, both(ban)
def f_dragon(p):
    win = "M36 74l34 -28h116l34 28v280h-184z"; sp = "".join(path(f"M{x} {y}l{25*k} 10l{-25*k} 13z") for y in range(98, 330, 31) for x, k in ((3, 1), (253, -1)))
    s = RIM(win) + mat("darkiron", ring(OUT, win)) + mat("scale", sp) + mat("gold", both(path("M2 30h46l-46 46z")) + path("M100 30h56l-14 16h-28z")); claw = mat("scale", path("M0 354V322Q12 306 24 314Q38 312 42 326Q52 330 50 354z")) + mat("bone", path("M20 316q10 4 12 20q-10 -4 -14 -12z M38 326q9 6 9 20q-9 -5 -12 -14z M4 318q8 6 8 20q-8 -4 -10 -12z")); return s, both(claw)
def f_lava(p):
    win = rough([(26, 354), (24, 270), (30, 190), (24, 120), (48, 74), (96, 52), (160, 50), (208, 74), (232, 124), (226, 190), (232, 280), (228, 354)], 6, 13, 5 if p == "Ragefire Chasm" else 8); cr = "M10 330l6 -26l-5 -22l8 -24l-9 -30l7 -26l-6 -30 M246 336l-7 -24l6 -30l-8 -22l7 -34l-5 -28 M30 74l22 -20l26 -6l18 -10 M226 78l-18 -22l-28 -8l-20 -10"
    s = glow(win, "#ff6a1e", 5, 6) + mat("basalt", ring(OUT, win)) + glow(cr, "#ff7a22", 1.8, 3)
    if p == "Blackrock Depths": s += mat("darkiron", path("M0 31h256v13h-104l-24 14l-24 -14H0z")) + mat("brass", rivets([(12, 37), (44, 37), (76, 37), (180, 37), (212, 37), (244, 37)], 2.4) + path("M128 34l9 9l-9 9l-9 -9z"))
    rock = mat("basalt", path("M0 354V316L14 306L24 320L36 316L46 334L56 354z")) + glow("M8 346l8 -16l12 2l8 14", "#ff7a22", 1.6, 3); return s, both(rock)
def f_vine(p):
    win = rough([(28, 354), (22, 280), (26, 200), (24, 130), (54, 76), (104, 54), (156, 54), (204, 78), (232, 134), (228, 210), (234, 290), (226, 354)], 4, 12, 3); m = "moss" if p == "Wailing Caverns" else "crystal"
    s = RIM(win) + mat("moss", ring(OUT, win)); v = "M10 356C34 300 -6 250 16 200C36 150 0 120 30 78C52 46 96 58 128 40"; s += both(mat("vine", line(v, 9) + line("M22 356C-6 310 32 270 10 226C-4 176 34 150 14 104C16 60 60 54 96 40", 5)))
    if p == "Wailing Caverns": s += leaves([(20, 100, 1, 30), (30, 84, 1.1, -20), (12, 160, 1, 10), (22, 214, .9, -30), (14, 280, 1, 30), (66, 54, 1, 20), (92, 48, .9, 60), (170, 50, 1, 120), (200, 60, 1.1, 60), (234, 96, 1, 150), (242, 166, 1, 170), (236, 226, 1, 210), (246, 286, 1, 150)]); f = leaves([(0, 350, 2, -50), (6, 354, 1.9, -20), (0, 336, 1.4, -75), (256, 350, 2, 230), (250, 354, 1.9, 200), (256, 336, 1.4, 255)])
    else: s += "".join(gem(x, y, h, w, r) for x, y, h, w, r in ((14, 120, 34, 9, 60), (8, 210, 30, 8, 80), (244, 140, 34, 9, -60), (248, 230, 30, 8, -84), (52, 54, 26, 8, 150), (204, 54, 26, 8, 210))); f = "".join(gem(x, 356, h, w, r) for x, h, w, r in ((10, 56, 12, -8), (30, 38, 10, 14), (-2, 34, 9, -20), (246, 58, 12, 8), (226, 36, 10, -14)))
    return s, f
def f_coral(p):
    if p == "Blackfathom Deeps": win = "M128 48C196 48 232 96 230 160C228 210 236 260 226 354H30C20 260 28 210 26 160C24 96 60 48 128 48z"
    else: win = "M28 354V120H44V92H64V70H92V52H164V70H192V92H212V120H228V354z"
    s = RIM(win) + mat("coralmat" if p == "Blackfathom Deeps" else "jade", ring(OUT, win))
    if p == "Blackfathom Deeps": s += mat("coralred", branch(10, 170, -1.2, 26, 7, 4) + branch(8, 92, -.6, 18, 6, 9, 2) + branch(246, 190, -1.9, 26, 7, 6) + branch(250, 104, -2.4, 18, 6, 2, 2)) + mat("pearl", rivets([(60, 44), (128, 40), (196, 44), (22, 220), (236, 236)], 5)); f = mat("coralred", branch(18, 360, -1.75, 24, 9, 11) + branch(238, 360, -1.35, 24, 9, 21)) + mat("pearl", path(star(40, 344, 13)) )
    else: s += mat("gold", ring("M22 354V114H38V86H58V64H86V46H170V64H198V86H218V114H234V354z", "M28 354V120H44V92H64V70H92V52H164V70H192V92H212V120H228V354z") ) + at(128, 40, .8, 0, mat("gold", path("M-16 -8Q0 -16 16 -8L12 8Q0 14 -12 8z"))) + '<g fill="#7effe0" style="filter:blur(.6px)"><circle cx="122" cy="39" r="2"/><circle cx="134" cy="39" r="2"/></g>' + leaves([(8, 200, 1.1, -70), (12, 214, 1, -40), (246, 180, 1.1, 250), (244, 198, 1, 220)]); f = "".join(f'<g opacity=".85" transform="translate({x} 356)">' + mat("leaf", path(f"M-5 0C-14 -20 6 -34 -4 -{h}C10 -{h-14} 12 -22 5 0z")) + "</g>" for x, h in ((10, 62), (26, 44), (246, 66), (230, 42)))
    bub = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#d8ffff" fill-opacity=".14" stroke="#e8ffff" stroke-opacity=".75" stroke-width="1"/><circle cx="{x-r*.3}" cy="{y-r*.35}" r="{r*.22}" fill="#fff"/>' for x, y, r in ((48, 250, 6), (40, 226, 3.5), (54, 208, 2.5), (208, 280, 5), (216, 256, 3), (206, 238, 2.2))); return s, f + bub
def f_prison(p):
    win = "M28 354V56H228V354z"; bars = "".join(path(d) for d in ("M50 50h7v304h-7z", "M199 50h7v304h-7z")) + line("M88 50C88 120 70 150 72 220S86 320 86 354", 7) + line("M168 50C168 120 186 150 184 220S170 320 170 354", 7) + path("M28 82h200v7h-200z")
    stone = "stone" if p == "The Stockade" else "slate"; joints = "M2 86h26M2 126h26M2 166h26M2 206h26M2 246h26M2 286h26M2 326h26M14 86v40M14 166v40M14 246v40M14 326v28"; s = RIM(win) + mat("iron", bars) + mat(stone, ring(OUT, win)) + f'<g fill="none" stroke="#000" stroke-opacity=".5" stroke-width="2">{both(path(joints))}</g>' + mat("darkiron", path("M0 31h256v20h-256z")) + mat("iron", rivets([(12, 41), (42, 41), (72, 41), (102, 41), (154, 41), (184, 41), (214, 41), (244, 41)], 3))
    if p == "The Stockade": s += at(128, 42, 1, 0, mat("brass", path("M-13 -8h26v18q-13 8 -26 0z")) + '<path d="M0 -3a4 4 0 0 1 2 7l2 6h-8l2 -6a4 4 0 0 1 2 -7z" fill="#120a04"/>')
    else: s += mat("moss", path("M0 50q14 8 26 0q6 12 -4 18q-12 8 -22 -2z M256 50q-16 9 -30 0q-4 14 6 20q14 6 24 -4z")) + spikes((0, 32), (256, 32), 13, (0, -9))
    f = both(chain(8, 196, 26, 350, "iron", .95)); f += (mat("iron", '<circle cx="22" cy="340" r="17"/>') if p == "The Stockade" else "") ; return s, f
def f_arcane(p):
    win = "M30 354V212C10 170 26 112 74 82Q96 60 128 48Q160 60 182 82C230 112 246 170 226 212V354z"; s = RIM(win) + mat("marble", ring(OUT, win)) + mat("gilt", f'<path d="{win}" fill="none" stroke="#000" stroke-width="5"/>') + "".join(gem(x, y, h, w, r) for x, y, h, w, r in ((16, 72, 34, 9, -14), (34, 62, 24, 7, 14), (240, 72, 34, 9, 14), (222, 62, 24, 7, -14)))
    s += '<g fill="none" stroke="#e8b8ff" opacity=".8" style="filter:drop-shadow(0 0 3px #b45cff)"><circle cx="128" cy="164" r="84" stroke-width="1.6"/><circle cx="128" cy="164" r="74" stroke-width="1" stroke-dasharray="2 7"/>' + "".join(f'<g transform="rotate({i*30} 128 164)"><path d="M124 84l4 -5l4 5l-4 5zM128 89v5" stroke-width="1.4"/></g>' for i in range(12)) + "</g>"; f = "".join(gem(x, y, h, w, r) for x, y, h, w, r in ((12, 356, 60, 13, -6), (32, 356, 38, 10, 12), (244, 356, 60, 13, 6), (224, 356, 38, 10, -12))); return s, f
def f_thorn(p):
    win = rough([(30, 354), (24, 270), (34, 190), (26, 130), (58, 78), (112, 56), (170, 58), (214, 86), (230, 140), (222, 200), (232, 280), (226, 354)], 5, 14, 13); bone = p == "Razorfen Downs"; m = "bone" if bone else "thorn"; s = RIM(win) + mat("slate" if bone else "hide", ring(OUT, win))
    s += thornvine([(-4, 330), (30, 270), (2, 210), (32, 150), (8, 96), (70, 40), (140, 62)], 13, 5, "thorn" if not bone else "thorn") + thornvine([(260, 340), (226, 280), (254, 220), (224, 160), (250, 100), (190, 38), (116, 52)], 13, 9)
    if bone: s += skull(26, 60, 1) + skull(230, 60, 1); f = both(skull(20, 336, 1.15, r=-8) + mat("ice", path("M0 354V322l8 14l6 -22l8 24l8 -12l6 28z")))
    else: s += mat("bone", both(path("M4 74C6 48 28 38 50 44C34 48 26 60 26 78Q14 84 4 74z"))); f = thornvine([(-6, 300), (26, 322), (20, 352), (60, 372)], 11, 3) + thornvine([(262, 306), (232, 326), (238, 350), (196, 372)], 11, 8)
    return s, f
def f_orc(p):
    win = "M34 354L26 96L56 58H200L230 96L222 354z"; k = p == "Blackrock Spire"; wood = "wood" if p != "Blackrock Spire" else "darkiron"; s = RIM(win) + mat("hide" if p == "Blackmaw Hold" else wood, ring(OUT, win)) + mat("darkiron", path("M0 31h256v24h-256z")) + spikes((0, 55), (256, 55), 11, (0, 13), "iron") + mat("iron", rivets([(14, 42), (52, 42), (204, 42), (242, 42)], 3))
    s += mat("cloth" if k else "hide", both("".join(path(f"M0 {y}l30 8v10l-30 -8z") for y in (120, 142, 240, 262)))) + mat("bone", both(path("M6 104C-4 74 10 44 40 34C28 52 26 70 34 92C26 106 14 110 6 104z")))
    if p == "Krol'dok Stronghold": s += skull(128, 44, .85)
    elif k: s += at(128, 43, 1, 0, mat("crimson", path("M-20 -9L0 -13L20 -9L12 6L0 14L-12 6z")) + '<path d="M-9 -3l6 3l-6 2zM9 -3l-6 3l6 2z" fill="#ffd36b"/>') + glow("M10 300l6 -20l-5 -18 M246 310l-6 -22l6 -20", "#ff5a1e", 1.6, 3)
    else: s += at(128, 44, 1, 0, mat("bone", "".join(path(f"M{x} -8q5 12 -1 {q}q-6 -10 1 {-q}z") for x, q in ((-14, 18), (-5, 21), (5, 21), (14, 18)))))
    f = both(mat("wood", path("M4 354L16 292L22 292L18 354z M26 354L32 304L38 305L34 354z")) + mat("iron", path("M19 270l8 22h-15z M35 284l8 21h-14z"))) if not k else both(mat("darkiron", path("M0 354V300l14 24l10 -18l8 28l10 -8l6 28z"))); return s, f
def f_dwarf(p):
    win = "M30 354V104H46V84H62L84 54H172L194 84H210V104H226V354z"; st = "sandstone" if p == "Uldaman" else "stone"; s = RIM(win) + mat(st, ring(OUT, win)) + mat("gilt", ring("M24 354V98H40V78H58L80 48H176L198 78H216V98H232V354z", "M29 354V103H45V83H61L83 53H173L195 83H211V103H227V354z"))
    r = "M7 {0}h12v12h-12zM13 {0}v12 M7 {1}l6 -7l6 7l-6 7z M7 {2}l12 12M19 {2}l-12 12"; s += '<g fill="none" stroke="{0}" stroke-width="1.8" style="filter:drop-shadow(0 0 3px {0})">{1}</g>'.format("#5dfff0" if p == "Uldaman" else "#ffd27a", both("".join(path(r.format(y, y + 34, y + 54)) for y in (126, 214)))) + both(mat("gold", path("M8 40h30v6h-24v24h-6z M18 50h14v5h-9v9h-5z")))
    s += at(128, 40, 1, 0, mat("gold", path("M-15 -7h30v9h-11v13h-8v-13h-11z")) if p != "Uldaman" else mat("gold", '<circle r="10"/>') + '<circle r="5" fill="#5dfff0" style="filter:blur(1px)"/>')
    f = both(mat(st, path("M0 354V312h10v-8h16v8h10v42z")) + (torch(18, 292, "#ffb04a", .9) if p != "Uldaman" else at(18, 296, 1, 0, '<circle r="15" fill="#5dfff0" opacity=".35" style="filter:blur(6px)"/>' + mat("gold", path("M-10 8h20l-4 -6h-12z")) + '<circle cy="-3" r="7" fill="#8dfff4"/><circle cx="-2" cy="-5" r="2.4" fill="#fff"/>'))); return s, f
def f_troll(p):
    win = "M28 354V170H42V140H56V112H72V86H90V62H166V86H184V112H200V140H214V170H228V354z"; m = "sandstone" if p == "Zul'Farrak" else "moss"; tr = "gold" if p == "Zul'Farrak" else "jade"; s = RIM(win) + mat(m, ring(OUT, win)) + mat("gilt" if tr == "gold" else tr, ring("M23 354V165H37V135H51V107H67V81H85V57H171V81H189V107H205V135H219V165H233V354z", "M28 354V170H42V140H56V112H72V86H90V62H166V86H184V112H200V140H214V170H228V354z"))
    mask = mat("jade" if tr == "gold" else "gold", path("M-17 -20Q0 -28 17 -20L20 2Q14 22 0 28Q-14 22 -20 2z")) + mat("feather", "".join(at(x, -20, 1, a, path("M-4 0Q-6 -16 0 -24Q6 -16 4 0z")) for x, a in ((-14, -28), (-5, -9), (5, 9), (14, 28)))) + '<path d="M-12 -4l9 3l-8 4z M12 -4l-9 3l8 4z" fill="#ffe27a"/><path d="M-9 12h18l-3 7h-12z" fill="#160c06"/>' + mat("bone", path("M-9 11q-9 2 -10 -8q5 5 13 4z M9 11q9 2 10 -8q-5 5 -13 4z"))
    s += both(at(30, 78, .92, 0, mask)); zig = "M4 200h8v8h8v-8h4v14h-20z M4 232h8v8h8v-8h4v14h-20z M4 264h8v8h8v-8h4v14h-20z"; s += both(mat(tr, path(zig)))
    c = "#ffa63a" if tr == "gold" else "#8dff6a"; f = both(torch(16, 322, c, 1.05) + mat(m, path("M0 354V340h32v14z"))); return s, f
def f_elven(p):
    win = "M27 354V176C27 124 70 116 100 84Q118 66 128 44Q138 66 156 84C186 116 229 124 229 176V354z"; m = {"Dire Maul": "marble", "The Barrow Deeps": "slate"}.get(p, "marble"); t = {"Dire Maul": "gilt"}.get(p, "argent"); s = RIM(win) + mat(m, ring(OUT, win)) + mat(t, f'<path d="{win}" fill="none" stroke="#000" stroke-width="5"/>' + both(path("M12 60q26 -22 58 -14q-22 8 -28 26q-6 16 -26 16q14 -8 12 -18q-6 -6 -16 -10z") if p == "Dire Maul" else path("M44 42A20 20 0 1 0 44 80A15.500 15.500 0 1 1 44 42z")))
    fil = "M12 130q14 20 2 44q-10 24 4 46q10 26 -4 50"; s += both(mat(t, line(fil, 3) + "".join(at(x, y, .62, a, path(leaf())) for x, y, a in ((16, 146, 30), (12, 176, 150), (14, 206, 20), (17, 236, 150), (12, 262, 30)))))
    if p == "Dire Maul": f = both(mat("marble", path("M2 354V310h6v-8h20v8h6v44z") ) + mat("gold", path("M0 306h36v5h-36z")))
    elif p == "The Barrow Deeps": f = both(mat("vine", line("M-4 330Q24 318 20 352M4 354Q12 300 40 344", 7)) + leaves([(8, 326, 1, -40), (22, 334, .9, -70), (30, 340, .8, -20)], "jade")) + "".join(f'<circle cx="{x}" cy="{y}" r="{r*3}" fill="#7ff0ff" opacity=".4" style="filter:blur(4px)"/><circle cx="{x}" cy="{y}" r="{r}" fill="#e0ffff"/>' for x, y, r in ((44, 292, 2), (58, 270, 1.5), (206, 286, 2), (198, 252, 1.4), (38, 240, 1.5)))
    else: f = both(leaves([(0, 352, 1.9, -46), (4, 356, 1.7, -14), (0, 334, 1.4, -72)], "crystal") + leaves([(14, 356, 1.4, -34)]))
    return s, f
def f_jungle(p):
    win = rough([(30, 354), (24, 260), (30, 160), (46, 92), (96, 56), (160, 56), (210, 92), (226, 160), (232, 260), (226, 354)], 2, 20, 6); s = RIM(win) + mat("moss", ring(OUT, win)) + mat("wood", path("M2 30h20v324h-20z M234 30h20v324h-20z M0 32h256v18h-256z")) + mat("hide", both("".join(path(f"M0 {y}h25v5h-25zM0 {y+8}h25v5h-25z") for y in (62, 170, 270))))
    s += mat("bone", both(path("M22 96C54 60 96 58 116 58C84 66 50 84 32 122z M22 140C40 110 56 104 70 98C54 112 42 130 32 164z"))) + leaves([(6, 40, 2.2, 28), (0, 60, 2, 50), (30, 34, 1.9, 40), (250, 40, 2.2, 152), (256, 60, 2, 130), (226, 34, 1.9, 140), (128, 30, 1.3, 70), (112, 32, 1.2, 110)])
    f = leaves([(-4, 350, 2.7, -56), (-2, 356, 2.6, -28), (260, 350, 2.7, 236), (258, 356, 2.6, 208), (-4, 330, 2, -80), (260, 330, 2, 260)]) + both(at(30, 344, 1, 0, mat("rose", "".join(at(0, 0, .55, a, path(leaf(24, 12))) for a in range(0, 360, 60))) + '<circle r="3.5" fill="#ffe27a"/>')); return s, f
def f_foil(p):
    k = {"PACK": "copper", "JUMBO": "silver", "SUPER JUMBO": "gold"}[p]; win = "M17 45h222v309h-222z"; s = RIM(win) + mat(k, ring(OUT, win) + path("M19 47h218v2h-218z"))
    c = "".join(path(f"M{x} {y}h{30*a}l{-30*a} {30*b}z") for x, y, a, b in ((2, 30, 1, 1), (254, 30, -1, 1), (2, 354, 1, -1), (254, 354, -1, -1)))
    if k == "copper": s += mat(k, rivets([(9, 37), (247, 37), (9, 200), (247, 200)], 4))
    if k != "copper": s += mat(k, c)
    if k == "silver": s += mat(k, both(path("M2 176l12 24l-12 24z") )) + "".join(gem(x, 46, h, 6, 180, "ice") for x, h in ((62, 20), (78, 30), (94, 16), (172, 18), (188, 12)))
    if k == "gold": s += mat("gold", path("M92 30h72l-13 20h-46z") + both(path("M2 166l15 26l-15 26z M2 236l9 14l-9 14z M2 120l9 14l-9 14z"))) + at(128, 40, .8, 0, mat("ember", path("M0 -8L9 0L0 9L-9 0z")))
    return s, ""

# ---- the six holidays: wrapping paper, a window of its own, its own things ----------------------------------------------------------------
def paper(c1, c2, motif, step=30, seed=1):
    o = f'<path d="{OUT}" fill="{c1}"/>'
    for j in range(13):
        for i in range(11): o += motif(i * step - 6 + (step / 2 if j % 2 else 0), 34 + j * step * .86, (i + j) % 2)
    return f'<g>{o}</g><path d="{OUT}" fill="none" stroke="{c2}" stroke-opacity=".0"/>'
def cut(pat, win, trim, w=6):       # the paper with a window cut in it and a trim round the window
    cid = "c%d" % (zlib.crc32(win.encode()) % 99999); return f'<clipPath id="{cid}"><path clip-rule="evenodd" d="{OUT} {win}"/></clipPath>' + RIM(win) + f'<g clip-path="url(#{cid})">{pat}</g>' + mat(trim, f'<path d="{win}" fill="none" stroke="#000" stroke-width="{w}"/>')
def f_gift(p):
    if p == "Lunar Festival":
        win = "M24 178A104 104 0 0 1 232 178V354H24z"; s = cut(paper("#7e1420", "", lambda x, y, k: f'<g fill="none" stroke="#e8b04a" stroke-opacity=".6" stroke-width="1.3"><path d="M{x-9} {y}a9 9 0 0 1 18 0M{x-5} {y}a5 5 0 0 1 10 0"/></g>', 19), win, "gilt", 7)
        lan = lambda x, y, k: at(x, y, k, 0, '<circle cy="12" r="30" fill="#ff8a3a" opacity=".45" style="filter:blur(9px)"/>' + mat("gold", path("M-1 -26h2v14h-2z M-8 -13h16v4h-16z M-8 32h16v4h-16z M-1 36h2v12h-2z M-3 44h6l-2 14h-2z")) + mat("lacquer", path("M-8 -9C-24 -4 -24 28 -8 32H8C24 28 24 -4 8 -9z")) + '<path d="M0 -8C-8 2 -8 22 0 31C8 22 8 2 0 -8z" fill="#ffd06a" opacity=".55" style="filter:blur(2px)"/>'); return s + both(lan(27, 84, .82)), both(mat("lacquer", path("M4 354V312h9v42z M17 354V320h9v34z M30 354V328h9v26z")) + mat("gold", path("M3 318h11v3h-11z M16 326h11v3h-11z M29 334h11v3h-11z")) + '<path d="M8 312q2 -10 10 -12" stroke="#ffd36b" stroke-width="1.4" fill="none"/>' + path(star(20, 298, 8, 6, .35), 'fill="#fff0b0" style="filter:drop-shadow(0 0 4px #ffb03a)"'))
    if p == "Love is in the Air":
        win = "M128 354C40 340 16 230 18 146C20 82 96 44 128 92C160 44 236 82 238 146C240 230 216 340 128 354z"; s = cut(paper("#c24a78", "", lambda x, y, k: path(heart(x, y, 6), f'fill="{"#ffd0e0" if k else "#8e2450"}" fill-opacity=".7"'), 24), win, "rose", 8) + both(at(32, 58, 1, -14, mat("rose", path(heart(0, 0, 13)))) + at(56, 44, 1, 12, mat("pearl", path(heart(0, 0, 6)))))
        ro = lambda x, y, k: at(x, y, k, 0, leaves([(4, 6, .8, 30), (-4, 6, .8, 150)]) + mat("rose", '<circle r="12"/>') + '<g fill="none" stroke="#6a0f30" stroke-width="1.8" stroke-opacity=".8"><path d="M0 0a3 3 0 1 1 3 3a6 6 0 1 1 5 -7M-9 2a9.500 9.500 0 0 0 16 5"/></g>'); return s, both(ro(14, 338, 1.2) + ro(38, 346, .9) + ro(8, 314, .8))
    if p == "Children's Week":
        win = "M20 354V170C6 138 28 108 56 112C58 74 104 58 128 82C152 58 198 74 200 112C228 108 250 138 236 170V354z"; s = cut(paper("#3f8fc8", "", lambda x, y, k: path(star(x, y, 7), f'fill="{"#ffe27a" if k else "#ffffff"}" fill-opacity=".75"'), 26), win, "pearl", 7)
        kite = at(36, 74, 1, -18, mat("lacquer", path("M0 -28L19 0L0 30L-19 0z")) + '<path d="M0 -28V30M-19 0H19" stroke="#ffe27a" stroke-width="2"/><path d="M0 30q12 12 0 24t2 24" stroke="#fff" stroke-width="1.5" fill="none"/>'); bal = lambda x, y, c: f'<path d="M{x} {y+18}q6 30 -4 60" stroke="#fff" stroke-opacity=".7" fill="none"/><path d="M{x} {y+20}l-4 5h8z" fill="{c}"/><ellipse cx="{x}" cy="{y}" rx="15" ry="19" fill="{c}"/><ellipse cx="{x}" cy="{y}" rx="15" ry="19" fill="url(#bal)"/>'
        blk = lambda x, y, r, m, t: at(x, y, 1, r, mat(m, path("M-15 -15h30v30h-30z")) + f'<rect x="-10.500" y="-10.500" width="21" height="21" rx="2" fill="#fff4d8" fill-opacity=".85"/><text x="0" y="7.500" text-anchor="middle" font-family="Cz" font-size="20" fill="#7a2a14">{t}</text>')
        return '<radialGradient id="bal" cx=".35" cy=".28" r=".8"><stop offset="0" stop-color="#fff" stop-opacity=".85"/><stop offset=".3" stop-color="#fff" stop-opacity=".1"/><stop offset="1" stop-color="#000" stop-opacity=".45"/></radialGradient>' + s + kite + bal(222, 74, "#e8483a") + bal(200, 60, "#ffc52e") + bal(240, 96, "#46b05a"), blk(17, 326, -6, "lacquer", "W") + blk(14, 296, 8, "leaf", "O") + blk(240, 326, 5, "gold", "W")
    if p == "Midsummer Fire Festival":
        win = "M26 354V196C26 170 44 160 40 128C58 140 66 128 62 98C84 110 96 92 98 62C116 78 122 70 128 48C134 70 140 78 158 62C160 92 172 110 194 98C190 128 198 140 216 128C212 160 230 170 230 196V354z"; ray = "".join(f'<path d="M128 200L{128+400*math.cos(math.radians(a)):.0f} {200+400*math.sin(math.radians(a)):.0f}L{128+400*math.cos(math.radians(a+7.5)):.0f} {200+400*math.sin(math.radians(a+7.5)):.0f}z" fill="#ffc94a" fill-opacity=".55"/>' for a in range(0, 360, 15))
        s = glow(win, "#ff9a2a", 6, 7) + f'<clipPath id="ot"><path d="{OUT}"/></clipPath>' + cut(f'<path d="{OUT}" fill="#a8380f"/><g clip-path="url(#ot)">{ray}</g>', win, "ember", 7); fire = lambda x, k: at(x, 354, k, 0, '<circle cy="-30" r="40" fill="#ff8a1e" opacity=".5" style="filter:blur(12px)"/><path d="M-22 0C-34 -26 -14 -34 -16 -58C-4 -46 -2 -40 0 -76C14 -54 8 -40 18 -48C18 -32 32 -22 22 0z" fill="#ff6a12"/><path d="M-13 0C-20 -18 -8 -24 -8 -40C2 -32 2 -30 4 -50C12 -34 8 -26 13 -28C13 -16 20 -12 13 0z" fill="#ffc23a"/><path d="M-6 0C-9 -10 -2 -14 0 -26C6 -14 9 -10 6 0z" fill="#fff6d0"/>')
        return s + both(at(28, 62, 1, 0, mat("gold", path(star(0, 0, 22, 12, .62)) + '<circle r="10"/>'))), both(fire(18, .85))
    if p == "Hallow's End":
        win = "M26 354V150C26 120 40 100 58 92L66 74L80 84Q104 66 128 50Q152 66 176 84L190 74L198 92C216 100 230 120 230 150V354z"; bat = lambda x, y, k: path(f"M{x} {y-3*k}l{2*k} {-3*k}l{1*k} {3*k}q{5*k} {-6*k} {13*k} {-3*k}q{-4*k} {3*k} {-4*k} {7*k}q{-4*k} {-2*k} {-7*k} {1*k}l{-5*k} {5*k}l{-5*k} {-5*k}q{-3*k} {-3*k} {-7*k} {-1*k}q0 {-4*k} {-4*k} {-7*k}q{8*k} {-3*k} {13*k} {3*k}l{1*k} {-3*k}z")
        s = cut(paper("#4a2470", "", lambda x, y, k: f'<g fill="{"#ff9a3a" if k else "#1a0a2c"}" fill-opacity=".8">{bat(x, y, .7)}</g>', 26), win, "argent", 6); web = '<g fill="none" stroke="#e8e0ff" stroke-opacity=".8" stroke-width="1"><path d="M2 30L60 44M2 30L46 66M2 30L22 84M2 30L2 90M30 37Q28 50 24 48Q16 54 12 56Q6 56 2 60M48 41Q44 56 36 58Q26 68 16 70Q8 74 2 78"/></g>'
        pk = lambda x, y, k, r=0: at(x, y, k, r, '<circle r="34" fill="#ff8a1e" opacity=".35" style="filter:blur(9px)"/>' + mat("vine", path("M-3 -18q-1 -10 6 -14l4 3q-5 4 -3 11z")) + mat("pumpkin", '<ellipse cx="-13" rx="13" ry="18"/><ellipse cx="13" rx="13" ry="18"/><ellipse rx="13" ry="20"/>') + '<g fill="#fff2a0" style="filter:drop-shadow(0 0 3px #ffb02a)"><path d="M-15 -4l5 -7l5 7z M5 -4l5 -7l5 7z M-16 4l5 3l3 -3l4 4l4 -4l4 4l4 -4l3 3l5 -3q-6 13 -16 13t-16 -13z"/></g>'); return s + both(web), pk(24, 330, 1.05, -6) + pk(234, 336, .85, 8)
    # Feast of Winter Veil
    win = "M22 354V84Q22 50 56 50H200Q234 50 234 84V354z"; s = cut(paper("#8c1822", "", lambda x, y, k: flake(x, y, 8 if k else 5, "#ffe6e0", 1.1) .replace("<g ", '<g opacity=".7" ', 1), 26), win, "gilt", 7); r = rnd(4); gar = "".join(at(20 + i * 7.2, 48 + 9 * math.sin(i / 30 * math.pi * 3) ** 2, 1, r.uniform(0, 360), path("M0 -11L2.500 -2L11 0L2.500 2L0 11L-2.500 2L-11 0L-2.500 -2z")) for i in range(31))
    s += mat("pine", gar) + "".join(f'<circle cx="{x}" cy="{y}" r="9" fill="{c}" opacity=".45" style="filter:blur(4px)"/><circle cx="{x}" cy="{y}" r="4.200" fill="{c}"/><circle cx="{x-1.300}" cy="{y-1.300}" r="1.300" fill="#fff"/>' for x, y, c in ((34, 58, "#ffd34a"), (62, 50, "#ff5a4a"), (92, 60, "#6ad0ff"), (164, 60, "#ffd34a"), (194, 50, "#6aff8a"), (222, 58, "#ff5a4a"))) + mat("snow", path("M2 30H254V37q-10 8 -20 1q-12 9 -24 0q-14 8 -26 1q-12 7 -22 0q-14 9 -28 0q-12 8 -24 0q-14 8 -26 0q-12 9 -26 0q-10 7 -20 0q-10 8 -18 -1z"))
    gb = lambda x, y, w, h, m, t: mat(m, path(f"M{x} {y}h{w}v{h}h{-w}z M{x-2} {y-6}h{w+4}v9h{-w-4}z")) + mat(t, path(f"M{x+w/2-3} {y-6}h6v{h+6}h-6z") + path(f"M{x+w/2} {y-6}c-14 -14 -18 -2 0 0c14 -14 18 -2 0 0z")); return s, gb(4, 326, 30, 28, "leaf", "gold") + gb(224, 320, 28, 34, "ice", "lacquer") + mat("snow", path("M0 354V346Q20 336 40 346Q60 354 70 354z M256 354V344Q236 334 214 346Q200 354 190 354z"))
F = dict(timber=f_timber, gear=f_gear, gothic=f_gothic, scarlet=f_scarlet, dragon=f_dragon, lava=f_lava, vine=f_vine, coral=f_coral, prison=f_prison, arcane=f_arcane, thorn=f_thorn, orc=f_orc, dwarf=f_dwarf, troll=f_troll, elven=f_elven, jungle=f_jungle, copper=f_foil, silver=f_foil, gold=f_foil, gift=f_gift)
def frame(kit, place): return F[kit](place)

# ---- the broken pieces: six per kit, each drawn round 0,0 within +-54 ---------------------------------------------------------------------
def shard(seed, r=40, n=7, sq=1.0):
    q = rnd(seed); a = sorted(q.uniform(0, math.tau) for _ in range(n)); a = [i * math.tau / n + q.uniform(-.3, .3) for i in range(n)]; return P([(r * q.uniform(.62, 1) * math.cos(t), r * sq * q.uniform(.62, 1) * math.sin(t)) for t in a])
def plank(L, w, seed):
    q = rnd(seed); l = [(-L + q.uniform(-7, 7), y) for y in (w, w * .4, -w * .2, -w)]; e = [(L + q.uniform(-9, 7), y) for y in (-w, -w * .5, 0, w * .6, w)]; return P(l + e)
def bits(kit):
    M = lambda m, *d: mat(m, "".join(path(x) if not x.startswith("<") else x for x in d))
    B = dict(
        timber=lambda: [M("wood", plank(50, 12, 1)), M("wood", plank(44, 15, 2)) + M("iron", "M-12 -18h13v36h-13z") + M("brass", rivets([(-5, -10), (-5, 10)], 3)), M("wood", plank(34, 10, 3)), M("wood", P([(-50, 6), (-10, -10), (46, -14), (14, 2), (50, 12), (-8, 14)])), M("iron", "M-44 -9h88v18h-88z") + M("brass", rivets([(-32, 0), (0, 0), (32, 0)], 4)), lantern(0, -10, "#ffb84a", 1.4)],
        gear=lambda: [M("brass", gear(0, 0, 48)), M("copper", gear(0, 0, 36, 10)), M("iron", gear(0, 0, 42, 9)), M("copper", "M-50 -9h70v18h-70z M20 -13h12v26h-12z") + M("brass", "M-54 -13h12v26h-12z"), M("brass", P([(-14, -46), (14, -46), (18, -30), (7, -26), (7, 46), (-7, 46), (-7, -26), (-18, -30)])), M("iron", shard(5, 44)) + M("brass", rivets([(-12, -8), (12, 10)], 5))],
        gothic=lambda: [skull(0, 0, 2.4), M("stone", shard(11, 46)), M("stone", shard(12, 38, 6)), M("silver", "M-46 22C-40 -18 -4 -34 40 -30L38 -20C2 -24 -30 -10 -36 24z"), M("stone", "M-20 46V-10L0 -48L20 -10V46z"), M("bone", "M-40 -8a9 9 0 1 1 10 -10L24 10a9 9 0 1 1 12 12a9 9 0 1 1 -16 0L-34 -2a9 9 0 0 1 -6 -6z")],
        scarlet=lambda: [M("crimson", shard(21, 46)), M("crimson", shard(22, 38, 5)), M("gold", "M0 -48c-18 20 -18 36 0 56c18 -20 18 -36 0 -56z M-8 4c-20 -26 -42 -10 -32 10c10 8 24 0 32 -10z M8 4c20 -26 42 -10 32 10c-10 8 -24 0 -32 -10z M-18 18h36v12h-36z"), M("cloth", P([(-30, -44), (30, -46), (28, 20), (12, 44), (4, 26), (-10, 46), (-28, 24)])) + M("gold", "M-5 -30h10v16h14v9h-14v30h-10v-30h-14v-9h14z"), M("gold", "M-46 18C-36 -24 10 -40 46 -26L42 -14C10 -26 -24 -12 -34 22z"), M("crimson", shard(24, 30, 6)) + M("gold", rivets([(0, 0)], 7))],
        dragon=lambda: [M("scale", "M-30 40L0 -50L30 40Q0 24 -30 40z"), M("scale", "M-44 20L46 -22L-10 38z"), M("darkiron", shard(31, 44)), M("gold", "M-40 -40H40L-40 40z"), M("bone", "M-34 40C-40 0 -10 -40 40 -44C16 -20 4 10 0 42Q-18 52 -34 40z"), M("darkiron", '<rect x="-34" y="-20" width="68" height="40" rx="20" fill="none" stroke="#000" stroke-width="12"/>')],
        lava=lambda: [M("basalt", shard(s, r, n)) + glow(d, "#ff7a22", 2.6, 4) for s, r, n, d in ((41, 48, 8, "M-30 10L-8 -4L6 14L32 -10"), (42, 40, 7, "M-22 -16L2 0L-6 20L18 26"), (43, 34, 6, "M-18 6L4 -10L20 8"), (44, 46, 9, "M-34 -8L-10 6L10 -14L36 4"))] + [M("ember", shard(45, 30, 6)), M("basalt", "M-24 46L-10 -20L4 -50L16 -10L28 46z") + glow("M-6 30L2 -4L6 -28", "#ff7a22", 2.6, 4)],
        vine=lambda: [mat("vine", line("M-46 20C-20 -40 10 40 46 -16", 13)) + leaves([(-10, -4, 1.3, -70), (20, 4, 1.3, 50)]), leaves([(-40, 10, 3, -12)]), leaves([(-30, 26, 2.4, -50)]), gem(0, 44, 86, 22, 10), mat("vine", line("M-30 -40C30 -30 -30 20 34 40", 10)) + leaves([(0, 0, 1.4, 20)]), M("moss", shard(56, 40))],
        coral=lambda: [mat("coralred", branch(0, 46, -1.57, 34, 12, 4)), mat("coralmat", branch(0, 44, -1.4, 30, 14, 9)), M("pearl", star(0, 0, 46)), M("coralmat", shard(63, 44)), M("pearl", "M0 40C-50 30 -52 -20 -30 -34Q-16 -46 0 -38Q16 -46 30 -34C52 -20 50 30 0 40z") + '<path d="M0 38L-26 -30M0 38L-9 -36M0 38L9 -36M0 38L26 -30" stroke="#5a4a6a" stroke-opacity=".6" stroke-width="2.500" fill="none"/>', M("jade", shard(66, 38, 6))],
        prison=lambda: [M("iron", "M-52 -7h104v14h-104z"), mat("iron", line("M-46 26C-20 -30 20 -30 46 20", 12)), mat("iron", '<rect x="-44" y="-20" width="52" height="34" rx="17" fill="none" stroke="#000" stroke-width="10"/><rect x="-4" y="-14" width="50" height="34" rx="17" fill="none" stroke="#000" stroke-width="10"/>'), M("stone", shard(74, 46, 6)), M("stone", rect(-40, -24, 78, 46)), M("brass", "M-28 -14h56v44q-28 16 -56 0z") + mat("iron", '<path d="M-18 -14v-14a18 18 0 0 1 36 0v6" fill="none" stroke="#000" stroke-width="8"/>') + '<path d="M0 0a8 8 0 0 1 4 14l4 14h-16l4 -14a8 8 0 0 1 4 -14z" fill="#120a04"/>'],
        arcane=lambda: [gem(0, 48, 96, 22, 0), gem(6, 40, 76, 24, 34), gem(-6, 38, 62, 18, -40), M("marble", shard(84, 44)), M("gold", "M-46 22C-38 -26 20 -46 48 -14L38 -6C16 -30 -24 -14 -34 26z"), '<g fill="none" stroke="#e8b8ff" style="filter:drop-shadow(0 0 6px #b45cff)"><circle r="40" stroke-width="4"/><path d="M0 -30L26 15H-26zM0 30V-14" stroke-width="4"/></g>'],
        thorn=lambda: [thornvine([(-48, 24), (-16, -24), (16, 24), (48, -22)], 13, 3), thornvine([(-40, -34), (10, -20), (38, 40)], 12, 6), M("thorn", "M-22 44C-26 0 0 -30 34 -50C22 -10 24 20 10 46Q-6 54 -22 44z"), M("bone", "M-30 42C-40 0 -10 -44 40 -44C10 -26 2 6 4 40Q-12 52 -30 42z"), M("hide", shard(95, 40)), M("thorn", "M-46 12L48 -16L-20 34z")],
        orc=lambda: [M("bone", "M-34 42C-46 -6 -10 -46 42 -46C12 -24 0 6 2 40Q-16 54 -34 42z"), M("iron", "M-20 46L0 -52L20 46Q0 34 -20 46z"), M("hide", shard(103, 44)), M("darkiron", shard(104, 42, 6)) + M("iron", rivets([(0, 0)], 8)), M("wood", plank(48, 11, 5)) + M("hide", "M-14 -15h9v30h-9z M0 -15h9v30h-9z"), M("cloth", P([(-30, -44), (30, -44), (24, 20), (8, 46), (-4, 18), (-26, 38)])) + skull(0, -14, .9)],
        dwarf=lambda: [M("sandstone", rect(-42, -24, 84, 48)) + M("gold", "M-34 -15h68v5h-68z M-34 10h68v5h-68z"), M("stone", shard(112, 46, 6)), M("gold", "M-40 -36h80v24h-28v48h-24v-48h-28z"), M("sandstone", shard(114, 38)), M("stone", "M-30 46V-20h14v-20h32v20h14v66z") + '<g fill="none" stroke="#ffd27a" stroke-width="4" style="filter:drop-shadow(0 0 4px #ffb03a)"><path d="M-12 -8h24v22h-24zM0 -8v36"/></g>', M("gold", "M0 -44L44 0L0 44L-44 0z M0 -22L-22 0L0 22L22 0z").replace("<path ", '<path fill-rule="evenodd" ')],
        troll=lambda: [at(0, 6, 1.7, 0, M("gold", "M-17 -20Q0 -28 17 -20L20 2Q14 22 0 28Q-14 22 -20 2z") + '<path d="M-12 -4l9 3l-8 4z M12 -4l-9 3l8 4z" fill="#160c06"/><path d="M-9 12h18l-3 7h-12z" fill="#160c06"/>'), M("sandstone", "M-46 30V6H-22V-16H2V-38H40V30z"), M("sandstone", shard(123, 42)), M("feather", "M-40 40Q-30 -30 40 -48Q34 14 -24 42z") + '<path d="M-38 42L30 -36" stroke="#fff0d0" stroke-width="2.500"/>', M("jade", P([(0, -44), (32, 0), (0, 44), (-32, 0)])), M("sandstone", rect(-34, -22, 68, 44)) + M("gold", "M-24 -10h12v12h12v-12h12v20h-36z")],
        elven=lambda: [M("silver", "M20 -46A46 46 0 1 0 20 46A36 36 0 1 1 20 -46z"), leaves([(-44, 10, 3.2, -14)], "silver"), M("marble", shard(133, 44)), M("marble", "M-18 48V-30h-8v-14h52v14h-8v78z"), leaves([(-38, 22, 2.8, -34)], "crystal"), mat("silver", line("M-44 24C-30 -30 10 30 44 -26", 8) + at(0, 0, 1.2, -60, path(leaf())))],
        jungle=lambda: [leaves([(-46, 12, 3.4, -14)]), leaves([(-36, 28, 3, -42)]), M("wood", plank(46, 12, 8)) + M("hide", "M-10 -16h8v32h-8z M4 -16h8v32h-8z"), M("bone", "M-46 30C-34 -20 10 -42 48 -40C16 -26 -16 -4 -30 36z"), M("bone", "M-26 44C-20 0 -6 -30 22 -50C20 -10 14 20 6 46Q-10 54 -26 44z"), at(0, 0, 2.6, 0, mat("rose", "".join(at(0, 0, .62, a, path(leaf(24, 12))) for a in range(0, 360, 60))) + '<circle r="4" fill="#ffe27a"/>')],
        gift=lambda: [M("cloth", "M-50 8C-30 -30 -14 24 6 -10S40 -20 50 -2L46 14C30 0 24 34 4 18S-20 34 -42 24z"), M("lacquer", P([(-40, -30), (20, -42), (42, -6), (26, 34), (-24, 40), (-34, 10)])) + "".join(path(star(x, y, 8), 'fill="#ffe6a0"') for x, y in ((-14, -14), (12, 8), (-12, 20), (18, -22))), M("cloth", "M0 0C-24 -34 -54 -26 -48 0C-44 24 -20 20 0 0z M0 0C24 -34 54 -26 48 0C44 24 20 20 0 0z") + M("gold", '<circle r="9"/>'), '<g style="filter:drop-shadow(0 0 5px #9fdcff)">' + flake(0, 0, 48, "#fff", 5) + "</g>", M("gold", star(0, 0, 44)), M("leaf", P([(-36, -22), (30, -36), (40, 20), (-10, 38), (-42, 18)])) + '<path d="M-38 -4L38 -10M4 -32L10 34" stroke="#ffe6a0" stroke-width="7"/>'])
    for k in ("copper", "silver", "gold"):
        B[k] = lambda k=k: [M(k, "M-42 -42H42L-42 42z"), M(k, "M-50 -10H46L52 0L46 10H-50L-40 0z"), M(k, shard(141, 44)), M(k, shard(142, 34, 6)), M(k, "M0 -48L30 0L0 48L-30 0z M0 -24L-14 0L0 24L14 0z").replace("<path ", '<path fill-rule="evenodd" '), M(k, "M-46 20Q-20 -34 44 -36L40 -20Q-10 -18 -30 28z")]
    return B[kit]()

# ---- the holidays' own pieces (Feast of Winter Veil keeps the "gift" ones above) -------------------------------------------------------------
SOFT = {("Lunar Festival", 2), ("Midsummer Fire Festival", 0), ("Midsummer Fire Festival", 2), ("Hallow's End", 4)}      # (light and thread: no thickness)
def holiday_bits():
    """{holiday: six svgs of 128 x 128}"""
    M = lambda m, *d: mat(m, "".join(path(x) if not x.startswith("<") else x for x in d)); ink = lambda d, w=2, o=.6, c="#000": f'<path d="{d}" fill="none" stroke="{c}" stroke-opacity="{o}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
    shine = lambda x, y, rx, ry, r=0, o=.6: f'<ellipse transform="translate({x} {y}) rotate({r})" rx="{rx}" ry="{ry}" fill="#fff" fill-opacity="{o}" style="filter:blur(1.8px)"/>'
    rays = lambda n, a, b, w, c: "".join(f'<path d="M0 {-a}L{w} {-(a+b)/2}L0 {-b}L{-w} {-(a+b)/2}z" transform="rotate({i*360/n})" fill="{c}"/>' for i in range(n))
    love = [M("rose", heart(0, 0, 38)) + shine(-20, -14, 11, 6, -40),
        at(-14, 6, 1, -14, M("rose", heart(0, 0, 25))) + at(24, -16, 1, 16, M("pearl", heart(0, 0, 17))),
        mat("vine", line("M4 8Q-6 30 4 52", 5)) + leaves([(0, 30, 1, 20), (0, 38, 1, 160)]) + at(0, -16, 1, 0, M("rose", "M-30 -8C-34 -30 -12 -38 0 -30C12 -38 34 -30 30 -8C32 16 14 28 0 28C-14 28 -32 16 -30 -8z") + ink("M0 -6a5 5 0 1 1 5 5a11 11 0 1 1 7 -14a18 18 0 1 1 -28 14M-29 -6Q-18 20 2 20Q20 18 29 -8", 2.6, .75, "#5a0a28")),
        M("rose", "M-40 18C-36 -22 2 -42 42 -34C40 0 20 34 -16 34Q-34 32 -40 18z") + ink("M-34 20C-12 6 14 -14 34 -28M-18 10Q-10 20 -4 26M4 -4Q14 6 16 14", 1.8, .4, "#5a0a28"),
        M("pearl", rect(-44, -29, 88, 58)) + ink("M-42 -27L0 8L42 -27M-42 27L-12 -1M42 27L12 -1", 2.4, .5, "#5a3044") + mat("rose", path(heart(0, 5, 12))),
        M("crystal", "M-28 -4Q-28 -16 -10 -16H10Q28 -16 28 -4V34Q28 46 16 46H-16Q-28 46 -28 34z") + '<path d="M-22 12H22V34Q22 40 14 40H-14Q-22 40 -22 34z" fill="#ff7ab0" fill-opacity=".8"/>' + shine(-18, 12, 4, 18) + M("gold", rect(-9, -27, 18, 12), '<circle cx="0" cy="-37" r="11"/>') + mat("cloth", line("M9 -21Q26 -30 34 -18", 4) + '<circle cx="38" cy="-12" r="9"/>')]
    hallow = [mat("vine", path("M-5 -28q-2 -14 8 -20l7 5q-8 5 -5 16z")) + M("pumpkin", '<ellipse cx="-26" cy="6" rx="22" ry="31"/><ellipse cx="26" cy="6" rx="22" ry="31"/><ellipse cy="6" rx="22" ry="35"/>') + '<g fill="#fff0a0" style="filter:drop-shadow(0 0 4px #ffb02a)"><path d="M-27 0l9 -14l10 14z M27 0l-9 -14l-10 14z M-31 12l9 5l6 -5l8 7l8 -7l8 7l8 -7l6 5l9 -5q-10 24 -31 24t-31 -24z"/></g>',
        M("scale", "M0 -10L6 -20L10 -9Q24 -30 52 -24Q44 -8 46 10Q34 2 26 8Q20 14 18 24Q8 14 0 30Q-8 14 -18 24Q-20 14 -26 8Q-34 2 -46 10Q-44 -8 -52 -24Q-24 -30 -10 -9L-6 -20z") + ink("M12 -6L44 4M14 -2L24 8M-12 -6L-44 4M-14 -2L-24 8", 2, .5) + '<circle cx="-4" cy="-6" r="2.4" fill="#ffd34a"/><circle cx="4" cy="-6" r="2.4" fill="#ffd34a"/>',
        M("pumpkin", "M-24 -12L-50 -26L-46 0L-52 22L-24 12z M24 -12L50 -26L46 0L52 22L24 12z") + M("pearl", '<circle r="27"/>') + '<g fill="#7a34b0"><path d="M-5 -26Q8 -10 -3 26Q12 22 14 0Q12 -20 -5 -26z"/><path d="M-22 -14Q-12 0 -20 17Q-28 4 -22 -14z"/><path d="M20 -17Q28 -4 23 13Q17 2 20 -17z"/></g>' + shine(-9, -13, 8, 5, -30, .8),
        mat("darkiron", "".join(line(d, 4.5) for d in ("M-12 -2L-32 -22L-46 -8", "M-14 4L-38 -4L-52 16", "M-14 10L-36 16L-42 38", "M-10 16L-22 30L-20 48", "M12 -2L32 -22L46 -8", "M14 4L38 -4L52 16", "M14 10L36 16L42 38", "M10 16L22 30L20 48"))) + M("darkiron", '<ellipse cy="14" rx="20" ry="23"/><circle cy="-13" r="13"/>') + '<path d="M-7 6H7L-6 24H6z" fill="#ff5a2a"/><circle cx="-5" cy="-16" r="3" fill="#ffd34a"/><circle cx="5" cy="-16" r="3" fill="#ffd34a"/>',
        '<g style="filter:drop-shadow(0 1px 2px #000)">' + ink("M-44 -44L46 -36M-44 -44L38 8M-44 -44L10 40M-44 -44L-34 48M-18 -42Q-20 -34 -20 -29Q-28 -26 -27 -18Q-35 -20 -41 -17M4 -40Q-1 -26 0 -16Q-12 -12 -12 7Q-24 0 -38 12M28 -38Q20 -20 22 -2Q4 2 1 26Q-14 20 -36 34", 2.4, .95, "#f0ecff") + "</g>",
        M("scale", "M-54 30Q-20 18 0 18T54 30Q34 46 0 46T-54 30z M-26 26L-6 -28L22 -50L16 -28L27 26Q0 36 -26 26z") + M("pumpkin", "M-28 22Q0 32 28 22L26 10Q0 20 -24 10z") + M("gold", ring("M-10 11h20v18h-20z", "M-4 16h8v8h-8z"))]
    lunar = [at(0, -10, 1.35, 0, '<circle cy="12" r="30" fill="#ff8a3a" opacity=".35" style="filter:blur(8px)"/>' + M("gold", "M-1.5 -24h3v12h-3z M-9 -14h18v5h-18z M-9 32h18v5h-18z M-1.5 36h3v8h-3z M-4 42h8l-3 10h-2z") + M("lacquer", "M-8 -9C-28 -4 -28 28 -8 32H8C28 28 28 -4 8 -9z") + '<path d="M0 -8C-9 2 -9 22 0 31C9 22 9 2 0 -8z" fill="#ffd06a" opacity=".6" style="filter:blur(2px)"/>' + ink("M-10 -8C-19 4 -19 20 -10 31M10 -8C19 4 19 20 10 31", 1.4, .4)),
        M("gold", ring("M-44 0a44 44 0 1 0 88 0a44 44 0 1 0 -88 0z", "M-12 -12h24v24h-24z")) + ink("M-36 0a36 36 0 1 0 72 0a36 36 0 1 0 -72 0M0 -32v12M-6 -26h12M0 20v12M-6 26h12M-32 0h12M-26 -6v12M20 0h12M26 -6v12", 2.4, .55, "#4a2406"),
        '<circle r="34" fill="#ff7a2a" opacity=".5" style="filter:blur(12px)"/>' + rays(8, 8, 52, 4, "#ffd36b") + at(0, 0, 1, 22, rays(8, 8, 36, 3, "#ff5a3a")) + "".join(f'<circle cx="{46*math.cos(i*math.pi/4+.39):.1f}" cy="{46*math.sin(i*math.pi/4+.39):.1f}" r="3.6" fill="#fff0b0"/>' for i in range(8)) + '<circle r="11" fill="#fff8d8" style="filter:blur(1.5px)"/>',
        M("lacquer", P([(-42, -26), (-18, -38), (4, -30), (30, -42), (42, -10), (32, 8), (40, 30), (8, 38), (-8, 30), (-32, 40), (-38, 10)])) + ink("M-24 6a12 12 0 0 1 24 0M-18 6a6 6 0 0 1 12 0M0 6a12 12 0 0 1 24 0M6 6a6 6 0 0 1 12 0M-12 -12a12 12 0 0 1 24 0M-6 -12a6 6 0 0 1 12 0M-30 24a12 12 0 0 1 24 0M-24 24a6 6 0 0 1 12 0", 2.2, .95, "#ffd36b"),
        M("gold", "M14 -46A46 46 0 1 0 40 26A38 38 0 1 1 14 -46z") + mat("gold", path(star(22, -8, 13))),
        at(0, 0, 1, 24, mat("wood", path("M-3 14h6v40h-6z")) + M("lacquer", "M-13 -22h26v44h-26z") + M("gold", "M-15 -24h30v7h-30z M-15 14h30v7h-30z M0 -52L16 -24H-16z"))]
    fire = lambda k=1: at(0, 46, k, 0, '<circle cy="-34" r="38" fill="#ff8a1e" opacity=".45" style="filter:blur(10px)"/><path d="M-26 0C-42 -28 -18 -40 -20 -64C-6 -54 -4 -46 0 -92C18 -64 12 -46 24 -56C24 -38 42 -26 26 0Q0 8 -26 0z" fill="#ff5a10"/><path d="M-17 0C-28 -20 -10 -30 -10 -46C2 -38 2 -36 5 -62C16 -42 11 -32 17 -34C17 -20 28 -14 17 0Q0 5 -17 0z" fill="#ffb52e"/><path d="M-9 0C-14 -14 -3 -20 0 -36C9 -20 14 -12 9 0z" fill="#fff6d0"/>')
    mid = [fire(), M("gold", star(0, 0, 50, 12, .66)) + M("brass", '<circle r="27"/>') + ink("M-20 0a20 20 0 1 0 40 0a20 20 0 1 0 -40 0M0 -13V13M-13 0H13M-9 -9L9 9M9 -9L-9 9", 2.4, .55, "#4a2406") + shine(-9, -12, 8, 4, -35),
        '<circle r="34" fill="#ff6a12" opacity=".6" style="filter:blur(12px)"/>' + f'<path d="{shard(151, 27, 7)}" fill="#ff7a1a"/><path d="{shard(151, 17, 7)}" fill="#ffc84a" style="filter:blur(2px)"/><circle cx="-3" cy="-3" r="6" fill="#fff6d0" style="filter:blur(2px)"/>' + '<g fill="#ffd36b"><circle cx="30" cy="-28" r="4"/><circle cx="40" cy="-8" r="2.4"/><circle cx="-32" cy="-26" r="3"/><circle cx="16" cy="-44" r="2.6"/></g>',
        M("ember", "".join(at(0, 0, 1, a, path("M0 0C-13 -16 -13 -36 0 -48C13 -36 13 -16 0 0z")) for a in range(0, 360, 45))) + M("gold", '<circle r="14"/>') + '<g fill="#5a2a08"><circle cx="-4" cy="-4" r="1.8"/><circle cx="4" cy="-3" r="1.8"/><circle cx="0" cy="4" r="1.8"/><circle cx="-7" cy="3" r="1.5"/><circle cx="7" cy="4" r="1.5"/></g>',
        M("basalt", plank(48, 13, 7)) + glow("M-40 4L-22 -5L-8 4L10 -5L26 4L44 -3", "#ff7a22", 2.6, 4) + glow("M44 -10L50 0L45 9", "#ffb03a", 3, 5),
        at(0, 10, 1, 16, mat("wood", path("M-5 2h10l-3 40h-4z")) + M("brass", "M-14 -8h28l-6 18h-16z")) + at(5, -24, .52, 8, fire())]
    turn = lambda a, *q: P([(x * math.cos(math.radians(a)) - y * math.sin(math.radians(a)), x * math.sin(math.radians(a)) + y * math.cos(math.radians(a))) for x, y in q])      # (turned inside the material: a turned lit piece goes black)
    pane = lambda c, a: at(0, -10, 1, 0, mat(c, path(turn(a, (0, 0), (0, -40), (28, -27)))) + path(turn(a, (0, 0), (28, -27), (5, -15)), 'fill="#000" fill-opacity=".3"'))
    kids = [ink("M0 26Q14 38 2 52", 2, .9, "#ffffff") + M("lacquer", "M-6 28L0 18L6 28z", '<ellipse cy="-14" rx="29" ry="35"/>') + shine(-11, -27, 7, 11, 24, .85),
        at(4, -8, 1, 18, M("ice", "M0 -44L28 -6L0 34L-28 -6z") + '<path d="M0 -44L28 -6H0z M0 34L-28 -6H0z" fill="#ffd34a" fill-opacity=".85"/>' + ink("M0 -42V32M-26 -6H26", 2.2, .7, "#ffffff") + ink("M0 34Q16 42 4 54", 2.4, .95, "#ffffff")) + at(-8, 42, 1, 20, M("lacquer", "M0 0L-10 -6V6z M0 0L10 -6V6z")),
        at(0, 0, 1, -10, M("leaf", "M-34 -34H34V34H-34z") + '<rect x="-25" y="-25" width="50" height="50" rx="4" fill="#fff4d8"/><text y="17" text-anchor="middle" font-family="Cz" font-size="46" fill="#a8301a">W</text>'),
        M("gold", star(0, 3, 48, 5, .5)) + shine(-9, -10, 9, 5, -40),
        mat("wood", path("M-3 -8h6v62h-6z")) + "".join(pane(c, a) for c, a in (("lacquer", 0), ("ice", 90), ("gold", 180), ("leaf", 270))) + at(0, -10, 1, 0, M("pearl", '<circle r="6"/>')),
        M("pearl", "M-50 6L50 -36L10 38L-6 14z") + '<path d="M50 -36L-6 14L-10 40L4 22z" fill="#5a7aa8" fill-opacity=".55"/>' + ink("M50 -36L-6 14", 1.8, .4)]
    return {"Love is in the Air": love, "Hallow's End": hallow, "Lunar Festival": lunar, "Midsummer Fire Festival": mid, "Children's Week": kids}
