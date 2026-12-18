# Biomes & Mobs — Catalog

**Living content catalog.** Named-zone geography is defined in
[world_zones.md](world_zones.md); biome properties, mobs, gathering, woods and
materials are specified below. This file says what each mob family is and
does; where it spawns is the zones' spawn recipes, the placement authority
([spawn_regions.md](spawn_regions.md)), and [zone_mobs.md](zone_mobs.md) is
the table generated from them, per zone and per family. Historical radial
geometry is archived rather than used as current placement authority. Future
depth-pulse and deferred content requirements remain explicitly separate from
delivered behavior.

## 0. Decided framework (recap, binding)

- Target surface model (`world_zones.md`): every named zone owns a fixed
  allowed-biome list and level range; outer race starts are 1–10, home zones
  11–20, heartland 21–30 and every frontier/contact zone 31–60. The complete
  38-zone palette is `world_zones.md` §8. No biome outside a zone's list may
  win there.
- Mob level comes from `grug_core.mob_level_at(pos)`: named-zone surface
  level plus the independent depth axis (`combat_stats.md` §3). Biome labels
  never hand-set a mob's level. In a zone with a spawn recipe the surface
  level is the spawn region's (§4.2;
  [spawn_regions.md](spawn_regions.md#one-level-truth)).
- Current spawn eligibility consumes `grug_zones.*` through the named-zone
  policy. Retired radial buckets have no compatibility path. Section 1 links
  the historical map evidence and the current geography/coverage authorities.
- Stats derived, never hand-rolled: **HP = 20+5L+0.66L²,
  raw dmg = 2+0.3L+0.005L², XP = 25+5L** (one kill equivalent, Round 28
  ruling 30; no further kill multiplier); Round 17 applies the startup
  `grug_mob_damage_scale` (default 1.5) exactly once to non-player damage.
  `combat_stats.md` owns settlement and exceptions. Elite armor 80
  (×3 HP, ×1.8 dmg, ×4 XP), rare armor 90 (×2.5 / ×1.4 / ×2), and the
  boss tier has a flat 100,000 HP (normal damage, XP and armor; the dragons
  only; 30,000 until Round 73). Speeds: aggressive **4.6**
  (4.4 until 2026-09-16,
  user ruling 2), heartland hunters 4.6
  (partly `dogshoot`), critters 3.4. One behavior verb per family;
  elites **and rares** telegraph (2 s wind-up, combat_stats §3); named
  rares broadcast. Implementation: `mods/ENTITIES/grug_mobs/levels.lua`
  (`TIERS`, `grug_mobs.tier_telegraphs`).
- **Player-tag drop rule** (combat_stats §3) applies to every drop
  table below.
- Identical base drops cross-continent: universal biomes are literally
  shared; race-flavored mirror biomes share drop tables ("same loot,
  different look" via trees/woods/tints — §3.2 lists the pairs). "Shared
  table" means the **base materials** (meat, the leather tier, the cloth
  tier) are the same item and the same chance on both sides; the **third
  slot is family-flavored** by design (§3.2).
- Aggressive nature mobs aggro on sight vs players AND NPCs; neutral families
  follow the fixed disposition contract below. Density target ~1
  visible mob per 15–20 m of wilderness travel.
- **Density is a per-zone budget** (Round 24 ruling 27, 2026-09-29;
  `mods/ENTITIES/grug_mobs/density.lua`): the zone budget is **15 by day,
  23 by night** (1.5 × the pre-Round-24 median area population of 10 / 15),
  times an optional per-zone multiplier `grug_mobs.ZONE_DENSITY` for later
  tuning. Since Round 28 the region spawner is what spends it: each kind's
  density class scales it, and the roster's roles share it (§4.2 Spawn
  regions, [spawn_regions.md](spawn_regions.md)). The Round 24
  per-point budget of the zone *palettes* (species sharing the budget by
  their row caps around an ABM spawn point) applied to no zone after the
  spawn recipes replaced the palettes (0 of 38 zones, its fixture retired),
  and Round 30 removed it with the surface ABM rows it governed (§4).
  Critters, underground rows, the water rows (Kraken, Reed Angelfish, since
  Round 51 the sharks and the Tide Goby), NPCs, authored
  guards, camps, patrols, kings, dragons, summoned/encounter adds, bosses and
  named rares are neither counted nor limited. An ordinary (non-critter) ABM
  row above the underground (its top above y = −1), today the Kraken's and
  the two sharks',
  keeps the Round 16 rule (1.3x
  attempt frequency and a nearest-integer 1.3x species cap); the Rift
  Spawn's surface row states its final numbers (§4).
- Target patch model: logical biomes vary only inside their zone-owned
  weighted palette. Fixed village/outpost/camp slots come from
  `world_zones.md` §§8/11; Elves keep tree-integrated settlements.

Stats quick reference (normal tier; compute, don't copy):

| L | HP | Dmg | XP | | L | HP | Dmg | XP |
|---|----|-----|----|---|---|----|-----|----|
| 5 | 62 | 3.6 | 50 | | 30 | 764 | 15.5 | 300 |
| 10 | 136 | 5.5 | 100 | | 45 | 1582 | 25.6 | 450 |
| 20 | 384 | 10.0 | 200 | | 60 | 2696 | 38.0 | 600 |

## 1. Named-zone biome placement

The current horizontal map, zone palettes and difficulty bands are defined in
[world_zones.md](world_zones.md) §§2/7/8. Logical biome properties live in §2
below; spawn eligibility also uses the current disposition, local-level and
regional-family rules in §0/§3/§4.

### 1.1 Geometry anchors

Use the fixed named-zone hubs and authored POI anchors in `world_zones.md`
§§7/8/12. No radial ring, mirrored rectangle or climate-selected capital anchor
is current placement authority.

### 1.2 Biome list

The zone catalog in `world_zones.md` §8 assigns the allowed logical-biome
palette. The material and vegetation catalog is §2 below. A logical biome may
occur in several zones without sharing their difficulty or settlement policy.

### 1.3 Surface projection

Section 2.1 owns the logical-biome surface projection; `world_zones.md` §§7/11
owns shore, hydrology and resource placement. Both deep-jungle and jungle-fringe
use canopy litter. `grug_badlands_east` remains the ochre component of the Troll
frontier and Stormscale palettes, not a transfer of Orc cultural ownership.

The coastal habitat follows the coastal belt (Round 51: 250-350 nodes wide,
`world_zones.md` §7.4); planned inland water keeps its
zone classification. Coral, kelp and wild-source details follow
`world_zones.md`'s Round 10 source/reef rules. The recipes' crab roles live
on sandy sea shore near water (§3.1, §4.2). Registered node/biome names
must resolve before they are used by ore or decoration definitions.

**Ground textures and nodes (Round 51,
[land plan](../planning/round51-land-plan.md) rulings 4–6).** The large
flat grounds wear 32 px textures, world-aligned over 2 × 2 nodes at 16 px
per node (`align_style = "world"`, `scale = 2`): the tops of silver, bone
and canopy litter, of the swamp's wet grass, wet mud and dry mud and of both
moss grounds, and every face of blight dirt, mesa clay, plain mud (the
rooted reeds' bed too), the clay bands and `default:sand` (retextured by
override, not a new node, so the crab's shore host stays; the rooted kelp
and waterweed beds match it). Sides stay 16 px: the litters' overlays, the
dry mud's side, the calm sides of wet grass and wet mud, and whole moss
sides for both moss grounds. The forest's `grug_nodes:dirt_with_moss` (moss
soil) wears a muted moss in place of the old bright one.
`grug_nodes:swamp_moss` is the swamp's own moss ground: the moss soil's
groups (soil, natural loose ground), it drops `grug_nodes:mud`, and it
hosts what the swamp's moss soil hosted (gathering sources, the bog ooze,
bog fowl and crocodile, spawn-region ground). The world generator lays it
where the swamp's ground mix laid the moss soil, which is now the elf
forest's alone ([world_zones.md](world_zones.md) §7.6). The badlands' clay bands
`grug_nodes:clay_band_ochre|sienna|chalk|umber` are loose ground like mesa
clay and drop `grug_nodes:mesa_clay`; they band the badlands' steep faces by
height (world_zones.md §7.6, "Steep ground"). Hanging moss is a run of the
continuous strand (`grug_trees:swamp_hanging_moss_strand`) above the tapered
end (`grug_trees:swamp_hanging_moss`): digging a piece turns the strand
right above it into the end and takes the pieces below it (each gives the
digger one Hanging Moss; a protected piece stays). Hanging moss comes back
only with its tree: it decays with the tree's wood, without a drop, and the
swamp tree has no sapling.

**Decorative plants carried (Round 70, [plan](../planning/round70-plan.md)
§2.3; this ends land plan ruling 11).** The land plants below, the swamp and
gravewood foliage, lianas and hanging moss, ferns and marram grass, the
freshwater waterlily and waterweed, seagrass and all five corals drop
themselves and can be placed. A variant drops the first of its kind, which
places any of them at random (ferns, lichen, seagrass); a strand drops its
end. Both reasons of the old rule stay answered: the tooltip of each says
"Decoration: no recipe uses it." and how it is placed, so nobody takes one
for a gathering source, and a stack is worth 1c (tier 1, sold in lots;
[economy.md](economy.md) §2), so nobody farms them. They carry no
`grug_gathering_source` group and no recipe takes them.
- *Ground plants* and *foliage* place like any node, under `is_protected`.
  Placed leaves do not decay (`default.after_place_leaves`).
- *Waterlily:* on source water (river water too), in the air above it.
- *Seagrass, waterweed:* the plant replaces a plain `default:sand` bed under
  source water, as the generator's does; seagrass needs 1 water node above
  the bed, waterweed 2 and grows 1–4 tall, always under the surface. Digging
  either leaves the sand bed (and no sand item).
- *Liana, hanging moss:* one carried piece is one node. It hangs as an end
  under a solid node or leaves; pointed at a run it joins that run's bottom
  and the old end turns into a strand. A placed piece does not decay, so it
  stays when the block above goes.
- *Placed plants are the same nodes as wild ones.* Nothing tells them apart
  and nothing needs to: the renewal counts both, only ever adds and never
  places in protected ground or a claim, with one exception: seagrass and
  kelp regrow in protected bay, belt and channel water
  (`grug_core.water_plant_renewal_allowed`), claims still refusing. For
  players, towns, landmarks and protected water refuse placing and digging
  alike, so seagrass and coral farther than 24 nodes off the coast stay out
  of reach.

**Land plants (Round 51 lane LP, picked in the land viewer).** Decoration
only: none glows (land plan ruling 10), and none shares a name or a texture
with a gathering source.
- *Lianas* hang under jungle and kapok leaves like the hanging moss: the
  continuous strand `grug_trees:liana_strand` above the end
  `grug_trees:liana`, the same dig rule, decaying with jungle wood. The
  tree carries them (`wp40/tree_templates.lua` `LIANAS`): under about one
  in eight leaf cells with a free cell below, a run of 2–6, ending at least
  two nodes above the foot's ground and within the leaf decay reach (3) of
  the tree's wood, the same on world trees, grown saplings and town trees.
  They come back only with their tree (a sapling grows its own).
- *Flowers* (`grug_nodes:flower_*`): ruby fan, ember star and violet fan
  (strong colours) in the jungle, blush star, lilac bells and cream cups
  (pastels) in the elf and deep forests.
- *Alpine plants* (`grug_nodes:alpine_cushion`, `alpine_windshrub`) and
  *lichen* (`grug_nodes:lichen_carpet`, `lichen_carpet_b`: a 1/16 carpet
  drawn with alpha clip) in the crags and pine hills, the lichen in small
  patches on gravel and stone.
- *Bushes:* the jungle's large-leaved bush and the badlands' withered bush
  are default's bush and acacia bush shapes wearing
  `grug_nodes:jungle_bush_leaves` and `grug_nodes:withered_bush_leaves`;
  the foliage decays with the stem, without a drop.
- Papyrus stays default's (it drops itself, for paper).

### 1.4 Settlements

Settlement positions use the fixed POI slots in `world_zones.md` §§8/11;
architecture and current composition are in [settlements.md](settlements.md).
The former jittered-grid settlement probabilities are retired.

The approved elven village direction remains tree-integrated: great silverwood
with a 2×2 trunk, 14–18-node height, platform at 8–10 nodes, hut, ladder/rope
and lanterns; ground-level fences and lamps. The original 12×12 fitting pad and
one-to-two/four-to-five-tree composition examples are preserved in the archive
for future village authoring, subject to the current fixed slot/envelope rules.

### 1.5 Coverage and evidence

Biome hosts, named-zone eligibility, local level and day/night roles must be
checked together when changing a spawn roster. A shared top node alone proves
neither regional tint correctness nor complete spawn coverage. Historical
ring-cell measurements do not certify current named-zone density or coverage.
Current map acceptance requirements remain in `world_zones.md` §14.

The retired cuboid registrations, carve experiments, climate measurements and
ring coverage matrices are preserved in
[the world-design archive](../archive/design/world-historical.md). They are
historical evidence, not instructions to restore the old map.

## 2. Per-biome specs (surface, flora, gathering)

Gathering split (professions.md §2), **revised 2026-08-07 — the herbs
split in two**:

| Marker | Who may gather it | Farmable |
|---|---|---|
| `[food]` | everyone | yes — a crop ([farming.md](farming.md)) |
| `[food found-only]` | everyone | **never** — found in the world, never grown |
| `[herb Tn]` | **healing herb** — Alchemy only, tier n | **never** |
| `[spice Tn]` | **spice**, tier n — everyone gathers it, *used* by Alchemy **and** by Cooking | **never** (Round 48 ruling 5: spices stay gather-only) |

Both plant lines keep the same three tiers, and each line has exactly one
plant per tier, reachable on both continents. Since Round 60 the Alchemy
herbs follow the level bands of the recipe tiers that use them (T1 from
level 1, T2 from 11, T3 from 21): gravemoss T1 in levels 1–30, sunleaf T1 in
1–20, dragonweed T2 in 11–40 and crimson lotus T3 in 21–60 (`world_zones.md`
§11: every race's own zones up to level 20, each faction's half of the
continent from 21 to 40, the fronts from 41); the spices marshbloom T2
(21–30) and stormkelp T3 (41–60) are unchanged.

**Where the line runs**: the line is told by the plant more than by the
ground. Since Round 60 the T1 herbs grow on the six home biomes' soft
ground, because every start zone needs them; dragonweed keeps the stone,
clay and dead wood and adds the 11–20 zones' main grounds; crimson lotus
keeps the jungle floor and adds the deep forest and the swamp
(`world_zones.md` §11); marshbloom keeps the marsh and stormkelp the shore.
No herb or spice is farmed (Round 48 ruling 5), so Cooking's crops never
touch alchemy's supply.

**Farming and claims**: inside an active Claim Stone claim (`housing.md`;
world integration summary in `world.md` §5) only the owner and players with
the Everything permission can dig or harvest a crop; harvesting counts as
digging. Only cooking ingredients are cultivated: the
`[food]` line of this section, never a `[spice Tn]`, `[herb Tn]` or
`[food found-only]`. The "Farmable" column above is therefore
also the cultivated plant set. Round 48 made Melon and Mushroom crops and
kept every spice gather-only.

The table describes biome vegetation identity. Exact gathering sources and
the eighteen cultivated families follow §2.2 and `world_zones.md` §11 plus
its Round 10 source rules; farming and Cooking are no longer a future-only
placeholder.

| Biome | Trees / schematics | Ground cover & gathering | Notes |
|-------|--------------------|--------------------------|-------|
| grug_meadows | apple (generated) sparse (fill 0.0015), bush | grass 1–5, flowers; wild potato + corn patches `[food]`, apples `[food]`; sunleaf `[spice T1]`, gravemoss `[herb T1]`, dragonweed `[herb T2]` (in their zones, Round 60) | fields/roads near settlements (WP13) |
| grug_pine_hills | pine (generated; two rows) (fill 0.006) | ferns; wild berries (blueberry bush) `[food]`; gravemoss `[herb T1]`, sunleaf `[spice T1]`, dragonweed `[herb T2]` (in their zones) | scattered boulders (deco) |
| grug_elf_forest | silverwood + apple mix (generated) (fill 0.007) | pale grass, pastel flowers (Round 51); wild berries `[food]`; sunleaf `[spice T1]`, gravemoss `[herb T1]`, dragonweed `[herb T2]` (in their zones) | great-silverwood only via settlement schematics |
| grug_deep_forest | apple + aspen (generated) dense (fill 0.02), fallen logs (apple_log.mts) | ferns, mushrooms `[food]`; dragonweed edge `[herb T2]`; crimson lotus `[herb T3]` (in its zones, Round 60) | dark, high tree density |
| grug_crags | pine (generated) above y 60, else bare | gravel/stone tops, snow above the snow line (y 280 ± its field, [world_zones.md](world_zones.md) §7.6); dragonweed `[herb T2]`; lichen patches and alpine plants (Round 51) | band-specific nature biome (Dwarf area only) |
| grug_savanna | acacia (generated) sparse (0.002), dry shrubs | dry grass 1–5; wild corn patches `[food]`; sunleaf `[spice T1]`, gravemoss `[herb T1]` (in their zones) | waterhole ponds (deco) |
| grug_badlands (+ `_east`) | large_cactus, dead shrub, withered bush (Round 51) | mesa clay banding (stratum deco optional); dragonweed `[herb T2]` | Orc back country **plus the Troll east wing** since WP36 (§1.3) — the mirror of the deep forest's east wing, not a band-specific biome any more |
| grug_blight | gravewood (generated: bent dead branches, sparse grey leaf remnants) sparse | grey grass tufts, the land kit's bone finds, graveyards and ruins (§2.1); gravemoss `[herb T1]`, sunleaf `[spice T1]`, dragonweed `[herb T2]` (in their zones) | fireflies/wisp particles optional |
| grug_bone_forest | gravewood (generated) dense (fill 0.015), the land kit (§2.1) | mushrooms `[food]`; dragonweed `[herb T2]` | shares deep-forest drop tables (§3.2) |
| grug_jungle_edge | jungle tree (generated) (0.008) | jungle grass; wild bananas? → wild melon `[food]` (BASE-compatible); sunleaf `[spice T1]`, gravemoss `[herb T1]`, dragonweed `[herb T2]` (in their zones) | |
| grug_deep_jungle / grug_jungle_fringe | jungle tree + kapok (generated) (0.025; kapoks everywhere except zones of mountain relief); large-leaved bushes; papyrus at the warm shores (§2.1) | lianas, ferns and strong-coloured flowers (Round 51); crimson lotus `[herb T3]`; wild cocoa `[food found-only]` — **level-51–60 zones only** (§2 tightening 2026-08-13); wild melon `[food]` | same flora, roster and ground: `grug_nodes:dirt_with_canopy_litter`, shipped as the fringe's top node by WP40 R7 (`r7_r6_manifest.lua`); only `grug_jungle_edge` still uses rainforest litter |
| grug_swamp | swamp trees (generated, gravewood wood, olive leaves, hanging moss, short stilts; Round 47), dead bush (no papyrus since Round 51: the reeds and cattails do that job) | reeds, cattails, waterlilies, moss carpets, ferns, tall grass; marshbloom `[spice T2]`; mushrooms `[food]`; crimson lotus `[herb T3]` (in its zones, Round 60) | shallow water pools 1–2 deep (mud floor), Round 47 |
| grug_beach | — | marram on dry sand (Round 51, every biome's sand shore); rock salt crust on coast-zone beaches `[found-only salt, inedible]`, regrowing in the wild (Round 48) | Stormkelp uses the cross-biome near-water predicate below, not a beach-only row. |
| war-coast overlay | local band biome | battlefield decos: broken carts, bone piles, burnt patches (schematic decos) | no separate biome (decided); decoration set ships with WP13's schematic pass |

### 2.1 WP40 surface and deterministic decoration projection

The following table is the binding WP40 surface projection. It promotes the
normalized preflight table's WP18 migration-baseline top/filler values and
depths into target parameters, including its target-confirmed canopy-litter
correction for both deep-jungle logical IDs. Shore and bed spans remain owned
by the accepted R3/R5 vertical operations; the table chooses their material
only.
`grug_crags_snowy` adds `default:snow` as dust on an exposed dry top; every
other biome gets a snow cap and a patchy dust band only near and above the
snow line ([world_zones.md](world_zones.md) §7.6).
Planned hydrology uses `default:river_water_source`; all other authored water
uses `default:water_source`. A logical biome not in this complete table is a
contract error rather than a fallback to an engine biome.

| Logical biome | Top / depth | Filler / depth | Shore and bed | Deterministic R6 decorations (`fill_numerator/fill_denominator`) |
|---|---|---|---|---|
| `grug_meadows` | `default:dirt_with_grass` / 1 | `default:dirt` / 3 | `default:sand` | apple tree `3/2000`; bush `1/250`; each grass 1–5 `3/50` |
| `grug_pine_hills` | `default:dirt_with_coniferous_litter` / 1 | `default:dirt` / 3 | `default:gravel` | pine tree `1/250`; small pine `1/500`; pine bush `3/500`; blueberry bush `1/1000`; each fern 1–3 `1/50`; land kit: boulder `1/500`, cairn A `1/4000`, cairn B `1/4000` |
| `grug_crags` | `default:gravel` / 1 | `default:gravel` / 2 | `default:gravel` | snowy pine `1/500`, only at `surface_y >= 60`; pine bush `3/500` on gravel, shrub band only; land kit: boulder `1/500`, cairn A `1/4000`, cairn B `1/4000`; Round 51 (also in the pine hills): alpine cushion and windshrub `1/80` each on gravel and the pine hills' soils; lichen a and b `1/14` each on gravel and stone inside a lichen patch (a centre in one of 450 columns, every column within 2 of it) |
| `grug_crags_snowy` | `default:snowblock` / 1, about a tenth `default:ice` in patches (Round 51) | `default:gravel` / 2 | `default:gravel` | land kit only: dead snow-covered pine `1/400`; boulder `1/500`, cairn A `1/4000`, cairn B `1/4000` |
| `grug_elf_forest` | `grug_nodes:dirt_with_silver_litter` / 1 | `default:dirt` / 3 | `default:sand` | silverwood via replaced aspen tree `1/200`; apple tree `1/500`; bush `1/250`, shrub band only; each grass 1–3 `1/50`; land kit: fallen silverwood log `1/3000`, ruin `1/6000`, statue `1/10000`; Round 51 (also in the deep forest): each pastel flower `1/300` on the fertile palette |
| `grug_deep_forest` | `grug_nodes:dirt_with_forest_litter` / 1 | `default:dirt` / 3 | `default:sand` | apple tree `3/250`; aspen tree `1/125`; fallen apple log `1/1000`; bush `1/250`, shrub band only; each fern 1–3 `1/50`; land kit as the elf forest |
| `grug_swamp` | `grug_nodes:mud` / 1, mixed with `grug_nodes:mud_dry`, `grug_nodes:mud_mottled`, `grug_nodes:mud_with_wet_grass` (Round 47) and `grug_nodes:swamp_moss` (Round 51) | `grug_nodes:mud` / 2 (3 under a pool) | `grug_nodes:mud` | dry shrub `1/250`; Round 47: swamp tree `1/120` on every swamp ground; tall grass 3–5 `1/9` each and junglegrass `1/20` on wet grass (a quarter on the muds); ferns 1–3 `1/14` each on the swamp moss; moss carpet `1/16` on the muds. The pools, the waterlilies on them, reeds rooted in their beds and the bank's reeds, cattails and carpets come from the swamp pass (`wp40/swamp_writer.lua`) |
| `grug_savanna` | `default:dry_dirt_with_dry_grass` / 1 | `default:dry_dirt` / 3 | `default:sand` | acacia tree `1/500`; acacia bush `1/250`; dry shrub `1/250`; each dry grass 1–5 `3/50` |
| `grug_badlands` | `grug_nodes:mesa_clay` / 1; steep faces banded by height with the four clay bands (Round 51) | `grug_nodes:mesa_clay` / 3 | `default:gravel` | large cactus `1/1000`; dry shrub `1/125` (both on mesa clay, not on a band); land kit: bone find `1/1500`; withered bush `1/150` (Round 51) |
| `grug_badlands_east` | as `grug_badlands` | `grug_nodes:mesa_clay` / 3 | `default:gravel` | large cactus `1/1000`; dry shrub `1/125`; land kit: bone find `1/1500`; withered bush `1/150` (Round 51) |
| `grug_blight` | `grug_nodes:blight_dirt` / 1 | `default:dirt` / 3 | `default:gravel` | gravewood `3/2000`; dry shrub `3/200`; the undead land kit (below) |
| `grug_bone_forest` | `grug_nodes:dirt_with_bone_litter` / 1 | `default:dirt` / 3 | `default:gravel` | gravewood `3/200`; dry shrub `3/200`, shrub band only; the undead land kit (below) |
| `grug_jungle_edge` | `default:dirt_with_rainforest_litter` / 1 | `default:dirt` / 3 | `default:sand` | jungle tree `1/125`; junglegrass `1/25`; land kit: fallen kapok log `1/2500`; the jungle's Round 51 rows (deep jungle row) |
| `grug_deep_jungle` | `grug_nodes:dirt_with_canopy_litter` / 1 | `default:dirt` / 3 | `default:sand` | jungle tree `1/50`; emergent jungle tree `1/200`; junglegrass `1/20`; land kit: fallen kapok log `1/2500`; Round 51 (all three jungle biomes, on the fertile palette): each fern 1–3 `1/75`, each strong flower `1/300`, large-leaved bush `1/250` (default bush with jungle bush leaves, shrub class) |
| `grug_jungle_fringe` | `grug_nodes:dirt_with_canopy_litter` / 1 | `default:dirt` / 3 | `default:sand` | jungle tree `1/50`; emergent jungle tree `1/200`; junglegrass `1/20`; land kit: fallen kapok log `1/2500`; the jungle's Round 51 rows |
| `grug_beach` | `default:sand` / 1 | `default:sand` / 2 | `default:sand` | land kit: driftwood `1/360`; each marram 1–3 `1/27` (the sand shores' rows below) |

**Sand shores (Round 51 lane LP).** Dry sand above the water (the coast rule,
in any biome) hosts two rows of their own, on sand only: papyrus `1/5` as a
plain stack of 2–4 (a class-3 simple row, no pedestal) on a root beside
standing water, a wet column (sea, bay, lake or river) within two nodes
whose surface lies 0–3 below the root's ground, in the warm biomes (the
three jungles, the savanna and both badlands); and each marram grass 1–3
`1/27` where no wet column lies within 3, in every biome but the swamp. The
shore and patch tests are the vegetation rule's (`habitat_registry.lua`
`water_beside`, `dry_shore`, `rock_patch`), so renewal asks the same.

