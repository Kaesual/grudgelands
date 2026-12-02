"""Small indexed surfaces in node units. Y=0 is the tread, including for node art."""
from math import cos, sin, tau

import numpy as np


def unit(v):
    v = np.asarray(v, dtype=float)
    return v / np.linalg.norm(v)


class Surface:
    def __init__(self):
        self.points, self.normals, self.uv, self.weights, self.tris = [], [], [], [], []
        self._indices = {}

    def face(self, points, outward, uv, weights=None, normals=None):
        p = np.asarray(points, dtype=float)
        normal = unit(np.cross(p[1]-p[0], p[2]-p[0]))
        reverse = normal @ outward < 0
        if reverse:
            normal = -normal
        ids = []
        for i, point in enumerate(p):
            skin = weights[i] if weights else {"Foot": 1.}
            n = normal if normals is None else normals[i]
            key = (*point, *n, *uv[i], *skin.items())
            if key not in self._indices:
                self._indices[key] = len(self.points)
                self.points.append(point)
                self.normals.append(n)
                self.uv.append(uv[i])
                self.weights.append(skin)
            ids.append(self._indices[key])
        for j in range(1,len(ids)-1):
            self.tris.append((ids[0], ids[j+1], ids[j]) if reverse else (ids[0], ids[j], ids[j+1]))

    def finish(self):
        for attr in ("points","normals","uv","tris"):
            setattr(self, attr, np.asarray(getattr(self,attr),dtype=int if attr=="tris" else float))
        return self


def mapped(rect, u, v):
    x,y,r,b = rect
    return (x + u*(r-x), y + v*(b-y))


def band(mesh, rings, rect, *, caps=True, smooth=False):
    """Wrap a parallel-transport tube or loft, with a continuous longitudinal unwrap."""
    rings = np.array(rings)
    centers = rings.mean(axis=1)
    count = len(rings[0])
    normals = rings-centers[:,None,:]
    if smooth:
        around = np.roll(rings,-1,axis=1)-np.roll(rings,1,axis=1)
        along = np.gradient(rings,axis=0)
        normal = np.cross(around,along)
        normal *= np.sign((normal*normals).sum(axis=2,keepdims=True))
        normals = normal/np.maximum(np.linalg.norm(normal,axis=2,keepdims=True),1.e-12)
    for k in range(len(rings)-1):
        for i in range(count):
            j = (i+1)%count
            ids = [(k,i),(k,j),(k+1,j),(k+1,i)]
            points = [rings[a,b] for a,b in ids]
            outward = (points[0]+points[1])/2-centers[k]
            uv = [mapped(rect, u/count, v/(len(rings)-1))
                  for u,v in [(i,k),(i+1,k),(i+1,k+1),(i,k+1)]]
            mesh.face(points,outward,uv,normals=[normals[a,b] for a,b in ids] if smooth else None)
    if caps:
        for k, outward in [(0,centers[0]-centers[1]),(-1,centers[-1]-centers[-2])]:
            uv = [mapped(rect,.5+.48*cos(tau*i/count),.5+.48*sin(tau*i/count)) for i in range(count)]
            mesh.face(rings[k],outward,uv)


def tube(mesh, path, radii, rect, sides=8):
    path = np.asarray(path)
    tangent = unit(path[-1]-path[0])
    ref = np.eye(3)[np.argmin(np.abs(tangent))]
    rings = []
    for k,(p,r) in enumerate(zip(path,radii,strict=True)):
        tangent = unit(path[min(k+1,len(path)-1)]-path[max(0,k-1)])
        u = unit(np.cross(ref,tangent))
        v = np.cross(tangent,u)
        ru,rv = (r,r) if np.isscalar(r) else r
        rings.append([p+u*(ru*cos(i*tau/sides))+v*(rv*sin(i*tau/sides)) for i in range(sides)])
    band(mesh,rings,rect)


def block(mesh, center, size, rect, angles=(0,0,0)):
    """Cut timber, cloth stiffeners and other squared parts, with true face normals."""
    x,y,z = np.radians(angles)
    pitch = np.array([[1,0,0],[0,cos(x),-sin(x)],[0,sin(x),cos(x)]])
    yaw = np.array([[cos(y),0,sin(y)],[0,1,0],[-sin(y),0,cos(y)]])
    roll = np.array([[cos(z),-sin(z),0],[sin(z),cos(z),0],[0,0,1]])
    rot = yaw @ roll @ pitch
    for axis, sign in ((0,-1),(0,1),(1,-1),(1,1),(2,-1),(2,1)):
        direction = np.eye(3)[axis]*sign
        side,up = (axis+1)%3,(axis+2)%3
        coords = np.array([direction.copy() for _ in range(4)])
        coords[:,side] = [-1,1,1,-1]
        coords[:,up] = [-1,-1,1,1]
        mesh.face((coords*size/2) @ rot.T+center,rot@direction,
                  [mapped(rect,u,v) for u,v in [(0,1),(1,1),(1,0),(0,0)]])
