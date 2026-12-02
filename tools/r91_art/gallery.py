"""Orthographic material plates from the delivered surfaces and their actual UVs."""
import base64
from io import BytesIO
from html import escape
from math import sin, cos, radians

import numpy as np
from PIL import Image
from surface import unit


def encoded(im, **options):
    buf = BytesIO()
    im.save(buf,format="WEBP",quality=88,method=4,**options)
    return "data:image/webp;base64,"+base64.b64encode(buf.getvalue()).decode()


def plate(parts, angle=-30, elevation=21, extent=None, size=(500,326)):
    """Each part supplies triangles, posed points, atlas. All share one depth buffer."""
    a,e = radians(angle),radians(elevation)
    eye = np.array([sin(a)*cos(e),sin(e),-cos(a)*cos(e)])
    right = np.array([cos(a),0,sin(a)])
    basis = np.stack([right,-unit(np.cross(right,eye)),eye],axis=1)
    bounds = np.vstack([p @ basis for _,p,_ in parts])[:,:2]
    center = (bounds.max(axis=0)+bounds.min(axis=0))*.5
    scale = min((np.array(size)*[.85,.78]) / np.maximum(.001,bounds.max(axis=0)-bounds.min(axis=0)))
    if extent:
        scale = min(size[0]/extent[0],size[1]/extent[1])
        center = np.array([0,-extent[2]*cos(e)])
    w,h = size
    y,x = np.mgrid[:h,:w]
    ground = np.exp(-2*((x/w-.50)**2+1.6*(y/h-.46)**2))
    sky = (np.array([18,16,22])+ground[:,:,None]*[36,28,26])
    depth = np.full((h,w),-np.inf)
    light = unit(eye*.45-right*.6+[0,1.1,0])
    for model,points,tex in parts:
        atlas = np.asarray(tex)
        pos = points @ basis
        pos[:,:2] = (pos[:,:2]-center)*scale+[w/2,h/2]
        for ids in model.tris:
            world = points[ids]
            n = np.cross(world[1]-world[0],world[2]-world[0])
            if n @ eye <= 1e-10:
                continue
            n = unit(n)
            shade = .59 + .47*max(0,n @ light) + .11*max(0,n @ -right)
            q = pos[ids]
            l,t = np.maximum(0,np.floor(q[:,:2].min(axis=0)).astype(int))
            r,b = np.minimum(size,np.ceil(q[:,:2].max(axis=0)).astype(int)+1)
            if r<=l or b<=t:
                continue
            dx,dy = np.arange(l,r)[None,:]+.5-q[0,0],np.arange(t,b)[:,None]+.5-q[0,1]
            u,v = q[1]-q[0],q[2]-q[0]
            det = u[0]*v[1]-u[1]*v[0]
            s,f = (dx*v[1]-dy*v[0])/det,(dy*u[0]-dx*u[1])/det
            z = q[0,2]+s*u[2]+f*v[2]
            tile = depth[t:b,l:r]
            keep = (s>=0)&(f>=0)&(s+f<=1)&(z>tile)
            if keep.any():
                tile[keep] = z[keep]
                uv = model.uv[ids]
                uv = (uv[0]+s[keep,None]*(uv[1]-uv[0])+f[keep,None]*(uv[2]-uv[0]))%1
                tx,ty = (uv*atlas.shape[1::-1]).astype(int).T
                sky[t:b,l:r][keep] = shade*atlas[ty,tx,:3]
    return Image.fromarray(sky.clip(0,255).astype(np.uint8))


def page(here,sections):
    def figure(image,caption):
        return f'<figure><img src="{image}" alt="{escape(caption)}"><figcaption>{escape(caption)}</figcaption></figure>'
    questions = {
        "nest":"At ten nodes, can you pick out the case that is about to hatch?",
        "span":"Do the tread and the ribs read as the worn bones of one large animal?",
        "camp":"Which object would you open first by brimstone light?",
    }
    body = []
    for key,title,note,before,plates,shots in sections:
        with Image.open(here.parent/"r91_places"/("shot_"+before+".png")) as photo:
            photo.thumbnail((920,518),Image.Resampling.LANCZOS)
            old = figure(encoded(photo),"Previous client capture")
        labels = ''.join(f'<option value="{stem}" data-plate="{i}">{escape(label)}</option>'
                         for i,(stem,label) in enumerate(shots))
        pieces = ''.join(f'<figure><button class="detail" aria-label="Enlarge {escape(label)}"><img src="{im}" alt="{escape(label)}"></button><figcaption>{escape(label)}</figcaption></figure>' for im,label in plates)
        body.append(f'''<section id="{key}"><h2>{escape(title)}</h2><p>{escape(note)}</p>
<div class="comparison">{old}<figure><img class="studio" src="{plates[0][0]}" alt="{escape(title)} studio">
<figcaption class="receipt" aria-live="polite">Mesh study</figcaption></figure></div>
<div class="controls"><label>Studio view <select class="scene">{labels}</select></label>
<label>Lighting <select class="light"><option value="dim">Brimstone · source 8</option><option value="torch">Torch</option><option value="bright">Daylight reference</option></select></label></div>
<div class="pieces">{pieces}</div><p class="question">{questions[key]}</p></section>''')
    nav = ''.join(f'<a href="#{s[0]}">{s[1]}</a>' for s in sections)
    css = (here.parent/"r90_model/page.css").read_text().split("#cast")[0]
    return (here/"page.html").read_text().replace("__STYLE__",css).replace("__NAV__",nav).replace("__BODY__","".join(body))
