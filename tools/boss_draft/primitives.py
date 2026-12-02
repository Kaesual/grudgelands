"""Rigid joint geometry in nodes. +Y is up and +Z is forward.
Faceted primitives adapted from the Round 90 draft, commit 39605f85.
"""
from math import cos, pi, sin
import numpy as np
from materials import TILES

def unit(vector):
    return vector / np.linalg.norm(vector)


class Mesh:
    def __init__(self):
        self.points, self.normals, self.uv, self.weights, self.tris = [], [], [], [], []
        self.joints = {}
        self.anchor = {"Body": 1.0}

    def bone(self, name, origin, parent="Body"):
        if name not in self.joints:
            self.joints[name] = (np.array(origin, dtype=float), parent)
        self.anchor = {name: 1.0}

    def box(self, center, size, mat, bevel=.12):
        """An octagonal footprint with flat faces and clipped vertical edges."""
        x,y,z = center
        w,h,d = np.array(size)/2
        corner = min(w,d)*bevel
        loop = [(w,d-corner),(w-corner,d),(-w+corner,d),(-w,d-corner),
                (-w,-d+corner),(-w+corner,-d),(w-corner,-d),(w,-d+corner)]
        bottom = np.array([(x+a,y-h,z+b) for a,b in loop])
        top = bottom + (0,2*h,0)
        self.face(top, mat, (0,1,0))
        self.face(bottom, mat, (0,-1,0))
        for i in range(8):
            j = (i+1)%8
            self.face([top[i],top[j],bottom[j],bottom[i]], mat,
                      (bottom[i]+bottom[j])/2-(x,y-h,z))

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
        directions = np.diff(path,axis=0)
        directions /= np.linalg.norm(directions,axis=1)[:,None]
        ref = np.eye(3)[np.argmin(np.abs(directions).max(axis=0))]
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
