"""The shared look of packs and card borders: materials (SVG filters), which kit each dungeon, raid and holiday uses, and
a page-to-picture helper. art_packfronts.py (pack fronts, debris) and art_borders.py (card rails, crests) draw with it.

A kit is a place's own materials: timber and iron for the Deadmines, brass gears for Gnomeregan. Every colour here is a
metal, wood or stone, never a rarity's colour: a border says where a card is from, its crest says how rare it is.
"""
import math, os, subprocess, tempfile
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
FONTS = os.path.join(ROOT, "Media", "Fonts")
CHROMES = [os.environ.get("CHROME", ""), "/mnt/c/Program Files/Google/Chrome/Application/chrome.exe", "/usr/bin/google-chrome", "/usr/bin/chromium"]

# place -> (kit, main colour, accent). The colours tint the crimps and the small text; neighbours in level order differ.
KIT = {
    "PACK": ("copper", "#8a4a22", "#ffb070"), "JUMBO": ("silver", "#5a6f96", "#cfe4ff"), "SUPER JUMBO": ("gold", "#9b6c1e", "#ffd36b"),
    "The Hall of Thanes": ("dwarf", "#6b5a3c", "#ffe0a0"), "Ragefire Chasm": ("lava", "#7a2a14", "#ffb070"), "Ruins of Lordaeron": ("gothic", "#46505a", "#b8e0c8"),
    "The Deadmines": ("timber", "#5a3a1e", "#ffcf8a"), "Wailing Caverns": ("vine", "#2c5a3a", "#a8f0b0"), "Shadowfang Keep": ("gothic", "#39406a", "#c0ccff"),
    "Blackfathom Deeps": ("coral", "#1e5668", "#9df0ff"), "Excavation Site: Wetlands": ("timber", "#4e5a32", "#e0e8a0"), "The Stockade": ("prison", "#4a4e58", "#dfe6f0"),
    "City of Dalaran": ("arcane", "#5a3a86", "#e0b8ff"), "Gnomeregan": ("gear", "#4b5a58", "#9df5e0"), "Razorfen Kraul": ("thorn", "#6a4a34", "#ffc8a0"),
    "Scarlet Monastery": ("scarlet", "#7a1a1e", "#ffd9a0"), "The Drowned City": ("coral", "#2a5a4e", "#a0ffe0"), "Razorfen Downs": ("thorn", "#3e4e66", "#b8dcff"),
    "Krol'dok Stronghold": ("orc", "#6e3a22", "#ffc090"), "Uldaman": ("dwarf", "#7a5c34", "#ffd890"), "Zul'Farrak": ("troll", "#8a6a2a", "#ffe690"),
    "Maraudon": ("vine", "#5a3c70", "#f0b0ff"), "Alcaz Prison": ("prison", "#2e5a6a", "#a8e8ff"), "Blackmaw Hold": ("orc", "#4a3c3a", "#ffb0a0"),
    "Blackrock Depths": ("lava", "#54301e", "#ffa860"), "The Temple of Atal'Hakkar": ("troll", "#2e5e3a", "#b0ff9a"), "Dire Maul": ("elven", "#5c5290", "#dcd0ff"),
    "Blackrock Spire": ("orc", "#6a1e1a", "#ff9a7a"), "Stratholme": ("gothic", "#4a4258", "#d8b8ff"), "Scholomance": ("gothic", "#3a5236", "#c0ffa0"),
    "The Shaper's Terrace": ("jungle", "#2e6a34", "#d0ff90"),
    "The Barrow Deeps": ("elven", "#2e4a5e", "#a0e0ff"), "Hyjal Summit": ("elven", "#4a3a6a", "#d8b0ff"), "Onyxia's Lair": ("dragon", "#33283f", "#d9a0ff"),
    "Lunar Festival": ("gift", "#7a1e2a", "#ffe090"), "Love is in the Air": ("gift", "#a03a62", "#ffd0e4"), "Children's Week": ("gift", "#2f6a9a", "#ffe9a0"),
    "Midsummer Fire Festival": ("gift", "#a8481a", "#ffe08a"), "Hallow's End": ("gift", "#5a2f78", "#ffb050"), "Feast of Winter Veil": ("gift", "#8a1a22", "#ffe9b0"),
}
KITS = sorted({k for k, _, _ in KIT.values()} - {"copper", "silver", "gold", "gift"})   # (the ones with card rails)

