"""Six original articulated studies, authored at their physical size in nodes."""
from math import cos, sin, radians, pi
import numpy as np
from primitives import Mesh, unit
from motion import READING_PITCH


def arc(m, center, radius, angles, halfwidth, mat, sectors=9):
    """A flaked shell or wheel segment around a transverse axle."""
    cx,cy,cz = center
    sections = []
    for a in np.linspace(*angles,sectors+1):
        c,s = cos(radians(a)), sin(radians(a))
        sections.append(np.array([(cx+w*halfwidth,cy+r*radius*c,cz+r*radius*s)
                                  for w,r in [(-1,.63),(-.80,.92),(-.30,1),(.30,1),(.80,.92),(1,.63),
                                              (.85,.53),(-.85,.53)]]))
    colors = [mat,mat,mat,mat,mat,"shale","shale","shale"]
    for section,other in zip(sections,sections[1:]):
        for i,color in enumerate(colors):
            j = (i+1)%8
            m.face([section[i],other[i],other[j],section[j]],color,
                   (section[i]+section[j])/2-section.mean(axis=0))
    m.face(sections[0],"shale", sections[0].mean(axis=0)-sections[1].mean(axis=0))
    m.face(sections[-1],"shale", sections[-1].mean(axis=0)-sections[-2].mean(axis=0))


def pitch_part(m, hinge, degrees, first):
    angle = radians(degrees)
    rot = np.array([(1,0,0),(0,cos(angle),-sin(angle)),(0,sin(angle),cos(angle))])
    m.points[first:] = (np.array(m.points[first:])-hinge)@rot.T+hinge
    m.normals[first:] = np.array(m.normals[first:])@rot.T


def cheek(m,side):
    # One knapped flank. A gold inclusion crosses the fracture between two facets.
    s = side
    ridge = (s*.872,1.09,.02)
    outline = [(s*.64,1.75,-.29),(s*.71,1.63,.43),(s*.70,1.18,.76),
               (s*.60,.66,.63),(s*.65,.37,-.04),(s*.66,.66,-.65),(s*.67,1.22,-.68)]
    for i,point in enumerate(outline):
        m.face([ridge,point,outline[(i+1)%len(outline)]],
               ("flint","cleft","flint","shale","flint","shale","flint")[i],(s,0,0))
    seam = [(s*.726,1.60,.41),(s*.83,1.27,.19),(s*.876,1.075,.03),(s*.81,.84,-.26)]
    for i,(a,b) in enumerate(zip(seam,seam[1:])):
        delta = np.array([s*.013,0,.045 if i<2 else .028])
        m.face([a,b,b+delta,a+delta],"gold",(s,0,.35))


