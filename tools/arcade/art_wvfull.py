"""Winter Veil's ten Full art paintings (ArcadeWinterVeilArt.lua): Media/Arcade/WVArt.tga, a 1024 x 1024 atlas of 4 x 3
cells of 224 x 314 (the card's shape), in the order of the SVGs in tools/arcade/wvfull/ (their numbers are the cells).
Original Waypath+ art, drawn as SVG scenes.
    python3 tools/arcade/art_wvfull.py            renders each SVG with Playwright (Chromium) and packs the atlas
    python3 tools/arcade/art_wvfull.py PNGDIR     packs PNGs already rendered from the SVGs (same file names, .png)
"""
import glob, io, os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SVGS = sorted(glob.glob(os.path.join(HERE, "wvfull", "*.svg")))
OUT = os.path.join(HERE, "..", "..", "Media", "Arcade", "WVArt.tga")
CW, CH, COLS = 224, 314, 4


def render(svgs):
    from playwright.sync_api import sync_playwright
    out = []
    with sync_playwright() as p:
        b = p.chromium.launch()
        pg = b.new_page(viewport={"width": 448, "height": 627})
        for s in svgs:
            pg.goto("file://" + s)
            out.append(Image.open(io.BytesIO(pg.screenshot())).convert("RGB"))
        b.close()
    return out


def main():
    if len(sys.argv) > 1:
        ims = [Image.open(os.path.join(sys.argv[1], os.path.basename(s)[:-4] + ".png")).convert("RGB") for s in SVGS]
    else:
        ims = render(SVGS)
    atlas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 255))
    for i, im in enumerate(ims):
        im = im.resize((CW, CH), Image.LANCZOS).convert("RGBA")
        atlas.paste(im, ((i % COLS) * CW, (i // COLS) * CH))
    atlas.save(OUT, format="TGA", rle=False)
    print("wrote", OUT, len(ims), "paintings")


if __name__ == "__main__":
    main()
