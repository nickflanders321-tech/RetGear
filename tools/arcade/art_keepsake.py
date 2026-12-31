"""The display pieces' plinths, their shelf, and the engraved panel on the back of a card (kits.py: materials).
    python3 tools/arcade/art_keepsake.py [plinths] [parts] [feet] [--png FOLDER]
feet: run it after art_packfronts.py draws new bosses. It writes the FOOT line of ArcadeKeepsake.lua: how far each boss's feet are above the bottom of its cell.
Media/Arcade/KeepsakePlinths.blp: 1024 x 512, 5 x 4 cells of 204 x 128, one plinth for each kit in ORDER (ArcadeKeepsake.lua: PLINTH).
Media/Arcade/KeepsakeParts.blp: 1024 x 1024: the shelf row (1024 x 300, five niches), the engraved panel (440 x 616), the divider."""
import importlib.util, math, os, struct, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import kits as K
from kits import mat, rect, gear, rivets
sp = importlib.util.spec_from_file_location("itempack", os.path.join(HERE, "..", "items", "pack.py")); PK = importlib.util.module_from_spec(sp); sp.loader.exec_module(PK)
OUT = os.path.join(K.ROOT, "Media", "Arcade")
ORDER = ["arcane", "coral", "dragon", "dwarf", "elven", "gear", "gothic", "jungle", "lava", "orc", "prison", "scarlet", "thorn", "timber", "troll", "vine", "gift"]
CW, CH = 204, 128

# ---- plinths: a 200 x 96 drawing (its top face, a slab, the body with the brass plate, a base)
def p(d): return f'<path d="{d}"/>'
def both(d, name, extra=""):   # one ornament, and its mirror on the other side
    return mat(name, f'{d}<g transform="translate(200 0) scale(-1 1)">{d}</g>', extra)
