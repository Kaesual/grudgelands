"""Single-buffer rigid B3D writer and a posed mesh read from the resulting bytes."""
from math import cos, radians, sin
from pathlib import Path
from struct import pack, iter_unpack
import sys

import numpy as np
from motion import FPS, pose, ranges
from sculpts import specimen
from primitives import Mesh

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"r33_c3"))
from gen_cloak_model import Chunk, Rig, check_source_winding, find_node, kid, parse, quat_matrix


def scale_figure():
    """The Human's catalogue body and every enabled T6 metal box, with fresh paint."""
    from gen_cloak_model import catalog, face_point, instances, placed, placed_direction, FACES, FACE_NORMAL
    cat,_ = catalog()
    on = set(cat["tiers"]["metal"]["T6"]["on"])
    boxes = [b for b in cat["body"] if b["id"]!="hat"]+[b for b in cat["boxes"] if b["id"] in on]
    m = Mesh()
    for box in boxes:
        part = box["id"]
        mat = {"flare":"steel","spike":"copper","belt":"copper","reinforce":"steel",
               "toe":"steel","panel_f":"linen","panel_b":"coat","boot":"iron","bracer":"steel",
               "arm":"linen","leg":"ink","visor":"steel"}.get(part,"violet")
        for _,mirrored in instances(box):
            for face in FACES:
                points = [np.array(placed(box,mirrored,face_point(box["box"],face,u,v)))/10
                          for u,v in [(0,0),(1,0),(1,1),(0,1)]]
                m.face(points,mat,placed_direction(box,mirrored,FACE_NORMAL[face]))
    m.box((0,1.474,.306),(.34,.041,.009),"ink")
    m.points = np.array(m.points)
    m.points[:,1] -= m.points[:,1].min()
    return m


def node(name,origin,children):
    head = name.encode()+b"\0"+pack("<10f",*origin,1,1,1,1,0,0,0)
    return Chunk("NODE",head,children)


def quaternion(rx,ry,rz):
    # Rz Ry Rx in model space. B3D stores the inverse rotation.
    a,b,c = [radians(v)*.5 for v in (rx,ry,rz)]
    ca,cb,cc = cos(a),cos(b),cos(c)
    sa,sb,sc = sin(a),sin(b),sin(c)
    return (cc*cb*ca+sc*sb*sa, -(cc*cb*sa-sc*sb*ca),
            -(cc*sb*ca+sc*cb*sa), -(sc*cb*ca-cc*sb*sa))


def seat_on_floor(mesh,timeline):
    """Bake the support height into the root, including every facet of a turn."""
    points = np.array(mesh.points)
    local = {j: points[[j in weight for weight in mesh.weights]]-origin
             for j,(origin,parent) in mesh.joints.items()}
    for score in timeline:
        matrices = {}
        lowest = float("inf")
        for name,(origin,parent) in mesh.joints.items():
            rx,ry,rz,dx,dy,dz = score.get(name,(0,)*6)
            matrix = np.array(quat_matrix(*quaternion(rx,ry,rz))).reshape(4,4,order="F")
            matrix[:3,3] = origin+[dx,dy,dz]
            if parent:
                matrix[:3,3] -= mesh.joints[parent][0]
                matrix = matrices[parent]@matrix
            matrices[name] = matrix
            ys = local[name]@matrix[1,:3]+matrix[1,3]
            lowest = min(lowest,ys.min())
        angles = list(score.get("Body",(0,)*6))
        angles[4] -= lowest
        score["Body"] = angles


def export(key):
    m = specimen(key)
    clips = ranges(key)
    timeline = [pose(key,name,(i-start)/(end-start))
                for name,(start,end) in clips.items() for i in range(start,end+1)]
    seat_on_floor(m,timeline)
    verts = b"".join(pack("<8f",*(p*10),*n,*uv) for p,n,uv in zip(m.points,m.normals,m.uv))
    mesh = Chunk("MESH",pack("<i",-1),[
        Chunk("VRTS",raw=pack("<3i",1,1,2)+verts),
        Chunk("TRIS",raw=pack("<i",0)+b"".join(pack("<3i",*t) for t in m.tris))])
    def bone(name):
        origin,parent = m.joints[name]
        local = origin-m.joints[parent][0] if parent else origin
        weights = b"".join(pack("<if",i,w[name]) for i,w in enumerate(m.weights) if name in w)
        frames = []
        for i,poses in enumerate(timeline,1):
            rx,ry,rz,dx,dy,dz = poses.get(name,(0,)*6)
            frames.append(pack("<i10f",i,*((local+[dx,dy,dz])*10),1,1,1,*quaternion(rx,ry,rz)))
        children = [Chunk("BONE",raw=weights),Chunk("KEYS",raw=pack("<i",7)+b"".join(frames))]
        children.extend(bone(j) for j,(_,p) in m.joints.items() if p==name)
        return node(name,local*10,children)
    tex = Chunk("TEXS",raw=b"materials.png\0"+pack("<2i5f",1,2,0,0,1,1,0))
    brush = Chunk("BRUS",raw=pack("<i",1)+b"Surface\0"+pack("<5f3i",1,1,1,1,0,1,0,0))
    anim = Chunk("ANIM",raw=pack("<iif",0,len(timeline),FPS))
    return Chunk("BB3D",pack("<i",1),[tex,brush,node(key,(0,0,0),[anim,mesh,bone("Body")])]).encode()


class ReadModel:
    def __init__(self,key,data):
        tree = parse(data,0,len(data))
        self.rig = Rig(tree)
        mesh = kid(find_node(tree,key),"MESH")
        verts,tris = kid(mesh,"VRTS"),kid(mesh,"TRIS")
        check_source_winding(verts,tris)
        v = np.array(list(iter_unpack("<8f",verts.raw[12:])))
        self.bind = np.column_stack((v[:,:3],np.ones(len(v))))
        self.uv = v[:,6:]
        self.tris = np.array(list(iter_unpack("<3i",tris.raw[4:])))
        self.groups = {}
        clips = ranges(key)
        for name,chunk in self.rig.chunk.items():
            if name==key:
                continue
            rows = list(iter_unpack("<if",kid(chunk,"BONE").raw))
            assert all(weight==1 for _,weight in rows)
            self.groups[name] = [i for i,_ in rows]
            assert sorted(self.rig.keys[name])==list(range(1,max(b for a,b in clips.values())+2))
        assert sorted(i for ids in self.groups.values() for i in ids)==list(range(len(v)))
        assert np.allclose(self.points(0),v[:,:3]/10,atol=1e-5)

    def points(self,frame):
        out = np.empty((len(self.bind),3))
        for name,ids in self.groups.items():
            transform = np.array(self.rig.skin(name,frame+1)).reshape(4,4,order="F")
            out[ids] = (self.bind[ids]@transform.T)[:,:3]/10
        return out
