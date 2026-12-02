# The Nether's generator

How the band below the world is generated (Round 90 lane GEN; the design is
[the concept](../planning/nether-concept.md) and
[round90-plan.md](../planning/round90-plan.md) §3–§4). The code lives in
`mods/MAPGEN/grug_mapgen/nether/`; the zone's numbers (the border chunk
y = −5072..−4993, a level's band, the arrival hall's box) are
`grug_core.nether`'s (`mods/CORE/grug_core/nether.lua`), the Nether record is
`grug_core.nether_reset.applied`, the nodes are `grug_nether`'s.

## Files

| File | Environment | What it does |
|---|---|---|
| `layout.lua` | pure | the level's graph and its shapes as plain data, the checks, the placements |
| `raster.lua` | pure | the shapes as node writers, the chunk index, `write` |
| `walk.lua` | pure | the walk grids per floor (the Expeditions' format) and the links |
| `proofs.lua` | pure | the proofs on the rasterized nodes |
| `main.lua` | main | builds and proves the layout at load, hands it over, the read interface |
| `mapgen.lua` | mapgen | the last step of the one generated callback (`wp40/r7_mapgen.lua`) |

## The band

Every chunk whose `minp.y` is at or below the border chunk's bottom (−5072) is
written whole, its emerged area (the chunk and its one-block shell) included,
clipped to y ≤ −4993: the border chunk is `grug_nether:border_rock`, every node
below it `grug_nether:brimstone` down to the map's floor, then the layout's cut.
The engine's own generator still runs there first (it cannot be switched off by
depth) and nothing of it survives. Nothing above −4993 is written, so the
overworld chunk above the border generates as before. A chunk whose emerged
area lies below the border chunk and meets no shape takes a cached
all-brimstone area (the fast path); every other one the rasterizer's nodes and
then their exact light (`raster.lua` `R.light`, written with `set_light_data`:
a spread from the layout's lava over the area and 13 nodes round it, by the engine's own
rule, and from its glowing rock, the second source since GEN2, below; never the engine's
`calc_lighting`, since the engine's pass has lit its own lava into the shell by
then). The border chunk keeps its shell's nodes and light above −4993 (the
world's). A failing chunk becomes solid rock with one `[GRUG-SEVERE]` line (key
`nether:<chunk>`); a layout that never reached the mapgen environment leaves the
whole band solid (key `nether:ipc`).

