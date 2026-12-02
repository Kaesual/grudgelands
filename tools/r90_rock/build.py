#!/usr/bin/env python3
"""Rebuild the rock sheets and the self-contained material comparison.

The user picked the breccia: its two sheets are the mod's textures. The other two
studies and the rejected predecessor (the comparison's reference) stay in studies/."""
import argparse
import base64
import json
from io import BytesIO
from pathlib import Path
import sys

sys.dont_write_bytecode = True

import numpy as np
from PIL import Image

from render import LIGHTS, scenes
from stone import materials

HERE = Path(__file__).resolve().parent
MOD = HERE.parents[1] / "mods/ITEMS/grug_nether"
KINDS = ("brimstone", "border_rock")
PICKED = "breccia"


def indexed_png(image):
    # An exact palette keeps downloads small and the sheet fully opaque.
    colors, indices = np.unique(np.asarray(image).reshape(-1, 3), axis=0, return_inverse=True)
    assert len(colors) <= 256
    result = Image.frombytes("P", image.size, indices.astype("uint8").tobytes())
    result.putpalette(colors.tobytes())
    buf = BytesIO()
    result.save(buf, format="PNG", compress_level=9)
    return buf.getvalue()


def uri(mime, data):
    return f"data:image/{mime};base64," + base64.b64encode(data).decode("ascii")


def pick_page(pairs, sheets):
    # Preserve texel colours and camera distance in every view, including grazing angles.
    reference = tuple(Image.open(HERE / "studies" / f"grug_nether_{k}.png").convert("RGB")
                      for k in KINDS)
    pairs = {**pairs, "old": reference}
    art = {name: {"sheets": sheets.get(name, [])} for name in pairs}
    for view, scene in scenes():
        for name, pair in pairs.items():
            exposures = {}
            for light in LIGHTS:
                buf = BytesIO()
                scene.render(pair, light).save(buf, "WEBP", lossless=True, method=3)
                exposures[light] = uri("webp", buf.getvalue())
            art[name][view] = exposures
    template = (HERE / "page.html").read_text(encoding="utf-8")
    return template.replace("__ROCK_ART__", json.dumps(art, separators=(",", ":"))).encode("utf-8")


def main(check):
    outputs = {}
    pairs = materials()
    sheets = {}
    for direction, pair in pairs.items():
        sheets[direction] = []
        for kind, sheet in zip(KINDS, pair):
            name = f"grug_nether_{kind}_{direction}.png"
            data = indexed_png(sheet)
            folder = MOD / "textures" if direction == PICKED else HERE / "studies"
            outputs[folder / name] = data
            sheets[direction].append(uri("png", data))
    outputs[HERE / "index.html"] = pick_page(pairs, sheets)

    for path, data in outputs.items():
        if check:
            if not path.is_file() or path.read_bytes() != data:
                raise SystemExit(f"Different or missing: {path}")
        else:
            path.write_bytes(data)
    print(f"{'Verified' if check else 'Built'} {len(outputs)} files.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    main(parser.parse_args().check)
