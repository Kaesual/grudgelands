"""Bind the approved sculptures in their original coordinates, before fitting to nodes."""
import numpy as np

from breaker_hide import ARM, THIGH, unwrap
from breaker_sculpt import recast
from binding import Binding, Casting, Part
from sculpt import Mesh, bruiser, cantor, gargoyle


class Foundry(Casting):
    """Include standalone lofts (coat, torso) in the draft's cast-piece inventory."""

    def face(self, pts, mat, outward, weights=None):
        start = len(self.tris)
        super().face(pts,mat,outward,weights)
        # Tight spar bends and the coif contain twisted quads. Pick the interior
        # diagonal when possible, and keep the exposed side of each small facet.
        def area(tri):
            a,b,c = (self.points[j] for j in tri)
            return np.cross(b-a,c-a) @ self.normals[tri[0]]
        faces = self.tris[start:]
        if len(pts)==4 and min(map(area,faces)) <= 0:
            i,j,k = faces[0]
            l = faces[1][2]
            alternate = [(i,j,l),(j,k,l)]
            if min(map(area,alternate)) > 0:
                faces = alternate
        self.tris[start:] = [t if area(t)>0 else (t[0],t[2],t[1])
                             for t in faces if abs(area(t))>1e-10]

    def bulb(self, center, *args):
        self.inside_bulb = True
        super().bulb(center, *args)
        self.inside_bulb = False

    def loft(self, rings, *args, **kwargs):
        first = len(self.points)
        Mesh.loft(self, rings, *args, **kwargs)
        if not getattr(self, "inside_bulb", False):
            self.parts.append(Part("loft", slice(first, len(self.points)), np.array(rings)[:, :3]))


class Armature(Binding):
    def __init__(self):
        self.mesh = Foundry()
        self.parents, self.pivots, self.sockets = {}, {}, {}
        self.depth = 0

    def attach(self, label, joint, point, clip):
        self.sockets[label] = (joint, np.array(point), clip)

    def finish(self, height):
        points = np.array(self.mesh.points)
        self.factor = height / np.ptp(points[:, 1])
        # The feet define the turning axis, including under an asymmetric wing.
        self.origin = np.array([0, points[:, 1].min(), 0])
        self.mesh.points = (points - self.origin) * self.factor
        self.sockets = {k: (n, (p-self.pivots[n])*self.factor*10, c)
                        for k, (n,p,c) in self.sockets.items()}
        self.pivots = {n: (p-self.origin)*self.factor for n,p in self.pivots.items()}
        assert {k for w in self.mesh.weights for k in w} == self.parents.keys()
        return self

    def chain(self, part, suffix, names, parent, indices):
        joints = []
        for name, i in zip(names, indices):
            parent = self.joint(name+suffix, parent, part.path[i])
            joints.append(parent)
        return joints

    def bind_arm(self, arm, hand, side, fingers=()):
        upper, lower, palm = self.chain(arm, side, ("Arm","Elbow","Palm"), "Chest", (0,1,-1))
        self.weight(arm,upper,lower,*([lower]*(len(arm.path)-3)),palm)
        if hand:
            self.weight(hand,palm)
        for part in fingers:
            self.weight(part,palm)
        self.attach("Hand "+side, palm, (hand.path[0] if hand else arm.path[-1]), "attack")

    def bind_leg(self, part, foot, side):
        hip, knee = self.chain(part,side,("Leg","Knee"),"Hips",(0,1))
        self.weight(part, hip,knee,knee,knee)
        if foot:
            self.weight(foot,knee)


def latch(warden=0):
    rig = Armature()
    m = rig.mesh
    gargoyle(m, bool(warden), warden or 1)
    parts = iter(m.parts.copy())
    rig.joint("Hips", None, (0,.86,-.03))
    rig.joint("Chest","Hips",(0,.90,-.05))
    rig.weight(next(parts),"Hips")
    rig.weight(next(parts),"Chest")
    for s,side in [(-1,"R"),(1,"L")]:
        if warden:
            rig.bind_leg(next(parts),None,side)
            rig.bind_arm(next(parts),None,side,[next(parts) for _ in range(3)])
        wing = rig.joint("Wing"+side,"Chest",(s*.31,1.26,-.13))
        for _ in range(3):
            rig.weight(next(parts),wing)
        if warden == s:
            arch = next(parts)
            rig.weight(arch,wing)
            rig.attach("Arch tip",wing,arch.path[-1],"seam_send")
    head = rig.joint("Head","Chest",(0,1.22,.19))
    for _ in range(6):
        rig.weight(next(parts),head)
    jaw = rig.joint("Jaw",head,(0,1.28,.35))
    rig.weight(next(parts),jaw)
    rig.attach("Mouth",jaw,(0,1.32,.725),"attack")
    if warden:
        rig.weight(next(parts),"Chest")
    else:
        for side in ("R","L"):
            rig.bind_leg(next(parts),None,side)
            rig.bind_arm(next(parts),None,side,[next(parts) for _ in range(3)])
        # Inside the beak, only this recessed seam samples the torch variant's ember tile.
        m.plate([(-.16,1.303,.687),(0,1.312,.752),(.16,1.303,.687),(0,1.332,.75)],
                "wick",.008,"ink")
        rig.weight(m.parts[-1],jaw)
    assert next(parts,None) is None
    return rig.finish(2.8 if warden else 2.1)


