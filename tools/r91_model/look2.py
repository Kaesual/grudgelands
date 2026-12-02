"""Pack the paired study and stage the same poses for the disposable client studio."""
import base64
import hashlib
from io import BytesIO
import json
from math import asin, degrees

import numpy as np
from PIL import Image

from armatures import breaker
from cast91 import CAST
from creditor91 import body, creditor_skin
from mesh import Readback, TO_ENGINE, export
from paint import atlas, png
from plumb import plant_upper_feet
from sculpt import paint, player
from yoke_motion import clips as yoke_clips, flutter

# Approved first casts, from the original client probe's media catalogue.
FIRST = {
    "demon": "9b61e7bcb0b5075b0e9effa5f426b661e73987fd",
    "demon_boss": "1d501dd11b32b10e3fa7a2841d131e2d9105e4af",
    "boss": "7508bc2e6e9659f5c80f5d213e3b64ade25995ec",
}
# Digests of the second pass shown in the coordinator's client photographs.
SECOND = {
    "demon": ("8e5a9045152e7843e28fc21f4cf9a21775ed8a81", "fce47af66921d828ad728b81bc508e35d243c1ce"),
    "demon_boss": ("6dd9f7102c9e910ac035a444313b4cdd8546294a", "49a12ec2ca3ecf3882ff05d0618e34e434a64392"),
    "boss": ("69c882dea1528c015a8fa6ff680e633fbaed4554", "d60709b9808d8ff4b187cbcb4fda07153da4e4f1"),
}
ENTRIES = [m for m in CAST if m.suffix in FIRST]
YOKEHORN = next(m for m in ENTRIES if m.suffix == "boss")
ANGLES = {"Front": 0, "Three-quarter": -33, "Side": -90, "Back": 180, "Rear three-quarter": -145}
NOTES = {
    "demon": [
        "The second cast joined the two chest bulbs into a single ribcage, tapered the shoulders and darkened the hip guard.",
        "The heavy lids in the client photographs almost closed the eyes. Two amber wedges now rise sharply from the nose, and a hooked mouth corner exposes a dull canine.",
        "Warm planes follow the chest into the armpits, break across the abdomen and run lengthwise down the arms and thighs.",
        "On his back, the two shoulder blades turn into the lats and a narrow spinal groove. The old horizontal band stays out so the slope of each blade reads across the wing roots.",
    ],
    "demon_boss": [
        "The second cast gave the Collector the same continuous ribcage and dark leather hip guard beneath his open sails.",
        "Pale amber eyes widen towards the temples under a wedged brow, and the lifted upper lip shows his teeth as he sights down the shaft.",
        "The chest shelf, abdomen and long arm and thigh muscles carry the same burnt-umber shading as the Bankbreaker. Two sloping shoulder blades frame the spine between the sails.",
    ],
    "boss": [
        "Step 4 used the orange-red of the eyes across the whole wing. Step 5 gives the membrane a chestnut ground with rubbed folds and fine oxblood veins branching from the wrist.",
        "The short arm takes its colour from the hide. The inner fingers darken towards the horn tone. Both skins carry the same leather when the belly brand lights.",
        "In guard the tips span 2.71 nodes across a 4.22-node shoulder line. The first wings spanned 7.30 nodes and step 3 spanned 5.38. The crowns still reach 4.51 nodes.",
        "From behind, the three fingers cut two scallops into each trailing edge. In profile the fingers sweep aft and the near wing clears the back. In front guard only a fleck shows.",
        "The wings give two quick beats on the climb, recoil, payment and enrage. Look from the front on rise frame 99 for a glimpse of the tips. The wings tuck as he falls and stay folded on the floor.",
    ],
}


def reference_mesh(m, cast):
    binding = body(cast=cast, leather=False) if m.suffix == "boss" else breaker(m.suffix == "demon_boss", cast)
    clips = yoke_clips(cast=cast) if m.suffix == "boss" else m.motion(original=True)
    data = export(m.stem, binding, clips)
    if m.suffix == "demon_boss":
        data = plant_upper_feet(data, clips)
    if m.suffix == "boss" and cast == 5:
        data = flutter(data, clips)
    digest = {1: FIRST[m.suffix], 2: SECOND[m.suffix][0], 4: "9a7816a54d3bb3ceca2d2178bbbfa2efa926178d",
              5: "6975ca5ea1f2a4dd03bfbf8eed8936be35a8c19d"}[cast]
    assert hashlib.sha1(data).hexdigest() == digest, (m.name, cast)
    return data


