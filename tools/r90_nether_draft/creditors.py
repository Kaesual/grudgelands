"""Three maquettes of Orravel. Dimensions here are sculpt-space, before fitting to nodes."""
from math import cos, sin
import numpy as np
from PIL import ImageDraw


def creditor_texture(atlas, tiles):
    """Low-contrast grain on the large planes. Keep the cast's material UVs."""
    sheet = atlas.copy()
    draw = ImageDraw.Draw(sheet)
    colours = {"slag":"985954", "basalt":"433541", "ink":"281f29",
               "ivory":"e4d6bd", "iron":"514b5b", "ash":"b1a6a7",
               "blue":"817d89", "wick":"ffdf86", "ember":"ff713d"}
    for name,colour in colours.items():
        rgb = bytes.fromhex(colour)
        i = tiles.index(name)
        x,y = (i%4)*16,(i//4)*16
        draw.rectangle((x,y,x+15,y+15),fill=tuple(rgb))
        for a,b,length,delta in [(3,9,2,-4),(11,4,1,4),(13,13,2,-3)]:
            shade = tuple(max(0,min(255,v+delta)) for v in rgb)
            draw.line((x+a,y+b,x+a+length,y+b),fill=shade)
    return np.asarray(sheet)


def double_axe(m, grip, direction, reach, butt, span, blade_height, twist, metal, bevel):
    """Two forged blades share one eye. The cutting edges taper to a single ridge."""
    grip = np.array(grip)
    axis = np.array(direction) / np.linalg.norm(direction)
    lateral = np.array([axis[1],-axis[0],0])
    lateral /= np.linalg.norm(lateral)
    cross = lateral*cos(twist) + np.cross(lateral,axis)*sin(twist)
    front = np.cross(cross,axis)
    eye = grip + axis*reach

    m.tube([grip-axis*butt, grip, eye+axis*.13], [.089,.105,.115], "basalt", 7)
    # Forge each crescent thick at its socket. The whole silver bevel is one
    # unbroken cutting surface, broad enough to catch light when the axe tips.
    for side in (-1,1):
        def point(x,y,z):
            return eye+cross*(side*x*span)+axis*(y*blade_height)+front*z
        # The upper and lower hooks turn back towards the haft.
        inner = [(.04,.19),(.47,.31),(.62,.82),(.84,.52),(.95,.15),
                 (.94,-.27),(.78,-.62),(.55,-.90),(.48,-.31),(.04,-.18)]
        edge = [(.04,.19),(.47,.31),(.62,1.01),(1.01,.63),(1.13,.19),
                (1.10,-.29),(.94,-.68),(.52,-1.12),(.48,-.31),(.04,-.18)]
        for z in (-1,1):
            centre = point(.54,0,z*.13)
            for i in range(len(inner)):
                j = (i+1)%len(inner)
                a,b = point(*inner[i],z*.074),point(*inner[j],z*.074)
                m.face([centre,a,b],metal,z*front)
                if 2 <= i < 7:
                    m.face([a,b,point(*edge[j],0),point(*edge[i],0)],bevel,z*front)
                elif i in (1,7):
                    k = 2 if i==1 else 7
                    m.face([a,b,point(*edge[k],0)],metal,z*front)
        for i in (0,1,7,8,9):
            j = (i+1)%len(inner)
            face = [point(*inner[i],.074),point(*inner[j],.074),
                    point(*inner[j],-.074),point(*inner[i],-.074)]
            m.face(face,metal,(face[0]+face[1])*.5-point(.54,0,0))


def hoof(m, x, y, z, width, length, material):
    # A low heel and two blunt toes share one fetlock. The cleft opens at the ground.
    m.bulb((x,y+.14,z-.06),(width*.89,.16,length*.72),material,8)
    for side in (-1,1):
        m.loft([(x+side*width*.49,y,z+.18,width*.46,length*.79),
                (x+side*width*.45,y+.18,z+.15,width*.53,length*.81),
                (x+side*width*.29,y+.36,z-.015,width*.50,length*.55)], material, 6)


def fist(m, at, size, skin):
    x,y,z = at
    m.bulb((x,y,z),(size,.78*size,.88*size),skin,8)
    # A single thumb wrapping over the grip gives the fist a direction in profile.
    m.tube([(x+.59*size,y+.24*size,z+.22*size),(x+.48*size,y,z+.77*size),
            (x-.07*size,y-.19*size,z+.80*size)],[size*.33,size*.28,size*.19],skin,6)


def turn(m, first, pivot, rotation):
    for i in range(first,len(m.points)):
        m.points[i] = pivot+rotation@(m.points[i]-pivot)
        m.normals[i] = rotation@m.normals[i]


def yokehorn(m, pose="collect"):
    # A bull's yoke grown through the skull. One low sweep from tip to tip.
    m.loft([(0,.89,-.05,.59,.58),(0,1.16,.18,1.01,.98),
            (0,1.52,.24,1.39,1.13),(0,2.05,.18,1.54,1.14),
            (0,2.59,-.02,1.48,1.00),(0,2.95,-.08,1.32,.85),
            (0,3.14,-.15,.97,.65),(0,3.37,-.30,.58,.43)], "slag", 12)
    if pose=="branded":
        brand(m,0,1.88,.56)
    for s in (-1,1):
        m.tube([(s*.65,1.36,-.11),(s*.96,.89,.14),(s*.88,.48,-.22),
                (s*1.01,.23,.01)], [.50,.43,.27,.32],"slag",7)
        hoof(m,s*1.02,.0,.04,.45,.51,"basalt")
        m.bulb((s*1.19,2.72,-.12),(.55,.60,.63),"slag")
    grip = (-2.00,1.75,.70)
    angle = (-.57,.81,-.10)
    if pose=="pour":
        grip,angle = (-1.96,2.82,.67),(-.95,.24,.10)
    m.tube([(-1.25,2.76,-.08),(-1.72,2.10,-.20),grip],
           [.51,.38,.26],"slag",7)
    fist(m,grip,.38,"basalt")
    m.tube([(1.24,2.78,-.06),(1.76,2.07,-.03),(1.82,1.66,.46)],
           [.50,.41,.26],"slag",7)
    m.bulb((1.82,1.58,.60),(.32,.19,.37),"basalt",7)
    for dx in (-.145,.075):
        m.tube([(1.84+dx,1.55,.72),(1.88+dx,1.60,.94),(1.86+dx,1.77,1.03)],
               [.14,.11,.065],"basalt",6)
    m.tube([(1.65,1.61,.54),(1.51,1.70,.71),(1.51,1.79,.81)],
           [.13,.10,.057],"basalt",6)
    head = len(m.points)
    # The near-vertical forehead, muzzle and lower jaw make a recognisable
    # second profile in front of the hump, even from the side of the lake.
    m.loft([(0,2.79,.75,.38,.35),(0,3.02,.79,.66,.57),
            (0,3.41,.67,.78,.61),(0,3.72,.48,.67,.56),
            (0,3.91,.35,.41,.41)],"slag",8)
    for s in (-1,1):
        m.tube([(s*.43,3.63,.42),(s*.89,3.66,.29),(s*1.43,3.51,.19),
                (s*1.91,3.67,.15),(s*2.13,4.00,.26),(s*2.15,4.17,.37)],
               [.34,.30,.207,.153,.077,.012],"basalt",7)
        m.tube([(s*.09,3.43,1.23),(s*.40,3.56,1.18),(s*.69,3.57,.89)],
               [.13,.18,.16],"slag",6)
        m.plate([(s*.18,3.38,1.316),(s*.59,3.49,1.243),(s*.51,3.39,1.268),
                 (s*.25,3.31,1.32)],"ember",.023,"basalt")
    m.bulb((0,2.86,1.08),(.48,.19,.39),"slag",8)
    m.bulb((0,3.045,1.12),(.57,.25,.44),"basalt",8)
    for s in (-1,1):
        m.bulb((s*.24,3.10,1.514),(.095,.068,.038),"ink",6)
        m.tube([(s*.41,2.80,1.26),(s*.56,2.87,1.36),(s*.61,3.04,1.34)],
               [.123,.078,.011],"ivory",6)
    if pose=="branded":
        a = -.34
        turn(m,head,np.array([0,3.09,.30]),np.array([[1,0,0],[0,cos(a),-sin(a)],[0,sin(a),cos(a)]]))
    double_axe(m,grip,angle,1.76,.70,.76,.68,-.38,"iron","ash")


def candle(m, pose="collect"):
    # The full weight of the figure hangs beneath the wick. Unequal drops
    # down the cheek and shoulders belong to the wax silhouette itself.
    m.loft([(0,.61,.04,.58,.50),(0,.76,.14,1.00,.77),
            (0,1.13,.18,1.28,1.03),(0,1.60,.18,1.35,1.09),
            (0,2.18,.07,1.24,.91),(.04,2.72,-.03,.97,.74),
            (.095,3.26,-.09,.66,.52),(.13,3.59,-.09,.40,.35)],
           "ivory",10)
    if pose=="branded":
        brand(m,0,1.58,.51)
    for s in (-1,1):
        m.tube([(s*.56,1.13,-.08),(s*.62,.65,.05),(s*.59,.28,-.08)],
               [.37,.30,.22],"ivory",7)
        hoof(m,s*.60,0,.015,.29,.34,"basalt")
    grip = (-1.46,2.30,.44)
    angle = (-.12,.99,.04)
    if pose=="pour":
        grip,angle = (-1.50,2.85,.83),(-.96,.24,-.18)
    m.tube([(-.60,3.10,-.08),(-.99,2.55,-.21),(-1.09,2.20,-.12),grip],
           [.33,.31,.21,.17],"ivory",7)
    fist(m,grip,.255,"ivory")
    m.tube([(.63,3.12,-.07),(1.17,2.37,-.05),(1.24,2.04,.24),(1.12,2.12,.66)],
           [.35,.30,.22,.16],"ivory",7)
    m.bulb((1.11,2.13,.68),(.19,.13,.22),"ivory",7)
    for dx in (-.088,.088):
        m.tube([(1.11+dx,2.13,.71),(1.08+dx,2.18,.93),(1.05+dx,2.30,.96)],
               [.092,.073,.028],"ivory",6)
    m.loft([(.10,3.18,.25,.22,.21),(.12,3.43,.22,.36,.29),
            (.13,3.75,.13,.45,.37),(.15,4.00,.04,.38,.32),
            (.15,4.11,-.01,.25,.20)],"ivory",8)
    for s,h in [(-1,4.48),(1,4.69)]:
        m.tube([(.13+s*.28,3.84,.00),(.14+s*.39,4.12,-.07),
                (.15+s*.33,4.34,-.08),(.15+s*.22,h,-.04)],
               [.17,.125,.071,.012],"basalt",6)
    # Two long facets run from the temples down past the chin.
    for s,low in [(-1,3.15),(1,2.98)]:
        m.tube([(.13+s*.32,3.81,.34),(.13+s*.32,3.54,.39),
                (.12+s*.25,low,.43)],[.128,.12,.026],"ivory",6)
    for s in (-1,1):
        m.plate([(.13+s*.06,3.69,.511),(.13+s*.30,3.78,.450),
                 (.13+s*.27,3.69,.474),(.13+s*.07,3.64,.516)],"basalt",.025,"basalt")
    m.tube([(.13,3.81,.46),(.13,3.65,.53),(.12,3.60,.58)],
           [.077,.066,.065],"ivory",5)
    m.plate([(-.07,3.55,.512),(.22,3.55,.512),(.15,3.49,.515),(.02,3.48,.515)],
            "basalt",.018,"basalt")
    m.tube([(.145,4.00,.02),(.15,4.28,.01),(.12,4.46,.03)],
           [.09,.068,.043],"basalt",6)
    flame = .22 if pose=="branded" else 1.0
    m.loft([(.12+(x-.12)*flame,4.35+h*flame,z,r*flame,d*flame)
            for x,h,z,r,d in [(.12,0,.035,.053,.05),(.14,.18,.04,.16,.13),
                              (.18,.35,.015,.14,.11),(.14,.57,-.045,.072,.06),
                              (.05,.79,-.08,.009,.009)]],"wick",7)
    slide = .68 if pose=="pour" else 0
    double_axe(m,grip,angle,1.24+slide,1.71-slide,.56,.70,-.40,"iron","ash")


def hollowhand(m, pose="collect"):
    # Heavy seated haunches; one huge, dished palm reaches above his low brow.
    m.loft([(-.40,.37,-.62,.65,.72),(-.34,.58,-.39,1.12,1.03),
            (-.22,.98,-.01,1.44,1.22),(-.14,1.45,.08,1.49,1.24),
            (-.01,1.93,-.05,1.38,1.05),(.15,2.28,-.25,1.03,.85),
            (.24,2.58,-.34,.57,.53),(.25,2.66,-.29,.31,.30)],"blue",10)
    if pose=="branded":
        brand(m,-.17,1.37,.49)
    for s in (-1,1):
        x = s*1.12-.26
        z = .34 if s<0 else -.34
        m.bulb((x,.81,z-.34),(.58,.63,.69),"blue",8)
        m.tube([(x,.86,z-.12),(x+s*.24,.48,z+.07),(x+s*.20,.28,z+.38)],
               [.45,.33,.25],"blue",7)
        hoof(m,x+s*.19,0,z+.39,.37,.52,"basalt")
    grip = (-1.76,1.15,1.12)
    angle = (-.83,-.14,.54)
    if pose=="pour":
        grip,angle = (-1.88,2.11,.88),(-.94,.24,-.15)
    m.tube([(-1.00,2.08,-.18),(-1.61,1.87,.12),grip],
           [.49,.41,.25],"blue",7)
    fist(m,grip,.35,"blue")
    # The face lies under a forward-hanging brow and rearward, downturned horns.
    m.loft([(-.20,2.01,.86,.27,.30),(-.20,2.17,.85,.44,.41),
            (-.17,2.46,.73,.58,.51),(-.12,2.78,.48,.58,.49),
            (-.07,2.95,.26,.32,.37)],"blue",8)
    for s in (-1,1):
        m.tube([(-.13+s*.43,2.73,.42),(-.10+s*.77,2.91,.15),
                (-.08+s*.91,2.93,-.23),(-.06+s*.90,2.76,-.63),
                (-.06+s*.77,2.52,-.77)], [.23,.19,.15,.086,.013],"basalt",6)
        m.tube([(-.16+s*.055,2.58,1.18),(-.15+s*.32,2.66,1.11),
                (-.13+s*.53,2.64,.91)], [.095,.132,.11],"blue",6)
        m.plate([(-.17+s*.07,2.54,1.24),(-.17+s*.43,2.62,1.15),
                 (-.17+s*.38,2.52,1.18),(-.17+s*.11,2.48,1.25)],
                "basalt",.026,"basalt")
    m.loft([(-.21,1.99,1.00,.25,.19),(-.20,2.10,1.06,.37,.26),
            (-.19,2.24,1.10,.39,.28),(-.19,2.29,1.02,.31,.24)],"blue",8)
    m.plate([(-.51,2.23,1.27),(-.19,2.25,1.37),(.14,2.30,1.27),
             (.04,2.19,1.30),(-.21,2.15,1.36)],"basalt",.024,"basalt")
    m.tube([(-.17,2.58,1.14),(-.18,2.41,1.28),(-.18,2.34,1.31)],
           [.12,.14,.095],"blue",6)
    elbow = np.array([1.43,1.94,-.08])
    m.tube([(.94,2.07,-.14),elbow],[.54,.43],"blue",8)
    arm = len(m.points)
    m.tube([elbow,(1.77,2.15,.22),(2.03,2.39,.57)],[.43,.34,.27],"blue",8)
    # The palm's depth comes from its rim and forward-curled fingers. The
    # thumb crosses the heel, leaving open sky between the three fingertips.
    m.loft([(2.02,2.31,.55,.22,.20),(2.11,2.54,.66,.43,.27),
            (2.23,2.80,.74,.58,.25),(2.29,3.09,.74,.57,.22),
            (2.31,3.22,.73,.43,.18)],"blue",8)
    for dx,lean,h in [(-.38,-.22,.60),(-.01,.03,.81),(.36,.30,.59)]:
        m.tube([(2.30+dx,3.09,.73),(2.30+dx+lean*.58,3.36,.76),
                (2.30+dx+lean,3.11+h,.97),(2.26+dx+lean,3.06+h,1.19)],
               [.193,.156,.105,.032],"blue",6)
    m.tube([(1.99,2.65,.76),(1.66,2.81,.99),(1.60,3.05,1.09),
            (1.64,3.12,1.16)],[.21,.17,.10,.035],"blue",6)
    if pose=="branded":
        a = -.99
        turn(m,arm,elbow,np.array([[cos(a),-sin(a),0],[sin(a),cos(a),0],[0,0,1]]))
    else:
        m.tube([(1.93,2.91,.974),(2.10,2.83,1.006),(2.31,2.83,1.018),
                (2.51,2.96,.966)], [.026,.051,.044,.012],"wick",5)
    double_axe(m,grip,angle,1.84,.57,.71,.58,-.24,"iron","ash")


def brand(m, x, y, radius):
    """Lay the broken ring directly on the front triangles of this belly."""
    tri = np.asarray(m.points)[m.tris]
    a,b,c = tri[:,0],tri[:,1],tri[:,2]
    u,v = b-a,c-a
    det = u[:,0]*v[:,1]-u[:,1]*v[:,0]
    def skin(px,py):
        dx,dy = px-a[:,0],py-a[:,1]
        i = np.divide(dx*v[:,1]-dy*v[:,0],det,out=np.zeros_like(det),where=det!=0)
        j = np.divide(dy*u[:,0]-dx*u[:,1],det,out=np.zeros_like(det),where=det!=0)
        inside = (abs(det)>1e-9)&(i>=0)&(j>=0)&(i+j<=1)
        z = (a[:,2]+i*u[:,2]+j*v[:,2])[inside].max()
        return (px,py,z+.028)

    path = [skin(x+radius*sin(a),y+radius*cos(a)) for a in np.linspace(-2.51,2.51,23)]
    for i,side in [(0,-1),(-1,1)]:
        px,py,_ = path[i]
        m.tube([path[i],skin(px-side*.035,py-.065),skin(px-side*.16,py-.025)],
               [.054,.047,.024],"wick",7)
    m.tube(path,[.056]*len(path),"wick",7)


BOSS_MODELS = {"yokehorn": yokehorn, "candle": candle, "hollowhand": hollowhand}
