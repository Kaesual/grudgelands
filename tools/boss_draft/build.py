#!/usr/bin/env python3
"""Build (or byte-check) the six models, native textures, PNG plates and offline page."""
import argparse
import base64
from html import escape
from html.parser import HTMLParser
from io import BytesIO
import json
from pathlib import Path
import sys
from time import monotonic

sys.dont_write_bytecode = True
import numpy as np

from materials import TILES, paint
from motion import FLINT, FPS, SKILLS, ranges
from notes import LINES, ROOMS, STUDIES
from plates import NAMES, ROOM, VIEWS, Plates
from rig import ReadModel, export
from rooms import measure

HERE = Path(__file__).resolve().parent


def encode(data):
    return base64.b64encode(data).decode("ascii")


def uri(data):
    return "data:image/png;base64,"+encode(data)


def png(image):
    buffer = BytesIO()
    image.save(buffer,"PNG",compress_level=7)
    return buffer.getvalue()


def serial(data):
    return json.dumps(data,indent=2,ensure_ascii=False)+"\n"


def dims(values):
    return " × ".join(f"{v:.2f}" for v in values)


def ledger_pages(model):
    # Only the written faces of the book use linen on the carrying wrist.
    wrist = model.tris[np.isin(model.tris[:,0],model.groups["WristL"])]
    tiles = (model.uv[wrist[:,0]]*4).astype(int)
    pages = wrist[tiles[:,0]+4*tiles[:,1]==TILES.index("linen")]
    assert len(pages)>0, "missing written ledger pages"
    return pages


def check_book_pose(points,model,pages,clip,frame,last):
    leaves = points[pages]
    normals = np.cross(leaves[:,1]-leaves[:,0],leaves[:,2]-leaves[:,0])
    normals /= np.linalg.norm(normals,axis=1)[:,None]
    skull = points[model.groups["Head"]].mean(axis=0)
    if clip=="Shift change":
        if frame==last:
            assert leaves[:,:,1].mean()>skull[1] and normals[:,2].min()>.5, "shift bell lift"
        return
    sight = skull-leaves.mean(axis=1)
    sight /= np.linalg.norm(sight,axis=1)[:,None]
    assert (normals*sight).sum(axis=1).min()>.5, (clip,frame,"ledger faces away from reader")


def geometry(key,model,overhead):
    bounds = ranges(key)
    stand = model.points(0)
    pages = ledger_pages(model) if key=="ledger" else None
    height = 0
    for clip,(first,last) in bounds.items():
        home = model.points(first)
        travel = 0
        for frame in range(first,last+1):
            pts = model.points(frame)
            if pages is not None:
                check_book_pose(pts,model,pages,clip,frame,last)
            assert abs(pts[:,1].min()) < 1e-5, (key,clip,frame,"foot support")
            height = max(height,pts[:,1].max())
            travel = max(travel,np.linalg.norm(pts-home,axis=1).max())
        assert travel>.015, (key,clip,"static")
    assert height<overhead, (key,height,overhead)
    assert all(v<=2 for v in map(float,STUDIES[key].footprint.split(" × ")))
    size = np.ptp(stand,axis=0)
    result = {"height":f"{size[1]:.2f}","box":dims(size),"reach":f"{height:.2f}",
              "joints":len(model.groups),"tris":len(model.tris)}
    if key in FLINT:
        curl = model.points(bounds["Curl"][1])
        roll = bounds["Roll"]
        assert np.allclose(curl,model.points(roll[0]),atol=1e-5)
        assert np.allclose(curl,model.points(roll[1]),atol=1e-5)
        assert np.allclose(curl,model.points(bounds["Dazed"][0]),atol=1e-5)
        assert np.ptp(curl,axis=0)[2]<size[2]-.20
        assert all(abs(np.ptp(model.points(i)[:,0])-np.ptp(curl[:,0]))<1e-5
                   for i in range(roll[0],roll[1]+1))
        result.update(rolled=dims(np.ptp(curl,axis=0)),line=f"{np.ptp(curl[:,0]):.2f}")
    return result


def picture(url,alt,cls=""):
    return (f'<button type="button" class="expand" aria-label="Enlarge {escape(alt,quote=True)}">'
            f'<img src="{url}" alt="{escape(alt,quote=True)}" class="{cls}"></button>')


def buttons(field,items,label):
    choices = "".join(f'<button type="button" class="choice" data-field="{field}" '
                      f'value="{escape(value)}">{escape(name)}</button>' for value,name in items)
    return f'<fieldset><legend>{label}</legend>{choices}</fieldset>'


