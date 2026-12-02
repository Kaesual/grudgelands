# Round 91 · Place art

## Worm Nest

The entity stays `grug_mobs:nether_sac`. Put its origin on the top surface of the nest's plain brimstone floor. Leave one node of headroom and the existing encounter spacing. The feet stay planted. Eight cases use 3,968 triangles and the two skins are shared across the nest.

Copy the visual fields of [sac.lua](grug_probe_r91_art/sac.lua) into the existing mob definition. It gives the mesh, texture list, scale, collision, picking box and animation table in the mob API's format. Keep the existing grounded collision of 0.72 × 0.72 × 0.72 nodes. The picking box is 1 × 1.02 × 1 around the largest pulse. Both start at foot Y = 0. Mesh yaw is free.

| Clip | Inclusive frames | Speed | End |
|---|---|---|---|
| idle | 0–60 | 20 fps | Closed breathing loop, same range for stand |
| ripe | 61–74 | 20 fps | Warning pulse loop |
| hatch | 75–95 | 20 fps | Open husk held on 88–95 |
| die | 96–119 | 20 fps | Collapsed on 108–119 |

The B3D has 984 vertices, 496 triangles, seven weighted bones and one material. Under `grug_mobs/`, use `models/grug_mobs_nether_sac.b3d`, `textures/grug_mobs_nether_sac.png` and `textures/grug_mobs_nether_sac_ripe.png` (both 128² RGB). Start on idle. On entry to the warning window set the one-slot base texture with `grug_mobs.set_base_texture(self, {"grug_mobs_nether_sac_ripe.png"})` and play ripe. Restore base and idle if the clock resets. On successful ripening play hatch once and let the last frame show before visual removal. A kill plays die once and holds its endpoint. The programmer owns encounter timing, reward and removal. The skin is surface colour under local light.

## Studio

From the repository root on the coordinator's workstation:

```sh
~/projects/grudgelands-orchestration/r45/lua_run.sh art91-probe 2 env LC_ALL=C tools/r91_art/capture.sh tools/r91_art/shots
```

Open [the look page](index.html) locally. Its selectors load the named PNGs directly from `shots/` as they arrive. The plates embedded alongside them come from the shipped surfaces. Commit the captured PNGs. Logs go to the temporary directory printed by the launcher.

## Bone Bridge

Use the mesh-node `facedir` definitions in [bridge.lua](grug_probe_r91_art/bridge.lua). Pass `core.register_node, fixed, decor, box, "grug_nether"` using the helpers in `place_nodes.lua`. Keep the existing deck, rail and rib IDs. Each rail or rib occupies one cell with full-cell collision and selection (−0.5 to +0.5 on all three axes).

| Local ID | Vertices / triangles | Material and placement |
|---|---:|---|
| bone_deck | 24 / 12 for an isolated six-face cube | Engine full node. Align the 256² RGB deck sheet to the world over four cells in each direction on every face. |
| bone_rail | 336 / 336 | Two opposing arms. |
| bone_rail_outer | 352 / 348 | Convex turn. The centrum leans outside the bend. |
| bone_rail_inner | 352 / 348 | Re-entrant turn. The centrum tucks into the bend. |
| bone_rail_end | 410 / 348 | One arm and a cupped, porous condyle on the free end. |
| bone_rail_tee | 458 / 432 | Three arms where a spur meets a rail. |
| bone_rail_cross | 564 / 516 | Four arms where two runs cross. |
| bone_rail_post | 468 / 348 | Isolated upright with two cupped condyles inside the cell. |
| bone_rib | 512 / 428 | Bowed shaft below the top of a rib column. |
| bone_rib_tip | 405 / 360 | Pointed blade at the top of a rib column. |

The nine meshes are `grug_nether/models/grug_nether_<local ID>.b3d` and share `textures/grug_nether_bone_joint.png` (128² RGB). Keep the rail and rib tile **double-sided** with `backface_culling = false`, as in the studio registration. Every arm meets the centre of its cell face at local Y +0.15. Its radius-0.09 octagon has a solid, outward-facing marrow cap. Adjacent caps meet flush. The central upright meets the row above and below on the vertical cell axis. The deck uses `textures/grug_nether_bone_deck.png`.

**Bridge cost.** Allow about **53,000 mesh triangles** for 150 rail and rib cells, counting all courses. An illustrative mix of 100 straights, 12 corners/ends/posts, 16 lower ribs, 16 tips, four tees and two crosses totals 53,144 triangles. Deck faces are additional.

### Selecting the mesh and facedir

Finish the rail footprint and column heights first, including the missing corner cells. For each occupied cell at `(x,y,z)`, sum the bits for rail **or rib** neighbours at the **same Y**. North is +Z (1), east is +X (2), south is −Z (4) and west is −X (8). Recompute the mask on every course, including the extra courses above a sag. For a deck test, use the X/Z footprint of the walkable span and islet, including their steps, at any deck height.

