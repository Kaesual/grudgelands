"""Depth-tested plates of the exported triangles under three studio exposures."""
from math import cos, exp, radians, sin

import numpy as np
from PIL import Image

from sculpt import unit

WIDTH, HEIGHT = 400, 302
ANGLES = {"quarter": 33, "side": 90, "front": 0}
LIGHTS = ("torch", "dark", "lava")


def camera(angle):
    y, t = radians(angle), radians(8)
    eye = np.array([-sin(y)*cos(t), sin(t), cos(y)*cos(t)])
    right = np.array([-cos(y), 0, -sin(y)])
    return np.stack([right, -np.cross(right,eye), eye],axis=1)


def framing(poses):
    bounds = np.vstack([pts @ camera(angle) for pts in poses for angle in ANGLES.values()])
    low, high = bounds.min(axis=0), bounds.max(axis=0)
    scale = min((WIDTH-36)/(high[0]-low[0]), (HEIGHT-44)/(high[1]-low[1]))
    origin = np.array([WIDTH/2-(low[0]+high[0])/2*scale, HEIGHT-25-high[1]*scale])
    return scale,origin


def render(model, points, angle, framing, texture, studio=None, clip_floor=False, canvas=(WIDTH, HEIGHT)):
    width, height = canvas
    scale,origin = framing
    projection = camera(angle)
    coords = points @ projection
    coords[:,:2] = coords[:,:2]*scale + origin
    tri = model.tris
    normal = np.cross(points[tri[:,1]]-points[tri[:,0]], points[tri[:,2]]-points[tri[:,0]])
    normal /= np.maximum(1e-12,np.linalg.norm(normal,axis=1,keepdims=True))
    eye = projection[:,2]
    # Rotate the torch with the observer. Lava rises towards the front plane.
    torch = projection @ unit(np.array([-.52,-.72,.66]))
    lava = projection @ unit(np.array([-.48,.78,.57]))
    fill = np.maximum(0, normal @ eye)
    side = 1-fill
    over = np.maximum(0, normal @ torch)
    under = np.maximum(0, normal @ lava)
    # Default gamma-1 light curve at level 12, pinned Luanti src/light.cpp.
    # Direction and warm colour are the plate lighting, not a client capture.
    level = 12/15
    torch_level = int(255*((1.5-.5*level)*level*level + .2*exp(-.5*((level-.5)/.2)**2)))/255
    lights = np.stack([
        torch_level*((.58+.10*fill[:,None])*[1,.94,.88] + over[:,None]*[.57,.49,.36]),
        (.16+.05*fill[:,None]+.18*side[:,None]**3)*np.array([.94,.91,1.15]),
        (.29+.13*side[:,None]**2)*np.array([1,.82,1.06]) + under[:,None]*[1.08,.53,.26],
    ])
    if studio is None:
        depth = np.full((height,width), -np.inf)
        colors = np.zeros((3,height,width,4), dtype=np.uint8)
    else:
        depth, colors = studio(projection, scale, origin, canvas)
    for index in np.flatnonzero(normal @ eye > .00001):
        ids = tri[index]
        p = coords[ids]
        x0,y0 = np.maximum(0,np.floor(p[:,:2].min(axis=0)).astype(int))
        x1,y1 = np.minimum([width,height],np.ceil(p[:,:2].max(axis=0)).astype(int)+1)
        if x0 >= x1 or y0 >= y1:
            continue
        x = np.arange(x0,x1)[None,:] + .5 - p[0,0]
        y = np.arange(y0,y1)[:,None] + .5 - p[0,1]
        a,b = p[1]-p[0],p[2]-p[0]
        area = a[0]*b[1]-a[1]*b[0]
        if abs(area)<1e-8:
            continue
        u,v = (x*b[1]-y*b[0])/area, (y*a[0]-x*a[1])/area
        z = p[0,2] + u*a[2]+v*b[2]
        tile = depth[y0:y1,x0:x1]
        keep = (u>=0)&(v>=0)&(u+v<=1)&(z>tile)
        if clip_floor:
            ys = points[ids,1]
            keep &= ys[0]+u*(ys[1]-ys[0])+v*(ys[2]-ys[0]) >= 0
        if not keep.any():
            continue
        tile[keep] = z[keep]
        uv = model.uv[ids]*texture.shape[1::-1]
        tx,ty = (uv[0]+u[keep,None]*(uv[1]-uv[0])+v[keep,None]*(uv[2]-uv[0])).astype(int).T
        rgb = np.minimum(255,texture[ty,tx][None,:,:]*lights[:,index,None,:])
        surface = colors[:,y0:y1,x0:x1]
        surface[:,keep,:3] = rgb
        surface[:,keep,3] = 255
    return [Image.fromarray(im) for im in colors]
