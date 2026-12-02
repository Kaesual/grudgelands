"""Yokehorn's picked cast, barrel projection, axe grip and counting fingers."""
import numpy as np
from PIL import Image, ImageDraw

from armatures import Armature
from creditors import brand, yokehorn
from paint import atlas, PALETTES

PALETTES["oxblood"] = ("35252a 733535 423942 684b46 85674e aa5134 673333 593635 "
                       "58333b 342731 a28a73 723d39 9c9794 52505a 211d22 6a5441")
PALETTES["bailiff"] = ("392526 642b30 533139 77443d 986c4c 995044 b99069 65262a "
                       "452831 38262c 916f5e 653036 7c5856 55414a 271e26 602b2d")


def wing_outline(cast, reflect):
    if cast == 5:
        # A cupped hand with the web drawn all the way to its heel. The
        # three fingertips sweep aft so the scallops also open in profile.
        root = [.36, 2.88, -.86]
        wrist = [.60, 3.42, -1.16]
        rim = [(.62,3.50,-1.17), (.75,3.595,-1.25), (.95,3.49,-1.40),
               (1.09,3.16,-1.59), (1.00,3.195,-1.48), (.945,3.21,-1.45),
               (.89,3.17,-1.45), (.86,2.92,-1.52), (.80,3.012,-1.39),
               (.74,3.085,-1.33), (.68,3.04,-1.30), (.58,2.83,-1.34),
               (.47,3.015,-1.10), root]
        return reflect * root, reflect * wrist, reflect * rim, .56

    # Reconstruct the earlier casts for the paired studio.
    root = reflect * [1.01, 2.88, -.55]
    wrist = reflect * [1.93, 3.35, -.75]
    # Three short webbed fingers. The trailing edge scoops into the
    # hand between the tips, and the short innermost bay ties into the back.
    rim = np.array([(2.17,3.54,-.84),(2.43,3.58,-.92),(2.70,3.36,-1.00),
                    (2.94,3.02,-1.07),(2.70,3.075,-1.06),(2.56,3.08,-1.03),
                    (2.49,2.95,-1.04),(2.45,2.78,-1.045),(2.24,2.98,-.99),
                    (2.10,3.02,-.94),(1.96,2.86,-.90),(1.91,2.70,-.87),
                    (1.56,2.88,-.75),(1.01,2.88,-.55)]) * reflect
    # Pull the web in around its knuckle. The knuckle stays high enough
    # for the folded fingers to clear the shoulder in the front view.
    girth = 1
    if cast >= 3:
        knuckle = reflect * [1.68, 3.46, -.69]
        if cast == 4:
            # Seat the spar just under the upper back. The fan opens
            # aft of the deltoid, with its crown at the previous height.
            root = reflect * [.36, 2.88, -.86]
            knuckle = reflect * [1.68, 3.4634, -1.12]
        rim = knuckle + (rim - wrist)*[.48,.57,.60]
        if cast == 4:
            rim[-2] = reflect * [1.02, 3.03, -1.03]
        rim[-1] = root
        wrist = knuckle
        girth = .63
    return root, wrist, rim, girth


def vestigial_wings(rig, cast, leather):
    m = rig.mesh
    for side, suffix in [(-1, "R"), (1, "L")]:
        reflect = np.array([side, 1, 1])
        root, wrist, rim, girth = wing_outline(cast, reflect)
        joint = rig.joint("Wing"+suffix, "Chest", root)
        m.anchor = {joint: 1}
        start = len(m.points)
        # Sew the fan as one shell, with depth along the exposed hem only.
        back = np.array([0,0,-.045])*girth
        hide = "ember" if cast == 5 else "clay"
        for a,b in zip(rim,rim[1:]):
            face_start = len(m.points)
            m.face([wrist,a,b],hide,(0,0,1))
            m.face([wrist+back,a+back,b+back],hide,(0,0,-1))
            if leather:
                # Both sides follow the same piece of leather across the fan.
                # These two atlas tiles are free on the body. The eyes use ember.
                for i in range(face_start, len(m.points)):
                    x, y, _ = m.points[i]
                    m.uv[i] = ((196 + (abs(x)-.36)*76)/256, (36 + (3.595-y)*72)/128)
            edge = b-a
            m.face([a,b,b+back,a+back],"veil",side*np.array([-edge[1],edge[0],0]))
        m.tube([root,wrist,*rim[:4]], np.array([.105,.079,.059,.046,.026,.008])*girth, "brass", 6)
        for tip in (7,11):
            m.tube([wrist+back*.65,(wrist+rim[tip])*.5+back*.7,rim[tip]+back*.8],
                   np.array([.049,.032,.009])*girth,"rim",5)
        for i in range(start,len(m.points)):
            u,v = m.uv[i]
            m.uv[i] = (u,v*.5)