| Mask | Neighbours | Local ID | facedir |
|---:|---|---|---:|
| 0 | none | bone_rail_post | 0 |
| 1 | N | bone_rail_end | 3 |
| 2 | E | bone_rail_end | 0 |
| 3 | NE | corner | 0 |
| 4 | S | bone_rail_end | 1 |
| 5 | NS | bone_rail | 1 |
| 6 | ES | corner | 1 |
| 7 | NES | bone_rail_tee | 1 |
| 8 | W | bone_rail_end | 2 |
| 9 | NW | corner | 3 |
| 10 | EW | bone_rail | 0 |
| 11 | NEW | bone_rail_tee | 0 |
| 12 | SW | corner | 2 |
| 13 | NSW | bone_rail_tee | 3 |
| 14 | ESW | bone_rail_tee | 2 |
| 15 | NESW | bone_rail_cross | 0 |

For the four `corner` entries, add the two arm offsets to `(x,z)`. If that diagonal column is deck, use `bone_rail_outer`. Otherwise use `bone_rail_inner`. Both use the facedir in the table.

Only masks 5 and 10 can take the generator's periodic rib. In a rib column use `bone_rib_tip` on its highest occupied row and `bone_rib` on each eligible row below. To face the blade away from the deck, start with the table's facedir. For mask 5 switch to 3 if E is deck and W is open. For mask 10 switch to 2 if N is deck and S is open. In both tests, open means outside the deck footprint. All other cases keep the table's facedir.

| facedir | Straight or rib | Either corner | End | Tee | Cross | Post |
|---:|---|---|---|---|---|---|
| 0 | E, W | E, N | E | E, W, N | N, E, S, W | none |
| 1 | N, S | S, E | S | S, N, E | N, E, S, W | none |
| 2 | E, W | W, S | W | W, E, S | N, E, S, W | none |
| 3 | N, S | N, W | N | N, S, W | N, E, S, W | none |

## Fallen Camp

Use [camp.lua](grug_probe_r91_art/camp.lua) with `core.register_node, decor, box, "grug_nether"` in the place mod. It contains each complete registration and its node-local boxes. Keep the existing five IDs. The two new ones are `grug_nether:fallen_fly` and `grug_nether:spilled_pot`. The supply pack receives its existing `on_rightclick` through `places.lua` after node registration. Set all seven on the first air cell above the local flat tread. Front is **−Z** at facedir 0, **−X** at 1, **+Z** at 2 and **+X** at 3. Use the existing decor facing table for the new mesh nodes.

Each mesh is `grug_nether/models/grug_nether_<local ID>.b3d`. All seven share `grug_nether/textures/grug_nether_camp_kit.png`, a 256² RGB atlas. Heights below are measured from the supporting surface.

| Local ID | Vertices / triangles | Height | Picking and walking |
|---|---:|---:|---|
| crate | 696 / 356 | 1.42 | Splintered lid rises into the cell above and explains the existing 1.5-high full-footprint barricade collision. |
| supply_pack | 1,065 / 553 | 0.87 | Pick the whole handle and journal. Keep the two existing stepped collision boxes. Journal faces the recorded stash front. |
| bedroll | 466 / 204 | 0.24 | Walk through. Loose foot at the front, spiral at the back. |
| fire_ring | 768 / 416 | 0.18 | Walk through. Cold ash, displaced stones, charred sticks. |
| banner | 522 / 230 | 1.70 | Walk through. Reserve air above its single footing for a standing marker visible beyond the crates. Its neutral ash cloth has a jagged hem. |
| fallen_fly | 364 / 166 | 0.78 | Walk through. Low canvas and loose guy line point towards the broken camp. |
| spilled_pot | 910 / 472 | 0.45 | Walk through. The kettle mouth, thrown cup and spoon face the viewer at −Z. |

### Placement sketches

The studio stages these example plans. Read rows from −Z to +Z and columns from −X to +X before the generator rotates them to the cavern. `C` crate, `P` supply pack, `B` bedroll, `F` cold hearth, `T` torn banner, `A` shelter fly, `K` spilled cookpot, `.` clear. [layouts.lua](grug_probe_r91_art/layouts.lua) gives exact per-piece X, height above the base tread, Z and facedir. It is generated from [layouts.py](layouts.py).

```text
Barricade      Ledge        Scattered
...CCC...      .......      ....T....
.CC..TCC.      ....B..      .C.....C.
.CB.A.BC.      ...T.K.      ....A....
.........      .C..F.P      ...B..K..
....FK...      ..A....      ........C
.........      ....B..      ....F....
.CB.P.BC.      .......      .C....A.P
.CC...CC.                   ...C.....
...CCC...                   .........
```

- **Barricade.** Retain both three-cell breaks in the crate wall. Place the kettle one cell beside the fire and the fly against the back wall. Face the pack to −Z. Its interaction cell, one step towards the fire, stays clear.
- **Ledge.** Raise the disc of radius two around the hearth by one row. Set the pack at its far lip facing −X and the kettle off to one side. The snapped fly and a crate lie on the lower approach. Leave the direct line from the entrance and the pack's front free.
- **Scattered.** Work outwards from the existing stash and banner spots. Keep one fly near the rear and a second snagged to the side of the pack, with an empty front cell. Face the pack inwards. Leave the banner's creature spot free. Preserve the generator's seeded crate positions wherever they fit.

The pack alone offers supplies. Its paper has the highest value in the camp palette. Keep the hearth cold and the props unlit. Existing brimstone and the player's torch provide the lighting. New decor uses the air walking class. SHAPE owns the generator placements and its upgrade declaration.
