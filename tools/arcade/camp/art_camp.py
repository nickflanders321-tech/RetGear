"""Camp object card mockups: each camp object's model from the game (render_objects.py, models/) on a painted backdrop,
drawn with the same card layout as the mount Mythics (tools/arcade/mounts/art_mounts.py). Writes /tmp/camp_cards/*.png
(512x716, transparent corners) and a contact sheet. Needs Python Playwright with Chromium.   python3 art_camp.py
"""
import os, sys, types
HERE = os.path.dirname(os.path.abspath(__file__))
MP = os.path.join(HERE, "..", "mounts")
sys.path.insert(0, MP)
src = open(os.path.join(MP, "art_mounts.py")).read()
src = src.replace("MOUNT  ·  BEAST  ·  MYTHIC", "@@TYPE@@").replace(">MYTHIC</div>", ">CAMP</div>").replace(">M-%02d</div>", ">C-%02d</div>")
am = types.ModuleType("art_mounts_camp"); am.__file__ = os.path.join(MP, "art_mounts.py")
exec(compile(src, am.__file__, "exec"), am.__dict__)
T, SK = am.T, am.SK
M = os.path.join(HERE, "models") + os.sep
def card(key, name, f, typ, sky, far, mid, ground, fog, lm, x, sc, lmcol, sun, motes, glow, flavour, dark, tc):
    th = T(sky=SK(*sky), horizon=.56, sun=sun, far=far, mid=mid, ground=ground, fog=fog, landmark=lm, lm_x=x, lm_scale=sc, lm_col=lmcol, motes=motes)
    return (key, name, M + f + ".png", th, glow, flavour, dark, tc, typ)
