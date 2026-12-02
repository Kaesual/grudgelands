"""Orthographic texture rasterizer. Desktop distance samples use a 720 px viewport."""
from functools import lru_cache
from math import cos, sin, radians, tan

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from materials import paint
from motion import FLINT, NEMM, SKILLS, ranges
from primitives import unit
from roomart import backdrop
from rig import scale_figure

W,H = 600,360
VIEWS = {"quarter":36,"front":0,"side":90}
ROOM = {k:"seam" if k in FLINT else "shift" if k in NEMM else "mint" for k in SKILLS}
NAMES = {"mantle":"Seam Mantle","mill":"Split Millstone","ledger":"Ledger Clerk",
         "sexton":"Bell Porter","die":"Walking Die","balance":"Assay Balance"}
LIGHT = {
    "neutral": ((-.52,.85,.55),(.66,.68,.69),(.46,.45,.39)),
    "seam": ((.71,.41,-.18),(.53,.59,.63),(.74,.56,.31)),
    "shift": ((-.62,.69,.42),(.59,.57,.50),(.61,.47,.30)),
    "mint": ((-.70,.29,.63),(.53,.53,.58),(.77,.48,.29)),
}


@lru_cache(None)
def font(size):
    return ImageFont.load_default(size=size)


def stamp(im,cut,x,y):
    im.paste(cut,(round(x),round(y)),cut)


