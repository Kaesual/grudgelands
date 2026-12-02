"""Perspective section through the rock. Coordinates in nodes, integer box boundaries."""
from functools import cached_property
from math import cos, radians, sin
from pathlib import Path
import sys

import numpy as np
from PIL import Image

# Reuse the chosen creature's original quarter plate and its exact foot origin.
sys.path.append(str(Path(__file__).resolve().parents[1] / "r90_nether_draft"))
from plates import cutouts

WIDTH, HEIGHT = 720, 384
LIGHTS = ("neutral", "torch", "lava", "hall")
BRIM, BORDER = 0, 1


def unit(vec):
    return vec / np.linalg.norm(vec)


def screen(width, height):
    y, x = np.mgrid[:height, :width]
    return x + .5, y + .5


def face_uv(p, face):
    """Luanti content_mapblock.cpp, generateCuboidTextureCoords / setupCuboidVertices.

    Origin here is the minimum corner of node (0,0,0). Face IDs follow tiles[].
    A half tread samples half a node's texels within the world-aligned sheet.
    """
    x, y, z = p.transpose(2, 0, 1)
    u = np.select([face == 2, face == 3, face == 4], [z, -z, -x], default=x)
    v = np.select([face == 0, face == 1], [-z, z], default=-y)
    return np.floor(u*16).astype(int), np.floor(v*16).astype(int)


def local_uv(p, face, turn):
    # Inverse of a nodebox's horizontal facedir. The reference repeats every node.
    x, y, z = p.transpose(2, 0, 1)
    local = np.stack((np.select([turn == 1, turn == 2, turn == 3], [-z, -x, z], default=x),
                      y,
                      np.select([turn == 1, turn == 2, turn == 3], [x, -z, -x], default=z)),
                     axis=-1)
    face_map = np.array([[0, 1, 2, 3, 4, 5], [0, 1, 4, 5, 3, 2],
                         [0, 1, 3, 2, 5, 4], [0, 1, 5, 4, 2, 3]])
    return face_uv(local, face_map[turn, face])


def intensity(level):
    # Default gamma-1 LUT in Luanti 5.18.0 src/light.cpp, interpolated between levels.
    t = np.arange(16)/15
    table = np.floor(255*((1.5-.5*t)*t*t + .2*np.exp(-.5*((t-.5)/.2)**2)))/255
    table[0], table[-1] = 0., 1.
    return np.interp(level, np.arange(16), table)


class Scene:
    def __init__(self, hits, face, material, turn, torch, lava):
        self.hits, self.face = hits, face
        self.material, self.turn = material, turn
        self.torch, self.lava = torch, lava
        self.contact = 1.
        self.plate = None

    def lighting(self, p, light):
        if light == "neutral":
            return np.ones(3)
        if light == "hall":
            return intensity(4)*np.array([1., .86, .82])
        if light == "torch":
            dist = np.abs(p-self.torch).sum(axis=-1)
            return intensity(12-dist)[..., None]*[1., .95, .87]
        # A straight lava channel. Distance to its nearest emitting point.
        low, high = self.lava
        dist = np.maximum(np.maximum(low-p, p-high), 0).sum(axis=-1)
        return intensity(13-dist)[..., None]*[1., .64, .39]

    @cached_property
    def world_uv(self):
        return face_uv(self.hits, self.face)

    @cached_property
    def reference_uv(self):
        return local_uv(self.hits, self.face, self.turn)

    def render(self, pair, light):
        rock, border = (np.asarray(sheet) for sheet in pair)
        u, v = self.reference_uv if len(rock) == 16 else self.world_uv
        rgb = np.where((self.material == BORDER)[:, :, None],
                       border[v % len(border), u % len(border)],
                       rock[v % len(rock), u % len(rock)])
        # src/client/mesh.cpp applyFacesShading, +/-Y, +/-X and +/-Z.
        shade = np.take([1., .447213, .670820, .670820, .836660, .836660], self.face)
        rgb = rgb*(shade*self.contact)[:, :, None]*self.lighting(self.hits, light)
        out = Image.fromarray(np.rint(rgb).clip(0, 255).astype('uint8'))
        if self.plate is not None:
            plates, corner, foot = self.plate
            sprite = plates[light == "lava"]
            # Entity lighting is sampled once on the body. Lava hue is in the lava plate.
            gain = self.lighting(foot+[0, .7, 0], light)
            if light == "lava":
                gain = gain[0]
            body = np.asarray(sprite)[:, :, :3] * gain
            out.paste(Image.fromarray(np.rint(body).clip(0, 255).astype('uint8')),
                      corner, sprite.getchannel("A"))
        return out


