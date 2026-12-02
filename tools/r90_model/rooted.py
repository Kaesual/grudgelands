"""Floor attachment and continuous UVs for the original worm castings."""
from math import cos, pi, sin

import numpy as np

from sculpt import unit

DEPTH = {"worm": .55, "brood": .42}

# Subregions of each existing material swatch, in pixels of a 64px draft tile.
# The current 16px swatches can still be sampled by exactly the same mesh.
HIDE = (2, 2, 61, 38)
DETAIL = (2, 42, 61, 61)


def map_uv(tile, xy, rect):
    x, y, right, bottom = rect
    return ((tile % 4 + (x + .5 + xy[0]*(right-x))/64)/4,
            (tile // 4 + (y + .5 + xy[1]*(bottom-y))/64)/4)


def wrap_loft(mesh, start, sides, sections, rect):
    """Follow the loft's actual sections around its ellipses and across colour courses."""
    end = start + 2*sides + (sections-1)*4*sides
    points = np.asarray(mesh.points[start:end])
    y_values = np.unique(points[:,1])
    assert len(y_values) == sections
    low, high = y_values[[0,-1]]
    for i in range(len(points)):
        uv = np.asarray(mesh.uv[start+i])*4
        col, row = uv.astype(int)
        if i < sides or i >= len(points)-sides:
            x = .5 + .46*sin(2*pi*(i % sides)/sides)
        else:
            course, face = divmod((i-sides)//4, sides)
            ring = points[points[:,1] == y_values[course + int(points[i,1] > y_values[course])]]
            center = (ring.min(axis=0)+ring.max(axis=0))*.5
            # Phase .5 puts the first corner on the positive-X side of +Z.
            rx, rz = np.ptp(ring,axis=0)[[0,2]]
            angle = np.arctan2((points[i,0]-center[0])/rx, (points[i,2]-center[2])/rz)
            corner = (round(angle*sides/(2*pi)-.5)) % sides
            assert corner in (face, (face+1) % sides)
            x = (face + (corner != face))/sides
        mesh.uv[start+i] = map_uv(row*4+col,(x, (high-points[i,1])/(high-low)),rect)


def wrap_tube(mesh, part):
    """Run grain along a claw, with one wrap around its five facets."""
    path = part.path
    length = part.vertices.stop - part.vertices.start
    sides = length // (4*(len(path)-1)+2)
    ref = np.eye(3)[np.argmin(abs(unit(path[-1]-path[0])))]
    for k in range(len(path)-1):
        rings = []
        for j in (k, k+1):
            axis = unit(path[min(j+1,len(path)-1)]-path[max(j-1,0)])
            u = unit(np.cross(ref,axis))
            v = np.cross(axis,u)
            rings.append((axis,u,v))
        for face in range(sides):
            start = part.vertices.start + 4*(k*sides+face)
            for i in range(start,start+4):
                rel = np.asarray(mesh.points[i])-path[k:k+2]
                j = int(abs(rel[1]@rings[1][0]) < abs(rel[0]@rings[0][0]))
                _,u,v = rings[j]
                angle = np.arctan2(rel[j]@v,rel[j]@u)
                corner = round(angle*sides/(2*pi)) % sides
                assert corner in (face, (face+1) % sides)
                uv = mesh.uv[i]
                tile = int(uv[0]*4) + 4*int(uv[1]*4)
                mesh.uv[i] = map_uv(tile,((face+int(corner != face))/sides,1-j),DETAIL)


def unwrap(mesh):
    # Allocate the lower part of each swatch to the small hardware. The top
    # panels align across the old coloured courses to carry one continuous hide.
    for i, uv in enumerate(mesh.uv):
        col, row = (int(v*4) for v in uv)
        xy = tuple((v*4 % 1 - .5/16)*16/15 for v in uv)
        mesh.uv[i] = map_uv(row*4+col, xy, DETAIL)
    wrap_loft(mesh, 0, 10, 11, HIDE)
    for part in mesh.parts:
        if part.kind == "tube":
            wrap_tube(mesh,part)
        if part.kind == "bulb":
            # The maw, the blind socket and each egg have their own wrap.
            wrap_loft(mesh, part.vertices.start, 8, 5,
                      HIDE if part.path[0,2] < 0 else DETAIL)


def attach(mesh, key, offset, factor):
    """Cast seven torn lips into the section where the old body crosses the floor."""
    floor = offset[1] + DEPTH[key]/factor
    # At this height the ordinary worm has a narrow neck. The brood is
    # bedded at its broad haunch, below the rack of eggs.
    body = np.asarray(mesh.points[:mesh.parts[0].vertices.start])
    heights = np.unique(body[:,1])
    rings = [body[body[:,1] == h] for h in heights]
    centers = np.array([(r.max(axis=0)+r.min(axis=0))*.5 for r in rings])
    radii = np.array([np.ptp(r,axis=0)*.5 for r in rings])
    cx, cz = [np.interp(floor, heights, centers[:,i]) for i in (0,2)]
    rx, rz = [np.interp(floor, heights, radii[:,i]) for i in (0,2)]
    mesh.anchor = {"Heel": 1}
    start = len(mesh.points)
    for a, width, height in [(8, .22, .11),(62,.27,.14),(107,.21,.095),(159,.25,.13),
                              (212,.28,.17),(254,.23,.10),(311,.28,.14)]:
        angle = a*pi/180
        def point(t, y, spread):
            return np.array([cx + (rx+spread)*sin(t), floor+y, cz + (rz+spread)*cos(t)])
        # Four-sided splinter. The back is buried in the skin and its foot
        # narrows into the flank even where a lower tread reveals the root.
        l = point(angle-width*1.35, -.066, .092)
        r = point(angle+width*1.25, -.055, .085)
        foot = point(angle+.06, -.23, -.035)
        tip = point(angle-width*.4, height*1.14, -.056)
        ridge = point(angle, .045, .143)
        for face, mat in [([l,foot,ridge],"basalt"),([foot,r,ridge],"basalt"),
                          ([r,tip,ridge],"ash"),([tip,l,ridge],"basalt")]:
            mesh.face(face, mat, [sin(angle),0,cos(angle)])
    for i in range(start,len(mesh.points)):
        u,v = mesh.uv[i]
        tile = int(v*4)*4 + int(u*4)
        mesh.uv[i] = map_uv(tile, ((u*4%1-.5/16)*16/15,(v*4%1-.5/16)*16/15), DETAIL)