**What stands at runtime stays.** A chunk's emerged area holds the shell blocks
of its neighbours, some generated long before, and the engine writes the whole
area back into them (`blitBackAll` overwrites generated blocks). So the write
leaves every node of `R.kept_names` where it stands, param2 included: every
registered node in group `torch` or group `nether_keep`. **`nether_keep = 1`**
is for any node a player or a lane places at runtime in the band that a later
neighbour chunk must not erase (ENTRY's portal nodes carry it); torches are
covered by their group `torch` and need nothing more. A node in either group
must not be one the layout writes, and it may stand only where the layout has
air (it is placed into open space). So what the layout owns is the same in
every order of chunks
(the fast path stays exact: an area no shape meets has no air). Every map
block in which a kept node was built is noted (main environment, the node's
`on_construct`, which `core.set_node` and a player's placing call; mod storage
`kept:<block>`, handed to the mapgen environment with `core.ipc_set`), and the
mapgen environment reads and searches an emerged area for kept nodes only when
it holds a noted block; otherwise it reads none of the engine's bytes below the
border chunk, as before. Their light: after each band chunk is in the map every
noted block within the light's reach (16 + 11 nodes) of the emerged area is
loaded and its light-giving kept nodes are set again in place through air
(`core.swap_node` twice; a swap to a node with the same lighting flags keeps the
old light, `map.cpp` `addNodeAndUpdate`), so the engine spreads their light
again over the layout's, whether the block was in memory or not; a noted block
where no kept node stands any more is forgotten. Not covered: the engine's own
pass (its caves and dungeons, before this write) may carve a node that is ground
content, which a torch is, up to 14 nodes into the shell; that is the engine's
rule everywhere in the world, the overworld included (accepted as backlog; ENTRY's
nodes are not ground content and are safe).
**Known limit, its exact fix (not built):** note each kept node's position, name and
param2 and restore from that list instead of the VM's bytes, dropping an entry when its
node is dug; that also closes most of the window while a chunk is being generated.

The band is generated while players explore (round90-plan.md §2.3): the
server's one emerge thread makes the band's chunks as they are asked for.

## The layout

`N.build(params, seed_text, accept)` (`layout.lua`). The seed text is the world
seed, the Nether record and the level (`"<seed>/<record>/<level>/0"`), nothing
else; a layout that fails a check is re-rolled from a derived seed
(`"…#1"`, `"…#2"`, at most `attempts` = 8), and when none passes the band
stays solid rock with a `[GRUG-SEVERE]` report (key `nether:layout`).

- **The placement** (`grow`, Round 90 PACK, the user's ruling 14 of 2026-11-30: each
  floor packed for itself, neighbours touching or joined by a short neck, stairs where a
  cavern of the next floor lies below). There is no lattice: the level is grown, and a
  cavern is placed only where nothing already placed meets it, so every way is as short
  as it can be by construction and no rule between floors holds a floor apart. Everything
  placed is kept as circles (a cavern's reach; a lake also as the square of its liquid's
  and its ways out's boxes) and boxes (a way's lanes as `build_shapes` and
  `collision_boxes` give them, a descent's and a stairwell's exact pieces) with their rows
  and owners, and a new piece may meet nothing that shares no owner with it, by
  `validate`'s margins and `SAFE` (1) more (two caverns by `validate`'s exact rule).
  Floors lie `floor_gap` (36) nodes apart (the first `top_margin` below the level's top),
  every cavern's floor at its floor's height (`vary` 0; the hall 2 higher).
  - **A. The lava's course first**, through every floor while the level is empty (its
    long descents always find room): the hall at the level's middle (`origin_x`,
    `origin_z`) is the spring; on each floor the lava runs over `chain` (1 to 2) channel
    ways, straight, from the floor's inflow, and descends from the last of them by a
    straight channel of `floor_gap` stairs (rock rim to rim by reach `floor_gap` + 6) to
    the next floor's inflow, the port toward the level's middle first; where no descent
    fits, the channel runs on (up to 6 ways). On the last floor it ends in the altar's
    lake; `lakes` − 1 more lava lakes branch off it on the lowest five floors (at least
    `min_lakes` in all).
  - **B. Then each floor**, the hall's other three exits first: a new cavern is set at a
    free port (+x, −x, +z, −z) of a placed one, its type dealt from the floor's deck (each
    theme about as often over the whole floor, the caverns it was handed counted; the
    lakes and statue galleries in its first half; a type whose cavern did not fit stays
    on top for up to 12 tries, and never the type of the cavern it joins; a large one that
    does not fit takes the next cavern nearest the middle where it does), at the least
    distance: `gap` nodes of rock rim to
    rim by reach, 2 for `openings` (0.5) of the ways, else 3 to 6 (`way_extra` 4), the
    hall's ways 6 + `hall_way` (12), a channel's `CHANNEL_GAP` (8, room for a niche
    between its crossings), a gallery's `SPAN_GAP` (6, its bridge reaches 2 past the
    chasm), and `dogleg` (0.15) of them off-line by 3 to `DOGLEG` (12) at 13 or more. The
    growth takes the placed caverns nearest the level's middle first (one of the three
    nearest), so a floor packs round it, and stops at `caverns` (57 to 62) a floor; a
    port that failed three times is closed. On the first floor a cavern must have room
    for a worm out of the hall's calm on its far side (`calm_ok`, the "far" spot below).
  - **Stairwells** (`try_well`, PACK step 3): after a cavern is placed, with a chance that
    keeps the floor near `wells` (26) a floor pair, and at the floor's end up to that
    number, it takes a stairwell (`N.well`) at one of its free axis ports down to a new
    cavern of the next floor placed under it, centre under centre, the port taken on both;
    the entrance `E` out along the port, the larger reach less 2, so it lies in the
    caverns' rim and the stairs (from 3 past it) start past both; the legs run on along the
    port, side by side. Never in a lake or a sulphur grotto (no liquid and no gas cloud's
    reach at its mouth); the cavern below is a statue gallery, a worm field or a plain; both
    reaches at most `WELL_REACH` (24). Its legs may share only their caverns' domes, not
    their ways. Only where both floors leave room: about 25 a floor pair (a corner and
    connectors of some 13 nodes each before step 3).
  - **Chasms:** a cavern grown beside one that has (or now takes) a stairwell becomes a
    gallery with the chance `tall` (0.8); its chasm is placed with it on the next floor
    and joined in the same step to the cavern under the stairwell's upper cavern,
    straight under the gallery's own way, so every chasm is reached by construction. After
    a floor's growth (GEN2, toward 25 to 30 chasms a layout: Round 91's bone bridge needs
    several) the floor takes more galleries the same way until it has `chasms` (5): at a
    free port of a cavern with a stairwell down, then of a cavern that takes a new
    stairwell for it.
  - **Loops:** after a floor's growth, `loops` (0.5) of its pairs whose free ports face
    each other within `DOGLEG` across and `loop_gap` (16) rim to rim are joined (types
    unlike, the hall keeps its four). A floor stays a maze: dead ends, loops, and parts
    joined only through another floor.
  The level is about 475 caverns either way; a floor spans about 390 to 460 nodes. What
  holds a floor apart now is the stairwells' room (two legs of 18 stairs, about 28 by 13
  nodes, from both floors' caverns on every floor) and the tree's branching at four
  ports.
- **The arrival hall** is the first floor's first cavern at the level's middle, the
  highest cavern, with three or four neighbours as exits; its box (inclusive node
  bounds, min.y the lowest first air row its floor may have: the hall's height
  plus `REL_LO`, −5; it was the first air row while the floor was level; every walking
  cell of the hall lies inside, and cells inside the rock under a higher part of its
  floor answer "hall" too, which nobody stands in) goes to `grug_core.nether.set_hall`.
  Its readers: `grug_core.nether.place_at` ("hall" inside the box), and through it grug_pvp's zone answers (the hall
  peaceful), HAZARD's mood (`nether_hall`), MOBS' targeting (`may_reach`) and ENTRY;
  none of them depends on min.y being a floor row
  in the main environment at load (nothing in the mapgen environment asks
  for the hall), its `arrival` point and its `portal` and `waystone` spots are for ENTRY.
- **Ways**: floor tunnels between two caverns of a floor along x or z (straight, or a
  dogleg when their centres are not aligned), descents (the lava's straight stair channel
  to the next floor's inflow; a dry descent, COMPACT's folded stairs, no longer exists:
  the stairwells took its place, PACK), ramps (COMPACT step 2: a **stairwell**, `N.well`, in place of the spiral, which took two
  turns, some 88 nodes walked for 36 rows; a stair rises one level a node, so a drop needs
  that many stair cells and no more: two legs of half the drop each, along x, side by side
  5 lanes apart to one side, the first from the upper cavern's level at the near end,
  a level landing at the far end, the second back to the lower cavern's level at the near
  end; its entrance at both caverns' axis port in their rim (the lower one under the upper),
  above; a short connector from each cavern to its leg's near end), drops (a shaft from a cavern's floor
  into the poison lake below it; players only, not in the walk data).
  The growth's tree from the hall, then `loops` (above).
