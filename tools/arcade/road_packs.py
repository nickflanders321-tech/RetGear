"""The five road sets' pack fronts, drawn with the dungeons' own maker (art_packfronts.py) from its frames and materials:
Media/Arcade/RoadPacks.blp, 1024 x 1024 DXT5: five fronts of 256 x 384 (four, then one), and beside the fifth, five
figures of 170 for the shape in the light when a pack bursts.
    python3 tools/arcade/road_packs.py          (needs Chrome, as the other fronts do; ArcadeRoad.lua has the cells)"""
import os
import art_packfronts as P
from PIL import Image
K, p = P.K, P.p
P.WORK = os.path.join(P.ROOT, "tools", "harness", ".cache", "t", "roadpacks")
SETS = {      # name: (kit, main colour, accent), the front
    "Legends of the Road": (("timber", "#6a3f1c", "#ffd08a"), p([("LEGENDS OF", .7), ("THE ROAD", 1)], "elwynn-forest", "Hogger", (236, 122, 66), (.5, .3), 1.1, yaw=.4, anim=17, at=.42, rim=(1.2, .8, .4))),
    "Famous Places": (("elven", "#2c5478", "#bfe4ff"), p([("FAMOUS", .74), ("PLACES", 1)], "stormwind-city", "Riding Gryphon", (262, 132, 70), (.5, .3), yaw=.75, pitch=-.1, persp=.8, rim=(.7, 1.0, 1.4))),
    "Companions and Common Folk": (("vine", "#4c6a2e", "#e4f2a0"), p([("COMPANIONS", 1), ("AND COMMON FOLK", .62)], "westfall", "Farmer Saldean", (150, 170, 66), (.5, .3), two=("Worg Pup", (120, 74, 190), {}), rim=(1.1, .95, .5))),
    "The Spellbook": (("arcane", "#4a3290", "#d8c4ff"), p([("THE", .6), ("SPELLBOOK", 1)], "dire-maul", "Archmage Ansirem Runeweaver", (214, 128, 60), (.5, .3), rim=(.8, .6, 1.5), yaw=.35, gain=1.2)),
    "Battlegrounds": (("orc", "#5e2622", "#ffc49a"), p([("BATTLEGROUNDS", 1)], "alterac-mountains", "Drek'Thar", (196, 168, 78), (.5, .3), two=("Vanndar Stormpike", (176, 84, 96), dict(yaw=.8)), rim=(1.2, .6, .4))),
}
if __name__ == "__main__":
    import sys
    names = list(SETS)
    for n, (k, c) in SETS.items(): K.KIT[n] = k; P.PACKS[n] = c
    f = P.fronts(names, scale=3); S = Image.new("RGBA", (1024, 1024))
    for i, n in enumerate(names):
        S.paste(f[n], (i % 4 * 256, i // 4 * 384))
        c = SETS[n][1]; b = P.alone(P.fit(Image.open(P.boss(c["boss"], c["o"])).convert("RGBA"), 170, 170, 4)); S.paste(b, (256 + i % 4 * 170, 384 + i // 4 * 170))
    s = Image.new("RGB", S.size, (74, 72, 88)); s.paste(S, (0, 0), S); s.save(os.path.join(P.WORK, "sheet.png"))
    if "look" not in sys.argv: P.IP.blp(S, os.path.join(P.MED, "RoadPacks.blp"))