def breaker(collector=False, cast=3):
    rig = Armature()
    m = rig.mesh
    bruiser(m,collector)
    parts = iter(m.parts)
    rig.joint("Hips",None,(0,1.0,0))
    rig.joint("Chest","Hips",(0,1.26,0))
    rig.joint("Head","Chest",(0,2.06,0))
    trunk = next(parts)
    obsolete = [trunk]
    for i in range(trunk.vertices.start,trunk.vertices.stop):
        m.weights[i] = {"Chest" if m.points[i][1] > 1.24 else "Hips":1}
    for s,side in [(-1,"R"),(1,"L")]:
        root = rig.joint("Wing"+side,"Chest",(s*.68,1.94,-.13))
        membranes = [next(parts) for _ in range(8)]
        spar = next(parts)
        wrist = rig.joint("Wrist"+side,root,spar.path[1])
        # The inner edge stays at the shoulder when the articulated wrist
        # whips down. Front and back copies of an edge use the same weights.
        for p in membranes:
            rig.weight(p,wrist)
            for i in range(p.vertices.start,p.vertices.stop):
                x,y,_ = m.points[i]
                if abs(x) < abs(spar.path[0,0])+.15 and y < spar.path[0,1]+.01:
                    m.weights[i] = {root:1}
        rig.weight(spar,root,wrist,wrist,wrist)
        for _ in range(3):
            rib = next(parts)
            inner = abs(rib.path[-1,0]) < abs(spar.path[0,0])+.15
            rig.weight(rib,wrist,root if inner else wrist)
        rig.attach("Wing wrist "+side,wrist,spar.path[1],"gust")
        leg = next(parts)
        rig.bind_leg(leg,next(parts),side)
        pectoral, shoulder = next(parts), next(parts)
        obsolete.extend([pectoral, shoulder])
        rig.weight(pectoral,"Chest")
        rig.weight(shoulder,"Arm"+side)
        arm = next(parts)
        rig.bind_arm(arm,next(parts),side,[next(parts) for _ in range(3)])
        if cast == 3:
            # Only the five quads above the knee are exposed thigh.
            thigh = slice(leg.vertices.start, leg.vertices.start + 5*4)
            unwrap(m, thigh, THIGH, leg.path)
            unwrap(m, arm.vertices, ARM, arm.path)
        rig.weight(next(parts),"Head")
    for _ in range(4):  # Skull, muzzle and the two eye surfaces.
        part = next(parts)
        obsolete.append(part)
        rig.weight(part,"Head")
    guard = next(parts)
    rig.weight(guard,"Hips")
    obsolete.append(guard)
    rig.attach("Mouth","Head",(0,2.16,.43),"attack")
    if collector:
        yard,line,weight = next(parts),next(parts),next(parts)
        rig.weight(yard,"PalmR")
        plumb = rig.joint("Plumb","PalmR",line.path[-1])
        rig.weight(line,"PalmR",plumb)
        rig.weight(weight,plumb)
        rig.attach("Plumb eye","PalmR",line.path[0],"plumb_mark")
        rig.attach("Weight tip",plumb,weight.path[0],"plumb_drop")
    assert next(parts,None) is None
    if cast >= 2:
        recast(rig, obsolete, cast)
    if cast == 3:
        m.uv = np.asarray(m.uv) * .5
    return rig.finish(3.5 if collector else 3)


def voice(matron=False):
    rig = Armature()
    m = rig.mesh
    cantor(m,matron)
    parts = iter(m.parts)
    rig.joint("Hips",None,(0,1.0,-.04))
    rig.joint("Chest","Hips",(0,1.35,0))
    rig.joint("Head","Chest",(0,1.78,.04))
    for s,side in [(-1,"R"),(1,"L")]:
        rig.joint("Hem"+side,"Hips",(s*.23,1.0,-.04))
    # A continuous closed skirt. Blend the two walking knees across the centre fold.
    for p in (next(parts),next(parts)):
        for i in range(p.vertices.start,p.vertices.stop):
            x,y,_ = m.points[i]
            chest = np.clip((y-1.1)/.4,0,1)
            hem = np.clip((1.1-y)/.72,0,1)
            left = np.clip(.5+x/.58,0,1)
            m.weights[i] = {n:w for n,w in (("HemL",hem*left),("HemR",hem*(1-left)),
                            ("Chest",chest),("Hips",max(0,1-hem-chest))) if w > 0}
    for s,side in [(-1,"R"),(1,"L")]:
        for _ in range(2):
            rig.weight(next(parts),"Chest")
        rig.bind_arm(next(parts),next(parts),side)
        for _ in range(4):
            rig.weight(next(parts),"Head")
    for _ in range(6):
        rig.weight(next(parts),"Head")
    rig.attach("Mouth","Head",(0,1.922,.31),"drain")
    rig.attach("Draw hand","PalmL",(.67,1.60,.31),"draw_hold")
    rig.attach("Held target feet","Hips",(0,.03,1.48),"draw_hold")
    if matron:
        for s,side in [(-1,"R"),(1,"L")]:
            stem,mask,eye = next(parts),next(parts),next(parts)
            ruff = rig.joint("Ruff"+side,"Chest",stem.path[0])
            face = rig.joint("Mask"+side,ruff,stem.path[-1])
            rig.weight(stem,ruff,ruff,face)
            rig.weight(mask,face)
            rig.weight(eye,face)
            rig.attach("Echo sight "+side,face,(s*1.02,2.29,.015),"echo_"+side.lower())
            for _ in range(3):
                rig.weight(next(parts),ruff)
    assert next(parts,None) is None
    return rig.finish(2.85 if matron else 2.35)
