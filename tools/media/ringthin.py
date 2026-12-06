#!/usr/bin/env python3
"""Draw a hairline ring (Media/RingThin.tga, 128 x 128, white on clear: the add-on tints it). Used by the seal over a
page whose list is all done (UIParts.lua, RG.UISeal); Media/Ring.tga is the heavier one the gear pips use.
    python3 tools/media/ringthin.py"""
import os
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'Media')
N, S, STROKE = 128, 8, 4          # size, supersampling, stroke in pixels (about a pixel and a half at 36)
big = Image.new('L', (N * S, N * S), 0)
d = ImageDraw.Draw(big)
m = 3 * S
d.ellipse([m, m, N * S - m, N * S - m], outline=255, width=STROKE * S)
a = big.resize((N, N), Image.LANCZOS)
im = Image.new('RGBA', (N, N), (255, 255, 255, 0))
im.putalpha(a)
path = os.path.join(OUT, 'RingThin.tga')
im.save(path)
print('wrote', path)
