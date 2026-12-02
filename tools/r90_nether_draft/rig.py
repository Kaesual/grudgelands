"""Build and independently read the B3D proof with the player-model writer's primitives."""
import math
from pathlib import Path
import struct
import sys

import numpy as np

from sculpt import BONES, specimen

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r33_c3"))
from gen_cloak_model import Chunk, Rig, check_source_winding, find_node, kid, parse

FPS = 18
CLIPS = {"stand": (0, 35), "walk": (36, 59), "attack": (60, 87)}
FRAMES = 88
PACK = struct.pack


def node(name, origin, children):
    head = name.encode("ascii")+b"\0"+PACK("<10f", *origin, 1,1,1, 1,0,0,0)
    return Chunk("NODE", head, children)


def pose(clip, t, joint, rest):
    phase = 2*math.pi*t
    local = rest.copy()
    if clip == "stand":
        angle = math.sin(phase)*[0,2,-4,5,4][joint]
        yaw = math.sin(phase)*[0,1,3,2,3][joint]
    elif clip == "walk":
        angle = math.sin(phase-joint*.84)*[3,10,11,12,6][joint]
        yaw = math.sin(phase-joint*.85)*[5,14,14,11,8][joint]
        if joint==0:
            local[1] += (1-math.cos(phase))*.40
            local[2] += math.sin(phase)*1.20
    else:
        # Haul the neck back slowly, strike on the next two frames, then recover.
        strike = np.interp(t, [0,.33,.43,.54,1], [0,-.64,1,1,0])
        angle = strike*[0,9,26,24,16][joint]
        yaw = strike*[0,-2,-5,-6,-3][joint]
        if joint==0:
            local[2] += strike*1.25
    # Inverted Euler composition for the B3D loader's transposed quaternion.
    a,b = math.radians(-angle)/2, math.radians(-yaw)/2
    return (*local,1,1,1,math.cos(b)*math.cos(a),math.cos(b)*math.sin(a),
            math.sin(b)*math.cos(a),math.sin(b)*math.sin(a))


def export():
    model,pivots = specimen("worm")
    pivots *= 10
    verts = b"".join(PACK("<8f",*(p*10),*n,*uv)
                     for p,n,uv in zip(model.points,model.normals,model.uv))
    triangles = b"".join(PACK("<3i",*tri) for tri in model.tris)
    mesh = Chunk("MESH",PACK("<i",0),[
        Chunk("VRTS",raw=PACK("<3i",1,1,2)+verts), Chunk("TRIS",raw=PACK("<i",0)+triangles)])
    child = []
    for i in reversed(range(len(BONES))):
        rest = pivots[i] if i==0 else pivots[i]-pivots[i-1]
        weights = b"".join(PACK("<if",v,row[BONES[i]]) for v,row in enumerate(model.weights)
                           if BONES[i] in row)
        keys = []
        for clip,(first,last) in CLIPS.items():
            for frame in range(first,last+1):
                keys.append(PACK("<i10f",frame+1,*pose(clip,(frame-first)/(last-first),i,rest)))
        child=[node(BONES[i],rest,[Chunk("BONE",raw=weights),
                                   Chunk("KEYS",raw=PACK("<i",7)+b"".join(keys)),*child])]
    tex = Chunk("TEXS",raw=b"suturemaw.png\0"+PACK("<2i5f",1,2,0,0,1,1,0))
    brush = Chunk("BRUS",raw=PACK("<i",1)+b"Enamel\0"+PACK("<5f3i",1,1,1,1,0,1,0,0))
    anim = Chunk("ANIM",raw=PACK("<iif",0,FRAMES,FPS))
    return Chunk("BB3D",PACK("<i",1),[tex,brush,node("Suturemaw",(0,0,0),[anim,mesh,*child])]).encode()


def readback(data):
    """Use the existing independent B3D reader to check bind, weight and motion."""
    tree=parse(data,0,len(data))
    rig=Rig(tree)
    root=find_node(tree,"Suturemaw")
    assert struct.unpack("<iif",kid(root,"ANIM").raw)==(0,FRAMES,FPS)
    mesh=kid(root,"MESH")
    vs,tr=kid(mesh,"VRTS"),kid(mesh,"TRIS")
    check_source_winding(vs,tr)
    vertices=np.array(list(struct.iter_unpack("<8f",vs.raw[12:])))
    pts=np.column_stack((vertices[:,:3],np.ones(len(vertices))))
    weights=np.zeros((len(BONES),len(pts)))
    for i,name in enumerate(BONES):
        assert rig.parent[name]==(BONES[i-1] if i else "Suturemaw")
        assert sorted(rig.keys[name])==list(range(1,FRAMES+1))
        for index,weight in struct.iter_unpack("<if",kid(rig.chunk[name],"BONE").raw):
            weights[i,index]=weight
    assert np.allclose(weights.sum(axis=0),1) and ((weights>0).sum(axis=0)>1).any()
    def positions(frame):
        posed=np.zeros_like(pts)
        for row,name in zip(weights,BONES):
            matrix=np.array(rig.skin(name,frame+1)).reshape((4,4),order="F")
            posed += (pts@matrix.T)*row[:,None]
        return posed[:,:3]
    assert np.allclose(positions(0),pts[:,:3],atol=1e-5)
    for clip,(start,end) in CLIPS.items():
        home=positions(start)
        travel=max(np.max(np.linalg.norm(positions(f)-home,axis=1)) for f in range(start,end+1))
        assert travel > (.5 if clip=="stand" else 2), (clip,travel)
        assert np.allclose(positions(end),home,atol=1e-5)
    return len(vertices), len(tr.raw[4:])//12, int(((weights>0).sum(axis=0)>1).sum())
