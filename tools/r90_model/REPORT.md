# Round 90 · MODEL

Three animated meshes, **23 clips**, one original 64 × 64 RGB skin and one material per creature. Final visual size is 1. Upgrade classification is **compatible**. [Offline look page](index.html) · [MOBS integration and frame tables](HANDOVER.md)

| Creature | Vertices | Triangles | Weighted bones | Collision W × H × D, nodes | Rotated selection min → max, nodes |
|---|---:|---:|---:|---|---|
| Suturemaw | 1,508 | 784 | 8 | 1.10 × 1.45 × 1.60 | (−0.75, 0, −1.10) → (0.80, 1.95, 1.40) |
| Wickling | 1,382 | 722 | 16 | 0.68 × 0.78 × 0.65 | (−0.50, 0, −0.45) → (0.50, 1.00, 0.60) |
| Cradleback | 2,862 | 1,492 | 12 | 1.90 × 2.20 × 2.55 | (−1.30, 0, −1.75) → (1.85, 2.90, 2.20) |

All have `stand`, `walk`, `attack` and `die`.

- **Suturemaw** adds `emerge`, `vent_warn` and `stuck`. Three hinges let alternating chisels tap. The head thrusts level, then the chin pitches down and the neck arches over the planted mouth.
- **Wickling** adds `fuse_warn` and `flash`. A fitted skeleton preserves the low knuckles and long ears. The knees fold and the wick contracts towards the sac for the two-second burn.
- **Cradleback** uses all seven worm clips plus `clutch_warn`, `clutch_release` and `shoulder_open`. The jointed needle points uphill. The front eggs lift and shrink at transfer to two rolling actors. The shoulder opens after the roll. Proposed minimum cavern is 9 × 9 with four clear nodes overhead.

The rest surfaces, swatches and picked collision dimensions carry through. The X-axis and winding conversion preserves handedness in Luanti. The pick’s individually brightened hot swatches take whole-entity lighting on the production skin. Eight ordinary mobs use at most 6,272 triangles. Web frame time remains unmeasured.

## Verification

`python3 tools/r90_model/build.py --check` reproduced the media, probe catalog, handover and page byte for byte. B3D readback checked weights, winding, all 715 frames, loop seams, floor contact and encounter poses. All 207 embedded fight plates decoded. A JavaScript control check selected every combination and matched all 18 source plates. Headless browsers exited before a layout screenshot.

`check_lua.sh` passed for both probe Lua files. Three targeted fixtures passed. `r84_water` reads the shared media licence. `r26_status_icons` and `web_data` enumerate shipped textures. Final `git status --porcelain` was empty.

## Blockers / questions

The early Suturemaw boot stopped before Luanti started. The sandbox mounted the queue lock directory read-only. The coordinator’s isolated engine run and graphical media receipt are pending. The probe and launch instructions are in the handover.