def body(cast=5, leather=True):
    rig = Armature()
    m = rig.mesh
    yokehorn(m)
    parts = iter(m.parts.copy())
    rig.joint("Hips",None,(0,1.18,-.05))
    rig.joint("Chest","Hips",(0,1.24,.0))
    barrel = next(parts)
    # A continuous barrel map for dents and rubbed hide. The UV seam lies along
    # the spine. Use a one-face gutter at either end of the horizontal wrap.
    for i in range(len(m.uv)):
        u,v = m.uv[i]
        m.uv[i] = (u,v*.5)
    for i in range(barrel.vertices.start,barrel.vertices.stop):
        x,y,z = m.points[i]
        m.weights[i] = {"Hips" if y < 1.17 else "Chest":1}
        turn = np.arctan2(x,z-.1)/(2*np.pi)
        m.uv[i] = (.50 + turn*.84, .98 - (y-.89)/2.48*.46)
    for tri in m.tris:
        if tri[0] >= barrel.vertices.stop:
            break
        us = [m.uv[i][0] for i in tri]
        if max(us)-min(us)>.43:
            for i in tri:
                u,v = m.uv[i]
                if u<.15:
                    m.uv[i] = (u+.84,v)
    for side in ("R","L"):
        leg = next(parts)
        hip,knee,ankle = rig.chain(leg,side,("Leg","Knee","Hoof"),"Hips",(0,1,2))
        rig.weight(leg,hip,knee,ankle,ankle)
        rig.attach("Hoof "+side,ankle,leg.path[-1],"yoke_run")
        for _ in range(3):
            rig.weight(next(parts),ankle)
        rig.weight(next(parts),"Arm"+side)
    arm,hand,thumb = next(parts),next(parts),next(parts)
    rig.bind_arm(arm,hand,"R",[thumb])
    arm,hand = next(parts),next(parts)
    rig.bind_arm(arm,hand,"L")
    for name in ("Index","Outer","Thumb"):
        digit = next(parts)
        finger = rig.joint(name,"PalmL",digit.path[0])
        rig.weight(digit,"PalmL",finger,finger)
    rig.sockets["Hand R"] = ("PalmR",np.array([-2,1.75,.7]),"swing")
    rig.sockets["Hand L"] = ("PalmL",hand.path[0],"collect")
    head = rig.joint("Head","Chest",(0,3.09,.30))
    rig.weight(next(parts),head)
    for side in ("R","L"):
        horn = next(parts)
        rig.attach("Horn "+side,head,horn.path[-1],"yoke_lower")
        rig.weight(horn,head)
        rig.weight(next(parts),head)
        rig.weight(next(parts),head)
    for _ in range(6):
        rig.weight(next(parts),head)
    rig.attach("Mouth",head,(0,2.9,1.45),"surprised")
    shaft = next(parts)
    assert next(parts,None) is None
    grip = np.array([-2,1.75,.7])
    axis = np.array([-.57,.81,-.10])
    axe = rig.joint("Axe","PalmR",grip)
    rig.attach("Axe eye",axe,grip+axis/np.linalg.norm(axis)*1.76,"sweep")
    m.weights[shaft.vertices.start:] = [{axe:1}]*(len(m.points)-shaft.vertices.start)
    # The draft's actual broken Tithe-Brand. Both skins fit the same raised mark.
    mark = len(m.points)
    brand(m,0,1.88,.56)
    for i in range(mark,len(m.points)):
        m.weights[i] = {"Chest":1}
        u,v = m.uv[i]
        m.uv[i] = (u,v*.5)
    rig.attach("Gut brand","Chest",(0,1.88,1.34),"paid")
    if cast >= 2:
        vestigial_wings(rig, cast, leather and cast == 5)
    return rig.finish(5.2)