def plain(d, fill, op=1): return f'<g fill="{fill}" opacity="{op}">{d}<g transform="translate(200 0) scale(-1 1)">{d}</g></g>'
def spike(x, y, w, h): return p(f"M{x-w/2} {y}L{x} {y-h}L{x+w/2} {y}z")
def leaf(x, y, r, a): return f'<g transform="translate({x} {y}) rotate({a})"><path d="M0 0C{r*.5} {-r*.5} {r*.4} {-r} 0 {-r*1.4}C{-r*.4} {-r} {-r*.5} {-r*.5} 0 0z"/></g>'
GLOW = '<filter id="gl" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="2.4" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>'
crack = '<g filter="url(#gl)" fill="none" stroke="#ff8a2a" stroke-width="1.6" stroke-linejoin="round">{}</g>'
KITDEF = {   # top slab, body, base, ornaments over them
    "timber": ("wood", "wood", "wood", both(p(rect(24, 27, 9, 53)) , "iron") + both(rivets([(28.5, 34), (28.5, 74)], 2.2), "brass")),
    "gear": ("copper", "iron", "copper", both(gear(18, 55, 17, 10), "brass") + both(gear(31, 74, 9, 8), "copper")),
    "gothic": ("stone", "stone", "stone", plain(p("M21 76V50q0-10 6-15q6 5 6 15V76z"), "#0c0a12", .75) + both(spike(14, 20, 12, 18) + p(rect(8, 18, 12, 9)), "stone")),
    "scarlet": ("gold", "crimson", "gold", both(p("M27 38c5 6 6 10 3 16c6-3 8 2 4 6c-2 2-4 1-5-1l1 12h-6l1-12c-1 2-3 3-5 1c-4-4-2-9 4-6c-3-6-2-10 3-16z"), "gold")),
    "dwarf": ("sandstone", "stone", "sandstone", both(p("M19 28h16l-5 7v36l5 7h-16z"), "brass") + plain(p("M24 45l4-5l4 5l-4 5z M24 60l4-5l4 5l-4 5z"), "#2a1a08", .7)),
    "lava": ("basalt", "basalt", "basalt", crack.format('<path d="M18 40l8 7l-5 9l9 6l-4 12M182 36l-7 9l6 8l-9 7l3 14M60 86l14 4l10-4M130 88l12-3l12 5M40 18l12 5l9-4M150 20l-14 3"/>')),
    "coral": ("coralmat", "coralmat", "coralmat", both(p("M10 30c-4-8-1-18 2-24l4 1c-2 6-2 9 0 13c2-5 4-9 8-11l3 3c-5 4-6 9-6 18z"), "bone") + both('<circle cx="27" cy="46" r="5"/><circle cx="24" cy="60" r="3.4"/><circle cx="30" cy="71" r="4.4"/>', "bone")),
    "prison": ("stone", "stone", "stone", both("".join(p(rect(x, 27, 3.6, 53)) for x in (20, 26, 32)) + p(rect(18, 42, 20, 4)) + p(rect(18, 62, 20, 4)), "iron")),
    "arcane": ("marble", "marble", "marble", both(p("M12 27L16 4L21 27z M4 28L8 13L13 28z"), "crystal") + both(p("M27 38l6 14l-6 20l-6-20z"), "crystal")),
    "thorn": ("hide", "hide", "hide", both(p("M4 32C-1 20 3 8 14 2C10 12 12 22 18 30z") + p("M20 74C14 62 20 50 30 44C27 54 29 66 34 74z"), "bone")),
    "orc": ("iron", "hide", "iron", both(spike(10, 19, 9, 18) + spike(21, 19, 7, 11), "iron") + both(p("M19 34l16 5l-16 5z M19 50l16 5l-16 5z M19 66l16 5l-16 5z"), "crimson")),
    "troll": ("sandstone", "sandstone", "sandstone", both(p("M19 34h16v12l-5 5l5 5v18h-16z"), "gold") + plain('<circle cx="27" cy="41" r="2.4"/>' + p("M22 60h10v3h-10z M22 66h10v3h-10z"), "#3a1c06", .85)),
    "vine": ("moss", "wood", "moss", "".join(both(leaf(x, y, r, a), "moss") for x, y, r, a in ((26, 36, 9, 30), (20, 46, 8, -50), (31, 54, 9, 40), (22, 64, 8, -40), (30, 74, 9, 60), (12, 20, 9, -20), (20, 18, 8, 25)))
             + plain('<circle cx="30" cy="44" r="2.4"/><circle cx="21" cy="55" r="2"/><circle cx="16" cy="13" r="2.4"/>', "#d58cff")),
    "elven": ("marble", "marble", "silver", both('<path fill-rule="evenodd" d="M27 40a13 13 0 1 0 6 23a10.5 10.5 0 1 1-6-23z"/>', "silver") + plain(p("M29 47l2 4.6l4.6 2l-4.6 2l-2 4.6l-2-4.6l-4.6-2l4.6-2z"), "#cfe8ff", .95)),
    "jungle": ("stone", "stone", "moss", "".join(both(leaf(x, y, r, a), "moss") for x, y, r, a in ((8, 26, 14, -35), (14, 26, 16, -4), (20, 26, 13, 32), (28, 78, 12, -15), (24, 78, 11, -50))) + plain(p("M22 40h11v5h-6v6h6v5h-11z"), "#1b2416", .55)),
    "dragon": ("gold", "scale", "scale", both(p("M4 26C-2 14 4 4 16 0C11 9 14 18 20 26z"), "gold") + both(p("M19 34l15 6l-15 6z M19 48l15 6l-15 6z M19 62l15 6l-15 6z"), "scale")),
    "gift": ("cloth", "cloth", "cloth", both(p(rect(23, 14, 8, 82)), "gold")
             + both('<path d="M27 20C10 22 2 12 8 6C15 0 25 10 27 20z M27 20C36 18 44 8 38 4C31 0 27 10 27 20z"/>', "crimson") + both('<circle cx="27" cy="20" r="4.2"/>', "gold")),
}
def plinth(k):
    top, body, base, extra = KITDEF[k]
    s = f'<ellipse cx="100" cy="94" rx="98" ry="4" fill="#000" opacity=".55"/>'
    s += mat(body, p("M18 26h164l4 54H14z"))
    s += '<path d="M18 27h164l1 11H17z" fill="#000" opacity=".38"/>'                                   # (the slab's shadow on the body)
    s += mat(base, p("M6 80h188v13H6z M12 76h176v5H12z"))
    s += mat(top, p("M26 8h148l18 10H8z")) + '<path d="M26 8h148l18 10H8z" fill="#fff" opacity=".10"/>'     # (the top face, seen from a little above)
    s += mat(top, p("M7 18h186v7l-4 3H11l-4-3z"))
    s += '<ellipse cx="100" cy="13" rx="58" ry="4.6" fill="#000" opacity=".5" filter="url(#sf)"/>'      # (the statue's own shadow)
    s += extra
    # a sunk panel with a gold laurel (the place's name is on its plate, on the shelf's front)
    s += mat(top if k not in ("vine", "jungle", "thorn") else "brass", '<path fill-rule="evenodd" d="M46 33h108l4 4v34l-4 4H46l-4-4V37z M49 37.500l-2.500 2.500v28l2.500 2.500h102l2.500-2.500v-28l-2.500-2.500z"/>')
    s += '<path d="M49 37.5h102l2.5 2.500v28l-2.500 2.500H49l-2.500-2.500v-28z" fill="#000" opacity=".5"/><path d="M47 39h106v3H47z" fill="#000" opacity=".45"/>'
    wreath = "".join(leaf(100 - 15.5 * math.cos(math.radians(t)), 53 + 15.5 * math.sin(math.radians(t)), 5.4, -t * .9 - (34 if j % 2 else -14)) for j, t in enumerate(range(-52, 84, 15)))
    s += both(wreath, "gold") + mat("gold", p("M100 43l3 7l7.500 .6l-5.800 4.900l1.900 7.300l-6.600-4l-6.600 4l1.900-7.300l-5.800-4.900l7.500-.6z"))
    s += both(p("M62 53l7-4.500l7 4.500l-7 4.500z") + p("M54 53l3-2l3 2l-3 2z"), "gold")
    return s