def flint(m, wheel):
    height = 1.45 if wheel else 1.05
    m.bone("Body",(0,height,0),None)
    if wheel:
        # Open bore through the handstone. Two keystones leave a dark fracture.
        for a,b,mat in [(-128,20,"cleft"),(23,130,"flint"),(132,229,"flint")]:
            arc(m,(0,height,0),1.19,(a,b),.47,mat,8)
        arc(m,(0,height,0),1.20,(13,19),.48,"gold",1)
    else:
        m.bulb((0,height,0),(.81,.82,.83),"shale",10)
        # Three broad scales belong to one domed upper shell.
        for name,a,b,r,mat,direction in [
                ("RearScale",-144,-44,.96,"flint",-1),("Crown",-54,46,1.01,"cleft",0),
                ("ForeScale",36,139,.95,"flint",1)]:
            hinge = np.array((0,1.71,.64*direction))
            m.bone(name if direction else "Body",hinge)
            first = len(m.points)
            arc(m,(0,height,0),r,(a,b),.86,mat,5)
            if direction:
                pitch_part(m,hinge,-32*direction,first)
        m.bone("Body",(0,height,0))
        arc(m,(0,height,0),1.016,(-14,-7),.855,"gold",1)
        for s in (-1,1):
            cheek(m,s)
    nose_y = .79 if wheel else .81
    m.bone("Snout",(0,nose_y,.63))
    first = len(m.points)
    m.loft([(0,nose_y-.34,.99,.34,.34),(0,nose_y-.16,1.07,.47,.46),
            (0,nose_y+.20,.92,.52,.48),(0,nose_y+.30,.77,.37,.33)],
           ["shale","flint","cleft"],6)
    m.plate([(-.38,nose_y+.16,1.48),(.38,nose_y+.16,1.48),(.33,nose_y-.11,1.50),
             (0,nose_y-.18,1.50),(-.33,nose_y-.11,1.50)],"flint",.20,"shale")
    for s in (-1,1):
        m.plate([(s*.105,nose_y+.07,1.495),(s*.329,nose_y+.115,1.493),
                 (s*.278,nose_y+.020,1.501),(s*.126,nose_y-.028,1.503)],"gold",.016,"shale")
    if not wheel:
        # The overhanging brow must leave the muzzle visible from the gallery.
        m.points[first:] = np.array(m.points[first:])+[0,.05,.52]
        m.bone("Tail",(0,.90,-.54))
        m.tube([(0,1.01,-.52),(0,.72,-.99),(0,.43,-1.49),(0,.42,-1.72)],
               [.39,.35,.24,.035],["shale","flint","cleft"],6)
    for s,side in [(-1,"L"),(1,"R")]:
        for f,end in [(1,"Fore"),(-1,"Hind")]:
            x = s*(.37 if wheel else .55)
            z = f*(.42 if wheel else .54)
            m.bone(end+side,(x,.80,z))
            m.tube([(x,.84,z),(x+s*.12,.43,z-f*.10),(x+s*.11,.18,z+f*.08)],
                   [.225,.21,.16],["shale","flint"],6)
            m.loft([(x+s*.13,0,z+f*.16,.26,.32),(x+s*.13,.12,z+f*.19,.31,.36),
                    (x+s*.10,.29,z+f*.08,.19,.22)],["shale","cleft"],6)


def legs(m, hip, space, metal=True):
    for s,side in [(-1,"L"),(1,"R")]:
        x = s*space
        m.bone("Leg"+side,(x,hip,0))
        m.tube([(x,hip,0),(x+s*.06,hip*.53,.055),(x+s*.08,.18,-.02)],
               [.20 if metal else .10,.16 if metal else .075,.125 if metal else .06],
               "steel" if metal else "bone",6)
        m.box((x+s*.07,.13,.10),(.43 if metal else .25,.26,.59 if metal else .35),
              "iron" if metal else "ink")


def heat_register(m, y, w, d):
    # Slits go round all four faces. Their count survives a colour-blind read.
    for j in range(3):
        yy = y+(j-1)*.19
        for s in (-1,1):
            m.box((0,yy,s*d),(w*1.55,.105,.035),"bar"+str(j+1))
            m.box((s*w,yy,0),(.035,.105,d*1.53),"bar"+str(j+1))


def due(m, balance):
    m.bone("Body",(0,1,0),None)
    legs(m,1.02,.40)
    m.bone("Body",(0,1,0))
    if balance:
        m.loft([(0,.86,0,.76,.52),(0,1.02,0,.78,.53),(0,1.90,0,.54,.42),
                (0,2.13,0,.31,.32)],["steel","iron","steel"],8)
        m.box((0,1.43,0),(1.32,.73,.97),"iron")
        heat_register(m,1.43,.67,.495)
        m.bone("Mast",(0,1.80,0))
        m.box((0,1.70,0),(.27,.80,.25),"steel")
        m.plate([(-.32,1.89,.12),(-.13,2.97,.12),(0,3.34,.12),
                 (.14,2.97,.12),(.32,1.89,.12)],"steel",.27,"iron")
        m.bone("Beam",(0,2.92,0),"Mast")
        for s in (-1,1):
            m.plate([(0,3.01,.115),(s*1.01,3.11,.115),(s*1.37,2.97,.115),
                     (s*1.18,2.83,.115),(0,2.90,.115)],"steel",.23,"iron")
        for s,side in [(-1,"L"),(1,"R")]:
            x = s*1.16
            m.bone("Arm"+side,(x,2.94,0),"Beam")
            for dz in (-.29,.29):
                m.tube([(x,2.92,0),(x,2.58,dz*.56),(x,2.01,dz)],[.055,.052,.048],"copper",5)
            if s==1:
                m.loft([(x,1.55,0,.42,.42),(x,1.67,0,.45,.45),(x,2.13,0,.32,.32)],
                       ["copper","iron"],8)
            else:
                m.loft([(x,1.76,0,.19,.21),(x,1.99,0,.49,.46),(x,2.05,0,.51,.47)],
                       ["iron","copper"],10)
                m.bulb((x,2.07,0),(.28,.08,.22),"copper")
    else:
        m.box((0,1.50,0),(1.58,1.13,1.00),"iron")
        heat_register(m,1.60,.802,.512)
        m.box((0,1.05,0),(1.65,.19,1.08),"steel")
        for s in (-1,1):
            m.box((s*.535,2.54,0),(.22,1.14,.61),"steel")
        m.box((0,3.08,0),(1.51,.31,.83),"iron")
        m.box((0,2.81,.01),(.35,.38,.40),"steel")
        m.box((0,2.58,.01),(.68,.13,.54),"copper")
        for s,side in [(-1,"L"),(1,"R")]:
            x = s*.75
            m.bone("Arm"+side,(x,2.0,0))
            m.tube([(x,2.00,0),(x+s*.24,1.86,0),(x+s*.31,1.36,.12)],
                   [.245,.25,.19],"steel",6)
            xx = x+s*.31
            if s == 1:
                m.box((xx,1.10,.13),(.69,.67,.70),"iron")
                m.box((xx,.73,.13),(.75,.15,.77),"copper")
            else:
                for f in (-1,1):
                    m.tube([(xx,1.42,.12),(xx,1.18,.12+f*.19),(xx,1.00,.12+f*.15)],
                           [.15,.105,.067],"iron",5)