- **Chasms**: a cavern two floors tall; the site above it is its gallery, whose
  ways cross the chasm on rock spans (an arm per way and a platform, their edges
  ragged by up to two lanes and their undersides hanging two to four rows).
- **Lava** springs in the hall's pool and runs in channels along a tree of
  ways that never climb (floor ways and descents whose caverns are aligned on
  the way's axis) to the lava lakes, the tree's leaves (at least `min_lakes`,
  never side by side, none upstream of another). A channel is a trench two
  lanes wide (lava one node under the floor, sunk one node) beside a bank four
  lanes wide, through both caverns' centres; a pool in each cavern it passes,
  a covered crossing over the trench in each of its caverns. A lake is sunk
  two nodes with a plateau and a causeway; the deepest carries `altar` (Round
  91's plateau; `altar = "deepest"`: the first lake chosen, on the lowest floor the lava
  reaches and farthest down its tree; `"largest"` was the rule before size B), so the
  lava runs from the hall down to the altar and a player who follows it down gets there
  (proofs.lua `lava`). Every lake, pool and channel has ways out (below, "Ways out of
  the liquids").
- **Types** (never alike side by side): hall, lava lake, poison lake (water
  sunk one node, three deep, within 12 nodes of its bank and of a way out), statue gallery
  (brimstone pillars), worm field, sulphur grotto, plain, chasm, gallery.
- **Shapes**, in write order: the caverns' domes, the tunnels (`seg`: an axis, a
  line, a surface, a stair run; a stairwell's legs and landing are `seg`s too) and the
  stairwells' connectors (`capsule`), then pools, lakes, plateaus, causeways, pillars, drops (`disc`,
  `box`, `capsule`), the covers and the bridges, the liquids' ways out (`exit`,
  one shape per lake or pool, so nothing overwrites them), last the glowing rock (`glow`,
  GEN2, below), which writes only where brimstone is left. Ways are 4 high and at least 4
  lanes wide (ramps 3); every height change on a way or a floor is a step onto a
  node whose side toward the lower cell is fully low (`raster.lua` `shape_for`):
  a stair (`grug_nether:brimstone_stair`, facedir 0 rises toward +z, 1 +x, 2 −z,
  3 −x) where one side is lower, an outer stair (`brimstone_stair_outer`, its one
  high quarter (−x, +z) at facedir 0, turned clockwise per step) where two
  adjacent sides are, a slab (`brimstone_slab`) where opposite or more sides are.