SPEC = [
 ("forge", "Master Forge", "master_forge", "Blacksmithing  ·  300", ("#1a0a08", "#5a1a10", "#c8501a", "#ffb050", "#2a1008"), "#4a1a12", "#2a0e0a", ("#3a1e12", "#0c0604"), "#e8803a", "spires", .5, 1.1, "#1a0806", (.5, .5, 40, "#ffc070"), "#ffc070", "255,150,60", "Needed for the finest arms.", "18,8,6", "#ffe2c0"),
 ("lab", "Alchemy Laboratory", "alchemy_laboratory", "Alchemy  ·  300", ("#0a1a18", "#1a5a48", "#58c8a0", "#d8ffd0", "#1a2a20"), "#1a4a44", "#0e2e2c", ("#1a3a2a", "#06100c"), "#7ae0b8", "temple", .5, 1.0, "#0a2220", (.5, .5, 36, "#e0ffd8"), "#c8ffd0", "140,255,190", "Bubbling since midnight.", "6,16,14", "#d8fff0"),
 ("hut", "Fishing Hut", "fishing_hut", "Fishing  ·  300", ("#0a2a5a", "#1a7aa8", "#58c8c8", "#f8e8a0", "#20401c"), "#1a5a6a", "#0e3a48", ("#1c4a20", "#071208"), "#8ae0d0", "mesa", .7, .9, "#0e3a44", (.7, .44, 36, "#fff4b0"), "#fff4b0", "180,250,240", "Rare fish, and bait for all.", "6,18,22", "#d0fcff"),
 ("loom", "Loom", "loom", "Tailoring  ·  300", ("#2a1a44", "#8a4a8a", "#e88a7a", "#ffe0a0", "#4a2a30"), "#6a3a5a", "#3a2040", ("#4a2a30", "#120a0c"), "#f0a898", "arch", .5, .9, "#4a2a50", (.3, .46, 38, "#fff0c8"), "#ffe0a0", "255,200,150", "Many recipes start here.", "18,10,22", "#ffe8d8"),
 ("sew", "Sewing Machine", "sewing_machine", "Tailoring  ·  300", ("#1a1038", "#4a3a8a", "#a878c8", "#ffd8f0", "#2a2038"), "#3a3070", "#221a4a", ("#2a2040", "#0a0812"), "#d0a8e0", "arch", .3, .9, "#2a2058", (.7, .46, 34, "#ffe8f8"), "#ffd8f0", "220,170,255", "Stitched to measure.", "14,10,28", "#f0e4ff"),
 ("oven", "Iron Oven", "iron_oven", "Cooking  ·  300", ("#2a1208", "#8a3a14", "#e88a2a", "#ffd890", "#3a2010"), "#5a2a14", "#341608", ("#4a2a14", "#120a04"), "#f0a050", "mesa", .3, 1.0, "#3a1a0c", (.5, .46, 40, "#ffd890"), "#ffd890", "255,170,80", "For the most advanced recipes.", "22,10,6", "#ffe8c8"),
 ("foundry", "Molten Foundry", "molten_foundry", "Mining  ·  300", ("#120404", "#4a0c0c", "#c8321a", "#ff8a2a", "#200806"), "#2a0a0a", "#1a0606", ("#2a0c08", "#080202"), "#d85a2a", "spires", .5, 1.2, "#160606", (.5, .56, 60, "#ff9a3a"), "#ff9a3a", "255,120,40", "Heavy Thorium starts here.", "16,5,4", "#ffd0b8"),
 ("arcane", "Arcane Forge", "arcane_forge", "Blacksmithing  ·  300", ("#0a0a30", "#2a2a8a", "#6a5ae0", "#d8d0ff", "#1a1a3a"), "#2a2a70", "#16164a", ("#1a1a3a", "#060612"), "#9a8aff", "pines", .5, 1.2, "#12123a", (.5, .4, 40, "#e0d8ff"), "#d8d0ff", "170,150,255", "Hammered from pure magic.", "8,8,26", "#e6e0ff"),
 ("anarch", "Anarchist's Workbench", "anarchists_workbench", "Engineering  ·  300", ("#041a2a", "#0e4a7a", "#2a9ad0", "#c8f0ff", "#102030"), "#0e3a5a", "#082a44", ("#16303a", "#060c10"), "#6ac8f0", "temple", .7, 1.0, "#0a2a44", (.3, .44, 34, "#d8f4ff"), "#c8f0ff", "120,200,255", "Sparks fly, rules do not.", "4,14,24", "#d8f4ff"),
 ("plague", "Plague Doctor's Laboratory", "plague_doctor", "First Aid  ·  300", ("#0a1408", "#2a4a1a", "#7aa83a", "#e0f0a0", "#1a2410"), "#2a4a20", "#16300e", ("#2a3a14", "#080c04"), "#a8d870", "pines", .6, 1.0, "#14280c", (.5, .46, 34, "#f0ffc0"), "#e0f0a0", "200,240,120", "Poultices and potions.", "8,16,6", "#eaffd0"),
 ("trap", "Trapper's Workbench", "trapper_workbench", "Skinning  ·  300", ("#101808", "#3a4a1a", "#8a7a3a", "#f0d890", "#2a2410"), "#3a3a1a", "#242410", ("#3a3014", "#0c0a04"), "#c8b068", "pines", .4, 1.0, "#1e1e0a", (.7, .44, 34, "#fff0b0"), "#f0d890", "230,200,120", "A bench with a bite.", "14,12,6", "#f6ecd0"),
]
# cost, attack, health, rules text (kept in step with camp_designs.lua; csim.lua checks the balance)
RULES = {
 "forge": (4, 0, 3, "Battlecry: Equip a 1/3 Hammer. At the end of your turn, give your weapon +1 Attack."),
 "lab": (3, 0, 2, "Battlecry: Restore 4 Health to your hero. At the end of your turn, gain +0/+1."),
 "hut": (2, 0, 3, "Battlecry: If you control another Camp object, draw a card. At the end of your turn, restore 2 Health to your hero."),
 "loom": (2, 0, 3, "Battlecry: If you control another Camp object, draw a card. At the end of your turn, gain 1 Armor."),
 "sew": (3, 0, 3, "At the end of your turn, give your other minions +0/+1."),
 "oven": (3, 0, 4, "At the end of your turn, restore 1 Health to all your characters."),
 "foundry": (4, 0, 4, "At the end of your turn, deal 1 damage to a random enemy."),
 "arcane": (3, 0, 4, "Spell Damage +1"),
 "anarch": (4, 0, 3, "At the end of your turn, summon a 1/1 Gizmo."),
 "plague": (3, 0, 4, "At the end of your turn, deal 1 damage to a random enemy minion and restore 1 Health to your hero."),
 "trap": (3, 0, 3, "Taunt. Deathrattle: Deal 2 damage to a random enemy minion."),
}
def gem(x, y, txt, col, S):
    return '<div style="position:absolute;left:%dpx;top:%dpx;width:%dpx;height:%dpx;border-radius:50%%;background:radial-gradient(circle at 35%% 30%%,%s);border:%dpx solid #fff3c9;box-shadow:0 %dpx %dpx rgba(0,0,0,.6);text-align:center;font:800 %dpx/%dpx Cz;color:#fff;text-shadow:0 %dpx %dpx #000">%s</div>' % (x*S, y*S, 24*S, 24*S, col, S, S, 3*S, 15*S, 22*S, S, 2*S, txt)