def skull(m, y, z):
    # A wide brow, two recessed-looking sockets, cheekbones and a separate jaw.
    m.loft([(0,y-.16,z+.035,.175,.17),(0,y-.02,z,.33,.245),
            (0,y+.19,z-.012,.37,.255),(0,y+.31,z-.05,.24,.20)],"bone",8)
    for s in (-1,1):
        m.plate([(s*.045,y+.102,z+.245),(s*.234,y+.147,z+.222),
                 (s*.242,y+.056,z+.224),(s*.185,y-.016,z+.241),
                 (s*.087,y-.022,z+.251)],"ink",.035,"ink")
    m.plate([(-.053,y-.105,z+.231),(.057,y-.105,z+.231),(0,y-.016,z+.252)],
            "ink",.024,"ink")
    m.box((0,y-.176,z+.142),(.30,.084,.102),"ink")
    m.box((0,y-.246,z+.095),(.32,.073,.20),"bone")
    for x in (-.112,-.038,.038,.112):
        m.box((x,y-.161,z+.201),(.057,.083,.043),"bone")



def bell(m,x,y,z,r):
    m.loft([(x,y,z,r,r),(x,y+r*.16,z,r*1.03,r*1.03),
            (x,y+r*.34,z,r*.80,r*.80),(x,y+r*1.08,z,r*.58,r*.58),
            (x,y+r*1.32,z,r*.26,r*.26)],["copper","steel","copper","copper"],10)
    m.bulb((x,y-.09*r,z),(.23*r,.24*r,.23*r),"iron",6)


def seal(m,x,y,z,r):
    """Face of the iron: the open ring and the pair of inward hooks."""
    path = [(x+r*cos(radians(a)),y+r*sin(radians(a)),z) for a in range(-65,246,31)]
    m.tube(path,[r*.15]*len(path),"copper",4)
    for s in (-1,1):
        m.tube([(x+s*r*.65,y+r*.71,z),(x+s*r*.21,y+r*.23,z),
                (x+s*r*.37,y+r*.08,z)],[r*.13]*3,"copper",4)


def payroll_book(m, hand):
    # The gutter rests across the palm. The top of the writing is the far edge.
    normal = unit(np.array((.36,.80,-.48)))
    across = unit(np.cross(normal,(0,1,0)))
    up = np.cross(across,normal)
    gutter = np.array(hand)+.09*normal
    for side in (-1,1):
        outer = gutter+side*.43*across+.10*normal
        pages = np.array([gutter-.24*up,outer-.24*up,outer+.24*up,gutter+.24*up])
        cover = pages-.064*normal
        m.face(pages,"linen",normal)
        m.face(cover,"coat",-normal)
        for i in range(4):
            j = (i+1)%4
            m.face([pages[i],pages[j],cover[j],cover[i]],"ink",
                   (pages[i]+pages[j])/2-pages.mean(axis=0))
    m.tube([gutter-.25*up,gutter+.25*up],[.029,.029],"coat",6)
    corner = gutter-.43*across+.10*normal-.24*up
    bell(m,corner[0],corner[1]-.13,corner[2],.105)