Every decoration root requires `surface_y >= 1`. Every density above is the
catalog density; altitude, snow and the forest field scale it per column
(Round 23 Phase 2, [world_zones.md](world_zones.md) §7.6: tree line, shrub
band, snow line, groves and clearings, deep forest and deep jungle trees
×1.5). The four "shrub band only" rows grow nothing below the tree start. Template schematics are
centred in x/z and rotate by a domain-separated choice among 0/90/180/270
degrees. The blueberry bush and fallen apple log use y offset +1; the log is
centred only in x and replaces its unavailable brown mushroom with `air`; all
other schematic offsets are zero. The kapok grows everywhere except in zones
of mountain relief (Round 22 D37; the natural jungle spans y 0–400). The
manifest still names these two site rules by their flat-world tokens
(`surface_y_at_most_32`, `surface_y_1_to_4`); `r6_planner.lua` reads them as
the rules above. Every dry shrub has exact `param2 = 4`.

**The trees are generated per world** (Round 47 rulings 1–3; the approved
concept is `tools/r46_tree/concept/DESIGN.md`). The fifteen tree rows
(apple, aspen, silverwood, jungle tree, kapok, pine, acacia, gravewood and
the swamp tree)
name a species of the seeded generator (`wp40/treegen.lua`), not a
schematic. Every world builds its own variants of each species from its
seed at every server start: 32 per species, 16 kapoks
(`wp40/tree_templates.lua`); a tree candidate takes one variant and one
quarter turn by an integer hash of its root. Wide trunks (2 × 2, 3 × 3) stand on one
buried layer, so a gentle slope shows no gap under a corner. A leaf that
would hit the ground is left out; every wood cell needs free space, as
before. Generated trees interleave their crowns: a tree reserves only its
own wood and leaf cells, wood never lands on another decoration's wood or
box, a leaf on another tree's leaf is left out (the first stays), wood may
take another tree's leaf, and two generated trees of one mapchunk keep
their roots 4 nodes apart (`TREE_SPACING` in `r6_settlement.lua`, the
forest density parameter). Every tree still lies wholly inside its
mapchunk, so no crown is cut at a border. Roots (apple and jungle on some 2 × 2 trees, every kapok) are placed
run by run where each cell has ground right under it at the foot and none at
the foot's level, never where the ground falls away or rises. Kapok grows
from jungle wood; silverwood and gravewood are their own species with their
own nodes. Leaves decay within radius 3 of wood; the gravewood's grey leaves
drop themselves when dug (§1.3, Round 70) and nothing when they decay. Saplings grow the generator's tree of their species too (§5).
Simple variant ranges above mean one independently settled entry per named
variant at the displayed fill.

**The land kit** (Round 51, land plan rulings 7–9 and 12–14; the user's
picks in the land viewer, `tools/r47_sw/land.js` `ITEMS` and
`DESIGN.md` "Round 51"). Small structures stand in the wild at the
viewer's guide densities (per column of the biome's host ground):

| Zone (biomes) | Structure and catalog density |
|---|---|
| Undead (`grug_blight`, `grug_bone_forest`) | bone find `1/2000`; wild graveyard `1/5000` (2–6 crooked gravestones a fifth fallen and a fifth sunken, a fence remnant on 0–2 sides; every world its own); fallen gravewood log `1/5000`; gravewood stump `1/4000`; mossy ruin remnants `1/8000`; grave mound `1/8000`; mourner statue (or its bust or base alone) `1/10000`; obelisk `1/10000`; ruin column `1/12000`; sunken ruin corner `1/12000`; broken arch `1/14000`; crypt doorway `1/16000` |
| Dwarf (`grug_crags`, `grug_crags_snowy`, `grug_pine_hills`) | boulder of 2–4 stone and mossy cobble `1/500`; cairn A (cairn stone courses and cap) `1/4000`; cairn B (the trees' base, branch and twig shapes in stone) `1/4000`; dead snow-covered pine `1/400` (snowy crags only) |
| Orc (`grug_badlands`, `grug_badlands_east`) | bone find `1/1500` |
| Elves (`grug_elf_forest`, `grug_deep_forest`) | fallen silverwood log `1/3000`; ruin pieces of silver sandstone `1/6000`; decayed statue (veiled head, broken torso) `1/10000` |
| Jungle (`grug_deep_jungle`, `grug_jungle_fringe`, `grug_jungle_edge`) | fallen kapok log `1/2500` |
| Beach (`grug_beach`) | driftwood (a log, now and then a forked branch) `1/360` of the beach's columns (the viewer's `1/120` of the sand near the water) |

