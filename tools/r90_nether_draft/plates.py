"""Orthographic plates with nearest-texel sampling, a depth buffer and two light rigs."""
from functools import lru_cache
from math import cos, radians, sin
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from creditors import creditor_texture
from fieldnotes import BOSSES
from sculpt import HEIGHTS, TILES, paint, player, specimen, unit

VIEWS={"front":0,"side":90,"quarter":33}
TEX=np.asarray(paint())
CREDITOR_TEX=creditor_texture(paint(),TILES)
W,H=624,398


@lru_cache(None)
def font(size):
    return ImageFont.load_default(size=size)


@lru_cache(None)
def model(key,pose="collect"):
    return player() if key=="player" else specimen(key,pose)[0]


def project(key, angle, pose="collect"):
    mesh=model(key,pose)
    yaw,tilt=radians(angle),radians(8)
    right=np.array([cos(yaw),0,-sin(yaw)])
    toward=np.array([sin(yaw)*cos(tilt),sin(tilt),cos(yaw)*cos(tilt)])
    up=np.cross(toward,right)
    coords=np.asarray(mesh.points)@np.stack([right,-up,toward],axis=1)
    return coords,toward


def cutouts(key, angle, scale, pose="collect"):
    """Both exposures share one set of z-tested texels, including pixel grain."""
    mesh=model(key,pose)
    coords,toward=project(key,angle,pose)
    texture=CREDITOR_TEX if key in BOSSES else TEX
    low=np.floor(coords[:,:2].min(axis=0)*scale)-2
    high=np.ceil(coords[:,:2].max(axis=0)*scale)+3
    w,h=(high-low).astype(int)
    coords[:,:2]=coords[:,:2]*scale-low
    uv=np.asarray(mesh.uv)*64
    norms=np.asarray(mesh.normals)
    tris=np.asarray(mesh.tris)
    active=tris[(norms[tris[:,0]]@toward)>.0001]
    neutral=np.zeros((h,w,4),dtype=np.uint8)
    lava=np.zeros_like(neutral)
    depth=np.full((h,w),-np.inf)
    keylight=unit(np.array([-.48,.83,.63]))
    under=unit(np.array([-.65,-.66,.66]))
    for tri in active:
        p=coords[tri]
        n=norms[tri[0]]
        x0,y0=np.floor(p[:,:2].min(axis=0)).astype(int)
        x1,y1=np.ceil(p[:,:2].max(axis=0)).astype(int)+1
        x=np.arange(x0,x1)[None,:]+.5-p[0,0]
        y=np.arange(y0,y1)[:,None]+.5-p[0,1]
        a,b=p[1]-p[0],p[2]-p[0]
        area=a[0]*b[1]-a[1]*b[0]
        if abs(area)<1e-6:
            continue
        u=(x*b[1]-y*b[0])/area
        v=(y*a[0]-x*a[1])/area
        z=p[0,2]+u*a[2]+v*b[2]
        section=np.s_[y0:y1,x0:x1]
        keep=(u>=0)&(v>=0)&(u+v<=1)&(z>depth[section])
        if not keep.any():
            continue
        depth[section][keep]=z[keep]
        tex=uv[tri]
        tx,ty=(tex[0]+u[keep,None]*(tex[1]-tex[0])+v[keep,None]*(tex[2]-tex[0])).astype(int).T
        rgb=texture[ty,tx]
        neutral[section][keep,:3]=np.minimum(255,rgb*(.65+.45*max(0,n@keylight)+.09*n[1]))
        # A weak violet fill separates upward planes from the cave. Hot seams
        # and poison sacs retain their own graphic cue under both exposures.
        tile=(tx[0]//16)+4*(ty[0]//16)
        fill=np.array([.38,.33,.44]) + np.array([.19,.13,.17])*(1-n@toward)**2
        bounce=np.array([1.18,.52,.25])*max(0,n@under)
        if tile in (5,6,7):
            fill=fill+np.array([.50,.46,.23])
        lava[section][keep,:3]=np.minimum(255,rgb*(fill+bounce))
        neutral[section][keep,3]=255
        lava[section][keep,3]=255
    return [Image.fromarray(neutral), Image.fromarray(lava)], low


def studio(w,h,dark):
    ys=np.arange(h)[:,None,None]/h
    xs=(np.arange(w)[None,:,None]/w-.45)*1.4
    if dark:
        base=[23,21,32]
        delta=[47,19,10]
    else:
        base=[184,182,176]
        delta=[23,22,17]
    gradient=np.array(base)+(1-xs*xs)*np.array(delta)*ys
    im=Image.fromarray(gradient.clip(0,255).astype("uint8"))
    d=ImageDraw.Draw(im)
    if dark:
        # Sparse basalt ledges, lit only at their bottom edge.
        rng=random.Random(19)
        for level in (.62,.78):
            chain=[(x,h*level+rng.uniform(-.034,.034)*h) for x in range(-30,w+60,37)]
            d.polygon([*chain,(w,h),(0,h)], fill="#44272b" if level<.7 else "#803b2e")
        lip=[(x,.86*h+rng.uniform(-.016,.016)*h) for x in range(-20,w+30,26)]
        d.line(lip,fill="#ff9950",width=max(2,w//230))
        d.polygon([*lip,(w,h),(0,h)],fill="#30232c")
        for i in range(24):
            x,y=rng.randrange(w),rng.randrange(int(.69*h),int(.85*h))
            d.line((x,y,x+rng.randrange(3,23),y),fill="#9f4f34")
    else:
        d.rectangle((0,h*.85,w,h),fill="#b3ada5")
        d.line((0,h*.85,w,h*.85),fill="#ada79f",width=1)
    return im


def paste(im,cut,x,y):
    im.paste(cut,(int(x),int(y)),cut)


@lru_cache(None)
def exposure_scale(group):
    """Keep zoom fixed on rotation. All creditors use one comparison camera."""
    fitting=[]
    for key in group:
        for view in VIEWS:
            angle=view_angle(key,view)
            coords,_=project(key,angle)
            ref,_=project("player",angle)
            width=np.ptp(coords[:,0])+np.ptp(ref[:,0])
            height=max(coords[:,1].max(),ref[:,1].max())-min(coords[:,1].min(),ref[:,1].min())
            fitting.append(min((W-92)/width,(H-78)/height))
    return min(fitting)


def view_angle(key,view):
    # Turn to the weapon side for a profile in which the far arm cannot mask it.
    return -90 if key in BOSSES and view=="side" else VIEWS[view]


def plate(key, view):
    ang=view_angle(key,view)
    coords,_=project(key,ang)
    ref,_=project("player",ang)
    bottom=max(coords[:,1].max(),ref[:,1].max())
    scale=exposure_scale(tuple(BOSSES) if key in BOSSES else (key,))
    animals,off=cutouts(key,ang,scale)
    refs,roff=cutouts("player",ang,scale)
    total=animals[0].width+30+refs[0].width
    left=(W-total)//2
    right=left+animals[0].width+30
    floor=H-42-bottom*scale
    out=[]
    for i in (0,1):
        im=studio(W,H,bool(i))
        d=ImageDraw.Draw(im)
        for x,group in [(left,animals),(right,refs)]:
            width=group[i].width
            d.ellipse((x+width*.18,floor-4,x+width*.83,floor+7),
                      fill="#261d26" if i else "#98918a")
        paste(im,animals[i],left,floor+off[1])
        paste(im,refs[i],right,floor+roff[1])
        d.text((right+refs[i].width/2,H-23),"LV 60",font=font(12),
               anchor="mm",fill="#e1b79a" if i else "#514951")
        out.append(im)
    return out


def hero():
    w,h=1440,500
    im=studio(w,h,True)
    d=ImageDraw.Draw(im)
    rng=random.Random(77)
    for side in (-1,1):
        for j in range(17):
            x=(rng.uniform(-.12,.31) if side<0 else rng.uniform(.82,1.08))*w
            foot=rng.uniform(.58,1.18)*h
            width=rng.uniform(27,87)
            d.polygon([(x-width,foot),(x-width*.7,-12),(x+width*.4,-12),
                       (x+width*.6,foot-25)],fill=rng.choice(["#271e29","#30222c","#201c27"]))
            d.line([(x+width*.40,0),(x+width*.48,foot-28)],fill="#493037",width=3)
    mound=[(750,414),(890,394),(1053,389),(1227,406),(1322,436),(1242,456),(906,460)]
    d.polygon(mound,fill="#211b25")
    d.line(mound[:5],fill="#c77145",width=3)
    creature,_=cutouts("candle",24,66)
    paste(im,creature[1],953,9)
    for j in range(65):
        x,y=rng.randrange(655,1310),rng.randrange(70,h-45)
        d.line((x,y,x+1,y-2),fill=rng.choice(["#82604e","#cb7644","#734642"]))
    arr=np.asarray(im).copy()
    opacity=np.clip((np.arange(w)-390)/440,0,1)[None,:,None]
    return Image.fromarray((arr*opacity+np.array([26,22,29])*(1-opacity)).astype("uint8"))


def overview(names):
    # A single orthographic scale across all shelves and all proposed creditor bodies.
    scale=69
    rows=[["worm","gargoyle","bruiser","cantor","imp"],
          ["brood","wardens","matron","collector"],["player",*BOSSES]]
    w=1600
    im=Image.new("RGB",(w,1260),"#e5dfd0")
    d=ImageDraw.Draw(im)
    d.text((40,24),"The Nether  /  Comparative plate",font=font(34),fill="#312632")
    d.text((w-40,40),"1 interval = 1 node",anchor="ra",font=font(20),fill="#5e5454")
    for row,floor in zip(rows,[310,650,1186]):
        for k in range(7):
            y=floor-k*scale
            if y<floor-max(HEIGHTS.get(key,1.68) for key in row)*scale-15:
                break
            d.line((38,y,w-38,y),fill="#ada696" if k==0 else "#d3cbbb")
        cuts=[cutouts(key,33,scale) for key in row]
        gap=(w-sum(images[0].width for images,_ in cuts))/(len(row)+1)
        x=gap
        for key,(images,off) in zip(row,cuts):
            c=images[0]
            paste(im,c,x,floor+off[1])
            name=names.get(key,"Human · LV 60")
            d.text((x+c.width/2,floor+23),name,anchor="ma",font=font(21),fill="#362b36")
            x+=c.width+gap
    return im


def distance_plate(names):
    """A 720px-tall virtual viewport, 72 degree vertical FOV, at a 20-node plane."""
    scale=720/(40*np.tan(radians(36)))
    w,h=1160,580
    im=Image.new("RGB",(w,h),"#29232d")
    d=ImageDraw.Draw(im)
    d.text((26,20),"At twenty nodes",font=font(26),fill="#eadcc9")
    d.text((26,57),"Lava light  /  720 px viewport  /  72° vertical field of view  /  view at native size",
           font=font(17),fill="#ccb6a7")
    rows=[["player","worm","gargoyle","bruiser","cantor","imp"],
          ["brood","wardens","matron","collector"],BOSSES]
    for row,floor in zip(rows,[166,326,538]):
        for i,key in enumerate(row):
            cx=(i+.5)*w/len(row)
            faces,lo=cutouts(key,33,scale)
            d.line((cx-w/13,floor+1,cx+w/13,floor+1),fill="#724635")
            paste(im,faces[1],cx-faces[1].width/2,floor+lo[1])
            d.text((cx,floor+17),names.get(key,"Human · LV 60"),fill="#eddfcf",anchor="ma",font=font(16))
    return im


def cue_plate(names):
    """The same two beats on each rig. All six figures share a lens and a waterline."""
    w,col=1152,384
    im=Image.new("RGB",(w,554),"#221c26")
    draw=ImageDraw.Draw(im)
    for i,key in enumerate(BOSSES):
        cx=(i+.5)*col
        draw.text((cx,14),names[key],font=font(23),anchor="ma",fill="#f2debe")
        for row,pose in enumerate(("pour","branded")):
            top=55+row*248
            water=top+187
            faces,off=cutouts(key,16,32,pose)
            cut=faces[1]
            # Feet are on the submerged shelf. Clip just the ankles.
            x=int(cx-cut.width/2)
            y=int(water+off[1]+12)
            paste(im,cut.crop((0,0,cut.width,min(cut.height,water-y))),x,y)
            draw.line((i*col+20,water,(i+1)*col-20,water),fill="#ba6846",width=2)
    for y,caption in [(248,"The axe calls the west intake"),(496,"The second receipt burns")]:
        draw.text((w/2,y),caption,anchor="ma",font=font(18),fill="#d8c3b6")
    return im


def arena_plan():
    """Schematic from above. The broken approach abbreviates the lake crossing."""
    w,h=960,648
    im=Image.new("RGB",(w,h),"#30252d")
    d=ImageDraw.Draw(im)
    d.rectangle((12,12,w-13,h-13),outline="#655057",width=2)
    d.text((33,31),"The creditor’s plateau",font=font(31),fill="#f2debe")
    d.text((w-35,44),"PLAN   /   NORTH UP",anchor="ra",font=font(17),fill="#d6b899")
    lake=[(28,117),(83,94),(235,103),(331,87),(480,106),(613,88),(748,112),(920,100),
          (931,151),(922,489),(856,517),(753,494),(618,517),(560,504),(494,535),
          (374,508),(280,524),(184,504),(84,521),(28,489)]
    d.polygon(lake,fill="#903f2d",outline="#f09a4b",width=3)
    rng=random.Random(45)
    for i in range(230):
        x=rng.randint(45,903); y=rng.randint(119,484)
        d.line((x,y,x+rng.randint(5,17),y-2),fill=rng.choice(["#ae5033","#b85635","#ca6940"]),width=2)
    # Three-node approach, two above the lake. South shore and path are foreshortened.
    d.polygon([(463,419),(497,419),(501,537),(461,537)],fill="#554550",outline="#ab8d76",width=2)
    d.polygon([(463,455),(496,448),(499,486),(465,493)],fill="#f28c40",outline="#ffd080",width=2)
    d.line([(453,505),(474,500),(482,505),(506,499)],fill="#e5bf8e",width=3)
    # The fight space has a high southern terrace. Both courses run north to the lake.
    island=[(300,184),(348,165),(421,173),(449,187),(510,187),(540,174),(616,168),(663,190),
            (689,247),(672,310),(685,366),(641,419),(568,443),(387,443),(321,417),(281,368),(294,311),(281,242)]
    d.polygon([(x+2,y+8) for x,y in island],fill="#4c2c32")
    d.polygon(island,fill="#766467",outline="#ccb08b",width=3)
    terrace=[(309,360),(352,343),(407,349),(434,334),(519,334),(550,349),(610,342),(655,365),
             (629,403),(560,425),(392,425),(346,406)]
    d.polygon(terrace,fill="#988273",outline="#bfa589",width=2)
    d.rectangle((456,229,506,391),fill="#ac9c82",outline="#e3cba3",width=2)
    for y in range(238,383,16):
        d.line((458,y,504,y),fill="#716567",width=2)
    for s in (-1,1):
        cx=480+111*s
        trail=[(cx,382),(cx,342),(cx+s*24,310),(cx+s*18,261),(cx,224),(cx,168)]
        d.line(trail,fill="#41363f",width=16)
        d.line(trail,fill="#cf944b",width=5)
        for y in (252,344):
            x=cx + (18*s if y==252 else 0)
            d.polygon([(x-7,y+5),(x+7,y+5),(x,y-5)],fill="#ffe2a1")
        d.rounded_rectangle((cx-13,374,cx+13,398),radius=4,fill="#e6ac59",outline="#fff0ba",width=2)
        d.rectangle((cx-11,204,cx+11,225),fill="#ece3ba",outline="#483742",width=2)
    # The creditor's resting place touches both dry shoulders along the northern lip.
    d.ellipse((450,129,510,192),fill="#412936",outline="#ffd180",width=3)
    d.arc((463,141,497,175),-59,242,fill="#f4c575",width=4)
    d.polygon([(479,387),(495,398),(480,409),(464,398)],fill="#473344",outline="#edcb84",width=2)
    def call(x,y,text_,line,right=False):
        d.line(line,fill="#ead6bb",width=2)
        anchor="ra" if right else "la"
        box=d.textbbox((x,y),text_,font=font(18),anchor=anchor)
        d.rectangle((box[0]-4,box[1]-3,box[2]+4,box[3]+3),fill="#392d35")
        d.text((x,y),text_,font=font(18),fill="#f4e3cc",anchor=anchor)
    call(48,130,"Lava lake",[(141,144),(169,155),(202,155)])
    call(48,206,"Wax receipt",[(148,221),(201,244),(321,244),(366,216)])
    call(48,314,"Raised dry stair",[(179,328),(239,305),(447,305),(471,290)])
    call(48,389,"West intake",[(151,404),(234,409),(358,387)])
    call(910,131,"Orravel at the lip",[(741,146),(688,145),(516,155)],True)
    call(910,204,"Dry melee shoulder",[(722,219),(680,208),(516,185)],True)
    call(910,342,"East intake",[(800,359),(726,382),(607,386)],True)
    call(910,399,"Offering altar",[(781,415),(693,435),(500,402)],True)
    call(153,463,"Sealed path",[(259,478),(353,475),(470,475)])
    d.text((480,547),"SOUTH SHORE",anchor="ma",fill="#e5c9a8",font=font(17))
    d.line((33,578,927,578),fill="#655057")
    d.text((33,595),"26 × 22 node plateau   ·   Path 3 wide, 2 above water   ·   Shore gap 40 nodes, shortened here",
           font=font(18),fill="#e7d4bc")
    return im
