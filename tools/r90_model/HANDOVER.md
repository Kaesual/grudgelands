# Nether creature models · MOBS handover

The origin lies on the supporting tread at Y = 0. Place both worms at the actual surface height and turn them about that origin. +Y is up, +Z is forward at yaw zero. Use `rotate = 0` and final `visual_size = {x = 1, y = 1}`. Ten mesh units equal one node. The offsets below are in Luanti coordinates.

The boxes below give minimum x, y, z and maximum x, y, z. Each model uses one opaque material. The [skin gallery](../r90_skin/index.html) shows the original texture and the three drafts. Run `python3 tools/r90_model/build.py --skin NAME` with `lacquer`, `suture` or `kiln` to apply the pick to both worms.

All existing frame ranges are inclusive at 20 frames/s. No clips were added. The worms’ idle loop is `stand` (0–40). The last frame of every worm clip matches frame 0, including the replenished egg sockets. Both the heel and the seven short torn lips are fixed throughout. Resume `stand` after each action to keep the crown breathing. The `walk` fallback also sways in place.

## Suturemaw

Mesh `models/grug_mobs_nether_worm.b3d` and texture `textures/grug_mobs_nether_worm.png`, under `mods/ENTITIES/grug_mobs/`.
Final visual size **1 × 1**. 1,592 vertices, 812 triangles, 8 weighted bones. One 256 × 256 RGB skin (`lacquer`).

```lua
collisionbox = {-0.55, 0, -0.8, 0.55, 1.45, 0.8},
selectionbox = {-0.65, 0, -0.35, 0.5, 1.2, 1.4, rotate = true},
```

| Clip | Frames | FPS | Playback | What the player sees |
|---|---:|---:|---|---|
| `stand` | 0–40 | 20 | Loop | The throat breathes and the crown sways above the fixed root. |
| `walk` | 41–65 | 20 | Loop | A short rooted sway for locomotion fallbacks. |
| `emerge` | 66–94 | 20 | Once | The folded neck rises out of the throat of the vent. |
| `vent_warn` | 95–125 | 20 | Once | The chisels fan out, tap and settle. |
| `attack` | 126–138 | 20 | Once | The jaws thrust forward and the neck draws back upright. |
| `stuck` | 139–199 | 20 | Loop | The neck strains, then draws the jaw upright. |
| `die` | 200–226 | 20 | Once | The crown twists into a low hook, then draws back into line. |

| Bone | Bone-local offset in mesh units | Engine frame | Object-local position in nodes |
|---|---|---:|---|
| `Crown` | (0.104, 1.459, 5.21) | 132 | (-0.083, 0.658, 1.133) |

The body extends **0.55 nodes below the origin**. For a projectile emitted immediately on clip entry (frame 126), the mouth opening is **(-0.083, 0.732, 0.897)**. The `Crown` table gives the fully extended mouth on frames 129–132. Rotate the corresponding object-local coordinates by the creature’s current yaw.

The Suturemaw fires directly from idle. Its `vent_warn` and `stuck` clips are unused. Keep turning through the shot. One third of the 1.65-node body is underground. `emerge` plays when a buried worm breaks out; the game slides the `Haunch` bone up out of the floor under it (no clip goes back under).

## Wickling

Mesh `models/grug_mobs_nether_imp.b3d` and texture `textures/grug_mobs_nether_imp.png`, under `mods/ENTITIES/grug_mobs/`.
Final visual size **1 × 1**. 1,382 vertices, 722 triangles, 16 weighted bones. One 64 × 64 RGB skin (`current`).

```lua
collisionbox = {-0.34, 0, -0.325, 0.34, 0.78, 0.325},
selectionbox = {-0.5, 0, -0.45, 0.5, 1, 0.6, rotate = true},
```

| Clip | Frames | FPS | Playback | What the player sees |
|---|---:|---:|---|---|
| `stand` | 0–40 | 20 | Loop | The bladder rocks above the crouched runner and the ears twitch. |
| `walk` | 41–57 | 20 | Loop | Short alternating strides swing the low knuckles and counterbalance the sac. |
| `attack` | 58–78 | 20 | Once | Outside gas one arm lifts, then rakes across the front. |
| `fuse_warn` | 79–119 | 20 | Once | Both knees fold, the ears fan and the bladder tips up. The fuse burns to its root over two seconds. Leave the cloud. |
| `flash` | 120–136 | 20 | Once | The spent imp recoils from the flash with both arms wide, then regains its footing. |
| `die` | 137–159 | 20 | Once | The legs give way, the sac lands on its side and the tail folds in. |

| Bone | Bone-local offset in mesh units | Engine frame | Object-local position in nodes |
|---|---|---:|---|
| `Fuse` | (-2.167, 1.053, 0.372) | 79 | (-0.217, 0.896, -0.032) |

