"""B3D export and independent, loader-convention readback in engine frames."""
from itertools import pairwise
from math import cos, radians, sin
import struct

import numpy as np

from choreography import FPS, JointPose
from gen_cloak_model import Chunk, check_source_winding, find_node, kid, parse
from mesh_bounds import B3D, local_matrix
from rig import node

IDENTITY = JointPose()
# The pick camera views the +Z face with +X on screen right. Irrlicht looks left-handed.
TO_ENGINE = np.array([-1., 1., 1.])


def quaternion(angles):
    """B3D reads the transpose of the quaternion's rotation matrix."""
    x,y,z = (radians(a)*.5 for a in angles)
    cx,cy,cz = cos(x),cos(y),cos(z)
    sx,sy,sz = sin(x),sin(y),sin(z)
    return (cx*cy*cz + sx*sy*sz, -sx*cy*cz + cx*sy*sz,
            -cx*sy*cz - sx*cy*sz, -cx*cy*sz + sx*sy*cz)


def joint_key(binding, name, pose):
    parent = binding.parents[name]
    rest = binding.pivots[name] - (binding.pivots[parent] if parent else 0)
    spec = pose.get(name, IDENTITY)
    pos = (rest + np.asarray(spec.shift)*binding.factor)*10
    return np.array([*pos, *([spec.scale]*3), *quaternion(spec.rot)])


def weights_by_joint(mesh, names):
    rows = {n: [] for n in names}
    for i, skin in enumerate(mesh.weights):
        for name, weight in skin.items():
            rows[name].append((i,weight))
    return rows


def interpolate(a, b, t):
    keys = a*(1-t) + b*t
    # Match signs before normalizing interpolated quaternions.
    opposite = (a[:,6:]*b[:,6:]).sum(axis=1) < 0
    keys[opposite,6:] -= 2*t*b[opposite,6:]
    keys[:,6:] /= np.linalg.norm(keys[:,6:],axis=1)[:,None]
    return keys


def frames(binding, clips, weights):
    names = list(binding.parents)
    mesh = binding.mesh
    local_points = {}
    for name, rows in weights.items():
        ids, factors = zip(*rows)
        local = (mesh.points[list(ids)] - binding.pivots[name])*10
        local_points[name] = np.array(ids), np.array(factors)[:,None], local

    def ground(keys, support):
        matrices = {}
        points = np.zeros_like(mesh.points)
        for name, key in zip(names, keys):
            m = np.array(local_matrix(key[:3], key[3:6], key[6:])).reshape((4,4),order="F")
            parent = binding.parents[name]
            matrices[name] = m = matrices[parent] @ m if parent else m
            ids, mix, local = local_points[name]
            points[ids] += (local @ m[:3,:3].T + m[:3,3])*mix
        keys[0,1] -= np.min(points[support,1])

    result = []
    for clip in clips:
        support = (np.concatenate([local_points[n][0] for n in clip.ground_bones])
                   if clip.ground_bones else slice(None))
        authored = [(f, np.array([joint_key(binding,n,pose) for n in names])) for f,pose in clip.keys]
        for (a,start), (b,end) in pairwise(authored):
            for frame in range(a, b + (b == clip.length-1)):
                keys = interpolate(start,end,(frame-a)/(b-a))
                if not binding.depth:
                    ground(keys, support)
                result.append(keys)
    return np.array(result)


def compact(track):
    """Store both ends of a hold; drop its identical interior samples."""
    prev = None
    last = len(track)-1
    for i, key in enumerate(track):
        raw = struct.pack("<10f", *key)
        if prev != raw or i == last or raw != struct.pack("<10f", *track[i+1]):
            yield struct.pack("<i",i+1) + raw
        prev = raw


