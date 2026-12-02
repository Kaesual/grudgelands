"""Portable plates drawn from the delivered meshes. Compare the three bodies at one scale."""
import base64
from io import BytesIO
import json
from types import SimpleNamespace
import numpy as np
from PIL import Image
from exposures import ANGLES, LIGHTS, camera, framing, render
from mesh import Readback
from choreography import imp_clips, worm_clips


def uri(data, kind="png"):
    return "data:image/"+kind+";base64,"+base64.b64encode(data).decode()


def plate(im):
    stream = BytesIO()
    im.save(stream,"WEBP",quality=86,method=4)
    return uri(stream.getvalue(),"webp")


def views(model,points,fr,tex,clip_floor=False):
    return {view:{light:plate(im) for light,im in zip(LIGHTS,render(model,points,a,fr,np.asarray(tex),clip_floor=clip_floor))}
            for view,a in ANGLES.items()}


def companions(mod,tools):
    result = []
    for suffix, clips, skin in [
        ("worm",worm_clips(False),tools/"r90_skin/skins/lacquer.png"),
        ("imp",imp_clips(),mod/"textures/grug_mobs_nether_imp.png")]:
        stem = "grug_mobs_nether_"+suffix
        rig = Readback((mod/"models"/(stem+".b3d")).read_bytes(),stem,clips)
        result.append((rig,rig.pose(0),Image.open(skin).convert("RGB")))
    return result


def lineup(bodies):
    angle = 23
    right = camera(angle)[:,0]
    points, uv, tris = [], [], []
    atlas = Image.new("RGB",(256*len(bodies),256))
    edge,offset = 0,0
    for i,(rig,pts,tex) in enumerate(bodies):
        screen = pts @ right
        points.append(pts+right*(edge-screen.min()))
        edge += np.ptp(screen)+.48
        tris.append(rig.tris+offset)
        offset += len(pts)
        uv.append((rig.uv+[i,0])/[len(bodies),1])
        atlas.paste(tex.resize((256,256),Image.Resampling.NEAREST),(256*i,0))
    model = SimpleNamespace(uv=np.vstack(uv),tris=np.vstack(tris))
    pts = np.vstack(points)
    projected = pts @ camera(angle)
    low,high = projected.min(axis=0),projected.max(axis=0)
    scale = min(730/(high[0]-low[0]),220/(high[1]-low[1]))
    origin = np.array([384,124])-(low[:2]+high[:2])*scale/2
    ims = render(model,pts,angle,(scale,origin),np.asarray(atlas),canvas=(768,248))
    return dict(zip(LIGHTS,map(plate,ims)))


def page(here,base,rows):
    html = (here/"page.html").read_text()
    css = (base/"page.css").read_text() + (here/"page.css").read_text()
    js = (here/"page.js").read_text()
    return html.replace("__CSS__",css).replace("__JS__",js).replace(
        "__CAST__", json.dumps(rows,ensure_ascii=False,separators=(",",":"),allow_nan=False))


def plateau(rig,frame,skin):
    """Elevation of the three terraces with two silhouettes at the same node scale."""
    from PIL import ImageDraw
    from sculpt import player
    from mesh import TO_ENGINE
    width,height,scale = 832,310,27
    sheet = Image.new("RGB",(width,height),"#30252c")
    d = ImageDraw.Draw(sheet)
    water,origin = 280,width//2
    floor = water-2*scale
    d.rectangle((0,water,width,height), fill="#a14c35")
    d.line((0,water,width,water),fill="#ed9762",width=2)
    section = [(-13,0),(-9.5,0),(-9.5,1),(-5.5,1),(-5.5,2),
               (5.5,2),(5.5,1),(9.5,1),(9.5,0),(13,0)]
    profile = [(origin+x*scale,floor-y*scale) for x,y in section]
    d.polygon([*profile,(profile[-1][0],height),(profile[0][0],height)],fill="#51434b")
    d.line(profile,fill="#978078",width=2)
    for x in range(-13,14):
        h = 2 if abs(x)<=5 else (1 if abs(x)<=9 else 0)
        px,py = origin+x*scale,floor-h*scale
        d.line((px,py+3,px,py+7),fill="#89757a")
    figure = player()
    human = SimpleNamespace(uv=np.array(figure.uv),tris=np.array(figure.tris)[:,[0,2,1]])
    from sculpt import paint
    for model,pts,tex,x,h in [(rig,rig.pose(frame),skin,0,2),
                             (human,figure.points*TO_ENGINE,paint(),8,1)]:
        proj = pts @ camera(15)
        foot = proj[pts[:,1].argmin(),1]
        fr = (scale,np.array([origin+x*scale, floor-h*scale-foot*scale]))
        im = render(model,pts,15,fr,np.asarray(tex),canvas=(width,height))[0]
        sheet.paste(im,(0,0),im)
    return plate(sheet)
