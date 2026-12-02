"""Preserve the upper tread while the plumb passes below the bearer."""
import struct
from gen_cloak_model import find_node, kid, parse


def plant_upper_feet(data,clips):
    tree = parse(data,0,len(data))
    keys = kid(find_node(tree,"Hips"),"KEYS")
    flags, = struct.unpack_from("<i",keys.raw)
    assert flags==7
    first = next(i for i,c in enumerate(clips) if c.name=="plumb_mark")
    start = sum(c.length for c in clips[:first])
    # Round 90 grounds the lowest vertex of each pose. In these three clips
    # the bearer holds his arm still and the lowest point can be on another floor.
    # Preserve the standing hip height, including interpolation at either boundary.
    track = list(struct.iter_unpack("<i10f",keys.raw[4:]))
    height = track[0][2]
    fixed = {key[0]:list(key) for key in track}
    for frame in range(start+1,sum(c.length for c in clips)+1):
        sample = fixed.get(frame,list(track[0]))
        sample[0],sample[2] = frame,height
        fixed[frame] = sample
    keys.raw = keys.raw[:4]+b"".join(struct.pack("<i10f",*fixed[t]) for t in sorted(fixed))
    return tree[0].encode()
