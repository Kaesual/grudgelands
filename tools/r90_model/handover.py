"""Write the integration sheet from the same readback used for the offline gallery."""
from choreography import FPS


def values(seq):
    return ", ".join(f"{v:g}" for v in seq)


def handover(cast):
    sections = ["""# Nether creature models · MOBS handover

The origin lies on the supporting tread at Y = 0. Place both worms at the actual surface height and turn them about that origin. +Y is up, +Z is forward at yaw zero. Use `rotate = 0` and final `visual_size = {x = 1, y = 1}`. Ten mesh units equal one node. The offsets below are in Luanti coordinates.

The boxes below give minimum x, y, z and maximum x, y, z. Each model uses one opaque material. The [skin gallery](../r90_skin/index.html) shows the original texture and the three drafts. Run `python3 tools/r90_model/build.py --skin NAME` with `lacquer`, `suture` or `kiln` to apply the pick to both worms.

All existing frame ranges are inclusive at 20 frames/s. No clips were added. The worms’ idle loop is `stand` (0–40). The last frame of every worm clip matches frame 0, including the replenished egg sockets. Both the heel and the seven short torn lips are fixed throughout. Resume `stand` after each action to keep the crown breathing. The `walk` fallback also sways in place.
"""]
    for r in cast:
        sections.append(f"""## {r['name']}

Mesh `models/{r['stem']}.b3d` and texture `textures/{r['stem']}.png`, under `mods/ENTITIES/grug_mobs/`.
Final visual size **1 × 1**. {r['verts']:,} vertices, {r['tris']:,} triangles, {r['bones']} weighted bones. One {r['texture_size']} × {r['texture_size']} RGB skin (`{r['skin']}`).

```lua
collisionbox = {{{values(r['collision'])}}},
selectionbox = {{{values(r['selection'])}, rotate = true}},
```

| Clip | Frames | FPS | Playback | What the player sees |
|---|---:|---:|---|---|""")
        for c in r["clips"]:
            sections.append(f"| `{c['name']}` | {c['first']}–{c['last']} | {FPS} | "
                            f"{'Loop' if c['loop'] else 'Once'} | {c['cue']} |")
        sections.append("\n| Bone | Bone-local offset in mesh units | Engine frame | Object-local position in nodes |\n"
                        "|---|---|---:|---|")
        for name,local,frame,obj in r["anchors"]:
            sections.append(f"| `{name}` | ({values(local)}) | {frame} | ({values(obj)}) |")
        if r["key"] == "imp":
            sections.append("""
`Fuse` gives the lit tip at the start of the two-second burn. Its scale falls with the wick. For a point effect, transform the tip with the bone or follow the shortening offset. The flash starts at the end of that window. Outside gas use the scratch. The mesh itself emits no light.
""")
        else:
            sections.append(f"""
The body extends **{r['depth']:.2f} nodes below the origin**. For a projectile emitted immediately on clip entry (frame 126), the mouth opening is **({values(r['shot_start'])})**. The `Crown` table gives the fully extended mouth on frames 129–132. Rotate the corresponding object-local coordinates by the creature’s current yaw.
""")
            if r["key"] == "worm":
                sections.append("The Suturemaw fires directly from idle. Its `vent_warn` and `stuck` clips are unused. "
                                "Keep turning through the shot. One third of the 1.65-node body is underground. "
                                "`emerge` plays when a buried worm breaks out; the game slides the `Haunch` bone "
                                "up out of the floor under it (no clip goes back under).\n")
        if r["key"] == "brood":
            release = next(c["first"] for c in r["clips"] if c["name"] == "clutch_release")
            sections.append(f"""Her strike is the worm's: no warning and no vulnerable phase after it. Her shallower bed leaves the six eggs above the ground. Face the mouth down the grooves and the needle uphill (local −Z). The needle reaches its warning silhouette four frames into `clutch_warn`, which the game plays at its own 20 frames a second (1.25 s). On frame {release+7}, `EggL` and `EggR` clear their hooks. On {release+8} they shrink for transfer. They replenish at their sockets before the clip ends. The four rear eggs stay in the cradle. `shoulder_open` exposes the −X shoulder five frames in and begins recovery at local frame 45.

**Proposed minimum cavern** at final size is a dry floor 9 × 9 with four clear nodes overhead. The body and all poses sweep {values([round(v,2) for v in r['span']])} nodes (width, height, depth). Nine across leaves space for the three grooves and a standing flank on each bank. The run-out length for moving eggs depends on their speed in MOBS.

The plain probe uses the picked 2.2-high box. For the grounded mob, the existing `grug_obstacle.physics_box` reduces the physical height to 1.95. The selection volume stays at full height. In the existing elite path, `apply_tier_visuals` multiplies size and boxes by 1.4. Supply base visual size **1/1.4** and divide all six base box coordinates by 1.4 when using that path so the final values agree with these plates. Set the existing prototype flag `_grug_no_tint` to preserve the picked colours. The ordinary mobs use the normal tier.
""")
    sections.append("""## Probe receipt

For a real client capture of the final meshes in a draft skin, run this from the worktree with the host’s Xvfb path. The scratch probe registers the preview texture. The game media keep the current selection.

```sh
~/projects/grudgelands-orchestration/r45/lua_run.sh skin-probe 2 \\
  env LC_ALL=C SKIN=suture XVFB=/path/to/Xvfb tools/r90_model/capture.sh /tmp/r90-skin-shots
```

Inspect the two daylight `*_stand` and `*_scale` images for the floor intersection, the mouth and egg marker frames for attachment, the torch-lit frames for readability and both logs for media errors. The gallery uses illustrated lighting.
""")
    return "\n".join(sections)
