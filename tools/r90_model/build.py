#!/usr/bin/env python3
"""Rebuild the three shipped meshes, skins, MOBS handover, probe data and offline plates."""
import argparse
import base64
import hashlib
from io import BytesIO
import json
from pathlib import Path
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
SKIN = TOOLS / "r90_skin"
DRAFT = TOOLS / "r90_nether_draft"
MOD = TOOLS.parent / "mods/ENTITIES/grug_mobs"
sys.path.extend(map(str,(SKIN, DRAFT, TOOLS / "r33_c3", TOOLS / "r28_a3")))

import numpy as np

from binding import Binding
from cast import CAST
from choreography import FPS
from exposures import ANGLES, LIGHTS, framing, render
from mesh import Readback, TO_ENGINE, export
from sculpt import paint, specimen
from pigments import DRAFTS, atlas


def png(image):
    buf = BytesIO()
    image.save(buf,"PNG",compress_level=9)
    return buf.getvalue()


def uri(data):
    return "data:image/png;base64," + base64.b64encode(data).decode()


def numbers(values):
    return ", ".join(f"{v:g}" for v in values)


def measure(m, rig, clips, binding):
    """Measure the one selectable body in its bind and vulnerable poses."""
    original,_ = specimen(m.key)
    count = len(original.points)
    assert np.allclose(rig.pose(0)[:count],original.points*TO_ENGINE - [0,binding.depth,0],atol=1e-6)
    assert np.array_equal(rig.tris[:len(original.tris)],np.asarray(original.tris)[:,[0,2,1]])
    assert np.allclose(rig.normals[:count], original.normals*TO_ENGINE)
    if not binding.depth:
        assert np.allclose(rig.uv, original.uv)
    rest = rig.pose(0)
    assert len(rig.weighted) == len(binding.pivots)
    assert np.array_equal(np.unique(rig.tris), np.arange(rig.count))
    selection = [rest]
    envelope = []
    rows = []
    offset = 0
    for c in clips:
        live = [rig.pose(offset+i) for i in range(c.length)]
        coords = np.stack(live)
        assert np.isfinite(coords).all() and np.max(abs(coords[:,:,1].min(axis=1) + binding.depth)) < .001
        assert np.max(abs(coords-coords[0])) > .01, (m.name,c.name,"stationary clip")
        if binding.depth:
            # Compare decoded vertices, including all seven fixed contact lips.
            assert np.allclose(coords[-1], rest,atol=1e-6), (m.name,c.name,"idle return")
            assert np.allclose(coords[:,count:], rest[None,count:],atol=1e-6)
        if c.loop:
            assert np.allclose(coords[-1],coords[0],atol=1e-6), (m.name,c.name,"loop seam")
        if c.name in ("vent_warn","stuck","shoulder_open","fuse_warn"):
            # A whipping tail can pass beyond the standing footprint. Keep
            # the target around the body and every vulnerable neck position.
            indices = [i for i,w in enumerate(binding.mesh.weights) if "Needle" not in w and "Tail" not in w]
            selection.append(coords[:,indices].reshape(-1,3))
        envelope.extend((coords.min(axis=(0,1)),coords.max(axis=(0,1))))
        rows.append(dict(name=c.name,cue=c.cue,first=offset,last=offset+c.length-1,
                         still=offset+c.still,loop=c.loop))
        offset += c.length
    ranges = {c["name"]:c for c in rows}
    if m.key == "imp":
        fuse = ranges["fuse_warn"]
        assert fuse["last"] - fuse["first"] == 2*FPS
        assert rig.pose(fuse["still"])[:,1].max() < rig.pose(0)[:,1].max() - .10
    else:
        crown = lambda f: rig.joint_point("Crown", f)
        strike = ranges["attack"]["still"]
        mouth = rig.joint_point("Crown",strike,np.array([-.01,.14,.50])*10*binding.factor*TO_ENGINE)
        assert mouth[1] > .5 and crown(strike)[2] > crown(0)[2]+.18
    if m.key == "brood":
        f = ranges["clutch_release"]["still"]
        for n in ("EggL","EggR"):
            ids = [i for i,w in enumerate(binding.mesh.weights) if n in w]
            extent = np.ptp(rig.pose(f)[ids],axis=0)
            assert np.all(np.ptp(rig.pose(f+1)[ids],axis=0) < .002*extent)
        assert crown(ranges["shoulder_open"]["still"])[0] > crown(0)[0] + .5
    points = np.vstack(selection)
    low = np.floor((points.min(axis=0)-.009)*20)/20
    low[1] = 0
    high = np.ceil((points.max(axis=0)+.009)*20)/20
    if m.key != "brood":
        assert m.size[0] <= 2 and m.size[2] <= 2 and m.size[1] <= 3
    # The boxes are gameplay contracts: the game's selection boxes (Round 90
    # FIGHT step 2), measured over the clips the rooted bodies play, needle
    # and tail aside (the Cradleback's at her final size, before the elite path's 1.4).
    boxes = {"worm":[-.65,0,-.35,.5,1.2,1.4], "brood":[-1.45,0,-1.6,1.6,2.2,2.2]}
    return rows, boxes.get(m.key,[*low,*high]), np.ptp(envelope,axis=0)


