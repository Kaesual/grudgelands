"""Generate the skin comparison from the exported surfaces and candidate atlases."""
import base64
from functools import partial
from io import BytesIO
import json
from pathlib import Path
from types import SimpleNamespace

import numpy as np
from PIL import Image

from exposures import LIGHTS, camera, render
from ground import studio
from mesh import TO_ENGINE
from pigments import DRAFTS
from sculpt import specimen

HERE = Path(__file__).resolve().parent


def uri(image):
    buf = BytesIO()
    image.convert("RGB").save(buf,"WEBP",lossless=True,method=4)
    return "data:image/webp;base64,"+base64.b64encode(buf.getvalue()).decode()


def profile(key):
    # The previous B3D at frame zero was vertex-identical to this picked sculpture.
    mesh,_ = specimen(key)
    return (SimpleNamespace(uv=np.asarray(mesh.uv),tris=np.asarray(mesh.tris)[:,[0,2,1]]),
            mesh.points*TO_ENGINE)


def plates(mesh, pts, texture, angle, scale, origin, step=False, canvas=(400,302)):
    fr = scale, np.asarray(origin)
    return render(mesh,pts,angle,fr,np.asarray(texture),partial(studio,step=step),canvas=canvas)


def family(models, skin, original):
    # Put all three creatures in the same camera at their actual node scale.
    canvas = (890,234)
    angle, scale = 38, 78
    right = camera(angle)[:,0]
    points, uvs, triangles = [], [], []
    sheet = Image.new("RGB",(512,256))
    sheet.paste(skin.resize((256,256),Image.Resampling.NEAREST))
    sheet.paste(original.resize((256,256),Image.Resampling.NEAREST),(256,0))
    count = 0
    for key,along in [("worm",-2.85),("imp",-.93),("brood",2.1)]:
        rig = models[key]
        pts = rig.pose(0)+along*right
        points.append(pts)
        uvs.append((rig.uv+[int(key=="imp"),0])/[2,1])
        triangles.append(rig.tris+count)
        count += len(pts)
    rig = SimpleNamespace(uv=np.vstack(uvs),tris=np.vstack(triangles))
    return uri(plates(rig,np.vstack(points),sheet,angle,scale,(445,196),canvas=canvas)[0])


def gallery(models,textures):
    data = dict(notes=DRAFTS, family={}, plates={}, profile={})
    current = textures["current"]
    for name, texture in textures.items():
        if name != "current":
            data["family"][name] = family(models,texture,current)
        for key in ("worm","brood"):
            rig = models[key]
            scale = 171 if key == "worm" else 94
            for pose,frame in [("stand",0),("attack",132)]:
                ims = plates(rig,rig.pose(frame),texture,40,scale,(211,246))
                for light,im in zip(LIGHTS,ims):
                    data["plates"]["/".join([name,key,pose,light])] = uri(im)
    for key in ("worm","brood"):
        rig = models[key]
        old,pts = profile(key)
        scale = 122 if key == "worm" else 80
        for label,model,points in [("before",old,pts),("rooted",rig,rig.pose(0))]:
            for surface in ("flat","step"):
                im = plates(model,points,current,84,scale,(196,242),step=surface=="step")[0]
                data["profile"]["/".join([key,surface,label])] = uri(im)
    assert len(data["plates"]) == len(textures)*2*2*len(LIGHTS) and len(data["profile"]) == 8
    page = (HERE/"page.html").read_text()
    for token,path in [("__CSS__","page.css"),("__JS__","page.js")]:
        page = page.replace(token,(HERE/path).read_text())
    return page.replace("__DATA__",json.dumps(data,separators=(",",":"),allow_nan=False))
