"""Three painted room-light studies, drawn at plate resolution. All pixels are original."""
from functools import lru_cache
from math import sin
import random

import numpy as np
from PIL import Image, ImageDraw

# Sky fill, wall in light, paving in shade, light colour.
COLORS = {
    "seam": ((31,46,50),(96,88,66),(67,70,66),(244,181,103)),
    "shift": ((42,47,45),(99,87,65),(72,68,59),(251,199,124)),
    "mint": ((39,40,48),(103,70,56),(60,58,64),(255,151,85)),
}


def tint(a,b,t):
    return tuple(round(x*(1-t)+y*t) for x,y in zip(a,b))


@lru_cache(None)
def backdrop(room,w,h):
    if room=="neutral":
        y,x = np.mgrid[:h,:w]
        amount = .37*(y/h)+.2*np.maximum(0,1-((x-w*.5)/(w*.6))**2)
        rgb = np.array([188,180,164])+amount[:,:,None]*[54,56,53]
        im = Image.fromarray(rgb.astype("uint8"))
        d = ImageDraw.Draw(im)
        d.rectangle((0,h*.83,w,h), fill="#c6bcaa")
        d.line((0,h*.83,w,h*.83),fill="#b2aa98")
        return im
    dark,lit,paving,flame = COLORS[room]
    y,x = np.mgrid[:h,:w]
    side = .83 if room=="seam" else .23 if room=="shift" else .54
    amount = .62*np.exp(-((x/w-side)*1.72)**2-((y/h-.45)*1.85)**2)+.20*y/h
    im = Image.fromarray((np.array(dark)+amount[:,:,None]*(np.array(lit)-dark)).astype("uint8"))
    d = ImageDraw.Draw(im)
    rng = random.Random(677)
    def poly(points,col):
        d.polygon([(round(a*w),round(b*h)) for a,b in points],fill=col)
    def line(points,col,width=.003):
        d.line([(round(a*w),round(b*h)) for a,b in points],fill=col,width=max(1,round(width*h)))
    def block(x0,y0,x1,y1,col):
        d.rectangle((int(w*x0),int(h*y0),int(w*x1),int(h*y1)),fill=col)
    def lamp(x,y,drop):
        line([(x,0),(x,y)],tint(dark,lit,.3),.005)
        block(x-.008,y,x+.009,y+drop,tint(dark,flame,.53))
        block(x-.003,y+.004,x+.004,y+drop*.81,flame)
        line([(x-.013,y+drop),(x+.014,y+drop)],dark,.007)
    if room=="seam":
        for xx,yy in [(-.09,.45),(.06,.27),(.33,.08),(.67,-.06),(.88,.19),(.97,.38)]:
            poly([(xx-.13,0),(xx+.14,-.05),(xx+.09,yy+.15),(xx+.02,yy+.24),(xx-.11,yy+.10)],
                 tint(dark,lit,rng.uniform(.15,.34)))
            line([(xx+.02,yy+.24),(xx+.033,yy+.12),(xx+.08,yy+.05)],tint(dark,lit,.46))
        for i in range(15):
            xx=rng.uniform(0,1)
            yy=rng.uniform(.12,.60)
            line([(xx,yy),(xx+.025,yy+.06),(xx+.02,yy+.10)],tint(dark,lit,.40))
        # The fall emerges from a split in the north-east wall.
        poly([(.86,.32),(.895,.30),(.889,.54),(.91,.64),(.83,.66),(.866,.55)],tint(lit,flame,.77))
        line([(.881,.31),(.876,.54),(.889,.625)],flame,.010)
        lamp(.18,.28,.025)
    elif room=="shift":
        for xx in (.06,.31,.68,.95):
            poly([(xx-.024,-.05),(xx+.015,-.05),(xx+.11,.21),(xx+.07,.219)],tint(dark,lit,.20))
        for yy in (.26,.37):
            block(.03,yy,.97,yy+.014,tint(dark,lit,.26))
        for i in range(15):
            xx=.03+i*.067
            block(xx,.27,xx+.009,.37,tint(dark,lit,.35))
        block(.02,.385,.98,.42,tint(dark,lit,.17))
        for xx in (.09,.33,.68,.92):
            block(xx,.416,xx+.017,.64,tint(dark,lit,.32))
            line([(xx,.51),(xx+.060,.42)],tint(dark,lit,.27),.009)
        lamp(.17,.21,.027)
        lamp(.82,.27,.028)
    else:
        block(.36,.01,.65,.58,tint(dark,lit,.30))
        block(.40,.26,.61,.45,tint(dark,lit,.54))
        for xx in (.428,.553):
            block(xx,.32,xx+.027,.35,tint(lit,flame,.80))
        for xx in (.08,.26,.73,.92):
            poly([(xx-.046,-.04),(xx+.027,-.04),(xx+.034,.61),(xx-.038,.63)],tint(dark,lit,.17))
            poly([(xx+.027,-.04),(xx+.048,-.04),(xx+.051,.58),(xx+.034,.61)],tint(dark,lit,.54))
            for yy in (.16,.32,.48):
                line([(xx-.04,yy),(xx+.03,yy-.006)],tint(dark,lit,.38))
        lamp(.19,.23,.024)
        lamp(.86,.21,.025)
    horizon = .61
    poly([(0,horizon),(1,horizon-.02),(1,1),(0,1)],paving)
    for i in range(3):
        yy = .62+i*.047
        poly([(0,yy+.008),(.25,yy),(.64,yy-.022),(1,yy+.012),(1,yy+.033),
              (.64,yy),(.25,yy+.018),(0,yy+.028)],tint(dark,paving,.61+i*.08))
        line([(0,yy+.006),(.25,yy),(.64,yy-.022),(1,yy+.012)],tint(paving,lit,.48))
    for i in range(64):
        xx,yy = rng.random(),rng.uniform(.77,1)
        line([(xx,yy),(xx+rng.uniform(.007,.046),yy-.002)],tint(dark,paving,rng.uniform(.73,.94)))
    return im