class Plates:
    def __init__(self,models):
        self.models = models
        self.ref = scale_figure()
        self.textures = [np.array(paint(i)) for i in range(3)]

    @lru_cache(maxsize=120)
    def cut(self,key,frame,angle,scale,light,heat=0):
        if key=="player":
            m = self.ref
            pts = np.array(m.points)
        else:
            m = self.models[key]
            pts = m.points(frame)
        uv = np.asarray(m.uv)*64
        yaw,pitch = radians(angle),radians(7)
        right = np.array([cos(yaw),0,-sin(yaw)])
        near = np.array([sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch)])
        up = np.cross(near,right)
        coords = pts@np.stack([right,-up,near],axis=1)
        low = np.floor(coords[:,:2].min(axis=0)*scale)-2
        high = np.ceil(coords[:,:2].max(axis=0)*scale)+3
        w,h = (high-low).astype(int)
        coords[:,:2] = coords[:,:2]*scale-low
        pixels = np.zeros((h,w,4),dtype=np.uint8)
        depth = np.full((h,w),-np.inf)
        triangles = np.asarray(m.tris)
        a,b,c = pts[triangles].transpose(1,0,2)
        norms = np.cross(b-a,c-a)
        norms /= np.maximum(1e-15,np.linalg.norm(norms,axis=1))[:,None]
        direction,ambient,source = LIGHT[light]
        sun = unit(np.array(direction))
        for i in np.flatnonzero(norms@near>.0001):
            tri = triangles[i]
            p = coords[tri]
            x0,y0 = np.floor(p[:,:2].min(axis=0)).astype(int)
            x1,y1 = np.ceil(p[:,:2].max(axis=0)).astype(int)+1
            x = np.arange(x0,x1)[None,:]+.5-p[0,0]
            y = np.arange(y0,y1)[:,None]+.5-p[0,1]
            a,b = p[1]-p[0],p[2]-p[0]
            area = a[0]*b[1]-a[1]*b[0]
            if abs(area)<1e-7:
                continue
            u,v = (x*b[1]-y*b[0])/area,(y*a[0]-x*a[1])/area
            z = p[0,2]+u*a[2]+v*b[2]
            section = np.s_[y0:y1,x0:x1]
            keep = (u>=0)&(v>=0)&(u+v<=1)&(z>depth[section])
            if not keep.any():
                continue
            depth[section][keep] = z[keep]
            tex = uv[tri]
            tx,ty = (tex[0]+u[keep,None]*(tex[1]-tex[0])+v[keep,None]*(tex[2]-tex[0])).astype(int).T
            rgb = self.textures[heat][ty,tx]
            shade = np.array(ambient)+np.array(source)*max(0,norms[i]@sun)
            tile = tx[0]//16+4*(ty[0]//16)
            if 13<=tile<=13+heat:
                shade = np.maximum(shade,.97)
            pixels[section][keep,:3] = np.minimum(255,rgb*shade)
            pixels[section][keep,3] = 255
        return Image.fromarray(pixels),low

    def plate(self,key,angle,light):
        scale = {"seam":92,"shift":89,"mint":79}[ROOM[key]]
        cut,off = self.cut(key,0,angle,scale,light)
        ref,player_off = self.cut("player",0,angle,scale,light)
        im = backdrop(light,W,H).copy()
        floor = H-43
        start = (W-cut.width-ref.width-40)/2
        ref_x = start+cut.width+40
        d = ImageDraw.Draw(im)
        for x,c,o in [(start,cut,off),(ref_x,ref,player_off)]:
            d.ellipse((x+c.width*.05,floor-3,x+c.width*.93,floor+9),
                      fill="#aca492" if light=="neutral" else "#323333")
            stamp(im,c,x,floor+o[1])
        d.text((ref_x+ref.width/2,H-21),"LV 60",font=font(13),anchor="mm",
               fill="#514e45" if light=="neutral" else "#eadbbf")
        return im

    def gesture(self,key,clip):
        first,last = ranges(key)[clip]
        # The roll still catches the single gold seam travelling past the floor.
        t = .37 if clip=="Roll" else .77 if clip=="Dazed" else 1
        frame = round(first+(last-first)*t)
        angle = 71 if key in FLINT and clip in ("Curl","Roll","Dazed","Stamp") else 21
        return frame,angle

    def pose_plate(self,key,clip):
        frame,angle = self.gesture(key,clip)
        light = ROOM[key]
        w,h = 360,274
        im = backdrop(light,w,h).copy()
        scale = 80 if key in FLINT else 69 if key in NEMM else 57
        cut,off = self.cut(key,frame,angle,scale,light)
        floor = h-23
        d = ImageDraw.Draw(im)
        d.ellipse((w*.26,floor-3,w*.74,floor+6),fill="#333331")
        stamp(im,cut,(w-cut.width)/2,floor+off[1])
        return im

    def distance(self,key):
        labels = ("Stand",)+SKILLS[key]
        w,h = len(labels)*124,136
        im = backdrop(ROOM[key],w,h).copy()
        d = ImageDraw.Draw(im)
        scale = 720/(2*20*tan(radians(36)))
        for i,name in enumerate(labels):
            frame,angle = self.gesture(key,name) if name!="Stand" else (0,36)
            cut,off = self.cut(key,frame,angle,scale,ROOM[key])
            x = 124*i+62
            stamp(im,cut,x-cut.width/2,107+off[1])
            d.text((x,123),name,anchor="mm",fill="#f9eacc",font=font(14))
        return im

    def heat(self,key):
        w,h = 600,210
        im = backdrop("mint",w,h).copy()
        d = ImageDraw.Draw(im)
        for i in range(3):
            cut,off = self.cut(key,0,17,48,"mint",i)
            x = 100+200*i
            stamp(im,cut,x-cut.width/2,176+off[1])
            d.text((x,193),["At rest","One add","Two adds"][i],anchor="mm",fill="#f9eacc",font=font(16))
        return im

    def overview(self):
        scale = 83
        w,h = 1128,685
        im = Image.new("RGB",(w,h),"#e9e2d3")
        d = ImageDraw.Draw(im)
        # Each column is one Expedition. Recommended body on the first shelf.
        for row,keys in enumerate([("mantle","ledger","die"),("mill","sexton","balance")]):
            floor = 296+row*335
            for node in range(4):
                y = floor-node*scale
                d.line((19,y,w-18,y),fill="#c3bba9" if node==0 else "#d8d1c2")
            for i,key in enumerate(keys):
                cut,off = self.cut(key,0,36 if key!="mill" else 64,scale,"neutral")
                x = (i+.5)*w/3
                stamp(im,cut,x-cut.width/2,floor+off[1])
                d.text((x,floor+23),NAMES[key],anchor="mm",fill="#494a3e",font=font(20))
        return im

    def hero(self):
        # One continuous triptych of the selected bodies in their own rooms.
        im = Image.new("RGB",(1320,438))
        for i,key in enumerate(("mantle","ledger","die")):
            light = ROOM[key]
            w,h = 440,438
            scene = backdrop(light,w,h).copy()
            scale = (133,128,110)[i]
            cut,off = self.cut(key,0,(45,24,28)[i],scale,light)
            floor = h-43
            d = ImageDraw.Draw(scene)
            d.ellipse((w*.18,floor-4,w*.82,floor+11),fill="#323333")
            stamp(scene,cut,(w-cut.width)/2,floor+off[1])
            im.paste(scene,(w*i,0))
        return im
