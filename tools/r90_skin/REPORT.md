# Round 90 · SKIN

Upgrade classification is **compatible**. The pick is open. Both rooted meshes ship with the textures from the first playtest. The Wickling’s mesh and skin match that build byte for byte.

The [offline comparison](index.html) shows each draft beside the first-test texture in idle and at the shot, under three exposures. The family portrait uses one scale. The profiles compare both generations on flat brimstone and a half-node tread.

| Family skin | Surface |
|---|---|
| Lacquer | Broad oxblood plates catch hard reflections around a glass-dark throat and egg cases. |
| Suture | Pale stitches close a branching cut in dark red hide, with bone teeth and wax-skinned eggs. |
| Kiln | Ember pits open in fired blood-red crust, with warmer cores in the jaws and cracked egg cases. |

| Model | Vertices, before → after | Triangles | Weighted bones | RGB texture, before → shipped → draft |
|---|---:|---:|---:|---|
| Suturemaw | 1,508 → 1,592 | 784 → 812 | 8 → 8 | 64² → 64² → 256² |
| Cradleback | 2,862 → 2,946 | 1,492 → 1,520 | 12 → 12 | 64² → 64² → 256² |
| Wickling | 1,382 → 1,382 | 722 → 722 | 16 → 16 | 64² → 64² |

Seven torn lips grip the supporting tread. The Suturemaw sits 0.55 nodes below the origin, one third of its height. The Cradleback sits 0.42 nodes deep so her clutch clears the floor. Every worm clip ends at the start of the breathing loop, `stand` (0–40). The Suturemaw’s `vent_warn` and `stuck` are unused. The Cradleback keeps both. All 23 original clip ranges and both box types are preserved. The [FIGHT handover](../r90_model/HANDOVER.md) gives mouth coordinates at shot entry and full extension, and the egg transfer frame.

Apply the pick with `python3 tools/r90_model/build.py --skin NAME` using `lacquer`, `suture` or `kiln`. Later builds retain the selection.

## Verification

`python3 tools/r90_model/build.py --check` passed. It reproduced the media, handover, probe catalog and both pages. B3D readback checked floor depth, fixed lips and idle returns across all 555 worm frames. All 59 pick-page images decoded. All 36 control combinations selected the expected plates. `check_lua.sh` passed for the two changed probe files. The only portable fixture run was `r84_water`, which reads the shared media licence. It passed. Final `git status --porcelain` was empty.

## Blockers / questions

The Suture client capture stopped before Luanti started. The sandbox mounted the queue lock read-only. The coordinator’s two-slot capture command is in the handover. A headless browser screenshot was also unavailable. The user’s skin pick is pending.