def plinths(png):
    cells = "".join(f'<g transform="translate({i % 5 * CW + 2} {i // 5 * CH + 24})">{plinth(k)}</g>' for i, k in enumerate(ORDER))
    im = K.draw(f'<svg width="1024" height="512"><defs>{GLOW}<filter id="sf"><feGaussianBlur stdDeviation="2.5"/></filter></defs>{cells}</svg>', 1024, 512)
    save(im, "KeepsakePlinths", png)

# ---- the shelf row and the engraved panel
def shelf():
    w, n = 1024 / 5, []
    s = '<defs><linearGradient id="nb" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#050302"/><stop offset=".55" stop-color="#140c07"/><stop offset="1" stop-color="#241509"/></linearGradient>'
    s += '<linearGradient id="bd" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#000" stop-opacity=".62"/><stop offset="1" stop-color="#000" stop-opacity="0"/></linearGradient>'
    s += '<radialGradient id="fl" cx=".5" cy="1" r=".7"><stop offset="0" stop-color="#ffb860" stop-opacity=".20"/><stop offset="1" stop-color="#ffb860" stop-opacity="0"/></radialGradient><filter id="sf"><feGaussianBlur stdDeviation="6"/></filter></defs>'
    s += mat("dkwood", rect2(-20, -20, 1064, 330))
    for i in range(5):
        x = i * w; a, b = x + 13, x + w - 13; m = (a + b) / 2; top, spring, bot = 14, 66, 246
        arch = lambda g: f"M{a+g} {bot}V{spring}Q{a+g} {top+g+7} {m} {top+g}Q{b-g} {top+g+7} {b-g} {spring}V{bot}z"
        s += mat("brass", f'<path fill-rule="evenodd" d="{arch(0)} {arch(3.2)}"/>')
        s += f'<path d="{arch(3)}" fill="url(#nb)"/><path d="{arch(3)}" fill="url(#fl)"/>'
        # boards at the back of the niche, and the arch's shade
        s += "".join(f'<path d="M{a+g} {spring+4}V{bot}" stroke="#000" stroke-opacity=".5" stroke-width="1.6"/><path d="M{a+g+1.6} {spring+8}V{bot}" stroke="#ffcf90" stroke-opacity=".05" stroke-width="1"/>' for g in range(26, int(b - a) - 6, 30))
        cid = f"c{i}"
        s += f'<clipPath id="{cid}"><path d="{arch(3)}"/></clipPath><g clip-path="url(#{cid})"><path fill-rule="evenodd" d="{arch(-30)} {arch(9)}" fill="#000" opacity=".8" filter="url(#sf)"/></g>'
        if i < 4: s += mat("brass", f'<path d="M{x+w} 138l4.500 7l-4.500 7l-4.500-7z"/>')
    s += mat("shwood", rect2(-10, 238, 1044, 9)) + '<rect x="0" y="238" width="1024" height="2" fill="#ffd9a0" opacity=".45"/><rect x="0" y="247" width="1024" height="7" fill="#000" opacity=".5"/>'
    s += mat("shwood", rect2(-10, 249, 1044, 44)) + mat("brass", rect2(-10, 249, 1044, 2.6) + rect2(-10, 289, 1044, 2.6)) + '<rect x="0" y="293" width="1024" height="7" fill="url(#bd)"/>'
    return f'<svg style="position:absolute;left:0;top:0" width="1024" height="300">{s}</svg>'
