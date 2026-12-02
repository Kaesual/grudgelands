"""Old cortical bone rubbed smooth underfoot, with eroded windows into the porous core."""
from math import cos, sin, tau
import numpy as np
from PIL import Image

from stone import X, Y, cells, field
from surface import Surface, band, mapped, tube

TREAD = "grug_nether_bone_deck"
ATLAS = "grug_nether_bone_joint"
SHAFT = (.016,.012,.984,.65)
MARROW = (.016,.68,.984,.984)
N, E, S, W = (0,1), (1,0), (0,-1), (-1,0)
PORTS = {
    "bone_rail": (E,W), "bone_rail_outer": (E,N), "bone_rail_inner": (E,N),
    "bone_rail_end": (E,), "bone_rail_tee": (E,W,N), "bone_rail_cross": (E,W,N,S),
    "bone_rail_post": (), "bone_rib": (E,W), "bone_rib_tip": (E,W),
}

# The illustrated stretch and the client studio use the same two-course assembly.
STUDIO_RAILS = [
    (-5,-3,"bone_rail_end",0), (-4,-3,"bone_rib",2), (-3,-3,"bone_rail_tee",2),
    (-3,-4,"bone_rail_end",3), (-2,-3,"bone_rail",0), (-1,-3,"bone_rail",0),
    (0,-3,"bone_rail_inner",2), (0,-4,"bone_rail",1), (0,-5,"bone_rail_outer",0),
    (1,-5,"bone_rail",0), (2,-5,"bone_rail_cross",0), (2,-6,"bone_rail_end",3),
    (2,-4,"bone_rail_end",1), (3,-5,"bone_rail",0), (4,-5,"bone_rail",0),
    (5,-5,"bone_rail_end",2), (4,-7,"bone_rail_post",0),
]


def textures():
    x = X + 11*field(419,4)+3*field(420,11)
    y = Y + 27*field(421,3)+8*field(422,9)
    cloud = field(423,6,5)+.35*field(424,14,9)
    fiber = field(425,8,56,x,y)+.44*field(426,19,97,x,y)
    chalk = 12*cloud+8*fiber+2*field(427,103)
    smooth = np.array([171,146,111])+chalk[:,:,None]*[1,.95,.8]
    cortex = smooth.copy()
    # A rim of cut cortex gives way to irregular interconnected trabeculae.
    exposure = field(428,5,8,x,y)+.50*field(429,15,12,x,y)+.19*field(430,37,29)
    web,tone,_ = cells(431,26,x+.25*y-0.25*Y,y)
    porosity = (1-np.clip(web/(2.2+.65*tone),0,1))
    depth = np.clip((exposure-.14)*2.8,0,1)
    stain = depth*(.11+.53*(1-porosity))
    cortex *= 1-stain[:,:,None]*[.90,1.,1.09]
    rim = np.clip(1-abs(exposure-.18)*11,0,1)*.65
    cortex += ((porosity*depth*17+rim*14)[:,:,None])*[1,.94,.81]
    deck = Image.fromarray(cortex.round().clip(0,255).astype('uint8'))
    # The bone's long axis in mesh UVs is V. Oily umber in the pits contrasts
    # with a broad ivory highlight along the rubbed shoulder of the shaft.
    atlas = Image.new("RGB",(128,128))
    shaft = Image.fromarray((smooth*.83+cortex*.17).clip(0,255).astype('uint8'))
    segment = shaft.transpose(Image.Transpose.ROTATE_90).resize((128,86),Image.Resampling.BOX)
    arr = np.asarray(segment,dtype=float)
    v,u = np.mgrid[:86,:128]
    flute = 17*np.cos((u/128*2+.2*np.sin(v/27))*np.pi)
    atlas.paste(Image.fromarray((arr+flute[:,:,None]).clip(0,255).astype('uint8')))
    cancellous = np.array([80,57,38])+((porosity*56+chalk*.6)[:,:,None])*[1,.94,.8]
    atlas.paste(Image.fromarray(cancellous.clip(0,255).astype('uint8')).resize((128,42),Image.Resampling.BOX),(0,86))
    return deck,atlas


