#!/usr/bin/env python3
"""Round 90 GEN2: the glowing brimstone's texture, a plain variant of the brimstone sheet
(the user's pick of lane ROCK, mods/ITEMS/grug_nether/textures/grug_nether_brimstone_breccia.png),
no outside art. The cracks between the fragments (the pixels darker than their
neighbourhood) burn ember orange, the fragments take a dull red warmth; the sheet keeps its
256 px and its world alignment (16 texels a node), so a glowing node shows the same
fragments as the rock round it, only alight.

Usage: python3 tools/r90_gen/glow/texture.py <repo> [--check]
"""
import sys

import numpy as np
from PIL import Image

repo = sys.argv[1]
src = f"{repo}/mods/ITEMS/grug_nether/textures/grug_nether_brimstone_breccia.png"
dst = f"{repo}/mods/ITEMS/grug_nether/textures/grug_nether_glowing_brimstone_breccia.png"

rgb = np.asarray(Image.open(src).convert("RGB"), dtype=np.float64) / 255.0
lum = rgb @ np.array([0.299, 0.587, 0.114])
# the neighbourhood's mean (a 9 x 9 box, wrapping: the sheet tiles)
k = 4
acc = np.zeros_like(lum)
for dy in range(-k, k + 1):
    for dx in range(-k, k + 1):
        acc += np.roll(np.roll(lum, dy, 0), dx, 1)
mean = acc / (2 * k + 1) ** 2
crack = np.clip((mean - lum) / 0.08, 0.0, 1.0)  # 1 in the deep cracks
ember = np.array([1.0, 0.45, 0.12])
warm = np.array([0.55, 0.22, 0.12])
base = 0.35 + 0.65 * lum[..., None]
out = base * warm * 1.6 * (1 - crack[..., None]) + ember * crack[..., None]
img = Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")
img = img.quantize(colors=64, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
if "--check" in sys.argv:
    have = Image.open(dst)
    same = have.size == img.size and np.array_equal(np.asarray(have.convert("RGB")), np.asarray(img.convert("RGB")))
    print("PASS" if same else "FAIL", dst)
    sys.exit(0 if same else 1)
img.save(dst, optimize=True)
print("wrote", dst)
