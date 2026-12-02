"""Bind the actual picked sculptures. All joint centres here are in sculpt space."""
from dataclasses import dataclass
from math import cos, pi, sin

import numpy as np

from rooted import DEPTH, attach, unwrap
from sculpt import BONES, HEIGHTS, PIVOTS, Mesh, imp, worm


@dataclass
class Part:
    kind: str
    vertices: slice
    path: np.ndarray


class Casting(Mesh):
    """Record the surface ranges of the draft's cast pieces as they are made."""

    def __init__(self):
        super().__init__()
        self.parts = []

    def bulb(self, center, *args):
        first = len(self.points)
        super().bulb(center, *args)
        self.parts.append(Part("bulb", slice(first, len(self.points)), np.array([center])))

    def tube(self, path, *args):
        first = len(self.points)
        super().tube(path, *args)
        self.parts.append(Part("tube", slice(first, len(self.points)), np.array(path)))

    def plate(self, outline, *args):
        first = len(self.points)
        super().plate(outline, *args)
        self.parts.append(Part("plate", slice(first, len(self.points)), np.array(outline)))


class Binding:
    def __init__(self, key):
        self.mesh = Casting()
        self.parents = {}
        self.pivots = {}
        if key == "imp":
            imp(self.mesh)
            self.bind_imp()
        else:
            worm(self.mesh, key == "brood")
            self.bind_worm(key == "brood")
        self.depth = DEPTH.get(key, 0)
        if self.depth:
            # Fit only the picked body. The root lips must not rescale it or its sockets.
            picked = self.mesh.points
            offset, self.factor = self.mesh.fitted(HEIGHTS[key])
            self.mesh.points = picked
            unwrap(self.mesh)
            attach(self.mesh, key, offset, self.factor)
            offset[1] += self.depth / self.factor
            self.mesh.points = (np.asarray(self.mesh.points) - offset) * self.factor
        else:
            offset, self.factor = self.mesh.fitted(HEIGHTS[key])
        self.pivots = {name: (point - offset) * self.factor for name, point in self.pivots.items()}

    def joint(self, name, parent, center):
        self.parents[name] = parent
        self.pivots[name] = np.array(center)
        return name

    def weight(self, part, *rings):
        """Tube seams share weights around their section, including both caps."""
        if len(rings) == 1:
            weights = [{rings[0]: 1}] * (part.vertices.stop - part.vertices.start)
        else:
            assert part.kind == "tube" and len(part.path) == len(rings)
            # Each side contributes a quad, then Mesh.tube caps both ends.
            sides, rest = divmod(part.vertices.stop - part.vertices.start, 4 * (len(rings) - 1) + 2)
            assert not rest
            rows = [{r: 1} if isinstance(r, str) else r for r in rings]
            # Mesh.face can reverse a quad to keep winding outward. Identify
            # its two rings in the actual vertex array by their section planes.
            points = np.array(self.mesh.points[part.vertices])
            tangents = np.gradient(part.path, axis=0)
            tangents /= np.linalg.norm(tangents, axis=1)[:, None]
            weights = []
            for i in range(len(rings) - 1):
                quad_strip = points[i * sides * 4:(i + 1) * sides * 4]
                dist = abs(np.einsum("vri,ri->vr", quad_strip[:, None] - part.path[i:i+2],
                                     tangents[i:i+2]))
                assert dist.min(axis=1).max() < 1e-7
                weights.extend(rows[i + j] for j in dist.argmin(axis=1))
            weights.extend([rows[0]] * sides + [rows[-1]] * sides)
        self.mesh.weights[part.vertices] = weights

    def bind_worm(self, brood):
        for i, (name, center) in enumerate(zip(BONES, PIVOTS)):
            self.joint(name, BONES[i-1] if i else None, center)
        for i in (0, 2, 4):
            tooth = self.mesh.parts[12 + i]
            a = i * pi / 3
            assert np.allclose(tooth.path[0], (.08 + .28*sin(a), 1.26 + .25*cos(a), .36))
            self.weight(tooth, self.joint("Chisel" + str(i), "Crown", tooth.path[0]))
        if brood:
            # Front pair transfers to MOBS's two rolling eggs. The rear four
            # stay in their hooks, on the original Heel weights.
            for part, name in [(self.mesh.parts[18], "EggL"), (self.mesh.parts[20], "EggR")]:
                assert part.kind == "bulb"
                self.weight(part, self.joint(name, "Heel", part.path[0]))
            tail = self.mesh.parts[-1]
            self.joint("Tail", "Heel", tail.path[0])
            self.joint("Needle", "Tail", tail.path[2])
            self.weight(tail, "Tail", "Tail", {"Tail": .5, "Needle": .5}, "Needle")

    def bind_imp(self):
        parts = iter(self.mesh.parts)
        def bind(kind, *rings):
            part = next(parts)
            assert part.kind == kind
            self.weight(part, *rings)

        self.joint("Hips", None, (0, .52, -.03))
        self.joint("Chest", "Hips", (0, .55, -.04))
        self.joint("Sac", "Chest", (0, .72, -.18))
        self.joint("Fuse", "Sac", (0, 1.26, -.28))
        self.joint("Head", "Chest", (0, .80, .15))
        torso = next(parts)
        assert torso.kind == "bulb"
        for i in range(torso.vertices.start, torso.vertices.stop):
            chest = np.clip((self.mesh.points[i][1] - .44) / .30, 0, 1)
            self.mesh.weights[i] = {n:w for n,w in (("Hips",1-chest),("Chest",chest)) if w > 0}
        bind("bulb", "Sac")
        bind("bulb", "Sac")
        bind("tube", "Fuse")
        bind("bulb", "Head")
        for s, side in [(-1, "L"), (1, "R")]:
            thigh = self.joint("Thigh"+side, "Hips", (s*.17,.57,0))
            shin = self.joint("Shin"+side, thigh, (s*.32,.35,.12))
            arm = self.joint("Arm"+side, "Chest", (s*.24,.76,.08))
            wrist = self.joint("Forearm"+side, arm, (s*.51,.55,.13))
            ear = self.joint("Ear"+side, "Head", (s*.16,.98,.30))
            bind("tube", thigh, {thigh:.5, shin:.5}, shin, shin)
            bind("tube", arm, {arm:.5, wrist:.5}, wrist)
            bind("bulb", wrist)
            bind("plate", ear)
            bind("plate", "Head")
            bind("tube", "Head")
        self.joint("Tail", "Hips", (0,.50,-.21))
        bind("tube", "Tail")
        assert next(parts, None) is None
