"""Prismatic foil, built only from what a WoW frame can do: one base texture, then ADD-blended textures whose TexCoords slide with
the tilt, a sparkle sheet whose alpha twinkles, and a BLEND rim.  Each layer below is a plain RGBA texture; 'add' is the game's ADD blend
(dst = dst + src*alpha, clamped).  No CSS blend modes, no per-pixel shaders.   python3 foil_proto.py BASE.png MASK.png OUT_PREFIX
Writes OUT_PREFIX_tilt{-1,0,1}.png and OUT_PREFIX_strip.png (three tilts side by side) and the three layer textures."""
import sys, math, random
import numpy as np
from PIL import Image, ImageFilter
W, H = 512, 716
def add(dst, src_rgb, alpha):   # the game's ADD blend
    return np.clip(dst + src_rgb * alpha[..., None], 0, 255)
def rainbow_sheet():
    """Texture 1: 1024x1432 diagonal rainbow bands (2x the card, so tilt can slide a window over it), tileable on the slide axis."""
    h, w = H * 2, W * 2
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    t = (x * 0.62 + y * 0.78) / 340.0                    # position along the band axis
    r = 0.5 + 0.5 * np.sin(2 * math.pi * t)
    g = 0.5 + 0.5 * np.sin(2 * math.pi * (t + 1 / 3))
    b = 0.5 + 0.5 * np.sin(2 * math.pi * (t + 2 / 3))
    rgb = np.stack([r, g, b], -1) * 255
    # fine ruled lines (the "etched foil" look)
    ln = (np.sin((x * 0.78 - y * 0.62) / 2.6) > 0.78).astype(np.float32)[..., None]
    rgb = np.clip(rgb * 0.7 + ln * 38, 0, 255)
    return rgb
def glare_sheet():
    """Texture 2: one soft diagonal light streak on a wide sheet; it travels against the tilt."""
    h, w = H, W * 3
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    d = (x - w / 2) * 0.82 + (y - h / 2) * 0.57
    a = np.exp(-(d / 70.0) ** 2) * 0.9 + np.exp(-((d - 190) / 26.0) ** 2) * 0.35
    return a
def sparkle_sheet(seed=4):
    """Texture 3: scattered four-point stars (one 512x716 sheet); in game two copies with out-of-phase alpha give the twinkle."""
    rnd = random.Random(seed); im = np.zeros((H, W), np.float32)
    for _ in range(34):
        cx, cy, s = rnd.randint(14, W - 14), rnd.randint(14, H - 14), rnd.choice([3, 4, 5, 7, 10])
        yy, xx = np.mgrid[max(0, cy - 3 * s):min(H, cy + 3 * s + 1), max(0, cx - 3 * s):min(W, cx + 3 * s + 1)]
        dx, dy = (xx - cx).astype(np.float32), (yy - cy).astype(np.float32)
        core = np.exp(-(dx * dx + dy * dy) / (s * 0.5) ** 2)
        arms = np.exp(-(np.abs(dx) / (s * 0.18)) ** 2) * np.exp(-(np.abs(dy) / (s * 1.4)) ** 2) + np.exp(-(np.abs(dy) / (s * 0.18)) ** 2) * np.exp(-(np.abs(dx) / (s * 1.4)) ** 2)
        im[yy[0, 0]:yy[-1, -1] + 1, xx[0, 0]:xx[-1, -1] + 1] = np.maximum(im[yy[0, 0]:yy[-1, -1] + 1, xx[0, 0]:xx[-1, -1] + 1], np.clip(core + arms * 0.9, 0, 1))
    return im
def render(base, mask, rb, gl, sp, tilt):
    """tilt in -1..1 (card turned left..right)."""
    out = np.asarray(base.convert("RGB"), np.float32).copy()
    m = np.asarray(mask.split()[3], np.float32) / 255.0
    # layer 1: rainbow, ADD at alpha .22, window slides 220px across the 2x sheet as the card tilts (SetTexCoord)
    ox, oy = int(256 + tilt * 220), int(358 + tilt * 120)
    win = rb[oy - 0: oy + H, ox: ox + W] if oy + H <= rb.shape[0] and ox + W <= rb.shape[1] else rb[:H, :W]
    out = add(out, win, np.full((H, W), 0.22, np.float32) * m)
    # layer 2: glare streak, ADD, slides the opposite way
    gx = int(W + (-tilt) * 400 - W / 2)
    gwin = gl[:, max(0, gx): max(0, gx) + W]
    if gwin.shape[1] == W: out = add(out, np.full((H, W, 3), 255, np.float32), gwin * 0.4 * m)
    # layer 3: sparkles, ADD, alpha follows |tilt| so they bloom when the card is turned and rest low when it is flat
    a = (0.35 + 0.65 * abs(tilt)) * m
    out = add(out, np.stack([sp * 255] * 3, -1), a)
    # rim: BLEND, a thin prismatic edge (also a texture in game: one 9-slice border)
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    e = np.asarray(mask.split()[3].filter(ImageFilter.MinFilter(9)), np.float32) / 255.0
    rim = np.clip(m - e, 0, 1)
    hue = (x / W + y / H * 0.6 + tilt * 0.5) * 2 * math.pi
    rc = np.stack([127 + 128 * np.sin(hue), 127 + 128 * np.sin(hue + 2.1), 127 + 128 * np.sin(hue + 4.2)], -1)
    out = out * (1 - rim[..., None] * 0.9) + rc * rim[..., None] * 0.9
    res = Image.fromarray(out.astype(np.uint8), "RGB").convert("RGBA"); res.putalpha(mask.split()[3]); return res
def main(base_p, mask_p, pre):
    base = Image.open(base_p).convert("RGBA"); mask = Image.open(mask_p).convert("RGBA")
    rb, gl, sp = rainbow_sheet(), glare_sheet(), sparkle_sheet()
    Image.fromarray(rb.astype(np.uint8)).save(pre + "_tex_rainbow.png")
    Image.fromarray((gl * 255).astype(np.uint8)).save(pre + "_tex_glare.png")
    Image.fromarray((sp * 255).astype(np.uint8)).save(pre + "_tex_sparkle.png")
    outs = []
    for t in (-1, 0, 1):
        im = render(base, mask, rb, gl, sp, t); im.save("%s_tilt%d.png" % (pre, t)); outs.append(im)
    strip = Image.new("RGBA", (W * 3 + 40, H + 20), (0, 0, 0, 0))
    for i, im in enumerate(outs): strip.alpha_composite(im, (10 + i * (W + 10), 10))
    strip.save(pre + "_strip.png"); print("wrote", pre + "_strip.png")
if __name__ == "__main__":
    main(*sys.argv[1:4])
