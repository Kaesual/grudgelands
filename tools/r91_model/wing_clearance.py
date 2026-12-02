"""Check Yokehorn's exported, skinned wing surfaces through each clip."""
import numpy as np

# Keep a small margin around the swept hulls between the skinned samples.
CLEARANCE = .01


def separated(a, b):
    # A and B have six points per swept triangle (two successive samples).
    # A positive projection gap on any axis proves the two hulls disjoint.
    # Use the middle triangles to choose axes, then project all six points.
    mid_a = (a[:,:3] + a[:,3:]) * .5
    mid_b = (b[:,:3] + b[:,3:]) * .5
    ea = np.roll(mid_a, -1, axis=1) - mid_a
    eb = np.roll(mid_b, -1, axis=1) - mid_b
    na = np.cross(ea[:,0], ea[:,1])[:,None]
    nb = np.cross(eb[:,0], eb[:,1])[:,None]
    cross = np.cross(ea[:,:,None], eb[:,None,:]).reshape(-1,9,3)
    axes = np.concatenate((na, nb, cross, np.cross(na,ea), np.cross(nb,eb)), axis=1)
    pa = a @ axes.transpose(0,2,1)
    pb = b @ axes.transpose(0,2,1)
    gap = np.maximum(pb.min(1) - pa.max(1), pa.min(1) - pb.max(1))
    return (gap > CLEARANCE * np.linalg.norm(axes, axis=2)).any(1)


def check(rig, clips):
    chest = rig.names.index("Chest")
    def pose(frame):
        joint = np.reshape(rig.rig.globals(frame)[chest], (4,4), order="F")
        # Compare in the chest's rigid frame so its turns and fall cannot
        # sweep two otherwise stationary parts across each other's paths.
        return (rig.pose(frame) - joint[:3,3] / 10) @ joint[:3,:3]

    bones = np.empty(rig.count, dtype=int)
    for i, ids, weight, _ in rig.weighted:
        assert (weight == 1).all()
        bones[ids] = i
    wings = [rig.tris[bones[rig.tris[:,0]] == rig.names.index(name)] for name in ("WingL", "WingR")]
    moving = [i for i,name in enumerate(rig.names)
              if name.startswith(("Head", "Arm", "Elbow", "Palm", "Index", "Outer", "Thumb", "Axe"))]
    # Include the entire head and every upper-limb triangle, including those
    # bridging two bones at the elbow or wrist.
    other = rig.tris[np.isin(bones[rig.tris], moving).any(1)]
    start = 0
    for clip in clips:
        prev = pose(start)
        for k in range(1, (clip.length-1)*4+1):
            frame = start + k/4
            now = pose(frame)
            low = np.minimum(prev, now)
            high = np.maximum(prev, now)
            lo, hi = low[other].min(1), high[other].max(1)
            for wing in wings:
                wl, wh = low[wing].min(1), high[wing].max(1)
                near = ((lo <= wh.max(0)+CLEARANCE) & (hi >= wl.min(0)-CLEARANCE)).all(1)
                if not near.any():
                    continue
                wi, oi = np.where(((wl[:,None] <= hi[near]+CLEARANCE) &
                                   (wh[:,None] >= lo[near]-CLEARANCE)).all(2))
                if len(wi):
                    a, b = wing[wi], other[near][oi]
                    clear = separated(np.concatenate((prev[a],now[a]),axis=1),
                                      np.concatenate((prev[b],now[b]),axis=1))
                    if not clear.all():
                        ids = np.unique(bones[b[~clear]])
                        raise ValueError(f"{clip.name} {frame-.25:g}–{frame:g}: wing overlaps "
                                         + ", ".join(rig.names[i] for i in ids))
            prev = now
        start += clip.length
