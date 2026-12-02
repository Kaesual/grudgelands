#!/usr/bin/env python3
"""Build the standalone pick page, PNG plates and one reusable animated B3D."""
import argparse
import base64
from html import escape
from html.parser import HTMLParser
from io import BytesIO
import json
from pathlib import Path
import sys
from time import monotonic

# The reused writer lives in another tools lane. Keep imports read-only there.
sys.dont_write_bytecode=True

from fieldnotes import BOSSES, CAST, FAMILIES, MINIS, PHASES
from plates import VIEWS, arena_plan, cue_plate, distance_plate, hero, overview, plate
from rig import CLIPS, FPS, export, readback
from sculpt import HEIGHTS, paint

HERE=Path(__file__).resolve().parent


def png(image):
    buf=BytesIO()
    image.save(buf,"PNG",compress_level=6)
    return buf.getvalue()


def b64(data):
    return base64.b64encode(data).decode("ascii")


def image_uri(data):
    return "data:image/png;base64,"+b64(data)


def controls(scope):
    segments=[]
    for field,items in [
            ("view",[("quarter","¾ view"),("front","Front"),("side","Side")]),
            ("light",[("neutral","Neutral"),("lava","Lava")])]:
        label="Viewing angle" if field=="view" else "Lighting"
        options="".join(f'<button data-field="{field}" value="{value}">{caption}</button>'
                        for value,caption in items)
        segments.append(f'<div class="seg" role="group" aria-label="{label}">{options}</div>')
    return f'<div class="adjust" data-controls="{scope}">{"".join(segments)}</div>'


def entry(key,boss=False):
    item=CAST[key]
    measure=(f'<dl class="measure"><div><dt>Visual height</dt><dd>{HEIGHTS[key]:g} nodes</dd></div>'
             f'<div><dt>Hit box · nodes</dt><dd>{escape(item.box)}</dd></div></dl>')
    portrait=(f'<div class="portrait-copy"><div class="eyebrow role">{escape(item.role)}</div>'
              f'<h3>{escape(item.name)}</h3><p>{escape(item.portrait)}</p>{measure}</div>')
    art='<img class="portrait" width="624" height="398" alt="">'
    fight=(f'<h4>At the first encounter</h4><p>{escape(item.tell)}</p><dl>'
           f'<dt>Alone</dt><dd>{escape(item.solo)}</dd><dt>With four</dt><dd>{escape(item.four)}</dd></dl>')
    production=(f'<h4>Model route</h4><p>{escape(item.route)}</p>'
                f'<span class="cost">Unmeasured · {escape(item.cost)}</span>'
                f'<div class="need"><b>Today</b> {escape(item.today)}</div>'
                f'<div class="need new"><b>New</b> {escape(item.new)}</div>')
    if boss:
        return (f'<article class="boss" data-entry="{key}"><div class="stage">{art}</div>{portrait}'
                f'<details class="boss-notes"><summary>Fight cues &amp; model route</summary>{fight}'
                f'<div class="under">{production}</div></details></article>')
    return (f'<article class="study" data-entry="{key}" hidden><div class="stage">{art}</div>{portrait}'
            f'<div class="sheet"><div>{fight}</div><div>{production}</div></div></article>')


class OfflinePage(HTMLParser):
    def handle_starttag(self,tag,attrs):
        for name,value in attrs:
            if name in ("src","href") and not value.startswith(("data:image/png;base64,","#")):
                raise ValueError(f"External {tag} {name} in page")


def build(check):
    start=monotonic()
    def write(rel,data):
        path=HERE/rel
        if check:
            if not path.is_file() or path.read_bytes()!=data:
                raise SystemExit(f"Stale or missing: {rel}")
        else:
            path.parent.mkdir(exist_ok=True,parents=True)
            path.write_bytes(data)
        return path

    model=write("proof/suturemaw.b3d",export()).read_bytes()
    counts=readback(model)
    texture=write("proof/suturemaw.png",png(paint())).read_bytes()
    motion={"fps":FPS,"engine_frames":CLIPS,"model_units_per_node":10}
    write("proof/clips.json",(json.dumps(motion,indent=2)+"\n").encode())
    names={k:e.name for k,e in CAST.items()}
    plates={}
    render_files=set()
    for key in CAST:
        plates[key]={}
        for view in VIEWS:
            plates[key][view]={}
            for light,img in zip(("neutral","lava"),plate(key,view)):
                data=png(img)
                write(f"renders/{key}_{view}_{light}.png",data)
                render_files.add(f"{key}_{view}_{light}.png")
                plates[key][view][light]=image_uri(data)
    images={}
    for key,img in [("hero",hero()),("overview",overview(names)),("distance",distance_plate(names)),
                    ("arena",arena_plan()),("cues",cue_plate(names))]:
        data=png(img)
        write(f"renders/{key}.png",data)
        render_files.add(f"{key}.png")
        images[key.upper()]=image_uri(data)
    if check:
        extra = sorted(p.name for p in (HERE/"renders").glob("*.png") if p.name not in render_files)
        if extra:
            raise SystemExit(f"Obsolete renders: {', '.join(extra)}")
    options=[]
    for label,keys in [("Families",FAMILIES),("Mini-bosses",MINIS)]:
        rows="".join(f'<option value="{key}">{escape(CAST[key].name)}</option>' for key in keys)
        options.append(f'<optgroup label="{label}">{rows}</optgroup>')
    phases="".join(f'<li><span class="label">{escape(phase)}</span><h3>{escape(title)}</h3>'
                   f'<p>{escape(body)}</p></li>' for phase,title,body in PHASES)
    assets={"plates":plates,"texture":image_uri(texture),"b3d":b64(model),"clips":CLIPS}
    values={**images,"CSS":(HERE/"page.css").read_text(),"TRIANGLES":str(counts[1]),"BLENDED":str(counts[2]),"GUIDE_CONTROLS":controls("guide"),"BOSS_CONTROLS":controls("boss"),
            "OPTIONS":"".join(options),"CREATURES":"".join(entry(k) for k in FAMILIES+MINIS),
            "BOSSES":"".join(entry(k,True) for k in BOSSES),"PHASES":phases,
            "DATA":json.dumps(assets,separators=(",",":")),"PLAYBACK":(HERE/"playback.js").read_text()}
    html=(HERE/"page.html").read_text()
    for key,value in values.items():
        marker=f"__{key}__"
        if html.count(marker)!=1:
            raise ValueError(f"Invalid template marker {key}")
        html=html.replace(marker,value)
    parser=OfflinePage()
    parser.feed(html)
    parser.close()
    write("index.html",html.encode())
    verb="verified" if check else "built"
    print(f"Nether draft {verb}: {len(render_files)-len(images)} comparison stills, {len(images)} presentation plates, offline HTML.")
    print(f"B3D readback: {counts[0]} vertices, {counts[1]} triangles, {counts[2]} blended vertices;"
          f" 5 bones, 3 moving closed clips, {FPS} fps. {monotonic()-start:.1f} s.")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check",action="store_true",help="rebuild in memory and compare every generated file")
    build(parser.parse_args().check)
