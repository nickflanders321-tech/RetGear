"""Pictures for items the client has no look for -> .cache/items/worn-<id>.png (tools/items/pack.py takes them with the rest).
    python3 tools/items/extra.py
Glaive of the Defender was never given a model: it borrows the Grand Marshal's Glaive's, turned the other way, in the steel and red of the Defenders."""
import os
import numpy as np
from PIL import Image, ImageOps
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "harness", ".cache", "items")
im = ImageOps.mirror(Image.open(os.path.join(D, "147317-147318.png")).convert("RGBA")); a = np.asarray(im, np.float32) / 255; g = a[..., :3].mean(-1, keepdims=True)
warm = np.clip((a[..., 0] - a[..., 2]) * 3, 0, 1)[..., None]; rgb = g * (1 - warm) * np.array([1.0, 1.02, 1.1]) * 1.12 + warm * np.stack([g[..., 0] * 1.55, g[..., 0] * .42, g[..., 0] * .36], -1)
Image.fromarray((np.dstack([np.clip(rgb, 0, 1), a[..., 3]]) * 255).astype(np.uint8), "RGBA").save(os.path.join(D, "worn-23051.png"))