def reference_skin(m, lit=False):
    digest = SECOND[m.suffix][1]
    if m.suffix == "boss":
        data = png(creditor_skin(lit=lit, leather=False))
        if lit:
            digest = "ce85edb7c423285185e4624ab85e71b496e6e076"
    else:
        accents = {"brass":"8f714c", "wick":"c5b295"} if m.suffix == "demon_boss" else None
        data = png(atlas("umber", accents))
    assert hashlib.sha1(data).hexdigest() == digest, m.name
    return data


def clips_for(m):
    start = 0
    clips = {}
    for c in m.motion():
        clips[c.name] = dict(start=start, end=start+c.length-1, beat=start+c.still, loop=c.loop)
        start += c.length
    return clips


def camera_for(m, archive=False):
    # Leave room for the axe above Yokehorn and the figure at his shoulder.
    boss = m.suffix == "boss"
    return dict(distance={"demon":5, "demon_boss":6.2, "boss":8.8 if archive else 9.6}[m.suffix],
                height=m.selection[4]*.48, chest=m.selection[4]*(.65 if boss else .63),
                face=2.73 if m.suffix == "demon_boss" else 2.34, figure=3.85 if boss else 0)


def shot_list(m, archive=False, step3=False, colour_study=False):
    camera = camera_for(m, archive)
    clips = clips_for(m)
    shots = []
    seen = set()

    def add(clip, view, light, framing="Full length", frame=None, distance=None):
        full = framing == "Full length"
        x, y, z, fov = 0, camera["height"], 0, 46
        if framing == "Face":
            y, z, fov = camera["face"], .28, 15
        elif framing == "Wing detail":
            x = -2.4 if archive else (-1.35 if step3 else -.90)
            y, z, fov = 4, -1.12, 29
        elif framing == "Chest":
            y, fov = camera["chest"], 29
        if clip == "plumb_drop":
            y = .2
        frame = clips[clip]["beat"] if frame is None else frame
        d = distance or (camera["distance"] if full else 3)
        key = (frame, view, light, framing, d)
        if key in seen:
            return
        seen.add(key)
        prefix = "look2" if archive else "look3"
        if m.suffix == "boss" and not archive:
            prefix = "look4" if step3 else "look5"
        eye = 1.47
        if colour_study:
            prefix = "look6"
            if framing == "Wing detail":
                eye = y
        shots.append(dict(name=f"{prefix}_{m.suffix}_{len(shots)+1:02d}", row="nether_"+m.suffix,
                          label=f"{clip.replace('_',' ')} · {framing} · {view} · {light} · {d:g} nodes · f{frame}",
                          clip=clip, angle=ANGLES[view], distance=d, target_y=y, target_x=x, target_z=z,
                          elevation=degrees(asin((eye-y)/d)), light=light, frame=frame, fov=fov,
                          figure_offset=camera["figure"] if full else 0))

    if colour_study:
        for light in ("Torch", "Dark", "Lava"):
            for view in ("Back", "Rear three-quarter", "Side", "Front"):
                add("stand", view, light)
            add("stand", "Back", light, "Wing detail")
            add("paid", "Rear three-quarter", light, frame=clips["paid"]["start"]+49)
        return shots

    for light in ("Torch", "Dark", "Lava"):
        for view in ("Front", "Three-quarter", "Side", "Back"):
            if view != "Side" or m.suffix == "boss":
                add("stand", view, light)
        add("stand","Three-quarter",light,"Chest")
    add("stand","Front","Torch","Chest")
    add("stand","Three-quarter","Torch",distance=15)
    if m.suffix == "boss":
        add("stand","Back","Torch","Wing detail")
        for clip, offsets in [("rise",(10,21)), ("surprised",(36,46)), ("paid",(4,49)),
                              ("foreclose",(7,16)), ("die",(10,44))]:
            for f in offsets:
                add(clip,"Back","Torch",frame=clips[clip]["start"]+f)
        if not archive:
            # Include the raised elbow as well as the chop, and catch the
            # axe on its way behind the wing before the breach reaches its apex.
            poses = {"stand": (0,), "rise": (10,21), "surprised": (36,46),
                     "sweep_windup": (4,), "sweep": (6,), "point": (4,), "pour": (3,6),
                     "yoke_lower": (4,), "yoke_run": (4,12), "yoke_stagger": (5,10),
                     "count": (30,), "collect": (3,), "paid": (4,49), "breach": (4,6,14),
                     "foreclose": (7,16), "die": (10,20,44)}
            for clip, offsets in poses.items():
                for f in offsets:
                    for view in ("Back", "Rear three-quarter", "Side"):
                        add(clip,view,"Torch",frame=clips[clip]["start"]+f)
            if not step3:
                # The second rebound briefly shows a tip as the body turns.
                for clip, offset in (("rise",25), ("surprised",36), ("paid",49), ("foreclose",20)):
                    add(clip,"Front","Torch",frame=clips[clip]["start"]+offset)
    else:
        add("gust","Front","Torch")
        add("charge","Three-quarter","Dark")
        if m.suffix == "demon_boss":
            add("plumb_drop","Three-quarter","Lava",distance=10)
        if not archive:
            for light in ("Torch","Dark"):
                for view in ("Front","Three-quarter"):
                    add("stand",view,light,"Face")
                add("stand","Front",light,distance=15)
    return shots