_FIL = '''<filter id="{id}" x="-5%" y="-5%" width="110%" height="110%" color-interpolation-filters="sRGB">
<feTurbulence type="fractalNoise" baseFrequency="{bf}" numOctaves="4" seed="{seed}" result="n"/>
<feColorMatrix in="n" type="matrix" values="{m}" result="c"/><feComposite in="c" in2="SourceAlpha" operator="in" result="base"/>
<feGaussianBlur in="SourceAlpha" stdDeviation="{bl}" result="b"/><feComposite in="b" in2="n" operator="arithmetic" k1="{k1}" k2="1" result="hgt"/>
<feSpecularLighting in="hgt" surfaceScale="{ss}" specularConstant="{sc}" specularExponent="{se}" lighting-color="{lc}" result="s"><feDistantLight azimuth="235" elevation="{el}"/></feSpecularLighting>
<feDiffuseLighting in="hgt" surfaceScale="{ss}" diffuseConstant="1.25" lighting-color="#fff" result="d"><feDistantLight azimuth="235" elevation="52"/></feDiffuseLighting>
<feComposite in="base" in2="d" operator="arithmetic" k1="1.15" result="lit"/><feComposite in="lit" in2="s" operator="arithmetic" k2="1" k3="1" result="o"/>
<feComposite in="o" in2="SourceAlpha" operator="in" result="p"/><feDropShadow in="p" dx="0" dy="{sh}" stdDeviation="{sb}" flood-color="#000" flood-opacity="{so}"/></filter>'''
def material(id, rgb, var, bf=".9", seed=2, bl=2.2, k1=.25, ss=5, sc=.9, se=16, lc="#fff", el=42, sh=2, sb=3, so=.8):
    """One material: rgb its colour, var how much the grain varies, bf the grain's size ("x y" for a wood's streaks)."""
    r, g, b = [x / 255 for x in rgb]; v = var
    m = f"{v} 0 0 0 {r-v/2} {v} 0 0 0 {g-v/2} {v} 0 0 0 {b-v/2} 0 0 0 0 1"
    return _FIL.format(id=id, bf=bf, seed=seed, m=m, bl=bl, k1=k1, ss=ss, sc=sc, se=se, lc=lc, el=el, sh=sh, sb=sb, so=so)
MATERIALS = "".join([
    material("wood", (118, 74, 38), .42, ".012 .22", 4, k1=.5, sc=.35, lc="#ffd9a0"), material("iron", (78, 80, 92), .16, ".7", 5, sc=1.1, lc="#cfe0ff"),
    material("brass", (176, 120, 48), .16, ".5", 6, sc=1.2, lc="#fff0b8"), material("stone", (112, 104, 116), .4, ".06", 7, k1=.8, sc=.3, lc="#e8dcff"),
    material("gold", (196, 146, 58), .14, ".4", 8, sc=1.4, se=20, lc="#fff6cf"), material("silver", (150, 160, 178), .12, ".4", 9, sc=1.3),
    material("copper", (178, 92, 44), .16, ".4", 10, sc=1.3, lc="#ffe0c0"), material("scale", (64, 38, 78), .25, ".1", 11, k1=.7, sc=1.1, lc="#d9b0ff"),
    material("crimson", (140, 26, 30), .12, ".4", 12, sc=1.0, lc="#ffc9b0"), material("cloth", (150, 28, 34), .12, ".9 .9", 13, k1=.35, sc=.15, lc="#ffb0a0"),
    material("sandstone", (176, 140, 84), .34, ".05", 14, k1=.8, sc=.3, lc="#fff0c8"), material("moss", (66, 92, 48), .4, ".09", 15, k1=.9, sc=.2, lc="#e0ffb0"),
    material("bone", (206, 192, 158), .22, ".08", 16, k1=.5, sc=.4, lc="#fffbe8"), material("basalt", (44, 38, 42), .22, ".07", 17, k1=.9, sc=.5, lc="#ffb080"),
    material("marble", (150, 146, 176), .28, ".025 .06", 18, k1=.3, sc=.8, lc="#fff"), material("coralmat", (54, 116, 122), .34, ".12", 19, k1=.9, sc=.8, lc="#c8fff4"),
    material("crystal", (128, 84, 196), .3, ".05", 20, k1=.4, ss=7, sc=1.4, se=24, lc="#f4e0ff"), material("hide", (108, 70, 44), .3, ".25", 21, k1=.8, sc=.2, lc="#ffd8b0"),
])
def mat(name, d, extra=""):
    return f'<g filter="url(#{name})" {extra}>{d}</g>'
