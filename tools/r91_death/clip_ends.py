#!/usr/bin/env python3
"""Round 91 lane DEATH: what every Nether creature's death clip ends on, read from the
shipped meshes (finding 8: a dead worm stood up again before it vanished).

For each creature the death range the game plays (`die_start`..`die_end` in its
registration, `PLAYED` below; a range the lane changed has the mesh's full clip beside
it), the skinned pose of every frame of the mesh's whole `die` clip is compared with the
mesh's rest pose (frame 0, the stand loop's first frame) and with the frame before:

  rest    the largest vertex distance from the rest pose, in nodes (0: standing again)
  still   the largest vertex distance from the frame before (0: a held pose)
  top     the body's highest point, in nodes over the tread (the rest pose's beside it)

Skinning follows Irrlicht's B3D loader as tools/r28_a3/mesh_bounds.py reads it. Plain
Python, no third-party package. Usage: clip_ends.py [REPO_ROOT]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "r28_a3"))
from mesh_bounds import B3D, mul, transform  # noqa: E402

MODELS = os.path.join(REPO, "mods", "ENTITIES", "grug_mobs", "models")

# creature, mesh, the mesh's die clip (the handovers), the range the game plays
PLAYED = [
    ("Suturemaw (and a sac's risen worm)", "grug_mobs_nether_worm.b3d", (200, 226), (200, 217)),
    ("Cradleback", "grug_mobs_nether_worm_boss.b3d", (301, 327), (301, 318)),
    ("Wickling", "grug_mobs_nether_imp.b3d", (137, 159), (137, 159)),
    ("Bailiff (the Wickling's body)", "grug_mobs_nether_imp.b3d", (137, 159), (137, 159)),
    ("Latchstone", "grug_mobs_nether_gargoyle.b3d", (70, 87), (70, 87)),
    ("Bankbreaker", "grug_mobs_nether_demon.b3d", (79, 98), (79, 98)),
    ("Stillvoice", "grug_mobs_nether_succubus.b3d", (84, 104), (84, 104)),
    ("Lintel Warden, pale", "grug_mobs_nether_gargoyle_boss_pale.b3d", (70, 87), (70, 87)),
    ("Lintel Warden, ember", "grug_mobs_nether_gargoyle_boss_ember.b3d", (70, 87), (70, 87)),
    ("Widow of Echoes", "grug_mobs_nether_succubus_boss.b3d", (84, 104), (84, 104)),
    ("Plumb Collector", "grug_mobs_nether_demon_boss.b3d", (79, 98), (79, 98)),
    ("Yokehorn", "grug_mobs_nether_boss.b3d", (723, 767), (723, 767)),
]


def poses(mesh, frames):
    """{frame: [vertex (x, y, z) in nodes]} of the skinned mesh."""
    out = {}
    for frame in frames:
        anim = mesh.globals(frame)
        acc = [[0.0, 0.0, 0.0, 0.0] for _ in mesh.verts]
        for i, j in enumerate(mesh.joints):
            if not j.weights:
                continue
            skin = mul(anim[i], mesh.bind_inv[i])
            for vid, w in j.weights:
                p = transform(skin, mesh.verts[vid])
                a = acc[vid]
                a[0] += p[0] * w
                a[1] += p[1] * w
                a[2] += p[2] * w
                a[3] += w
        out[frame] = [(a[0] / a[3] / 10, a[1] / a[3] / 10, a[2] / a[3] / 10) if a[3] > 0
                      else (v[0] / 10, v[1] / 10, v[2] / 10) for a, v in zip(acc, mesh.verts)]
    return out


def apart(a, b):
    return max(((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2) ** 0.5
               for p, q in zip(a, b))


def top(pts):
    return max(p[1] for p in pts)


def main():
    loaded = {}
    print("| Creature | Clip (mesh) | Played | Peak from rest | Mesh clip's last frame | Played last frame |")
    print("|---|---|---|---|---|---|")
    failures = 0
    for name, stem, clip, played in PLAYED:
        if stem not in loaded:
            with open(os.path.join(MODELS, stem), "rb") as f:
                loaded[stem] = B3D(f.read()).load()
        mesh = loaded[stem]
        frames = [0] + list(range(clip[0], clip[1] + 1))
        p = poses(mesh, frames)
        rest = p[0]
        peak = max(apart(p[f], rest) for f in range(clip[0], clip[1] + 1))

        def describe(f):
            d = apart(p[f], rest)
            still = apart(p[f], p[f - 1])
            pose = "standing (rest pose)" if d < 0.02 else "dead pose"
            held = "held" if still < 0.005 else "moving"
            return d, still, "%s, %.2f from rest, %s (%.3f), top %.2f (rest %.2f)" % (
                pose, d, held, still, top(p[f]), top(rest))

        d_mesh, _, text_mesh = describe(clip[1])
        d_play, still_play, text_play = describe(played[1])
        ok = d_play >= 0.5 * peak and still_play < 0.005
        failures += 0 if ok else 1
        print("| %s | %d-%d | %d-%d | %.2f | %s | %s%s |" % (
            name, clip[0], clip[1], played[0], played[1], peak, text_mesh, text_play,
            "" if ok else " **FAIL**"))
    print()
    print("%s: every played death clip ends held on a dead pose" % ("PASS" if failures == 0 else "FAIL"))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
