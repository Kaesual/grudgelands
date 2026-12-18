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
    long hall (below, "The altar's long hall", Round 91 HALL); `lakes` − 1 more lava lakes
    branch off it on the lowest five floors (at least `min_lakes` in all, the hall counted).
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
  two nodes with a plateau and a causeway; the deepest, at the lava's course's end on the
  last floor, is the altar's long hall (Round 91 HALL, below: a pool round a plateau of radius 16, its
  outline 23.5 to 29 from the plateau's centre since Round 91.1, `POOL` 24; before HALL a
  round lake of radius 26 with a plateau of 4), so the lava runs from the hall down to the altar and a
  player who follows it down gets there (proofs.lua `lava`). Every lake, pool and channel has ways out (below, "Ways out of
  the liquids").
- **Types** (never alike side by side): hall, the altar's hall (`altar`, its site's kind
  and type: the beach, below), lava lake, poison lake (water
  sunk one node, three deep, within 12 nodes of its bank and of a way out), statue gallery
  (brimstone pillars), worm field, sulphur grotto, plain, chasm, gallery.
- **Shapes**, in write order: the caverns' domes, the tunnels (`seg`: an axis, a
  line, a surface, a stair run; a stairwell's legs and landing are `seg`s too) and the
  stairwells' connectors (`capsule`), then pools, lakes, plateaus, causeways, pillars, drops (`disc`,
  `box`, `capsule`; the altar's hall, `arena`, Round 91 HALL), the covers and the bridges, the liquids' ways out (`exit`,
  one shape per lake or pool, so nothing overwrites them), the places of interest (`poi`, their
  buttresses as `box`, a Bone Bridge's `bone`; Round 91 PLACES, below), last the glowing rock
  (`glow`, GEN2, below), which writes only where brimstone is left. Ways are 4 high and at least 4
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
  the hall keeps `AMP` 0.2, the altar's beach `N.HALL`'s) and is stretched along a direction of its
  own by up to `stretch` (0.4: 1 + el · cos 2(angle − direction), a long cavern), both
  held per type (`OUTLINE`: a pack's cavern within reach `PACK_REACH` 15, its narrowest
  radius at least 7; lakes and statue galleries at least 12 or 13, a cavern the lava
  runs through at least 10; the hall and a chasm not stretched, the altar's beach across its
  hall's axis), its wall height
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
  (Round 91 PLACES' fix round 1, the user's word of 2026-12-01, "a sensible lighting of the
  scenes"; constants `N.FLOOR_GLOW` for him to tune: `tries` 3, `per_r` 5, `keep` 2,
  `place` 4) on any walking cell's floor node of a cavern, flush (the walk grid and heights
  unchanged): up to max(1, r / `per_r`) of `tries` · k · r tries, each a full node (no
  stair: `R.shape_for`) with no stalagmite, at least `keep` from every zone of the relief (a
  way's mouth band, a ramp's connector, a creature's or a place's spot taken at least a node
  wide, the lakes' and the hall's zones) and 2 from every way's, stairwell's, connector's
  and bridge's shape (the compiled index; a stairwell's landing can open into a neighbour
  cavern), never beside another, no box (a statue, a jetty) beside it, and a player always
  able to step round it (`R.way_round`, `layout.lua` `N.way_round` the same rule: its eight
  neighbours, each a column of the cavern on its level open two rows, every one of its four
  sides' walking neighbours on one unbroken run of them round it: no corridor or ledge one
  cell wide runs over it); none in the hall, a lake, a lava cavern, the altar's beach or a
  cavern with a place (a place has its own: below); beside each way out `GLOW_MOUTH_SIDE` (4.5) nodes off its line at rows 2 and 3; a
  way: one node every `every` along it, a roof node or a wall node beside its outermost
  lane). The writer sets a node only where it is still brimstone, so a later shape's air or
  rock wins and every node stays a function of its position; to the walk data and the
  proofs it is brimstone (`walk.lua` `Wk.IDS.glow`). Counts from the density's one number
  `k` (`N.GLOW`: thin 0.5, middle 1, dense 2; `glow`: dense, the user's pick of 2026-12-01): a
  cavern k · r (half wall, a third roof; its floor as above), the altar's long hall 15 k in its walls
  (two thirds round the pool's wall, a third along the corridor's sides, rows 1 to 5 over the
  rim) and 10 k in its vault, never in its floor, path or shelves (Round 91 PLACES, HALL's
  review M2; `raster.lua` `arena_glow`), and in its plateau's floor a fixed set of 17
  (`N.HALL.FLOOR_GLOW`, the user's word of 2026-12-01: the crown's centre, four round it,
  four on the middle ring's diagonals, four on the rim between the spokes; since Round 91.1's
  plateau of radius 16 four more on the middle ring's axes, 13 before; each on level ground
  of its terrace, none on the altar's cell or beside it; they hurt as any glowing floor does), per way out 1 (thin, one side), 2
  (middle) or 4 (dense), a way one every 16 / k nodes, a stairwell's legs every 8 / k. On
  seed 12345 record 0: thin 3,396, middle 6,814, dense 13,362 nodes (37, 69, 130 of them a
  player can stand on); since fix round 1's floor rule thin 3,821, middle 7,395, dense 14,241
  (394, 470, 532 a player can stand on: at dense 453 in ordinary caverns, 66 the places' own,
  13 the plateau's (17 since Round 91.1); about 66 a floor, 143 before on the same layout). **Its light:** `R.light` spreads each glowing node within its reach of the
  window in the box of that reach (a source of `N.GLOW_LIGHT` that passes no light, as the engine
  spreads an opaque source at runtime, `voxelalgorithms.cpp`; its own param1 stays 0) and
  the window takes the larger of that and the lava's; `mapgen.lua` hands it the nodes just
  written; the window grown by the glow's reach is read once (only its rim past the area
  rasterized) and each source's box is cut to it. Shipped (dense, light 8) on 12345/0: about
  half the walking cells stay dark (53.7 %; 96.1 % without glow); no glowing node lights a
  cell to 8. With fix round 1's floor (every band chunk of 12345/0 as `mapgen.lua` writes and
  lights it, the places' lights with it): 51.7 % dark, 83.4 % under light 4 (54.5 % and
  85.1 % before on the same chunks; 8919/0: 50.9 and 82.6 %, 54.2 and 84.5 % before); a
  place's key spot reads about light 5. **The glow check** (`tools/r90_gen/glow_check.lua`,
  the fixtures' and the seed check's): no glowing node a player can stand on where one must
  stand, "must" decided by its class (the arrival hall, the altar's hall but the plateau's
  17, a way's floor, a way's mouth band, a stairwell or its connector, a bridge or a gallery's
  deck, a lake cavern's floor, within 2 of a creature's, a mini-boss's or a place's spot, and
  for a place's own the cells its proofs need: an interactable's node and front cell, the
  counter's line, a refuge, an audit's, a vent's or a sac's spot, a statue, a creature's spot,
  the mini-boss's room) and by the walker's alternatives (on the rasterizer's nodes its eight
  neighbours at its height let a player step round it, `N.way_round`). Cost (offline, LuaJIT, the 132 band chunks of 12345/0 with their shells, write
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
`floor_gap` 36, `vary` 0, `lakes` 4, the altar on the deepest lava lake (its long hall since
Round 91 HALL). After the user's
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
Since Round 91 (the altar's long hall, the places of interest and their glow; PLACES' last
seed check): 40 of 40 built, 38 at the first attempt (the two retries from other proofs),
the proofs median 7.8 s (worst 24.3 s, a third attempt), the payload 1.121 MB; in the
engine the first start 6.2 s (the proofs 5.8 s, before PLACES' fix round). Since Round 91
SHAPE (the hall's natural walls, one strongroom a layout; its last seed check): 40 of 40 built,
37 at the first attempt (the three retries from a descent's and a ramp's body walk and a pack's
walk-round, none from the hall or the places), the proofs median 8.6 s (worst 17.3 s), the
payload 1.120 MB. Since Round 91 WIRE (the places' art: the camp's pieces, the rail's pieces, no
vent under a sac; its last seed check): 40 of 40 built, 39 at the first attempt (the retry from a
pack's walk-round), the proofs median 8.4 s (worst 17.0 s), the payload 1.121 MB; no glowing node
where one must stand, the hall's shape as before on all 40, a strongroom in each (24 one, 16 two).
The write and light of a chunk (`tools/r91_wire/gen_cost.lua`, 12345/0): every fifth chunk of the
level 25.3 ms on the mean against 25.1 (the layout's own chunks of its bridges, camps and nests
43.6 against 53.5, each tree its own layout's chunks: the camp's turns move the layout).
Since Round 91 NEST (the Worm Nest's seven or eight sacs and up to nine vents; its last seed
check): 40 of 40 built, 38 at the first attempt (the retries from a pack's walk-round and an
empty poison lake), the proofs median 8.0 s (worst 16.4 s), the payload 1.124 MB; no glowing node
where one must stand, the hall's shape as before on all 40, a strongroom in each (23 one, 17
two); nests (the layouts as accepted, two of them at a second attempt) field 103, wall 57, pit 1.
Since Round 91.1 YOKE-HALL (the plateau at radius 16; its seed check on the round's arm64
machine, whose level for a seed differs from x64's, so its times compare only with its own):
40 of 40 built, 38 at the first attempt (the retries from a pack's walk-round and an empty poison
lake, none from the hall), the proofs median 14.1 s (worst 27.6 s), the payload 1.135 MB; the hall
98 to 101 by 53 to 59 nodes, its shape as required on all 40, no glowing node where one must
stand, a strongroom in each. On 12345/0, the same machine before and after: the proofs 15.2 s
against 13.6 s, the payload 1.155 against 1.169 MB; `tools/r91_hall/gen_cost.lua` the hall's
chunks 53.6 ms each (2) against 41.0 to 42.6 (4: the longer hall crosses a chunk border), every
fifth chunk 47.9 ms against 43.7 to 49.3 (two runs beside other lanes' runs).

## The altar's long hall

Round 91 HALL, the boss design's section 2 (the user's Q3 (a): the long hall; the design is
[round91-yokehorn-design.md](../planning/round91-yokehorn-design.md)), `layout.lua` `N.HALL`, `raster.lua`
`writers.arena`, `proofs.lua` `P.arena`. The deepest lava lake's cavern, at the lava's
course's end on the last floor, is a long hall in its own axes: u along the lava's inflow
from the beach toward the plateau (0 at the plateau's centre P), v across it; the rows by
its site's height y (the rim's feet row; the lava two below at y − 3, as every lava lake's).

| Part | Where (u, v; level over y) | Notes |
|---|---|---|
| **beach** | the site's cavern, radius 13 stretched across the axis (1 ∓ 0.2: about 21 deep and 31 wide), its centre at u −61 | a channel cavern (the lava's trench ends in its pool); its outline is clipped at 50 from P (`clip`, REACH + R, `R.dome_column`); its floor at 0 from its centre to the path (a hard zone) and its tilt halved; no stalagmites, no creature; its return point at u −55 |
| **corridor** | u −50 .. −15, each wall 9 to 13 from the axis (v; natural, below), at least 9 rising by 0.34 a node over its last 14 nodes | lava one row deep; its roof 11 to 16 rows over y in its middle, falling to 2 to 5 at its walls; no walking cell; its mouth opens into the beach's roof (below) |
| **path** | u −50 .. −17, v −1 .. 1, at 0 | three wide, 34 long, two over the lava; its last row (u −16) meets the rim three wide beside the plateau's one cell there |
| **pool** | its wall 23.5 to 29 from P (natural, below) | its vault about 16.5 to 21 rows over y at the centre, 12.5 to 16 at 20.5 from P, falling to 2 to 6 at the wall |
| **plateau** | radius 16: the rim (11.5 .. 16) at 0, the middle ring (6.5 .. 11.5) at +1, the crown at +2 (Round 91.1, the user's ruling 11: radius 13, 9.5 and 5.5 before, 528 walking cells) | 797 cells, 796 of them walking cells (the altar's holds its node; rim 375, middle ring 284, crown 137), 17 of those over glowing rock (`altar.glow`); every rise a stair (`shape_for`); 12 rows or more of air over the crown; nothing on it but the altar |
| **altar's cell** | u 14, v 0 at 0 | its eight neighbours level full floor; the generator writes the altar's node there (Round 91 PLACES, HALL's review L2: the writer's kind `altar`, `grug_nether:tithe_altar` where ALTAR's node is registered, air where not; its front toward the beach; its `light_source` a source of the band's light, `R.light`), never placed at runtime |
| **landing** | u 16 .. 19, v −2 .. 2 (0 degrees) | a stair from the lava to the rim, five wide (u 16 beside the plateau's one cell there) |
| **shelves** | beside the path at u −46, −36, −26 (a step at v ±2, a shelf in the lava's row at v ±3); round the plateau at 45, 90, 135, 225, 270 and 315 degrees (1.2 a level from the rim out, `N.HALL.LEDGE`: to 3.7 past it; the way out its cell in the lava's row nearest the ray) | the ways out of the lava (proofs.lua exits); the Bailiffs climb out at 90 and 270 |
| **column** | u 21 .. 23, v −1 .. 1, rows y − 2 .. y + 7 | air over the pool for the summoning's column |

Every number of the table past the plateau is measured from `N.HALL.R` (Round 91.1: the plateau
grew from 13 to 16 and everything round it moved out with its edge, the beach's side by 3 too,
so the path stays 34 long; `layout.lua` derives them from R).

Since Round 91.1 (radius 16) it is 99 × 59 nodes on 12345/0 (the seed check: below). The footprint was **90 × 43 nodes** (the beach's back at u −68 to the pool's wall at 21;
the pool and the beach about as wide) on every layout of the seed check (92 to 95 by 47 to 53
since Round 91 SHAPE's natural walls: the pool's far wall at u 24 to 27), against the
design's 82 × 42 drawn for COMPACT's lattice (the beach 21 deep instead of 14: a channel
cavern needs a narrowest radius of 10 for its pool, trench and crossing). PACK's growth
places it in its first step, while the last floor holds only the lava's course: its beach
at a free port of a cavern of the course (`altar_hall`, at a channel's distance), the
hall running on along that port, so it never had to shrink. The growth stores the beach's
circle, the corridor's box, a circle of `REACH + R − 2` (48; 45 at radius 13) round P over the
floor's rows and one of `ABOVE_R` (R + 22: 38) over the floor above's (its walking cells lie 25
rows or more over the plateau's: 23 across is enough there), so no cavern or way of anything
else comes within 34 of a plateau cell; on the floor above that leaves a hole of about 40
round P. The beach's port toward the corridor is closed; on the last floor its two side
ports are tried first (four caverns each), so one or two more ways than the lava's channel
arrive at the beach (over 40 layouts: 3 ways in 22 of them, 2 in 13, 1 in 5). The path is
a calm zone like the arrival hall's (`N.arena_zone`, `layout.calm.arena`): no pack within
its notice and one of it, no worm within 25, no mini-boss within 21, and a statue gallery
(a Latchstone's perch) keeps its statues 25 from it (the growth's `calm_ok`).

**Its walls and vault** (Round 91 SHAPE, the user's ruling of 2026-12-01 after the joint test:
the walls and the vault like the caverns', no rocks in the lava, the plateau's rim as it is;
`N.HALL.ROUGH`, `raster.lua` `arena_geo`, once per shape). Per column of the footprint its top
air row: the pool's outline at the lava's surface varies by direction as a cavern's does (the
two noises on a circle round P that `R.dome_column` uses), 23.5 to 29 from P and at least 26
toward the landing (the column and the landing stay well inside; 20.5 to 26 and 23 at radius
13); each corridor wall 9 to 13 from the axis by two noises along it, its least rising by 0.34 a
node over the corridor's last 14 nodes (`flare_from`, `flare_slope`, Round 91.1: the plateau's
far rim, 16 across, stays in sight from the beach's return point where the pool is still
narrow; at 9 two sight lines of 12345/0 met the wall). The roof is a dome over the plateau
(16.5 to 19 over y at P, 12.5 to 14.5 at 20.5, 24 toward the landing) that falls straight past it to the wall's top
at the outline (2 to 6 over y; the corridor's crown 11 to 13 falling by the square to 2 to 5 at
its walls): the walls rise from the lava and lean in. A bump of up to 1.5 rows by position and
ledges of two rows (a step noise) make the vault uneven, never over 21 rows over y (16 in the
corridor). Teeth hang over the lava only, one at most in each 4 × 4 cell at a place of its own
(three to eight rows at the tip, two less a node out), never lower than y + 6 (over every sight
line from the beach and along the path, eyes at y + 1.5 to y + 3.5) and never within two nodes
of the hall's own cells or the column. Over the own cells and the column the roof is never
under the design's (`POOL_TOP` 16 at P to `POOL_WALL` 10 at `POOL`, 24, the corridor's 10 in its middle:
today's whatever its noise); on the seed check's 40 layouts no column needed raising to it.
Every column is air from its floor or the lava up to its top, one run, so no ledge, tooth or
wall foot is a cell anyone stands on (`proofs.lua` arena *ways* and *reach* read the footprint
through `R.arena_inside`, as the writer draws it). The corridor's mouth: the beach's roof over its
last four columns before the path (`N.HALL.MOUTH`) rises toward the corridor's, 2.5 rows lower a
node back, air over the beach's own air only (its floor untouched), so the beach opens into the
hall instead of a slot five rows high at its outline's edge. LAVA's height grid over `altar.box` is
the same as before: a floor under every own cell, none anywhere else (a column of the box that
was rock and is lake now read its roof at the box's top before, whose feet cell lies outside the
box, and reads none now; the other way round, a lake column that a leaning wall or a tooth now
roofs reads that roof at the box's top where it read none before. No flow reaches either: only
the spread reads the height, the furrow, a flow's start and the fills ask for a feet cell, which
both kinds lack, and no such column lies beside an own cell). The mouth's carve relies on the
altar's beach never getting stalagmites (`layout.lua`, `not s.altar`): a stalagmite in a mouth
column would leave a stub the hall's check does not scan. Checked on the nodes by
`tools/r91_shape/hall_check.lua` in the lane's fixture and in the seed check over 40 layouts
(`tools/r90_size/check.lua`): the outline's spread, the teeth, no walking cell in or beside the
hall's columns but its own, the headroom, the sight lines from the beach's return point to every
plateau cell and along the path, LAVA's grid.

**Light.** The hall is lit by its lake (light 13), the altar's node where it gives light, and
since Round 91 PLACES glowing rock in its walls and vault (above, HALL's review M2; never its
path or shelves) and the plateau's 17 glowing floor nodes (13 before Round 91.1); the beach's walls and roof glow as
any channel cavern's (no floor node). The plateau's feet cells on 12345/0 (`tools/r91_places`,
`R.light` at `GLOW_LIGHT` 8): before the floor nodes the crown read 0, the middle ring 0 to 5
(2.6 on the mean), the rim 4 to 9, 186 cells under 3; with them every cell 3 or more, the crown 3
to 7 (4.8 on the mean, its middle 7), the middle ring 3 to 7 (4.4), the rim unchanged; the
same on 1/1 and 987654321/7 (the engine's census on 12345: the centre 7, the middle ring 5,
the rim 8). Round 91.1's plateau of radius 16 with the 13 moved out left 56 cells under 3 (the
middle ring's axes, the crown's diagonals); with four more on the middle ring's axes every cell
reads 3 or more: the rim 3 to 9 (7.0 on the mean), the middle ring 3 to 7 (4.2), the crown 3 to
7 (4.4) (`tools/r911_yoke_hall`, 12345/0 and 987654321/7 alike, `R.light` without the altar's
node). Before them (Round 91 HALL, `tools/r91_hall/dump.lua`) the path's feet cells
read light 6 to 9, the rim up to 9, the middle ring about 4 and the crown 0: the lake's
light does not reach the plateau's middle, and the altar's node (light 9) lights only its
own corner of the rim.

**Cost.** Offline (LuaJIT, 12345/0, `tools/r91_hall/gen_cost.lua`, a chunk as `mapgen.lua`
writes it, write and light): the hall's 2 chunks 43 ms each against the round lake's 4 at 30;
every fifth chunk of the level 27.6 ms against 26.9. The hall's proofs add about 0.2 s to
an attempt's; the seed check over 40 layouts: 40 built, 39 at the first attempt (38 before),
the proofs' median 7.5 s (7.4), the payload 1.07 MB (1.04: the hall's shape's cells and the
encounter's data). In the engine (seed 12345, `tools/r90_gen/run.sh`, before on the base):
the first start 6.9 s against 5.7 (each its own layout of 12345/0), the census of 41
chunks 0 nodes and 0 light wrong; a real client's capture (`tools/r91_hall/capture.sh`): the
hall's box, 84,132 nodes, as the generator writes it. The plan-view page of three layouts is
`tools/r91_hall/index.html`. Since Round 91 SHAPE's natural walls (12345/0, the same tool, both
runs beside other lanes' runs): the hall's 2 chunks 55.7 ms against 40.9 on the base, every
fifth chunk 29.1 against 27.3; the arena's shape writes 47,266 to 50,859 nodes a layout (median
49,101; 1,415 to 1,611 of them lava) against 38,655 to 38,828 (1,193 lava) over the 40 layouts.
The engine's census on two seeds (`tools/r91_shape/capture.sh`): the hall's box, 162,657 nodes,
and a Bone Bridge's, 31,941, as the generator writes them (0 differ).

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
but the arrival hall holds a creature**, proofs.lua `occupied`; the hall holds none, nor
does the altar's long hall, Yokehorn's: Round 91 HALL):
`packs` (`id`, `site`, `type`, `pos` on the cavern's floor, `leash` box, `place`, `notice`
radius, `size`: members, `N.PACK_SIZES` 2 to 5, mean 3.1; `spot`), `bosses` (the mini-boss
sites, `bosses` per floor: one or two, each in a small cavern with no lava and no drop,
not beside the hall, the farthest worm fields first, two on one floor at least
`BOSS_APART` (100) nodes apart; her 9 x 9 ground a hard relief zone, proved level and dry
with four free rows (`nest`); `pos`, `leash`, `place`, `spot`; a floor whose place of
interest a mini-boss holds has one fewer, below), `pois` (the places of interest, Round 91
PLACES, below: their records, each with its own creatures, which replace its cavern's
arrangement), `gas` (`pos`, `radius` over the sulphur grottos; a Sulphur Geysers' are its
vents', each with `poi`, `phase` and `period`), `lurks` (worms: `pos`, `leash`,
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
| the altar's hall | none (Round 91 HALL: Yokehorn's; before it one or two worms on its lake's shore) | |
| a place of interest | its own creatures (Round 91 PLACES, below: `pois[i].creatures`) | the place's spots |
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
Cradleback's 20; `layout.calm`), and so does **the altar's path** (Round 91 HALL,
`N.arena_zone`, its path's and shelves' feet rows, `layout.calm.arena`: the same distances;
the far worm's search turns away from the nearer zone). A place of interest stands at its
cavern's centre, so it takes only a cavern whose centre is ground (no lava's pool, no drop's hole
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
| `altar` | the altar's long hall, the encounter's data for ALTAR and BOSS (Round 91 HALL; a copy of `layout.arena` since Round 91 PLACES, so a consumer that changes it changes no layout; `N.arena_data`; nil when `ready` is false). Positions are node positions; a cell is a feet cell (its floor node one below). `site` (the beach's site id, also `layout.altar`); `axis` `{x, z}` from the beach toward the plateau; `centre` the plateau's centre column, `y` the rim's feet row (y below); `radius` 16, `middle` 11.5, `crown` 6.5, `pool` 24 (the design's radius; the lake's natural outline runs 23.5 to 29 from P; 13, 9.5, 5.5, 21 and 20.5 to 26 before Round 91.1), `pool_hi` 29 (that outline's bound, `N.HALL.POOL_HI`: the altar's arena reaches it and a margin), `reach` 34; `node` the altar's cell (u 14 on the rim, feet row y; its eight neighbours level full floor; the generator writes the altar's node in it, Round 91 PLACES), `facing` `{x, z}` toward the beach; `beach` the return point (a walking cell of the beach at u −55 on the axis (−52 before Round 91.1), level 0: where a joiner on the plateau or the path during a fight is moved); `plateau` its 796 feet cells (y, y + 1, y + 2 by terrace; the altar's own cell is not among them since Round 91 PLACES); `glow` the 17 of them whose floor node glows (a glowing floor hurts a player standing on it; Round 91 PLACES); `path` its 104 feet cells (34 rows three wide from the beach and the two beside the plateau's edge cell), at y; `shelves` the twelve ways out of the lava, each `{kind = "path" \| "plateau", deg (the plateau's: 45 .. 315), cells (feet cells at y, y − 1, y − 2), out}`, `out` its cell in the lava's row where one climbs out (feet y − 2); `bailiffs` the indices in `shelves` of the two the Bailiffs climb out of (90 and 270 degrees); `landing` its 19 feet cells (y .. y − 2, 0 degrees); `column` the 90 cells of the summoning's column (u 21 .. 23, v −1 .. 1, rows y − 2 .. y + 7, air over the pool); `box` `{min, max}` LAVA's session box (`grug_nether.demonic_lava` `open`, `read_heights`): every cell above, rows y − 3 (the lava's row, so the height scan finds no floor over the lake) to y + 7. Over the box `read_heights` gives each of the hall's cells its floor and the lake none (the fixture runs LAVA's own scan on the generator's nodes); a column of rock in the box (outside the hall's footprint) reads its roof at the box's top as a floor, which no flow climbs to |
| `hall.portal` | ENTRY's gate in the hall, `{x, y, z, axis, side}` as `grug_nether_portal` rules.lua reads a gate: `x, y, z` the foot cell (the veil's bottom-centre, in the feet row, the floor one below), `axis` the direction the gate's plane runs in (`"z"`), `side` the way its front faces along the other axis (`-1`: toward −x). The gate's back is to the hall's wall, its front toward the hall; `hall.arrival` is exactly the second cell straight in front of the foot cell (rules.lua `FRONT` = 2), so a trip arrives where it did. Proved per layout (`proofs.lua` `portal`): the gate's 5 × 4 × 1 cells are air inside the hall's box, the floor under its five columns is a full node, the two cells before it (and one each side of them) are level floor with three rows of air, and with the gate standing the 2 × 3 body walks from the arrival to every way out of the hall. The ground there is a relief keep zone, so it stays level. The generator leaves the gate's cells and the waystone's cell air: `grug_nether_portal` writes both at runtime, the first time the game takes a player into the band (a trip down, a respawn in the hall through grug_home's teleport, a join in the band, the hall's waystone); a raw `set_pos` into the band (an admin's or a test probe's teleport) passes none of those and must call `grug_nether_portal.ensure_hall_portal()` (Round 91 SHAPE, the user's finding 7) |
| `hall.waystone` | ENTRY's waystone in the hall, `{x, y, z}`: the feet cell of a one-node stone (up to two high) on level full floor, with level walking cells (three rows of air) on its four sides, a few nodes from the arrival (within 6, in front of the gate where the channels leave room, else beside the arrival), never the arrival, the gate's or its front cells or beside the gate, clear of the pool and its ways out and of every channel's lanes (`layout.lua` `N.waystone_spot`). Its ground is a relief keep zone (radius 2.5). Proved with the portal: the spot and its four neighbours as described, and with the gate and the stone standing the body walks from the arrival to every way out of the hall |
| `site(id)`, `site_at(pos)` | a site's record; the site whose space holds `pos` |
| `floor(k)` | floor k's walk grid, built at first use, read tile by tile (80 columns and a margin of 6; tiles no shape meets are skipped): about 0.6 s and some 120 MB allocated per floor of size B offline (one box over the whole floor took 1.3 s and 600 MB), so a caller builds the grids it needs once after the start (in `core.after`, outside any step's hot path), never inside a mob's step |
| `walk_at(pos)` | the walk grid holding the feet cell `pos`, and its index in it |
| `links()` | the stairwells' and descents' walker's ways (built at first use) |
| `expected(emin, emax, data, param2, wmin, wmax)` | the generator's nodes as content ids |

**What the cast reads** (Round 91 CAST, `grug_mobs` `nether_places.lua` and
`nether_cast.lua`; a generator lane keeps these fields or says so): from `placements`,
`bosses` (`id`, `site`, `pos`), `packs` (`id`, `site`, `pos`, `size`, `notice`), `lurks`
(`site`, `pos`), `pois` (`site`, `id`, and `creatures` once PLACES writes it); `site(id)`
(`type`, `x`, `y`, `z`, `k`); `layout.sites` (`id`, `type`, `x`, `y`, `z`);
`layout.shapes`' `box` shapes of kind `brimstone` and their first owner (an ordinary
statue gallery's 2 × 2 statues, beside which two Latchstones perch; a Gargoyle Cathedral has
none, its statues are its own); `layout.calm.zone`;
`walk_at` and its grids. **A place of interest's `creatures`** (the POI design's record,
written by PLACES since Round 91, below) replaces its cavern's packs and worms: `packs` and `lurks` in the
shapes above, and `families`, a list of one entry per creature, `{family = "latchstone"
| "bankbreaker" | "stillvoice", pos = {x, y, z}, facing = {x, z}}`: `pos` its feet cell
(a walking cell; a statue's living Latchstone in the first air cell over its plinth, the
statue node's own cell), `facing` an optional horizontal direction it faces at rest (a
cathedral's statues toward the aisle). What the generator must provide for them: each
spot a walking cell with three rows clear (four over a Bankbreaker's, his raised wrist),
at least 17 nodes from the hall's calm zone (feet to feet, `N.calm_dist`: the
Latchstone notices a player 16 nodes off, the others act within a pack's `notice`), a
Stillvoice's spot with dry walking ground round it (her draw follows the floor and ends
half a node before a hole, lava, water or a step of two), and no Bankbreaker where his
4-node gust could throw a player off a lethal edge (the chasms' bridges and galleries).

## The places of interest

Round 91 PLACES (round91-plan.md §2.2 and §2.6, the POI design
[round91-places-design.md](../planning/round91-places-design.md); `layout.lua` `N.PLACE`,
`plan_places`, `realize`, `bridge`, the forms `N.PLACE_FORMS`; `raster.lua` `writers.poi`,
`writers.bone`, `R.PLACE_KINDS`; `proofs.lua` `P.places`; the nodes `grug_nether`
`place_nodes.lua`, the game logic `places.lua`). `pois` (4) a floor, 32 a layout: **Sulphur
Geysers, Counting House, Gargoyle Cathedral, Hall of Voices, Bone Bridge, Fallen Camp, Worm
Nest** four each and **four Ember Waystones**, one on every second floor (2, 4, 6, 8; the
user's answer 2 of 2026-12-01). The kinds are dealt to the floors by their bands (the
cathedral and the Hall of Voices from floor 2, the camp floors 1 to 5, the Bone Bridge on a
floor with chasms below, one counting house on the first two floors) and, floor by floor,
the scarcest first, each finds a cavern of its type (geysers: a sulphur grotto; counting
house, voices: a plain; cathedral: a statue gallery; bridge: a gallery over a chasm, the one
with the most ways first; camp: a plain, a worm field or a chasm; nest: a worm field;
waystone: a plain or a worm field) that is not the hall or beside it, not a mini-boss's nest,
not a cavern the lava runs through, has no drop's hole, is not beside a place of its kind and,
for a waystone on the last floor, lies three caverns or more from the altar's beach. Where no
cavern of a floor fits, another kind takes the slot (`layout.place_fallbacks`: `{floor,
wanted, took}`).

**Laid out in the cavern's own axes:** u along `axis` (a cardinal direction, the head away from
the cavern's ways where it can be) toward the place's head, v across it. A form (three a kind,
the waystone one) is dealt in turn over the layout, never one form twice on a floor, and laid
out for the cavern it gets: its spots within the narrowest radius less 2 (PACK's plains,
grottos and worm fields are mostly of narrowest radius 7, so the design's footprints shrink
to some 11 nodes across, larger forms where the cavern allows). Its ground is held by **hard
relief zones** at fixed levels (a level floor, a dais or a ledge a level up, two terraces, a
pit a level down), joined to the cavern's hard zones before the ways' mouths take their levels
(`plan_relief`), its tilt taken away; every column of the cavern must keep a level under them
(`hard_ok`: two zones a level apart three nodes or more apart), so every node and spot of the
place has a known level. The cells a place writes keep clear of its ways' mouths (a capsule of
2.5 round each way's core lanes from rmin − 3 out; decor that may go leaves, an interactable
or a creature that would stand there refuses the form, and the next axis or form is tried).
A counter wall from outline to outline (the strongroom) refuses the axis when one of its
cells within the cavern's reach less one lies in such a capsule or a capsule's start lies
beyond the wall's near side (fix round 1, the generator's review M1: a side way ran along
the wall and opened the vault round it); `spots.gap` names the gap's cells and the proofs'
*vault* holds the rest. It also refuses the axis when the place's box (its cells, the wall
inside the reach) would come within a node of another cavern's circle whose rows it meets
(`validate`'s own rule, Round 91 SHAPE: else the layout's attempt fails). **One strongroom a
layout** (Round 91 SHAPE, the user's finding 4 of 2026-12-01, the coordinator's default): until
one stands, a counting house tries the strongroom first in every cavern of its floor (the
counter's rule unchanged); once one stands, the others deal the forms in turn as before, so a
second stays as rare as the form was. The kinds whose idea needs room (voices, geysers, nest, waystone)
take a floor's largest fitting cavern first (its narrowest radius), a Bone Bridge the gallery
with the most ways (a spur, one way, only where its floor has no crossing gallery left).

**Its glowing floor** (fix round 1, the user's word of 2026-12-01): up to `N.FLOOR_GLOW.place`
(4) glowing floor nodes a place (kind `glow`, the floor node of its cell, in the place's
cells and `spots.glow` the feet cells over them, a light source of the band's glow level in
`R.light` where it stands as glowing rock), two beside each key spot (an interactable's front
cell; the centre too in a cathedral, a camp and a nest; where those give fewer than two, the
centre and four points round it), two or three nodes off it, so that the key spot reads
about light 5; each on a cell of the place with nothing on it and a player always able to
step round it (`N.way_round`), never beside another, never on an interactable's node or front
cell, the counter's line, a refuge, an audit's, a vent's, a sac's or a creature's spot, a
statue, the mini-boss's room or a way's mouth (a keep capsule), and none within a node of a
stairwell's box, a connector's line or a bridge's box (`build_shapes` drops those). A Bone
Bridge has none (its deck and islet are where one must stand).

| Kind | Forms | What it writes | Spots and creatures |
|---|---|---|---|
| Sulphur Geysers | lanes (rows of vents six apart, a wave toward the bloom), ring (four or five round the bloom, alternate ones in turn), terraces (two terraces a level apart) | vent stones in the floor (`vent`), the bloom (`bloom`) | `bloom` (front), `vents` (`phase`, `radius` 2), `refuges` (walking cells clear of every cloud and its reach), `period` 6 to 10 s; a Wickling pack in a refuge; the grotto's two clouds replaced by the vents' |
| Counting House | office (a counter with a gap, desks), ledger hall (the strongbox on a dais a level up), strongroom (a counter wall to the outline with one gap two wide) | desks with coin heaps, the counter, the strongbox | `box` (front), `audit` (2 walking cells behind the counter); a Wickling pack, a Stillvoice on the dais, a Bankbreaker before the gap |
| Gargoyle Cathedral | nave (two rows along the aisle), crossing (four arms facing in), chapter ring (a ring facing the lectern) | plinths (a full node nobody steps up onto), statues and broken statues (MODEL's static meshes in the first air cell over the plinth), the lectern | `lectern` (front), `statues` (each its cell over the plinth and facing), `living` (2 to 4 of them, spread: their Latchstones' cells, left air), `order` (along the axis); the Latchstones (`families`) |
| Hall of Voices | colonnade (a pool along the axis with a causeway, buttresses both sides), rotunda (a ring pool round the stone's island), choir (a row a level up over a pool at the head) | poison water one node deep in the floor's row (its bank a way out everywhere), buttresses (brimstone floor to roof), the speaking stone | `stone` (front); two to four Stillvoices behind the buttresses |
| Bone Bridge | straight, dogleg, star, spur (its gallery's spans: two in a line, at an angle, three or four, one) | the gallery's deck in bone and two rows of rails and ribs round every deck cell over the chasm, its outer corners included (`writers.bone`, from the spans' and the islet's own nodes), each rail cell the piece its row's neighbours ask for (Round 91 WIRE, below) | `islet` (the platform, `r`), `deck` (a line per span); a Bankbreaker on the islet, a Latchstone at its edge toward one or two spans |
| Fallen Camp | barricade (a ring of crates with a three-cell break on each side along the axis), ledge (the camp a level up, a crate and a torn fly on the lower approach), scattered (crates about, a Stillvoice at the banner) | crates, the supply pack, bedrolls, a cold fire ring, a banner of no faction, a torn shelter fly, a spilled cookpot: the art's plans (Round 91 WIRE, `tools/r91_art/HANDOVER.md` "Placement sketches", the plans' x the form's u, their z its v, each piece's facedir there), every piece but the pack and the hearth optional where a way's mouth needs the room; the pack's front cell, the creatures' spots and the air over the banner free | `stash` (front); a Wickling pack |
| Worm Nest | pit (a pit a level down, vents on a ring), wall (vents in two rows along one wall), field (vents scattered) | vents where a worm lies buried and where a ripe sac's worm rises, on the cavern's plain floor (no node of their own: the user's re-test of 2026-12-02, Round 91 VENT, "normal blocks that do not stand out"; the Sulphur Geysers keep their vent stones), up to `N.NEST.vents` 9 (a risen worm needs a free one; grug_mobs' cap is 9 worms a nest), `N.NEST.apart2` 5 apart (squared), at least `N.NEST_VENTS` 7; never under a sac (the user's word of 2026-12-01, Round 91 WIRE: a sac stands on the cavern's own floor) | `vents`, `sacs` (walking cells): the sacs (Round 91 NEST, the user: "raise the number of sacs ... at most a little"; the coordinator's default) on the place's rim, the ring of cells F − 1 to F from its centre, by angle: of those that may hold one (a walking cell of the place, not a vent's, out of every way's mouth and the mini-boss's room) `N.NEST.sacs` 8 (F ≥ 7) or 7, spread (the first by the seed, each next the free cell farthest from those taken); fewer than `sacs_min` 6 free, or a cell within `N.NEST.reach` 4 of every sac, refuses the form; two or three worms rooted at vents (`lurks`), a pack in the largest |
| Ember Waystone | stone ring (six standing stones round a low dais, level ground in the smallest caverns) | standing stones two high, the Ember Waystone itself (`ember_stone`, `grug_nether:ember_waystone`, by its writer id as the altar's node, air while it is not registered; a light source of its node's level, `R.light`) | `stone` (the waystone's spot: level full floor, walking cells on its four sides, the stone in it with two rows of air over it); a Bankbreaker or a Wickling pack |

**The record** (`placements.pois[i]`): `kind`, `form`, `id` (`"poi_<site>"`, stable within a
layout: the per-character takes key it with the Nether record), `site`, `floor`, `pos` (the
main interactable's front cell; a nest its centre or first sac, a bridge its islet's
centre), `axis` `{x, z}`, `size` `{along, across}`, `seed`, `spots` (above; every
interactable `{x, y, z, front = {x, y, z}, facing}`), `creatures` (`packs` `{pos, notice, size,
leash, place}`, `lurks` `{pos, leash, place}`, `families` `{family, pos, facing, leash,
place}`, in the shapes CAST reads), and where a mini-boss holds it `boss` and `spots.boss`.
**A mini-boss's place** (the user's Q6): once a layout each of the Lintel Wardens
(`lintel_wardens`, a cathedral: an 8 × 8 room at the head, 5 rows), the Widow of Echoes
(`widow_of_echoes`, a Hall of Voices: 7 × 7, 4 rows), the Plumb Collector (`plumb_collector`, a
Bone Bridge: its islet grown to radius `N.ISLET_HOLD` 6, a 9 × 9 room, 5 rows) and the
Cradleback (`cradleback`, a nest's field form: 9 × 9 at its centre, 4 rows), on a floor that has
an ordinary mini-boss site, which it replaces (the floor's ordinary site nearest it, and only
where every other one of the floor keeps `BOSS_APART` 100 from it: fix round 1, the review's
L1; that floor's `bosses` one fewer): `boss` the family, `spots.boss` `{x, y, z, size, rows,
facing, x1, x2, z1, z2}` (the room's square in world columns), its room proved, out of the
calm zones' mini-boss reach (21) and of the altar's hall's (proofs `calm` and `arena`). The cast reads those two
fields and places the mini-boss (Round 91 MINIBOSS, grug_mobs `nether_cast.lua`
`C.held_place`; the place's own creatures stay). **A held place is not in
`placements.bosses`:** the cast places its mini-boss from the record (before Round 91
MINIBOSS about four mini-boss sites a layout stood empty). **The Hall of Voices' boon**
(grug_nether place_boons.lua `P.silenced`) counts the Widow of Echoes where she holds the hall
(the cast's place kind `widow`) beside its Stillvoices. **The Plumb Collector's stand** (the coordinator's ruling
of fix round 1, the generator's review M2: build it if small, else say what MINIBOSS can do):
not built. His room is the islet only: a level disc of radius `ISLET_HOLD` 6 at the gallery's
height (its 9 × 9 square, 5 rows of air, proved), the spans leaving it level to radius
`ISLET_HOLD` + 2 and sagging past it, the chasm open on every other side. There is no upper
gallery, no stand three rows over a landing and no landing cell: every walking cell within
reach of the islet lies at the islet's own row (the deck), so his weight's fixed 2.89-node drop
from a stand cannot land on walking ground anywhere on the place. MINIBOSS can: fight on the
islet's 9 × 9 floor (`spots.boss` centre, `size` 9, `rows` 5), use the spans as approaches
(railed, no lethal fall: proofs `bridge`), drop the weight from his own height onto the islet
(a fall of zero rows). Built so (Round 91 MINIBOSS): he rises on his wings over the marked
cell by as much of the model's 2.89 nodes as the rows of air over his spot allow (seven rows
and more give all of it: the three seeds' islets have seven at their middle, the engine's
islet on seed 12345 too; under five rows he would lift 1.75 and the weight's tip would end
about 1.1 nodes under the floor at the drop's beat), so the weight's tip reaches the marked
cell on the islet. It cannot: raise him onto a stand, or land the 2.89-node drop on walking
ground three rows below; that needs a stand cut into the chasm's wall over the islet, a
follow-up generator lane (the user is told).

**Deviations from the design** (fix round 1, the generator's review L3: the design's measures
the built forms do not meet; most of PACK's plains, grottos and worm fields have narrowest
radius 7, so F = rmin − 2 = 5; counts over 40 layout-only builds, before → after fix round 1):
- *The Ember Waystone's dais* is never built: every waystone stands in an F = 5 cavern (160 of
  160 before and after); the dais form needs F ≥ 6 and in the larger caverns it fails the
  relief's `hard_ok` or its guard's spot lies in a way's mouth. Level ground with the ring.
- *Stillvoices and their buttresses:* the rotunda now needs F ≥ 7, its buttresses at radius 4.5
  just outside the pool, the Stillvoices at radius 6 on their rays (a buttress between each
  and the pool; 54 rotundas before, all at F 5 to 6 with the Stillvoices inside the ring, 15
  after); the colonnade's stand right behind a buttress (u ±3 at F < 7, ±4 above); the Hall of
  Voices takes the largest plain (F ≥ 7 in 79 of 158 before, 120 of 158 after).
- *Vents under the design's minimum* (geysers 4 to 9, nests 5 to 9) are refused (`N.GEYSER_VENTS`
  4, `N.NEST_VENTS` 5): geysers under 4 vents 102 of 160 before, 0 after (the terraces form,
  two vents, no longer fits); nests under 5 vents 90 of 160 before, 0 after. The nest's pit
  and wall forms are rare for it (pit 0 → 1, wall 80 → 7 of 160; the field 152). Since Round 91
  NEST (`N.NEST_VENTS` 7, the wall's two rows; 40 layout-only builds, their first attempts, 161 nests; the seed check's accepted layouts above
  differ in two): field 104 (38 of
  them the Cradleback's), wall 56, pit 1; vents 9 in 136 nests, 8 in 14, 7 in 11; sacs 8 in 108
  nests, 7 in 53 (three to five before); from one cell at most 2 to 6 sacs within 4 nodes, 3 or 4
  in most.
- *Not built:* alcoves, ember niches and lava basins (the design's set dressing), the Plumb
  Collector's stand (above).
- *Bone Bridges as spurs:* a spur gallery (one way, a dead-end pier) is no crossing; galleries
  that cross are taken first, and a spur remains only where its floor has none left: 56 of 158
  before, 57 of 159 after (in 10 layouts every spur's floor had no free crossing gallery).
- *The strongroom* refuses an axis whose counter wall a way's mouth meets (M1): 79 of 161
  counting houses before, 30 after (office 66 → 113); 18 of 40 layouts had none (layout-only
  builds). Since Round 91 SHAPE one a layout is tried first (above): over the 40 layouts of the seed
  check every one holds one (21 one, 19 two or more), 59 of 159 counting houses (office 91,
  ledger hall 9): the first forced, the others at the form's old rate.

**Writers.** `poi`: the place's cells (x, y, z, kind, param2; every level known) and its fills
(a counter wall from outline to outline, each cell on the cavern's floor where the outline
holds the column); its buttresses `box` shapes of brimstone floor to roof; `bone` (owners the
gallery and its chasm, taken as the chasm's circle by the checks): the top node of every
column the gallery's spans and islet write becomes bone where it is level, and every column
round it (its eight neighbours: a deck's outer corners too, Round 91 SHAPE, the user's finding 5)
that lies open over the chasm (the chasm's outline at the deck's row) takes a rail (a rib every
fourth) two rows high over the deck's feet. **The rail's pieces** (Round 91 WIRE, the art's
meshes, `grug_nether` place_nodes.lua; `raster.lua` `R.rail_piece`, the handover's table): each
rail cell's mask is the rail cells beside it in its own row (north +z 1, east +x 2, south −z 4,
west −x 8, every row of a sagging column on its own), and the table gives its piece and facedir
(`R.RAIL_TABLE`: a post alone, an end, a straight, a corner, a tee, a cross), so each arm of the
piece meets the next piece's at their shared face; a corner is the outer turn where the column
between its arms is deck (the spans' and the islet's footprint), else the inner; a rib column
whose top row is a straight takes the blade (`rib_tip`) there and the bowed rib on each straight
row under it, turned away from the deck. Over the 40 layouts' first attempts (`tools/r91_wire`):
158 bridges, 22,887 rail cells, every mask but the cross met (a cross needs two runs crossing in
one row; the table's every mask is the fixture's own case), none unmatched; 2,479 columns of
three rows or more where a deck sags. The collision and
the selection of every piece a full cell, so nobody slips between rail cells. The nodes (`R.PLACE_KINDS`): a vent
stone and the bone deck are full nodes one walks on; a plinth a full node one stands on but
never steps up onto (`walk.lua` `Wk.PLINTH`: its top a walking cell, no player move rises onto
it); bedrolls, banners, coin heaps, the fire ring, the torn fly and the cookpot are passed through
(air to a walker);
every other node is in the way (`Wk.DECOR`: no walking cell in or on it); all but the full
nodes pass light. An unregistered node is written as air (`R.place_ids`).

The seed check (`tools/r90_size/check.lua`) reports per layout the counts per kind and form, the
places a mini-boss holds and the slots another kind took (`poi_kinds`, `poi_forms`, `poi_held`,
`poi_fallbacks`); the plan-view page of each kind's forms on real layouts is
`tools/r91_places/index.html`.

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
cheap, about 0.15 s): every cavern but the hall and the altar's hall holds a pack, a worm or the mini-boss whose
`pos` is a walking cell on the nodes (a creature in rock, a statue, liquid or a hole holds
nothing and fails it), every place of interest's `pos` is a walking cell, the hall and
the altar's hall hold none; **nest** (with it, PACK): every mini-boss stands on level dry ground of 9 x 9 round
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
walking cell per column of a floor; every link has a way; and the gas reach. **The altar's
long hall** (Round 91 HALL, `P.arena`, on its region and one reaching 34 round its
plateau): *arena*, every plateau cell a walking cell at its terrace's level with 12 rows of
air over the crown, the path 34 rows three wide at 0 with the lava two below beside it
(but at its shelves), the altar's cell and its eight neighbours level full floor with three
rows of air, the landing's and the shelves' cells walking cells and each shelf's way out in
the lava's row, the column's cells air, the beach's return point a walking cell, every rise
in the hall a stair, the body from the return point over the path to the altar; *reach*,
every other walking cell at least `reach` (34) from every plateau cell feet to feet in
three dimensions (the floor above included); *ways*, no walking cell in the hall's lava
footprint but its own (every way in arrives at the beach); *creatures*, none in the hall,
none within its reach of a plateau, path or shelf cell (a pack its notice and one, a worm
25, a mini-boss 21), no statue (a Latchstone's perch) within 25 of them; *exits*, every
lava surface cell of the hall within 12 of a way out, and from every way out the strict
walker reaches the crown; *mouths* (Round 91 PLACES, HALL's review L1), from the beach's
return point the strict walker reaches every way into the beach six nodes in; the altar's cell
holds its node with two rows of air over it; every cell of `glow` is a plateau cell over glowing
rock, none on the path, a shelf, the landing, the column's footprint, the beach's return point
or the altar's cell or beside it. About 0.2 s an attempt. **The places of
interest** (Round 91 PLACES, `P.places`): every interactable stands at its spot and its front
cell is a walking cell, an Ember Waystone's spot is level full floor holding the stone with
two rows of air over it and walking cells round it; the 2 × 3 body walks from every way of the place's cavern to every front cell; a living
statue's cell is a walking cell over its plinth with three rows clear, a dead one holds its
statue; geysers' vents are walking cells, no two of their clouds linked (a chain never runs
between them), every refuge, front cell and the pack clear of every cloud and `GAS_REACH`; a
nest's vents and sacs and the audit's spots walking cells; no water of a place's pool flows and
every surface cell lies within 12 of a way out; no walking cell of a Bone Bridge's deck has a
neighbour open over its chasm without ground within `FALL` (3) rows; a mini-boss's room is level
dry ground of its size with its rows free; (fix round 1, the generator's review L2: CAST's
contract) each family's spot is a walking cell with `P.FAMILY_ROWS` rows of air (three, four
over a Bankbreaker's raised wrist; `N.FAMILY_ROWS` the same), a Stillvoice's four sides dry (no
water or lava a row below, level or above); (review M1) *vault*: from every way of a counting
house's cavern the walker (`P.walk_set`) reaches the strongbox's front cell, and with the
counter's gap closed (`spots.gap`) from none. A place's creatures are proved with every
other's (occupied, calm, leash, the altar's hall's creatures; a nest's vents at a worm's reach
from the calm zones; a held mini-boss's room's spot at the mini-boss's reach, 21, from the calm
zones and from the altar's plateau and path), not by the pack rule. A walker steps up onto a node only from a fully
low side (`walk.lua` `step_ok`). `main.lua` runs them at load for a layout not
proved before (5 to 6 s offline over PACK's seed check, median 7.4 s since GEN2, most
layouts at their first attempt; COMPACT step 2: 13 to 64 s; size B before COMPACT: 18 to 31 s); a later start finds `nether_proved` with the
layout's digest and skips them (median 7.8 s since Round 91 PLACES); `tools/r90_gen/portable_test.lua` runs
them over several world seeds and records and shows each one fails a broken
layout (for the exits: lakes and pools without their shelves, channels without their
niches; the leash: boxes stopping a row under the site's height; the occupied proof: a
cavern emptied, a worm in the hall, a cavern's creatures sunk into its rock; the waystone:
in the hall's wall, on the gate's front cell; the calm proof: a worm by the hall's doorways;
the nest: a mini-boss lifted a row; the altar's hall's, `tools/r91_hall/portable_test.lua`:
a walking cell 29 across or 28 rows over the plateau, a ledge into the corridor, the hall
without its shelves, a path two wide, a block beside the altar's cell, a low roof over the
crown, a worm and a statue by the path, a worm in the hall). `main.lua` `PROOF_VERSION` is 16
since a Worm Nest's vents lie on its plain floor (Round 91 VENT: no vent stone; the proofs read
them as before); 15: the Worm Nest's sacs and vents (Round 91 NEST: seven or eight sacs on its
rim, up to nine vents; the proofs read them as before); 14: the places' art (Round 91 WIRE: the camp's pieces, the rail's pieces, no vent under a sac;
the proofs read them as before); 13: the altar's hall's natural footprint (Round 91 SHAPE: *ways*
and *reach* over it; v12 to v16 were never shipped); 12: the places of interest (Round 91 PLACES, its fix round 1's families
and vault proofs with it); 11: the altar's long hall, Round 91 HALL; 10: a large statue
gallery's guard, GEN2; 9: a poison lake's exits judge only its own water, PACK fix round 1;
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

**A changed generator needs a Nether reset** ([upgrade contract §6.2](upgrade-contract.md#62-the-world-part)); such a change raises `N.SCHEMA`, which enters the digest and so the proof cache. The fixture pins what the generator writes (`tools/r90_gen/output_pin.txt`: a checksum of every node of the shipped level for seed 12345, record 0, and of its placements, beside the SCHEMA; one line per architecture, keyed by LuaJIT's `jit.arch`, since Round 91.1: the same seed builds another level on arm64 than on x64, each machine pins its own and a server proves the level it builds); no stored number is a signed zero (`layout.lua` `nz`: LuaJIT on arm64 holds a −0 as a double or an integer depending on the run, so its text, "-0" or "0", varied; it keyed the altar's and a place's decor param2 and entered the digests) and every digest's text writes a zero as "0" (Round 91.1): a change of the output under the same SCHEMA fails it, so a release cannot change the band without the bump. The pin's nodes tell the
glowing rock from brimstone (GEN2). The layout is a function of the
code as well as the seed and the record: a release that changes what any file
here produces for an existing record leaves seams between the band already
generated and the new layout, so it declares a Nether reset (like a world
generation change a map reset). A start whose stored `nether_layout` has the
current record with another digest reports it (`[GRUG-SEVERE]`, key
`nether:changed`, at every start until a Nether reset) and plays on.