def wing_leather():
    # The knuckle is at (22, 17) on this patch. Rubbed folds fan out between
    # the three fingers. The finer vessels fork and fade towards the scallops.
    y,x = np.mgrid[:64,:64]
    grain = ((x*37 + y*71 + x*y*17) % 103) / 103 - .5
    angle = np.arctan2(y-17, x-22)
    folds = np.cos(14*angle + .08*np.sin(y*.2)) * np.minimum(1, np.hypot(y-17,x-22)/24)
    crown = np.exp(-((y-7-.27*x)/11)**2)
    wear = 4*folds + 2.5*np.sin(x*.17+y*.09) + 4*grain + 7*crown
    rgb = np.array([110,68,60]) + wear[:,:,None]*[1,.9,.72]
    for path in [
            [(23,18),(30,24),(36,26),(40,30),(47,32),(51,33)],
            [(36,26),(39,25),(43,26)],
            [(22,19),(24,26),(29,33),(30,37),(34,43)],
            [(29,33),(28,37),(29,41)],
            [(21,20),(19,29),(19,34),(16,39),(15,45)]]:
        # Taper the pigment towards the end of each vessel.
        for i, ((ax,ay),(bx,by)) in enumerate(zip(path,path[1:])):
            dx, dy = bx-ax, by-ay
            t = np.clip(((x-ax)*dx+(y-ay)*dy)/(dx*dx+dy*dy),0,1)
            distance = np.hypot(x-ax-t*dx, y-ay-t*dy)
            vein = np.maximum(0, 1-distance/1.35) * (1-(i+t)/len(path))
            rgb += vein[:,:,None]*[21,-10,-6]
    return Image.fromarray(rgb.clip(0,255).astype("uint8"))


def creditor_skin(lit=False, leather=True):
    sheet = Image.new("RGB",(256,256))
    accents = {"wick":"ffc479" if lit else "603035"}
    if leather:
        # Arm, inner fingers and cut edge. All three are private to the wings.
        accents.update(brass="603b37", rim="493237", veil="543038")
    swatches = atlas("oxblood",accents)
    sheet.paste(swatches.resize((256,128),Image.Resampling.NEAREST))
    if leather:
        sheet.paste(wing_leather(), (192,32))
    y,x = np.mgrid[:128,:256]
    # The swells share a longitude, so facets around the belly stay continuous.
    a = (x/255-.50)/.84*2*np.pi
    front = .5+.5*np.cos(a)
    wear = np.exp(-((y-69)/49)**2) * front**2
    grain = ((x*23 + y*71 + (x*y)%51)%67)/67
    scars = np.zeros_like(wear)
    for cx,cy,width,tilt in [(110,46,16,.21),(148,71,11,-.28),(87,82,8,-.52),
                              (121,87,9,.29),(161,43,13,-.39),(139,91,5,.45)]:
        dx = x-cx
        crease = y-cy-tilt*dx-.013*dx*dx
        scars += np.exp(-(dx/width)**4)*(6*np.exp(-((crease-1.6)/1.4)**2)-11*np.exp(-(crease/1.2)**2))
    field = 28*wear + 4*np.cos(a*3+.4)*np.sin(y*.08)+3*(grain-.5)+scars
    colors = np.array([88,37,43])+field[:,:,None]*[1,.49,.40]
    sheet.paste(Image.fromarray(colors.clip(0,255).astype("uint8")),(0,128))
    return sheet


def bailiff_skin():
    sheet = atlas("bailiff")
    draw = ImageDraw.Draw(sheet)
    # Only the outer bladder uses sulphur. Its facets thread shallow links
    # around the sac, with a stamped coin in each bezel, on the inherited UVs.
    ox,oy = 96,96
    for cx,cy in [(1,15),(7,13),(23,13),(29,15)]:
        draw.ellipse((ox+max(0,cx-3),oy+cy-2,ox+min(31,cx+3),oy+cy+2),
                     outline=(138,102,73),width=1)
    draw.ellipse((ox+10,oy+11,ox+21,oy+23), fill=(78,54,47),outline=(165,125,83))
    draw.arc((ox+12,oy+13,ox+19,oy+21),-140,136,fill=(192,149,93),width=2)
    return sheet


def bailiff():
    from binding import Binding
    rig = Binding("imp")
    # Existing Wickling attachment offsets are measured in its sculpt space.
    rig.sockets = {label:(name,np.array(delta)*10*rig.factor,clip)
                   for label,name,delta,clip in [
                       ("Mouth","Head",(0,.10,.34),"attack"),
                       ("Hand L","ForearmL",(.02,-.31,.27),"attack"),
                       ("Hand R","ForearmR",(-.02,-.31,.27),"attack"),
                       ("Fuse tip","Fuse",(.35,.17,.06),"fuse_warn")]}
    return rig