A bone find is one piece of the skeleton set (humanoid skull, horned
animal skull, ribcage, small animal's spine, scattered long bones,
splinters), or now and then a pair (a skull with its ribcage or spine),
turned at random: rare, and never one picture repeated. Each structure is
built per world from its seed like the trees (`wp40/kit_templates.lua`,
16 graveyards, 32 bone finds, 8–16 variants of the rest) and turned per
placement. Every piece follows its own ground one node up or down; a piece
spanning columns (a log's first three nodes, a crypt post with its lintel)
lies level. The core pieces (a graveyard's first stone, a crypt's doorway
and posts, an arch's piers, both nodes of a grave mound) must stand or the
structure is not placed; the others (a further stone, a wall column of a
ruin, a fence post, the second piece of a pair) drop out where the ground
does not allow them, so nothing floats; a sunken course takes its own
column's dry top, never a bed under water. The kit keeps
off settlements, roads, POIs and water (the trees' exclusions) and needs
its whole footprint inside one mapchunk. The rows have no altitude or
forest factor and stand on snow; they are no vegetation and never renew.
Every block drops an ordinary block (ruling 7): ruins, boulders, plinths,
logs and fences are default blocks and drop themselves (stone drops
cobblestone); the props (`grug_nodes`: gravestones, cairn stones, statue
pieces, the obelisk's tip, driftwood) drop cobblestone, stone, silver
sandstone, wood or a stick; the bone pieces drop nothing. The bone pile
keeps its name as the scattered long bones (ruling 9); its two simple rows
(blight `1/500`, bone forest `1/250`) are gone.

Candidate cells are globally anchored 16-column squares. Deterministic
per-world placement and rotation replace engine randomness and the legacy
emergent-tree `sidelen = 80`; the code specifies the hashing and ranking
(an integer placement hash since Round 49, `wp40/r6_hash.lua`). A
decoration is placed only when its whole rotated footprint lies inside the
80-node chunk of its root, so tall trees thin out in bands along chunk
borders (docs/research/wp40-simple-map-r6-contract.md §8.2, "Treeless
bands"). Emergent/other
large templates settle first, followed by ordinary trees, simple multi-node
trunks and ground cover. Wrong hosts,
exclusions, clearance or collisions reject without movement, retry or
fallback placement.

R6 emits no placeholder for meadow flowers, Elf white flowers, Pine Hills
boulders, Blight grey-grass tufts or optional Swamp willow/gravewood retint.
It also does not add herbs, spices, crops, found-only foods, battlefield
dressing or any other optional decoration; their owning packages remain
unchanged.

### 2.2 WP33 gathering-source contract (decided 2026-08-31)

WP33 adds exactly twelve one-cell natural sources through WP40's `P9G` tail.
P9G runs after R6 P9 in the same private buffers and single VoxelManip commit.
It never overwrites, moves, retries or refills a rejected root. Every accepted
source is a low hand-gathered node and drops exactly one stable raw item; the
three healing herbs first pass the fail-closed Alchemy authorization below.
The exact named-zone and host rosters are `world_zones.md` Section 11; density
is over eligible root columns, not all map columns.
Rock Salt retains exactly Gravesalt, Stormscale and Wyrmglass. Round 70 (the
user, 2026-11-07): it grows on the whole logical Beach of the three zones, on
sand, gravel or stone, and never touches water. The final P7 support must match
one of the hosts. Density is per eligible column, so a shore rule alone left a
source with too few columns; see the census in
[round70-plan.md](../planning/round70-plan.md) §2.1.

The densities below are the catalog's. The world generates each source at half
of it, except Rock Salt (`habitat_registry.lua` `initial_denominator`,
[farming.md](farming.md) "Initial wild population"): Stormkelp at 1/256 and
Wild Cocoa at 1/1024 (Round 70).

| Source | Exact opportunity density | Classification | Farmable (Round 48) |
|---|---:|---|---|
| Stormkelp | 1/128 | universal spice T3 | no |
| Potato | 1/256 | universal food | yes |
| Corn | 1/256 | universal food | yes |
| Sunleaf | 1/384 | universal spice T1 | no |
| Mushroom | 1/384 | universal found-only food | yes |
| Gravemoss | 1/512 | healing herb T1 | no |
| Marshbloom | 1/512 | universal spice T2 | no |
| Melon | 1/512 | universal food | yes |
| Wild Cocoa | 1/512 | universal found-only food | no |
| Dragonweed | 1/768 | healing herb T2 | no |
| Crimson Lotus | 1/1024 | healing herb T3 | no |
| Rock Salt | 1/1024 | universal found-only food | no |

The classification column is the WP33 catalog's, whose fields are hashed into
the mapgen manifest and stay as they are; the farming status is the last
column (Round 48: Mushroom became a crop, the three spices stay gather-only).
Every source renews in the wild ([farming.md](farming.md)), Rock Salt since
Round 48 at its full initial density.

The complete gathering population is closed at **20 identities**: these twelve
new P9G sources and eight existing R6 sources (Apple, Blueberries, Oak, Mountain
Pine, Silverwood, Spikethorn Acacia, Kapok and Gravewood); the six cultural
sources were removed in Round 33. A reused tree or bush is not placed a second
time.

`grug_gathering` owns exactly one registration seam for healing herbs. Before
WP10 provides it, all three herbs are visible but cannot be removed or yield an
item. Later only `grug_jobs` may register the authorizer and read profession or
recipe-book state. Missing, throwing or malformed authorization fails closed;
spices and foods never call this seam.

**Healing herbs** (Alchemy only, never farmable; both continents reach
every tier — see §6; Round 60: in their tiers' level bands,
`world_zones.md` §11): **gravemoss T1** (the six start zones, Copperfell
Foothills, Mournfen, Whitebridge Shire, Whispering Reedlands; the six home
biomes), **dragonweed T2** (every 11–20 zone, Frostbarrow Shelf, Ossuary
Reach, Ashenward March, Bannerbreak Mesa; crags, badlands, the forests, the
home biomes), **crimson lotus T3** (Whitebridge Shire, Whispering
Reedlands, Glassroot Wilds, Thunderroot Wilds, The Broken Causeway, The
Skyglass Canopy, Stormscale Summit; deep forest, jungle floor, swamp).

**Spices** (gathered by everyone, used by both Alchemy and
Cooking — which costs no main slot — and never farmed, Round 48 ruling 5):
**sunleaf T1** (the six start zones and every 11–20 zone, on the six home
biomes, Round 60), **marshbloom T2** (swamp), **stormkelp T3** (the exact
near-water predicate in `world_zones.md` §11). Marshbloom sits on the swamp's
mud; Stormkelp's natural source grows on sand, gravel or stone within ten nodes
of water and at most four above it in its five named zones, in any biome
(Round 70).

**Cooking supply, checked against the cooking tiers** (cooking keeps its
own T1–T6 recipes, `items_crafting.md`; the tiers tie to
the region an ingredient comes from):

- Low and middle tiers come out of the settled zones and the swamp:
  potato, corn, apples, berries, melon, mushrooms, sunleaf, marshbloom,
  plus meat and fish from anywhere.
- **T6 needs ingredients from level 50+ ground, and the 51–60 zones
  do carry them**: **wild cocoa places only in the level-51–60
  jungle-palette zones** (tightened 2026-08-13 so the T6 gate claim is
  literally true — today exactly The Skyglass Canopy on the shared
  contested front, both factions on foot, plus Stormscale Summit as the
  island bonus; the WP40 authored surface pass owns the zone binding),
  **stormkelp** (41–60) and **rock salt** (51–60) on the coast-zone
  beaches, and the meat of the 51–60 zones' jungle ape and panther (The
  Skyglass Canopy, Stormscale Summit) and plaguehide bear (Gravesalt
  Escarpment; [zone_mobs.md](zone_mobs.md)). Every one of them is reachable
  by both factions
  (§6) — every level-41+ zone is contested and shared — so neither
  faction is cut off from the top of the cooking ladder.
- **Deliberately found-only** (never a crop): wild cocoa and inedible rock
  salt (mushrooms became a crop in Round 48; rock salt regrows in the wild
  since then). That keeps the top of the cooking ladder a reason to
  travel, and it keeps a tier unlock ("find cocoa in the jungle") usable
  as a quest goal.

## 3. Mob roster

Per family: ONE verb, level = `mob_level_at(spawn)`, stats from
formulas, speed per combat_stats. `[leather]` marks a leather drop.
Drop chances in mobs_redo format (chance N = 1/N). Working item names —
final naming in items_crafting.md. All aggressive mobs:
`pathfinding = 1`, `group_attack` per verb. Disengagement follows
`combat_stats.md` §4: free-roaming mobs use the ambient pursuit policy (a
15-second incoming-damage clock plus target movement, then the run home;
no distance give-up, no soft de-aggro), while camp members, guards, rares and
other bound actors keep the 25 m soft de-aggro, the 45 m give-up and their
leash. Every one of them gives up a target it cannot reach after three
failed path searches in a row, also a target it can see (Round 30 and
Round 42, `combat_stats.md` "Unreachable targets are given up"; the dragons
only wait and their arena edge ends the fight, the kings only drop the
target). Idle, a
free-roaming mob wanders within 32 nodes of its spawn point
and roams at a calm walk (Round 24); an idle aggressive one also probes
every 4–5 seconds eight points on a ring at its view range and walks away
from roads, bridges, villages, start towns, capital cities and (Round 69)
active Claim Stones among them (Round 28 ruling 2, `combat_stats.md` "Road and
town push"), never during a fight.

**Natural spawn and unload distances:** an ordinary `mobs:spawn` row refuses
positions within **24 nodes** of any connected player. An unload-eligible mob
within **48 nodes** of any player never despawns. At **128 nodes** or farther it
despawns on unload; between 48 and 128 nodes the unload chance rises linearly
from 0 to 1. Distance is three-dimensional and the nearest player wins. NPCs,
tamed mobs, attacking mobs and mobs with `lifetimer >= 20000` retain their
existing exemptions. `remove_far_mobs = true` owns this distance policy;
`mob_expire()` does not run in that mode. A server shutdown makes no unload
decision (Round 37): the engine saves the objects after the players are
gone, so the decision would cull every eligible mob; a restart keeps the
world's mobs. mobs_redo's active-mob limit (`mob_active_limit`, 600 in the
game's `minetest.conf`) refuses ordinary spawns and removes an ordinary mob
that reactivates at the limit; **authored actors** — every NPC (residents,
guards, kings, Generals, captains, traders), the dragons, the rift boss,
named rares and leaders — neither count against it nor are removed by it
(`mobs/api.lua` `grug_authored`). The distance model follows the pinned
VoxeLibre boundaries: its natural-spawn shell is 24–128 nodes
(`reference_projects/VoxeLibre/mods/ENTITIES/mcl_mobs/spawning.lua:60-64,394-453`)
and its nearby-player lifetime refresh uses 47 nodes
(`reference_projects/VoxeLibre/mods/ENTITIES/mcl_mobs/api.lua:451-460`).

### 3.0 Critters vs. passive prey vs. enemies (decided 2026-08-08)

Idle and freely roaming ground mobs and NPCs choose only motion whose existing
bounded forward probe finds a descent of at most one node. This cheap local
guard keeps ambient populations out of ravines without adding wide scans or
full pathfinding. Combat, fleeing, authored patrols and scripted return routes
retain their separate movement contracts.

Ground-support checks pass through harmless non-walkable vegetation and require
actual walkable support within the allowed descent. Plants themselves are
neither support nor a cliff; vegetation over a deep drop remains unsafe.
Unknown/unloaded nodes and dangerous ground remain unsafe. The same rule
applies to combat pursuit and the bounded lateral escape probe.

Three behaviour classes, not two. The split is by **size and role**, not by
who runs away:

**Critters** — *small* animals only: **rabbit, hare, parrot, gull**, plus
the four additions the 2026-08-08 asset survey found on disk: **Cave Bat**
and a **cave crawler** (both `underground` — the caves had no critter at
all), **Bone Weevil** (bone forest + blight, the "creepy" biomes, day) and
**Bog Fowl** (swamp, day). The **Carrion Crow is deliberately NOT a
critter** — it is the last feather source and a common daytime animal of the
31–60 zones ([zone_mobs.md](zone_mobs.md)), so it moves to the passive-prey
class below instead (same mesh, ~1.0 nodes tall). The critters are scenery
with a use, not content:

- **Always level 1, always 1 HP**, whatever the level field says at their
  position. This is the second documented exception to §0's "stats derived,
  never hand-rolled" rule (after the Kraken's fixed L70) and it is
  implemented as a **`critter` tier** in the level engine, not as a
  hand-set stat in a def.
- **0 XP.** Critters are food-bearing scenery, never an XP farm.
- **No nametag** (Round 67 ruling 25): scenery needs no name over its
  head; the target frame still names a critter that is looked at.
- **They drop FOOD only** — meat, nothing else. No leather, no feather, no
  crafting ingredient of any kind. Rationale: a food item is a welcome
  snack on the road but never a farm target, so a player with a full larder
  stops killing them automatically. This is what fixes their loot-table
  "value as an enemy".
- **No fall damage.** At 1 HP any 7-node fall is lethal (mobs_redo
  charges `d − 6`), which would quietly delete the population in exactly
  the hilly terrain where a travelling player wants a snack. They drop
  nothing without a player tag anyway, so there is no exploit either way.
  **The field must be written `false`, not `0`** — mobs_redo tests
  `if self.fall_damage` (`mods/ENTITIES/mobs/api.lua:2874-2923`) and every
  number is truthy in Lua, so `fall_damage = 0` is a silent no-op. Earlier
  revisions of this section printed `0`; the tier writes `false`.
- **Never elite or rare.** The level engine's telegraph gate must be a
  *positive* elite/rare test — a `tier ~= "normal"` test would give a
  rabbit a 2 s wind-up and a ×3 cone hit.

**How the tier is expressed** (WP36, `grug_mobs/levels.lua`): the `TIERS`
table gains a `critter` row that opts out of the multiplier model with FLAT
values (`hp_flat = 1`, `xp_flat = 0`) plus a fixed `level = 1`, so
`normal`/`elite`/`rare`/`boss` use the shared formulas — a flat
value replaces the formula for one stat and leaves the other two alone.
Damage stays formula-derived even for a critter: it never attacks, so the
number is never read, and a third exception would be noise. `fall_damage`
is normalized into the def at registration time, next to `armor` and for the
same reason (mobs_redo copies an explicit def-field whitelist, and a nil
there falls through to its default of `true`). The telegraph gate is a
positive `telegraph = true` flag on the elite and rare rows, asked through
one predicate (`grug_mobs.tier_telegraphs` in `levels.lua`) that both the
`do_custom` gate and `telegraph_tick` call, and `set_tier` refuses to promote a
critter at all.

**Passive prey** — the *large* grazers: stag, gaunt stag, zebra, mountain
ram, **plus the Carrion Crow**. They are ordinary mobs in every mechanical
respect — **level from the field, HP and XP from the formulas, leather drops
kept** — with one behavioural difference from the aggressive families:
**they never attack on sight, but they fight back when attacked.** That is
what makes them worth the swing, and it keeps the leather tiers gated by a
real fight rather than by travel.

mobs_redo already expresses exactly this, so it is **four def fields and no
new aggro system** (`grug_mobs.passive_prey` in `verbs.lua` sets them in one
place): `passive = false` is what makes retaliation exist at all (on_punch's
tail calls `do_attack(hitter)` only for a non-passive mob, api.lua:3506-3515),
`attack_players = false` (with `attack_npcs = false`) is what removes aggro
on sight — it is read in exactly one place, `general_attack`'s candidate
filter (api.lua:1853-2017), and nothing in the attack *state* consults it —
`runaway` must be **off**, because on_punch's runaway block sets
`state = "runaway"` a dozen lines before the retaliation block resets it, so
the two cannot both be true — and **`attack_type = "dogfight"`** is what
makes the retaliation actually *fight*. That last one is necessary, not
decoration: `do_states`' attack branch dispatches on `explode` /
`dogfight`-`dogshoot` / `shoot`-`dogshoot` with **no else**
(api.lua:2176-2864) and `mobs.mob_class` defaults it to nil, so a
`passive = false` mob without an attack type holds a target reference and
does nothing with it — no damage, no punch clip, not even a `set_velocity`,
which leaves it coasting on the knockback until the leash drops it. It was
missing from the first WP36 cut and made a punched grazer *easier* to kill
than the 3 s `runaway` flee it replaced; `dogfight` is the melee family and
the right one, since prey carries no `arrow`. Two further systems read
`attack_type` as "can this fight at all" and were silent no-ops on prey
until it was set: the threat-driven target switch and the Taunt ability.
Setting it does **not** let prey initiate — acquisition on sight lives in
`general_attack` alone, which never reads the field.

A fifth field follows from the fourth, and it is the one place where prey
is not "four def fields and nothing else": **the four GROUND prey mobs
(stag, gaunt stag, zebra, mountain ram) carry `pathfinding = 1`.** §3's
"all aggressive mobs: `pathfinding = 1`" does not reach prey by its own
wording — prey never initiates — but once retaliation exists, a punched
grazer runs the ordinary ambient pursuit (`combat_stats.md` "Ambient
pursuit policy": it fights on while incoming damage sustains the fight and
runs home once the 15-second clock has expired and its target moves), and
`core.find_path` is what keeps that chase from ending at the first ledge.
Without it "worth the swing" is defeated by terrain and the leather tiers
go back to being gated by travel. It costs nothing at rest: mobs_redo
calls A* only from the attack branch, which prey reaches only after a
player punch. **The Carrion Crow is the exception and stays unset** — it
is a flier, `core.find_path` is a ground search, and every other flier in
the roster (crag eagle, vulture, gull, parrot, Kraken) follows the
same rule.

The Carrion Crow's three decided changes, all zero-cost: `visual_size`
10 → **14** (~1.0 nodes tall — a target you can see and click), the
collisionbox scaled by that same 1.4 (`0.4 → 0.6` high, `0.2 → 0.3` wide),
and `punch` **aliased onto the fly clip** of the shared gull mesh so the
retaliation reads. Same mesh, same texture, same spawn row, same `aoc`.

**Aggressive families** follow the fixed disposition contract below.
The earlier prey list does not make every unlisted family aggressive: Boar,
Plague Boar and Jungle Boar also retaliate only after being attacked.
Their attack verbs remain defined in §3.1.

Consequence for the material map (§6): plain **feather** loses its critter
source and moves to the **bird-of-prey table** (crag eagle / vulture), so
arrow fletching stays behind a real fight. Meat stays universal. The Carrion
Crow **keeps** its feather — it is prey, not a critter, and that drop is
what makes the front worth walking by day.

**The disposition contract.** Creature families (or explicitly named variants) have fixed aggressive,
neutral or critter dispositions. Neutral creatures do not initiate player
combat, but retaliate; ordinary starter Boars are neutral. Fightable Rats are
aggressive, while true harmless critters retain their behavior. Grazer/prey
families remain plausible neutral wildlife; hostile humanoids/undead/monsters
are aggressive. Higher-level areas predominantly contain aggressive species,
without changing a family's temperament by location or imposing exact ratios.
The global non-player damage scale is specified in `combat_stats.md`.

The current family classification is:

| Disposition | Existing families and named variants |
|---|---|
| Neutral | Boar, Plague Boar, Jungle Boar; Ibex, Tapir, Plains Runner; Stag, Gaunt Stag, Zebra; Mountain Ram; Carrion Crow; Shore Crab, Reef Lurker; Tortoise |
| Aggressive | Fox; Giant Rat; Bear, Plaguehide Bear; Wolf, Blightfang Wolf; Hyena; Jungle Lynx, Panther, Snow Leopard, Speargrass Tiger; Crag Eagle, Vulture; Crocodile; Jungle Ape; Giant Spider, Jungle Spider, Pale Spider, Spiderling; Serpent, Viper, Scorpion; Blood Bat, Riftwing; Goblin Raider, Goblin Slinger, Goblin Hound, Goblin Miner, Goblin Miner Slinger; Bandit, Bandit Archer, Poacher; Mirefolk; Skeleton Archer, Skeleton Raider, Zombie, Frost Stray, Sun-Dried Husk; Stone Golem, Mesa Golem, Stone Mite, War Construct; Ashen Treant, Gravewood Treant; Bog Ooze, Bog Witch; Wisp, Glowwing, Ember Wisp; Crystal Shard, Lava Flan; Oerkki, Rift Spawn, Dungeon Master, Isquarre (the rift boss); Flintback; Kraken; Frog, Stingray, Bay Shark, Abyssal Shark; Ice Dragon, Jungle Wyvern, Ice Whelp, Storm Whelp; Bedrock Sentinel (the land guard, no guard role since Round 72), Auditor Nemm, Duewarden; kings and the PvP fortress Generals |
| Critter | Rabbit, Hare; Wild Turkey; Parrot, Gull, Song Bird; Cave Bat, Cave Crawler; Bone Weevil, Bog Fowl; Reed Angelfish, Tide Goby |
| Independent role | Accord/Throng guards, royal guards, PvP camp captains and the Generals' bodyguards, and peaceful settlement NPCs |

### 3.1 Families by biome group

**View range follows the attack type** (decided 2026-09-16, user ruling 3:
"more ranged mobs, with a larger view range than melee mobs, so ranged players
and the Mage take damage sooner"):

- a **`dogshoot` family sees 16 m** — it shoots, so it needs to see further
  than a brawler. Skeleton Archer, Skeleton Raider, Stone/Mesa Golem and the
  Bandit Archer all carry it.
- a **melee family sees 10–14 m by habitat** — 14 in the open (bandit, guard,
  hyena, jungle lynx, wolf, zebra, zombie), 12 where cover or a late-noticing
  temperament says so (bear, panther, mirefolk, stag, spider, jungle ape), 10
  low to the ground or at the village belt (boar and its tints, bog ooze, ram,
  serpent). The critters see 8; the Crocodile's 6 and the Crag Eagle's 16 keep
  their own documented reasons, and the aquatic Kraken's 40 is outside the
  comparison.
- **16 is the CEILING for a land mob, not a direction of travel.** Bound
  actors (camps, guards, rares) give up a chase at 45 m and leash at 40
  (`combat_stats.md` §4), and both rules exist because the mob keeps a target
  it can no longer see; a `view_range` above 16 starts eating into them.
  Free-roaming mobs end a fight by the ambient pursuit clock instead, so for
  them a longer sight only means pulls from further away. The one exception
  is a hostile spawned by an underground row: it sees `mob_nospawn_range` +
  2 = **26 m** (Round 46, "Underground spawns" in §3.1's cave note).

**Settled biomes, all six:**

| Mob | Verb | Day/Night | Speed | Drops | Model |
|-----|------|-----------|-------|-------|-------|
| Boar (exists; per-biome tint: Plague Boar in blight, Jungle Boar east) | charges — a mid-range **rush**: the stalker impulse flattened horizontally, triggered at 4–10 m with an 8 s cooldown | day | 4.6 (WP6 retune to 4.4, band raise 2026-09-16) | meat 1/1 ×1–2; light leather 1/2 `[leather]`; tusk 1/3 | grug_mobs_boar.b3d (have) |
| Rabbit/Hare (tints) | flees (**critter**, §3.0) | day | 3.4 | meat 1/1 — food only | mobs_mc_rabbit |
| Zombie (exists) | damage-sustained pursuit; 15 s without incoming damage plus moving target | night (in grug_blight: 24 h — Undead identity) | 4.6 | the zombie band table (Round 28, "Loot by band"): rotting flesh 1/2; the band's flesh 1/2 in bands 1–2 and 1/3 from band 3, where its tooth adds 1/6 (Round 35); its tier cloth (linen scrap in band 1, linen cloth in band 2, heavy cloth from band 3) 1/1 ×1–2 (Round 46 ruling 11; scrap drops only in band 1, where it is the tier cloth; the second scrap row of bands 2–6 went, the user, 2026-10-12); the band's tier bar 1/50. Static fallback, unused while the table covers every band: zombie flesh 1/1; linen scrap 1/2; iron bar 1/10 | mobs_mc_zombie (have) |
| Bandit (camp humanoid; two fixed camps per race region) | defends camp (leashes to camp, group) | 24 h | 4.6 | linen cloth 1/1 ×1–2 (home camp) / heavy cloth (frontier camp); copper coins | character.b3d + bandit skins (LotT-derived) |
| **Bandit Archer** (added 2026-09-16, ruling 3) — the same camp, one slot in three | dogshoot (ranged); view range **16** | 24 h | **4.0** in combat, like the Skeleton Archer (no soft de-aggro); roams at the Bandit's calm walk 1 (Round 24) | the Bandit's table (its arrows 1/3 no longer drop, Round 46) | character.b3d + the same bandit skins; the Skeleton Archer's arrow entity, no new art |

**Boar targeting box.** Boars retain their existing physical collision box and movement behavior. Their
yaw-rotated targeting box is separately padded to cover the visible body:
`{-0.62, -0.06, -0.76, 0.62, 1.04, 0.76}`. The base, plague and jungle boars
share this correction. Other families are adjusted from specific playtest reports.

**Forest pair — grug_deep_forest (A) ↔ grug_bone_forest (T)** (Throng names
in parentheses, same drop tables):

| Mob | Verb | Day/Night | Speed | Drops | Model |
|-----|------|-----------|-------|-------|-------|
| Wolf (Blightfang Wolf) | hunts in packs; flees low, returns with pack | 24 h | 4.6 | meat 1/1; leather 1/2 `[leather]`; fang 1/3 | mobs_mc_wolf (+tint) |
| Bear (Plaguehide Bear) — elite variant "Elder" ×1.4 scale, rolled **1 in 10 at a fresh spawn of the base entity** (see below; dormant today, no recipe spawns the base name) | territorial (guards radius ~20 m, short chase) | day | 4.6 | meat 1/1 ×2; heavy leather 1/2 `[leather]`; bear claw 1/4 | mobs_mc_polarbear retexture |
| Giant Spider (tints per biome; also jungle, caves) | webs (hit applies 40% slow 3 s) | night | 4.6 | raw silk 1/1 ×1–2; venom gland 1/6 | mobs_monster spider |
| Stag (Gaunt Stag) | grazes (**passive prey**, §3.0: no aggro, retaliates) | day | 4.6 | meat 1/1 ×2; leather 1/2 `[leather]` | animalia reindeer (asset harvest) |
| Skeleton Archer | dogshoot (ranged) | night | 4.0 in combat, roams at 1 | bone 1/1; linen scrap 1/2 (arrows no longer drop, Round 46) | mobs_mc_skeleton |
| **Bone Weevil** — bone forest **and blight** (the two "creepy" biomes; one entity name, one `aoc` budget, per-biome tint stamped at spawn) | flees (**critter**, §3.0) | day | 3.4 | meat 1/1 — food only | mobs_mc_silverfish, bone-pale + blight tints |

**Elder Bear and Silverback (Round 81, ruling 6).** The roll sits in the base
definition's activation (`after_activate` of `grug_mobs:bear`,
`grug_mobs:plaguehide_bear` and `grug_mobs:jungle_ape`): a freshly added entity
of that name (no staticdata) becomes the elite "Elder Bear", "Elder Plaguehide
Bear" or "Silverback" 1 time in 10, whoever spawns it; a reactivated one never
rolls again, nor does a spawn that hands its own staticdata (the Marrowclaw
rare). Until Round 81 it ran only as the surface ABM rows' `on_spawn`, which no
zone used after the spawn recipes. The bear and ape roles of the recipes are
sub-types with an authored tier (§4.2 Sub-types), so they never roll. The
rolls exist for the base names, but today no recipe spawns a base name, so
neither elite appears in the world; only other spawns of a base name reach the
roll (the spawner node, an admin's `/spawnentity`).

**Mountain pair — grug_crags (A) ↔ grug_badlands (T):**

| Mob | Verb | Day/Night | Speed | Drops | Model |
|-----|------|-----------|-------|-------|-------|
| Crag Eagle (Vulture) | dive-bombs — a real **flier** (`fly` in air) on `dogfight`, whose vertical tracking drives it down onto a grounded target and back up: that IS the swoop, and it needs no projectile asset | day | 4.6 heartland | sharp feather 1/1 ×1–2; meat 1/2 | animalworld eagle (+tint) |
| Stone Golem (Mesa Golem) — **elite** (armor 80, telegraphed slam) | hurls rocks (dogshoot) | 24 h | 4.6 | iron lump 1/2; gem 1/8 (the stone core no longer drops, Round 46) | mobs_monster stone monster |
| Mountain Ram | grazes (**passive prey**, §3.0) | day | 4.6 | meat 1/1; **heavy** leather 1/4 `[leather]` — the ram is the crags' heavy-leather source, which is why it is prey and not a critter | mobs_mc sheepfur retexture |
| Hyena — savanna+badlands (Throng's wolf-mirror, wolf drop table) | hunts in packs | 24 h | 4.6 | wolf table | animalworld hyena |

The Ram's Throng mirror, the **Dust Hare**, is not a badlands critter of
its own: it is the dust-tinted variant of the settled Rabbit/Hare row
above (dry grass, blight, rainforest litter) and shares that row's
numbers and drops. The badlands therefore carry no critter of their own.

Air fliers have a gentle near-ground tendency outside attack, runaway,
following, evade and root steering. A staggered 0.75-second probe checks at
most 12 nodes below the collision-box bottom, treating solid ground and liquid
surfaces as boundaries. The comfort band is 2–4 nodes; the additive vertical
bias tends toward −0.65 nodes/s above it and +0.55 below it, limited to
0.8 nodes/s². Twelve loaded air nodes request the same gentle descent, so a
ravine crossing loses height gradually. Unknown/unloaded ground yields no new
ground-relative bias. Purposeful steering removes only an identifiable owned
bias and clears the terrain cache; existing combat targeting owns pursuit.
Water fliers and ground mobs are excluded.

Air fliers stay out of liquids (Round 91.1, both `fly_in` forms; bosses and
bespoke no-leash actors keep their own rules). An air flier never spawns
with its body in a liquid or right over one. Wandering, in a fight and on
the run it stops descending one node over a liquid surface below it or ahead
of it; a stunned air flier stops descending altogether, wherever it is. A flier that is in a liquid anyway rises
straight up at 3 nodes a second to the first air within 32 nodes and is
removed when there is none (a roof, deep water) or it is still under after
10 s. A player whose head stays under a liquid for 2 s is out of a flier's
reach: the flier takes the next valid target of its threat list, else it
resets as for any unreachable target; a swimmer at the surface stays a
target, and an Expedition's pack keeps its own rule.


**Savanna extras (grug_savanna):** Hyena (above); Zebra — grazes (**passive prey**, §3.0, exactly like the Stag it
mirrors), meat ×2 + leather 1/2 `[leather]`, animalworld zebra (Accord
mirror = Stag in meadows-adjacent forest patches: same table).

**Jungle group — grug_deep_jungle (T) ↔ grug_jungle_fringe (A)**, with
grug_jungle_edge:

| Mob | Verb | Day/Night | Speed | Drops | Model |
|-----|------|-----------|-------|-------|-------|
| **Jungle Lynx** (the Raptor slot) | hunts in packs (wolf drop table) | day | 4.6 | meat 1/1; leather 1/2 `[leather]`; Cat Claw 1/3 (`raptor_claw` item id kept) | big-cat retint of the panther mesh — the §8.2 fallback was **executed**: the paleotest velociraptor's media license could not be verified per file |
| Panther | stalks (silent approach, pounce burst) | night | 4.6 heartland | meat 1/1; leather 1/2 `[leather]`; sleek pelt 1/4 | animalworld leopard retint |
| Serpent | poisons (hit applies 1 dmg/2 s, 6 s) | day | 4.6 | scaled hide 1/2 `[leather]`; venom sac 1/3 (alchemy reagent) | animalworld cobra |
| Jungle Ape — elite variant "Silverback" (bear-mirror: bear drop table), rolled **1 in 10 at a fresh spawn of the base entity** (see the Elder below the forest table; dormant today, no recipe spawns the base name) | territorial (radius ~20 m) | day | 4.6 | meat ×2; heavy leather 1/2 `[leather]`; ape hair 1/4 | animalworld monkey upscaled |
| Giant Spider (jungle tint) | webs | night | 4.6 | spider table | mobs_monster spider |
| Parrot — jungle_edge critter | flees (**critter**, §3.0) | day | 3.4 | meat 1/1 — food only (feather moved to the bird-of-prey table) | mobs_mc_parrot |

**grug_swamp (universal):**

| Mob | Verb | Day/Night | Speed | Drops | Model |
|-----|------|-----------|-------|-------|-------|
| Crocodile | ambushes (lurks still, burst on approach) | 24 h | **4.6, one speed** — the water bonus is dropped (see §4) | scaled hide 1/1 `[leather]`; meat (the croc tooth no longer drops, Round 46) | animalworld crocodile |
| Bog Ooze | engulfs (slow tank: touch damage aura, **flat 2 damage**, radius 2 — the one hand-written damage number in the roster; its melee is level-scaled as usual) | 24 h | 2.6 | slime gel 1/1 ×1–2 (no recipe use since Round 33); vendor trash | mobs_mc_slime retint |
| Mirefolk (fish-folk humanoid, camps at swamp pools; the classic-MMO fish-folk memory) | swarms (camp group aggro, all rush at once) | 24 h | 4.6 | linen cloth 1/2; fish 1/1; shiny scale 1/4 | character.b3d small scale + custom skin (2D work) — decided: include |
| **Bog Fowl** — the swamp critter; universal biome, so the one new critter both continents share | flees (**critter**, §3.0) | day | 3.4 | meat 1/1 — food only (**not** its upstream's feather) | mobs_mc_chicken, marsh tint |

**Sandy sea shore (neutral — attack only when provoked):**

| Mob | Verb | Day/Night | Speed | Drops | Model |
|-----|------|-----------|-------|-------|-------|
| Shore Crab | retaliates (pinches when punched) | 24 h | 3.4 | meat 1/1; scaled hide 1/2 | `grug_mobs_shore_crab.b3d` |
| Gull | flees (**critter**, §3.0) | day | 3.4 fly | meat 1/1 — food only | animalia song bird retexture |

The recipes' crab roles (§4.2) spawn on dry `default:sand` with water at or
below the sea surface (y ≤ 1) within 6 nodes, so the wide coastal sand band
and inland sand, lake and river shores above sea level included, stay
crab-free (Round 22 D36).
The **elite** "Reef Lurker" (same model, ×3 drops) was the 45–60 shore's
crab under the retired ABM rows. Its sub-type `salt_reef_lurker` (Salt Reef
Lurker, neutral elite, L51–59, crab loot by band) is the day minor role
(weight 1 of 8, normal density) of the `shore` kind in every belt of
Gravesalt Escarpment and The Skyglass Canopy, on the same sand host as the
other crabs; the dragon islands have none.

**Front families:** Skeleton Raider (dogshoot, night — battlefield dead;
skeleton table + heavy cloth 1/3) and Carrion Crow (**passive prey**,
§3.0 — grazes/scavenges, no aggro, retaliates; its feather no longer drops,
Round 46).
Faction NPC outposts/guards are WP6, not part of this catalog.

**Round 8 zero-asset variants:** these families reuse shipped animated meshes
and apply texture modifiers at runtime; they add no media file. On the
surface the recipes place them ([zone_mobs.md](zone_mobs.md)); the cave
column gives the underground rows.

| Mob | Verb | Clock | Cave row | Drops | Visual source |
|-----|------|-------|----------|-------|---------------|
| Poacher | dogshoot, roaming | night | — | Bandit table (its arrows 1/3 no longer drop, Round 46) | Bandit Archer / dark skin modifier |
| Frost Stray | dogshoot | night | — | Skeleton table | Skeleton Archer / ice-blue modifier |
| Sun-Dried Husk | damage-sustained pursuit; 15 s without incoming damage plus moving target | night | — | Zombie table | Zombie / sand-gold modifier |
| Song Bird | flees (**critter**, L1 fixed) | day | — | meat 1/1 — food only | Gull / blue modifier, ×0.8 |
| Spiderling | weak web (20% slow, 2 s) | any (cave) | y −1…−100 (−40 until Round 46), L1–6 | raw silk 1/2 | Giant Spider / stone-brown modifier, ×0.5 |
| Blood Bat | swarm dive | any (cave) | y −101…−300, L6–18; the depth pulse below −300 (§4.1) | meat 1/1 | Cave Bat / blood-red modifier, ×1.25 |
| Riftwing | swarm dive | any (cave) | only the depth pulse, below −1000, L60 (§4.1) | meat 1/1 | Cave Bat / violet modifier, glow 3, ×1.25 |
| Stone Mite | swarms | any (cave) | y ≤ −700, L42–60 | nothing (its stone core 1/8 no longer drops, Round 46) | Cave Crawler / stone-grey modifier, ×1.33 |

**Round 8 start-zone families** (on the surface placed by the recipes,
[zone_mobs.md](zone_mobs.md)). Giant Rat also occupies the entrance and
middle caves from y −1 (−40 until Round 46) to −300, where the surface clock
is ignored.

| Mob | Verb | Clock | Cave row | Drops | Visual source |
|-----|------|-------|----------|-------|---------------|
| Fox | darts; a landed bite triggers a 6 m/s retreat with a 4 s lockout | day | — | wolf table | animalia fox, MIT |
| Ibex | grazes (**passive prey**) | day | — | stag table | animalworld ibex, MIT |
| Wild Turkey | flees (**critter**, L1 fixed) | day | — | meat 1/1 — food only | animalia turkey, MIT |
| Plains Runner | grazes (**passive prey**: fights back when attacked; Round 24, was a critter) | day | — | meat 1/1 | animalworld nandu, MIT |
| Tapir | grazes (**passive prey**) | day | — | stag table | animalworld tapir, MIT |
| Giant Rat | swarms; one pull calls nearby rats (the start-zone roles fight alone) | night on surface; any in caves | y −1…−300 | meat 1/1 | animalworld rat ×1.6, MIT |
| Scorpion | poisons (1 damage / 2 s for 6 s) | night (Sunscar's recipe also has it by day) | — | scaled hide 1/2; venom sac 1/3 | animalworld scorpion, MIT |
| Viper | poisons (1 damage / 2 s for 6 s) | night (Kapok's and the Causeway's recipes also have it by day) | — | scaled hide 1/2; venom sac 1/3 | animalworld viper, MIT |

**Round 8 level-11+ night families:** Goblin Raider Hounds are members of
the Goblin Raider family, not an independent zone cast. The raider group is
leashless and alerts nearby members; one ranged Slinger and one hound row
give it mixed silhouettes. Wisp blink destinations must have two open nodes, never a liquid (Round 34: a blink after a swimming target left it under water).

| Mob | Verb | Clock | Drops | Visual source |
|-----|------|-------|-------|---------------|
| Goblin Raider / Slinger / Raider Hound | group raid, leashless; Slinger dogshoots the Golem stone; hound rushes | night | linen scrap; purse (melee; the slinger's arrows no longer drop, Round 46); hound meat | goblins goblin + gobdog, CC BY-SA 3.0 |
| Snow Leopard | stalks (silent approach, pounce) | night | panther table | animalworld Snowleopard mesh and original skin, MIT |
| Wisp | flying melee; blinks up to 2.5 m toward a distant target every 4 s | night | none | VoxeLibre vex, GPLv3 model / CC BY-SA 4.0 texture |
| Ashen Treant / Gravewood Treant | roots aura: 30% slow inside 3 m, refreshed once/s | night | apple 1/4 | mobs_monster tree monster, WTFPL, two runtime tints |

**Bog Witch** (shipped in Round 9): a ranged night family on the shipped skeleton
humanoid mesh with its real keyed shoot (70..90) and die (160..170) clips,
not the pinned VoxeLibre witch mesh, whose keyed frames lack them
(`grug_mobs/bog_witch.lua`). Its hex bottle is a homing arrow that poisons
or slows a player hit (even odds).

**Rift Spawn** (`grug_mobs/rift_spawn.lua`; the burst since Round 91.1, ruling
5): a night spirit of the four front and island zones' surface row (§4) and
of the depth pulse below −1000 (§4.1). It closes to 3 nodes, lights a 2 s
fuse (reset when its target leaves reach or sight) and bursts: every player
within 3.5 nodes is hit once for 0.70 × 0.80 × the class-neutral pool at its
level (70 % of a Mage's or Priest's pool; 1,156 at 52, 1,510 at 60) times its
tier's damage factor (rare 1.4, elite 1.8: an elite's burst may kill an
unarmoured Mage), as a boss skill's hit: armour at its level, then dodge and
absorbs. Mobs and NPCs in the radius take nothing. It is gone with the
burst and then drops nothing and gives no experience. Killed, it drops
(Round 91.1, the user's pick; static rows in `rift_spawn.lua`, two independent
rolls) Abyssal Crystal 1 in 2 and Rough Diamond 1 in 10, one each, beside the
coin bag on the surface (none for a depth-pulse arrival); its Slime Gel row is
gone.

**Round 8 fixed bosses:** these are authored encounters and have no ambient
spawn row or palette membership.

| Boss family | Clock | Location / level | Encounter | Visual source |
|-------------|-------|------------------|-----------|---------------|
| Wyrmglass Ice Dragon | any | Wyrmglass dragon anchor, fixed L70 boss, 100,000 HP (Round 73), a fight for five players | three perches in a round arena of radius 40 that is its leash (`world.md` §4b); 2 s breath-line / ground-slam telegraphs; a telegraphed wing gust that pushes players about 6 nodes (Round 36); persistent 30 min wall-clock respawn with 60 s warning | draconis ice dragon, sapphire, MIT |
| Stormscale Jungle Wyvern | any | Stormscale dragon anchor, fixed L70 boss, 100,000 HP, for five players | same shared encounter chassis, storm breath variant | draconis jungle wyvern, jade, MIT |
| Dragon whelps (Ice Whelp, Wyvern Whelp) | any | two at a dragon's enrage, fixed **L60** normal (the user, 2026-10-06: until Round 38 a fixed L20 on the level-60 islands) | encounter adds: no gear, no bag, no drops; the island's level-60 kill XP each | the dragon's mesh, small |
| Six race Kings | any | authored `king` socket in each capital, fixed L70 elite, 3 × an elite's HP (32,436; Round 73), a fight for four players | one race-specific signature each; two fixed L60 elite royal guards; group reset and persistent 15 min wall-clock respawn | `character.b3d`, drawn from the race look layers with the royal tabard and crown ([character_visuals.md](character_visuals.md) §1.1) |
| Rift boss (Round 36) | any | the rift's clash site (`world.md` §4b), fixed L60 elite, 2 × an elite's HP (no harder than a dragon, user) | spawned like a leader when a player with the finale active or done (or the main line finished) is within 48 nodes (none within 6 of its spot), never saved with the map; void bolts (`dogshoot`), the elite frontal wind-up, a void pulse every 14 s (2 s wind-up, ×2 hit to every player within 6 nodes, knockback); its own 24-node leash and evade home; back 5 min of wall-clock time after its death; loot through the boss ledger (`items_crafting.md` §5.3b) | the Dungeon Master's mesh with its own texture (Isquarre the Tithe-Eater, `grug_mobs_isquarre.png`); voice family `giant` |
| Flintback (Round 71; his own body and skills since Round 89.2) | any | The Stilled Seam, the level 20 Expedition (no spawn row, no zone) | an elite at the run's level 20–69, 6 × an elite's HP (8 × before Round 89.2); the Stone Golem's rocks at range and melee close, his contact run stopping 1.5 nodes off; no elite wind-up; two skills, one at a time, each announced by a warning line: rockfall every 18 s (a ring under each player of his fight and one more on his floor, a rock into each 1.5 s later, 45 % of the run level's pool once per player) and the roll at 12 s, then every 25 s (2 s curled toward the farthest player with the line on the floor, then the straight line at 10 nodes a second, 60 % to each player passed, then 1.5 s dazed); stands until someone comes; credit through the boss ledger, no lockout; drops nothing, the reward chest pays ([expeditions](expeditions.md#13-the-stilled-seam)) | the Seam Mantle, an original body (`grug_mobs_flintback.b3d` on the shared boss atlas, CC0, GPT-6.2 Astra), no elite tint; its name a world slot, fixed over 20–69 |
| Auditor Nemm (Round 72; his own body and skills since Round 89.2) | any | The Second Shift, the level 40 Expedition (no spawn row, no zone) | an elite at the run's level 40–69, 9 × an elite's HP (14 × from Round 73 to Round 89.2); the Skeleton Raider's ranged fight and numbers, a glowing brand hurled instead of an arrow; skills one at a time: the marked spot every 12 s (the floor trap's ring and hit on his target's spot, no warning line), the wage brand every 20 s (a player of his fight other than his target is marked for 4 s, named in a warning line, then it bursts on everyone within 3 nodes, 45 %, 25 % for a carrier alone), the shift change once at half health (two Buried Miners join for the attempt) and the elite wind-up; stands in his court until someone comes; credit through the boss ledger, no lockout; drops nothing, the reward chest pays ([expeditions](expeditions.md#14-the-second-shift)) | the Ledger Clerk, an original body (`grug_mobs_auditor_nemm.b3d` on the shared boss atlas, CC0, GPT-6.2 Astra), no elite tint; its name a world slot, fixed over 40–69 |
| Duewarden (Round 72; his own body and skills since Round 89.2) | any | The Last Mint, the level 60 Expedition (no spawn row, no zone) | an elite at the run's level 60–69, 9 × an elite's HP (14 × before Round 89.2); melee; skills one at a time: the die strike (the elite wind-up, its frontal hit leaving a floor brand of 2.5 nodes for 20 s, 15 % a second), the press at 20 s, then every 30 s (a warning line, 4 s later 50 % to every player either eye of the press sees; the four columns are cover) and the dues at 70 % and 40 % of his health (Ember Wisps join until two are alive, each +20 % to his melee and die strike); stands before the press until someone comes; credit through the boss ledger, no lockout; drops nothing, the reward chest pays ([expeditions](expeditions.md#15-the-last-mint)) | the Walking Die, an original body (`grug_mobs_duewarden.b3d`, the shared boss atlas and two heated copies with one more furnace slit lit per living add, CC0, GPT-6.2 Astra), no elite tint; its name a world slot, fixed over 60–69 |
| Two fortress Generals (Round 31) | any | authored `general` socket of each PvP fortress, fixed L65 elite, the king's 3 × an elite's HP (28,203; Round 73) | the king chassis without a crown: the seat race's king's signature (Accord Rally, Throng Cleave); two fixed L60 elite bodyguards; the king's group reset and 15 min respawn; guard drops (war trophies to an enemy player's kill) plus two gear items at item level 65, each blue or gold at even odds (`items_crafting.md` §5.1), no reward ledger | `character.b3d`, one fixed look of the seat race with the royal tabard and no crown; the bodyguards any race of the faction in guard armour ([character_visuals.md](character_visuals.md) §1.1) |

The current gear catalogue has sword, dagger, greataxe and staff visuals only;
bosses do not create a second weapon-art system. The encounter kits remain the
authority, while the closest shipped wield silhouette is:

| King | Decided kit | Visible shipped item | Deliberate visual deviation |
|------|-------------|----------------------|-----------------------------|
| Dwarf | hammer; Ground Shatter | greataxe | no hammer visual; closest heavy two-handed weapon |
| Human | sword and shield; Rally | sword | no shield/offhand visual |
| Elf | bow; Volley | staff | no bow visual; closest long two-handed ranged silhouette |
| Undead | lich staff; Bone Call | staff | none |
| Orc | great axe; Cleave | greataxe | none |
| Troll | totem; Regrowth | staff | no totem visual; closest caster silhouette |

**Deep sea (world.md §2b):** Kraken, a level-70 elite, fixed (hand-set —
the one exception, it is a deterrent not content; user ruling, Round 33, in
place of the former L100 normal): mobs_mc_squid at visual_size ×6 (×1.4 as an
elite), verb: drags under (pulls target down, heavy melee, the elite wind-up),
spawns only in open sea beyond the coastal ocean. No drops (no gear, no bag)
and no XP.

Three fields carry the boat contract of `boats.md`; the travel plan's ruling
7 (user, 2026-10-02) sets the first two:

- **`run_velocity` 10 inside a deep-ocean column, 5 everywhere else.** The
  existing once-per-second `do_custom` tick switches it at the guard's own
  position. Ten is above the improved boat's 8 nodes/s (`boats.md` §5), and
  one hit ejects a boat's rider, so a guard that sees a boat in deep ocean
  ends the trip. While a root or slow runs, the switch writes the saved base
  speed, so the effect engine stays the one owner of the live field.
- **`view_range` 40**, the same 40 m that is the threat-validity and leash
  radius of `combat_stats.md` §4, so the guard notices a boat before the boat
  is past it.
- **`reach` 4 is unchanged.** It remains above the ordinary roster's 3 because
  the model is ×6 and mobs_redo measures centre to centre
  (`mods/ENTITIES/mobs/api.lua:298-305`); the reason a fleeing target used to
  be nearly unhittable was the attack cadence, not the reach, and that is
  fixed once for every mob in `combat_stats.md` §4.

The guard's pursuit rules are owned by `world.md` §2b: the generic leash and
soft de-aggro stay off (`_grug_no_leash = true`, `_grug_soft_deaggro =
false`), and its own water-class leash in `do_custom` drops the target and
holds position as soon as the guard is outside deep ocean, so shelf water and
the dragon channels are never pursued into. Its `_grug_spawn_check` is
`in_deep_ocean` (`grug_zones.water_class_at(...) == "deep_ocean"`), so
deep-ocean-only spawning needs no separate mechanism.

**Caves (depth axis, WP6 note):** reuse Zombie, Giant Spider, Stone
Golem with `underground` zone gating; levels come from the depth term
of `mob_level_at`.

**Underground spawns (Round 46 ruling 15).** The underground begins just
below the surface: an underground row's top is y −1
(`grug_mobs.UNDERGROUND_TOP`), so it hosts on stone and strata from node
y −2 down, and the policy's underground domain is node y < −1; surface rows
begin at 0, and only the node layer y = −1 between them stays closed (the
band −1 … −40 spawned nothing before). Near the surface the level is the
surface field's (`max(surface, depth)`, depth level 1–2 down to −40); the
start footprint (down to its floor, 80 below the town) refuses every
hostile as on the surface. Every underground row spawns up to **light 7**
(5 before; the golems keep any light), with no clock: a torch (light 12)
keeps the nodes within 4 steps clear and a mob may stand from the fifth
(before: from the seventh). Each underground row's spawn then
(`spawn_policy.lua` `underground_spawned`, the row's `on_spawn` after its
own):

- **sight:** a hostile's view range rises to `mob_nospawn_range` + 2 =
  **26 m** (the cave mobs see 10–16), so a fresh mob at the minimum spawn
  distance sees the player it spawned for; a plain field, saved with the
  mob; the surface rows of the same family keep their own;
- **elite roll:** **4 %** become elite (`set_tier`: ×3 HP, ×1.8 damage, ×4
  XP and the elite wind-up telegraph, `combat_stats.md` §3), never in a
  start footprint and never below level **5**; the same floor refuses an
  elite family (Stone and Mesa Golem) underground below level 5. A def-elite
  stays as it is; a caller with its own spawn rule (the depth pulse, §4.1)
  passes `skip_elite`;
- **room for a wide body** (Round 67 ruling 26): a mob wider than one node
  (the Giant Spider at 2.1, the bear, the bog ooze …) spawns from a row only
  where its whole collision box fits on the matched node, not just the one
  node column mobs_redo tests; an elite or rare scale needs the same room
  where the mob stands, otherwise it keeps its base size; a mob stuck in
  the rock after a give-up leaves once nobody watches (`combat_stats.md`
  §4, `grug_mobs/room.lua`).

**Two cave-only critters since 2026-08-08** (§3.0 —
before them every single thing that moved underground wanted the player
dead): **Cave Bat** (flier, `mobs_mc_bat`, no retint) and **Cave
Crawler** (`mobs_mc_silverfish`, no retint). Both are `critter`-tier, so
the depth term never touches them — a level-60 bat is not a thing.

| Mob | Verb | Day/Night | Speed | Drops | Model |
|-----|------|-----------|-------|-------|-------|
| Cave Bat | flees (**critter**, §3.0), flier | any (cave dark) | 3.4 fly | meat 1/1 — food only | mobs_mc_bat |
| Cave Crawler | flees (**critter**, §3.0) | any (cave dark) | 3.4 | meat 1/1 — food only | mobs_mc_silverfish |

**Boss and mob-special effects (Round 40, round40-plan.md §2.15):** the
`boss` and `mob` cards of the accepted catalogue (`tools/r40_v3/effects.py`),
single-colour particles played through the one particle path
(`grug_core/particle_effects.lua`, scaled by `grug_particle_scale` like the
skill effects, [combat_stats.md](combat_stats.md#skill-particle-effects)).
Each fires only at its moment:

- **Kings and Generals** (the 2 s signature wind-up): Shatter marks its 6 m
  blast radius with an exact ring of stone dust that lasts the whole wind-up,
  then bursts out to it with thrown chunks; Cleave lights its 120° cone with
  red motes (one 1 s spawner set per wind-up second) and sweeps a red arc
  across it at its 6 m edge on the hit;
  Rally, Volley, Bone Call and Regrowth raise motes in the kit's colour (gold,
  pale, grey-green, green) around the king, and the resolve shows one rise on
  each creature it touched: each rallied guard (at most four), each raider
  Bone Call summoned, the troll when Regrowth heals. Volley shows its arrows.
- **Every elite and rare:** the wind-up's orange smoke, and on the cone hit
  an orange arc across the 90° cone at the mob's reach, whether or not anyone
  is still in it.
- **The dragons:** frost or fire motes gather into the breath's launch point
  during its wind-up, then the 54-mote muzzle burst; each bolt trails 12
  motes (the bolt sprite is unchanged); the lightning keeps its 32-mote
  warning ring and strikes as a white column with a ground burst; the gust
  keeps its 40-mote warning ring at its reach and releases a pale ring blowing
  out to it; the dive keeps its wind-up and slams an exact gold ring out to
  its 7 m with a dust cloud; enrage a red burst of 96, a dark puff where each
  whelp appears; take-off dust and the breath's ground patches as before;
  the 60 s return warning keeps its golden column of 180 motes over 8 s,
  played as eight 1 s pieces so only players near the lair receive it.
- **The Kraken:** bubbles around the dragged player on each drag.
- **Mob specials:** white strands at the legs on a spider's or spiderling's
  web (not on other slows); green bubbles when poisoned and two on each tick;
  dust at a pounce's or a boar's charge take-off and where it lands; a splash
  (in water) or dirt burst when an ambusher breaks cover; green bubbles within
  the Bog Ooze's 2 m on an aura tick that hurt someone; brown leaves within a
  treant's 3 m on every second aura tick while it slows someone; a puff where
  an Oerkki or a Wisp blinks from and where it lands; a small impact puff
  where a mob projectile hits, tinted per projectile (arrow splinters, rock
  dust, cyan crystal glints, orange ember and fireball sparks, violet void
  bolts). The hex bottle and the Rift Spawn's burst keep their look.

### 3.2 Cross-continent drop-table pairs (binding)

| Shared table | Accord family | Throng family |
|---|---|---|
| wolf table | Wolf (forest/hills) | Blightfang Wolf, Hyena, Jungle Lynx* |
| bear table | Bear/Elder Bear | Plaguehide Bear, Jungle Ape/Silverback |
| spider table | Giant Spider | Giant Spider (tints) |
| stag table | Stag, Zebra-mirror | Gaunt Stag, Zebra |
| golem table | Stone Golem | Mesa Golem |
| bird-of-prey table | Crag Eagle | Vulture |
| jungle tables (panther/serpent) | jungle fringe (east flank) | deep jungle |
| swamp/beach/boar/zombie/bandit/skeleton | identical biomes both sides | identical |

*The Jungle Lynx is the Throng's jungle-edge pack hunter — the Accord's
is the Wolf; base drops match via the shared wolf table.

**What "shared table" binds** (resolved in WP6): the first two slots —
the food/meat drop and the leather tier with its chance — are identical
item-for-item across a pair. The **third slot carries the family's own
flavor**: wolf/hyena → *fang* 1/3, Jungle Lynx → *raptor claw* 1/3 (no
longer drops, Round 46);
bear → *bear claw* 1/4, jungle ape → *ape hair* 1/4. The economic value
of the pair stays equal (same tier, same chance), the trophy does not —
"same loot, different look" applies to the trophy too, and a literally
identical third item would erase the flavor for no balance gain.

### 3.3 Named rares (rare tier: armor 90, ×2.5 HP, ×1.4 dmg, ×2 XP, ×2 scale + tint, faction-wide spawn broadcast)

Spawned by a scheduled spawner (not ABM): respawn 2–4 h after kill, patrol
route between 2–3 fixed zone anchors. Every death books that respawn,
also one without a player's kill (a guard, lava, a fall). A rare removed
without dying (an admin, a crash) is released after a minute missing at its
last known place while that place is active (a player is near); time nobody
is near never counts. Each spawn is a new generation, and an older or second copy removes
itself when it loads, so a rare never stands twice (Round 37,
`grug_mobs/liveness.lua`). They inherit their base family's drop
table (×2 XP and the rare multipliers are the reward; since Round 49 ruling 6
the tier sits between normal and elite: tougher than a normal, weaker than an
elite, with the elite's gear-drop rates); special loot
rolls ride on WP5's item/enchantment tables.

A rare's level is the level where its route runs (the region level in a
recipe zone, `grug_mobs/rares.lua`); its den is placed per world in the
third of its zone's range that its anchor row names (`wp40/placement.lua`,
relaxed only when no spot is found):

| Name | Base family | Named-zone route | Den: zone range, third |
|------|-------------|------------------|----|
| Grimtusk | Boar | Goldmead Vale | 11–20, middle |
| Old Whitefang | Wolf | Ashenward March | 31–40, middle |
| Korgan's Bane | Stone Golem | Stormvault Heights | 31–40, middle |
| Silkfang | Giant Spider | The Skyglass Canopy | 51–60, high |
| Marrowclaw | Plaguehide Bear | Blackwind Rise | 31–40, middle |
| Dustwing | Vulture | Bannerbreak Mesa | 31–40, middle |
| Emerald Coil | Serpent | Stormscale Summit approach | 60 |
| Ashmaw | Boar (plague) | Redtusk Savanna | 11–20, middle |
| Captain Bonerattle (×2) | Skeleton Raider | The Broken Causeway / The Shattered Line | 41–50, high |

## 4. Spawn parameter table

Mechanism: mobs_redo `mobs:spawn` plus the spawn policy
(`spawn_policy.lua`). No row reaches the Nether (Round 90): the policy refuses
every row at or below its border chunk's top (y = −4993), the water
authorities' too, and the merged spawn ABMs' range ends above it; the
Nether's mobs are placed by its layout (`grug_mobs.add_mob`, which never
asks the policy). Every zone spawns its surface mobs from its spawn
recipe's regions (§4.2): on the surface the policy admits only the recipe's
critters and the Rift Spawn's surface row, and outside every zone no surface
row.
**Retired and merged rows (Round 30, the user's ruling on perf review
2026-10 #11):** a surface row that no zone can use registers no ABM
(`spawn_policy.lua` `spawn_row_kept`): every zone has a recipe, and the only
land outside every zone is dragon-channel floor under water, so on the
surface only the recipes' critters and the Rift Spawn's surface row stay
(the list below; the pre-recipe row table is archived). Round 81 (ruling 6)
deleted the 56 surface rows this retired from the mob files, with their
spawn checks and the named-zone palette layer that once served a zone
without a recipe; the merged spawn table did not change. The
remaining rows run through three merged ABMs, one per node set: underground
(stone and strata, rows whose top is y −1 or lower), water (Kraken, Reed
Angelfish; since Round 51 the Bay and Abyssal Sharks and the Tide Goby) and surface
(`grug_mobs/spawn_abms.lua`). A merged ABM takes its rows' shortest interval
`I`; its dispatcher picks at most one row per triggered node, by one roll
against the cumulative probabilities `p = C × I / (c × i)` of the rows hosted
on that node (`c`, `i` the row's chance and interval), with the merged chance
`C` the largest that keeps the sum of `p` at most 1. So each row keeps its
chance × interval rate, two species never spawn on one node in one trigger,
and the picked row runs only in its own y range and with its neighbours;
everything after the trigger (light, clock, cap, players, policy) is the
row's own unchanged code, called as often as before. The engine scanned an active block for some spawn
ABM nearly every second before (88 ABMs on independent timers); now three
ABMs do it every 20–30 s.
Host nodes and the spawn policy (with a row's own `_grug_spawn_check` and
`_grug_spawn_domains`) must admit the row. The retired `_grug_spawn_zones`
field is not a current gate. `min_height 0, max_height 600` (the flight
ceiling) on all surface entries, since the natural terrain reaches past
y 500 (Round 22 D37). Only water-bound rows keep a low cap, for a gameplay
reason: the Kraken and the sharks at 4 (sea surface). The
Reed Angelfish uses the flight ceiling too ("Round 51 water families").
Every family declares one spawn role, `clock = "day" | "night" | "any"`, or
a table that picks one by place: a `"zone:<zone id>"` key in one named zone
(it wins) and a `blight` key on `grug_blight` ground; elsewhere a table
names no clock. No family with a surface row has a table since Round 81
(the Zombie's, the Scorpion's and the Viper's went with their surface rows;
the cave rows ignore the clock). `grug_mobs`
stamps day rows with `min_light = 10` plus `day_toggle = true` (so torch light
at night never opens a day row), night rows with `max_light = 5` plus
`day_toggle = false`, and leaves any-time rows ungated.
Underground rows (top at y −1 or lower; −40 until Round 46) are the
exception: their family clock is ignored, they retain only their explicit
light filter (light ≤ 7, or none for the golems), and they never receive a
`day_toggle`. Night rows receive `ceil(day aoc × 1.25)` while their interval
and chance stay unchanged; the Rift Spawn's surface row states its final
chance 4000 and cap 3 (the effective numbers of its Round 24 palette budget,
gone in Round 30). An ABM-row mob alive at a clock boundary is not despawned (free
region mobs spawned for the night leave at dawn: "Dawn departure" below).

**`aoc` is per entity NAME, not per family** (mobs_redo counts objects
of that one name inside a 128-node sphere). Two spawn rows of the same
name — the Bone Weevil's two node lists — share ONE budget; the per-biome tints are separate entities and
each carries the full row of its family. Until Round 30 the row `aoc` of
the species under the palette density budget (§0) was the species' weight
within its zone's budget; every row still running is its own cap.

Historical ring/filler calibration and its 16-day/12-night peak estimates are
preserved in [the archive](../archive/design/world-historical.md). They do not
bound the current roster or replace the Round 24 density rule in §0.

### WP37 closed; table interpretation

WP37 is closed (user decision 2026-09-29,
[WP audit](../planning/wp-audit-2026-09-29.md#user-decisions-2026-09-29)
C1/C6). The original 2026-08-08 decision to cut surface density to 0.75 is
superseded by the Round 16 fightable-only change and the Round 24 ruling 27
per-zone density budget (§0), which raise density instead. Only the two
surface critter rows keep the old cut: **Bone Weevil** (both rows) and
**Bog Fowl** go from `chance` 2200 to **2933**, `aoc` unchanged (Round 26
Lane R). mobs_redo's `chance` is one spawn per N tries, so 0.75 × density
means `chance ÷ 0.75`; the old wording "multiply `chance` by 0.75" was
inverted and would have raised density. Cave rows (Giant Spider, Stone/Mesa
Golem, Cave Bat, Cave Crawler) and the Kraken were never part of it.

**Rows that still run** (`spawn_policy.lua` `spawn_row_kept`; their numbers
are in the mob files): the critters the recipes keep (Rabbit, Hare, Gull on
beach ground, Parrot, Bone Weevil, Bog Fowl, Wild Turkey and Song Bird;
[zone_mobs.md](zone_mobs.md) lists them per zone), the Rift Spawn's surface
row (Gravesalt, Skyglass and both islands), every underground row (top at
y −1 or lower,
the families `UNDERGROUND_MOBS` admits) and the water rows (Kraken,
Reed Angelfish, Bay and Abyssal Shark, Tide Goby). No other surface row
exists since Round 81, the Shore Crab's and the Reef Lurker's included:
crabs spawn only as the recipes' crab roles (§4.2), the Reef Lurker only as
its 51–60 shore sub-type.
Camps and named rares never had ABM rows (§4.2 Camps, §3.3).

**The Expedition slots** (Round 71, the user's ruling): no natural mob spawns over
the slot field plus 320 nodes on every side, at any y, the water rows included, so
that no random mob's nametag shows through an Expedition's wall. `grug_expeditions`
sets the rectangle (`grug_mobs.set_spawn_free_field`).

**Registered but placed nowhere:** the ambient
War Construct sub-types `causeway_construct` and `siege_war_construct` are in
the catalogue (`data/subtypes.json`) but in no recipe, so the War Construct
appears only as the two leaders. The elite Reef Lurker spawns only as
its sub-type on the 51–60 shores (§3, Round 37); its base entity
`grug_mobs:reef_lurker` has no recipe role and no ABM row.

The pre-recipe row table that the mob files' `-- §4 row` comments quote, with
the camp fires' Bandit Archer slot rule and its row notes, is archived in
[the biomes and mobs history](../archive/design/biomes-mobs-history.md).

Current spawn budgeting retains per-entity-name local caps, throttled spawn
work (the three merged spawn ABMs above) and separate authored camp/rare
mechanisms. Round 16 expressly authorized
the fightable surface rate/cap increase without a new PERF campaign; old WP6
ring measurements cannot be promoted into fresh acceptance evidence.

### 4.1 The depth pulse (decided 2026-08-08, built Round 46)

Runtime: `grug_mobs/depth_pulse.lua` (Round 46 lane DP, ruling 14, the
user's decisions of 2026-10-12 on the lane's design note; WP34). The Land
Guard (Bedrock Sentinel) and the Rift Spawn's deep row joined it (WP audit
E4): neither has a cave row any more; the Rift Spawn's surface row stays.

Depth is a danger axis, not only a material axis (`combat_stats.md` §3,
`world.md` §4c). Because regular mobs cap at level 60, deeper danger is
bought with **frequency**: arrivals that keep a miner under pressure. This
section owns them.

**No pulse in the Nether (Round 90):** a player at or below its border
chunk's top (y = −4993) rolls nothing; the Nether's mobs are placed by its
layout. The same holds for every spawn row (§4).

**Mechanism: a player-centric pulse in a throttled
`register_globalstep`, never an ABM.** `mobs:spawn` registers a static ABM
whose `chance` and `active_object_count` are fixed at registration, and
**`aoc` counts per entity name inside a 128-node sphere, shared by every row
of that name** (the note above §4's table): a deeper row cannot carry a
larger budget than the shallow one, and a rate that grows within a band is
not expressible. A pulse also scales with player presence rather than with
the air the mapgen carved. The step serves the players and the live arrivals
in four slices of each second (the spawn regions' pattern), so no step
serves every player.

**The curve** (arrivals per minute, linear in depth between the points):

| Depth | Arrivals/min | One every |
|---|---|---|
| above −300 | 0 — no pulse | — |
| −300 | 0.5 | 120 s |
| −1000 | 1 | 60 s |
| −2000 and below | 2 | 30 s |

Each player rolls once a second with chance `rate / 60`, only while nothing
is pending for them and the cap has room.

**Cap:** **2** down to −500 (the last T3 node), **4** down to −1000, **6**
below, counted over every pulse arrival within **24 nodes** of the player,
whoever's roll brought it, so a group shares one cap.

**Placement (light-independent):** up to four rays from the player's eyes in
random, mostly horizontal directions, at most 14 nodes long; the spot is the
last open node (not solid, not liquid, harmless) before rock and must fit the
body. The first spot **6–14 nodes** away wins, so every arrival appears in
open line of sight and a flyer has a straight way in. Failing that, the
farthest spot of at least **3** nodes is taken: a dug-out room about 7×7 or
larger is not safe, while a 3×3 bunker or a 1×2 pocket leaves no spot, and
the arrival is skipped and stays owed (at most one, retried each second). A
ground arrival settles on the floor at most 4 nodes below its spot. The pulse
never places, digs or removes a node.

**Refusals:** no mob level at the spot (deep-ocean columns), a start
footprint, hard-protected ground, an active claim, a player within 3 nodes;
at the end of the warning the spot is checked again (room, nobody standing
in it), and mobs_redo's global limit of 600 applies (the arrivals are not
authored). An arrival whose spot is not found or refused, or that the re-check
at the end of the warning refuses, stays owed; a full cap, or mobs_redo's
global limit when the mob is added, drops it.

**Warning:** **2 s**, silent (no sound without the user's pick): the
particle effect `depth_windup` (12 glowing dark-violet motes drawn in to the
spot) at 0 s and 1 s, then `depth_burst` (8) as the body appears — **32
particles per arrival**.

**Level and tier:** the arrival takes the ordinary underground level of its
spot (`mob_level_at`, like every cave mob) and is **never rolled elite**
(`underground_spawned` with `skip_elite`; the Bedrock Sentinel stays the
def-elite it is). It gets the underground sight (view range 26, "Underground spawns" in §3.1).

**The roster** (by the player's depth band; mostly flyers, the user's
ruling 14):

| Band | Arrivals |
|---|---|
| −300 … −700 | Blood Bat 60 %, Glowwing 40 % |
| −701 … −1000 | Blood Bat 50 %, Ember Wisp 30 %, Glowwing 20 % |
| below −1000 | **Riftwing** 60 %, Ember Wisp 20 %, Rift Spawn 15 %, Bedrock Sentinel 5 % |

The **Riftwing** is the deep band's own flyer and only the pulse brings it:
the Blood Bat's definition with the cave-bat texture under a runtime violet
modifier, glow 3 and run speed 5 (no new media). Every flyer here is
physical (engine probe, Round 46: mobs_redo registers every mob with
`physical = true`; a def's `physical = false` is not read). Flyers never
search a route; a spot in line of sight gives them a straight way in.

**Fade:** an arrival without a target for **10 s** fades away (`depth_burst`,
8 motes) and is removed — no XP, no loot — which frees its place under the
cap. Arrivals are never saved (`static_save = false`).

**Rewards:** a killed arrival pays ordinary kill XP and its family drops,
but **no coin bag** (`_grug_no_coin_bag` on the live entity; ambient mobs of
the same registration keep theirs).

**The ABM cave rows stay** the ambient cave life (§4, merged into one
dispatching ABM since Round 30); the pulse is a second, independent source
layered over them and the only one that scales with depth. Its arrivals
bypass the per-name aoc (`ignore_count`) but count toward it, so near a
player they hold back ambient rows of the same name.

### 4.2 Spawn regions (Round 28 rulings 3, 34, 37, 38; Lane S1)

Zones are closed units with planned progression: spawn regions with fixed
levels, built by rule from the terrain, replace the continuous level field
for surface mobs. How the regions are built from a zone's recipe, and the
recipe format: [spawn_regions.md](spawn_regions.md). Implementation:
`mods/ENTITIES/grug_mobs/spawn_regions_core.lua` (the builder, shared with
the offline renderer), `spawn_regions.lua` (data, spawner, leaders, seams),
`camps.lua` (camp slots), `density.lua` (budget), `spawn_policy.lua` (ABM
gate, protected surface).

- **One data file per zone**, `mods/ENTITIES/grug_mobs/data/zones/<zone_id>.spawns.json`,
  with its `recipe` (belts, kinds, camps, leaders, quest places, critters).
  A file without a recipe, or with a `palette` (the named-zone palettes of
  before Round 28, removed in Round 81, ruling 6), fails the load.
- **Every zone spawns from its regions:** its ABM rows keep only the
  recipe's critters (the Gull with its beach host) and, in Gravesalt,
  Skyglass and both islands (the zones whose palette had it), the Rift
  Spawn's surface row with its host ground and night clock (the catalogue
  keeps its spawning, Round 28 S2c); every other surface row is refused, and
  since Round 30 a surface row no zone keeps registers no ABM at all (§4).
  Unchanged everywhere: underground rows and their depth level, the water
  rows (Kraken, Reed Angelfish, the sharks, the Tide Goby; the zone water
  families spawn from the recipes' water kinds since Round 51), named rares, vendors, guards and
  guard posts, and the mapgen content. Since Round 28 (S2, W1) every one of
  the 38 zones has a recipe.
- **Ambient spawner.** Once a second per player (the players spread over
  the second in four slices), one random column in the ring 24–64 nodes
  around the player (24 = `mob_nospawn_range`) in a zone with a recipe: the
  highest natural ground node with air above within ±48 of the player (biome
  surfaces and their fertile and exposed variants; never leaves, wood or
  water), the region there (spawn_regions.md), one role of its kind's roster
  for the current clock (weighted), then the gates below; the mob stands on
  the ground node if its box fits. Camp regions spawn only through their
  slots. Crab roles keep the Shore Crab's host (dry `default:sand` within 6
  nodes of sea water). **Light** keeps the ABM rows' behaviour: the spot's
  natural light at noon must be at least 10 (no cave floor and no roofed
  room even under a lamp, while ground under a leaf canopy counts), a day
  pick needs light ≥ 10, and at night a hostile pick needs light ≤ 5, so
  torch-lit ground stays safe. **Blight ground** (Round 28 S2b): a
  zombie-family role set on `grug_nodes:blight_dirt` is sunproof
  (`light_damage = 0`, the legacy blight row's rule; one helper,
  `grug_mobs.blight_sunproof`), and by day a role that burns in daylight
  spawns only there, so a day roster may hold blight-ground zombies
  (Stillgrave). No per-mob row gate, domain or spawn check
  applies to a region spawn (the recipe is the authority). Every region mob
  carries `_grug_area = "<zone_id>/<kind id>"` and `_grug_spawn_clock`
  (both persisted) and a level rolled uniformly in its role's range (the
  belt's levels ∩ the role's catalogue levels), handed over right after the
  spawn (`grug_mobs.relevel`, `levels.lua`): a mob that has not levelled yet
  takes it on its first tick instead of the level field, the def floor and
  the cap; a mob that already levelled while activating (families with a
  composed look, such as bandits) has its level, stats and composed look
  re-derived at once. The tier never changes. Its wander leash is the
  ordinary one: 32 nodes around its spawn point (`combat_stats.md`).
- **Dawn departure** (Round 35). By day a free region mob spawned for the
  night (`_grug_spawn_clock = "night"` and a kind's tag; camp members,
  leaders, rares, bosses, summons and tamed or owned mobs never carry both)
  leaves: it is removed quietly with mobs_redo's despawn smoke puff, without
  drops, XP or kill credit, unless it is in combat (a target, the attack or
  runaway state, an engagement or the evade run home) or a player is within
  **64 nodes on every axis** (a cube; Round 45 playtest, the user's decision,
  32 nodes as a sphere before); then it leaves as soon as neither holds. Day
  is the spawn clock's day phase (04:30–19:30). 64 nodes lies beyond the
  24-node spawn distance and every surface mob's view range (at most 18); a
  night mob whose block wakes by day (active-block range, about 48–80 nodes)
  mostly stands farther out and leaves, one that wakes closer stays until
  the player moves off. Each night mob checks once a second
  (`grug_mobs/dawn.lua`); every other mob pays one field test per step.
- **Drift band.** No aggressive role spawns within 16 nodes of a road,
  bridge, village, PvP fortress or war camp (Round 31), start town or
  capital city (the spot and two rings of
  eight probes at 8 and 16 nodes, the same point test as the idle push of
  ruling 2, without its claims: a claim has no band); neutral roles and
  critters may.
- **Protected surface (ruling 3).** No ambient non-critter spawn — ABM row
  or region — on a road corridor or bridge (half width + 1, ±5 vertical), a
  village's building core, a Round 31 PvP fortress or war camp with its
  10-node protection margin, a start town's footprint, a capital city
  (asked only in zones whose zone session publishes a `capital` anchor) or
  (Round 85) any column of the arena Breach Road's footprint and fringe
  ([pvp.md](pvp.md) §6.4).
  Bandit and Mirefolk camps and other POIs are not refused (their own mobs
  spawn there); critters may still appear in towns.
  An active housing claim refuses hostile spawns as before.
- **Density.** The §0 budget keeps its species-aware refill over the
  region's roster for the clock: point budget = the zone budget (15 by day,
  23 by night, × `ZONE_DENSITY`) × the kind's density class (`sparse` 0.5,
  `normal` 0.75, `dense` 1; rounded, never above the zone budget); a role's
  share = budget × its weight ÷ the roster's weight (rounded, at least 1);
  below share ÷ 1.5 (rounded up) a role always refills, up to its share only
  while fewer than the budget of free region mobs spawned at the current
  clock stand within the 128-node counting radius (day animals still about
  at dusk do not block the night), never above its share. Camp members,
  leaders, rares and bosses are not counted.
- **Camps (ruling 37)** — bandits, poachers and mirefolk of a recipe camp at
  the spot its region map picked by rule, or on the camp POI its recipe
  names (Round 28 S2; in its stated belt): `slots` members, each death
  refilled after a roll in `respawn` (30–60 s), a spot within 40 nodes of the
  camp centre and at least `min_player_distance` (16) from every player.
  Members roam free under the normal wander leash and carry the camp's tag
  and levels. A camp is counted and refilled only while a player stands
  within 48 nodes of its centre horizontally (the leaders' range,
  `active_block_range` − 1 mapblocks) and the centre's mapblock is active
  (Round 81, audit MOB2-03: from further out its far members were inactive,
  read as dead and refilled, and the camp overfilled). The first look after a
  server start fills what is missing at once; later refills follow the slot
  queue with dormant catch-up (world.md §4a), and a look after an absence
  starts the refills of newly missing members at the last look plus one
  interval. The camp fires are scenery (so a recipe camp on a POI is its only
  population; since Round 81 they keep no timer); guard posts keep spawning.
- **Leaders (ruling 38)** at their rule-placed spot on every seed (a camp
  centre, or the cell farthest from roads of the largest region of a kind,
  with a fallback chain inside the belt and 32 nodes between leaders,
  [spawn_regions.md](spawn_regions.md) step 8; snapped to the
  nearest standable column within 4 nodes), with the level at the top of
  their region; `_grug_leader = true`, no area tag. A zombie-family leader
  stands on the nearest blight-dirt column within 16 nodes of its spot when
  there is one (a cell is typed by its majority biome, so the spot's own
  column may be another's), and any leader set on blight dirt is sunproof:
  Mortuary-Clerk Hush survives the day (Round 28 S2b). Every leader sub-type is
  1.15× the base model's size (whatever the catalogue's `size`) with 1.5×
  the HP of its level and tier (`grug_mobs.LEADER`, `levels.lua`); a Round 31
  PvP camp captain is the same leader on the guard chassis, normal tier. A
  leader spawns when a player is within 48 nodes of its spot (inside the
  player's active blocks: `active_block_range` − 1 mapblocks, so the unsaved
  leader is never dropped and re-added), none within 24, and its timer has
  run out; it is never saved with the map. A kill
  starts its `respawn` (300 s, game time, mod storage); a leader that
  vanished with its unloaded block returns on the next visit.
- **Seams** for other systems (`grug_mobs.spawn_regions`):
  `zone_has_recipe`, `get_area(zone, id)` and `area_roles(zone, id)` (an
  area a quest names is a kind or a camp), `zone_area_ids(zone)`,
  `leader(role)` (zone, level, respawn), `leader_pos(role)`, `map(zone)` (the
  compact form, spawn_regions.md "Cache and memory"; `full_map(zone)` builds
  the full map for tools),
  `region_at(x, z)`, `level_at(x, z)`, `describe(zone, target, mode, ref)` and
  `direction(zone, target, from_pos)` (spawn_regions.md, Directions).

## 5. Per-race woods & build sets (LotT pattern)

Pattern from lottplants/lottblocks: per-race tree + wood + a small
build-material set; settlement schematics use ONLY their race's set →
instant visual identity, and "same loot, different look" between
mirrored biomes. Wood from all six trees is `group:wood` (base recipes
accept any; race woods matter for looks + settlement schematics).

| Race | Tree (name) | Tree source (Round 47: the generator's species) | Nodes (new unless BASE) | Build-material set | Grows in |
|------|-------------|------------------|--------------------------|--------------------|----------|
| Human | Oak | apple | default tree/wood (desc "Oak") | oak planks, cobble, brick, thatch (grug_nodes:thatch, straw retint) | meadows, deep forest |
| Dwarf | Mountain Pine | pine | default pine | pine planks, stonebrick, grug_nodes:carved_granite (stone retint) | pine hills, crags edge |
| Elf | Silverwood | silverwood (its own tall, columnar species) + **new** great_silverwood.mts (treehouse base, §1.4) | grug_trees:silverwood_{tree,wood,leaves,sapling} — pale bark/leaf retint of aspen | silverwood planks, grug_nodes:marble (white stone retint; sold by dwarven vendors — trade hook) | elf forest only (the deep forest grows real aspen, §2) |
| Orc | Spikethorn Acacia | acacia | default acacia | acacia planks, grug_nodes:adobe (dry-dirt+straw craft), bone block | savanna, badlands edge |
| Troll | Kapok | jungle tree + kapok | default junglewood (jungle bark M on the tree, Round 47) | jungle planks, mossycobble, grug_nodes:carved_totem (deco) | jungle edge, deep jungle |
| Undead | Gravewood | gravewood (bent, forked dead wood with scattered grey dead leaves) | grug_trees:gravewood_{tree,wood,leaves,sapling} — blackened apple-log retint | gravewood planks, grug_nodes:cursed_cobble (mossycobble retint), bone block | blight, bone forest, swamp variant |

**Tree shape nodes** (Round 47, `grug_trees/shapes.lua`; the approved
concept in [tree-rework-handoff.md](../planning/tree-rework-handoff.md) §3).
Seven wood types — `apple` (`default:tree`), `jungle` (`default:jungletree`,
also kapok), `acacia`, `pine`, `aspen` (`default:*`), `silverwood` and
`gravewood` (`grug_trees:*`) — each get four pieces:
`grug_trees:<wood>_quarter` (a quarter of an octagon trunk, mesh
`grug_tree_quarter_oct.obj`, facedir 0–3), `_base` (limb base, 12/16),
`_branch` (10/16) and `_twig` (6/16), connected boxes whose bark grain
follows facedir 0 / 4 / 12 (along y / z / x). Each piece drops its trunk,
copies its groups and sounds, keeps its leaves from decaying within 3 nodes
(radius 3 for every wood, the shapes included) and cannot be placed by a
player. Twigs join a leaf only above them (the seven woods' leaves and the
swamp leaves declare `connect_sides = {"bottom"}`; the swamp leaves and
hanging moss, strand and end, decay to gravewood wood); the base and the twig join the ground only
below them (every `group:soil` and `group:sand` node and `default:gravel`
declare `connect_sides = {"top"}`, 27 nodes with the swamp ground and the
swamp moss). The
jungle tree and the jungle pieces wear the jungle bark M (`grug_trees_jungle_bark*.png`, CC0). The
world generator, saplings and town trees place the pieces (Round 47 lanes TB/TC).

**Saplings** (Round 47) grow the generator's tree of their species — apple
(`default:sapling`), jungle tree, kapok (`default:emergent_jungle_sapling`),
acacia, pine, aspen, silverwood and gravewood — with a seed hashed from the
world seed and the sapling's position, so one spot always grows the same
tree (`grug_trees/growth.lua`). The growth conditions stay default's (soil
below), with natural light 13 as at noon since Round 48: daylight only, a
glass roof lets it through, torches never count ([farming.md](farming.md)). A tree takes only free cells (air or a plant a node may
replace) that the terrain guard allows; a wood cell that does not fit fails
the growth and the sapling tries again later, a leaf there is left out.
Roots test the real ground. Placing a sapling checks protection over the
volume its species can grow into (x and z ±8, up to its tallest tree).
Apples grow as natural apples (param2 0) and regrow. **Town trees**
(`wp13/dressing.lua`) are the generator's trees too, in the palette's wood,
drawn from a town pool of 24 trees per species in four turns (the same
in every world): four candidates hashed by the spot, then the eight
narrowest at the spot and one node beside it. Wood needs the
composition's ground under it, its trunk foot on wild soil and no built
cell except another town tree's leaf; a leaf off the ground or on a built
cell is left out, so crowns interleave and merge (at most half the leaves
left out). Stems keep 5 nodes apart, 3 in a capital's grove (four stems
per quarter between its cross paths). A spot where nothing fits stays
treeless; every grove and copse plot has trees. **Town greening**
(Round 47, a first version): after a start or a capital core is built,
its open wild ground gets small groups of 1–5 of the race's trees on an
11-node hashed lattice, never on roads, plazas or paving, 4 nodes clear of
every NPC socket and door (`wp13/layout.lua` `green`); the capital plots
green their yards the same way. **The six starts carry half their trees**
(the user, 2026-10-19): a start writes only every second tree that fits,
its own woods, orchards and groves and its greening alike, and a skipped
tree's stem still keeps the spacing, so the spread stays even (Kapok's
three emergent giants are kept); the capitals' trees are unchanged.
**Capital greening**: the city ground
between the core, the plots, the streets and the squares carries the same
groups (`wp13/city_green.lua`, written by the capital's city edge overlay
per mapchunk, per world): every cell inside the city and 12 from the wall
line, wood clear of every plot's collar and approach, leaves of the plot
itself, the trunk on dry level ground off the streets; between groups a
priority by hash keeps stems 4 apart and wood apart, crowns merge. A tree
whose wood a later prop of a composition overwrites is taken out whole.

Missing assets summary: silverwood + gravewood textures (retints),
great_silverwood.mts treehouse schematic (WP13; ordinary trees are generated), adobe/
marble/carved_granite/thatch/bone block/cursed_cobble/carved_totem
node textures (retints). All 2D retints of MTG media (CC BY-SA 3.0) —
license-clean, keep attribution.

## 6. Base-material map (both continents feed all base recipes)

The universal metal/pick spine is available on both faction sides and never
requires a gem: Bronze (Copper + Tin), Iron,
Steel (Iron Bar + Anthracite), Silversteel (Steel + Silver), Embersteel
(Steel + Emberglass) and Abyssal Steel (Steel + Abyssal Crystal).
Quartz is a universal T1 mineral and enchant input without a cut form. Emberglass and Abyssal Crystal are
universal fantastic progression resources rather than gems.

Gems are depth-tiered and the same in every region (Round 29,
`items_crafting.md` §3.0.1): T1 Citrine, T2 Jade, T3 Garnet, T4 Sapphire,
T5 Ruby, T6 Diamond, each in its own tier rock at about one per 512 host
nodes and, thinner, one and two tiers deeper (Round 46). The signature wood follows the owning `race_region` column:

| Faction | Race region | Signature wood |
|---|---|---|
| Accord | Human | Oak |
| Accord | Dwarf | Mountain Pine |
| Accord | Elf | Silverwood |
| Throng | Orc | Spikethorn Acacia |
| Throng | Troll | Kapok |
| Throng | Undead | Gravewood |

- At y = −501 and below, territory is contested. Players can mine through
  opposing deep columns without gaining ownership of the surface above.
- Abyssal Crystal begins in T5 on both sides before a T6 pick is required;
  its density is `world_zones.md` §11's (one per 512 host nodes in the lower
  half of T5, one per 256 in T6). Ordinary ores, the T6 gems (Diamond, Ruby,
  Sapphire) and Abyssal Crystal receive +25%
  density at y = −1500..−1999 and +50% at y ≤ −2000, capped and implemented as
  placement rather than respawn.
- The Wyrmglass Crown and Stormscale Summit apex camps have no renewable gem
  sockets: renewable ores are removed entirely, camps included (user decision
  2026-09-29, WP audit E5).

| Material | Tier | Accord sources | Throng sources |
|----------|------|------------------|---------------|
| Light leather `[leather]` | 1–15 | boars | plague boars |
| Feather (fletching) | 20–60 | crag eagles, carrion crows | vultures, carrion crows |
| Leather `[leather]` | 10–45 | wolves, stags | hyenas, jungle lynxes, blightfang wolves, zebras, panthers* (*fringe gives A access too) |
| Heavy leather `[leather]` | 25–60 | bears, elder bears, rams | plaguehide bears, jungle apes |
| Scaled hide `[leather]` | 25–60 | crocodiles (swamp), serpents (fringe) | crocodiles, serpents |
| Sleek pelt (Leatherworker T5/T6 input) | 38–60 | panthers (jungle fringe) | panthers (deep jungle) |
| Linen **scrap** (trash tier, sells; the T1 cloth) | 1–10 (Round 46: the band tables drop it in band 1 only) | band-1 zombies and outlaws; the outlaw, goblin and mirefolk leaders' bonus; underground skeletons and goblin miners (static rows) | same |
| Linen cloth | 10–30 | home-zone **bandit camps**, mirefolk | same |
| Heavy cloth | 25–45 | frontier bandit camps, war-front raiders | same |
| Raw silk (`grug_mobs:spider_silk`; Tailor T3+ — silkweave, silk and stormweave bolts) | 21–60 | deep-forest/fringe spiders; both 41–50 fronts by night (Round 46); T5–T6 outlaws | bone-forest/jungle spiders; the same fronts and outlaws |
| Food plants (everyone, farmable) | all | potatoes/corn (meadows), berries (hills, elf forest), apples, melon (fringe), mushrooms (deep forest/swamp), meat/fish everywhere | corn (savanna), melon (jungle), berries via forest patches, mushrooms (bone forest/swamp), meat/fish |
| Food plants, **found-only** (everyone, never farmable) | 51–60 | wild cocoa (The Skyglass Canopy — shared contested front, §2), rock salt (coast beaches) | wild cocoa (The Skyglass Canopy — shared contested front; Stormscale Summit — offshore island bonus, §2), rock salt (coast beaches) |
| Healing herbs T1 (Alchemy; Round 60: by level band) | 1–30 | gravemoss (every start zone, Copperfell, Whitebridge) | gravemoss (every start zone, Mournfen, Whispering Reedlands) |
| Healing herbs T2 | 11–40 | dragonweed (every 11–20 zone, Frostbarrow, Ashenward) | dragonweed (every 11–20 zone, Ossuary, Bannerbreak) |
| Healing herbs T3 | 21–60 | crimson lotus (Whitebridge, Glassroot; Broken Causeway, Skyglass shared) | crimson lotus (Whispering Reedlands, Thunderroot; the same fronts, Stormscale) |
| Spices T1 (everyone gathers; Alchemy + Cooking use) | 1–20 | sunleaf (every start and 11–20 zone) | sunleaf (every start and 11–20 zone) |
| Spices T2 | 21–30 | marshbloom (swamp) | marshbloom (swamp) |
| Spices T3 (stormkelp also weaves the Tailor's T6 stormweave bolt, `items_crafting.md` §3.5) | 41–60 | stormkelp (coast) | stormkelp (coast) |
| Alchemy reagents (mob) | 25–60 | venom gland/sac, bear claw (slime gel, one faction, has no recipe use since Round 33) | identical (shared tables) |
| Woods | all | oak, pine, silverwood (+jungle at fringe) | acacia, kapok, gravewood — all `group:wood` |
| Universal ores/progression crystals | depth axis | own-side continental underground + applicable generic drops | same base density |
| Gems | depth axis (own tier rock, thinner two tiers deeper) | all six, each from its own tier rock | same |

Every row has at least one source per continent. Race woods are
deliberately asymmetric (identity); base recipes accept `group:wood`.

**Two rows moved with the critter rework of §3.0 (2026-08-08).** *Light
leather* lost rabbits and hares — critters drop food only — and the row's
"rams" entry was stale anyway (§3.1 gives the Mountain Ram **heavy**
leather, which is why that family is prey and not a critter). The Boar
carries the tier alone now, and it exists on both continents, so the
"one source per continent" rule holds. *Feather* is a row for the first
time: it used to fall off the Gull and the Parrot, i.e. off two 1 HP
critters, and now comes off the **bird-of-prey table** (§3.2) plus the
Carrion Crow, which is prey rather than a critter — so arrow fletching
is behind a fight on both sides.

**Cloth supply, precisely** (resolved in WP6): zombies and skeletons
drop **linen scrap**, which is vendor trash, *not* the tailoring
material. The cloth line comes from **humanoids** — home bandit camps for
linen, frontier bandit camps for heavy cloth, and mirefolk camps for linen.
The camp supply is therefore the whole cloth economy, and WP6 ships **12
deterministic bandit camps**. WP40 migrates them to the catalog's exact two
per race region: one home-zone linen camp and one frontier heavy-cloth camp
(`world_zones.md` §8). Since Round 28 the recipe camps (§4.2), on those camp
POIs or placed by rule, are the camp populations; [zone_mobs.md](zone_mobs.md)
lists each zone's camps.

## 7. Asset shopping list (models; licenses per docs/research/assets/mobs_animals.md — re-verify in source repo before import, AGENTS.md rule)

| Mob(s) | Source | License (code/media) | Work needed |
|--------|--------|----------------------|-------------|
| Boar, Zombie | already vendored | GPLv3 / CC BY-SA 4.0 | retints only |
| Rabbit, Parrot, Skeleton, Wolf, Slime→Ooze, Squid→Kraken, Polar bear→Bear, Sheep→Ram, **Bat→Cave Bat, Silverfish→Cave Crawler/Bone Weevil, Chicken→Bog Fowl** | VoxeLibre mobs_mc | GPLv3 / CC BY-SA 4.0 | mcl_mobs→mobs_redo port (pattern known), retextures; the four critters of §3.0 are **zero-download** — the meshes were already on disk |
| Spider, Stone Golem | mobs_monster (TenPlus1) | MIT / CC BY 3.0 | drop-in mobs_redo, retint |
| Hyena, Zebra, Eagle/Vulture, Leopard→Panther, Cobra→Serpent, Crocodile, Monkey→Ape | animalworld (mt-mods) | MIT / MIT (**sounds: verify per file, freesound CC**) | mobs_redo-native; texture pass toward 16px style |
| Reindeer→Stag, Song bird→Gull/Crow | animalia (ElCeejo) | MIT / MIT | asset harvest, re-register on mobs_redo, remap anim frames |
| ~~Raptor~~ → **Jungle Lynx** | paleotest media unverifiable per file → big-cat retint of the panther mesh (animalworld, MIT) | MIT / MIT | fallback executed in WP6, retint only |
| Bandit, Mirefolk | character.b3d + skins | LGPL 2.1 mesh; LotT skins CC BY-SA 3.0 | 2D skin work (mirefolk fully custom) |
| Shore Crab / Reef Lurker | Liil/Wilhelmine crab (`grug_mobs` LICENSE-media §9) | MIT / MIT | shipped; spawn rule §3.1/§4 |
| Trees/nodes | MTG media retints + 2 hand-built schematics | CC BY-SA 3.0 | see §5 |

Never import without checking LICENSE in the source repo; document
every file in the mod's LICENSE-media.md.

## 8. Resolved decision points (2026-08-06)

All four flagged points were decided per recommendation; points 2, 3
and 5 record what WP6 then actually shipped.

1. **War coast** = local band biome + battlefield decoration overlay,
   no separate biome.
2. **Raptor**: verify the paleotest media license per file; on failure
   replace the family with "Jungle Lynx" (big-cat retint, same pack
   verb and drop table). **The fallback was executed** — the paleotest
   media could not be verified per file, so the family ships as the
   Jungle Lynx (same verb, same drops, `raptor_claw` item id kept).
3. **Mirefolk is in** (custom 2D skin work). The Shore Crab was first
   deferred until a licensed model was sourced; it has since shipped with
   the MIT Liil/Wilhelmine crab model, together with its elite Reef
   Lurker, under the §3.1/§4 rows.
4. **Jungle fringe reuses the deep Troll jungle nodes 1:1** on the Accord
   side (max drop symmetry, zero new assets). Since 2026-08-11 this names
   `grug_deep_jungle` explicitly: target top
   `grug_nodes:dirt_with_canopy_litter`. **Done with WP40 R7**: the manifest row
   `grug_jungle_fringe|grug_nodes:dirt_with_canopy_litter`
   (`grug_mapgen/wp40/r7_r6_manifest.lua`) is the shipped ground, and the
   fringe's jungle trees and junglegrass place on it.
5. **The boar's "charges"** is implemented as a **mid-range rush**, not
   a wind-up gallop: the same impulse the panther's pounce uses,
   flattened horizontally, fired at 4–10 m with an 8 s cooldown. One
   verb helper serves both families, and the boar reads as a charger
   without a second state machine.

## Round 28 sub-types and loot by band

Rulings 35 and 36 (`docs/planning/round28-questing-leveling-plan.md`); data
formats in the design frame §4.1–§4.3. All of it is data in
`mods/ENTITIES/grug_mobs/data/` (`subtypes.json`, `tints.json`,
`items.json`, `drops.json`), loaded by `grug_mobs/subtypes.lua` after every
mob file. A missing or empty file means no data, and without data every mob
behaves as before. The shipped files are copies of the reviewed design
catalogue (`docs/planning/round28/design/catalog/`; Lane E1): 218 sub-types
(45 leaders, 10 corrupted, below, and Round 51's 17 water sub-types), 12
tints, 122 items (94 signatures, of which 89 new, 24 existing generic
materials and 4 quest items) and 27 drop families. The catalogue is the
source; edit both together.

**Sub-types.** Each record registers `grug_mobs:<role>` as a copy of its
`base` registration's original definition: same mesh, animations, verbs,
speeds and senses, and the base's static drops as the fallback. A role must
not collide with an existing entity name, and the base must be an ambient
mob (not a sub-type, guard, king, dragon or other fixed-level actor), and an
aggressive sub-type needs a base with an attack (an aggressive copy of a
critter would chase players and never strike); a violation stops the load.
Everything else of the base comes along, including its sun burn (zombie
sub-types burn like the Zombie).

- **Size:** `size` multiplies `visual_size` and the collision and selection
  boxes together (a rotated selection box stays rotated). An elite sub-type
  then gets the elite ×1.4 on top, like any elite.
- **Disposition:** `neutral`, `aggressive` or `critter`, added to the
  disposition table under the new name (an existing name is an error); the
  disposition forces its fields as for every mob (neutral: no acquisition,
  no group alert; critter: the critter tier).
- **Tier, name and leader are authored.** `tier` (`normal`/`elite`) is
  fixed: no spawn roll of the base family may promote a sub-type (the
  1-in-10 Elder Bear and Silverback rolls only apply to the base names), and
  the display name is put back if a roll renamed it. `leader: true` marks a
  named leader (normal tier in 1–30).
- **Names (Round 38, the user's accepted names of 2026-10-06; plan
  [§2.2](../planning/round38-mob-names-plan.md#22-name-rules-hard)):** every
  mob's name is one slot's in `data/names.json` (zone, source, level band;
  [quests.md](quests.md#the-quest-name-guarantee)), and a name is
  the exact quest target. The rules:
  1. **Words:** normal mobs, critters and guards at most two; named mobs,
     elites and bosses at most three (the three-word names of Round 37 were
     kept).
  2. **No signal words** (Small, Large, Braindead, Confused …): size and the
     coloured nametag carry the rank; the Round 28 start ladder is gone.
  3. **Piglet** is reserved for the level 1–2 pigs of the six start zones
     (the first kill quest, `*_hunt_01`), with the zone's flavour ("Barley
     Piglet").
  4. **One name, one level stretch within one drop tier:** a name may span
     several bands only where they join without a gap inside one drop tier
     (21–23 with 24–26, never 27–29 with 30–32 or 40–42 with 47–49), over
     every zone that uses it. A capital's L20–23 slot counts as tier 3 (the
     user, plan §6 item 11). The world slots (underground casts, water mobs,
     the faction guards, unplaced sub-types; their level comes from the
     place) are exempt (items 9, 10). Since Round 51 a water family that
     lives in zone water is no world slot: its sub-types are zone slots and
     bound by this rule (below, "Round 51 water families"); the fixed-level
     water mobs (Kraken, Bay Shark, Abyssal Shark) and the critter fish stay
     world slots.
  5. The faction names stay The Accord and The Throng; no name refers to an
     existing game.

  A name may be reused across zones; a family keeps a recognisable voice
  (Piglet, Shoat, Porker …), the zone's flavour is a nudge. A PvP garrison's
  guards carry their post's name, never the town guards' "Accord
  Guard"/"Throng Guard". `tools/r38_names/check_rules.py --shipped` checks
  the shipped names against rules 1–4 (the naming gate since Round 38; the
  Round 28 `tools/r28_names/build_review.py` is retired),
  `tools/r38_b1/gen_names.py --check` that names.json and the catalogue
  displays are in sync. The name tag colour shows disposition. The family
  and loot tables of this file keep the Round 28 entity names as family
  labels (Giant Rat, Zombie, Giant Spider, Dungeon Master, Lava Flan, Land
  Guard); what a player reads is the names file's name of each slot (the
  base Giant Rat shows as Pit Rat, the base Zombie underground as Buried
  Miner).
- **Levels:** `levels` [lo, hi] clamps the level the mob gets at its first
  step (the floor is also the fallback where the level field has no value);
  a spawn region's belt narrows it further (§4.2).
- **Name and zone tint:** since Round 38 every mob's name comes from
  `data/names.json`, one name per slot (zone, source, level band; `names.lua`,
  [quests.md](quests.md#the-quest-name-guarantee)), and `display`
  is the fallback; `tint_by_zone` is read from the zone of the spawn tag,
  else of the spawn position on the first activation; the zone is persisted
  with the mob. A tint id from `tints.json` is either a baked
  texture that replaces the body texture (every material slot carrying the
  mesh's first non-blank texture; blank overlay and held-item slots keep
  theirs) or a texture modifier appended to it. Elite and rare tints layer
  on top. The entity name stays the role, so density weights and spawn
  palettes stay per role; quest kills count by the shown name. A humanoid's skin is composed
  again when its level changes (a region spawn is relevelled right after its
  first activation); the tint goes back on top of the new skin.

**Corrupted sub-types** (Round 36, the main line's story bible §3): ten
normal-tier variants of front families, marked only by **one shared ember
tint `#B4472A`** (`tints.json` `ember_light` 80, `ember` 110,
`ember_strong` 140 of 255 as `[colorize`, so each body stays readable), in
each zone they spawn in. Each joins its zone's mix as the minor role (25 %)
of a kind or camp whose replaced role stays elsewhere in the zone:

| Role | Name | Family / base | Levels | Where (kind, clock; belt) |
|---|---|---|---|---|
| `coal_purse_factor` | Coal-Purse Factor | outlaw / bandit | 41–50 | Causeway `alderwood` day (41–43), `toll_camp` (48–50); Shattered Line `trenches` and `ramparts` day (44–47) |
| `brandbound_collector` | Brandbound Collector | skeleton / skeleton raider | 41–50 | Causeway `floodmeadows`, `battlefield`, `toll_fields` night (41–50); Shattered Line `trenches`, `breach` night (44–50) |
| `tallow_sealed_husk` | Tallow-Sealed Husk | zombie / sun-dried husk | 41–50 | Causeway `floodmeadows`, `toll_fields` day (and their bank kinds; 41–43, 48–50); Shattered Line `ramparts`, `siegecrest` night (44–50) |
| `ash_writ_bowman` | Ash-Writ Bowman | outlaw / bandit archer | 51–60 | Gravesalt `saltroad_cliffs`, `watch_heights` night (54–60); Skyglass `paymaster_camp` (58–60) |
| `kiln_whisper_hexer` | Kiln-Whisper Hexer | skeleton / bog witch | 51–60 | Gravesalt `tomb_fen`, `mourning_mire` night (54–60) |
| `debtjaw_hound` | Debtjaw Hound | wolf / blightfang wolf | 51–60 | Gravesalt `tombwood`, `ossuary_wood` day (54–60) |
| `embergrit_gnawer` | Embergrit Gnawer | weevil / stone mite | 51–60 | Gravesalt `blight_terraces`, `whitewall` day (54–60) |
| `dunshade_prowler` | Dunshade Prowler | cat / panther | 51–60 | Skyglass `cloudwood` night (51–53) |
| `furnace_coil_serpent` | Furnace-Coil Serpent | serpent / serpent | 51–60 | Skyglass `rootways` night (54–57) |
| `sootlace_spinner` | Sootlace Spinner | spider / jungle spider | 51–60 | Skyglass `high_canopy` night (58–60) |

Two of them share their family noun with a sibling of their zone
(Tallow-Sealed and Mire-Cured Husk, Furnace-Coil and Glass-Fang Serpent): the
approved bible's names, told apart by the tint; the names check lists them as
exceptions (`names-proposal.json` `meta.sibling_exceptions`).

**Families.** A sub-type belongs to its `family`; an existing mob's family is
its own role (`zombie`, `giant_rat`, `boar` …), so a design puts sub-types
next to an existing mob by naming that role as the family. Group alert, the
pack call and the camp swarm answer the same entity name and, in addition,
mobs of the same family; the caller and the answering mob both take part in
group alerts (`group_attack`). A neutral mob never answers or calls anyone,
not even its own name (a neutral sub-type of a pack or swarm family stays a
single pull; `combat_stats.md` §4). **Start zones fight alone** (user ruling
2026-10-06): a sub-type whose levels end at 10 or below — exactly the roles
the six start zones' recipes place, camp defenders and chiefs included —
takes no part in group alerts, so it neither calls nor answers anyone; from
level 11 on nothing changes.

**Loot items.** `items.json` entries of kind `signature` and `quest` whose id
is not registered yet become craft items (`grug_mobs:` ids; an id in another
mod's namespace must be registered by that mod). Description = the name plus
the flavour line; the inventory image is the item's own icon
`<mod>_<name>.png` when `grug_mobs/textures/` ships one (all 93 new catalogue
items do: the Round 28 art set recorded in `docs/planning/round28/art/`, and
since Round 60 the three quest items' picked icons,
`tools/r60_storyart/paint_art.py`, and since Round 61 the Runner's Packet's,
`tools/r61_storyart/paint_art.py`), otherwise a tinted placeholder; the `icon` brief stays on the item as
`_grug_icon_brief`.
Signature items are mob materials (`grug_material`); their catalogue `tier`
(1–6) is both their vendor price in copper and their ingredient tier
(registered by `grug_professions`, so no profession recipe or enchant
takes one above its own tier). Quest items have no price and no tier, and
are soulbound (Round 60, group `grug_soulbound`,
[housing.md](housing.md)'s rule: only the carried inventory holds them;
dropping one destroys it, it drops again while its quest needs it). The
trader drop audit covers the band tables too. `generic` items are
existing ones. Any other kind is a load error.

**Loot by band.** A mob's drop family is its sub-type's `drops` (default its
family), else its role. The band is `floor((level − 1) / 10) + 1` (1–10 → 1,
… 51–60 → 6). Where `drops.json` has rows for the family and band, those rows
replace the mob's static drops (chance 1 in N, `min`/`max`); a leader (the
sub-type's `leader` flag or a placed leader's `_grug_leader`) adds the
family's `leader_bonus`. A family without a table, or without a row list
for that band, keeps the definition's static drops (a sub-type's are its
base's); an empty row list drops nothing (Round 46, where the sell-only rows
went). A looted kill also rolls a coin bag ([economy.md](economy.md) §1).
The player-tag rule, the profession drop hooks and quality loot apply
unchanged; a table can give drops to a mob that has no static drops.

Seven drop families are named after existing roles, so those existing mobs
(not only their sub-types) use the band tables in the bands listed, and their
static rows above apply only outside them:

- **Boar** (bands 1–3): meat 1/1 ×1 (was ×1–2), light leather 1/2, the band's
  tusk 1/3 (Boar Tusk, Ridged, Gnarled).
- **Zombie** (all bands): see its row above; the guaranteed flesh becomes 1/2
  (1/3 from band 3, Round 35) and the bar 1/10 becomes the band's tier bar at
  1/50.
- **Fox** (bands 1–3): meat 1/1, leather 1/3 (was 1/2), Fang 1/6 in band 1
  and 1/3 in band 2 (a T2 item; Round 35 halved the band-1 chance), the
  band's tail 1/3 (Fox Tail, Brush, Silver-Tip).
- **Bear** (bands 3, 4, 6): meat 1/1 ×1 (was ×2), heavy leather 1/3 (was
  1/2), Bear Claw 1/3 (was 1/4); the band's own claw from band 4 (Scarred,
  Blighted) no longer drops (Round 46).
- **Crocodile** (bands 2–3): meat 1/1; no guaranteed Scaled Hide any more.
  Its teeth (Crocodile Tooth 1/6, the band's tooth 1/3) no longer drop
  (Round 46).
- **Wisp** (bands 2–4): the band's mote 1/3 (it had no drops); band 4's
  Restless Wisp Mote no longer drops (Round 46), so band 4 drops nothing.
- **Mirefolk** (bands 2–3): linen cloth (band 2) or heavy cloth (band 3) 1/1
  ×1–2 (Round 46), the band's reed pearl 1/3 (band 3 only since Round 46:
  the band-2 Reed Pearl no longer drops), Shiny Scale 1/4; no Raw Fish any
  more.

**Quest-only drops** (ruling 41) use
`grug_mobs.register_participant_drop_hook(fn)`: once per kill with at least
one participant eligible for kill credit, `fn(self, names, death_pos)`
receives the sorted names of the players the quest kill credit receives
(online, within 40 m, not of the mob's own faction) and gives items itself.

Code seams for other lanes: `grug_mobs.family_of(name_or_role)`,
`grug_mobs.subtype(name_or_role)` (the parsed record or nil),
`grug_mobs.level_band(level)`, `grug_mobs.read_data_json(file)`.

## Round 51 water families

Sea plan rulings S10–S17 and §5 (`docs/planning/round51-sea-plan.md`), the
families, ladders and names of the NAMES lane accepted by the user
(2026-10-19; `tools/r51_names/draft.json`). Water is a complement, not a
second land: five new families next to the crab, the crocodile, the Reed
Angelfish and the Kraken. Models and textures from animalworld (MIT,
`grug_mobs/LICENSE-media.md` §3); all of them silent until the user picks
sounds.

| Family | Disposition | Moves | Sub-types or slot | Fish loot |
|---|---|---|---|---|
| Tortoise | neutral (bites back; shoots back from range) | amphibian (walk 0.5, run 3, 3.75 in water) | 6 by drop tier: Pond Terrapin (1–10), Sandbar (11–20), Knobshell (20–30), Ridgeshell (31–40), Ironshell (41–50), Stoneback Tortoise (51–60) | the band's fish 1/1, meat 1/2 |
| Frog | aggressive | amphibian, hops (run 3.4); bites with its walk frames | 6: Marsh Frog, Bog Toad, Fen Croaker, Mire Bullfrog, Wartback Toad, Blackwater Toad | the band's fish 1/1, meat 1/3 |
| Stingray | aggressive | pure swimmer (run 3.5) | 5: Sand Ray, Shoal Ray, Barbtail Ray, Thornback Ray, Wyrmwake Ray (no tier 5) | the band's fish 1/1 |
| Shark | aggressive | pure swimmer | world slots: Bay Shark, fixed L30, normal; Abyssal Shark, fixed L70, elite (1.8 × the Bay Shark, about 2.5 × with the elite ×1.4) | Bay Shark Mire Carp 1/1 ×1–2 and meat; Abyssal Shark Storm Tuna ×3–6 and meat ×3 |
| Goby | critter | pure swimmer | world slot: Tide Goby, L1 | Raw Fish 1/1 |

- **Amphibians** (tortoise, frog) float and do not fly, like the crocodile:
  they walk on land, swim at the surface and follow their target through
  harmless water and up a bank (Round 34, `combat_stats.md` §4 "Mobs in
  water"). They may live near land (S10). The
  amphibians (`_grug_amphibian`: tortoise, frog, crocodile and the crabs,
  none hurt by water) swim at one height, feet half a node under the surface
  (the shell or back just breaking it); the frog plays its swim clip there,
  the tortoise (no swim clip in its model) paddles with its walk clip. Every
  other floating mob — humanoids, land mobs, bosses, mobs hurt by water —
  keeps the old float that lifts it out of the water and back (the user,
  2026-10-19: a mob that water hurts may still jump to survive).
- **The Tortoise is not to be kited** (Round 84, ruling 3; all six
  sub-types, the Pond Terrapin of the start lakes too): it still picks no
  target by itself, but a hit from any distance makes the attacker its
  target, and above 6 nodes it answers with a ball of mud (normal ranged
  damage for its level, the shot every 2.5 s or so, a slow of **45 % for
  3 s** through the one mob-slow slot it shares with webs and hexes) from up
  to **33 nodes**, just beyond the longest player range (31: bow skills 25,
  Long View +3, the elf passive +3). Below 4 nodes it bites. It runs **3** on
  land, so an unslowed player still walks away from it, and **3.75** in
  water, faster than a swimming player (about 2.7). The shot reuses the bite
  clip and is silent. Numbers are rough targets, tuned after play.
- **Pure swimmers** (stingray, sharks, goby) never leave the sea water
  (`grug_mobs/swimmer.lua`, as the Kraken and the Reed Angelfish). A fighting
  swimmer never acquires a player out of its reach — neither in water (feet
  or body in a water node) nor on a boat — and a target that leaves its
  reach **resets** it (S11): it forgets the fight, heals to full and swims
  back to its spawn point in deeper water (`combat_stats.md` §4).
- **Drop tiers and level 20.** The tiers run 1–10, 11–20, 20–30, 31–40,
  41–50, 51–60: T3 starts at 20 so a capital's L20–23 belt takes the T3 name,
  and T2 ends at 20 so an L18–20 belt takes the T2 name. Which sub-type a
  level-20 mob is follows from its belt, never from the level: a belt takes
  the family's sub-type of the tier that holds most of its levels, the
  higher on a tie (`tools/r38_names/check_rules.py` `effective_tier`), so an
  L18–20 belt's kind lists the T2 role and an L20–23 belt's the T3 role; a
  lone L20 would be T2. Either way a level-20 mob drops band-2 loot
  (`floor((20 − 1) / 10) + 1`).
- **Sizes.** The draft's sizes are the shown sizes; the catalogue's sub-type
  sizes stay within 0.75–1.3 because the bases are enlarged (tortoise 1.1,
  frog 2.16, stingray 1.15 of the model).
- **Quest-ready** (S17, sea plan §5): each zone-water family is a ladder of
  sub-types inside one drop tier each, so its names are the exact kill
  targets and pass rule 4; the sharks are world slots with one level; the
  critter fish are never kill targets (their fish count for item
  objectives). Each zone-water sub-type spawns from a water kind of its
  zone's recipe, so a quest may name it with or without an area
  (`zone/kind`); its names are zone slots (`tools/r38_b1/gen_names.py
  --proposals tools/r51_names/draft.json`).

**Where they spawn.** By water band, from the column's
water query ([spawn_regions.md](spawn_regions.md#water-kinds-round-51)):

| Band | Water | Mobs |
|---|---|---|
| Sea shallows | bay, belt and channel water within 16 nodes of dry land or at most 6 deep | Tortoise (follows ashore, S10) |
| Coastal waters (`sea_deep`) | the rest of the bay, belt and channel water | Stingray (pure swimmer, away from land) |
| Lake | lakes and swamp pools | Reed Angelfish first while fewer than 2 swim within 32 nodes (critter, water at least 2 deep); else Frog (3 in 4), Tortoise (1 in 4; S15) |
| River | rivers | Frog |
| Bay middle | bay water 40+ nodes from dry land and 16+ deep | Bay Shark, L30 (its own row, S12) |
| Open sea | beyond the belt | Kraken, Abyssal Shark (a rare spawn: a tenth of the Kraken's rate, S13) |
| Any sea water | bay, belt, channel and open sea, under the surface | Tide Goby (critter, its own row) |

The zone kinds take the belt of the column's level (a channel: its
island's, L60 Wyrmwake Rays); the home belts (levels 1–2) hold no frog and
no stingray, only the tortoise. A sea column beside another zone's water
spawns nothing, so a channel patch inside a mainland belt shows no L60 mob.
The sharks and the goby appear at the surface or the sea floor through the
merged water spawn ABM like the Kraken and the Reed Angelfish; the zone
families through the ambient region spawner's one attempt per player and
second, whose column now may be water.

**The Reed Angelfish** (freshwater critter; model and texture: ElCeejo's
MIT-licensed animalia angelfish, `grug_mobs/LICENSE-media.md`) gives no XP
and no quality loot; a kill drops exactly one ordinary Raw Fish (the better
fish come only from fishing), and it is never a kill target. Like the Kraken
it never leaves the water: no climbing onto a bank, shore plants and
waterlilies do not count as water, and a swimmer displaced out of the water
swims back if water is adjacent or otherwise flops in place. It has no
school, breeding, pathfinding or fishing integration: ambient movement, not
a fishing resource. Its habitat is planned natural inland water, with source
water at the spawn position and above it, next to a sand bed, above the
column's natural bed: lakes (and bays) at any altitude, not rivers, whose
river water is another liquid, and not cave pools. It spawns two ways:

- **its critter ABM row:** interval 30 s, chance 1/4000, local active-object
  cap 2, no fixed height cap (y −30 to the 600 flight ceiling);
- **the region spawner's lake attempt (fish in land lakes):** every lake — wild lakes, swamp
  pools and the capitals' lakes (Kezamba's cenote, Lethariel's crown lake;
  the other capitals have only river water) — holds a few: a lake attempt
  places one, one or two nodes under the surface, while fewer than 2 swim
  within 32 nodes, before it tries the band's kind. A critter: no
  protection, drift or density gate.

No combat mob spawns in a capital's lake: every column
of both capitals' own lakes lies in the protected city, where the protected
surface refuses every non-critter (tortoise and frog included) and the drift
band keeps aggressive mobs 16 nodes off (measured on the production seed,
`tools/r51_mobs/lakes.sh`).

## Round 90 the Nether's cast

The first three creatures of the Nether (round90-plan.md §2.2, §2.4, §4 MOBS; the
creature draft's mechanics, Astra's models): the **Suturemaw**, a worm at its vent, the
**Wickling**, a small runner that sets off gas, and the **Cradleback**, the worms' brood
mother, the first mini-boss. The names are proposals (plan §3.6); the ids are neutral
(`grug_mobs:nether_worm`, `nether_imp`, `nether_worm_boss`). All level 65, monsters,
aggressive, silent (no sound picked). Their numbers are one table per creature in
`grug_mobs/nether_cast.lua`, a first version the user tunes after playing.

**After the user's first test (2026-11-30; lane FIGHT):** the Suturemaw shoots a homing
shot without any warning, turns to its target all the time and is always normally
vulnerable; the creatures act across their cavern's bounds; the Cradleback's clutch
fills two grooves across their whole width and leaves its poison for some seconds; no
creature hops or holds a pose. Rulings 4 to 7 and 9 of round90-plan.md "After the first
test".

**After the user's second test (2026-12-01; lane LURK):** a Suturemaw is an ambush. It
lies buried, only its broken rim showing, until a player is well inside its range, and
then every worm of its cavern breaks out together; without a target it goes back under.
The Cradleback's clutch goes at the player its warning names, on whatever side of her he
stands. Rulings 16 and 19 of round90-plan.md "After the first test".

**After the joint test of Rounds 90 and 91 (2026-12-01; lane DEATH):** every creature of
the Nether, Round 91's families, mini-bosses, Bailiffs and Yokehorn included, plays its
death and then lies in its dead pose for 2 s before it goes (its name tag gone at once); a
dead worm stays down. The Cradleback's middle groove reaches a melee player at her body. A brood sac
shows how near it is to ripening. round91-plan.md "After the joint test".

**One hit box** (plan §3.4). A window is a state of the whole mob: inside it a hit deals
raised damage, outside it less. Only the Cradleback has a window, her shoulder (0.4
outside it); the Suturemaw is always normally vulnerable. A window ends by its own clock;
a stun never stretches it. A stun during a warning cancels the warning: the creature
rests, and its next clutch follows a fresh, complete warning (the Cradleback cannot be
stunned: she refuses stuns as every boss does; the Suturemaw has no warning).

**The rooted bodies** (step 2, the artist's lane SKIN; Lacquer, the user's ruling 11):
the Suturemaw stands 0.55 nodes and the Cradleback 0.42 nodes in the ground, and every
clip ends in the stand loop's first pose (so their death plays only to its held hook, the
frames before the clip draws back up). Their selection boxes are the bodies above the
tread over the clips they play (the Suturemaw x −0.65..0.5, z −0.35..1.4, 1.2 high; the
Cradleback x −1.45..1.6, z −1.6..2.2, 2.2 high, needle and tail aside), so a hit lands
on what the player sees and none on the air above a sunk body. A scripted
creature keeps a target anywhere within its reach, so a player shooting from its edge
does not heal it. A side is a test of where the attacker stands against the mob's
facing. Every hit, a swing or an ability, reads it.

**Its reach** (ruling 4: creatures may act into neighbouring caverns and ways). A
creature acts on any player it can reach, whatever cavern or way the player stands in:
in the Nether proper, never in the arrival hall (a shot that arrives after its target
stepped into the hall hurts nobody), and for the Suturemaw and the Cradleback within
their shot's range (24 and 20 nodes from where they stand, measured to the player's
feet). The Wickling reaches 12 rows up or down from its own feet (a cavern's relief of −5 to +5
and a player's height and jump: a player on a bridge or ledge a floor up is out of its
reach) and chases by the
ordinary chase leash (20 nodes dragged from where the
chase began, the 15 s contact rule and the give-up of an unreachable target,
`aggro.lua`) and resets home when its target steps into the hall or out of its rows; a
Wickling that itself stands in the hall goes home. A punch from a player
the creature cannot reach does nothing (no damage, no answer, no reset); the attacker's
flash line says "Out of its reach" (at most once every 3 s). A creature's sight stops
only at what stops a body (rock, a slab's or a stair's half) and at poison water; a
torch, a plant, Nether lava (no liquid to the engine, and not pointable) or anything else
a player walks through never hides him. The arrival hall stays
calm: no creature takes a player there, and the generator keeps every creature's place
far enough from it (lane COMPACT). Rock can still stand between: a spot where rock stops
every strike at a player (a terrace's lip in front of a worm, rare) is answered by
giving that player up after three tries in a row (about a second). A creature keeps
every player it gave up, each for 15 s or until that player moves 8 nodes: no target,
punches void (the flash line says "It cannot reach you here", at most once every 3 s),
threat and taunt refused. It then turns to the nearest other player it sees and can
strike now, else it resets home healed to full. **The rule, for any number of
players:** a player rock shields from every strike gets about a second of hits, then
none for 15 s, and while nobody the creature can strike is there every give-up ends in
a full heal, so damage done from shielded spots never stays. (Beside a player it can
strike, the fight is an ordinary group fight: it strikes that one.)

**No hop, no held pose.** The two worms never move: no walk, no knockback, jump height
0 (mobs_redo's jump rule asks the height, not `jump`; the first version hopped through
every fight). Every one-shot clip is followed by the next at its end, the idle loop
included, a loop that plays already is never restarted, and clips blend into each other
over 0.2 s.

| | Suturemaw | Wickling | Cradleback |
|---|---|---|---|
| Tier | normal, 3,134 HP | normal, 0.6 of the level's health: 1,880 HP | elite, twice an elite's health: 18,802 HP |
| Where | fixed at a worm spot, one or two in a cavern of any kind (a worm field's, plain's or chasm's diagonals, between a statue gallery's statues, a lava lake's island or shore (none in the altar's long hall since Round 91), a grotto's bank, the far side of a drop's hole or of the arrival hall; never a poison lake's own shore: the user's ruling 8), never moves; mostly beside a Wickling pack (the user's ruling 16: worms alone only where no pack's spot fits, in the large statue galleries, the lava lakes, the altar's lake and the grottos the lava runs through) | a pack of 2 to 5 (the layout's `size`, mean 3.1) at a pack place (worm field, sulphur grotto, plain, chasm and a statue gallery small enough for the pack rule: its centre, or the bank beside the lava's pool; a poison lake: one or two packs on its shore, its own guards instead of worms), spots outside every gas cloud; roams 20 nodes idle | fixed at every mini-boss site (one or two a floor, worm fields first), alone (no worms in her nest) |
| Takes a target | buried, none: a player in sight within 11 nodes wakes it and its field (below); out of the ground, a player in sight within its reach (24), and keeps one there | sight within 14 (its pack joins when one is hit); chases by its leash | in sight within 16; keeps one within her reach (20) |
| Drops | one branded coin | one branded coin | ten branded coins to each player her kill credits; once per character and Nether reset an item of the boss-drop band (item level 65, gold 50 %, else blue) |
| Back after | 5 minutes | 10 minutes after the pack's last member | 30 minutes |

### The Suturemaw

| | |
|---|---|
| Buried | Its place fills with the worm buried (the user's ruling 16): a player sees only its broken rim on the floor: a few torn tips of its lips just breaking the floor round its vent (since Round 91 VENT, the user: "the spikes stick out of the ground"; the vent is the cavern's plain floor): at four nodes it is practically unseen, so the worm is a pure ambush (`W.lips`, one constant, brings a faint ring back if wanted). Buried it is no creature: no name tag, no health bar, nothing to point at, hit, shoot, target or catch in an area, a gas burst or lava, and it does not shoot. |
| Breaking out | A player it may reach (the Nether proper, never the arrival hall) who stands within **11 nodes** of it, feet to feet, in its sight wakes it (checked once a second; a player it gave up does not, while the give-up lasts). Its rim plays the emerge (`emerge`, 1.4 s) while its body rises out of the vent over 0.7 s; until the body is out it is still no creature (no name tag, no health bar, nothing to point at or hurt), then the worm takes the rim's place in the same pose (the clip's frame 80) and only after the clip looks and shoots: never hurt where it cannot be seen, no shot before the clip has shown it, and it comes out whole. **Every other buried worm of its cavern that would take a player** (a player within its reach, 24, in its sight) **breaks out with it**, the nearest to the waking player first, 0.3 s apart; one that would take nobody then stays buried, so no worm comes out only to sink again, and wakes later when a player stands within its reach and sight while a worm of its cavern is out, or within its own 11 nodes. A wake whose player is gone or dead before the body is out ends with the body sinking back into the rim. |
| Back under | When it has nobody within its reach and its shot's cycle is over (a lost fight, the reset after a give-up, every player gone or dead), its body slides down (0.6 s) and its rim takes its place again: it is whole when it next breaks out. A worm that died comes back buried after its time, also while the rest of its field fights. |
| Warning | None (ruling 5). It turns to its target at every step while it has one. |
| Strike | At once when it takes a target, then every 8.2 s: one shot of venom (`attack`, 0.65 s, then its stand loop), 2.5 times its hit and three poison ticks. The shot leaves 0.28 nodes over the rooted body's mouth (1.01 over the tread, where a lock's line clears a stair's lip in front of it) and homes like the surface mobs' homing shots (the same target lock): it is fired only when no rock stands on the line from the worm's eye (the shot's height over its feet) to the player's chest, else the head, within its range of 24 nodes, and once fired it follows the player's body and cannot be stepped out of (a dodge still can); 12 nodes a second, at most 2 s of flight. While rock stops both lines it does not shoot and tries again every half second; after three such tries in a row it gives that player up (above). |
| Vulnerable | Always, to full damage: no window (ruling 5). |
| Numbers (unchanged, ruling 9) | 3,134 health; a shot's hit 2.5 × 63.9 = 159.75 before the player-side fit (×2.605 at level 60: 415 health), plus 3 × 9 poison: about 442 health a shot before armour, dodge and absorbs; one worm about 54 health a second, three about 162 (a level 60 Warrior's 3,235 without gear lasts 60 s against one, 20 s against three). |
| Alone | Read the rims by torchlight and choose where to cross: coming within 11 nodes of one brings out its whole cavern. Then close in and hit it; break its line of sight between shots, or use rock as cover for a moment. |
| In a group | Everybody hits it; the healer covers the target. At a poison crossing, clear the shot from the shore first (an attack throws a boat's rider out). |

### The Wickling

| | |
|---|---|
| Warning | In a fight, standing in a ready gas cloud, it crouches and its fuse burns down (`fuse_warn`, 2.05 s, sparks at the fuse); its nametag reads "!!"; it does not move. |
| Burst | The cloud bursts through the hazards' gas (`grug_nether.gas.ignite_at`): a quarter of the maximum health of every player in it, and the chain of linked clouds; no creature is hurt, the Wickling and its pack in the cloud included (ruling 13: gas is for players to dodge, not a weapon against the creatures; a pack in a cloud no longer pays for its own burst, and a player can no longer burn a pack down with it). It recoils (`flash`, 0.85 s) and lights no fuse for 8 s. A spent cloud grows back in 30 s. |
| While it burns | From the fuse's start to the end of its recoil no hit moves it or changes its pose (no push, no hop); a stun or its reset home puts the fuse out (no burst) and it rests as after a burst. One fuse per cloud at a time; twenty orange motes on the floor show the burst's reach for the fuse's two seconds: on the floor as it is, each where a body standing there is just inside the sphere the burst hurts (so the ring draws in where the floor rises or falls away from the cloud). It lights no fuse for a target outside its place. A player a burst kills has no killer (no PvP credit), like any gas death. |
| Outside gas | It scratches like any melee mob. It removes no torch (the draft gives it no reason; a burst throws torches down anyway). |
| Alone | Pull it out of the vapour and kill it for its coin, or wait for the crouch and leave the cloud: two seconds to cross four nodes. |
| In a group | Fight the pack outside its clouds; when one crouches, everybody leaves that cloud. Setting a cloud off yourself only clears it for 30 s. |

### The Cradleback

Her cycle, repeated while she has a target (15.75 s): her strike, then her clutch. Her
strike is the worm's since the user's ruling 12, so the clutch is her one warning: the
only "!!", the only marks and the only warning line of her fight.

| | |
|---|---|
| Strike | The Suturemaw's (ruling 12): at once, no warning, one homing shot from her mouth (1.52 over the tread), 2.5 times her hit (about 750 health at level 60) and three poison ticks of 12, 20 nodes far; no window after it. She turns to her target through her shot and the 5.55 s that follow, then the clutch. A player rock shields from every strike is given up after three tries, and in a group she turns to another player she can strike. |
| Clutch warning | She turns her mouth toward her target where he stands at the warning's start, whatever side of her that is (the user's ruling 19; the first version laid her grooves one fixed way from her site), and lays her three grooves that way: parallel lanes, three nodes apart and each three wide, so together nine across, ten nodes out, the outer two from 3 nodes out and the middle one from a node in front of her where the floor connects, its sweep and marks beginning at her body's front (the user's finding 2 after the joint test: a player at her body in front stands in it and must step out, one hugging her flank does not; it began 3 nodes out before), read from the floor's heights (a groove follows a step of one and ends at a wall or a step of two; they are no shape in the terrain). Her needle stands (`clutch_warn`, 1.25 s) and two grooves are marked in orange along both their edges, node by node on the floor's surface: **the groove her target stands in (the middle one) and a neighbour** (either outer one); a warning line goes to the players of her fight ("The Cradleback raises her needle at <name>."). The eggs leave at the release's eighth frame: **1.65 s of warning** (the first version: 2.2 s). |
| The sweep | Each egg sweeps its groove at 10 nodes a second (an outer groove in 0.7 s, the middle one in up to 0.9 s) **across the groove's whole width**: every player in the band it passes is hit, once a clutch whatever the eggs (three times her hit, 345 before the player-side fit, about 900 health at level 60, and two poison ticks), without a push (the first version's push of 3 m/s down the groove moved a player about 0.23 nodes, a client braking a push in the air at 20 nodes/s², and was dropped). The third groove stays dry. |
| Poison | The eggs crack at their grooves' ends into poison over the **last five nodes of each groove, its whole width** (never nearer her than 2.5 nodes: the middle groove's part at her body is swept, never poisoned): six ticks a second apart from the crack (5 s, the motes 6 s); a player in it takes her hit (about 300 health) at each tick, however many pools overlap, **without a push** (a punch reason naming her: dodge, armour, absorbs and the level's fit apply, but nothing moves him out). |
| Shoulder window | After the release she lays her left shoulder open (`shoulder_open`): from its 5th to its 45th frame (2 s), a hit from her exposed side deals 1.5 times its damage, from anywhere else 0.4 (as everywhere outside the window: 0.25 with the first version's 3 s stuck window at full damage, so that four players need as long as before: a cycle's mean 0.54 from her side, 0.40 without it; the first version 0.55 and 0.39; about 29 s and 39 s for four players at level 60). Then 4.5 s of rest. |
| Alone | When the needle stands, step out of your groove to its unlit side (a groove's width, three nodes; the marks show which), walk up to her exposed side and hit the shoulder. A careless player who stays in a lit groove's far part takes the sweep and, standing there, all six ticks of its poison: about 2,700 health in 5 s. |
| In a group | The warning line names her target, and the grooves run at him; the others are safe unless they stand in the two lit grooves. Keep the healer off the tank's line from her; the tank chooses where her clutch runs by where he stands. |

Her elite size comes from the elite path (×1.4) and keeps the picked colours (no tint);
the elite's generic frontal wind-up does not run on her: her cycle is her fight. Her
site holds a dry floor of 9 × 9 with four free rows and, in her facing at the start,
grooves of at least four nodes (checked over generated layouts, `tools/r90_mobs`); a
shorter groove is logged. Toward a target the grooves run as far as the floor allows.

### Placement, leash and return

- **Placed by the layout** (`grug_mapgen.nether.placements`, read once when every mod
  has loaded; spots from its walk data), never by a spawn row: a place fills when a
  player in the Nether (not the arrival hall) comes within 48 nodes and its map block is
  active; a worm's place fills buried (its rim only) and breaks out with its cavern's
  worms (the placements' `site`, one field) when a player wakes one. The creatures are
  never saved: a Nether reset or an unload takes them (a worm that was out comes back
  buried).
- **Reach:** a creature takes and keeps a player within its reach (above), never one in
  the arrival hall; the Wickling's chase is bounded by its ordinary chase leash and
  ends when its target steps into the hall, which resets it home: healed, threat and
  loot tag gone, the evade run back. Without a target the two worms reset at once
  (the Cradleback's ledger cleared; the Suturemaw then goes back under). A chase over a link to another floor is not part
  of the design (tried once in the engine in the first version: not solid).
- **Return:** a cleared place stays empty for its time above, counted from its last
  member's death in wall-clock time and kept over a restart; members lost to an unload
  come back when a player returns, the dead do not. A Nether reset clears the times.
- **The Cradleback's reward** is settled by the bosses' ledger (who fought or healed in
  her fight and stood within 60 nodes, or died in it in the last minute): ten coins each
  kill; the item once per character and Nether reset, also for a character that was not
  in the band at the reset.
- **The branded coin** (`grug_mobs:branded_coin`, name a proposal) pays the Tithe
  Altar: 40 in one stack summon Yokehorn (Round 91,
  [nether-altar.md](../technical/nether-altar.md)).

## Round 91 the Nether's next three families

The **Latchstone**, a gargoyle perched among statues, the **Bankbreaker**, a winged
demon, and the **Stillvoice**, a grave woman who draws her target to her
(round91-plan.md §4 CAST; the POI design's §3 to §5; the creature draft's mechanics;
Astra's models, `tools/r91_model/HANDOVER.md`). The names are proposals; the ids are
neutral (`grug_mobs:nether_gargoyle`, `nether_demon`, `nether_succubus`). All level 65,
normal tier, monsters, aggressive, silent, one branded coin each, never saved; their
numbers are one table each in `grug_mobs/nether_cast.lua` (`C.LATCHSTONE`,
`C.BANKBREAKER`, `C.STILLVOICE`), a first version the user tunes after playing. The
Stillvoice is clearly female and never sexualised: a closed coat, a coif, nothing in
her name, lines or behaviour.

All three are melee mobs between their moves: they chase and strike as the Wickling
does, reach 12 rows up or down from their feet, chase by the ordinary chase leash (20
nodes) and never act on a player in the arrival hall (Round 90's reach, ruling 4). A
move owns the creature from its warning to its end, every warning shows "!!" in its
name tag, and no clip ends in a held pose. Their sight is the cast's (Round 90's,
`grug_mobs.nether_sees`): rock, a slab's or a stair's half and poison water stop it, a
torch, a plant or lava on the line does not, for the stone's watch, the gust, the draw and
its hold, the drain and the leap's landing.

| | Latchstone | Bankbreaker | Stillvoice |
|---|---|---|---|
| Health | 3,134 (the level's) | 4,701 (1.5 ×) | 2,507 (0.8 ×) |
| Where | perched beside an ordinary statue gallery's statues (two a gallery, facing its middle, clear of its worms) and on the places of interest that hold it | at a pack place instead of the Wicklings: a plain (30 %), a worm field (40 %), a poison lake's shore (30 %); never by a chasm, in a sulphur grotto or at a gallery's middle | at a pack place instead of the Wicklings: a plain (30 %), a chasm (40 %); two where the pack was of four or more; never at a lake |
| Back after | 10 minutes | 10 minutes | 10 minutes after the last of her place |

Which pack place holds which family is a roll of the cavern and the Nether record, the
same at every start of one layout; the Wicklings stay the worms' most common company
(ruling 16), and every worm stays. Over three generated layouts (seeds 12345, 1 and
987654321) the members were, before and after: Wicklings 3,789 → 2,474, Latchstones 0 →
28, Bankbreakers 0 → 318, Stillvoices 0 → 154, worms 1,350 and mini-bosses 34
unchanged; per floor about 13 Bankbreakers, 6 Stillvoices and 0 to 4 Latchstones
(`tools/r91_cast` prints the table). A place of interest that carries its own creatures
(the POI design's record, `creatures`, with `families` entries) replaces its cavern's.

### The Latchstone

| | |
|---|---|
| Perched | Stone: no creature, no name tag, no health bar, no target frame; its mesh in its perch pose and its slate skin, so at 3 nodes nothing tells it from the statue node. A hit on the stone takes a quarter and wakes it. |
| The torch tell | Once a second its slit shows a faint ember while a player holding a torch stands within 4 nodes; dead stone shows nothing. |
| Waking | A player who came within 5 nodes of its plinth (feet within 3 rows, in its sight) and then walked on past 6.5 nodes has passed it: it wakes for him (never for a peaceful or an invisible player). A hit on the stone, a real swing included, wakes it too; nothing else reaches the stone: no area, no damage over time, no targeting (they ask for a creature). |
| Warning | 1.5 s on its plinth: the wake clip, its slit lit, "!!", turned to him; still stone (a quarter of a hit). A stun ends it without a leap: it comes down where it stands and fights. |
| Leap | Off the plinth along an arc (0.4 s) to one body length (1.5 nodes) behind him as he looks: the nearest standing cell within two nodes of that point (two rows clear, its feet within a row of his, not his own cell) that it sees from its plinth. With none: no leap, it comes down where it stands and fights. |
| Landing | 0.65 s, its nape open: a hit from any side deals 1.5 times. Then it fights. |
| Back to stone | Without a target it walks home (the evade run, then the last nodes onto its perch itself) and, 2 s still there, petrifies (0.6 s) and is stone again (no death, no coin, no time). |
| Alone | Probe the statues with a torch at hand; wake one at a time (a hit or a pass); turn at its warning and hit its nape while it lands. |
| In a group | Send one player past while the others face the statues; whoever faces it hits the landing. |

### The Bankbreaker

His cycle while he has a target (about 17 s): 6 s of blows, the charge, 6 s of blows, the
gust.

| | |
|---|---|
| Charge warning | 1.2 s: turned to his target where he stands, his lane (2.6 wide, from 1 node in front through his target to 3 nodes past him, 3 to 10 nodes, read from the floor: it ends at a wall, a hole or a step of two) marked along both edges, "!!"; its last 0.3 s the charge_start clip. |
| Charge | Down the lane at 10 nodes a second: every player in its band is hit once (twice his hit, about 330 health at level 60) and thrown 2 nodes on down the lane, 1 under Stone Ward. |
| Gust warning | 1.5 s: turned to his target, a strip in front of him (0.5 to 5.5 nodes out, 5 wide) outlined on the floor, "!!". |
| Gust | At the clip's frame 127: every player in the strip whom he sees (rock or a rib between them breaks it) takes his hit (about 165 health) and is thrown 4 nodes to his left; under **Stone Ward** (the Gargoyle Cathedral's boon) 2 nodes. Behind him or beside his raised right wrist is safe. |
| A throw | A ride on the Stillvoice's carrier at 10 nodes a second, not a push, laid along the floor: it ends half a node before lava, a liquid, a hole, a chasm, a deck's or a gallery's edge, a step of two or a wall, and a player with less than half a node left is not thrown at all; it lets him go at its end. Nobody is thrown into a hazard or off an edge. (A push of the game's knockback, 4.6 m/s, moved the real client 0.53 nodes; the client brakes it at once. The gust's carrier threw the real client 4.23 nodes.) A player riding something (a boat, her carrier) is not thrown, as no rider is pushed. **Stone Ward is read where he throws** (`grug_mobs/nether_families.lua`, `grug_core.get_status(player, "grug_nether:stone_ward")`), not in `grug_core.push_player`. |
| Recovery | 0.75 s after each move, both knuckles down: a hit from any side deals 1.5 times. |
| Alone | Step out of the marked lane or strip, or put rock at your back; hit him through his recovery. |
| In a group | The tank turns him so the strip runs along the bank, not toward the edge; the others stand behind his raised wrist and strike through the recovery. |

### The Stillvoice

Her cycle while she has a target: 6 s of blows, then her draw. She walks at 2.5 nodes a
second at most (a proposal; the user sets the final value): slower than a running
player, so she does not run him down, she draws him back; a player at her side gets her
blows. Alone, a player who runs outpaces her and one who keeps off is drawn back every 6
s; at 1.6 an archer at 13 nodes could kite her until her chase's 15 s reset.

| | |
|---|---|
| Warning | 1.5 s, on a player of her fight who keeps 3 to 12 nodes off, in her sight, riding nothing (her target if he does, else the farthest such player): her palm pales (motes at it), "!!", a warning line to the players near her ("The Stillvoice reaches for <name>."). A companion's hit on her breaks it. |
| Draw | If she still sees him: he is put on an invisible carrier he rides (the Round 90 prototype's, the only reliable sideways pull) and drawn toward her along the floor at 3 nodes a second, at most 3 nodes and never closer than 1.5, never over a hole, lava, water, a chasm or a step of two and never through rock (the draw ends half a node before one), for at most 1.5 s. The carrier steers itself to that end. |
| Release | A companion's hit on her (any other player's), her sight line broken, her death (a companion's killing blow included), her stun, her reset, his death, his leaving, a teleport or a blink end it at once: he is let go where the carrier stands, without her drain. A draw that ran out (he arrived or its time passed) ends in her drain: a pulse of twice her hit on him (about 330 health at level 60), only while he is within 12 nodes in her sight, that heals her by what it took from him (at most twice her hit; nothing on a dodge or a whole soak). |
| The Hall of Voices' boon | For its ten minutes each Stillvoice's first draw on him breaks at once ("Her draw breaks on you"). |
| Alone | Step behind a buttress or a pillar during her warning: without her sight there is no draw. Caught, it is one pulse; survivable. |
| In a group | A companion hits her when the warning line names a friend. |

## Round 91 the Nether's mini-bosses

The **Lintel Wardens**, a pair of gargoyles, the **Widow of Echoes**, a Stillvoice's matron,
and the **Plumb Collector**, the Bankbreaker's elder with a brass weight (round91-plan.md §4
MINIBOSS; the creature draft's mechanics; Astra's models, `tools/r91_model/HANDOVER.md`),
and the Worm Nest's **brood sacs**. The names are proposals; the ids are neutral
(`grug_mobs:nether_gargoyle_boss_pale` and `_ember`, `nether_succubus_boss`,
`nether_demon_boss`, `nether_sac`). The three are elite encounters of level 65 like the
Cradleback: monsters, aggressive, silent, never saved, the elite's size (1.4, the
handover's boxes divided by it) and their picked colours (no tint); their numbers are one
table each in `grug_mobs/nether_cast.lua` (`C.WARDENS`, `C.WIDOW`, `C.PLUMB`, `C.SAC`), a
first version the user tunes after playing. The Widow is clearly female and never
sexualised: a closed mourning coat, a ruff, two blank masks, nothing in her name, lines or
behaviour.

**Where:** each holds the one place of its family a layout gives it (the user's Q6; the
layout's `boss` and `spots.boss`, Round 91 PLACES): the Wardens a Gargoyle Cathedral's head
(an 8 × 8 room), the Widow a Hall of Voices (7 × 7), the Plumb Collector a Bone Bridge's islet
(9 × 9), beside the place's own creatures; the Cradleback holds a Worm Nest the same way and
keeps the ordinary mini-boss sites. A held place replaces one of its floor's ordinary sites,
so a layout's mini-bosses stay one or two a floor: on three generated layouts (seeds 12345,
1 and 987654321) a layout has 7 to 9 ordinary sites (7.7 on average; its 4 held places stood
empty before) and 11 to 13 mini-bosses after (11.7: 8 to 10 Cradlebacks and one of each new
one), no floor without one (`tools/r91_miniboss` prints the table per layout).

**Between their moves** all three are melee mobs of mobs_redo's (they chase and strike,
reach 12 rows up or down, chase by the ordinary leash); every move has its warning ("!!" in
the tag, marks or motes, a warning line), every move of a player is a carrier's (never a
push), every sight test the cast's (rock stops it, a torch does not), and no clip ends in a
held pose. **Their reward** is the Cradleback's: ten branded coins to every player the
bosses' ledger credits (who fought or healed and stood within 60 nodes, or died in the
fight), and an item of the boss-drop band once per character and Nether reset, each
mini-boss its own (its own key). Back 30 minutes after the kill.

| | Lintel Wardens | Widow of Echoes | Plumb Collector |
|---|---|---|---|
| Health | 10,341 each (1.1 × an elite's; the pair 2.2) | 18,802 (2 ×) | 20,682 (2.2 ×) |
| Moves | the seam, every 12 s (the first after 6) | her draw, then her echo, after 7 s of blows | his gust (the first after 5 s) and his weight (after 12 s), each every 16 s, at least 4 s apart |

### The Lintel Wardens

| | |
|---|---|
| The pair | Two gargoyles, a pale keystone and an ember one, 3 nodes to either side of the room's aisle, facing each other; one encounter (one ledger), each with half an arch. |
| Warning | 2 s: the sender's keystone lights (its `seam_send` clip, "!!"), the other braces (`seam_receive`) and both hold still; an amber seam joins their arches, its band (0.9 to either side of the line between their feet) is marked on the floor along both edges, and a warning line goes to the players near ("The Lintel Wardens join their seam. Step out of the line between them."). |
| The lintel | 3 s: every half second every player whose feet stand in the band takes the sender's hit (an elite's, about 300 health at level 60; seven ticks in all); a body does not stop it, a third player in the line is hit too. Rock between them: no seam. Then it breaks (`seam_break`) and both fight on. The next seam the other one sends. |
| Throats | Through the seam only the sender's throat is soft (a hit deals 1.5), the receiver's keystone is covered (0.5). |
| One falls | The seam ends at once; the survivor fights on alone, no seam. Nothing is paid until the second falls. If the survivor resets (a lost fight, the leash) the fallen one comes back and the pair is whole again; an unload or a restart brings both back. |
| Alone | Cross the line at the start of the warning or stay off it; work the glowing sender down. |
| In a group | Split two to each side before the seam sets; call the sending stone: both sides can hit its throat from their own side without crossing the line. |

### The Widow of Echoes

| | |
|---|---|
| Her draw | The Stillvoice's: 1.5 s of warning on a player of her fight who keeps 3 to 12 nodes off (her pale palm, "!!", "The Widow of Echoes reaches for <name>."), then a carrier draws him toward her along the floor, at most 3 nodes, at most 1.5 s; released at once on a companion's hit on her, her sight line broken, her death, stun or reset, his death, leaving or teleport; a draw that ran out ends in her drain (twice her hit, healing her by what it took). The Hall of Voices' boon breaks her first draw on him too. |
| Her echo | Then one side mask (the one on that player's side) turns toward a second aisle and glows for 2 s (its `echo_r` or `echo_l` clip, pale motes at its eye, "!!", "A mask of the Widow turns toward <name>."): toward another player of her fight if one is there, else the same one. Then the same brief draw, from the mask's own eye: a pillar between that mask and him breaks it (even where she sees him), and so does a companion's hit on her (her lit face). At most one draw lives at a time. |
| Fold | After the echo (drawn or broken) she folds the ruff (1 s): a hit deals 1.5. Then 7 s of blows. |
| The speaking stone | Her Hall of Voices' stone stays silent while she lives (she counts as one of its keepers). |
| Alone | Keep a pillar between yourself and the mask that turned; move round its foot after the first release and hit her while she folds. |
| In a group | The front pair breaks her main draw; the rear pair watches the masks and calls left or right, then breaks the echo by striking her. |

### The Plumb Collector

| | |
|---|---|
| His gust | The Bankbreaker's: 1.5 s, a strip in front of him outlined on the floor, "!!"; then every player in it whom he sees takes his hit and rides a carrier 4 nodes to his left (2 under Stone Ward), along the floor: never off the bridge's deck or the islet, never into a hazard. |
| His weight | He lowers it over the farthest player of his fight within 16 nodes he sees who stands within 9 nodes of his home (his islet and its level spans: he never leaves them for a far mark; none such, no drop): a shadow on the floor round that player's cell (1.5 nodes, a ring and an inner ring) for 2 s, "!!", "The Plumb Collector lowers his weight over <name>."; he glides to where the weight hangs over the mark and rises on his wings (the model's 2.89 nodes where seven rows of air allow it, as on every islet measured; less under a lower roof: 1.75 under five). At the drop's beat the weight strikes every player in the shadow once (four times his hit, about 1,200 health at level 60) and never moves anyone; he hauls it back (1.1 s: a hit deals 1.5) and comes down (0.75 s). A player gone from the mark makes no difference: the weight falls on the mark. With no standing cell for him within the weight's reach of the mark (a player on an island over the chasm) there is no drop. A reset or his death brings him down at once. |
| Where | The Bone Bridge's islet (radius 6) and its railed spans; the generator built no stand over a lower landing (the design's two levels), so the weight falls from his own height onto the islet. |
| Alone | Step one body width out of the shadow; close in from the dry side while he hauls. |
| In a group | The marked player leaves the shadow; the others keep out of it and hit him through the haul; the tank keeps the strip along the deck. |

### The Worm Nest's brood sacs

| | |
|---|---|
| The sac | A brood sac of blood-red lacquer with three valves at its throat, about a node high, on the nest's plain floor (never on a vent stone: the user, 2026-12-01); it never moves or attacks; a third of a Wickling's health (627 at level 65). Seven or eight a nest (eight where the nest's cavern is larger, footprint 7; three to five before Round 91 NEST, the user: "raise the number of sacs ... at most a little"; the coordinator's default, about half more), on the nest's rim, spread round it so that no spot lies within 4 nodes (a melee reach, the area skills' 3 to 5) of every sac, never in a way's mouth or the Cradleback's room. |
| The clock | From a player's arrival at the nest (within 16 nodes, 6 rows) each sac ripens in its own time, 20 to 30 s (the user, 2026-12-01: faster while players are near; the coordinator's default until his word); with nobody there for 5 s the clock stops and starts again at the next arrival. |
| How near | Read at a glance (the user's finding 1 after the joint test): with nobody at the nest it breathes slowly, a breath every 6 s (dormant); from the arrival every 3 s (young), in the last third before its warning every 2 s (swollen). |
| Warning | Its last 6 s (ripe): it turns amber and pulses fast, "!!", motes rise off it. |
| Ripe | At its time, when the nest has room, it opens (hatch, 1.05 s: its case peels open), then sinks into the nest's nearest free vent (no coin) and a new Suturemaw lies buried there, a worm of the nest's field like every other: it breaks out for a player it would take. At most nine worms a nest (six before Round 91 NEST; a worm waiting out its respawn counted: it comes back), each at a vent of its own (a nest has seven to nine, nine in most); at the cap a ripe sac waits, pulsing, and does not open. Killed, it collapses and lies 2 s. A sac comes back 5 minutes after it burst or ripened (the user, 2026-12-01); a worm a sac became never comes back. |
| A Cradleback's nest | The same: her sacs ripen into the vents her worms leave free. |
| Nothing paid | A sac is a danger, not a reward (the user after Round 91 WIRE: "whether regrown or not: the sacs should never give coins ... they should drop nothing at all"): burst, it drops nothing (no coin, no item, no coin bag), gives no experience (its target frame reads "(no XP)") and counts for no quest or achievement. A worm a sac became pays nothing either (the coordinator's default, so letting sacs hatch is never a way to earn). A nest's coins come only from its own buried worms and its mini-boss: one player who kills everything as soon as it is back takes 4 coins every ten minutes at a nest of two worms, as at a worm field of two (a Cradleback's nest 3.3 more and her item). |
| The fight | A model, not a measurement (`tools/r91_nest/fight.lua`), in the balance terms: the level-60 pool 2,696, a player's blows a pool / 8 a second at x0.75 against level 65 and an uptime of 0.75, a Priest's Heal 135 a second; no cover, no dodge, no potions, every worm seeing its target all the time; the group's health one shared pool unless said. Every conclusion below holds in these terms only. A worm spits 442 every 8.2 s, 54 a second (36 through a metal set); a sac takes 3.3 s to burst alone, 1.4 s for three. **Baselines** (no sacs): a worm field of two leaves a lone player 2 % (34 % in metal), three clear it at 89 %; a field of three kills a lone player at 19 s (27 s in metal), three clear it at 84 %. **A nest of two worms** (every nest of the 40 layouts: three only from a footprint of 8, which no nest reaches): three that burst first clear it in 24 to 26 s at 89 % or more; three that ignore the sacs have six or seven worms out at 30 s (323 to 377 a second) and fall to 22 to 46 % (68 to 79 % in metal) before they clear it at 70 to 77 s (before: three worms, 88 %); a lone player is dead at 25 to 28 s ignoring them and at 27 to 35 s bursting first (before: 27 s). **A nest of three worms** (the bound): alone dead at 19 s (25 to 27 s in metal); three bursting first clear it at 33 s at 78 %, ignoring the sacs at 78 s, lowest 26 %. **One target:** the worms take the nearest player and keep him, so the shared pool is the kind bound; if one of three takes every spit, ignoring the sacs kills him at 33 s with the Heal on him (28 s without; three worms 36 and 24 s), bursting first he lives (67 %; 2 % without the Heal). So in these terms ignoring the sacs is a real problem a group survives only by spreading the worms' targets or healing the one they hold, and a lone player must flee or keep out of sight, as he must already at a worm field of three. |
