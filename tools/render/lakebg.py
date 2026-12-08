#!/usr/bin/env python3
"""A stand-in game backdrop for pictures of HUDs that sit on the world: a lake at dusk, 1920x1080 (render.py --bg FILE).
   python3 tools/render/lakebg.py OUT.png"""
import sys
import numpy as np
from PIL import Image, ImageFilter
W, H = 1920, 1080
rng = np.random.default_rng(4)
y = np.linspace(0, 1, H)[:, None]
hor = 0.52
sky = np.zeros((H, W, 3), np.float32)
t = np.clip(y / hor, 0, 1)
top, mid, low = np.array([22, 30, 58]), np.array([96, 66, 92]), np.array([214, 140, 96])
c = np.where(t < 0.6, top + (mid - top) * (t / 0.6), mid + (low - mid) * ((t - 0.6) / 0.4))
sky[:] = c[:, None, :] if c.ndim == 2 else c
img = sky.copy()
# the far hills
x = np.arange(W)[None, :]
hill = (hor - 0.06 - 0.05 * np.sin(x / 210.0) - 0.03 * np.sin(x / 90.0 + 1) - 0.02 * np.sin(x / 37.0)) * H
rows = np.arange(H)[:, None]
img[(rows > hill) & (rows < hor * H)] = np.array([34, 32, 52])
# the water: the sky upside down, darker, with ripples
wy = rows >= hor * H
refl = np.flipud(sky)[: H][:, :, :]
shift = np.clip((hor * H - (rows - hor * H)).astype(int), 0, H - 1)
water = sky[shift[:, 0]] * 0.55 + np.array([8, 24, 40]) * 0.5
ripple = 0.5 + 0.5 * np.sin((rows - hor * H) * 0.45 + np.sin(x / 55.0) * 2.0)
water = water * (0.85 + 0.2 * ripple[..., None])
img = np.where(wy[..., None], water, img)
im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
im.save(sys.argv[1]); print("drew", sys.argv[1])
