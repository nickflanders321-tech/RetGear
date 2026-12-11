"""Contact sheet of the detail-view card pictures in a card sweep dir (cards.sh DIR --views detail), cropped to the card.
    python3 tools/render/cardsheet.py DIR OUT.png [cols]
"""
import glob, json, os, sys
from PIL import Image, ImageDraw
d, out = sys.argv[1], sys.argv[2]
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 6
items = []
for f in sorted(glob.glob(os.path.join(d, "detail-*.json"))):
    if f.endswith(".models.json"): continue
    j = json.load(open(f))
    sw, sh = j["screen"]
    for m in j["marks"]:
        if m.get("label") and m["r"][2] - m["r"][0] > 150:
            l, b, r, t = m["r"]
            im = Image.open(f.replace(".json", ".png")).convert("RGB")
            k = im.size[0] / sw
            items.append((m["label"], im.crop((int(l * k), int((sh - t) * k), int(r * k), int((sh - b) * k)))))
            break
if not items: sys.exit("no cards")
W, H = 230, 322 + 14
rows = (len(items) + cols - 1) // cols
sheet = Image.new("RGB", (W * cols, H * rows), (20, 20, 24))
for i, (lab, im) in enumerate(items):
    ImageDraw.Draw(sheet).text(((i % cols) * W + 3, (i // cols) * H + 1), lab[:34], fill=(255, 255, 0))
    sheet.paste(im.resize((W, 322)), ((i % cols) * W, (i // cols) * H + 14))
sheet.save(out)
print(len(items), sheet.size)
