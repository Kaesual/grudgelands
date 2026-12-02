#!/usr/bin/env python3
"""Build the Round 91 B3Ds, original skins, offline page and integration contracts."""
import argparse
import hashlib
from pathlib import Path
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
MOD = TOOLS.parent/"mods/ENTITIES/grug_mobs"
BASE = TOOLS/"r90_model"
DRAFT = TOOLS/"r90_nether_draft"
sys.path.extend(map(str,(BASE,DRAFT,TOOLS/"r33_c3",TOOLS/"r28_a3",TOOLS/"r90_skin")))

import numpy as np
import look2
import wing_clearance
from breaker_hide import skin as breaker_skin
from cast91 import CAST
from creditor91 import bailiff_skin, creditor_skin
from yoke_motion import SUSTAIN, flutter
from exposures import ANGLES, framing
from gallery91 import companions, lineup, page, plateau, uri, views
from handoff91 import handover, nums
from mesh import Readback, TO_ENGINE, export
from movement import breaker_death
from paint import atlas, png
from plumb import plant_upper_feet
from statues import broken, pack, surface


def lua_catalog(rows):
    entries = []
    for r in rows:
        clips = []
        for c in r["clips"]:
            if c.get("preview"):
                continue
            interior = ', interior = {' + nums(c["interior"]) + '}' if "interior" in c else ''
            clips.append(f'      {{"{c["name"]}", {c["first"]}, {c["last"]}, 20, {str(c["loop"]).lower()}, {c["still"]}{interior}}},')
        markers = [f'      {{"{label}", {frame}, {{{nums(at)}}}}},'
                   for label,_,_,frame,at in r["sockets"]]
        extras = [f'      {{"{key}", "{sha}"}},' for key,sha in r["extra_media"]]
        entries.append(f'''  {{
    id = "{r["id"]}", mesh = "{r["mesh"]}", texture = "{r["texture"]}",
    b3d_sha1 = "{r["mesh_sha"]}", png_sha1 = "{r["skin_sha"]}",
    collision = {{{nums(r["collision"])}}}, selection = {{{nums(r["selection"])}, rotate = true}},
    clips = {{
'''+ "\n".join(clips)+"\n    },\n    anchors = {\n"+"\n".join(markers)+
           "\n    },\n    extra_media = {\n"+"\n".join(extras)+"\n    },\n  },")
    return ("-- Generated from the decoded media by ../build.py.\n"
            "-- Holds play guard -> hold -> guard once. Only the inclusive interior range loops.\n"
            "return {\n"+"\n".join(entries)+"\n}\n")


def describe(rig, clips):
    rows = []
    start = 0
    for c in clips:
        first,last = rig.pose(start),rig.pose(start+c.length-1)
        if c.loop:
            assert np.allclose(first,last,atol=2e-6),(c.name,"loop seam")
        samples = [rig.pose(start+i) for i in range(c.length)]
        assert all(np.isfinite(p).all() for p in samples)
        if c.name=="die":
            assert not np.allclose(last,first), "die ends in the starting pose"
            assert np.allclose(last,samples[c.still],atol=2e-6), "die ends outside the fallen pose"
            assert np.allclose(last,samples[c.keys[-2][0]],atol=2e-6), "die leaves the final hold"
        if c.name=="perch":
            assert all(np.allclose(first,p) for p in samples)
        else:
            assert any(np.max(abs(p-first))>.004 for p in samples), c.name
        rows.append(dict(name=c.name,first=start,last=start+c.length-1,still=start+c.still,
                         cue=c.cue,loop=c.loop))
        start += c.length
    return rows


def check_dead_body(rig, binding, frame):
    """Measure the decoded B3D at floor-relative entity scale, in nodes."""
    heights = rig.pose(frame)[:,1]
    joints = {rig.names[j]: ids for j,ids,*_ in rig.weighted}
    torso = heights[binding.torso_vertices].min()
    assert abs(torso) < .02, ("floating or buried torso", frame, torso)
    for limb in ("PalmR", "PalmL", "KneeR", "KneeL"):
        assert heights[joints[limb]].min() < .04, ("floating limb", frame, limb)
    assert heights[binding.skull_vertices].min() < .04, ("floating skull", frame)
    for bone, ids in joints.items():
        if not bone.startswith(("Wing", "Wrist")):
            assert heights[ids].min() >= -.08, ("below floor", frame, bone)
    return torso


