"""Faceted maquettes in nodes. +Y is up and +Z is the creature's face."""
from math import cos, pi, sin
import numpy as np
from PIL import Image, ImageDraw

from creditors import BOSS_MODELS


# A 64 x 64 hand-patterned pixel sheet. Each 16px tile has a material and grain.
SWATCHES = {
    "basalt": ("443340", "352b38", "53404d"), "slag": ("875458", "75474e", "9c6462"),
    "iron": ("575064", "474554", "706270"), "rim": ("ba8157", "9d6548", "d09968"),
    "brass": ("d79845", "ae7436", "efb75f"), "ember": ("ef642e", "d54b29", "ff9942"),
    "wick": ("ffe69a", "efbc63", "fff2b4"), "venom": ("c0d94e", "9bb544", "dfeb7a"),
    "plum": ("714663", "603b58", "875274"), "veil": ("423349", "342c40", "574259"),
    "ivory": ("d9baa1", "c2a089", "ead4ad"), "clay": ("ac6a60", "925855", "c28170"),
    "ash": ("77727c", "615d6a", "8d8790"), "blue": ("586976", "475966", "71838b"),
    "ink": ("272332", "201d29", "352d3b"), "sulphur": ("a4933d", "8a7934", "beb051"),
}
TILES = list(SWATCHES)


def paint():
    image = Image.new("RGB", (64, 64))
    d = ImageDraw.Draw(image)
    for i, (base, dark, light) in enumerate(SWATCHES.values()):
        x, y = i % 4 * 16, i // 4 * 16
        d.rectangle((x, y, x+15, y+15), fill="#"+base)
        # Sparse chips in cast metal, longer selvedge marks on cloth.
        for a, b, length in [(2, 3, 3), (11, 6, 2), (6, 12, 3), (14, 14, 1)]:
            d.line((x+a, y+b, x+min(15, a+length), y+b), fill="#"+dark)
            d.point((x+a, y+b-1), fill="#"+light)
        if TILES[i] in ("veil", "plum", "blue"):
            d.line((x+1, y+1, x+1, y+14), fill="#"+light)
        elif TILES[i] in ("ember", "venom", "wick"):
            d.line((x+3, y+5, x+7, y+5), fill="#"+light)
            d.line((x+7, y+4, x+10, y+4), fill="#"+light)
    return image


def unit(vector):
    return vector / np.linalg.norm(vector)


