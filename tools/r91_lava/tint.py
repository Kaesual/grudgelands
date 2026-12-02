#!/usr/bin/env python3
"""Round 91 lane LAVA: the demonic lava's tile, the Nether lava's tile tinted crimson.

The Nether lava draws default's animated lava source (mods/BASE/default, BlockMen,
CC BY-SA 3.0). This turns every colour of that sheet's palette by HUE_SHIFT degrees
(orange and red become crimson) and keeps the pixels, the frames and the palette's
order, so the animation is the same and only the colour differs.

    python3 tools/r91_lava/tint.py          writes the texture
    python3 tools/r91_lava/tint.py --check  exits 1 when the file differs from a rebuild
"""
import argparse
import colorsys
from io import BytesIO
from pathlib import Path
import sys

from PIL import Image

REPO = Path(__file__).resolve().parents[2]
SOURCE = REPO / "mods/BASE/default/textures/default_lava_source_animated.png"
TARGET = REPO / "mods/ITEMS/grug_nether/textures/grug_nether_demonic_lava_animated.png"
HUE_SHIFT = -30


def build():
    image = Image.open(SOURCE)
    assert image.mode == "P", image.mode
    palette = image.getpalette()
    turned = []
    for i in range(0, len(palette), 3):
        h, l, s = colorsys.rgb_to_hls(*(v / 255 for v in palette[i:i + 3]))
        rgb = colorsys.hls_to_rgb((h + HUE_SHIFT / 360) % 1.0, l, s)
        turned.extend(round(v * 255) for v in rgb)
    result = image.copy()
    result.putpalette(turned)
    buf = BytesIO()
    result.save(buf, format="PNG", compress_level=9)
    return buf.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = build()
    if args.check:
        same = TARGET.exists() and Image.open(BytesIO(data)).convert("RGBA").tobytes() == \
            Image.open(TARGET).convert("RGBA").tobytes()
        print("tint: " + ("matches" if same else "DIFFERS from a rebuild"))
        return 0 if same else 1
    TARGET.write_bytes(data)
    print(f"tint: wrote {TARGET.relative_to(REPO)} ({len(data)} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
