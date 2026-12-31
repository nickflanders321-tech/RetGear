"""Contact sheet: python3 tools/world/sheet.py OUT.png [cols] IMG..."""
import sys
from PIL import Image, ImageDraw
out, cols, fs = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
ims = [Image.open(f).convert("RGB") for f in fs]; w = 1800 // cols; hs = max(int(i.height * w / i.width) for i in ims)
S = Image.new("RGB", (w * cols, (hs + 16) * ((len(ims) + cols - 1) // cols)), (18, 18, 18)); d = ImageDraw.Draw(S)
for k, i in enumerate(ims):
    x, y = k % cols * w, k // cols * (hs + 16); S.paste(i.resize((w - 4, int(i.height * (w - 4) / i.width)), Image.LANCZOS), (x, y + 14)); d.text((x + 3, y + 1), fs[k].split("/")[-1][:-4], fill=(240, 220, 150))
S.save(out)