- **The cave's irregularity** (`raster.lua`, deterministic value noise in
  doubles, so both environments write the same nodes): a cavern's outline
  varies by direction by up to `amp` of its radius (COMPACT: drawn per cavern from
  `lobes` 0.16 to 0.3, three quarters broad lobes, a quarter twice as many narrow ones;
  the hall and the altar's lake keep `AMP` 0.2) and is stretched along a direction of its
  own by up to `stretch` (0.4: 1 + el · cos 2(angle − direction), a long cavern), both
  held per type (`OUTLINE`: a pack's cavern within reach `PACK_REACH` 15, its narrowest
  radius at least 7; lakes and statue galleries at least 12 or 13, a cavern the lava
  runs through at least 10; the hall, the altar's lake and a chasm not stretched), its wall height
  between 0.75 and 1.25 of `wall` and its vault by direction and by position
  (`dome_column`; noise on a circle round the centre, so the cavern stays
  star-shaped from it and a pack in its middle sees every cell); its wall
  leans inward with height by up to a quarter of the radius, by direction and
  height, but never out again (a column's air is one run from the floor up, so
  no ledge rises without a stair); a way bends up
  to `BEND` (4) nodes either side, one node per node at most, calm inside and
  near its caverns and at a dogleg's corners (`seg_offsets`), each side widens
  by up to `WIDEN` (3) lanes and its roof rises by up to `ROOF` (3) rows by
  noise along and across it; ramps and connectors get an uneven roof; a
  lake's shore varies inward by up to 0.15 of its radius. Beyond its core lanes a
  way's sides get lower roofs the farther out (an arched section, low niches),
  and on its bends, away from stairs, a side rises by one as a bench for
  stretches. A cavern's walls stand upright for the first three rows over its floor,
  then lean; a chasm's walls never lean (its gallery's bridges cross it at a fixed
  height). Caverns hold stalagmites (3 to 5 high, on a 5-node grid, never in
  a pack's or a mini-boss site's cavern, the hall or a statue gallery) and
  stalactites (never lower than six rows over the floor). Bounds: `reach`,
  `rmin` and `top` per site, the shapes' boxes include every bend and widening.
- **The floor is a height field** (`layout.lua` `plan_relief`, `add_relief`;
  `raster.lua` `dome_level`), with no base plane: per column a level of −5 .. +5 over the
  site's height, the walls and roof following it (not in a chasm). Per cavern a base the
  layout knows (`relief_base`: a tilt of 0.3 to 0.42 levels per node in a random
  direction, a slight mound or bowl of 0.06 per node; the mini-boss site's cavern a flat
  top of radius 6.5 at the centre, its 9 × 9 ground) and noise of amplitude 2.2 at
  scale 7 on it, rounded. Zones hold it: **hard** zones (a lake's and a pool's surface
  at 0 and their shore at least 0, so a bank never lies below the liquid but rises from
  it at once; a channel's trench; a ramp's connector; the hall's arrival, portal and
  waystone ground) and **soft** zones (each dry way's mouth band at the mouth's level, a pack's
  cell, the mini-boss's ground, places of interest, gas and worm spots, a drop's hole),
  whose values the layout takes from the base, held within the hard zones' bounds over
  their whole extent; each loosens by one level per 1.5 nodes. Then the grid is made to
  change by one level at most between any two neighbours, diagonals included (a
  two-pass Chebyshev transform: the largest such field under it; it keeps every zone,
  whose bounds change no faster), so every rise is a stair. A way's ends lie at its
  mouths' levels, so a way climbs or dips between caverns. Measured on seed 12345, the
  range of floor heights within 8 nodes of sampled walking cells (0–1 reads flat to the
  eye): caverns 0–12 % flat, 73–95 % with 3 or more; ways 47 % flat; the Expedition
  templates stilled_seam, second_shift, last_mint 65 %, 81 %, 60 % flat.
- **Ways' floors** climb and dip in a wave of up to `BUMP` (2) levels along a dry way
  between its calm stretches and away from its stair run (a triangle of period 28 to 44
  nodes, its phase the way's own and wandering by noise; one level per node at most,
  within one level per three nodes of the stretch's ends): a change every 3 to 10
  nodes. Benches only where the floor does not change; a channel's floor never climbs.
- **Bridges** (`writers.span`): from the gallery's platform (radius 2 to 4) to the
  chasm's rim, found per span where the chasm's outline (`dome_open`) no longer holds
  every lane the deck may use; the deck sags by stairs one level per node from both
  ends, down to 2 where the span is long enough (the shipped chasms: 0, 1, 2, 2, 1, 0).
  It is 3 lanes, with a fourth on one side that comes and goes by noise, and over the
  chasm its core wanders by one lane where the deck is level, holding at least four
  nodes (two lanes always run on, enough for the 2-wide body).
- **Ways out of the liquids** (`layout.lua` 5b, `raster.lua` `writers.exit` and
  `writers.seg`, `proofs.lua` `exits`). **The engine's rule** (Luanti
  `src/client/localplayer.cpp`, `LocalPlayer::move` and `applyControl`;
  `clientenvironment.cpp` for gravity): a player is in a liquid while the node at
  feet + 0.1 has `liquid_move_physics` (poison water as a liquid; the Nether's lava,
  no engine liquid, by that field and `move_resistance` 7, `grug_nether` hazards.lua);
  holding jump there swims up at walking speed with no gravity; once the feet pass 0.4
  over the top liquid row's centre that ends, gravity (2 x 9.81) and the liquid's
  drag take over, a jump needs ground under the feet, and in the air the step height
  is 0.2. So the feet never rise past about half a node over the top row's centre: a
  swimmer steps onto a node of the liquid's top row itself (its top at the surface)
  and onto nothing a row higher, the bank the generator writes everywhere else (one
  row over the liquid's top for poison water, pools and channels, two for a lava lake).
  The liquids stay sunk (the approved look, and the bank's rule that no liquid lies
  beside air); the ways out are low shelves in an otherwise rising shore:
  - **Lakes and pools:** one `exit` shape per liquid disc. Candidate directions
    (a poison lake every 90 degrees, a lava lake every 22.5, both turned by the site's
    seed; a pool every 45; on both sides of a lava lake's causeway, where the lava
    narrows between it and the shore; beside each channel's lanes, 2 off on the trench's
    side and 5 off on the bank's, out along it, where a lake runs into its inflow) each walk from the centre (four-connected,
    through the plateau and causeway) to the last liquid cell before the first dry one,
    the shore as the disc's own outline draws it, or the causeway's side. There a shelf
    of rock lies in the liquid's top row (three cells across the walk; a lava lake: the
    shelf one cell further in and round the step, and a step of rock with a stair on it
    at the shore cell), and every cell one level over an exit cell (the bank's dry cell,
    the step) gets the support `shape_for` gives it against them, a stair rising away:
    swimmer to shelf, shelf to step and bank, by stairs. A candidate is dropped whose
    bank cells lie on a channel's lanes (−1 .. 4 off its line from the centre on), any of
    whose cells lie on or within 1.5 of a lava lake's plateau (Round 91's, unchanged),
    near the hall's waystone (3.5), or, for a lava lake, within 2.5 of where a ramp's
    walker meets the cavern (walk.lua `anchor`, rmin − 4 toward the ramp: the lake's
    shore; with a step there the body proof's start fell onto the step). Of the rest the fewest are taken, greedily, each the one
    that brings the most liquid cells (and the trenches' lanes near the disc) within a
    swim of `EXIT_COVER` (10) nodes, orthogonal steps 1, diagonal 1.5. A causeway's top
    serves as bank where a shelf leans on it.
  - **Channels:** every `NICHE` (9) nodes the bank's lane next to the trench dips one
    level for two nodes, its support in the lava's row (`writers.seg` `level`; the
    seg's own `shape_for` puts the stairs round it), never within two nodes of a
    crossing (`no_niche`).
  - Boats: a rider still cannot drive onto land (a shelf is flush, the hull's box
    reaches below the surface); disembarking finds a shelf like any free land cell.
    Mobs: shelves and niches are walking cells of the floors' grids; worms stand on a
    lava lake's island or shore and on the altar's lake's shore, Wickling packs on a
    poison lake's shore, a pack in a channel cavern on its bank (below, "Placements"); no
    gas or mini-boss site is in a lake or channel cavern.
- **The rock** uses the surfaces selected in [grug_nether/rock.lua](../../mods/ITEMS/grug_nether/rock.lua) for brimstone, its relief shapes and the border rock.
- **The glowing rock** (Round 90 GEN2, the user's ruling 18 of 2026-12-01: the Nether is
  not wholly black; it replaced "only lava lights the Nether"): `grug_nether:glowing_brimstone`
  ([glow.lua](../../mods/ITEMS/grug_nether/glow.lua), light `N.GLOW_LIGHT` 8, the user's pick of 2026-12-01) in the rock beside a cavern's
  or a way's air. One `glow` shape per dome and per seg, after every other shape
  (`layout.lua` `add_glow`; its box the host's grown by one), holds the host's index and its
  spec; `raster.lua` `R.glow_cells` finds the nodes from the host's geometry and seed with
  the functions its writer uses (a cavern: wall nodes beside the outline's last column along
  a ray, at rows 1 to 5 over that column's floor where the row is the cavern's air, a chasm's
  up to 24; roof nodes over a column's highest air, never a stalactite's column; floor nodes
  in level ground, a full node with no lower neighbour, at least 2.5 from every zone of the
  relief (a way's mouth band, a ramp's connector, a creature's or a place's spot taken at
  least a node wide, the lakes' and the hall's zones) and 2 from every way's, stairwell's,
  connector's and bridge's shape (the compiled index; a stairwell's landing can open into a
  neighbour cavern), never a stalagmite's column, none in the hall, a lake or a lava
  cavern; beside each way out `GLOW_MOUTH_SIDE` (4.5) nodes off its line at rows 2 and 3; a
  way: one node every `every` along it, a roof node or a wall node beside its outermost
  lane). The writer sets a node only where it is still brimstone, so a later shape's air or
  rock wins and every node stays a function of its position; to the walk data and the
  proofs it is brimstone (`walk.lua` `Wk.IDS.glow`). Counts from the density's one number
  `k` (`N.GLOW`: thin 0.5, middle 1, dense 2; `glow`: dense, the user's pick of 2026-12-01): a
  cavern k · r (half wall, a third roof, a sixth floor), per way out 1 (thin, one side), 2
  (middle) or 4 (dense), a way one every 16 / k nodes, a stairwell's legs every 8 / k. On
  seed 12345 record 0: thin 3,396, middle 6,814, dense 13,362 nodes (37, 69, 130 of them a
  player can stand on). **Its light:** `R.light` spreads each glowing node within its reach of the
  window in the box of that reach (a source of `N.GLOW_LIGHT` that passes no light, as the engine
  spreads an opaque source at runtime, `voxelalgorithms.cpp`; its own param1 stays 0) and
  the window takes the larger of that and the lava's; `mapgen.lua` hands it the nodes just
  written; the window grown by the glow's reach is read once (only its rim past the area
  rasterized) and each source's box is cut to it. Shipped (dense, light 8) on 12345/0: about
  half the walking cells stay dark (53.7 %; 96.1 % without glow); no glowing node lights a
  cell to 8. Cost (offline, LuaJIT, the 132 band chunks of 12345/0 with their shells, write
  and light): 10.3 ms a chunk before (median 7.3, worst 44), 24.0 ms shipped (median 19.7,
  worst 83).
- **The checks** of every attempt (since PACK the placement keeps them by construction;
  they stay the check): no shape leaves the band (8 nodes from its
  top and bottom); two shapes that share no cavern never meet, and two that do
  meet only in or at that cavern (a cavern and a shaft are tested as circles, a ramp's
  connector as its line, COMPACT: they stand diagonal to each other where their boxes
  overlap and they do not); the hall's three or more exits in distinct directions; no
  two caverns of one type side by side; the poison rule's radius (the boxes of a bending way cover its bends; ways
  into one cavern may meet in its doorstep, within 14 nodes of its reach).

## The size

Size B (Round 90 SIZE, the user's decision of 2026-11-30): 8 floors, about 475 caverns,
`floor_gap` 36, `vary` 0, `lakes` 4, the altar on the deepest lava lake. After the user's
first test (2026-11-30: the ways between caverns far too long, the shapes still too even;
the time to the altar is no target and no measure) Round 90 COMPACT spread the caverns'
sizes (hall 18, lava lakes 17–24 and the altar's 26, poison lakes 15–25, statue galleries
12–23, chasms 12, worm fields, grottos and plains 8–12; the cast's ranges unchanged, with
drawn lobes and stretch, above) and squeezed the lattice they stood on; it found the
lattice itself the limit (all eight floors shared it, so the caverns over one another held
each other apart: floor ways about 55 nodes rim to rim). Round 90 PACK (the user's ruling
14) replaced the lattice by the growth above (`caverns` 57–62 a floor, `wells` 26).

Measured (`tools/r90_compact`, 8 layouts each; before COMPACT → COMPACT step 2 → PACK):
floor ways rim to rim (walked, by the outlines), median 106 → 55 → 14 nodes, 99 % within
119 → 128 → 35, the longest 124 → 175 → 48; a third of PACK's floor ways are openings of
10 nodes or less (none before); stairwells (ramps before) walked 161 → 101 → 55 (median; at the ports since step 3); the
lava's descents about 47 (a straight channel of 36 stairs); a floor about 1,050 → 670 →
410 nodes across (the side of a square as large as its hull), the caverns filling 3 → 8 →
20 % of it. Links between two floors: about 52 a floor pair before (ramps and dry
descents), about 25 now (about 24 stairwells at the caverns' ports and the lava's one descent). Chasms:
about 40 a layout before, about 15 after PACK (a gallery only beside a stairwell), 25 to 30
since GEN2 (`chasms` 5 a floor). The types'
mix is kept (about 88 poison lakes and 90 of each other theme a layout). A floor's own
ways join it less than whole, as before (floors 2 to 8 in 15 to 26 parts, against 13 to
33; caverns with no floor way at all 61 against about 100): the stairwells join the parts.
What holds a floor apart now: the stairwells' room on both floors (two legs of 18 stairs)
and the tree's branching at four ports. The creatures within 48 nodes of a cavern rise
with the density (most 18 → 46, median 6 → 15), and with GEN2's mixed caverns once more
(most 40–51, median 16–18; about 1,745 creatures a layout against 1,525, +14 %, GEN2's
eight layouts).

Cost (offline, LuaJIT, the 40 layouts of the seed check): the layout 0.3–0.5 s (COMPACT
step 2 0.3–49 s with its repairs), the proofs 5–6 s at a record's first start (13–64 s;
a later start finds `nether_proved`, rejected attempts included), 38 of 40 layouts at their first attempt (fix round 1; 33 before it) (COMPACT step 2:
20 of 40, one none of eight); the payload about 0.83 MB (1.1–1.2 MB). In the engine
(seed 12345, the smoke boot): layout and proofs 6.4 s at the first start, the eight walk
grids 0.1 s each, the cast's 775 places read in 1.0 s. Since GEN2 (mixed caverns, five
chasms a floor, the glow; the 40 layouts at the shipped density): 38 of 40 at their first
attempt, the proofs median 7.4 s (worst 22.0 s, a layout with two rejected attempts), the
payload 1.04 MB; in the engine the first start 6.4 s and the heap after loading 238 MiB.

## Placements (data for MOBS; nothing is spawned here)

**Gas.** At every start, once every mod has loaded, `main.lua` empties
`grug_nether.gas` and adds the layout's clouds (`gas.add(id, {x, y, z, r})`,
whole-number centres, r = `GAS_RADIUS` 4; [the hazards](nether-hazards.md)):
clouds are no saved state, so a new layout brings its own set. A burst has no
line of sight; the proof "gas" holds each cloud's reach (the cube of half-size
ceil(r + `GAS_REACH`) its torch drop covers) inside its own grotto and its
ways, and a start whose `gas.REACH` exceeds `GAS_REACH` reports it
(`nether:gas_reach`).

