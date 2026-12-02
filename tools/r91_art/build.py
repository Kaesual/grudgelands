#!/usr/bin/env python3
"""Build original place media and the portable material book. --check writes nothing."""
import argparse
from io import BytesIO
from pathlib import Path
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
ROOT = TOOLS.parent
MOBS = ROOT/"mods/ENTITIES/grug_mobs"
NETHER = ROOT/"mods/ITEMS/grug_nether"
sys.path.extend(str(TOOLS/p) for p in ("r90_model","r90_nether_draft","r33_c3","r28_a3","r90_skin","r91_model","r90_rock"))

from PIL import Image
import numpy as np
from surface import Surface, block
from gallery import encoded, page, plate
import camp
import bone
import sac


def png(texture):
    stream = BytesIO()
    texture.save(stream,format="PNG",compress_level=9)
    return stream.getvalue()


def brood(output):
    data,rig,clips = sac.make()
    skins = [sac.skin(False),sac.skin(True)]
    output(MOBS/"models"/(sac.STEM+".b3d"),data)
    for tex,suffix in zip(skins,("", "_ripe")):
        output(MOBS/"textures"/(sac.STEM+suffix+".png"),png(tex))
    def pose(f,ripe):
        return plate([(rig,rig.pose(f),skins[ripe])],extent=(1.34,1.13,.45),size=(350,312))
    plates = []
    for name,(first,last,still) in clips.items():
        ripe = name in ("ripe","hatch")
        if name in ("idle","ripe"):
            step = 4 if name=="idle" else 1
            seq = [pose(f,ripe) for f in range(first,last,step)]
            im = encoded(seq[0],save_all=True,append_images=seq[1:],duration=step*50,loop=0)
        else:
            im = encoded(pose(still,ripe))
        plates.append((im,{"idle":"Idle · breathing","ripe":"Ripe · rapid pulse","hatch":"Hatch · fully open","die":"Die · final hold"}[name]))
    # Row and ten-node crop use the same poses as the client studio.
    floor = Surface()
    block(floor,(0,-.15,0),(8,.30,2),(0,0,1,1))
    floor.finish()
    for i,(p,n) in enumerate(zip(floor.points,floor.normals)):
        axis = np.argmax(abs(n))
        floor.uv[i] = p[[0,2] if axis==1 else [2,1] if axis==0 else [0,1]]/16
    rock = Image.open(NETHER/"textures/grug_nether_brimstone_breccia.png").convert("RGB")
    parts = [(floor,floor.points,rock)]
    for i,(name,(_,_,frame)) in enumerate(clips.items()):
        offset = np.array([i*2-3,0,0])
        parts.append((rig,rig.pose(frame)+offset,skins[name in ("ripe","hatch")]))
    hero = encoded(plate(parts,angle=0,elevation=12,size=(760,360)))
    # 720 vertical pixels / (2 * 10 nodes * tan(72°/2)).
    scale = 720/(20*np.tan(np.deg2rad(36)))
    distance = encoded(plate(parts,angle=0,elevation=7,size=(680,156),extent=(680/scale,156/scale,.40)))
    plates = [(hero,"Idle, ripe, hatched and crushed"),(distance,"Ten nodes · 720p crop at 72°"),*plates]
    print(f"Brood sac: {rig.count} vertices, {len(rig.tris)} triangles, {len(rig.weighted)} bones; {clips}")
    return ("nest","Brood sac","Three blood-red valves hold the yolk under tension. As the shell ripens the windows warm to amber and the three lips spring apart in a faster, wider pulse.","nest",plates,[("nest","Four poses on brimstone"),("nest_distance","Ten-node approach")])


def build(check):
    mismatch = []
    def output(path,data):
        if path.exists() and path.read_bytes()==data:
            return
        if check:
            mismatch.append(str(path.relative_to(ROOT)))
        else:
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(data)
    sections = [brood(output), bone.study(output,NETHER,HERE,png,encoded,plate),
                camp.study(output,NETHER,HERE,png,encoded,plate)]
    html = page(HERE,sections).encode()
    assert len(html)<8_000_000
    output(HERE/"index.html",html)
    if mismatch:
        raise SystemExit("Different or missing: "+", ".join(mismatch))
    print(f"{'PASS' if check else 'Built'} · {len(html):,} bytes in the offline page")


if __name__=="__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--check",action="store_true")
    build(cli.parse_args().check)