def layout(h, key, S):
    c, a, hp, t = RULES[key]
    box = ('<div style="position:absolute;left:%dpx;top:%dpx;width:%dpx;height:%dpx;box-sizing:border-box;padding:%dpx %dpx;border-radius:%dpx;background:rgba(10,8,18,.72);border:1px solid rgba(255,233,168,.35);'
           'font:600 %dpx/1.3 Inter,Arial,sans-serif;color:#f4efe2;text-align:center;display:flex;align-items:center;justify-content:center">%s</div>') % (22*S, 288*S, 212*S, 44*S, 3*S, 8*S, 6*S, 9.3*S, t)
    gems = gem(6, 6, c, "#5aa8ff,#1a4aa8", S) + gem(6, 328, a, "#ffd85a,#a86a10", S) + gem(226, 328, hp, "#ff7a6a,#a01a1a", S)
    return h.replace("</div></body></html>", box + gems + "</div></body></html>")
TGA = "--tga" in sys.argv   # python3 art_camp.py --tga : write Media/Arcade/CampCard01..11.tga (no stats or rules on the art)
def main():
    import re
    from PIL import Image
    from playwright.sync_api import sync_playwright
    body = Image.open(os.path.join(am.OUT, "Body.tga")).convert("RGBA")
    alpha = body.split()[3].point(lambda v: 255 if v > 200 else (0 if v < 8 else v))
    out = "/tmp/camp_cards_tga" if TGA else "/tmp/camp_cards"; os.makedirs(out, exist_ok=True); cards = []
    with sync_playwright() as p:
        b = p.chromium.launch(); pg = b.new_page(viewport={"width": am.W * am.S, "height": am.H * am.S})
        for i, s in enumerate(SPEC):
            c = card(*s)
            h = am.html(c[:8], i)
            h = h.replace("C-%02d" % (i + 6), "C-%02d" % (i + 1)).replace("@@TYPE@@", "CAMP OBJECT  ·  " + c[8].upper())
            if not TGA: h = layout(h, c[0], am.S)   # (the in-game card has no stats or rules painted on: the Battle code draws them)
            pg.set_content(h); pg.wait_for_timeout(250)
            tmp = "%s/%02d_%s.png" % (out, i + 1, c[0]); pg.locator("#c").screenshot(path=tmp, omit_background=True)
            art = Image.open(tmp).convert("RGBA").resize((am.W, am.H), Image.LANCZOS)
            o = Image.new("RGBA", body.size, (0, 0, 0, 0)); o.paste(art, (0, 0)); o.putalpha(alpha); cards.append(o.crop((0, 0, am.W, am.H)))
            Image.open(tmp).save(tmp)   # keep the hi-res
            if TGA:
                o.save(os.path.join(am.OUT, "CampCard%02d.tga" % (i + 1)), compression=None)
        b.close()
    sh = Image.new("RGB", (am.W * 4 + 50, am.H * 3 + 40), (24, 24, 31))
    for k, im in enumerate(cards): sh.paste(im, (10 + (k % 4) * (am.W + 10), 10 + (k // 4) * (am.H + 10)), im)
    sh.save(out + "/sheet.png"); print("wrote", len(cards), "cards to", out)
if __name__ == "__main__":
    main()