`layout.placements` (Round 90 SIZE, the user's ruling "no empty rooms": **every cavern
but the arrival hall holds a creature**, proofs.lua `occupied`; the hall holds none):
`packs` (`id`, `site`, `type`, `pos` on the cavern's floor, `leash` box, `place`, `notice`
radius, `size`: members, `N.PACK_SIZES` 2 to 5, mean 3.1; `spot`), `bosses` (the mini-boss
sites, `bosses` per floor: one or two, each in a small cavern with no lava and no drop,
not beside the hall, the farthest worm fields first, two on one floor at least
`BOSS_APART` (100) nodes apart; her 9 x 9 ground a hard relief zone, proved level and dry
with four free rows (`nest`); `pos`, `leash`, `place`, `spot`), `pois` (`kind` from the concept's §6 by
cavern type: `pois` per floor, 4 (the user, after his first test), every kind recurring over the floors, never two of a
kind side by side; a place's cavern keeps its creatures; nothing is built there in Round
90), `gas` (`pos`, `radius` over the sulphur grottos), `lurks` (worms: `pos`, `leash`,
`place`, `spot`). A site carries its `arrangement`, chosen per cavern from those its type
allows (`N.ARRANGEMENTS`) and unlike every neighbour's where one fits (a pack's size
counts). **Mixed caverns are the rule** (Round 90 GEN2, the user's ruling 16 of 2026-12-01:
a worm alone is harmless, a player walks out of its range): where worms stand, a pack
stands with them; the arrangements with worms alone (`N.WORMS_ONLY`) are taken only where
none with a pack fits (before GEN2 a worm field held a pack with the chance 0.7, a plain or
a chasm worms alone as often as a pack, a statue gallery never a pack):