def make(m, output, friends, check):
    binding,clips = m.bind(),m.motion()
    bridge_demon = m.pick in ("bruiser","collector")
    for c in clips:
        assert all(p.keys() <= binding.parents.keys() for _,p in c.keys), (m.name,c.name)
    extra_media = []
    def extra(path,raw):
        output(MOD/path,raw)
        extra_media.append((path,hashlib.sha1(raw).hexdigest()))
    stem = m.stem
    mesh_stem = "grug_mobs_nether_imp" if m.suffix=="bailiff" else stem
    if m.suffix=="bailiff":
        data = (MOD/"models"/(mesh_stem+".b3d")).read_bytes()
    else:
        data = export(stem,binding,clips)
    if m.pick=="collector":
        data = plant_upper_feet(data,clips)
    if m.pick=="yokehorn":
        data = flutter(data, clips)
    rig = Readback(data,mesh_stem,clips)
    accents = {"gargoyle_boss_pale":{"wick":"a79e8a"}, "gargoyle_boss_ember":{"ember":"995339"},
               "succubus_boss":{"ivory":"b0a7a5"}}
    if m.pick=="yokehorn":
        if check:
            wing_clearance.check(rig,clips)
            print("Wing clearance verified through all 20 clips at quarter-frame intervals.")
        tex = creditor_skin()
    elif bridge_demon:
        tex = breaker_skin(m.pick == "collector")
    elif m.suffix=="bailiff":
        tex = bailiff_skin()
    else:
        tex = atlas(m.pigment,accents.get(m.suffix))
    skin = png(tex)
    if m.suffix!="bailiff":
        output(MOD/"models"/(stem+".b3d"),data)
    output(MOD/"textures"/(stem+".png"),skin)
    rows = describe(rig,clips)
    idx = {c["name"]:c for c in rows}
    draws = [(rig,rig.pose(c["still"]),tex) for c in rows]
    details = []
    if bridge_demon:
        die = idx["die"]
        torso = check_dead_body(rig, binding, die["last"])
        print(f'{m.name} torso at frame {die["last"]}: {torso:z.6f} nodes above floor.')
        details.append(f'The back settles onto the tread. The wings pass through it. '
                       f'Keep the origin at floor height through the two-second hold on frame {die["last"]}.\n')
    if m.suffix=="gargoyle":
        base = surface(rig.pose(idx["perch"]["first"]),rig.normals,rig.uv,rig.tris)
        assert np.allclose(base.points,binding.mesh.points*TO_ENGINE,atol=1e-6)
        for suffix,model,box in [
                ("statue",base,(-.93,-.5,-.65,.93,1.6,.79)),
                ("statue_broken",broken(base,binding.mesh.parts),(-.89,-.5,-.65,.93,.55,.72))]:
            extra("models/"+stem+"_"+suffix+".b3d",pack(stem+"_"+suffix,stem,model))
            points = model.points - [0,.5,0]
            assert (points.min(axis=0) >= np.array(box[:3])-1e-6).all()
            assert (points.max(axis=0) <= np.array(box[3:])+1e-6).all()
            details.append(f'`models/{stem}_{suffix}.b3d` uses the ordinary slate skin. Static node, {len(model.points):,} vertices and {len(model.tris):,} triangles. Height {np.ptp(model.points[:,1]):.2f} nodes. Set both `selection_box` and `collision_box` to `{{type = "fixed", fixed = {{{nums(box)}}}}}` in node-local coordinates.\n')
            if suffix=="statue_broken":
                rows.append(dict(idx["perch"],name="broken stone",preview=True,cue="A sealed fracture across the wings, shoulders and wrists."))
                draws.append((model,model.points,tex))
        ember = atlas(m.pigment,{"wick":"945437"})
        extra("textures/"+stem+"_ember.png",png(ember))
        details.append(f'Torch reveal uses `textures/{stem}_ember.png` on the living entity. Restore the base skin when the torch leaves. Both node meshes use `visual_scale = 1` and `paramtype = "light"`. Place the node in the first air cell over the plinth. Place the live feet at its centre minus 0.5 Y. Match facing and light at the plinth.\n')
        rows.append(dict(idx["perch"],name="torch slit",preview=True,cue="Near a torch, only the recessed slit warms."))
        draws.append((rig,base.points,ember))
    if m.pick=="bruiser":
        f = idx["gust"]["still"]
        wrist = [i for i,w in enumerate(binding.mesh.weights) if "WristR" in w]
        assert np.linalg.norm((rig.pose(f)-rig.pose(f-1))[wrist],axis=1).max()>1
        walk = idx["walk"]
        assert all(np.ptp(rig.pose(f)[:,0])<3 for f in range(walk["first"],walk["last"]+1))
    if m.pick=="wardens":
        details.append("Allow 8 × 8 nodes of gallery floor and 5 clear overhead for the two plinths and a traversable aisle. The two arch-tip sockets bound the seam. Exchange send and receive on successive casts. A surviving twin can use the Latchstone clips.\n")
    if m.pick=="matron":
        details.append("Allow 7 × 7 nodes and 4 clear overhead for two aisles around a buttress. Use the selected mask socket for its own line of sight. A single rotated body selection covers the ruff. Return through `fold` when the echo ends.\n")
    if m.pick=="collector":
        hit = idx["plumb_drop"]["still"]
        tip = rig.joint_point("Plumb",hit)
        assert tip[1]<-2 and abs(rig.joint_point("KneeR",hit)[1]-rig.joint_point("KneeR",0)[1])<1e-5
        details.append("Allow 9 × 9 nodes and 5 clear above the upper gallery. For the Bone Bridge, place the islet landing under the outside wing, about 3 nodes below the Collector's tread. The weight tip reaches a fixed 2.89 nodes below his feet on the drop beat. Keep the shaft clear to that landing and resolve the hit there. Use `plumb_mark → plumb_drop → plumb_haul`.\n")
    if m.pick=="yokehorn":
        axe = binding.sockets["Axe eye"][1]*TO_ENGINE
        targets = {k:rig.joint_point("Axe",idx[k]["still"],axe) for k in ("sweep_windup","sweep","point")}
        assert targets["sweep_windup"][0] > 4 and targets["sweep"][0] < -2
        assert targets["point"][2] > 4
        lit = creditor_skin(True)
        extra("textures/"+stem+"_lit.png",png(lit))
        i = rows.index(idx["paid"])
        draws[i] = (rig,draws[i][1],lit)
        details.extend(["During `count`, flicker the brand on the finger beats by alternating the base skin and `grug_mobs_nether_boss_lit.png` through `grug_mobs.set_base_texture(self, {skin})`. Hold the lit skin throughout `paid`. Restore the base skin on exit, interrupt or reset. The steel, eyes and hide are identical on both skins.\n",
            "The terrain and encounter code own translation, lava and visibility. Rise from the 3 × 3 column to the 5 × 3 landing. The horns and blades overhang the three-node charge body. Use the paired hoof sockets for the furrow. After `wade` or `sink`, hide him as he passes below the surface. `foreclose` is the enrage. The 2-second stamp can land inside its 3-second encounter warning. `swing` is the ordinary attack.\n",
            "The four holds in the clip table go from guard to the held pose and back to guard when played once over their full range. To sustain one, play its entry once and repeat only the indicated interior frames. Continue into the next action on its cue, or play the tail to return to guard.\n"])
        for name,(a,b) in SUSTAIN.items():
            clip = idx[name]
            first,last = clip["first"],clip["last"]
            clip["interior"] = (first+a,first+b)
            assert not clip["loop"] and first < first+a < first+b < last
            assert np.allclose(rig.pose(first+a),rig.pose(first+b),atol=2e-6)
            assert np.allclose(rig.pose(first),rig.pose(0)) and np.allclose(rig.pose(last),rig.pose(0))
        details.append(f'On death he lies still from frame {idx["die"]["still"]} through the final frame {idx["die"]["last"]}. Keep that final pose until removal.\n')
    if m.suffix=="bailiff":
        details.append("Use the existing Wickling B3D with this texture. The encounter uses walk, ordinary scratch and death. The body also retains its original fuse and flash ranges.\n")
    sockets = []
    for label,(n,local,c) in binding.sockets.items():
        f = idx[c]["still"]
        offset = local*TO_ENGINE
        sockets.append((label,n,offset.round(3).tolist(),f,rig.joint_point(n,f,offset).round(3).tolist()))
    framing_poses = [p for _,p,_ in draws]
    if bridge_demon:
        # Preserve the accepted camera for every plate, including the other clips.
        original = breaker_death(original=True)
        old_rig = Readback(export(stem,binding,[original]),stem,[original])
        framing_poses[rows.index(idx["die"])] = old_rig.pose(original.still)
    fr = framing(framing_poses)
    for c,(model,pts,texture) in zip(rows,draws,strict=True):
        c["views"] = views(model,pts,fr,texture,clip_floor=bridge_demon and c["name"]=="die")
    row = dict(name=m.name,id="nether_"+m.suffix,mesh=mesh_stem+".b3d",texture=stem+".png",
               mesh_sha=hashlib.sha1(data).hexdigest(),skin_sha=hashlib.sha1(skin).hexdigest(),
               collision=m.collision,selection=m.selection,elite=m.pick in ("wardens","matron","collector"),
               texture_size=tex.width,verts=rig.count,
               tris=len(rig.tris),bones=len(rig.weighted),note=m.note,details=details,clips=rows,
               sockets=sockets,extra_media=extra_media,scale=fr[0],distance=(18 if m.pick=="yokehorn" else 8),kind="Nether cast")
    row["picked"] = {view:{l:uri((DRAFT/"renders"/f"{m.pick}_{view}_{l}.png").read_bytes())
                            for l in ("neutral","lava")} for view in ANGLES}
    row["family"] = lineup([*friends,(rig,rig.pose(0),tex)])
    if m.pick=="yokehorn":
        row["plateau"] = plateau(rig,0,tex)
    return row