def nemm(m, sexton):
    m.bone("Body",(0,1.02,0),None)
    legs(m,1.0,.22,False)
    m.bone("Body",(0,1.02,0))
    if sexton:
        m.loft([(0,.65,.02,.45,.24),(0,1.32,0,.31,.21),(0,1.46,0,.37,.22)],
               ["coat","ink"],6)
        m.tube([(0,1.39,0),(0,1.72,.02),(0,2.06,.19)],[.11,.10,.11],"bone")
        for j in range(3):
            y = 1.54+j*.17
            for s in (-1,1):
                rib = [(s*.054,y+.05,-.05),(s*(.31+j*.045),y+.08,.015),
                       (s*(.30+j*.04),y+.055,.16),(s*.09,y-.025,.235)]
                for start,end in zip(rib,rib[1:]):
                    m.tube([start,end],[.044,.043],"bone",5)
        m.bone("Yoke",(0,2.09,-.19))
        m.tube([(-.47,2.03,.02),(-.43,2.59,-.22),(-.42,2.98,-.32),
                (-.91,3.0,-.32)], [.1,.095,.10,.08],"iron",5)
        bell(m,-.90,2.35,-.30,.44)
        m.tube([(-.88,2.40,-.27),(-.79,2.07,-.19),(-.65,1.92,.08)],
               [.039]*3,"linen",5)
    else:
        m.loft([(0,.25,-.06,.65,.42),(0,.39,-.04,.61,.39),(0,1.34,0,.34,.25),
                (0,1.99,0,.55,.30),(0,2.15,.02,.39,.25)],["coat","coat","coat","linen"],8)
        for s in (-1,1):
            m.plate([(s*.13,.30,.308),(s*.24,1.24,.21),(s*.15,1.24,.27),
                     (s*.05,.30,.341)],"linen",.02,"coat")
        m.loft([(0,1.95,0,.50,.30),(0,2.15,-.02,.62,.34),(0,2.28,-.05,.48,.26)],
               ["coat","coat"],8)
    y,z = (2.28,.24) if sexton else (2.45,.13)
    m.bone("Head",(0,y-.24,z))
    first = len(m.points)
    skull(m,y,z)
    if not sexton:
        pitch_part(m,np.array((0,y-.24,z)),READING_PITCH,first)
    for s,side in [(-1,"L"),(1,"R")]:
        x = s*.41
        m.bone("Arm"+side,(x,2.02,.035))
        elbow = (s*.54,1.47,.05)
        hand = (s*.64,1.31,.41)
        if side=="L" and not sexton:
            elbow = (-.55,1.57,.35)
            hand = (-.50,1.76,.70)
        m.tube([(x,2.02,.035),elbow], [.14,.095] if not sexton else [.089,.070],
               "coat" if not sexton else "bone",6)
        m.bone("Wrist"+side,elbow,"Arm"+side)
        m.tube([elbow,hand],[.064,.058],"bone",6)
        m.bulb(hand,(.095,.10,.09),"bone",6)
        if s==-1 and not sexton:
            payroll_book(m,hand)
        first = len(m.points)
        if s==1 and not sexton:
            m.tube([(s*.62,1.38,.32),(s*.64,1.61,.41),(s*.75,2.01,.43)],
                   [.054,.05,.044],"iron",6)
            seal(m,.76,2.15,.43,.185)
        if s==1 and sexton:
            m.bulb((.61,1.63,.41),(.14,.158,.052),"copper",8)
            seal(m,.61,1.63,.469,.10)
        if len(m.points)>first:
            m.points[first:] = np.array(m.points[first:])+[s*.04,-.22,.05]


BUILDERS = {"mantle": (flint,False),"mill": (flint,True),"ledger": (nemm,False),
            "sexton": (nemm,True),"die": (due,False),"balance": (due,True)}


def specimen(key):
    mesh = Mesh()
    builder,variant = BUILDERS[key]
    builder(mesh,variant)
    return mesh