`Fuse` gives the lit tip at the start of the two-second burn. Its scale falls with the wick. For a point effect, transform the tip with the bone or follow the shortening offset. The flash starts at the end of that window. Outside gas use the scratch. The mesh itself emits no light.

## Cradleback

Mesh `models/grug_mobs_nether_worm_boss.b3d` and texture `textures/grug_mobs_nether_worm_boss.png`, under `mods/ENTITIES/grug_mobs/`.
Final visual size **1 × 1**. 2,946 vertices, 1,520 triangles, 12 weighted bones. One 256 × 256 RGB skin (`lacquer`).

```lua
collisionbox = {-0.95, 0, -1.275, 0.95, 2.2, 1.275},
selectionbox = {-1.45, 0, -1.6, 1.6, 2.2, 2.2, rotate = true},
```

| Clip | Frames | FPS | Playback | What the player sees |
|---|---:|---:|---|---|
| `stand` | 0–40 | 20 | Loop | The throat breathes and the crown sways above the fixed root. |
| `walk` | 41–65 | 20 | Loop | A short rooted sway for locomotion fallbacks. |
| `emerge` | 66–94 | 20 | Once | The folded neck rises out of the throat of the vent. |
| `vent_warn` | 95–125 | 20 | Once | The chisels fan out, tap and settle. |
| `attack` | 126–138 | 20 | Once | The jaws thrust forward and the neck draws back upright. |
| `stuck` | 139–199 | 20 | Loop | The neck strains, then draws the jaw upright. |
| `clutch_warn` | 200–224 | 20 | Once | The needle lifts early over the egg rack, then lowers. |
| `clutch_release` | 225–243 | 20 | Once | The needle flicks back. Two eggs clear their hooks together. |
| `shoulder_open` | 244–300 | 20 | Once | The neck turns aside, baring the shoulder before it rights itself. |
| `die` | 301–327 | 20 | Once | The crown twists into a low hook, then draws back into line. |

| Bone | Bone-local offset in mesh units | Engine frame | Object-local position in nodes |
|---|---|---:|---|
| `Crown` | (0.158, 2.21, 7.893) | 132 | (-0.143, 1.41, 1.795) |
| `EggL` | (-0, 0, 0) | 232 | (1.041, 1.238, 0.316) |
| `EggR` | (-0, 0, 0) | 232 | (-1.075, 1.238, 0.316) |

The body extends **0.42 nodes below the origin**. For a projectile emitted immediately on clip entry (frame 126), the mouth opening is **(-0.143, 1.522, 1.437)**. The `Crown` table gives the fully extended mouth on frames 129–132. Rotate the corresponding object-local coordinates by the creature’s current yaw.

Her strike is the worm's: no warning and no vulnerable phase after it. Her shallower bed leaves the six eggs above the ground. Face the mouth down the grooves and the needle uphill (local −Z). The needle reaches its warning silhouette four frames into `clutch_warn`, which the game plays at its own 20 frames a second (1.25 s). On frame 232, `EggL` and `EggR` clear their hooks. On 233 they shrink for transfer. They replenish at their sockets before the clip ends. The four rear eggs stay in the cradle. `shoulder_open` exposes the −X shoulder five frames in and begins recovery at local frame 45.

**Proposed minimum cavern** at final size is a dry floor 9 × 9 with four clear nodes overhead. The body and all poses sweep 2.98, 2.72, 5.27 nodes (width, height, depth). Nine across leaves space for the three grooves and a standing flank on each bank. The run-out length for moving eggs depends on their speed in MOBS.

The plain probe uses the picked 2.2-high box. For the grounded mob, the existing `grug_obstacle.physics_box` reduces the physical height to 1.95. The selection volume stays at full height. In the existing elite path, `apply_tier_visuals` multiplies size and boxes by 1.4. Supply base visual size **1/1.4** and divide all six base box coordinates by 1.4 when using that path so the final values agree with these plates. Set the existing prototype flag `_grug_no_tint` to preserve the picked colours. The ordinary mobs use the normal tier.

## Probe receipt

For a real client capture of the final meshes in a draft skin, run this from the worktree with the host’s Xvfb path. The scratch probe registers the preview texture. The game media keep the current selection.

```sh
~/projects/grudgelands-orchestration/r45/lua_run.sh skin-probe 2 \
  env LC_ALL=C SKIN=suture XVFB=/path/to/Xvfb tools/r90_model/capture.sh /tmp/r90-skin-shots
```

Inspect the two daylight `*_stand` and `*_scale` images for the floor intersection, the mouth and egg marker frames for attachment, the torch-lit frames for readability and both logs for media errors. The gallery uses illustrated lighting.