def cap(mesh, ring, outward, rect):
    uv = [mapped(rect,.5+.49*cos(i*tau/len(ring)),.5+.49*sin(i*tau/len(ring)))
          for i in range(len(ring))]
    mesh.face(ring,outward,uv)


def condyle(mesh, side):
    # A cupped articular face and porous centre, entirely inside the cell.
    rings = []
    for x,h,ry,rz in [(.065,.61,.09,.10),(-.08,.65,.105,.11),(-.21,.68,.163,.15),
                      (-.26,.68,.142,.133),(-.239,.68,.117,.103)]:
        rings.append([(side*x,h+ry*sin(i*tau/10),side*rz*cos(i*tau/10)) for i in range(10)])
    band(mesh,rings,SHAFT,caps=False)
    cap(mesh,rings[0],(side,0,0),SHAFT)
    cap(mesh,rings[-1],(-side,0,0),MARROW)


def vertebra(style):
    s = Surface()
    ports = PORTS[style]
    tilt = {"bone_rail_inner":.08,"bone_rail_outer":-.09,"bone_rib":-.21}.get(style,-.035)
    ribs = style=="bone_rib"
    tip = style=="bone_rib_tip"
    # Centra stack end to end on a vertical axis. The rib bows out halfway
    # up, then returns to the centre of its cell at the upper end.
    rings = []
    for h,rx,rz,bow in [(0,.106,.102,0),(.11,.165,.135,.22),(.26,.12,.102,.50),
                         (.42,.069,.061,.9),(.62,.094,.084,1),(.72,.107,.094,.7),
                         (.86,.061,.062,.5),(1,.106,.102,0)]:
        rings.append([(rx*cos(i*tau/10)+(.04*bow if ribs else 0),h,
                       rz*sin(i*tau/10)+tilt*bow) for i in range(10)])
    if tip:
        rings = []
        for x,h,z,rx,rz in [(0,0,0,.106,.102),(-.035,.13,.10,.138,.13),(-.10,.36,.25,.13,.092),
                             (-.16,.60,.29,.117,.077),(-.14,.77,.21,.091,.052),
                             (-.04,.91,.08,.063,.036),(.12,1,-.075,.012,.008)]:
            rings.append([(x+rx*cos(i*tau/10),h,z+rz*sin(i*tau/10)) for i in range(10)])
        tube(s,[(0,.625,0),(-.05,.65,.14),(-.15,.64,.27)], [.106,.091,.077], SHAFT)
    band(s,rings,SHAFT,smooth=True)
    if ribs:
        tube(s,[(0,.08,.01),(-.035,.20,.21),(-.065,.46,.31),
                (-.05,.72,.24),(-.018,.88,.09),(0,.965,0)],
             [(.075,.105),(.081,.13),(.064,.12),(.055,.105),(.037,.068),.035],SHAFT)
    for dx,dz in ports:
        # All rotations have the same symmetrical octagon on the cell face.
        rings = []
        for d,h,ry,rw,side in [(0,.626,.104,.116,0),(.15,.64,.129,.143,.012),
                               (.32,.649,.073,.079,.009),(.50,.65,.09,.09,0)]:
            rings.append([(dx*d+dz*(side+rw*cos(i*tau/8)), h+ry*sin(i*tau/8),
                           dz*d-dx*(side+rw*cos(i*tau/8))) for i in range(8)])
        band(s,rings,SHAFT,caps=False,smooth=True)
        cap(s,rings[-1],(dx,0,dz),MARROW)
        if (-dx,-dz) not in ports:
            cap(s,rings[0],(-dx,0,-dz),SHAFT)
        # Pedicles connect the centrum to the arms, enclosing visible foramina.
        tube(s,[(dx*.025,.145,dz*.025+tilt*.22),(dx*.16,.23,dz*.16+tilt*.5),
                (dx*.255,.43,dz*.255+tilt*.32),(dx*.26,.62,dz*.26)],
             [.065,.078,.050,.064],SHAFT,5)
    if style in ("bone_rail_end","bone_rail_post"):
        condyle(s,1)
    if style=="bone_rail_post":
        condyle(s,-1)
    return s.finish()