| Cavern | Arrangements | Spots |
|---|---|---|
| worm field | a pack and two worms; two worms where no pack fits | pack: `centre`; worms: the free diagonals (`diagonal`) |
| sulphur grotto | a pack; where the lava runs through, a worm | `centre` (the gas on the free diagonals); the worm beside the pool on a ramp's diagonal (`bank`) |
| plain | a pack, a pack and a worm; two worms where no pack fits | `centre`, `diagonal` |
| chasm | a pack, a pack and a worm; a worm where no pack fits | `centre`, `diagonal` |
| statue gallery | a pack in its middle and two worms between the statues where the pack rule's reach holds (reach within `notice` − 1, no lava's pool); else two worms between the statues (with `gallery_guards`, off: the pack stands there too, as a guard outside the pack rule, spot `guard`) | pack: `centre`; worms: `statues` |
| poison lake | one or two Wickling packs on the shore (the user's ruling 8, COMPACT: no worm of its own whose shot reaches a boat on it; worms of the caverns beside it may) | `shore`: the lake's edge + 2, at least 40 (else 25) degrees from every way out, two at least 120 degrees apart |
| the altar's lake | one or two worms on the shore | `shore`, as a poison lake's |
| lava lake (not the altar's) | a worm on the island, the island and one on the shore | `island`, `shore` |
| a mini-boss site | the mini-boss alone (MOBS places no worm in her nest) | `centre` |

A pack stands at its cavern's centre, the pack rule's premise (a small cavern, its reach
within `notice`); a lake or a statue gallery cannot hold a pack by the rule (its rim lies
past `notice`), so worms stand there (a poison lake: Wicklings on its shore, outside the
pack rule). In a cavern the lava runs through the pack stands on
the bank's free diagonal beside the pool (`bank`); a grotto the lava runs through keeps
no pack's rule anywhere (the pool in its middle, the gas on its free diagonals), so a worm
stands there. The themes are dealt again in a new order (up to six times) where a site's
neighbours took every one, before an attempt fails. A drop's hole keeps a pack's spot 7
nodes away and a worm's 5; where nothing of the type fits, one worm stands on the hole's
far side of the centre, or turned from there by 22.5 degrees at a time, at the first spot
5 clear of the hole, a node clear of a statue, 4 from a gas cloud's spot and whose ground
the cavern's zones hold at one level (`hole`); where no arrangement fits otherwise (the
hall too near, COMPACT) the same search from the side away from the hall at rmin − 3,
then at every other distance inside the narrowest radius, the outer first (`far`, PACK
step 3). Every spot's ground is held at one level by the cavern's zones, and **the hall
stays calm** (the user's ruling 4): no spot lies where its creature could notice or reach
a player in the arrival hall or its doorways (`N.calm_zone`: the hall's box grown by
`DOOR` 6 across; a pack's eye 1.5 over its spot at least `notice` + 1 from it, a worm's
`CALM.lurk` 25, past the Suturemaw's spit range 24, a mini-boss's `CALM.boss` 21, past the
Cradleback's 20; `layout.calm`). A place of interest stands at its cavern's
centre, so it takes only a cavern whose centre is ground (no lava's pool, no drop's hole
within 5) and whose zones hold the centre at one level (GEN2: where a soft and a hard zone
bound it apart, the relief takes the hard zone's level and the place stood in a stair: the
attempt was rejected, 48514/1).

A **leash box** is the cavern's whole space: x and z over its reach, y from the floor's
lowest level's support (`y + REL_LO − 1`) to its top (`top`, the roof that follows the
floor). A creature's **place** (`{x, z, r}`) is the whole cavern (its centre and reach)
unless a worm's shot cannot cover that from its spot (the spot's distance from the centre
plus the reach past `N.PLACE_R`, 21); then it is the disc of 21 round the worm, its box
that disc's square with the cavern's rows. (Since Round 90 FIGHT the creatures no longer
read the box or the disc: they act on any player within their reach, nether_cast.lua
`C.may_reach`.) Proved:
every walking cell of the cavern inside its place lies in its box (`leash`).

## The read interface (`grug_mapgen.nether`, main environment)

| Field | |
|---|---|
| `ready`, `level`, `record` | whether a layout reached the world; its level and Nether record. **When `ready` is false** (every attempt rejected, the band solid rock) `layout` and `hall` are nil, `placements` holds empty lists and every function answers nil (`links()` an empty list, `expected` 0): ENTRY refuses entry, MOBS places nothing |
| `layout`, `hall`, `placements` | the plain layout (read only), the hall (`centre`, `arrival`, `box`, `portal`, `waystone`), the placements |
| `hall.portal` | ENTRY's gate in the hall, `{x, y, z, axis, side}` as `grug_nether_portal` rules.lua reads a gate: `x, y, z` the foot cell (the veil's bottom-centre, in the feet row, the floor one below), `axis` the direction the gate's plane runs in (`"z"`), `side` the way its front faces along the other axis (`-1`: toward −x). The gate's back is to the hall's wall, its front toward the hall; `hall.arrival` is exactly the second cell straight in front of the foot cell (rules.lua `FRONT` = 2), so a trip arrives where it did. Proved per layout (`proofs.lua` `portal`): the gate's 5 × 4 × 1 cells are air inside the hall's box, the floor under its five columns is a full node, the two cells before it (and one each side of them) are level floor with three rows of air, and with the gate standing the 2 × 3 body walks from the arrival to every way out of the hall. The ground there is a relief keep zone, so it stays level |
| `hall.waystone` | ENTRY's waystone in the hall, `{x, y, z}`: the feet cell of a one-node stone (up to two high) on level full floor, with level walking cells (three rows of air) on its four sides, a few nodes from the arrival (within 6, in front of the gate where the channels leave room, else beside the arrival), never the arrival, the gate's or its front cells or beside the gate, clear of the pool and its ways out and of every channel's lanes (`layout.lua` `N.waystone_spot`). Its ground is a relief keep zone (radius 2.5). Proved with the portal: the spot and its four neighbours as described, and with the gate and the stone standing the body walks from the arrival to every way out of the hall |
| `site(id)`, `site_at(pos)` | a site's record; the site whose space holds `pos` |
| `floor(k)` | floor k's walk grid, built at first use, read tile by tile (80 columns and a margin of 6; tiles no shape meets are skipped): about 0.6 s and some 120 MB allocated per floor of size B offline (one box over the whole floor took 1.3 s and 600 MB), so a caller builds the grids it needs once after the start (in `core.after`, outside any step's hot path), never inside a mob's step |
| `walk_at(pos)` | the walk grid holding the feet cell `pos`, and its index in it |
| `links()` | the stairwells' and descents' walker's ways (built at first use) |
| `expected(emin, emax, data, param2, wmin, wmax)` | the generator's nodes as content ids |