def export(stem, binding, clips):
    mesh = binding.mesh
    weights = weights_by_joint(mesh,binding.parents)
    motion = frames(binding,clips,weights)
    # Reflect the sculpt and its transforms together. S R S negates the Y/Z
    # quaternion components. Reverse triangle order to keep exterior faces.
    motion[:,:,[0,8,9]] *= -1
    def branch(name):
        rest = joint_key(binding,name,{})[:3] * TO_ENGINE
        keys = motion[:,list(binding.parents).index(name)]
        return node(name, rest, [
            Chunk("BONE",raw=b"".join(struct.pack("<if",*w) for w in weights[name])),
            Chunk("KEYS",raw=struct.pack("<i",7) + b"".join(compact(keys))),
            *(branch(n) for n,p in binding.parents.items() if p == name)])

    verts = np.column_stack((mesh.points*10*TO_ENGINE, mesh.normals*TO_ENGINE, mesh.uv)).astype("<f4")
    tris = np.array(mesh.tris,dtype="<i4")[:,[0,2,1]]
    surface = Chunk("MESH",struct.pack("<i",0),[
        Chunk("VRTS",raw=struct.pack("<3i",1,1,2)+verts.tobytes()),
        Chunk("TRIS",raw=struct.pack("<i",0)+tris.tobytes())])
    tex = Chunk("TEXS",raw=(stem+".png").encode()+b"\0"+struct.pack("<2i5f",1,2,0,0,1,1,0))
    brush = Chunk("BRUS",raw=struct.pack("<i",1)+b"Enamel\0"+struct.pack("<5f3i",1,1,1,1,0,1,0,0))
    anim = Chunk("ANIM",raw=struct.pack("<iif",0,len(motion),FPS))
    return Chunk("BB3D",struct.pack("<i",1),[tex,brush,node(stem,(0,0,0),
                 [anim,surface,branch(next(iter(binding.parents)))])]).encode()


class Readback:
    """Read both the surface and the skinned positions from the shipped bytes."""
    def __init__(self, data, stem, clips):
        self.rig = B3D(data).load()
        tree, = parse(data,0,len(data))
        root = find_node([tree],stem)
        num_frames = sum(c.length for c in clips)
        assert struct.unpack("<iif",kid(root,"ANIM").raw) == (0,num_frames,FPS)
        assert kid(tree,"TEXS").raw.split(b"\0",1)[0] == (stem+".png").encode()
        mesh = kid(root,"MESH")
        vs, tr = kid(mesh,"VRTS"), kid(mesh,"TRIS")
        check_source_winding(vs,tr)
        self.tris = np.frombuffer(tr.raw[4:],"<i4").reshape((-1,3))
        verts = np.frombuffer(vs.raw[12:],"<f4").reshape((-1,8))
        self.normals = verts[:,3:6]
        self.uv = verts[:,6:]
        assert ((self.uv >= 0) & (self.uv < 1)).all()
        self.weighted = []
        total = np.zeros(len(verts))
        self.names = []
        for i,j in enumerate(self.rig.joints):
            if not j.weights:
                continue
            for channel in (j.pos,j.rot,j.scl):
                times = [t for t,_ in channel]
                assert times == sorted(set(times)) and (times[0],times[-1]) == (0,num_frames-1)
            ids,w = zip(*j.weights)
            ids,w = np.array(ids), np.array(w)
            assert (w>0).all() and (w<=1).all()
            total[ids] += w
            self.weighted.append((i,ids,w[:,None],verts[ids,:3]))
        assert np.allclose(total,1)
        # Retain joint names in the same depth-first order as mesh_bounds.
        def visit(n):
            self.names.append(n.head.split(b"\0",1)[0].decode())
            for child in n.kids:
                if child.tag == "NODE":
                    visit(child)
        visit(root)
        self.count = len(verts)

    def pose(self, frame):
        at = self.rig.globals(frame)
        points = np.zeros((self.count,3))
        for i,ids,w,local in self.weighted:
            m = np.reshape(at[i], (4,4),order="F") @ np.reshape(self.rig.bind_inv[i],(4,4),order="F")
            points[ids] += (local @ m[:3,:3].T + m[:3,3])*w
        return points / 10

    def joint_point(self, name, frame, offset=(0,0,0)):
        m = np.reshape(self.rig.globals(frame)[self.names.index(name)],(4,4),order="F")
        return (m[:3,:3] @ offset + m[:3,3]) / 10
