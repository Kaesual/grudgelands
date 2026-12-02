#!/usr/bin/env python3
"""Round 89.2 MODELS: the three picked boss bodies from tools/boss_draft/ into the game.

Writes (or with --check byte-compares) the meshes and textures under
mods/ENTITIES/grug_mobs/ and tools/r892_models/measure.lua, the bodies'
measured bounds the fixture reads (portable_test.lua). The meshes are the
draft's writer's output (tools/boss_draft/rig.py), byte-equal to the draft's
own files, which the load proof ran in the real client; the textures are its
atlas (tools/boss_draft/materials.py) at rest and in Duewarden's two heat
states. The draft page and its other three bodies stay where they are.

Usage (repository root): python3 tools/r892_models/build.py [--check]
"""
import argparse
from io import BytesIO
from pathlib import Path
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
DRAFT = REPO / "tools" / "boss_draft"
sys.path.insert(0, str(DRAFT))

import numpy as np  # noqa: E402
from materials import paint  # noqa: E402
from motion import ranges  # noqa: E402
from rig import ReadModel, export  # noqa: E402

MOBS = REPO / "mods" / "ENTITIES" / "grug_mobs"
# boss -> the draft's body
BODIES = {"flintback": "mantle", "auditor_nemm": "ledger", "duewarden": "die"}
TEXTURES = {"grug_mobs_boss_bodies.png": 0, "grug_mobs_duewarden_heat1.png": 1,
            "grug_mobs_duewarden_heat2.png": 2}


def png(image):
    # tools/boss_draft/build.py png(): the same encoder settings, the same bytes
    buffer = BytesIO()
    image.save(buffer, "PNG", compress_level=7)
    return buffer.getvalue()


def bounds(points):
    lo, hi = points.min(axis=0), points.max(axis=0)
    return "{" + ", ".join(f"{v:.3f}" for v in (*lo, *hi)) + "}"


def measure(boss, key, model):
    clips = ranges(key)
    last = max(b for _, b in clips.values())
    lines = [f"\t{boss} = {{", f'\t\tbody = "{key}",', f"\t\tframes = {last + 1},",
             "\t\tclips = {"]
    for name, (first, end) in clips.items():
        pts = np.concatenate([model.points(f) for f in range(first, end + 1)])
        lines.append(f'\t\t\t["{name}"] = {{first = {first}, last = {end}, bounds = {bounds(pts)}}},')
    lines.append("\t\t},")
    lines.append(f"\t\tstand = {bounds(model.points(0))},")
    if "Curl" in clips:
        lines.append(f"\t\tcurled = {bounds(model.points(clips['Curl'][1]))},")
    lines.append("\t},")
    return lines


def build(check):
    out = {}
    lines = ["-- Written by tools/r892_models/build.py (do not edit): the three bodies' bounds",
             "-- in nodes at the game's (the elite) size, feet at y 0, per clip over all its",
             "-- frames (0-based engine frames), the standing frame 0 and the curled last frame",
             "-- of Flintback's curl: {x0, y0, z0, x1, y1, z1}.",
             "return {"]
    for boss, key in BODIES.items():
        data = export(key)
        draft = (DRAFT / "models" / f"{key}.b3d").read_bytes()
        if data != draft:
            raise SystemExit(f"the writer's {key}.b3d differs from the draft's file")
        out[MOBS / "models" / f"grug_mobs_{boss}.b3d"] = data
        lines += measure(boss, key, ReadModel(key, data))
    lines.append("}")
    for name, heat in TEXTURES.items():
        data = png(paint(heat))
        draft = (DRAFT / "models" / ("materials.png" if heat == 0 else f"materials_heat{heat}.png"))
        if data != draft.read_bytes():
            raise SystemExit(f"the atlas at heat {heat} differs from the draft's {draft.name}")
        out[MOBS / "textures" / name] = data
    out[HERE / "measure.lua"] = ("\n".join(lines) + "\n").encode()
    for path, data in out.items():
        rel = path.relative_to(REPO)
        if check:
            if not path.is_file() or path.read_bytes() != data:
                raise SystemExit(f"stale or missing {rel}")
        else:
            path.write_bytes(data)
    print(f'{"Verified" if check else "Wrote"} {len(out)} files: 3 meshes, 3 textures, measure.lua')


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true")
    build(parser.parse_args().check)