def stage(directory):
    (directory/"models").mkdir(exist_ok=True)
    (directory/"textures").mkdir(exist_ok=True)
    stem = "look2_step4_boss"
    (directory/"models"/(stem+".b3d")).write_bytes(reference_mesh(YOKEHORN, 5))
    for lit, suffix in [(False, ".png"), (True, "_lit.png")]:
        (directory/"textures"/(stem+suffix)).write_bytes(reference_skin(YOKEHORN, lit))
    shots = shot_list(YOKEHORN, colour_study=True)
    (directory/"look2.json").write_text(json.dumps(shots))
    print("Staged", len(shots), "pairs for", len(shots)*2, "client exposures.")


def encoded(raw):
    return base64.b64encode(raw).decode("ascii")


def packed(a, dtype):
    return encoded(np.asarray(a, dtype=dtype).tobytes())


def texture(im):
    return dict(rgb=encoded(im.convert("RGB").tobytes()), w=im.width, h=im.height)


def surface(points, normals, uv, tris, bones):
    return dict(points=packed(points,"<f4"), normals=packed(normals,"<f4"), uv=packed(uv,"<f4"), tris=packed(tris,"<u2"),
                bones=packed(bones,"u1"))


def geometry(rig, names):
    points = np.empty((rig.count,3))
    bones = np.empty(rig.count)
    for j,ids,w,coords in rig.weighted:
        assert (w == 1).all()
        points[ids] = coords/10
        bones[ids] = names.index(rig.names[j])
    return surface(points,rig.normals,rig.uv,rig.tris,bones)


def transforms(rig, names, count):
    indices = [rig.names.index(name) for name in names]
    inverse = np.array(rig.rig.bind_inv).reshape(-1,4,4).transpose(0,2,1)[indices]
    matrices = []
    for frame in range(count):
        world = np.array(rig.rig.globals(frame)).reshape(-1,4,4).transpose(0,2,1)[indices]
        skin = (world @ inverse)[:,:3].copy()
        skin[:,:,3] /= 10
        matrices.append(skin)
    return np.array(matrices)


def client_pairs(here, shots, caption):
    pairs = []
    for shot in shots:
        path = here/"look2-client"/(shot["name"]+".webp")
        if path.is_file():
            pairs.append({"label":shot["label"], "caption":caption, "src":"data:image/webp;base64,"+encoded(path.read_bytes())})
    return pairs


def report(here, size):
    shots = shot_list(YOKEHORN, colour_study=True)
    imported = sum((here/"look2-client"/(shot["name"]+".webp")).is_file() for shot in shots)
    receipt = (f"**Offline comparison.** The [paired study](look2.html) is {size:,} bytes. "
               f"It includes the completed step 4 shoot (101 pairs) and {imported} of "
               f"{len(shots)} step 5 client pairs.")
    lines = (here/"REPORT-look2.md").read_text().splitlines()
    index = next(i for i,line in enumerate(lines) if line.startswith("**Offline comparison.**"))
    lines[index] = receipt
    return "\n".join(lines)+"\n"


