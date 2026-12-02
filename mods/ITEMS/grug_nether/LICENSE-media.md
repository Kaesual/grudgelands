# Media licenses — grug_nether

## The Nether's rock (Round 90 lane ROCK) — CC0 1.0

Original pixel art by Grudgelands, procedurally drawn from scratch with the
[ROCK generator](../../../tools/r90_rock/stone.py) (`tools/r90_rock/build.py --check`
reproduces the files). Each file is released under
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

| File | Material |
|---|---|
| `textures/grug_nether_brimstone_breccia.png` | Brimstone, its stairs and slab: angular clinker fragments and sulphur in the binder |
| `textures/grug_nether_border_rock_breccia.png` | The border chunk's rock: dark volcanic glass with shell fractures |

`textures/grug_nether_glowing_brimstone_breccia.png` (Round 90 GEN2, the glowing rock) is a
plain variant of the brimstone sheet, its cracks ember orange, made by
[tools/r90_gen/glow/texture.py](../../../tools/r90_gen/glow/texture.py) from the file above
(`--check` reproduces it); CC0 1.0 like it.

The two studies the user did not pick and the rejected predecessor are kept beside the
tool (`tools/r90_rock/studies/`), not shipped.

## Demonic lava (Round 91 lane LAVA) — CC BY-SA 3.0

| File | Derived from | Author | License | Modification |
|---|---|---|---|---|
| `textures/grug_nether_demonic_lava_animated.png` | `mods/BASE/default/textures/default_lava_source_animated.png` (Minetest Game `default`) | BlockMen | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) | every palette colour's hue turned by −30° (crimson); pixels and frames unchanged. Reproduced by [`tools/r91_lava/tint.py`](../../../tools/r91_lava/tint.py) (`--check`) |

## The Tithe Altar (Round 91 lane ALTAR) — CC0 1.0

Original pixel art by Grudgelands, drawn from scratch by
[`tools/r91_altar/altar_tex.py`](../../../tools/r91_altar/altar_tex.py) (`--check`
reproduces the files): basalt with crimson veins and a fixed noise, no outside source.
Each file is released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

| File | What |
|---|---|
| `textures/grug_nether_tithe_altar_side.png` | the altar's sides and bottom, its table's crimson edge |
| `textures/grug_nether_tithe_altar_front.png` | the front: the ember-lit coin slot under a branded yoke |
| `textures/grug_nether_tithe_altar_top.png` | the top: the lit bowl the coins go into |

## Places of the Nether (Round 91 ART)

Original work by GPT-6.2 Astra for Grudgelands, generated and painted from scratch by
[the place art builder](../../../tools/r91_art/build.py). All files in the table are
dedicated to [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

| File | Work |
|---|---|
| `textures/grug_nether_bone_deck.png` | Worn cortex with exposed trabeculae, periodic on both axes |
| `textures/grug_nether_bone_joint.png` | Rubbed shaft and porous articular end |
| `models/grug_nether_bone_rail.b3d` | Interlocking vertebral rail |
| `models/grug_nether_bone_rail_outer.b3d` | Convex elbow |
| `models/grug_nether_bone_rail_inner.b3d` | Re-entrant elbow |
| `models/grug_nether_bone_rail_end.b3d` | Cupped condyle |
| `models/grug_nether_bone_rail_tee.b3d` | Three-way vertebral joint |
| `models/grug_nether_bone_rail_cross.b3d` | Four-way vertebral joint |
| `models/grug_nether_bone_rail_post.b3d` | Isolated upright with a pair of cupped condyles |
| `models/grug_nether_bone_rib.b3d` | Bowed lower rib |
| `models/grug_nether_bone_rib_tip.b3d` | Upper blade |
| `textures/grug_nether_camp_kit.png` | Shared travel-kit atlas with wood grain, patched cloth, leather, rolled wool and a journal sketch |
| `models/grug_nether_crate.b3d` | Split slat barricade crate and its broken lid |
| `models/grug_nether_supply_pack.b3d` | Satchel with journal, torch bundle and stoppered bottle |
| `models/grug_nether_bedroll.b3d` | Kicked-back blanket and spiral roll |
| `models/grug_nether_fire_ring.b3d` | Cold ashes and charred sticks inside displaced stones |
| `models/grug_nether_banner.b3d` | Neutral ash pennant with its torn hem and cracked staff |
| `models/grug_nether_fallen_fly.b3d` | Loose shelter canvas on a snapped support |
| `models/grug_nether_spilled_pot.b3d` | Overturned cookpot, cup and spoon |