def ring(outer, inner):
    return f'<path fill-rule="evenodd" d="{outer} {inner}"/>'
def rect(x, y, w, h):
    return f"M{x} {y}h{w}v{h}h{-w}z"
def gear(cx, cy, r, n=12):
    p = []
    for i in range(n * 4):
        a = 2 * math.pi * i / (n * 4); q = r if i % 4 in (0, 1) else r * .82
        p.append(f"{cx + q * math.cos(a):.1f} {cy + q * math.sin(a):.1f}")
    h = r * .42
    return '<path fill-rule="evenodd" d="M' + "L".join(p) + f'z M{cx-h} {cy}a{h} {h} 0 1 0 {2*h} 0a{h} {h} 0 1 0 {-2*h} 0z"/>'
def rivets(pts, r=3.2):
    return "".join(f'<circle cx="{x}" cy="{y}" r="{r}"/>' for x, y in pts)
DEFS = f'<svg width="0" height="0" style="position:absolute"><defs>{MATERIALS}</defs></svg>'

def _win(p):
    return subprocess.run(["wslpath", "-m", p], capture_output=True, text=True).stdout.strip() if os.path.exists("/usr/bin/wslpath") or os.path.exists("/bin/wslpath") else p
def fontcss():
    base = _win(FONTS)
    url = ("file:///" + base.lstrip("/")) if ":" in base else "file://" + base
    return "".join(f'@font-face{{font-family:{f};src:url("{url}/{n}.ttf")}}' for f, n in (("Cz", "Cinzel-ExtraBold"), ("Cs", "Cinzel-SemiBold"), ("Ma", "Marcellus-Regular")))
def draw(body, w, h, out=None, css="", scale=1):
    """An HTML body (w x h CSS pixels) drawn at scale, see-through where nothing is painted -> RGBA picture."""
    exe = next(c for c in CHROMES if c and os.path.exists(c)); tmp = os.path.join(ROOT, "tools", "harness", ".cache", "chrome"); os.makedirs(tmp, exist_ok=True)
    d = tempfile.mkdtemp(dir=tmp); page, png = os.path.join(d, "p.html"), out or os.path.join(d, "p.png")
    open(page, "w", encoding="utf-8").write(f"<!doctype html><meta charset=utf-8><style>{fontcss()}*{{box-sizing:border-box;margin:0}}html,body{{background:transparent;width:{w}px;height:{h}px;overflow:hidden}}{css}</style>{DEFS}{body}")
    wp = _win(page); url = "file:///" + wp.lstrip("/")
    subprocess.run([exe, "--headless=new", "--disable-gpu", "--no-first-run", "--allow-file-access-from-files", "--user-data-dir=" + _win(d) + "/u", f"--window-size={w},{h}", f"--force-device-scale-factor={scale}",
                    "--hide-scrollbars", "--default-background-color=00000000", "--screenshot=" + (_win(os.path.dirname(png)) + "/" + os.path.basename(png)), url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=180)
    im = Image.open(png).convert("RGBA"); im.load()
    import shutil; shutil.rmtree(d, ignore_errors=True)
    return im
def url(path):
    return "file:///" + _win(os.path.abspath(path)).lstrip("/")
def cap(path, w=None):
    """A picture as an <img> source for draw()."""
    return f'<img src="{url(path)}"' + (f' width="{w}"' if w else "") + ">"

if __name__ == "__main__":
    import re
    src = "".join(open(os.path.join(ROOT, f), encoding="utf-8").read() for f in ("ArcadeDungeons.lua", "ArcadeRaids.lua", "ArcadeHolidays.lua"))
    names = re.findall(r'^  \{ "((?:[^"\\]|\\.)+)", \d+, \d+, \d+, \{', src, re.M)
    print(len(names), "places;", "no kit:", [n for n in names if n not in KIT], "; kits", KITS)
    im = draw('<svg width="600" height="100">' + "".join(mat(m, f'<path d="M{8+i*33} 10h26v80h-26z"/>') for i, m in enumerate("wood iron brass stone gold silver copper scale crimson cloth sandstone moss bone basalt marble coralmat crystal hide".split())) + "</svg>", 600, 100, scale=2)
    im.save(os.path.join(ROOT, "tools", "harness", ".cache", "t", "kits.png")); print(im.size, im.getpixel((2, 2)))
