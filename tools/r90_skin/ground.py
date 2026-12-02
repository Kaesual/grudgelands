"""Ray intersections for a half-node tread and a brimstone cavern floor."""
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image


TEXTURES = Path(__file__).resolve().parents[2]/"mods/ITEMS/grug_nether/textures"


@lru_cache(None)
def brimstone():
    return np.asarray(Image.open(TEXTURES/"grug_nether_brimstone_breccia.png").convert("RGB"))


def studio(projection, scale, origin, canvas, step):
    width, height = canvas
    py, px = np.mgrid[:height,:width]
    u,v = (px+.5-origin[0])/scale,(py+.5-origin[1])/scale
    start = u[:,:,None]*projection[:,0] + v[:,:,None]*projection[:,1]
    eye = projection[:,2]
    depth = np.full((height,width),-np.inf)
    # Distant, soft silhouettes behind a sulphur-water shelf. The foreground
    # is the game's actual brimstone tile, sampled in node coordinates.
    y = py/height
    x = px/width
    horizon = (origin[1] - scale*3.15*eye[1]/np.sqrt(1-eye[1]**2))/height
    ridge = horizon-.05 + .016*np.sin(10*x+.7) + .01*np.sin(26*x)
    wall = y > ridge
    pool = (y > ridge+.014) & (y < horizon+.01)
    # Fracture faces on the far wall, widening in the two corners of the grotto.
    # The central value range stays quiet behind the mouth and the egg rack.
    cut = np.interp(x,[0,.06,.10,.16,.23,.33,.44,.55,.65,.74,.86,.92,1],
                    [.53,.44,.47,.28,.23,.20,.13,.15,.18,.21,.29,.43,.41])
    overhang = y < cut
    edge = np.exp(-abs(y-cut)*26)
    seams = np.cos((x+.09*y)*34) + .42*np.cos((x-.045*y)*67)
    facets = np.where(seams>.32,3,np.where(seams<-.5,-3,0))
    fill = (1.1-abs(x-.55))*(.25+.75*y)
    backgrounds = []
    for sky, glow, water in [([29,25,31],[30,17,12],[48,65,44]),
                             ([16,19,27],[13,8,12],[29,41,33]),
                             ([27,20,28],[42,17,10],[125,52,28])]:
        rgb = sky + fill[:,:,None]*glow - wall[:,:,None]*[12,10,10]
        rgb += (overhang*(facets-6) + edge*3)[:,:,None]
        rgb[pool] = np.array(water)*(.81+.07*np.sin(py[pool]*2.3))[:,None]
        backgrounds.append(rgb)
    colors = np.zeros((3,height,width,4),dtype=np.uint8)
    colors[:,:,:,:3] = np.asarray(backgrounds).clip(0,255)
    colors[:,:,:,3] = 255
    texture = brimstone()
    th,tw = texture.shape[:2]

    def surface(t,valid,side=False):
        at = start + t[:,:,None]*eye
        # The rear of the level is a few nodes deep. Fade the distant sampling
        # into the grotto to avoid sub-pixel rock scintillation at the horizon.
        distance = at @ eye
        keep = valid(at) & (distance > -3.15) & (t > depth)
        depth[keep] = t[keep]
        tx = np.floor(at[:,:,0]*tw).astype(int)%tw
        ty = np.floor(at[:,:,1 if side else 2]*th).astype(int)%th
        sample = texture[ty,tx].astype(float)
        sample = sample*.62 + np.array([65,55,53])*.38
        shadow = .66 + .34*np.minimum(1,(at[:,:,0]**2 + at[:,:,2]**2)*1.8)
        mist = np.clip((-distance-1.3)/2.1,0,.75)
        for i, power in enumerate(([.52,.46,.44],[.27,.26,.32],[.58,.32,.24])):
            rock = sample*power*shadow[:,:,None]*(.72 if side else 1)
            rock = rock*(1-mist[:,:,None]) + np.array([31,28,34])*mist[:,:,None]
            colors[i,keep,:3] = rock[keep].clip(0,255)
    if step:
        lip = .28
        surface((-start[:,:,1]-.5)/eye[1],lambda at: at[:,:,2] >= lip)
        surface(-start[:,:,1]/eye[1],lambda at: at[:,:,2] <= lip)
        if abs(eye[2])>.00001:
            surface((lip-start[:,:,2])/eye[2],lambda at: (at[:,:,1] < 0) & (at[:,:,1] >= -.5),True)
    else:
        surface(-start[:,:,1]/eye[1],lambda at: True)
    return depth, colors