def study(key,stats,images,chosen):
    data = STUDIES[key]
    m = stats[key]
    name = NAMES[key]
    pic = picture(images[key]["quarter"]["room"],name+" beside a level 60 Human","portrait")
    facts = [
        ("Standing hit box",m["box"]+" nodes, width × height × depth. The proposed selection follows the visible standing body."),
        ("Walking footprint",data.footprint+" nodes, width × depth, centred under the trunk."),
        ("Highest pose",m["reach"]+" nodes above the floor across all keyed frames."),
    ]
    if key in FLINT:
        facts.append(("Folded body",m["rolled"]+" nodes, width × height × depth at the end of the curl."))
        facts.append(("Roll line",m["line"]+" nodes wide throughout the turn."))
    facts += [
        ("New model",data.route),
        ("Study mesh",f'{m["joints"]} rigid joints · {m["tris"]:,} triangles · one native 64 × 64 atlas.'),
        ("Clips"," · ".join(ranges(key))),
        ("Finish estimate",data.cost+" for production art and animation, unmeasured. Encounter code and client checks are separate."),
        ("Art trade-off",data.trade),
    ]
    rows = "".join(f"<dt>{a}</dt><dd>{b}</dd>" for a,b in facts)
    tag = "Chosen" if chosen else "Not chosen"
    return (f'<article class="study" data-key="{key}" data-name="{name}">{pic}'
            f'<div class="study-header"><h3>{name}</h3><span class="type">{tag}</span></div>'
            f'<p>{data.idea}</p><div class="measure"><span><b>{m["height"]}</b> nodes tall</span>'
            f'<span><b>{m["box"]}</b> hit box</span></div>'
            f'<details class="tech"><summary>Model, clips &amp; measurements</summary><dl>{rows}</dl></details></article>')


def motion_panel(stand):
    opts = "".join(f"<option>{name}</option>" for name in ["Sequence",*ranges("mantle")])
    return (f'<section class="motion" id="motion-study"><div><p class="field">Seam Mantle · keyed motion</p>'
            f'<h3>The fold and the roll</h3><p>Follow the gold vein through one turn. The wall ends the charge. '
            f'The muzzle drops and the forefeet open during the daze.</p><p class="motion-note">Playback reads the '
            f'exported model at {FPS} fps. The preview supplies the travel across level ground.</p></div>'
            f'<div class="player"><canvas id="motion" width="760" height="252" role="img" '
            f'aria-label="Seam Mantle folding, rolling to a wall and standing dazed">'
            f'<img src="{stand}" alt="Seam Mantle with its shell closed"></canvas>'
            f'<div class="transport"><button type="button" id="play">Play</button><select id="clip" aria-label="Animation clip">{opts}</select>'
            f'<input id="scrub" type="range" aria-label="Animation frame" min="0" max="1" value="0">'
            f'<span id="frame"></span></div></div></section>')


def section(room,measurements,stats,images,sheets):
    boss,place,levels,keys,intro,reason,ground,today,new,budget = ROOMS[room]
    view = buttons("view",[(i,n) for i,n in (("quarter","Three-quarter"),("front","Front"),("side","Side"))],"Viewing angle")
    light = buttons("light",[("room","Room light"),("neutral","Neutral")],"Lighting")
    names = SKILLS[keys[0]]
    pose_buttons = buttons("pose",[(s,s) for s in names],"Wind-up or recovery pose")
    studies = "".join(study(k,stats,images,chosen=k==keys[0]) for k in keys)
    panels = []
    for i,name in enumerate(names):
        line_index = min(i,1) if room=="seam" else i
        _,line,response = LINES[room][line_index]
        timing = (f'<div class="signal"><b>“{escape(line)}”</b><span>{response}</span></div>'
                  if room!="seam" or i<2 else
                  '<div class="signal"><b>Against the wall</b><span>The roll ends on contact. The open, dazed body gives the party one to two seconds without an attack.</span></div>'
                  if i==3 else
                  '<div class="signal"><b>In the roll</b><span>The bearing is fixed. Step across it while there is still room.</span></div>')
        views = []
        for k in keys:
            pic = picture(sheets[(k,name)],f"{NAMES[k]} · {name}")
            views.append(f'<figure class="pose">{pic}<figcaption><strong>{NAMES[k]}</strong>{STUDIES[k].poses[i]}</figcaption></figure>')
        panels.append(f'<div class="pose-panel" data-pose="{name}">{timing}<div class="pair">{"".join(views)}</div></div>')
    def paired_sheet(tag,caption):
        return "".join(f'<figure><figcaption><strong>{NAMES[k]}</strong></figcaption>'
                       +picture(sheets[(k,tag)],f"{NAMES[k]} {caption}")+'</figure>' for k in keys)
    distance = (f'<details class="dist"><summary>Read the poses at 20 nodes</summary>'
                f'<p class="caption">Room-light samples at 720 px viewport height and 72° vertical field of view. Enlarge for native pixels.</p>'
                f'<div class="far">{paired_sheet("distance","at twenty nodes")}</div></details>')
    if room=="seam":
        extra = motion_panel(sheets[("mantle","Curl")])
    elif room=="mint":
        extra = (f'<div class="heat"><h4>Reading the furnace</h4><p class="caption">One slit burns at rest. Each living add lights one more. '
                 f'This study assumes at most two living adds, giving the healer three countable states from any side.</p>'
                 f'<div class="far">{paired_sheet("heat","at rest, with one add and with two")}</div></div>')
    else:
        extra = ""
    x,y,z = measurements["marker"]
    fit = (f'At the marker ({x}, {y}, {z}), the solid roof is {measurements["roof"]} nodes above the feet. '
           f'The first overhead surface or dressing within its 3 × 3 neighbourhood is {measurements["overhead"]} nodes up.')
    return (f'<section class="room" id="{room}"><div class="wrap"><div class="roomhead"><div>'
            f'<p class="kicker">{place} · Levels {levels}</p><h2>{boss}</h2></div><p>{intro}</p></div>'
            f'<div class="viewbar">{view}{light}</div><div class="studies">{studies}</div>'
            f'<div class="combat"><div class="combat-head"><h4>Fight poses</h4>{pose_buttons}</div>{"".join(panels)}{distance}</div>'
            f'{extra}<div class="production"><div><h4>Fit in the room</h4><p>{ground} {fit}</p></div>'
            f'<div><h4>What both bodies need</h4><dl class="needs"><div><dt>Today</dt><dd>{today}</dd></div>'
            f'<div><dt>New</dt><dd>{new}</dd></div><div><dt>Effects</dt><dd>{budget}</dd></div></dl></div></div></div></section>')