def import_shots(here, directory, mod):
    # Keep one compact side-by-side plate per receipt so --check works offline.
    dest = here/"look2-client"
    plates = {}
    shots = shot_list(YOKEHORN, colour_study=True)
    remaining = 8_000_000 - len(page(here, mod, include_current=False))
    # Each pair also needs a JSON label and a base64 data URI.
    byte_limit = min(27_000, (remaining // len(shots) - 350) * 3 // 4)
    if byte_limit < 1000:
        raise ValueError("Insufficient space for client photographs")
    for shot in shots:
        name = shot["name"]
        images = []
        for side in ("before","after"):
            with Image.open(directory/(name+"_"+side+".png")) as src:
                im = src.convert("RGB")
            im.thumbnail((640,400),Image.Resampling.LANCZOS)
            images.append(im)
        a,b = images
        if a.size != b.size:
            raise ValueError(f"{name}: client viewport sizes differ")
        pair = Image.new("RGB",(2*a.width,a.height))
        pair.paste(a)
        pair.paste(b,(a.width,0))
        # Leave room under 8 MB even with a detailed HUD and cavern backdrop.
        while True:
            out = BytesIO()
            pair.save(out,"WEBP",quality=80,method=6)
            if out.tell() <= byte_limit:
                break
            pair.thumbnail((pair.width*4//5,pair.height*4//5),Image.Resampling.LANCZOS)
        plates[name] = out.getvalue()
    dest.mkdir(exist_ok=True)
    for name,data in plates.items():
        (dest/(name+".webp")).write_bytes(data)


def page(here, mod, include_current=True):
    rows = []
    for m in ENTRIES:
        clips = clips_for(m)
        boss = m.suffix == "boss"
        first = Readback(reference_mesh(m, 1), m.stem, m.motion())
        before = Readback(reference_mesh(m, 5 if boss else 2), m.stem, m.motion())
        rig = Readback((mod/"models"/(m.stem+".b3d")).read_bytes(),m.stem,m.motion())
        old_names = [first.names[i] for i,*_ in first.weighted]
        names = old_names+[rig.names[i] for i,*_ in rig.weighted if rig.names[i] not in old_names]
        count = max(c["end"] for c in clips.values())+1
        # This page records steps 1–5 and plays their original death animation.
        matrices = transforms(before,names,count)
        current = transforms(rig,names,count)
        shared = np.ones(count, dtype=bool)
        if not boss:
            death = clips["die"]
            shared[death["start"]+1:death["end"]+1] = False
        assert np.array_equal(current[shared],matrices[shared]), m.name
        assert np.array_equal(transforms(first,old_names,count),matrices[:,:len(old_names)]), m.name

        archive = shot_list(m, archive=True)
        picks = (0,2,3,17) if boss else (0,2,3,12)
        earlier = client_pairs(here, [archive[i] for i in picks], "First cast (left) and LOOK step 1 (right).")
        shots = shot_list(m)
        skin = mod/"textures"/(m.stem+".png")
        brand = {}
        if boss:
            panels = (before, rig)
            # Step 5 moves only wing UVs. Compare the entire exported surface
            # and the original body's UV prefix with the photographed mesh.
            surfaces = [geometry(cast,names) for cast in panels]
            assert all(surfaces[0][key] == surfaces[1][key] for key in surfaces[0] if key != "uv")
            assert np.array_equal(before.uv[:first.count], rig.uv[:first.count])
            assert np.array_equal(first.uv, rig.uv[:first.count])
            lit = Image.open(skin.with_name(m.stem+"_lit.png"))
            old_lit = Image.open(BytesIO(reference_skin(m, lit=True)))
            old_skin = Image.open(BytesIO(reference_skin(m)))
            assert np.array_equal(np.asarray(lit).astype(int) - np.asarray(Image.open(skin)),
                                  np.asarray(old_lit).astype(int) - np.asarray(old_skin))
            brand = dict(lit=texture(lit), oldLit=texture(old_lit))
            last_shoot = shot_list(m, step3=True)
            earlier = client_pairs(here, shots, "LOOK step 1 (left) and step 4 (right).") + client_pairs(
                here, [last_shoot[i] for i in (3,28,2)], "LOOK step 1 (left) and step 3 (right).") + earlier
            shots = shot_list(m, colour_study=True)
            caption = "LOOK step 4 (left) and step 5 (right)."
        else:
            panels = (first, before, rig)
            surfaces = [geometry(cast,names) for cast in panels]
            old_skin = Image.open(BytesIO(reference_skin(m)))
            caption = "LOOK step 1 (left) and step 2 (right)."
        rows.append(dict(name=m.name, clips=clips, surfaces=surfaces, bones=len(names),
                         poses=packed(matrices,"<f4"), skin=texture(Image.open(skin)), oldSkin=texture(old_skin),
                         counts=[[r.count,len(r.tris),len(r.weighted)] for r in panels],
                         notes=NOTES[m.suffix], camera=camera_for(m),
                         shots=client_pairs(here,shots,caption) if include_current or not boss else [],
                         archive=earlier, **brand))
    figure = player()
    human = surface(figure.points*TO_ENGINE,np.asarray(figure.normals)*TO_ENGINE,figure.uv,np.asarray(figure.tris)[:,[0,2,1]],
                    np.zeros(len(figure.points)))
    data = dict(cast=rows,figure=human,figureSkin=texture(paint()),angles=ANGLES)
    html = (here/"look2-template.html").read_text().replace("__VIEWER__", (here/"look2-viewer.js").read_text())
    html = html.replace("__DATA__",json.dumps(data,ensure_ascii=False,separators=(",",":"))).encode()
    if len(html) >= 8_000_000:
        raise ValueError(f"Three-cast gallery is {len(html):,} bytes")
    return html