class Camera:
    def __init__(self, eye, target, fov=65):
        self.eye = np.array(eye)
        forward = unit(np.array(target) - self.eye)
        right = unit(np.cross([0, 1, 0], forward))
        up = np.cross(forward, right)
        x, y = screen(WIDTH, HEIGHT)
        focal = WIDTH / (2*np.tan(radians(fov/2)))
        self.rays = (forward + (x-WIDTH/2)[:, :, None]*right/focal
                     - (y-HEIGHT/2)[:, :, None]*up/focal)
        self.depth = np.full((HEIGHT, WIDTH), np.inf)
        self.face = np.zeros((HEIGHT, WIDTH), dtype=int)
        self.material = np.zeros_like(self.face)
        self.turn = np.zeros_like(self.face)

    def box(self, low, high, material=BRIM, turn=0):
        # Ray/plane intersections include only the outward face visible to the camera.
        for axis, (minus, plus) in enumerate(((3, 2), (1, 0), (5, 4))):
            if self.eye[axis] < low[axis]:
                plane, face = low[axis], minus
            elif self.eye[axis] > high[axis]:
                plane, face = high[axis], plus
            else:
                continue
            with np.errstate(divide="ignore", invalid="ignore"):
                t = (plane-self.eye[axis]) / self.rays[:, :, axis]
                visible = (t > 0) & (t < self.depth)
                for j in range(3):
                    if j != axis:
                        coord = self.eye[j] + t*self.rays[:, :, j]
                        visible &= (coord >= low[j]) & (coord <= high[j])
            self.depth[visible] = t[visible]
            self.face[visible] = face
            self.material[visible] = material
            self.turn[visible] = turn

    def room(self, half, back, ceiling):
        self.box((-half, -1, -16), (half, 0, back))
        self.box((-half, 0, back), (half, ceiling, back+1))
        self.box((-half-1, 0, -16), (-half, ceiling, back))
        self.box((half, 0, -16), (half+1, ceiling, back))
        self.box((-half-1, ceiling, -16), (half+1, ceiling+1, back+1))

    def finish(self, torch, lava):
        assert np.isfinite(self.depth).all(), "camera sees beyond the set"
        hits = self.eye + self.depth[:, :, None]*self.rays
        return Scene(hits, self.face, self.material, self.turn, torch, lava)


def terrace(cam, right, front, base):
    # Each run merges coplanar boxes. At the turn the high quarter is (-X,+Z),
    # exactly the outer stair at facedir 0. The side stairs rise to -X (facedir 3).
    cam.box((-16, base, front+1), (right-1, base+1, 14))
    cam.box((-16, base, front), (right, base+.5, front+1))
    cam.box((-16, base+.5, front+.5), (right-.5, base+1, front+1))
    cam.box((right-1, base, front+1), (right, base+.5, 14), turn=3)
    cam.box((right-1, base+.5, front+1), (right-.5, base+1, 14), turn=3)


def closeup():
    x, y = screen(384, 384)
    # A 48 x 48 texel crop enlarged exactly eight times, with level-matched lights.
    hits = np.stack((4+x/128, np.zeros_like(x), 11-y/128), axis=-1)
    zeros = np.zeros(x.shape, dtype=int)
    return Scene(hits, zeros, zeros, zeros, (4.5, .5, 10), ((4, 0, 7), (4, 0, 11)))


def cast_plate():
    angle, tilt = radians(33), radians(8)
    toward = np.array([sin(angle)*cos(tilt), sin(tilt), cos(angle)*cos(tilt)])
    right = np.array([cos(angle), 0, -sin(angle)])
    up = np.cross(toward, right)
    foot = np.array([6., 0., 7.])
    scale, anchor = 153, np.array([WIDTH//2, 312])
    x, y = screen(WIDTH, HEIGHT)
    plane = foot + ((x-anchor[0])[:, :, None]*right-(y-anchor[1])[:, :, None]*up)/scale
    hits = plane - (plane[:, :, 1]/toward[1])[:, :, None]*toward
    zeros = np.zeros((HEIGHT, WIDTH), dtype=int)
    scene = Scene(hits, zeros, zeros, zeros, (7.5, 1, 7.5), ((3, 0, 6), (7, 0, 6)))
    dx, dz = hits[:, :, 0]-foot[0], hits[:, :, 2]-foot[2]
    scene.contact = 1-.36*np.exp(-(dx/.57)**2-((dz+.18)/.87)**2)
    plates, low = cutouts("worm", 33, scale)
    scene.plate = plates, tuple((anchor+low).astype(int)), foot
    return scene


def scenes():
    # The wide wall and the grazing floor exceed the largest tile in both directions.
    cam = Camera((1.8, 4.3, -9.7), (0, 6.2, 20))
    cam.room(20, 20, 14)
    yield "wall", cam.finish((-.5, 6, 19.5), ((-18, .5, 19), (10, .5, 19)))

    cam = Camera((1.5, 2.4, -7.4), (-1, .1, 6.3), 74)
    cam.room(21, 25, 9)
    yield "floor", cam.finish((.8, .6, -1.3), ((-6, .2, -10), (-6, .2, 22)))

    cam = Camera((5.2, 2.9, -4.2), (.0, 1.1, 2.3), 66)
    cam.room(16, 14, 9)
    for i in range(3):
        terrace(cam, 3-2*i, 2*i, i)
    # A short slab outcrop butts onto the low tread of the first terrace.
    cam.box((1, 0, -1), (2, .5, 0))
    yield "steps", cam.finish((1.5, 1.6, -.8), ((4, .25, -2), (4, .25, 12)))

    cam = Camera((4, 1.8, -4), (0, 4.1, 3.5), 70)
    cam.room(16, 8, 7)
    cam.box((-16, 5, -16), (16, 7, 9), BORDER)
    cam.box((-16, 4, 3), (2, 5, 9), BORDER)
    yield "roof", cam.finish((1.5, 3.6, 2.5), ((-8, .5, 7.5), (5, .5, 7.5)))

    yield "cast", cast_plate()
    yield "close", closeup()