def rect2(x, y, w, h): return f'<path d="{rect(x, y, w, h)}"/>'
def panel():
    W, H = 440, 616
    cut = lambda g, c=26: f"M{g+c} {g}H{W-g-c}L{W-g} {g+c}V{H-g-c}L{W-g-c} {H-g}H{g+c}L{g} {H-g-c}V{g+c}z"
    s = '<defs><radialGradient id="pg" cx=".5" cy=".36" r=".8"><stop offset="0" stop-color="#1d1a26"/><stop offset=".6" stop-color="#110f18"/><stop offset="1" stop-color="#08070c"/></radialGradient><filter id="s2"><feGaussianBlur stdDeviation="5"/></filter></defs>'
    s += f'<path d="{cut(8)}" fill="#000" opacity=".75" filter="url(#s2)"/><path d="{cut(9)}" fill="url(#pg)" opacity=".965"/>'
    # a compass rose cut into the plate, faint, behind the words
    rose = "".join(f'<path d="M0 0L{r*.12} {-r*.2}L0 {-r}L{-r*.12} {-r*.2}z" transform="rotate({a})"/>' for a, r in [(i * 90, 150) for i in range(4)] + [(45 + i * 90, 96) for i in range(4)])
    ticks = "".join(f'<path d="M0 -168V{-178 if i % 6 else -186}" transform="rotate({i*5})"/>' for i in range(72))
    s += f'<g transform="translate(220 316)" fill="none" stroke="#caa35a" stroke-opacity=".10" stroke-width="1.4">{rose}<circle r="166"/><circle r="190"/>{ticks}<circle r="60"/></g>'
    s += mat("brass", f'<path fill-rule="evenodd" d="{cut(9)} {cut(16)}"/>')
    s += f'<path d="{cut(24, 24)}" fill="none" stroke="#e8c27a" stroke-opacity=".5" stroke-width="1.5"/>'
    for x, y in ((37, 37), (403, 37), (37, 579), (403, 579)): s += mat("brass", f'<path d="M{x} {y-8}l8 8l-8 8l-8-8z"/>')
    return f'<svg style="position:absolute;left:0;top:304px" width="{W}" height="{H}">{s}</svg>'
def divider():   # 360 x 24: a rule with a diamond in its middle
    s = '<defs><linearGradient id="dl"><stop offset="0" stop-color="#e8c27a" stop-opacity="0"/><stop offset=".25" stop-color="#e8c27a" stop-opacity=".9"/><stop offset=".75" stop-color="#e8c27a" stop-opacity=".9"/><stop offset="1" stop-color="#e8c27a" stop-opacity="0"/></linearGradient></defs>'
    s += '<rect x="0" y="11" width="164" height="1.600" fill="url(#dl)"/><rect x="196" y="11" width="164" height="1.600" fill="url(#dl)"/>' + mat("gold", '<path d="M180 3l9 9l-9 9l-9-9z"/><path d="M165 8.500l3.500 3.500l-3.500 3.500l-3.500-3.500z M195 8.500l3.500 3.500l-3.500 3.500l-3.500-3.500z"/>')
    return f'<svg style="position:absolute;left:448px;top:308px" width="360" height="24">{s}</svg>'