class Offline(HTMLParser):
    def handle_starttag(self,tag,attrs):
        for attr,value in attrs:
            if attr in ("src","href") and not value.startswith(("#","data:image/png;base64,")):
                raise ValueError(f"Non-embedded {tag} {attr}")


def build(check):
    start = monotonic()
    files = set()
    def emit(rel,data):
        files.add(rel)
        path = HERE/rel
        if isinstance(data,str):
            data = data.encode()
        if check:
            if not path.is_file() or path.read_bytes()!=data:
                raise SystemExit(f"Stale or missing {rel}")
        else:
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(data)
        return data

    rooms = measure()
    models = {}
    stats = {}
    binary = {}
    for key in STUDIES:
        binary[key] = emit(f"models/{key}.b3d",export(key))
        models[key] = ReadModel(key,binary[key])
        stats[key] = geometry(key,models[key],rooms[ROOM[key]]["overhead"])
    atlas = emit("models/materials.png",png(paint()))
    for heat in (1,2):
        emit(f"models/materials_heat{heat}.png",png(paint(heat)))
    manifest = {"fps":FPS,"units_per_node":10,"engine_frames":{k:ranges(k) for k in STUDIES},
                "room_measurements":rooms,"dimensions_in_nodes":stats}
    emit("models/clips.json",serial(manifest))
    plates = Plates(models)
    def render(name,image):
        return uri(emit("renders/"+name+".png",png(image)))
    images,sheets = {},{}
    for key in STUDIES:
        images[key] = {}
        for view,angle in VIEWS.items():
            images[key][view] = {exposure:render(f"{key}_{view}_{exposure}",plates.plate(key,angle,light))
                                 for exposure,light in (("room",ROOM[key]),("neutral","neutral"))}
        for clip in SKILLS[key]:
            sheets[(key,clip)] = render(key+"_"+clip.lower().replace(" ","_"),plates.pose_plate(key,clip))
        sheets[(key,"distance")] = render(key+"_distance",plates.distance(key))
        if ROOM[key]=="mint":
            sheets[(key,"heat")] = render(key+"_heat",plates.heat(key))
    overview = picture(render("overview",plates.overview()),"All six proposals, aligned at a common scale")
    triptych = plates.hero()
    picks = []
    for i,(room,(boss,place,levels,keys,intro,reason,*_)) in enumerate(ROOMS.items()):
        k = keys[0]
        thumb = render(k+"_pick",triptych.crop((440*i,0,440*(i+1),438)))
        picks.append(f'<a class="pick" href="#{room}"><img src="{thumb}" alt="{NAMES[k]} in {place}" width="440" height="438">'
                     f'<div class="pick-copy"><small>{boss} · Chosen</small><h2>{NAMES[k]}</h2><p>{reason}</p></div></a>')
    assets = {"views":images,"texture":uri(atlas),"model":encode(binary["mantle"]),"clips":ranges("mantle")}
    contents = {"CSS":(HERE/"page.css").read_text(),"UI":(HERE/"page.js").read_text(),
                "PLAYBACK":(HERE/"playback.js").read_text(),"ASSETS":json.dumps(assets,separators=(",",":")),
                "PICKS":"".join(picks),"OVERVIEW":overview,
                "SECTIONS":"".join(section(r,rooms[r],stats,images,sheets) for r in ROOMS)}
    html = (HERE/"page.html").read_text()
    for key,value in contents.items():
        token = "__"+key+"__"
        assert html.count(token)==1
        html = html.replace(token,value)
    Offline().feed(html)
    emit("index.html",html)
    actual = {str(p.relative_to(HERE)) for folder in ("renders","models") for p in (HERE/folder).iterdir()}
    assert actual==files-{"index.html"}, actual.symmetric_difference(files-{"index.html"})
    count = sum(f.startswith("renders/") for f in files)
    print(f'{"Verified" if check else "Built"} 6 B3Ds, 3 textures, {count} PNG plates and the standalone page in {monotonic()-start:.1f} s.')


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check",action="store_true")
    build(parser.parse_args().check)