def build(check):
    different = []
    def output(path,data):
        if isinstance(data,str):
            data = data.encode()
        if path.is_file() and path.read_bytes()==data:
            return
        if check:
            different.append(str(path))
        else:
            path.write_bytes(data)
    friends = companions(MOD,TOOLS)
    rows = []
    for m in CAST:
        row = make(m,output,friends,check)
        rows.append(row)
        print(m.name,row["verts"],row["tris"],row["bones"],flush=True)
    output(HERE/"HANDOVER.md",handover(rows))
    output(HERE/"grug_probe_r91_model/catalog.lua",lua_catalog(rows))
    html = page(HERE,BASE,rows).encode()
    if len(html) >= 8_000_000:
        raise ValueError(f"Offline gallery is {len(html):,} bytes and must be under 8 MB")
    output(HERE/"index.html",html)
    comparison = look2.page(HERE,MOD)
    output(HERE/"look2.html",comparison)
    output(HERE/"REPORT-look2.md",look2.report(HERE,len(comparison)))
    if different:
        raise SystemExit("Different or missing: "+", ".join(different))
    print("Verified" if check else "Built",len(rows),"creatures, media, handover, probe catalogue and offline plates.")
    print("Three-cast study:",len(comparison),"bytes; original joint paths verified outside the revised demon deaths.")


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check",action="store_true")
    mode.add_argument("--stage-look2",type=Path,metavar="PROBE",help="stage the paired client shoot")
    mode.add_argument("--look2-shots",type=Path,metavar="DIR",help="embed a completed client shoot")
    args = parser.parse_args()
    if args.stage_look2:
        look2.stage(args.stage_look2)
    elif args.look2_shots:
        look2.import_shots(HERE,args.look2_shots,MOD)
        comparison = look2.page(HERE,MOD)
        (HERE/"look2.html").write_bytes(comparison)
        (HERE/"REPORT-look2.md").write_text(look2.report(HERE,len(comparison)))
    else:
        build(args.check)