def probe_entry(m, row, mesh, skin):
    # The sixth field is the clip's key pose (the still the offline page
    # shows), which the graphical capture freezes; init.lua reads five.
    clips = "\n".join('            {"%s", %d, %d, %d, %s, %d},' % (
        c["name"],c["first"],c["last"],FPS,str(c["loop"]).lower(),c["still"]) for c in row["clips"])
    anchors = "\n".join('            {"%s", %d, {%s}},' % (n,f,numbers(at)) for n,_,f,at in row["anchors"])
    return f'''    {{
        id = "{m.id}", mesh = "{m.stem}.b3d", texture = "{m.stem}.png",
        collision = {{{numbers(m.collision)}}},
        selection = {{{numbers(row["selection"])}, rotate = true}},
        b3d_sha1 = "{hashlib.sha1(mesh).hexdigest()}",
        png_sha1 = "{hashlib.sha1(skin).hexdigest()}",
        clips = {{
{clips}
        }},
        anchors = {{
{anchors}
        }},
    }},'''


def build(check, selection):
    mismatches = []
    def output(path, data):
        if isinstance(data,str):
            data = data.encode("utf-8")
        if path.is_file() and path.read_bytes() == data:
            return
        if check:
            mismatches.append(str(path.relative_to(TOOLS.parent)))
        else:
            path.write_bytes(data)

    choice = SKIN/"selected.txt"
    selected = selection or choice.read_text().strip()
    if selected not in ("current",*DRAFTS):
        raise SystemExit(f"Unknown selection in {choice}: {selected!r}")
    output(choice,selected+"\n")
    textures = {"current":paint(), **{key:atlas(key) for key in DRAFTS}}
    for name in DRAFTS:
        output(SKIN/"skins"/(name+".png"),png(textures[name]))
    models = {}
    catalog, entries = [], []
    for m in CAST:
        image = textures["current" if m.key == "imp" else selected]
        skin = png(image)
        texture = np.asarray(image)
        binding = Binding(m.key)
        clips = m.clips()
        data = export(m.stem, binding, clips)
        rig = Readback(data, m.stem, clips)
        models[m.key] = rig
        rows, box, span = measure(m, rig, clips, binding)
        output(MOD / "models" / (m.stem+".b3d"), data)
        output(MOD / "textures" / (m.stem+".png"), skin)
        row = dict(name=m.name, key=m.key, stem=m.stem, kind=m.kind, size=m.size, distance=m.distance,
                   note=m.binding_note, collision=list(m.collision), selection=box, clips=rows,
                   verts=rig.count, tris=len(rig.tris), bones=len(binding.pivots), span=list(span))
        row.update(depth=binding.depth, texture_size=image.width, skin="current" if m.key=="imp" else selected)
        catalog.append(row)
        # Report attach offsets in ten mesh units per node, relative to an
        # animated bone. A server projectile can use the sampled object space.
        coords = {}
        if m.key != "imp":
            coords["Crown"] = (np.array([-.01,.14,.50])*binding.factor*10, "attack", 6)
        else:
            coords["Fuse"] = (np.array([.35,.17,.06])*binding.factor*10, "fuse_warn", 0)
        if m.key == "brood":
            for n in ("EggL","EggR"):
                coords[n] = (np.zeros(3), "clutch_release", 7)
        row["anchors"] = []
        for n,(local,clip,frame) in coords.items():
            local = local * TO_ENGINE
            f = next(c["first"] for c in rows if c["name"]==clip)+frame
            if n == "Crown":
                row["shot_start"] = rig.joint_point(n, f-frame, local).round(3).tolist()
            row["anchors"].append((n,np.round(local,3).tolist(),f,rig.joint_point(n,f,local).round(3).tolist()))
        entries.append(probe_entry(m, row, data, skin))

        poses = [rig.pose(c["still"]) for c in rows]
        fr = framing(poses)
        row["scale"] = fr[0]
        row["picked"] = {v:{l:uri((DRAFT/"renders"/f"{m.key}_{v}_{l}.png").read_bytes())
                            for l in ("neutral","lava")} for v in ANGLES}
        for c,pts in zip(rows,poses):
            c["views"] = {}
            for view,angle in ANGLES.items():
                images = render(rig,pts,angle,fr,texture,clip_floor=bool(binding.depth))
                c["views"][view] = {l:uri(png(im)) for l,im in zip(LIGHTS,images)}
        print(f"{m.name}: {rig.count} vertices, {len(rig.tris)} triangles, {len(binding.pivots)} bones; "
              f"selection ({numbers(box)}); swept W/H/D {span.round(2)}")
    output(HERE / "grug_probe_r90_model/catalog.lua",
           "-- Generated by ../build.py from the checked media. Engine frames, inclusive.\nreturn {\n" +
           "\n".join(entries)+"\n}\n")
    from handover import handover
    output(HERE/"HANDOVER.md",handover(catalog))
    page = (HERE/"page.html").read_text().replace("__CSS__", (HERE/"page.css").read_text())
    page = page.replace("__JS__", (HERE/"page.js").read_text()).replace(
        "__CAST__", json.dumps(catalog,ensure_ascii=False,separators=(",",":"),allow_nan=False))
    output(HERE/"index.html",page)
    from gallery import gallery
    output(SKIN/"index.html",gallery(models,textures))
    if mismatches:
        raise SystemExit("Different or missing: "+" / ".join(mismatches))
    print(f"{'Verified' if check else 'Built'} 3 meshes, 3 skins, probe catalog, handover and both offline pages.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check",action="store_true")
    parser.add_argument("--skin",choices=("current",*DRAFTS),help="Select and retain the worm family skin")
    args = parser.parse_args()
    build(args.check,args.skin)