def plate():   # 272 x 72: the brass name plate on the shelf's front
    s = '<defs><linearGradient id="pb" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f0cc7c"/><stop offset=".45" stop-color="#c9963f"/><stop offset=".6" stop-color="#e2b75f"/><stop offset="1" stop-color="#a87428"/></linearGradient></defs>'
    s += mat("brass", '<path d="M14 5h244l9 9v44l-9 9H14l-9-9V14z"/>') + '<path d="M17 9h238l8 8v38l-8 8H17l-8-8V17z" fill="url(#pb)" stroke="#5a3a10" stroke-opacity=".8" stroke-width="1.4"/>'
    s += '<path d="M20 13h232l7 6.500v33l-7 6.500H20l-7-6.500v-33z" fill="none" stroke="#5a3a10" stroke-opacity=".45" stroke-width="1"/>' + mat("gold", rivets([(20, 36), (252, 36)], 3))
    return f'<svg style="position:absolute;left:448px;top:340px" width="272" height="72">{s}</svg>'
def parts(png):
    more = K.material("dkwood", (52, 31, 17), .2, ".004 .16", 31, k1=.5, sc=.12, lc="#ffd9a0") + K.material("shwood", (104, 62, 32), .3, ".006 .2", 32, k1=.4, sc=.35, lc="#ffd9a0")
    save(K.draw(f'<svg width="0" height="0"><defs>{more}</defs></svg>{shelf()}{panel()}{divider()}{plate()}', 1024, 1024), "KeepsakeParts", png)

def blp(im, path):   # (tools/items/pack.py's writer, for a sheet that isn't square too)
    mips, m = [], im
    while True:
        w, h = m.size; mips.append(PK.dxt5(m if min(w, h) >= 4 else m.resize((max(4, w), max(4, h)))))
        if w == h == 1: break
        a = np.asarray(m, np.float32); al = a[..., 3:] / 255; q = Image.merge("RGBA", [Image.fromarray(x) for x in np.moveaxis(np.dstack([a[..., :3] * al, a[..., 3:]]).round().astype(np.uint8), 2, 0)])
        b = np.asarray(q.resize((max(1, w // 2), max(1, h // 2)), Image.BOX), np.float32); al = np.maximum(b[..., 3:] / 255, 1e-3)
        m = Image.fromarray(np.dstack([b[..., :3] / al, b[..., 3:]]).clip(0, 255).astype(np.uint8), "RGBA")
    off, o = [], 148 + 1024
    for b in mips: off.append(o); o += len(b)
    z = lambda l: struct.pack("<16I", *(l + [0] * (16 - len(l))))
    open(path, "wb").write(b"BLP2" + struct.pack("<IBBBBII", 1, 2, 8, 7, 1, *im.size) + z(off) + z([len(b) for b in mips]) + b"\0" * 1024 + b"".join(mips))
def save(im, name, png):
    blp(im, os.path.join(OUT, name + ".blp"))
    if png: im.save(os.path.join(png, name + ".png"))
    print(name, im.size, os.path.getsize(os.path.join(OUT, name + ".blp")) // 1024, "KB")
def feet():
    import re
    art = open(os.path.join(K.ROOT, "ArcadePackArt.lua"), encoding="utf-8").read()
    names = re.findall(r'"([^"]+)"', next(l for l in art.splitlines() if "BOSS[n] = i - 1" in l).split("BOSS[n]")[0])
    sheets = [np.asarray(Image.open(os.path.join(OUT, "PackBosses%d.blp" % k)).convert("RGBA"))[..., 3] for k in (1, 2)]; out = []
    for i, n in enumerate(names):
        if n in ("PACK", "JUMBO", "SUPER JUMBO"): continue
        a, j, cols = (sheets[0], i, 8) if i < 32 else (sheets[1], i - 32, 4)
        c = a[j // cols * 256:j // cols * 256 + 256, j % cols * 256:j % cols * 256 + 256]
        gap = 255 - int(np.nonzero((c > 150).sum(1) >= 5)[0].max())
        if gap > 9: out.append('["%s"] = %d' % (n, gap))
    p = os.path.join(K.ROOT, "ArcadeKeepsake.lua"); s = open(p, encoding="utf-8").read()
    s = re.sub(r"(?m)^local FOOT = .*$", lambda m: "local FOOT = { " + ", ".join(out) + " }", s, count=1); open(p, "w", encoding="utf-8", newline="\n").write(s); print(out)
if __name__ == "__main__":
    a = sys.argv[1:]; png = a[a.index("--png") + 1] if "--png" in a else None
    want = [x for x in a if x in ("plinths", "parts", "feet")] or ["plinths", "parts"]
    if "plinths" in want: plinths(png)
    if "parts" in want: parts(png)
    if "feet" in want: feet()