**Walk data.** A floor's grid is the Expeditions' four planes (height, mask,
clearance, flags; [template format](expedition-template-format.md), the
`grid` section, and `grug_expeditions/walkgrid.lua`'s `W.new` reads it as it
is): every walking cell whose feet lie within `vary` + 3 of the floor's height,
one per column; box-relative x = x − `x0`,
z = z − `z0`, feet row = `base_y` + height. A link is the cells of a walker's
way from a cavern of one floor to one of the next (`from`, `to`, `path`); a
stairwell's cells within a floor's band (its legs' near ends) are in that floor's grid too.

## The proofs

`proofs.lua` on the rasterized nodes: every one-node rise on a way is a stair
rising toward it; the working body (2 wide, 3 high) walks every way; beside
every channel a walker goes upstream from each lake past every fork to the
hall, never more than 5 nodes from the lava; **the lava's way**: a chain of channel
ways runs from the hall down to the altar, each walked by that bank walk (`lava`; the forks
on it are counted); **no pack or mini-boss can be walked
round inside its own cavern**: the cavern's walking cells it notices (within its
notice radius and in sight, eye 1.5 over its spot to eye 1.5 over the cell, any rock
on the line hiding) cut the cavern so that no unnoticed part joins two of its targets
(where each way's tunnel meets the cavern: the cavern's cells beside that way's own
tunnel cells outside its outline; a drop's hole; a place of interest's cells within
1.5), moving generously (up one, down any drop to five); sight from the placement's
`pos` alone (a notice radius of 10 fails it on the fixture's first layout: a hidden rim
joins two mouths); not a poison lake's guards on its shore (spot `shore`, the user's ruling
8) nor a large statue gallery's guard (spot `guard`, only with `gallery_guards`). **Calm**: no pack, worm or mini-boss stands within its reach of the hall's calm zone
(`layout.calm`, above). **Occupied** (run first; when it fails nothing else runs, so a failing attempt is
cheap, about 0.15 s): every cavern but the hall holds a pack, a worm or the mini-boss whose
`pos` is a walking cell on the nodes (a creature in rock, a statue, liquid or a hole holds
nothing and fails it), every place of interest's `pos` is a walking cell, the hall holds
none; **nest** (with it, PACK): every mini-boss stands on level dry ground of 9 x 9 round
her `pos` with four free rows (MODEL's figure for the Cradleback). **Leash**: every walking cell inside its place of a pack's, mini-boss's or lurk's
cavern (its outline's columns, every row) lies inside that creature's leash box.
**Exits** (the engine's rule above): from every surface cell of a liquid (a liquid
node with none over it and two open rows over that; a covered cell under a crossing is
none) a swimmer reaches, through the surface (orthogonal 1, diagonal 1.5 where both
sides are open; into a neighbouring column whose liquid lies a row higher over rock, or
lower under open rows), a cell beside an exit within 12 nodes (poison lakes, lava lakes,
pools: ruling 4's "within 12 nodes of a bank", the bank now one that works) or 10 (the
cells a channel's trench writes), an exit being a walking cell whose support lies in the
liquid's top row and from which the strict walker (a rise only onto a stair rising
toward it) reaches the ways of its cavern (no islet, no dead ledge); per poison lake
over its site, per channel way over the way's region (the trench's own cells, the two
caverns' pools and lakes). This is the plan's sentence itself:
whoever goes from one mouth to another, or to a place, inside the cavern stands on a
noticed cell on the way; a blind pocket that leads nowhere is allowed (the earlier
rule, every cell in sight, was a stronger sufficient condition, and it forced a level
floor or a bowl). Every
poison cell lies within 12 nodes of a walking cell and no poison water can
flow; the hall's exits; the hall's portal and waystone spots (`hall.portal`,
`hall.waystone` above); one
walking cell per column of a floor; every link has a way; and the gas reach. A walker steps up onto a node only from a fully
low side (`walk.lua` `step_ok`). `main.lua` runs them at load for a layout not
proved before (5 to 6 s offline over PACK's seed check, median 7.4 s since GEN2, most
layouts at their first attempt; COMPACT step 2: 13 to 64 s; size B before COMPACT: 18 to 31 s); a later start finds `nether_proved` with the
layout's digest and skips them; `tools/r90_gen/portable_test.lua` runs
them over several world seeds and records and shows each one fails a broken
layout (for the exits: lakes and pools without their shelves, channels without their
niches; the leash: boxes stopping a row under the site's height; the occupied proof: a
cavern emptied, a worm in the hall, a cavern's creatures sunk into its rock; the waystone:
in the hall's wall, on the gate's front cell; the calm proof: a worm by the hall's doorways;
the nest: a mini-boss lifted a row). `main.lua` `PROOF_VERSION` is 10 since a large statue
gallery's guard (GEN2; 9: a poison lake's exits judge only its own water, PACK fix round 1;
8: the nest and the hall's exits by direction, PACK; 7: the calm proof feet to feet, COMPACT step 2; 6: the calm proof and the lake guards; 5: occupied reads the nodes, SIZE fix round 1; 4: the
occupied, lava and place proofs).

## Saved state

`grug_mapgen`'s mod storage, cleared by the Nether reset and the map reset:
`nether_layout` (`"<record>:<level>:<digest>"`, the layout the band was
generated with), `nether_proved` (`"<proof version>:<digest>"`, followed by
`;-<digest>` for each attempt of that record already rejected, which a later start skips
without proving it again, PACK fix round 1) and one
`kept:<bx>,<by>,<bz>` per map block in which a kept node was built (under
"The band").

**A changed generator needs a Nether reset** ([upgrade contract §6.2](upgrade-contract.md#62-the-world-part)); such a change raises `N.SCHEMA`, which enters the digest and so the proof cache. The fixture pins what the generator writes (`tools/r90_gen/output_pin.txt`: a checksum of every node of the shipped level for seed 12345, record 0, and of its placements, beside the SCHEMA): a change of the output under the same SCHEMA fails it, so a release cannot change the band without the bump. The pin's nodes tell the
glowing rock from brimstone (GEN2). The layout is a function of the
code as well as the seed and the record: a release that changes what any file
here produces for an existing record leaves seams between the band already
generated and the new layout, so it declares a Nether reset (like a world
generation change a map reset). A start whose stored `nether_layout` has the
current record with another digest reports it (`[GRUG-SEVERE]`, key
`nether:changed`, at every start until a Nether reset) and plays on.
