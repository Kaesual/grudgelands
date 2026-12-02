# Round 91 · Place art

The [look page](index.html) pairs the three original client views with the new work. It includes animated sac studies, the bridge assembly and three camp plans. The [handover](HANDOVER.md) gives the node definitions, picking and collision boxes, facings, per-layout positions and playback cues. Upgrade classification for this media-and-tool lane is **compatible**.

**Brood sac.** The studio places the four poses directly on plain brimstone, including the ten-node view. Three blood-lacquer valves rise from the throat. The 3-second breath gives way to a wider 0.65-second pulse with amber yolk windows. Hatching peels the case open. Death folds the lips down and holds them there through the last frame. The B3D has 984 vertices, 496 triangles and seven weighted bones. Eight cases total 3,968 triangles. The two RGB skins are 128². Inclusive frames at 20 fps are idle 0–60, ripe 61–74, hatch 75–95 and die 96–119.

**Bone Bridge.** The studio dogleg now has a tee on the left run, a cross on the right and a free-standing post on the near spur. All nine meshes use the accepted double-sided 128² bone atlas. Their octagonal ports have solid marrow caps. The 256² deck repeats across four nodes in each direction. The handover covers all 16 masks, the deck diagonal at corners and rib placement on each course of a sag. Its 150-cell example costs 53,144 rail and rib triangles.

| Piece | Vertices / triangles |
|---|---:|
| Isolated deck cube | 24 / 12 |
| Straight | 336 / 336 |
| Outer corner, inner corner, each | 352 / 348 |
| Closed end | 410 / 348 |
| Tee | 458 / 432 |
| Cross | 564 / 516 |
| Post | 468 / 348 |
| Lower rib / upper blade | 512 / 428 and 405 / 360 |

**Fallen Camp.** A kicked-back blanket, a torn fly and a tipped kettle suggest the order in which the party left. A pale journal, two torch heads and a stoppered bottle single out the usable pack. The five rebuilt props and two new ones share a 256² RGB atlas.

| Piece | Vertices / triangles |
|---|---:|
| Crate | 696 / 356 |
| Supply pack | 1,065 / 553 |
| Bedroll | 466 / 204 |
| Cold fire ring | 768 / 416 |
| Torn banner | 522 / 230 |
| Fallen fly | 364 / 166 |
| Spilled cookpot | 910 / 472 |

**Step 2 verification.** `python3 tools/r91_art/build.py --check` passed once. It rebuilt the B3Ds, studio plans and 709,628-byte page, checked each port's octagon, cap area and winding, and matched every staged arm to its neighbouring cell. A separate comparison of the handover against the decoded B3Ds confirmed all 16 masks and four facedir rows. `bash tools/check_lua.sh` passed on the four edited studio Lua files. A search of the portable fixtures found no additional reader of the changed meshes, studio files or Nether licence.

## Blockers / questions

The user accepted the sac, bridge and camp. The existing client PNGs show the first studio. The coordinator handles the independent review and refreshes the 18 shots from the worktree root. The page picks them up directly.

```sh
~/projects/grudgelands-orchestration/r45/lua_run.sh art91-probe 2 env LC_ALL=C tools/r91_art/capture.sh tools/r91_art/shots
```

Production registration, encounter timing and generator placement belong to the programmer lanes. The committed ART worktree is clean (`git status --porcelain`).