def check_ports(mesh,style):
    # At any shared vertical face the neighbour presents the exact same loop,
    # including after a quarter turn, in both vertical rows.
    for dx,dz in (N,E,S,W):
        outward = np.array([dx,0,dz])
        on_face = np.isclose(mesh.points @ outward,.5)
        if (dx,dz) not in PORTS[style]:
            assert not on_face.any(), (style,dx,dz)
            continue
        boundary = mesh.points[on_face]
        cross = np.column_stack((boundary[:,0]*dz-boundary[:,2]*dx,boundary[:,1]-.65))
        got = set(map(tuple,np.unique(cross.round(6),axis=0)))
        want = {(round(.09*cos(i*tau/8),6),round(.09*sin(i*tau/8),6)) for i in range(8)}
        assert got==want,(style,got)
        caps = mesh.points[mesh.tris[on_face[mesh.tris].all(axis=1)]]
        assert len(caps)==6, (style,dx,dz)
        areas = np.cross(caps[:,1]-caps[:,0],caps[:,2]-caps[:,0]) @ outward / 2
        assert (areas>0).all() and np.isclose(areas.sum(),4*.09**2*sin(tau/8))
    assert np.abs(mesh.points[:,[0,2]]).max()<=.500001
    assert np.isclose(mesh.points[:,1].min(),0) and np.isclose(mesh.points[:,1].max(),1)


def study(output,nether,here,png,encoded,plate):
    from statues import pack
    from surface import block
    deck,atlas = textures()
    for name,tex in [(TREAD,deck),(ATLAS,atlas)]:
        output(nether/"textures"/(name+".png"),png(tex))
    models = {}
    plates = []
    for style in PORTS:
        m = vertebra(style)
        check_ports(m,style)
        name = "grug_nether_"+style
        output(nether/"models"/(name+".b3d"),pack(name,ATLAS,m))
        models[style] = m
        title = style.replace("bone_","").replace("rail_","").replace("_"," ").capitalize()
        plates.append((encoded(plate([(m,m.points,atlas)],angle=30)),title))
        print(f"{style}: {len(m.points)} vertices, {len(m.tris)} triangles")
    parts = []
    rail_cells = {(x,z) for x,z,_,_ in STUDIO_RAILS}
    deck_cells = rail_cells | {(4,-6)}
    for x in range(-6,7):
        near = -2 if x<=0 else -4
        deck_cells.update((x,z) for z in range(near,near+5))
    for x,z in sorted(deck_cells):
        m = Surface()
        block(m,(x,-.5,z),(1,1,1),(0,0,1,1))
        m.finish()
        # World alignment spans four cells. Use per-face planar UVs.
        for i,(p,n) in enumerate(zip(m.points,m.normals)):
            axis = np.argmax(abs(n))
            m.uv[i] = p[[0,2] if axis==1 else [2,1] if axis==0 else [0,1]]/4
        parts.append((m,m.points,deck))
    plan = ["-- Generated by ../build.py. Rows give X, Z, lower mesh and facedir.","return {"]
    for x,z,kind,turn in STUDIO_RAILS:
        plan.append(f'  {{{x}, {z}, "{kind}", {turn}}},')
        ports = PORTS[kind]
        for _ in range(turn):
            ports = [(dz,-dx) for dx,dz in ports]
        neighbours = {(dx,dz) for dx,dz in (N,E,S,W) if (x+dx,z+dz) in rail_cells}
        assert neighbours==set(ports), (x,z,kind,turn)
        for row in (0,1):
            m = models["bone_rib_tip" if row and kind=="bone_rib" else kind]
            p = m.points.copy()
            for _ in range(turn):
                p[:,[0,2]] = p[:,[2,0]] * [1,-1]
            parts.append((m,p+[x,row,z],atlas))
    output(here/"grug_probe_r91_art"/"span_plan.lua","\n".join(plan+["}",""]).encode())
    hero = encoded(plate(parts,angle=-18,elevation=35,size=(760,402)))
    return ("span","Bone Bridge","Polished cortex carries the footfall. Worn patches open into a porous honey-brown core. Hollow vertebral arches lock the rails together and the longer ribs bow towards the chasm.","bone_bridge",
            [(hero,"Two rows over the chasm"),(encoded(deck),"Deck · four-node repeat"),*plates],[("bridge","Dogleg, tee, cross and isolated post")])