class Mesh:
    def __init__(self):
        self.points, self.normals, self.uv, self.weights, self.tris = [], [], [], [], []
        self.anchor = {"body": 1.0}

    def face(self, pts, mat, outward, weights=None):
        pts = np.array(pts, dtype=float)
        normal = unit(np.cross(pts[1]-pts[0], pts[2]-pts[0]))
        weights = weights or [self.anchor] * len(pts)
        if normal @ outward < 0:
            pts, weights, normal = pts[::-1], weights[::-1], -normal
        tile = TILES.index(mat)
        corners = [(0, 1), (0, 0), (1, 0), (1, 1)]
        if len(pts) > 4:
            corners = [(.5+.49*cos(i*2*pi/len(pts)), .5+.49*sin(i*2*pi/len(pts)))
                       for i in range(len(pts))]
        start = len(self.points)
        for p, (u, v), skin in zip(pts, corners, weights):
            self.points.append(p)
            self.normals.append(normal)
            self.uv.append(((tile % 4 + (.5+15*u)/16)/4, (tile//4 + (.5+15*v)/16)/4))
            self.weights.append(skin)
        self.tris.extend((start, start+i, start+i+1) for i in range(1, len(pts)-1))

    def loft(self, rings, mat, sides=8, phase=.5, skins=None):
        """Horizontal elliptic sections. A material list paints successive courses."""
        centers = [np.array(r[:3]) for r in rings]
        loops = []
        for (x, y, z, rx, rz) in rings:
            loops.append([np.array([x+rx*sin(2*pi*(i+phase)/sides), y,
                                    z+rz*cos(2*pi*(i+phase)/sides)]) for i in range(sides)])
        skins = skins or [self.anchor]*len(loops)
        self.face(loops[0], mat if isinstance(mat, str) else mat[0], (0,-1,0), [skins[0]]*sides)
        for k in range(len(loops)-1):
            color = mat if isinstance(mat, str) else mat[k]
            for i in range(sides):
                j = (i+1) % sides
                pts = [loops[k][i], loops[k][j], loops[k+1][j], loops[k+1][i]]
                direction = (pts[0]+pts[1])/2-centers[k]
                self.face(pts, color, direction, [skins[k],skins[k],skins[k+1],skins[k+1]])
        self.face(loops[-1], mat if isinstance(mat, str) else mat[-1], (0,1,0), [skins[-1]]*sides)

    def bulb(self, center, size, mat, sides=8):
        x,y,z = center
        a,b,c = size
        self.loft([(x,y+b*h,z,a*r,c*r) for h,r in
                   [(-1,.39),(-.57,.88),(.13,1),(.67,.82),(1,.42)]], mat, sides)

    def tube(self, path, radii, mat, sides=5):
        """Transport a cross section along a claw, wing spar, limb or folded braid."""
        path = np.array(path, dtype=float)
        rings = []
        direction = unit(path[-1] - path[0])
        ref = np.eye(3)[np.argmin(np.abs(direction))]
        for k, (p, radius) in enumerate(zip(path, radii)):
            tangent = unit(path[min(k+1,len(path)-1)]-path[max(0,k-1)])
            u = unit(np.cross(ref, tangent))
            v = np.cross(tangent, u)
            rings.append([p+radius*(u*cos(i*2*pi/sides)+v*sin(i*2*pi/sides)) for i in range(sides)])
        colors = [mat]*(len(path)-1) if isinstance(mat, str) else mat
        for k, color in enumerate(colors):
            for i in range(sides):
                j = (i+1)%sides
                pts = [rings[k][i], rings[k][j], rings[k+1][j], rings[k+1][i]]
                self.face(pts, color, (pts[0]+pts[1])/2-path[k])
        self.face(rings[0], colors[0], path[0]-path[1])
        self.face(rings[-1], colors[-1], path[-1]-path[-2])

    def plate(self, outline, mat, thick=.07, edge="rim"):
        """A shaped plate in elevation with a distinct forged edge."""
        front = np.array(outline, dtype=float)
        back = front - [0,0,thick]
        center = front.mean(axis=0)
        self.face(front, mat, (0,0,1))
        self.face(back, mat, (0,0,-1))
        for i in range(len(front)):
            j = (i+1)%len(front)
            self.face([front[i],front[j],back[j],back[i]],edge,(front[i]+front[j])/2-center)

    def fitted(self, height):
        pts = np.array(self.points)
        low = pts.min(axis=0)
        high = pts.max(axis=0)
        offset = np.array([(low[0]+high[0])/2, low[1], (low[2]+high[2])/2])
        factor = height/(high[1]-low[1])
        self.points = (pts-offset)*factor
        return offset, factor


# Worm geometry is bound in sculpt space, before conversion to ten model units per node.
PIVOTS = [(0,.19,-.94), (0,.28,-.40), (.05,.47,-.05), (.10,.81,.01), (.09,1.12,.10)]
BONES = ["Heel", "Haunch", "Gullet", "Neck", "Crown"]


def worm(m, brood=False):
    spine = [(0,.03,-.79,.25,.51), (0,.15,-.63,.37,.71), (0,.27,-.48,.46,.69),
             (.02,.39,-.23,.40,.56), (.05,.52,-.10,.30,.36), (.08,.64,-.03,.33,.31),
             (.10,.78,.00,.30,.28), (.11,.89,.02,.29,.27), (.10,1.02,.05,.30,.26),
             (.09,1.13,.10,.32,.29), (.08,1.24,.14,.26,.25)]
    joints = [0,0,.5,1,1.65,2,2.5,3,3.5,4,4]
    skins = []
    for value in joints:
        i = int(value)
        skins.append({BONES[i]:1.0} if value==i else {BONES[i]:1-(value-i), BONES[i+1]:value-i})
    m.loft(spine, ["basalt","slag","iron","ember","basalt","slag","rim","basalt","iron","rim"], 10, skins=skins)
    # Chitin blades sweep back from the two flanks. The throat is a forward-facing socket.
    for j, row in enumerate(spine[2:9:2]):
        x,y,z,rx,rz = row
        m.anchor = skins[2+j*2]
        for s in (-1,1):
            m.tube([(x+s*rx*.8,y,z), (x+s*rx*1.28,y+.06,z-.10),
                    (x+s*rx*1.48,y+.15,z-.22)], [.09,.067,.009], ["rim","ivory"])
    m.anchor = {BONES[-1]:1}
    m.bulb((.08,1.25,.23),(.37,.29,.36),"slag")
    m.bulb((.08,1.26,.51),(.24,.21,.085),"ink")
    # Two banks of venom under the lip leave a deep, dark hole between them.
    for s in (-1,1):
        m.tube([(.08+s*.17,1.29,.555),(.08+s*.14,1.18,.568),(.08+s*.07,1.15,.570)],
               [.032,.046,.020],"venom",5)
    for i in range(6):
        a = i*pi/3
        dx,dy = sin(a),cos(a)
        m.tube([(.08+.28*dx,1.26+.25*dy,.36),(.08+.33*dx,1.26+.29*dy,.53),
                (.08+.22*dx,1.26+.20*dy,.78)], [.113,.079,.009],["rim","ivory"])
    if brood:
        # A staggered bank of translucent egg lanterns cradled in hooked ribs.
        for j, (z, h) in enumerate([(-.32,.76),(-.70,.88),(-1.06,.77)]):
            m.anchor = {BONES[0]:1}
            for s in (-1,1):
                m.bulb((s*.43,h,z),(.24,.35,.25),"venom")
                m.tube([(s*.29,.26,z+.07),(s*.68,h-.12,z+.05),
                        (s*.67,h+.18,z+.04),(s*.48,h+.38,z+.02)],
                       [.16,.13,.085,.018],["basalt","slag","ivory"])
        m.tube([(0,.35,-1.0),(0,.83,-1.26),(0,1.34,-1.30),(0,1.7,-1.13)],
               [.23,.18,.13,.025],["slag","basalt","wick"])


def eye(m, x,y,z, side, color="wick", width=.13):
    m.plate([(x-side*width,y-.013,z),(x+side*width*.8,y+.064,z-.024),
             (x+side*width,y+.105,z-.031),(x-side*width,y+.05,z)],color,.015,color)


# Sculpt-space joint centres for checking Latchstone's silhouette through the pounce.
# Torso lift/advance, knee, hock, foot, elbow, wrist. Phase zero is the pick-page pose.
LATCH_POSES = [
    ((0, 0),     (.36,.48,.015), (.31,.20,-.26), (.36,.10,.065), (.67,.81,.34), (.64,.23,.50)),
    ((.30,.06),  (.36,.67,.03),  (.32,.38,-.34), (.36,.30,-.10), (.70,1.17,.52), (.70,.84,.86)),
    ((-.08,.11), (.38,.44,.06),  (.33,.19,-.27), (.37,.10,.09),  (.72,.68,.53), (.66,.23,.69)),
    ((.13,.02),  (.37,.62,.04),  (.34,.30,-.31), (.37,.10,.09),  (.67,.99,.42), (.70,.88,.83)),
]


def gargoyle(m, warden=False, mirror=1, phase=0):
    start = len(m.points)
    # A crouched sluice spout. Feet, knees and the folded wings make three pointed arches.
    m.bulb((0,.82,-.10),(.48,.44,.43),"iron")
    m.bulb((0,1.12,.00),(.52,.44,.36),"ash")
    for s in (-1,1):
        pl = lambda path: [(s*x,y,z) for x,y,z in path]
        if warden:
            m.tube(pl([(.32,.87,-.12),(.54,.47,.26),(.40,.19,-.19),(.51,.10,.21)]),
                   [.23,.22,.14,.15],"iron")
            m.tube(pl([(.36,1.24,.09),(.67,.80,.21),(.61,.23,.37)]),[.23,.18,.13],"ash")
            for x in (.47,.63,.75):
                m.tube(pl([(x,.23,.34),(x,.11,.51),(x,.055,.67)]),[.077,.067,.012],["rim","ivory"])
        a=(.31,1.26,-.13)
        peak=(.83,2.27,-.34)
        end=(.89,.34,-.44)
        wing=[a,peak,(1.04,1.15,-.55),end,(.59,.62,-.35)]
        m.plate(pl(wing),"iron",.18,"ash")
        m.tube(pl([a,peak,(.92,1.67,-.46),end]),[.115,.08,.07,.028],"ash")
        m.tube(pl([(.51,.73,-.27),(.71,1.36,-.32),peak]),[.045,.047,.02],"rim")
        if warden and s==mirror:
            m.tube(pl([(.46,1.36,-.35),(.79,2.09,-.39),(.49,2.52,-.32),
                       (.08,2.64,-.25)]),[.18,.16,.11,.06],["iron","rim","ivory"])
    m.bulb((0,1.39,.30),(.32,.32,.40),"ash",6)
    for s in (-1,1):
        m.tube([(s*.19,1.57,.27),(s*.36,1.84,.13),(s*.33,2.02,.08)],[.115,.075,.012],"iron")
        eye(m,s*.17,1.46,.60,s,"ember",.13)
    m.plate([(-.26,1.42,.57),(0,1.35,.88),(.26,1.42,.57),(0,1.57,.59)],"rim",.11,"basalt")
    m.bulb((0,1.24,.51),(.23,.085,.24),"basalt",6)
    if warden:
        m.bulb((0,1.00,.34),(.18,.22,.055),"wick" if mirror==1 else "ember")
        return

    # The hind feet tuck under the hips. Weight-bearing wrists and all three
    # talons stay forward of the knee even when the shoulders drop at landing.
    k = int(phase) % len(LATCH_POSES)
    blend = phase % 1
    body, knee, hock, foot, elbow, wrist = [
        (1-blend)*np.array(a) + blend*np.array(b)
        for a,b in zip(LATCH_POSES[k], LATCH_POSES[(k+1)%len(LATCH_POSES)])]
    lift, advance = body
    shift = np.array([0, lift, advance])
    m.points[start:] = [p+shift for p in m.points[start:]]
    for side in (-1,1):
        reflect = np.array([side,1,1])
        hip = np.array([.245,.87,-.028])+shift
        shoulder = np.array([.39,1.24,.12])+shift
        m.tube([reflect*p for p in (hip,knee,hock,foot)], [.23,.20,.13,.14], "iron")
        m.tube([reflect*p for p in (shoulder,elbow,wrist)], [.23,.18,.13], "ash")
        for dx in (-.105,0,.105):
            claw = [wrist+[dx*.63,-.012,.015], wrist+[dx,-.12,.15],
                    wrist+[dx*1.22,-.175,.30]]
            m.tube([reflect*p for p in claw], [.077,.067,.012], ["rim","ivory"])



def vane(m, s, broad):
    # Scallops are separate triangular membrane bays, with the spars proud of the skin.
    fan=[(.68,1.94,-.13),(1.17,2.76,-.23),(2.00,2.95,-.32),
         (2.72,2.02,-.66),(2.18,2.14,-.55),(2.01,1.59,-.66),
         (1.75,1.83,-.44),(1.45,1.37,-.51),(1.20,1.66,-.29),(.8,1.42,-.23)]
    def point(p):
        x,y,z = p
        return (s*(x if broad else .59+(x-.59)*.46), y if broad else y*.92,
                z if broad else z-(x-.59)*.49)
    hub = point(fan[1])
    for j in range(2,len(fan)):
        nxt=(j+1)%len(fan)
        m.plate([hub,point(fan[j]),point(fan[nxt])],"clay" if j%3==0 else "plum",.05,"slag")
    m.tube([point(fan[i]) for i in (0,1,2,3)],[.16,.13,.095,.015],["slag","rim","ivory"])
    for j in (5,7,9):
        m.tube([hub,point(fan[j])],[.07,.018],"rim")


def bruiser(m, collector=False):
    m.loft([(0,.85,-.06,.39,.29),(0,1.24,-.05,.43,.33),(0,1.64,.01,.72,.38),
            (0,1.94,.04,.78,.39),(0,2.08,.02,.40,.27)],["basalt","slag","clay","slag"])
    for s in (-1,1):
        vane(m,s,collector or s==-1)
        m.tube([(s*.26,1.00,0),(s*.39,.65,.12),(s*.37,.31,-.10),
                (s*.47,.13,.09)],[.24,.205,.15,.16],["slag","iron","basalt"])
        m.bulb((s*.47,.14,.16),(.23,.14,.33),"basalt")
        m.bulb((s*.40,1.84,.28),(.35,.22,.16),"clay")
        m.bulb((s*.74,1.94,0),(.34,.32,.36),"slag")
        m.tube([(s*.76,1.92,.01),(s*.99,1.54,.07),(s*1.04,1.27,.24),(s*.99,1.05,.36)],
               [.27,.20,.235,.16],["clay","iron","slag"])
        m.bulb((s*.99,1.00,.36),(.19,.22,.17),"basalt")
        for dx in (-.10,.04,.15):
            m.tube([(s*(.99+dx),.98,.42),(s*(.99+dx),.83,.51),
                    (s*(.96+dx),.76,.55)],[.062,.047,.014],["slag","ivory"])
        m.tube([(s*.15,2.34,.05),(s*.40,2.50,-.05),(s*.50,2.76,-.12),
                (s*.45,2.90,-.10)],[.13,.105,.055,.014],["slag","rim","ivory"])
    m.bulb((0,2.28,.09),(.27,.30,.28),"slag")
    m.bulb((0,2.16,.27),(.21,.13,.16),"basalt")
    for s in (-1,1):
        eye(m,s*.115,2.31,.333,s,"wick",.090)
    m.plate([(-.23,1.29,.31),(.23,1.29,.31),(.16,.84,.30),(0,.68,.32),(-.17,.85,.30)],
            "brass",.08)
    if collector:
        m.tube([(-1.0,1.04,.42),(-1.50,1.70,.49),(-1.83,2.16,.52)],
               [.08,.08,.10],"brass")
        m.tube([(-1.83,2.16,.52),(-1.83,.79,.52)],[.038,.038],"wick")
        m.loft([(-1.83,.30,.52,.035,.035),(-1.83,.59,.52,.255,.22),
                (-1.83,.82,.52,.19,.15)],["brass","iron"],6)


def cantor(m, matron=False):
    # The high cloth coif frames a woman's long, ash-pale face. The slits behind
    # her head are sound vanes. The coat closes from chin to floor.
    m.loft([(0,.03,-.07,.54,.32),(0,.29,-.07,.56,.34),(0,.98,-.04,.34,.24),
            (0,1.40,0,.31,.22),(0,1.72,0,.42,.25),(0,1.83,0,.27,.22)],
           ["rim","veil","plum","veil","plum"],10)
    m.plate([(-.17,1.73,.25),(.17,1.73,.25),(.12,.50,.26),(0,.24,.31),(-.12,.50,.26)],
            "plum",.035,"brass")
    for s in (-1,1):
        p=lambda path: [(s*x,y,z) for x,y,z in path]
        # Inner crescent of bare air gives her the profile of a tuning fork.
        m.tube(p([(.16,1.99,-.14),(.48,2.24,-.17),(.53,2.56,-.12),
                  (.39,2.77,-.045),(.37,2.87,.015)]),
               [.135,.125,.095,.051,.011],["basalt","rim","brass","ivory"])
        m.plate(p([(.17,1.79,-.12),(.47,2.23,-.15),(.52,1.89,-.28),(.40,1.54,-.25)]),
                "plum",.07,"rim")
        m.tube(p([(.31,1.75,0),(.54,1.43,.01),(.67,1.46,.26)]),
               [.16,.18,.15],"veil")
        m.bulb((s*.67,1.54,.29),(.085,.146,.07),"ivory",6)
        # A long braid bounds the face and lays against the closed collar.
        for i in range(4):
            m.bulb((s*(.17+.019*(i%2)),1.98-i*.105,.18+i*.014),(.074,.077,.063),"iron",6)
    m.bulb((0,1.99,-.01),(.25,.28,.23),"veil")
    m.loft([(0,1.81,.17,.084,.10),(0,1.99,.16,.170,.16),
            (0,2.13,.14,.172,.16),(0,2.20,.13,.095,.10)],"ivory",8)
    for s in (-1,1):
        eye(m,s*.082,2.015,.298,s,"ink",.062)
    m.plate([(-.068,1.93,.304),(0,1.90,.307),(.068,1.93,.304),(0,1.922,.310)],"plum",.015,"plum")
    m.plate([(-.23,2.11,.20),(0,2.36,.14),(.23,2.11,.20),(0,2.14,.32)],"plum",.13,"brass")
    if matron:
        for s in (-1,1):
            # Two blank masks on their own goosenecks. Their long backs form a ruff.
            m.tube([(s*.24,1.77,-.24),(s*.83,1.92,-.29),(s*1.02,2.26,-.19)],
                   [.16,.12,.08],["veil","brass"])
            m.bulb((s*1.02,2.28,-.14),(.19,.26,.15),"ivory",6)
            m.plate([(s*.87,2.29,.00),(s*1.14,2.31,-.02),(s*1.07,2.36,.00)],
                    "ink",.02,"ink")
            for k in range(3):
                x,y=.64+k*.18,2.69-k*.16
                m.plate([(s*.26,1.68,-.35),(s*x,y,-.40),(s*(x+.18),y-.16,-.41)],
                        "plum" if k%2==0 else "iron",.06,"rim")


def imp(m):
    # A fuse bent under a bloated two-chamber sulphur sac. Empty space below
    # the elbows keeps the runner legible even when the sac is extinguished.
    m.bulb((0,.59,-.06),(.29,.31,.28),"slag")
    m.bulb((0,.91,-.22),(.34,.37,.36),"sulphur")
    m.bulb((0,1.00,-.23),(.29,.28,.31),"venom")
    m.tube([(0,1.12,-.28),(.09,1.39,-.30),(.26,1.48,-.27),(.35,1.43,-.22)],
           [.09,.062,.038,.045],["basalt","rim","wick"])
    m.bulb((0,.93,.24),(.28,.24,.28),"slag",7)
    for s in (-1,1):
        m.tube([(s*.17,.57,0),(s*.32,.35,.12),(s*.27,.15,-.045),(s*.36,.07,.11)],
               [.14,.13,.078,.095],["slag","basalt","rim"])
        m.tube([(s*.24,.76,.08),(s*.51,.55,.13),(s*.49,.27,.39)],
               [.124,.10,.073],"slag")
        m.bulb((s*.49,.24,.40),(.09,.085,.10),"rim")
        m.plate([(s*.16,.98,.30),(s*.70,1.20,.04),(s*.51,.93,.13),(s*.23,.85,.26)],
                "clay",.095,"basalt")
        eye(m,s*.12,.945,.48,s,"wick",.09)
        m.tube([(s*.10,.81,.42),(s*.14,.92,.51)],[.052,.007],"ivory")
    m.tube([(0,.50,-.21),(.18,.29,-.58),(.36,.34,-.79),(.42,.54,-.84)],
           [.115,.083,.050,.013],["slag","rim","ember"])


def player():
    m=Mesh()
    # Original Human study figure after the 4/8/12-pixel limb/head proportions.
    for s in (-1,1):
        m.loft([(s*.108,.0,0,.112,.148),(s*.108,.20,0,.112,.14),
                (s*.108,.63,0,.105,.106)],["iron","blue"],4)
        m.loft([(s*.319,.60,.04,.106,.11),(s*.319,.77,.04,.108,.12),
                (s*.315,1.25,0,.12,.14)],["rim","blue"],4)
        m.bulb((s*.32,1.26,-.01),(.16,.095,.16),"ash",6)
    m.loft([(0,.59,0,.26,.145),(0,.77,0,.26,.15),(0,.83,0,.25,.15),
            (0,1.26,0,.30,.16)],["blue","rim","blue"],4)
    m.bulb((0,1.48,0),(.23,.22,.22),"iron",4)
    m.plate([(-.144,1.50,.15),(.144,1.50,.15),(.13,1.38,.16),(-.13,1.38,.16)],
            "ivory",.03,"ash")
    m.fitted(1.68)
    return m


HEIGHTS = {"worm":1.65,"gargoyle":2.1,"bruiser":3.0,"cantor":2.35,"imp":.95,
           "brood":2.65,"wardens":2.8,"matron":2.85,"collector":3.5,"yokehorn":5.5,
           "candle":6.25,"hollowhand":4.8}


def specimen(key, pose="collect"):
    m = Mesh()
    if key in ("worm","brood"):
        worm(m, key=="brood")
    elif key in ("bruiser","collector"):
        bruiser(m,key=="collector")
    elif key in ("cantor","matron"):
        cantor(m,key=="matron")
    elif key=="wardens":
        for s in (-1,1):
            start=len(m.points)
            gargoyle(m,True,-s)
            m.points[start:]=[p+[1.21*s,0,0] for p in m.points[start:]]
    elif key in BOSS_MODELS:
        BOSS_MODELS[key](m, pose)
    else:
        {"gargoyle":gargoyle,"imp":imp}[key](m)
    if key in BOSS_MODELS and pose!="collect":
        rest = Mesh()
        BOSS_MODELS[key](rest)
        offset, factor = rest.fitted(HEIGHTS[key])
        m.points = (np.asarray(m.points)-offset)*factor
    else:
        offset, factor = m.fitted(HEIGHTS[key])
    return m, (np.array(PIVOTS)-offset)*factor
