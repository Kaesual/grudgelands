# World Design

Decided spec (2026-08-05/06; continent redesign 2026-08-06; named-zone
redesign 2026-08-10; R6 camp quantity 2026-08-29), with later approved
playtest revisions folded into the relevant sections. The current surface is
the WP40 named-zone map. WP13 delivered the structure roster (Round 20 roster
art, Round 36 decor pass; `settlements.md` "Round 20 authored regional
places"); the binding macro-map is in `world_zones.md`, the PvP rules in
[pvp.md](pvp.md).
Planned travel, housing and depth mechanics below remain approved scope, not a
claim that their work packages are complete.

## 0. Canonical names

Decided 2026-08-06 (rename from the placeholder faction names;
Battlegrounds macro-region name 2026-08-27). These names are canonical for
docs, code and content — do not reintroduce the old ones.

| Thing | Display name | Internal id |
|-------|--------------|-------------|
| Southern faction | **The Accord** | `accord` |
| Northern faction | **The Throng** | `throng` |
| Southern continent (Accord homeland) | **Elandor** | `elandor` * |
| Northern continent (Throng homeland) | **Kragmar** | `kragmar` * |
| Shared macro region | **Battlegrounds** | `holy_grounds` ** |

\* These are canonical continent identities. Territory and zone membership
come from the authored zone authority, never merely the sign of z.

\** `holy_grounds` is a legacy internal token. The Battlegrounds have no
special geometry or rights (Round 22, `world_zones.md` §7.1); it survives
only as the macro-region key of the four Battlegrounds zones, whose territory
token is `contested_land`. It is not a player-facing name and implies no
terrain protection.

- In running prose the factions take the article: *the Accord*, *the
  Throng*; the full form "The Accord" is for titles and UI labels.
- Continent names are **independent of the faction names** — Elandor and
  Kragmar are places, and stay correct even if a faction is driven off
  its homeland in later story content.
- **Naming philosophy**: the faction names are *semantic* — an Accord is
  a pact between unlike peoples, a Throng is a mass that moves as one.
  The continent names are *phonetic* — melodic, vowel-rich Elandor in
  the south versus harsh, consonantal Kragmar in the north, so the map
  sounds like its cultures before a player reads a single quest.
- **Phase 3 (localization) note**: the German display names are "das
  Bündnis" (The Accord) and "die Meute" (The Throng); continent names
  stay untranslated. Docs remain English — this is recorded here only so
  the translation layer has a canonical source.

## 1. Geography: two continents and named zones

**Kragmar remains north and Elandor remains south.** They are distinct faction
continents joined along the continuous four-zone Battlegrounds land band. The
Wyrmglass Crown and Stormscale Summit are separate offshore dragon islands
beyond its western and eastern ends and have no land-neighbor edges. Ocean
separates the remaining coast. The old mandatory open-water strait, three-loop
contact model and exact geometric mirroring are retired.

The target surface map is a stable set of named zones. Hub position, level
range, PvP status, biome palette and strategic landmarks are fixed by the
layout; the world seed varies terrain, content and the natural course of coast
and zone borders, never the hubs, anchors or macro silhouette. Zones border
each other naturally, and neighbors follow from those borders. Both faction
sides have equivalent progression and content budgets but deliberately
different shapes and zone identities. Full contract: `world_zones.md` §1.

Each mainland has a memorable three-lobed progression silhouette. Three outer
cultural peninsulas hold the start/home spines and are separated by two long
bays; they join at a continuous capital-and-heartland belt, then broaden into
a three-sector frontier at the Battlegrounds. Elandor and Kragmar share that
high-level composition but use separately authored coarse land shapes, never
mirrored coast geometry. A multi-scale warp gives the coast coves and
headlands and gives zone borders a natural course; nothing straight or
rectangular remains, including the Battlegrounds. The bays stay outside the
capital envelopes.

The fixed hubs, coarse land shapes and warped power ownership in
`world_zones.md` §7 are the sole horizontal authority. Each 512×512 capital
envelope is guaranteed to its capital zone; its wider terrain blend may cross
a zone border and is not an ownership constraint. Gameplay neighbors are the
geometric land neighbors; roads are an overlay and never define them
(`world_zones.md` §9).

### Difficulty layout: outer starts to high-level front

Surface progression moves from the outer side of each continent toward the
faction front:

| World layer | Level | Role |
|-------------|-------|------|
| Outer race starting zones | 1–10 | safe spawn settlements, one per race |
| Home zones | 11–20 | safe early questing; roads toward the capitals |
| Central heartland | 21–30 | safe capital approaches and middle progression |
| Frontier and Battlegrounds | 31–40 / 41–50 / 51–60 | contested war infrastructure and dangerous wildlife |
| Offshore dragon islands | 60 | contested apex mining and world-boss destinations |
| Capital zones | 20–30 | safe hubs; the capital city has no hostile ambient spawns, the rest of the zone carries a 20–30 spawn recipe ([spawn_regions.md](spawn_regions.md)); level-60 guards and important NPCs |

No level-1–30 zone is contested. Every level-31–40 frontier zone and every
higher ordinary zone is contested ground, which flags every player for PvP
([pvp.md](pvp.md)). The four
Battlegrounds zones provide the continuous mainland faction contact; both
level-60 dragon zones are offshore islands without land-neighbor edges.
Named zones and an authored within-zone gradient replace radial distance as
the surface input to `mob_level_at`. The depth floor remains unchanged and
can still overtake the local surface level underground.

Physical height is a separate field with variation at every scale: mountain
ranges with ridges and valleys, hills, gentle lowlands and occasional cliffs.
Each land zone has a character preset (wetland/delta, lowland, rolling hills,
plateau, highland or mountain) that blends softly into its neighbors, with
mild race accents, and one or two strong landmark features. Terrain is
calmer around starts and capitals, and capital ground sits well below the
region's clouds. Roads, civic envelopes and structures apply their own
grading afterward. Full contract: `world_zones.md` §7.6.

Every capital sits centrally in its own city zone with four cardinal gates.
Toward the outer side lies a level-11–20 neighbor, laterally along the capital
axis medium-level heartland, and toward the faction front high-level
territory. Roads connect capitals, starts and villages and reach into each
contested frontier zone; they follow the terrain, branch at T or Y junctions
and need not reach the Battlegrounds (`world_zones.md` §9). Capital defense is
the one fixed guard rule: its guards and important NPCs are level 60.

### Day/night and exterior visibility

One complete world day lasts **20 real minutes**. The shared phase boundary is
04:30/19:30 engine time: the day phase, including dawn and dusk, lasts **15
minutes**, and the night phase lasts **5 minutes**. The clock advances at 60x
during the day phase and 108x during the night phase; changing phase changes
speed without jumping the current world time.

At low natural sunlight the player lighting owner raises the sunlight ratio to
a moderate **0.30 floor**. This improves outdoor night travel while preserving
the absence of sunlight in enclosed caves. Cave Draught night vision composes
through the same owner at **0.45** and never makes a naturally brighter time of
day darker. Dawn and dusk keep the engine's smooth light curve above the active
floor. These values are game rules, not new user settings.

## 2. Destructibility

Rationale: free digging/building would break guard gating (tunneling),
elite mobs (pillar cheese) and territory borders. One territorial rule:

- **R1 — Own faction territory**: digging and building is allowed except in an
  active Claim Stone claim without the claim's permission (R5), a bounded
  hard-protected world-content volume, a protected road corridor or a
  protected POI box (R1b).
  Hard-protected content is limited to complete capital cities (inside the
  wall line, the wall or planted edge and a treeless band beyond it,
  `world_zones.md` §12),
  complete starting settlements (the start town, Round 22 D78: the full
  128×128 build envelope plus a treeless band of 12 nodes round it with rounded
  corners, `world_zones.md` §12; spawn, waypoint, graveyard and service
  platforms all lie inside it), essential service/quest/waypoint/graveyard platforms, and small
  functional NPC anchors. Outside the road corridors
  and POI boxes below, village, outpost and camp shells, ruins, tents, fences
  and battlefield dressing are generated once and may be changed under their
  zone's terrain rule. A start settlement needs no runtime pit or flood
  detection: by construction (`world_zones.md` §7) the 152-node start town
  lies in its zone, no natural river or lake comes within about 300 nodes
  (Dawnmere's pond and Sunscar's waterholes are authored civic water), and
  only gentle start grading applies, so an
  enclosed or flooded start cannot generate.
  - **Shape of a hard-protected world volume** (Round 24 ruling 30): its
    authored x/z footprint is exact and protection runs upward without limit
    and downward through its **placement height − 80** inclusive (the one
    constant `source.protection_depth_below_placement`; 100 until Round 49).
    The depth is the name-tag hide distance 30 (`combat_stats.md` §6) plus
    the deepest place a player stands in a town below its placement height
    (34: a river or lake bed inside a capital's city, measured over the
    quick seed fleet; start towns at most 3) plus a margin, so a town's
    ground cannot be dug through from inside and no name tag under a town
    shows inside it (Round 49, ruling 6 of the
    [native-first plan](../planning/mapgen-native-plan.md)). The
    placement height is the final surface y at the footprint's centre column:
    the anchor for a capital's protected city or a start town, the anchor's
    fitted surface for an outpost or bandit-camp functional column. Below that floor the position follows the
    ordinary rules of its column — the zone's territory rule down to y = −500,
    the universal contested deep rule from y = −501 — and mapgen treats it
    like any other ground (ores, gems, rock layers, nests). Each
    hard-protected footprint contains
    only the functional/core structure plus its explicitly authored apron; a
    structure type does not gain a blanket ten-node surround merely from its
    name.
  - **Indirect mutation fails closed** (decided 2026-08-13): hard-protected
    volumes are guarded against indirect mutation. Explosions, fire, liquid
    flow — including downhill flow originating outside the footprint —
    falling nodes, terrain-changing mobs, machines and scripted effects cannot
    alter protected state; inside hard-protected world content no player
    permission exists, so every such path is suppressed or the affected nodes
    are restored. Guarded air that water flowed into is restored as an
    invisible, air-like water barrier whose own flood callback refuses the
    next flow, so the flow is not retried every liquid tick (Round 37). The
    world writer reads the barrier as air (group `grug_air`): the guard also
    leaves it in the top or bottom layer of a chunk not generated yet, which
    the neighbouring chunk wrote, and that chunk's generation fills or keeps
    it like air (Round 41; as foreign content it stopped the production
    server).
    Grass spreading onto dirt and moss on cobble stop in towns, capitals,
    landmarks, villages, camps, POI cores and on roads (Round 37). There is
    no rollback system: protected volumes need none,
    and destruction of the mutable layer deliberately persists.
  - **World-content registry**: every hard-protected non-capital anchor
    registers a stable id and final x/z extent rather than hard-coding a zone.
    The registry separately stores the mapgen grading envelopes of ordinary
    roads and structures; those envelopes are not mutation protection (road
    and POI protection use the corridors and boxes below). Terrain-derived
    placement heights are immutable mapgen output,
    but no first generated chunk owns the decision. Terrain fitting adapts to
    every anchor position (fixed, or placed per world by its rules,
    `world_zones.md` §8.5); WP13 may not invent a replacement position. The
    construction self-check (`world_zones.md` §7.1) confirms that every fixed
    anchor lies in its own zone and on land, the placement rules do the same
    for a placed one, so no POI anchor disappears silently.
- **R1b — Roads and POIs are protected** (Round 25 rulings 15–17,
  2026-09-29), in every territory and for every player:
  - **Roads**, their bridges and future waypoints. Sideways the corridor is
    the road's own half width plus 1 node of terrain on each side (Round 28
    ruling 1; Round 25 had 3): `primary` roads are 7 wide, so 9 nodes are
    protected; `secondary` 5 → 7; `trail` 3 → 5. Vertically it covers ±5
    nodes around the road surface. The vegetation claim exclusion (the road,
    its side slopes and 2 nodes beyond the edge: 11 / 9 / 7 nodes) stays
    strictly wider, so no plant that nobody may harvest grows on protected
    road ground, at mapgen or by renewal. The check
    is analytic — the distance to the planned centreline segment — and each
    segment is registered in the existing 128-node candidate grid of the
    zone authority's protection index; nothing is rasterised.
  - **POIs, villages and camps**: horizontally their building core
    (`world_zones.md` §7.5), vertically from 10 nodes below the placement
    height up to 10 nodes above the highest node the POI template places.
    These boxes live in the same grid. Hard-protected functional anchors
    keep their own R1 volume.
  - **Claim Stone claims** hold no road: since Round 85 a map chunk with a
    column of a road corridor is no claim ground (`housing.md` §2 rule 3,
    §9). World protection wins over claim permissions everywhere, for the
    claim owner too. A claim keeps 16 nodes from every POI, village and
    camp core box (`housing.md` §2, §9; Round 25 ruling 27).
  - **Water stays out** of these corridors and boxes (Round 81 ruling 3):
    water poured beside them does not flow in; the water guard refuses the
    flow and restores flooded air as the water barrier, as in R1's
    hard-protected volumes. Only a flood is set back there: water that lay
    on a road or in a core before 0.81.0 drains away and does not come back.
    Planned river and canal flow still passes, and water inside a claim off
    these corridors flows as before.
  - **Future fire and explosions** spare these corridors and boxes as well as
    the hard-protected content of R1 (user decision 2026-09-29,
    [WP audit](../planning/wp-audit-2026-09-29.md#user-decisions-2026-09-29)
    E7). Nothing in the game damages terrain today; the guard is deferred work
    (WP46). The two deliberate exceptions are **the rift's crack** (§4b,
    Round 36): written once per world inside its clash site's own POI box and
    recorded, never by players and never anywhere else; and **settlement NPCs
    opening and closing doors** on their walks (Round 42 ruling 15;
    [settlements.md](settlements.md) "Doors"): a door's open or shut state
    only, never a locked door.
- **R2 — Peaceful enemy territory**: in level-1–30 land, an enemy faction may
  not dig or place any node, including torches and ladders. Items remain
  usable. At y = -501 and below the universal contested deep rule overrides
  land-side faction ownership, down to the Nether's border chunk. **Gathering exception** (Round 88 ruling 6):
  the enemy faction may dig (and right-click pick) a gathering source there:
  every node of the group `grug_gathering_source` (the herbs, spices and
  found food of the gathering catalogue, the wild cooking and alchemy
  sources) and the apple and the ripe blueberry bush (the catalogue's reused
  food sources; `grug_gathering/territory.lua`), and, for consistency (the
  user, 2026-11-27), the small ground plants: grass, dry and jungle grass,
  ferns, marram grass, the flowers and alpine plants, lichen, moss carpet,
  cattails, land reeds and the dry shrub (attached to the ground with the
  group `flora` or `grug_decor_plant`, their variants, and those four by
  name). Trees, logs, leaves (the decoration leaves too), corals, water and
  hanging plants, saplings, ores, stone and soil stay refused, and so does
  every placement: a grass or flower cell takes no placement, since the
  exception answers for such a plant only while its own dig or punch runs. It holds only where the home's own faction may change the
  place: roads, bridges, settlement and POI cores, towns, landmarks, guild
  rooms and protected water keep refusing with their own hint, and a claim
  refuses as before (`housing.md` §6).
- **R2b — Contested land and Battlegrounds**: every ordinary level-31–60
  frontier or dragon-island zone has no construction owner; both factions may
  dig and place subject to tools and explicit protected envelopes (R1, R1b).
  The four
  Battlegrounds zones follow the same shared edit rule at every y, remain
  claim-excluded and follow the Round 14 contested-mainland flight rule. Dragon
  channel water 24 nodes or more off the coast is immutable at every y. A cultural `race_region` never grants
  terrain rights (`world_zones.md` §§8.3/11).
- **R3 — Water columns**: classification is analytic in x/z and does not
  change when players fill or drain nodes. Every authored lake, river, marsh
  channel, cenote and the landward part of each bay mask remains planned water
  in its named zone. Each bay ends at its mouth, an organic cut near warped
  z = -3000 on Elandor and z = +3000 on Kragmar. Beyond the land lies the
  coastal belt (`coastal_shelf`), 250-350 nodes wide, which belongs to the
  zone on land and inherits its faction/PvP terrain rights; the open sea
  (`deep_ocean`) lies beyond it, immutable at every y (Round 51,
  `world_zones.md` §7.4; the one exception is the marked nodes of a running
  Expedition, "Deep ocean" in §2b). The organic dragon channels override the belt and
  belong to their island. Bay, belt and channel water 24 nodes or more off
  the coast is protected: immutable at every y like the open sea; nearer,
  the shore follows its zone's rule. The open sea and the dragon channels
  remain non-flyable, while planned zone water and (since Round 74) the
  coastal belt inherit their zone's flight rule (`mounts.md` §4.1).
  Claims exist only in the eligible home zones (`housing.md` §2). Their
  planned water may lie in a claim unless it is protected (a bay's shore
  strip of the belt counts as the bay's, Round 57); the belt is
  excluded although it belongs to a zone, and the ocean has no zone (Round 25
  ruling 23). The islands hold no claims.
- **R4 — Natural minerals do not regrow** (revised 2026-09-20): ores and mineral resources do
  **not** respawn. A mined-out vein is gone, everywhere, for good. The
  world does not run dry because **depth supplies without bound** (R6,
  §4c, `combat_stats.md` §3) — the price of a material is paid in danger
  and travel, never in waiting for a timer. Renewable ore would have
  capped every material's value at its respawn interval and turned mining
  into a rotation instead of an expedition. Wild plants instead follow the
  habitat-driven renewal in [farming.md](farming.md); no ore or gem joins
  that plant exception. **The one mineral exception is salt** (Round 48,
  user ruling 2026-10-14): Rock Salt and Salt Crust regrow in the wild like
  the resource plants, at their unchanged initial density, and Salt Crust
  also comes from a crafted salt pan ([farming.md](farming.md) "The salt
  pan"). **Expedition ore is the exception outside the open world** (Round 71,
  user ruling 2026-11-07): the marked ore and gem nodes of an
  [Expedition](expeditions.md#11-ore) are renewable through that Expedition's
  reset only. A new run writes them anew in a box beyond the map; no timer
  brings anything back, and no lockout applies, so the price stays danger and
  travel. Everywhere else renewable ores are removed entirely, mining camps and the apex camps
  included (user decision 2026-09-29,
  [WP audit](../planning/wp-audit-2026-09-29.md#user-decisions-2026-09-29) E5).
- **R5 — Active Claim Stones**: a fuelled Claim Stone provides the only
  player-owned protection (§5, `housing.md`). Inside its column of one map
  chunk (80 × 80) from y = −100 upward, only the owner and players on its permission list may
  act: "Interact" allows use only (doors, trapdoors, gates, chests, furnaces,
  stations), "Everything" adds digging and building. Every world, faction and
  R1b rule is evaluated
  first and wins over any claim permission. A claim never reaches below
  y = −100, so never the contested deep layer. When its fuel runs out the
  claim protects nothing and the ordinary territory rule applies again.
- **R6 — Tier rock and resource harvesting** (Round 24, 2026-09-29; details
  in `items_crafting.md` §3.0.4): six tier rocks keep the band boundaries at
  **−100 / −300 / −500 / −700 / −1000 / bedrock**, and the rock's tier, not
  the target y, decides which pick digs it. Every dig resolves two questions:
  1. territory/protection: may this player change this position;
  2. pick tier: is the wielded pick at least the tier of the target rock or
     resource.

  | Tier | Canonical metal/pick | Band | Tier rock |
  |---|---|---|---|
  | T1 | Bronze | y ≥ −100 | `default:stone` |
  | T2 | Iron | −101…−300 | `grug_materials:t2_stone` |
  | T3 | Steel | −301…−500 | `grug_materials:t3_stone` |
  | T4 | Silversteel | −501…−700 | `grug_materials:t4_stone` |
  | T5 | Embersteel | −701…−1000 | `grug_materials:t5_stone` |
  | T6 | Abyssal Steel | below −1000 | `grug_materials:t6_stone` |

  Wood and Stone starter picks are T1 picks. All six rocks display as "Stone",
  drop ordinary cobble and are gated by engine node `level` against pick
  `maxlevel`, so a too-weak pick cannot dig them at all; a higher pick digs
  lower rock faster. Cave walls show the local rock. Loose ground (dirt, sand,
  gravel, clay, snow, mud, mesa clay, ash ground) has no gate: hand, skill hand,
  shovel and pick dig it, a shovel fastest. Decorative Slate, Basalt and
  Granite are any-pick building rock that drops itself.

  The exact political split follows those boundaries: **y = −500 is the last
  node of faction home territory; y = −501, the first T4 node, is the first
  universally contested deep node** (Round 31; it was −701). T4 occupies
  y = −501..−700, T5 y = −701..−1000 and T6 y = −1001..−4992 (the material
  rows reach the map floor as generator data, but the Nether's band replaces
  them below). On every non-ocean land column, both factions may dig and
  place at y = −501 and below, even beneath a road or active claim, down to
  y = −4992. **The Nether** (Round 90), from the border chunk's top
  (y = −4993) down, is immutable for everyone: nobody digs or places there
  but a torch, and nothing else alters it (`grug_core.is_protected`,
  `grug_core.world_alterable`). Hard-protected capitals, start towns
  and functional anchors end 80 nodes below their placement height (§2 R1,
  Round 24 ruling 30), well above this boundary. Deep ocean and protected
  water (Round 51) remain full-column exceptions.

  Natural resources need the pick of the layer where they first appear, at any
  depth: T1 digs Copper, Tin, Coal, Iron, Quartz and Citrine; T2 Gold,
  Anthracite and Jade; T3 Silver and Garnet; T4 Emberglass and Sapphire; T5 Abyssal Crystal
  and Ruby; T6 Diamond. Each gem occurs in the rock of its own tier and,
  thinner, one and two tiers deeper, everywhere (`items_crafting.md` §3.0.1). A weaker pick cannot dig the ore at all
  (the former under-tier shatter path is retired). Crafted storage/building
  blocks are never natural resources: any real pick recovers them where
  territory allows, and they always drop themselves.

Implementation: one central `core.is_protected` override in `grug_core`
(faction + position check, including the R1b road corridors and POI boxes);
`grug_housing` adds the claim check (`housing.md` §6).

**Protection hints** (`items_crafting.md` §3.0.4): a refused edit names the
protecting layer, e.g. "Town – protected", "Landmark – protected", "Road –
protected", "Village – protected" (and similar for other POI kinds), "<home
name> – protected" with the house icon for an active claim, or the territory
("Accord home territory – protected").

## 2b. Ocean zones & deep-sea danger

Water type is an authored x/z classification, not a test of the node currently
occupying a position (`world_zones.md` §7):

- **Planned zone water:** the landward parts of bays, lakes, rivers, marsh
  channels, cenotes and other authored water inside a named zone remain part
  of their named zone. River water columns use non-renewable, range-two
  `default:river_water_source` / `default:river_water_flowing`; oceans, bays,
  lakes and other surface water use `default:water_source`. The owning logical
  biome or an explicit landmark changes bed, shore, depth and decorations
  within that material rule. Step transitions between river reaches (falls,
  rapids) are defined by Round 22 Phase 5; WP40 does not author
  falling-liquid columns. Planned
  water inherits the zone's terrain, PvP and flight rules and can never become
  deep ocean. For Claim Stones it counts as ground of its zone
  (`housing.md` §2). Bay water past a bay's organic mouth belongs to the
  belt or the open sea below. Bay water 24 nodes or more off the coast is
  protected (immutable at every y, Round 51).
- **Coastal belt** (`coastal_shelf`; Round 51, it was an 80-node shelf):
  the exterior water from the coast out to an organic edge 250-350 nodes off
  it (`world_zones.md` §7.4). It belongs to the zone on land: its level,
  faction and PvP rule. Its shore, nearer than 24 nodes to the coast, is
  editable under that zone's terrain policy; farther out it is protected,
  immutable at every y. Coral, kelp and wild-source coverage follow
  `world_zones.md`'s Round 10 rules; further coastal materials and shore
  wildlife retain their own content scope. Although it belongs to a zone, it
  is never claim ground (Round 25 ruling 23). It has no guard level; its
  mob level at the surface is its zone's (Round 51), below it the zone's or
  the depth level, whichever is higher.
- **Deep ocean (the open sea):** every ocean column beyond the belt and past
  the bays' mouths, immutable at every y. This remains the
  deliberately deadly open sea patrolled by the Kraken, a level-70
  elite (no drops or XP). It has no ordinary surface, guard or mob-level result: the
  Kraken is a hand-set fixed entity outside those resolvers. Boat acquisition,
  summoning, movement and damage are decided in [boats.md](boats.md);
  what this world-geometry rule owns is the pursuit contract below.
  **Expedition slots** (Round 71): the 100 boxes of the
  [Expeditions](expeditions.md#6-slots-and-preparation) lie in this class, far
  beyond the map and below the seabed. The immutability holds there too, with
  one exception: a node its template marks may be dug, while the run is
  running, by a player who belongs to it. No natural mob spawns over the slot
  field plus 320 nodes on every side, at any y, the Kraken included, so no
  random mob's nametag shows through an Expedition's wall.
- **Dragon channels:** organic shallow straits between the mainland and the
  two offshore islands, 9-11 nodes deep (Round 51). They belong to their
  island's zone (level 60, no PvP rule); their water 24 nodes or more off the
  coast is protected like the open sea. They are required boat routes and
  carry no Kraken at all. Their warning and
  hard-flight bands come from the same 2D distance field. Each channel carries
  two boat approaches, one northern and one southern, joining its
  Battlegrounds endpoint to two inward-shore island beaches at fixed landing
  points, each with a wooden pier ([boats.md](boats.md) §7.1). Both are
  usable by both factions; their north/south orientation only roughly
  equalizes travel from Kragmar and Elandor. They have no guard level.

**Kraken pursuit** (travel plan ruling 7, user 2026-10-02; supersedes
the residual-allowance model decided 2026-08-13). The deep sea is dangerous
because of what the Kraken does, not because water damages a boat:

- The Kraken **spawns only in `deep_ocean`**. Neither the coastal shelf,
  nor planned zone water, nor a dragon channel ever spawns one, nor the
  spawn-free field round the Expedition slots.
- **It swims 10 nodes/s while it stands in a deep-ocean column and 5 nodes/s
  everywhere else**, with a view range of 40. Ten is above the improved
  boat's 8, and any hit ejects a boat's rider into the water (`boats.md` §6),
  so a Kraken that sees a boat in deep ocean catches it and ends the trip.
- **The leash is simple:** the Kraken ignores the generic leash and soft
  de-aggro, and once a second it checks its own position; outside deep ocean
  it drops its target and holds position. Shelf water, planned zone water and
  the dragon channels are therefore never pursued into beyond the deep-ocean
  edge, and a dragon channel is safe passage for that reason alone; no
  separate channel exception is needed.

The `open_sea_at` adapter is true only for `deep_ocean`; it is false for
planned zone water, shelf and dragon channel (`world_zones.md` §13.3).

## 2c. PvP geography and the flag

Peaceful and contested status belongs to the named surface zone. No level
1–30 surface zone is contested; every ordinary level-31–60 frontier,
Battlegrounds and dragon-island zone is contested. Independently of the surface
zone, every non-ocean land column at **y = −501 and below** (depth tier T4) is
contested down to the Nether's border chunk, and the Nether below it is
contested under every column; T1–T3 under peaceful land stay peaceful. Deep
ocean and the dragon channels are neither (above the Nether).

Two enemy players can harm each other only while **both are flagged**
(Round 31, WP41). Contested ground and enemy territory flag a player by
location; the "Flag me for PvP" button and PvP contact flag for 60 s; only
own peaceful land clears the location flag; death clears every flag. No
attack, heal or area effect changes anyone's flag, and an unflagged enemy is
no valid target. Rules, numbers, interface and the PvP fortresses and camps:
[pvp.md](pvp.md) (its §1 is the geography).

## 3. Capitals

There are **three race capitals per continent**, one per race and six total.
Each sits in its own central named city zone and is protected
(indestructible) per the POI rule of §2 — its planned city: everything inside
the wall line, the wall or palisade with its
gatehouses and turrets, and a band at least 12 nodes beyond the edge's outermost
structure (21 nodes from the wall line, 12–18 beyond gatehouses, turrets and
wall faces) that carries no trees, so players see where the protection ends;
beyond the edge's reach (9 nodes from the wall line) a seeded share of its
columns grows the zone's one-node ground cover, rising from a third to all
toward its outer edge (Round 22, D76; Round 36 W3; `world_zones.md` §12). It runs upward without limit and downward through the
capital anchor's placement height − 80 (Round 24 ruling 30, Round 49); below that the
capital zone's ordinary territory rule applies, and the contested deep rule
from y = −501.

- A capital is a safe civic hub: its city has **no hostile ambient
  spawns** (protected spawn surface, `biomes_mobs.md` §4.2). The rest of the
  capital zone carries a 20–30 spawn recipe with night zombies and bandits, a
  camp and a named leader, like every other zone (Round 28;
  [zone_mobs.md](zone_mobs.md)).
- All six capitals are walled (Round 23 ruling 2026-09-28, which walled
  Lethariel and Kezamba as well; `settlements.md`).
- Its guards and important faction NPCs are level 60; the killable race king
  is the explicit level-70 elite exception and is protected by two level-60
  elite royal guards (`world_zones.md` §12).
- Its center has four cardinal gates facing level 11–20 home territory,
  medium-level heartland and the high-level contested front; roads reach it
  through them (`world_zones.md` §§3, 9).
- New characters use their race's outer level-1–10 starting settlement.
  Respawns follow the home (innkeeper or Claim Stone); the starting settlement
  is the default. See [home travel](home_travel.md).
- Every race has its own king in its own capital: **six kings total**. Housing
  instead comes from the Housing Steward, a service NPC in every capital who
  hands out the Claim Stone from level 20 (§5); no king grants land or
  housing.
- Capitals hold class POIs, traders, quest givers, job trainers and a major
  waypoint. **There is no class trainer** (user ruling 4 of 2026-09-16,
  `skill_trees.md` §5, `progression.md` §2): new skills come only from the
  talent tree, and the respec is bought in the talent UI, not from an NPC.
  Profession trainers and public stations occupy themed outer-district premises.
  A separate Riding Trainer sells the four riding steps in each capital's shared-design
  outer stable (`mounts.md` §1); profession trainers do not teach Riding. No capital is a superior faction-wide
  administrative seat in the MVP; shared faction services use the same
  service definition in all three faction capitals.
- Race flair comes from architecture and NPCs (per-race wood/build sets,
  `biomes_mobs.md` §5; elven capital = treehouses). Mechanical race perks hang
  on individual vendors (§7).

### Capital services and encounters

The capital watch remains level 60 and still uses its guard banner; the six
WP13 cities stand around it since 2026-09-16 (`settlements.md`, "Capitals in
the world"). The king/royal-guard binding, reset, death and group-respawn
rules are implemented by the six level-70 king entities and their two
level-60 royal guards per capital. They consume the authored `king` and royal
guard sockets; the king alone owns reset, death and group-respawn authority as
specified in `world_zones.md` §12. A king is a fight for four players, with
three times an elite's HP (§4b, Round 73). A king holds his seat (Round 41): he never
wanders, stands on his throne socket facing its authored direction and walks
back to it after a fight or a reset; his guards follow him there. Since
Round 58 (the user's ruling of 2026-10-22) his throne guards hold posts beside
him: each its own socket, three nodes from the seat and so within the follow
distance (5 m), facing its authored way, with no random walk; they follow him
only while he is further than that and walk back to their posts after.

## 4. Outposts & patrols

Military outposts, road forts and war-front anchors are reserved by named
zones. They watch roads and frontiers and make the zone's strategic role
visible:

- Roles: guard spawner/anchor, quest hub, protector of resource-rich
  mining sites (e.g. a dwarven
  mining camp — resource site + conflict point in one). Such a site is
  **world content, not a purchasable claim**: it is guarded, never owned,
  and anyone permitted by the zone rule who fights past the garrison may mine
  it. Minerals never regrow there either (§2 R4); wild plants follow the
  separate [farming.md](farming.md) rules. Its small functional anchor is
  indestructible; its ordinary walls, tents and dressing remain mutable under
  the local terrain policy. The six mining camps exist as Round 20 POI art
  (WP13).
- The T3 positional guard base is `nil` in every exterior class, including
  editable shelf, where no guard post may exist. It is exactly level 60 inside
  a capital's protected city (§3) only inside its protected volume (from the
  capital anchor's placement height − 80 upward, Round 24 ruling 30).
  Below that floor and everywhere else on non-exterior columns it is
  `min(70, max(20, surface_level_at(pos)))`. WP13 may later raise that non-nil
  generic base outside the shallow capital hard volume, capped at 70, but may
  never lower it; exterior nil remains nil. Ordinary and royal capital guards
  inside the shallow hard volume remain exactly 60. The fixed level-70 king is
  separate from both resolvers.
  A guard at level ≥ 60 is automatically an elite (scale/tint/telegraph,
  `combat_stats.md` §3). A Round 31 PvP garrison sets level and tier at
  placement instead: fortress guards level 60 elite, a Battlegrounds camp's
  guards a level of the camp's three-level band and never elite, its captain
  no elite either but a named leader at the band's top: 1.15× size and 1.5×
  the HP of his level, like the start zones' leaders (`grug_mobs.LEADER`;
  `grug_mobs/pvp_garrison.lua`).
- Each named zone reserves its required outposts, patrols and special camps
  explicitly (the authored anchor roster, `world_zones.md` §8); where they
  stand is decided per world by the placement rules (`world_zones.md` §8.5).
- **Ordinary guards attack enemy players and monsters, never arbitrary NPCs**
  (`attack_npcs = false`). Dedicated war-front soldiers are the scoped
  exception: their authored encounter anchors may target the opposing
  war-front population, hostile players and dangerous local creatures.
  **The veto belongs to the non-combatant, not to the attacker** (decided
  2026-09-15, revising the universal rule of the same day): monsters and guards
  may each initiate against the other and either may lose, while **villagers,
  elders and vendors are never a target for anything** — they cancel every
  punch, so a fight with one can never end. Guard versus guard stays off across
  factions. A new civilian family declares itself non-combatant
  (`grug_mobs.noncombatant`); nothing narrows an attacker's `attack_npcs` on its
  behalf.
- **PvP fortresses and camps** (Round 31, pvp-plan rulings 17–22): one
  fortress per faction in its middle 31–40 zone, on the Battlegrounds half
  beside the middle road, which keeps its own course, with a trail from the
  gate (Ashenward Bastion, Bannerbreak Warhold) and, in each of the four
  Battlegrounds zones, one lower and one higher camp per faction, 16 camps.
  Positions, spacing (at least 120 nodes between PvP POIs) and protection
  (the blueprint plus a 10-node margin): `world_zones.md` §16. Each fortress
  has a waystone (§6). A camp holds 4 (lower) or 5 (higher) guards of its
  race and band and its named captain, a leader of the band's top level, not
  an elite; a fortress 12 level-60 elite guards and its General's group.
- War-front squads (WP42, after V1; no war-unit runtime exists) are to use
  fixed population caps, place-bound respawn slots and fixed clash points.
  Their fights are ambient life only and do not capture a zone or move the
  faction boundary (`world_zones.md` §5, §16).
- **Rare patrol mobs**: some areas have hard-to-kill rare mobs with
  limited/low spawn rates and special loot — a deliberate incentive for
  cross-faction raids (loot details: items/crafting design).

### 4a. NPC binding & respawn slots (decided 2026-08-07)

Every stationary NPC population (outpost guards, capital watch, bandit/
mirefolk camps, later miners, king bodyguards, …) follows ONE model:

- **Place-bound NPCs** are bound to their anchor (guard banner, mine,
  platform): after losing aggro they **evade home** —
  untouchable, running at 1.5× run speed, normal again on arrival;
  a blocked run finds its way round on a short local search and falls
  back to a teleport snap after ~40 s (combat_stats.md §4 carries the
  full evade rule) — and while idle
  they **roam only a small radius around it** — **20 nodes**,
  horizontal, enforced as a gentle steer home once a second while the
  NPC is idle. The patroller role is the one designed exception.
- **Character-bound NPCs** (later escort NPCs) are bound to a character instead
  of a place: they follow their
  character wherever it goes while it lives. When the character dies
  they become **unbound** (roam free where they stand); when the
  character respawns, the old bodyguards **despawn** and it comes back
  with a fresh set. (Spec now; implementation lands with the King/raid
  WP.)
- **Royal guards are the decided exception:** the living king is authoritative,
  both guards always path toward it, its evade/teleport relocates the group,
  and its death makes survivors retreat/despawn. The entire three-NPC encounter
  returns together after the persistent 15-minute respawn; a guard killed
  outside a reset or the king's death returns on its own after the same
  15 minutes (Round 37, `world_zones.md` §12). A PvP fortress's General
  and his two bodyguards (Round 31) are the same encounter on the same rules.
- **Fixed walks** (Round 42, [round 42 plan](../planning/round42-plan.md)
  rulings 5, 10, 11, 17 and 25): a patrol to its next waypoint (also a named
  rare's), a post guard, a king or a General back to his post or seat, a
  royal guard or bodyguard to an idle leader, the evade run and the rift
  boss's way home walk straight at a goal that stays put, a nudge once a
  second. mobs_redo's random stop of a walking mob does not apply while our
  nudges walk it (for 1.5 s after each nudge: these fixed walks, the
  settlement routes and the villagers' amble, also the roam cap's and the
  wander leash's walk home); free wandering keeps it. A walker that wants to
  move but moved less than **30 %** of its speed over **1 s** is stuck —
  also one mobs_redo holds in front of a blocking (walkable) node named
  fence, gate or wall (a wall torch or a wall sign no longer holds it) or at
  a drop of 1.5 (town walls and gates are where guards stand). A stuck
  walker asks the engine's pathfinder for a short local path (the same bounded search,
  checks and smoothing as a fight's, `combat_stats.md` §4 "Navigation"; at
  most one search every **5 s**) to its goal, or to a point 10 then 16
  nodes toward a goal further than 32 nodes, and follows it to its end,
  steered every step; more than **2 nodes** off the path it searches again.
  The evade searches a point **6 nodes** toward home (within 2 of its
  height) instead, and walks back along its own trail of the chase first
  (Round 74; `combat_stats.md` §4 "The way home"). Failed searches in a row feed the later stages: a patrol
  takes its next waypoint after **3**, and the second waypoint in a row it
  cannot reach is snapped to while no player is within 48 nodes (skipped
  while watched; a named rare only skips); a post guard, king or General is
  snapped onto his post after **6**, out of sight only; a royal guard stuck
  **20 s** without a path is put on its leader, also in view; the evade
  keeps its 40 s snap. A leader that fights, chases or runs home is a
  moving target: his guards track him as a chaser tracks its target
  (leaving a path when he moved 4 nodes from its end) and run, so they keep
  up. Fliers walk straight and never search. Villager walkers walk their
  legs between spots the same way (Round 42 NV3, giving a spot up after 3).
  In start towns and capitals the legs of the walkers and of the watch's
  patrol come from a route cache, built once on first use and reused; a
  capital's long patrol legs run over its streets, and a cached leg with no
  route goes to the later stage at once ([settlements.md](settlements.md)
  "Settlement walkers"). Doors are walls to every search: the route cache
  builds its legs through doors, and a walker's or post guard's fixed walk
  whose search failed walks through a door between it and its goal, opening
  it and closing it behind it (Round 42 DR, settlements.md "Doors").
- **Respawn slots**: every anchor has a configured **maximum population**
  and refills toward it one NPC at a time. Each refill takes a
  **configurable interval** (either an exact duration or a min–max
  range rolled per refill). Slots are independent: if 2 of 4 bodyguards
  die, exactly 2 refills queue up. The royal encounter is the explicit
  group-reset/group-respawn exception above. Intervals in force today:
  bandit/mirefolk camps **30–60 s** per slot (Round 28 ruling 37: the
  recipe camps of biomes_mobs.md §4.2, the same slot model without a node),
  guard posts **180–360 s** — clearing an outpost buys a while of open
  road; a PvP fortress's guards keep that rhythm, a Battlegrounds camp's
  guards return after **100–140 s** and its captain after **270–330 s**
  (Round 31 coordinator defaults, rough values for the playtest). A **freshly generated** anchor owes its full garrison from the
  moment it exists, so a camp nobody has visited yet is manned when the
  first player walks up.
- **Dormant catch-up** (the Luanti reality: no timers tick in unloaded
  areas): the anchor keeps its **slot timestamps in persistent state**
  (node meta / entity state), not in running timers. When the area
  activates again, the anchor computes how many refills the elapsed
  time has earned and spawns them **immediately**, and the remainder
  continues on the normal interval. Example (interval 7 min): 3 guards
  died 15 min ago in a since-dormant area → on the next player's
  arrival 2 spawn at once (⌊15/7⌋), the third ~6 min later. The clock is
  **world time** (it runs while players are elsewhere, stands still
  while the server is off) and it starts when the anchor **notices** the
  death — an anchor cannot count losses in an area nobody was in. A recipe
  camp, whose members may be culled while their blocks are unloaded, starts
  the refills of members it finds missing after an absence at its last look
  instead (Round 81), and it counts only while a player is near enough that
  its centre is active (biomes_mobs.md §4.2).

## 4b. Apex world bosses (dragons & kin)

Every apex boss shares the same tech — oversized entity
(`visual_size` 4–6×), fixed lair POI (no hoard chest: the personal boss
reward replaces it, user decision 2026-09-29, WP audit E11), **stationary
arena fight** (holds its ledge and visibly walks between about three authored
rest positions; it never teleports during idle roaming, kites into terrain or
uses that walk to sidestep pathfinding exploits). A blocked rest route stops,
rests and retries another authored position on the existing cadence.
Telegraphed attacks (the elite wind-up mechanic scaled up), respawn timer — but
each has a **distinct skill set** so it threatens in its own way.

**Health and group size** (Round 73, the user's picks of 2026-11-10): a dragon
has **100,000 HP** (the boss tier's flat HP; 30,000 until Round 73) and is
meant for **five players**. A king has **three times an elite's HP** of his
level, 32,436 at 70 (10,812 before), and is meant for **four players**; a
General shares the king's factor, 28,203 at 65. Their royal guards and
bodyguards keep an elite's HP.

A dragon may begin or finish a hostile skill only while it has a valid living
hostile target. Peaceful players are excluded from acquisition; losing the
target cancels the active wind-up/action. Periodic scorch damage counts as
combat damage for the ordinary five-second combat window.

**Dragon arenas** (Round 31, user ruling `round31-plan.md` §6 item 11):

- Each dragon fights in a round arena of **radius 40** around its spawn
  point, on the island's own ground: a gently swelling floor (0–2 nodes)
  whose outer edge wanders 0–3 nodes beyond the radius; sparse rim stones
  (stone on Wyrmglass, mossy cobble on Stormscale) mark the radius. The
  arena's square (82 × 82, from 10 below to 22 above the floor) is a
  protected POI core; the dragon's own breath patches stay possible in it.
- **The arena edge is the leash.** A hostile player inside the arena (within
  the radius, 10 below to 24 above the floor) is a target at any height and
  distance; a player outside it is never acquired or targeted (nor by the
  whelps), holds no threat or engagement on the dragon (dropped once a
  second), cannot taunt it or hand it over through heal threat, and a punch,
  shot or ability from outside does not hurt the dragon or its whelps. When
  an engaged dragon has no hostile living player left inside its arena, the
  fight ends: the encounter resets (participation, whelps, enrage, full
  health) and the dragon flies back to its spawn point and lands. A re-pull
  is a fresh attempt. There is no distance or contact leash for dragons.
- **The dragon's wrath** (user ruling 2026-10-03): a player who takes part in
  the fight (damages the dragon or its whelps, is targeted by them or hit by
  them inside the arena, or heals or shields a participant from within the
  arena radius + 15 nodes of its centre) is flagged for that fight. While the
  fight runs, a flagged player outside the arena takes **500 damage per
  second** (armour never reduces it, no shield soaks it, never PvP contact), with a
  chat warning on leaving, a "Dragon's Wrath" status and its own death
  message. The flags end together, at once, when the dragon dies or resets;
  a participant's death or logout drops only that player.
- **Wyrmglass hazards:** seven patches of thin ice flush with the floor
  (each a circle of radius 5 or 5.5 with a smaller offset one; Round 36:
  one node wider than before). Each
  0.25 s sample of the hazard pass marks every thin-ice node in the 3×3×3
  cube around a player's feet inside the arena, and a marked node breaks
  into ice water **1 s later, always**, also when the player has moved on
  (Round 34), so the ice gets dangerous for those behind. The cube covers
  the gap between two samples, so a sprinter leaves no unbroken node in his
  band. A node keeps at most one pending break, server-wide: marking it
  again never resets or postpones it. One breaking sound per sample's
  break, at most one a second while a run keeps breaking ice.
  The water freezes again **2 minutes** after it broke (Round 36, was 20 s),
  once nobody stands in it (while someone does, it looks again every 5 s); ice water deals
  **250 damage per second** and slows. Three flat frost-stone
  terraces one and two nodes high, clearly distinct from the ice.
- **Stormscale hazards:** six glowing ember fissures one node deep and
  **three or four wide** (Round 36, were one or two; zigzag edges, never wide
  enough for the wyvern's body: no 5 × 5 block of ember), framed by basalt,
  dealing **350 damage per second**, no slow; a player is never more than two
  steps from solid floor and jumps out; five
  fallen trunks one node high (players jump over them, the wyvern walks or
  flies over them; not cover).
- Hazard damage is a fixed amount per second through `set_hp` (node damage),
  so armour does not reduce it and it is never PvP contact; the absorb
  shield still soaks it, as it soaks dragon scorch. No hazard lies within 9
  nodes of the spawn, within 4.6 of a perch or within 4 of the edge; every
  floor cell, terrace and trunk is reachable from the spawn without stepping
  on ember or thin ice.
- **The wing gust** (Round 36, user feedback 2026-10-05): every 12 s (8.4 s
  enraged), only while the dragon stands on the ground and a hostile player
  is within **8 nodes**, it stops and winds up for **1.25 s**: the growl (the
  wind-up cue, at most one in 10 s), its
  wings beating (the flight clip), a ring of wind on the ground at the
  gust's reach and a feed line "… spreads its wings: get clear!" for hostile
  players within 16 nodes. Then everyone within 8 nodes is pushed away from
  it (16 nodes per second and 5 up, about **6 nodes**), without damage or
  slow. The push never carries a player beyond the arena radius − 4: it
  reads his live braking (physics speed × air acceleration, so stacked slows
  down to the 0.1 floor count) and leaves room for a further 60 % slow during
  the flight; near the edge it is weakened, with less than a node of room it
  is dropped. The dive's slam knockback follows the same rule, and the
  ordinary punch knockback (`combat_stats.md` §3) is off for the slam's hit. No
  chain with the dive: the gust waits at least 4 s after a slam, and breath,
  lightning and dive wait 2 s after a gust.

- The old stage-one rule **one dragon per continent is retired**. The world
  gets two offshore overworld dragons, one beyond each Battlegrounds endpoint,
  implemented through one encounter chassis with two regional variants.
- Every overworld dragon occupies a separate **offshore island** beyond one
  ocean endpoint of the Battlegrounds. An immutable full-column channel removes
  land, bridge and tunnel access; both factions receive roughly equivalent
  boat routes through separate northern and southern approaches. Each
  island is a contested level-60 mountain zone with strong level-60 creatures,
  war remains and a culminating summit lair.
- An overworld dragon is a PvP world boss from its first stage, not a private
  home-continent boss. Its skill sketch remains ranged breath line
  (`dogshoot` + telegraph) plus ground-slam AoE.
- **The breath** (Round 37 ruling, `round37-plan.md` §2.1.5) is a fan of
  three projectiles at −15°, 0° and +15°: the middle one homes on the target
  and hits it once (the homing rule of `combat_stats.md`), the two side ones
  fly straight, hit the first player in their line whom the dragon would
  attack (never the target itself) or land on the ground, and are gone after
  2 s. Each hit leaves a rime (Wyrmglass) or scorch (Stormscale) patch where
  it lands, for 8 or 6 s; a patch lies only in air above walkable ground, so
  snow, plants and water are never replaced, and the protection rule above
  still decides where one may lie.
- Each dragon owns a separate rolling 24-hour, wall-clock boss-loot lockout per
  character. Receiving one dragon's personal boss reward starts only that
  dragon's timer; players may still join repeat kills without another reward,
  and the other dragon remains independently eligible.
- Dragon personal loot uses the same participation bounds as a royal
  encounter (a hit on a whelp enters the dragon's ledger as a hit on a royal
  guard enters the king's, Round 81): a living ledger participant must be within **60 nodes** of the
  dragon at death, while a ledger participant slain during the active attempt
  by the encounter, another encounter NPC or an enemy player retains
  eligibility for **60 seconds**. Proximity alone never adds a player, and a
  full encounter reset clears both participation and death-grace records.
- A slain overworld dragon has a fixed **30-minute base respawn** measured in
  persistent wall-clock time; server downtime counts. At the earliest one
  minute before it can return, an active lair starts an unmistakable local
  60-second visual and audible warning, then spawns the dragon. If the lair is
  unloaded when that warning should begin, its next activation starts the full
  warning and the spawn is delayed until the warning completes. The returning
  dragon receives no temporary invulnerability.
- A dragon that vanished without dying (an admin removal, a crash between
  the storage write and the map save) counts as lost once it has been missing
  for a minute while its last known place is active (a player is near), and
  returns through the same 60-second warning. Each spawn is a new generation:
  an older copy that loads later removes itself (Round 37).
- A dragon island is contested at all times, whether its dragon is alive, dead
  or in the respawn warning. The warning merely concentrates both factions at
  a predictable objective; it never enables, disables or changes the island's
  PvP rule.
- Each endpoint also contains an apex mining camp (`world_zones.md` §6; no
  renewable sockets, §2 R4). Both the boss and the camp are contested endgame
  objectives.
- **Phase 2+ — additional regional apex creatures**, same code, own
  kits: e.g. jungle giant serpent (poison pools, submerges), blight bone
  colossus (knockback slam, summons adds). The dragon stays the biggest.
- **The Nether's boss** is Yokehorn, a demon summoned at an altar (Round 91,
  §10). The Nether dragon lord of the old direction is not part of the Nether's
  first version; whether he comes later is open (`TODO-design-nether.md`). The
  Fire Dragon and the wider Nether encounter reserve stay reserved.

**The rift** (Round 36, round36-plan.md §2.1): the finale place of both
factions' main line, at **one clash site** of the 51–60 front — one constant
(`grug_mobs/rift_core.lua` `SITE`) among Saltgate Remnant, Tombroad Ambush,
Skyroot Crossing and Cloudwatch Fall: **Tombroad Ambush**, the user's pick
(2026-10-05; its surroundings lie in the 58–60 belt on all six quest
seeds). Runtime
content, no mapgen; the place stays contested like the whole front, so PvP
contact there is intended.

- **The crack:** a jagged line of **void nodes** two nodes deep, cut into the
  site's floor once per world when a player first finds the place loaded,
  and recorded in mod storage, so later loads write nothing. Each site's
  line is authored (waypoints round the composition's props); it never takes
  a prop's footprint, the composition's central actor clearance (with a node
  of margin) or the outer ring of its box, and every written node is the
  site's own protected POI core (§2 R1b), so players cannot dig it. A cell
  whose floor is not open ground stays floor.
- **The void node:** not walkable, not pointable, unbreakable, never in a
  player's hands; a player sinks in, moves as in a liquid (no breath lost),
  loses **11 % of his maximum HP per second** (about 9 s from full at any
  level, like lava's share rule, `combat_stats.md`; armour does not reduce
  it) and swims up and steps out at the edge. Mobs avoid it like any
  damaging node (one that ends up in it takes a flat 300 per second).
- **Particles:** dark motes over the crack while a player is within 48
  nodes: one 1 s spawner per stretch of the crack every second through the
  game's particle helper (Round 81), about 20 motes a second living 2–3 s,
  about 50 alive at once, the same motes for every player in range; the
  server's particle scale applies.
- **The rift boss, Isquarre the Tithe-Eater:** a demonic level-60 elite (`biomes_mobs.md`, Round 8
  bosses table), sized for two or three level-60 players. It appears on the
  site's centre like a leader when a player is within 48 nodes and none
  within 6 of its spot, and is never saved with the map. Only a player who
  may fight him calls him up: one with a faction's finale in the quest log
  or turned in, or the line's last turn-in (`throng_main_finale`,
  `throng_main_final`, `accord_main_collector`, `accord_main_final`;
  `grug_quests.quest_held`), so a lone chapter-3 player at the site's
  tally-stone meets no group boss; once up, he stays for everyone. Its leash is its
  own: dragged more than **24 nodes** from where its fight began, 15 s
  without contact, or 15 s in a fight without an attack of its own (Round 72,
  `combat_stats.md` §4 "Kings and bosses"), it resets (full health, threat and its ledger cleared, a
  void pulse it was winding up cancelled) and runs home untouchable (the
  evade of `combat_stats.md` §4); idle it walks back to its spot as a fixed
  walk (§4a): a stuck run or walk finds a short local way round, and the
  crack is no way for it (a damaging node is blocked to the navigation). It returns **5 minutes** of wall-clock time after its death.
  Loot through the boss ledger (`items_crafting.md` §5.3b); every credited
  kill reaches `grug_mobs.register_on_boss_kill` as `rift:<site key>`.
- **The Nether's portal** (Round 90, `grug_nether_portal`;
  [the Nether's concept](../planning/nether-concept.md) §2): an upright gate (the
  user's pick, 2026-11-30): a frame five nodes wide and four high of the site's charred
  rock, cut, round a pane three by three that glows like banked embers (the game's lava
  tile darkened and slowed, light 9), one node deep; its one mark is the keystone at the
  lintel's middle, standing proud of the frame, the rift's void with its ember glint. It stands at runtime **about 30–44 nodes
  from Isquarre's spot** (29.5 at the least, the rings rounded to whole nodes), beyond his sight from home (20) and his leash (24), so passing
  never means fighting him, and inside the rift's 48 nodes. The rift's pass places it
  once per world when a player is near, as it writes the crack: the first of fixed
  candidate places (every radius from 30 to 44 in 64 directions, nearest first, each
  facing the site; then the same places facing the other three ways, since the site is a
  small pad in steep land) that stands on the highest ground of its five columns with at
  most two frame nodes under a lower column, has an approach at most a step lower, holds
  only air or plants in its whole box, and touches no town, road, landmark, POI,
  immutable ground or claim. The record (mod storage `rift_portal`) is bound to the
  overworld map: a map reset clears it, a Nether reset keeps it. Its ground is guarded, so no
  player and no effect can close the way back up: the columns of its box and of the
  three cells in front of it across its width, from two rows under its foot up to the
  sky, take no digging or placing (but by the protection bypass privilege), no flowing
  or bucketed liquid, no falling node, no growth or renewal, and nothing from fire,
  blasts or mobs (the terrain guard). Its own nodes cannot be dug or blown up. The rift's motes rise
  through it while a player is near (six a second, about 15 alive). Its twin in the
  Nether's arrival hall has the same shape and pane, its frame the Nether's border rock
  (its breccia, laid over the world like the rock round it) and its keystone crusted with sulphur; the gate and the trips are [home_travel.md](home_travel.md)'s. A site
  with no room is reported `[GRUG-SEVERE]` and searched again at the next start.

## 4c. Deep T4–T6 is contested endgame territory

The political deep layer begins at **y = −501** (depth tier T4; Round 31, it
was −701), independently of the surface zone. T4 occupies y = −501..−700, T5
y = −701..−1000; T6 begins at y = −1001 and ends at the Nether's border chunk (its top
y = −4993, Round 90), where T6 rock and mining end. Both factions may excavate, place and fight there under §2 R6. Race
region still projects down from the surface column for regional resource and
content selection, but it grants no territorial ownership.

T6 is a destination as well as the last material band. Regular mobs remain
capped at level 60; danger beyond the cap comes from the environment and the
player-centric depth-arrival pulse in `biomes_mobs.md` §4.1, not level-80
statistics. Flat connected lava lakes with an air dome and a usable shore are
the authored environment example (planned, BACKLOG E3; no lava-lake pass
exists yet). Cheap `ore_type = "blob"` lava pockets may add ambience, but do
not replace the lake pass. Pure chunk-local voxel work
belongs in the mapgen environment and uses a y-range fast path above the band.

Deep mining pays in raw materials rather than a separate gear-drop layer. The
first resource-calibration pass uses these bounded density multipliers for
ordinary continental ores, the T6 gems (Diamond, and the thinner Ruby and
Sapphire) and Abyssal Crystal:

| Depth | Resource density |
|---|---:|
| y = −1001..−1499 | normal T6 density |
| y = −1500..−1999 | +25% |
| y ≤ −2000 | +50%, capped |

The bonus is a deterministic placement budget, never runtime ore respawn. It
does not multiply trophies, king or dragon loot, claims or quest rewards. The band has no dedicated apex boss in the MVP and
its creatures retain their ordinary family drops.

## 5. Housing: open-world Claim Stones

The complete Claim Stone contract is [housing.md](housing.md) (Round 25,
2026-09-29); this section only summarizes its world-facing integration.
Private housing islands, royal land grants, purchased depth rights and guild
land do not exist.

- A claim is the column of the map chunk (80 × 80, Round 85) that holds its
  Claim Stone, from y = −100 upward without limit. Each player has one
  soulbound stone, handed out free by the Housing Steward in every capital
  from level 20.
- The chunk must be claim ground for the claimant's faction as a whole
  (`housing.md` §2, the claim mask): in its own home territory, in its
  level-11–30 zones (seven per faction) or its three capital zones (one whole
  chunk away from the capital's city), touching no level-1–10 or level-31+
  zone and no other faction's territory, keeping 16 nodes from hard-protected
  footprints and from POI, village and camp cores (Round 25 ruling 27; blend
  envelopes are no barrier), holding no road, no camp's spawn cells and no
  leader's spot, quest place or rare's route point within 16 nodes. Lakes,
  rivers and bay water inside an eligible zone may lie in a claim, bay water
  only within 24 nodes of the coast (farther out it is protected, Round 51);
  the belt and the ocean may not. A quota keeps half of every quest-named
  mob kind's ground free. There are no housing masks and no coastal housing
  areas. One claim per chunk; claims touch at chunk edges.
- A placed stone is a draft that protects nothing and crumbles after
  5 minutes unless the owner activates it with 5 lumps; for 12 hours after
  activation it cannot be picked up (Round 26, `housing.md` §2a).
- The stone burns coal lumps, charcoal or Anthracite (one lump = 7 h 16 min,
  Anthracite 1.5 lumps; at most 99 lumps' worth ≈ 30 days) as a "paid until"
  timestamp; server downtime counts. Without
  fuel the claim protects nothing, and anyone may destroy the stone with a
  pick.
- While fuelled, only the owner and players on its permission list may act
  there: "Interact" allows use only (doors, trapdoors, gates, chests,
  furnaces, stations); "Everything" adds digging and building. World
  protection (§2 R1, R1b) wins over every claim
  permission, the owner's included.
- No natural renewal (wild plants, trees) and no hostile mob spawns inside
  an active claim; mobs may walk in, and an idle aggressive roamer turns away
  from it ([housing.md](housing.md) §6.4). An expired claim renews and spawns
  normally.
- The claim can be the owner's travel-home target (§6).

## 6. Travel: innkeeper homes, waypoints and boats

The current V1 return and death destination is the twelve-location
[innkeeper home system](home_travel.md). A player's own Claim Stone can be the
home instead (home stone, below). The waypoint network is a
separate travel feature, part of V1 (user decision 2026-09-29,
[WP audit](../planning/wp-audit-2026-09-29.md#user-decisions-2026-09-29) B2;
WP17).

**Waypoint network** (the classic action-RPG model, decided 2026-08-06; built in Round 29,
[travel plan](../planning/travel-boats-waypoints-plan.md) §1.1 "Waypoints"):

- Waypoints: every race starting settlement, every capital, since
  Round 31 each faction's PvP fortress (pvp-plan ruling 18) and since Round
  85 each faction's hall of the arena Breach Road ([pvp.md](pvp.md) §6.4:
  Breachward Hall, Breakfang Hall), and no others
  (no zone-hub waypoints; user decision 2026-09-29). Each is a **waystone**
  node (`grug_mapgen:waystone`) the mapgen places at the centre of the
  settlement's waypoint pad, in the cell of its `travel_waypoint` socket
  ([settlements.md](settlements.md#waypoint-pads)); a hall's stands at the
  cell the arena's layout names (`breach_layout.lua`). A faction's network is
  its three starts, three capitals, its fortress and its hall, eight
  waystones.
- **The Nether's arrival hall** (Round 90, the user's ask; `grug_nether_portal`)
  holds a ninth waystone, `nether_hall` ("Arrival Hall"), in both factions'
  networks. It is **hidden until discovered**: a character who has not stood at
  it has no row for it, no greyed entry and no count in any list, and it is
  never a map marker. The only way to it at first is the gated portal at the
  rift ([home_travel.md](home_travel.md)); once discovered it is an ordinary
  destination and origin of the network (free, no cooldown, standing at the
  stone, out of combat: the ordinary check, in combat while a creature fights you, 5 s after any other hit, 10 s after PvP contact; the PvP flag is not
  asked, as at the portal and for Return Home, the user's ruling of 2026-11-29),
  and the owner's Claim Stone lists it like any discovered waystone. A trip to it is the portal's trip: the hall
  emerged first, the player held, the stone's side judged; it is refused while
  the Nether has no layout or the character is behind a Nether reset, and the
  level and quest are not asked again. The stone stands where the hall's
  layout names (GEN's `hall.waystone`, proved per layout; a layout without it
  is reported `[GRUG-SEVERE]` and the hall then has no stone) and is written with the hall's portal; it has a
  place, and can be discovered, only once its node stands (after a restart the
  first trip down, respawn or join anywhere in the Nether finds it again). After a Nether reset
  it leads to the new hall. The discovery is kept in
  `grug_home:waypoints` like every other: a Nether reset and a map reset keep
  it.
- **Ember Waystones** (Round 91 PLACES, the user's answers of 2026-12-01; grug_nether
  places.lua): four a layout, one on every second floor of the Nether, each a place of
  interest (a ring of standing stones, on level ground in the small caverns the stones
  stand in) whose stone the generator writes at the layout's proved spot with the cavern,
  as the altar's node, so it stands from the start. They form a circle of their own: hidden
  until discovered (standing at one or right-clicking it), named "Floor N Ember", no map marker, listed and
  reached only at the arrival hall's stone and at the other Ember Waystones, and from an
  Ember Waystone only those (and the hall's stone: the way back; no Claim Stone, no stone
  above). Their ids carry the Nether record, so a Nether reset forgets them.
- **Unlocked by visiting, per character** (player meta
  `grug_home:waypoints`): standing within 8 nodes horizontally (and 8 up or
  down) of an own-faction waystone, checked once a second, or right-clicking
  it, discovers it with one flash and chat line "Waypoint discovered: <name>".
  The character's own start counts as discovered from creation.
- **Right-click** opens the list of the eight own-faction waypoints: "You are
  here", **Travel** (discovered) or a greyed "Not yet visited". Since Round 72
  the window has two tabs, **Waystones** (this list, shown first) and
  **Expeditions**: the Expedition the player may enter, with **Enter**, else one
  line saying why or pointing to the Expedition Registrar
  ([expeditions.md](expeditions.md) §4); below it the player's own Expedition,
  its state and its leader's **Finish** or **Cancel** (Round 72.1,
  [expeditions.md](expeditions.md) §5). The two waystones inside an Expedition
  open the same list without "You are here", and an Expeditions tab with that
  state and those buttons alone, never Enter; they are never a destination
  themselves.
- **The own Claim Stone** (Round 45 PT9): every list ends with "Your Claim
  Stone", a waypoint for its owner only (every member of an account claim,
  Round 86), once the stone is activated (a draft
  is none); it stays one when its fuel runs out and goes with the stone
  (picked up, destroyed, removed by an admin). Without one the entry reads a
  greyed "No claim stone". Travel there works like waystone travel (free, no
  cooldown, from a waystone) and lands in the stone's arrival cube
  ([housing.md](housing.md) §2); a blocked cube leaves the player in place
  with a message (no innkeeper fallback: the cube is protected against
  placing and liquids). It works both ways: the stone form's **Waypoints**
  tab lists the owner's discovered waystones, and the owner travels from the
  stone (within the same reach) by the same rules. The stone itself is not
  listed there. It is independent of the stone being the travel home.
- **Travel** works **only while standing at a waystone** (within the same
  reach), waystone to waystone: instant, free, no cooldown, alive and out of
  combat. It runs through the innkeeper return's own path (`grug_home.travel`
  in `grug_home/travel.lua`: dismount, emerge, re-validation on the next
  server step, safe arrival) and arrives beside the destination stone (the
  socket's arrival side first, then the next free side). A failed preparation
  leaves the player in place with a message. It never touches the 30-minute
  home cooldown. Travel time is the cost; mounts stay relevant.
- **No waypoints in enemy territory**: an enemy faction's waystone is inert
  (no unlock, no use, one line on right-click). None stand in ordinary ocean
  or on the dragon islands.
- The world map and the minimap show discovered waypoints as the marker kind
  `waypoint` ([world_map.md](world_map.md)); undiscovered ones are not shown.
  The Claim Stone waypoint is marked too, unless it is the travel home (the
  home marker then marks it).
  The initial cartographic atlas has no fog of war. Showing terrain or a
  waypoint on the map never unlocks waypoint travel; only visiting the
  waystone does. There is no `/unstuck`.
- The Nether is reached through one portal at the rift (§4b, §10). Portal
  crossings into enemy territory (the direction of 2026-08-06) are not part of
  its first version; whether they return is open (`TODO-design-nether.md`).

**Home stone** (Round 25, `housing.md` §8): the player's own Claim Stone can
be the "travel home" target of the innkeeper return, with the same 30-minute
cooldown. The arrival is the stone's arrival cube. When the stone is picked up
or destroyed, the target falls back to the player's bound innkeeper (the
starting-town innkeeper when none is bound), with a message; binding an
innkeeper also replaces a claim home. Death respawns at the same home (Round
69). This replaces the former Home Stone channel (10-second cast,
60-minute cooldown).


**Boats** are the third travel mode next to walking/riding and the waypoint
network, and the only access to both dragon islands. A boat is a water mount:
an owner-bound skill item bought from the Shipwright at every capital stable
(base boat at level 15, improved boat at level 30), summoned only while the
player stands or swims in water, ejected by any hit, and never left empty in
the world. The complete contract lives in [boats.md](boats.md); the water they
move through is classified in §2b above. Boats never teleport and are not part
of the waypoint network.

## 7. Races

Races are a light-weight character layer with strong geographic identity:
each race has one outer level-1–10 starting zone and settlement, one central
capital and additional race-flavored zones/settlements within faction
territory.

| Faction | Race | Region flavor |
|---------|------|---------------|
| Accord | Humans | plains/meadows |
| Accord | Dwarves | mountains/hills |
| Accord | Elves | forests |
| Throng | Orcs | savanna/badlands |
| Throng | Trolls | jungle/swamp |
| Throng | Undead | dark forest/blight |

(Own names/flavor later — no 1:1 copies from existing games.)

- The authored layout (hubs and anchors, `world_zones.md` §7.1) fixes every
  race's approximate compass position, starting zone and capital. Seed
  variation changes local borders but never moves or exchanges them.
- The two factions receive equivalent access to all level/material bands, but
  race geography is not required to be a geometric mirror. A character begins
  in its race's outer starting settlement and reaches its central capital
  through the safe early-level roads.
- **Character creation is one large window** (layout approved 2026-11-09):
  the left column contains two faction panels, each with its hanging banner
  and three race rows (icon and name). Selecting a race selects its faction
  implicitly; the active row is highlighted. The centre contains the
  mouse-turnable full-body model over an editable, prerendered scene for that
  race, with the four classes along its bottom. The right column contains
  appearance controls ([character_visuals.md](character_visuals.md) §1.1),
  the race description, then the class description and a scrollable skill
  list (icon and name only). "Create character" sits at the bottom right.
  Warrior is initially selected. Every class is open to every race; changing
  race preserves the chosen class and rolls a new random look. The six scene
  images use the approved 0.75.5 city architecture with their existing cameras
  and character standing points.
- **The opening view** (approved 2026-11-10) shows the two factions' distinct
  war fortresses and their camp banners, with distant procedural trees, across
  the centre and right columns. The text reads "Choose your fate" and "Choose
  your people. Begin your story." Before the first race selection, the model,
  classes, appearance, description cards and Create are hidden. Selecting a
  race enters the character layout with Warrior selected. There is no return
  to the opening within that draft, including after Esc and I. The small approved
  Grudgelands crest is centered above the opening text as a separate transparent
  image; it disappears with the opening scene after selecting a race.
- **Nothing is stored before "Create character".** The choices are a draft
  that lives only in the server session; a disconnect starts over. Create
  stores faction, race, look and class at once and marks the character as
  *arriving*; only then is the arrival area (the race's start, generated at
  server start) loaded, while the window shows a short wait. The single
  teleport to the start clears the mark. A reconnect during that wait
  resumes it; a second Create does nothing.
- Until the character has arrived, the player is held in
  **character-creation stasis**: movement, jumping and gravity are frozen,
  current velocity is cancelled and engine immortality prevents damage and
  drowning. The window and the waiting screen use an opaque dark backdrop;
  no physical lobby or generated holding room exists. The window is offered
  only once the world preparation at server start is complete. Disconnects
  reconstruct stasis from the arriving mark, stale callbacks cannot release
  a later session, and an emerge failure stays safe with an explicit retry.
- **Character creation can always be paused** (Round 24 ruling 32). Esc
  really closes the window (and the waiting screen) and nothing reopens it by
  itself, so the next Esc reaches the native game menu; the player stays in
  stasis and the draft is kept for the session. While creation is unfinished
  the player's inventory formspec is the window (the inventory key
  continues), and a screen hint says "Character creation paused – press I to
  continue" while no dialog is open ("World ready – press I to continue" once
  preparation finished meanwhile, a retry hint after a failure). When
  preparation finishes while the waiting screen is open, the window replaces
  it; when it was dismissed only the hint changes; a failure never forces the
  dialog open. There is no kick button. After the arrival the normal
  inventory returns.
- **A welcome window greets each character once**, right after its arrival
  in the start town: the player's line (name, race, class, faction), six
  short points (explore, level up, quests, skills on the hotbar, E for the
  mounts and potions and Z for the map, a party with friends), a pointer to
  Help, and a small open-source note with link buttons
  to Discord, GitHub issues, the source, CREDITS.md and the support page.
  "Got it" or Esc closes it for good; the arrival happens once, so nothing is
  stored for it.
- MVP perks (revised 2026-08-06 — a perk must be FELT from level 1, a
  vendor discount is invisible for the first ten hours): **one visible
  passive per race** + the vendor discount as a bonus. Passives
  (implementation: WP19, race registry hook): Dwarf "Thick Skin" +5% armor
  rating (0.53.1; a positive armor total ×1.05 in `raw_armor`, so combat
  and the Character page read the same number; it replaced −20% fall
  damage, and fall damage is now the same for every race) ·
  Troll +50% out-of-combat mana regeneration and +50% food healing
  (instant and per tick; Round 26) · Undead: zombies and husks leave the
  player alone, day and night, unless attacked (0.53.1; the whole zombie
  family, the sun-dried husks and every sub-type included; provocation is
  per mob, so a zombie the player hit fights back; skeletons and other
  undead are unchanged; before 0.53.1 only zombies, and only at night;
  an Expedition's mobs keep no truce, 0.72.0, [expeditions](expeditions.md)
  §8) ·
  Orc +1 rage per hit taken ·
  Elf +3 m ability range (0.53.1, was +5 m; **ranged/spell abilities
  only** — melee abilities keep their own reach, `classes.md` §2b) · Human
  +10% quest XP. Plus **one Quartermaster per race** with a discount for
  its own race (WP7; Round 56). Implementation state (WP19): the troll
  perk `ooc_regen_mult` (1.5) multiplies out-of-combat mana regeneration
  and food healing (`grug_food.heal_multiplier`, instant and per tick); there is no natural HP regeneration (WP21 closed 2026-09-29), and
  rage decay is unaffected. The
  human +10 % applies to quest rewards: quest turn-ins pass source "quest"
  to `grug_xp.add_xp`, which applies `grug_classes.get_xp_bonus`.
- **The vendor perk, quantified** (decided 2026-08-07 in WP7 — the perk
  was named above but never given numbers):
  - **One Quartermaster per race**, standing in that race's start town
    and capital (§3). It **trades with every player of its faction**
    (Round 56 ruling 9, replacing the race-exclusive vendor of WP7); a
    player of the other faction gets the shared refusal line.
  - **Same-race discount: 10 %** off that vendor's buy prices for its own
    race only, rounded down and never below 1c. **Buy-back prices are not
    discounted** (`economy.md` §2): the target payout remains ceiling-rounded 5% of the
    applicable purchase or authoritative reference price.
  - The discount is the *bonus* on top of the visible passive, in line
    with the rule above that a perk must be FELT from level 1: the passive does
    the felt work, the vendor is the flavor that pays off later.
- Universal base recipes and professions are never race-exclusive; there is
  no cultural finishing (removed in Round 33). Equipment remains tradeable
  and wearable by every race.
- **No class restrictions per race in the MVP** (only four classes — locks
  would frustrate more than they flavor); revisit in Phase 2 with 7
  classes.
- Small race villages in the named race zones (traders, flavor, later
  race-specific job trainers): the six villages of the WP13 roster
  (`settlements.md` "Round 20 authored regional places").

## 8. Nature biomes (shared wilderness)

The full biome/mob inventory lives in `biomes_mobs.md`; WP40 assigns its
biomes to named-zone palettes and the zones' spawn recipes place its mobs
([zone_mobs.md](zone_mobs.md)), without changing its cross-faction material
symmetry.

- Nature biomes are **unsettled** (no faction NPCs except passing
  patrols), exist on **both continents with identical base drops** (base
  recipes work everywhere), and are the designated **quest wilderness**
  ("go into the adjacent jungle and kill a snake").
- Placement follows each named zone's fixed allowed-biome list. Every zone may
  contain several biomes, but no biome outside its list may appear there.
  Difficulty and biome still reinforce each other: high mountains and the
  dragon endpoints are high-level because their named zones say so, not
  because a global ring happened to reach them.
- Nature mobs use the fixed aggressive/neutral dispositions in
  `biomes_mobs.md`. Aggressive families can engage players and NPCs; neutral
  hunted wildlife does not become aggressive merely because it is in wilderness.
- **Mob density is deliberately high**: target ~1 visible mob per 15–20 m of
  travel in wilderness zones. Current density and spawn eligibility follow
  `biomes_mobs.md` §0/§4; old ring-cell counts are historical evidence.

## 9. Settlements & world life

POI budgets are authored **per named zone**. Every faction receives an
equivalent total and equivalent progression access, but the positions and
local compositions need not mirror.

- 1 safe outer starting settlement per race (six total).
- 1 central race capital and king per race (six total).
- Authored village, flavor-camp, mining-camp, outpost, patrol and quest slots
  appropriate to each zone's identity and level.
- Dedicated fort, camp and clash-point slots in contested war-front zones.
- Dragon lairs only at the contested level-60 ocean endpoints (§4b).

The 24 outpost anchors and 12 bandit camps are live, and since WP40 R7 they
are no longer ring-derived: their anchors come from the authored roster and
are placed per world (`world_zones.md` §8.5; `grug_mobs/camps.lua`,
`grug_core.outpost_at`). WP13 is delivered:
the full regional roster (villages, outposts, camps, mines, clash sites,
arenas, apex camps and rare pads) is in `settlements.md` "Round 20 authored
regional places", the Round 31 PvP fortresses and camps in
`world_zones.md` §16.

Life measures (cheap on a voxel budget): named NPCs with one-liner barks,
visible patrols, light/smoke details and a quest board per village. Ordinary
guards fight monsters and eligible enemy players; only dedicated war-front
units fight opposing faction NPCs. NPC levels follow their named zone/role.
Guard levels use the positional base above, with exact level-60 capital
defense in the shallow capital hard volume; a later authored post role may only
raise the generic base outside that volume within its cap. Kings retain their
separate fixed level 70.

**Drop rule (anti-litter, decided 2026-08-06)**: mobs and NPCs drop
loot ONLY when a player was involved — details in combat_stats.md §3
(player-tag flag). Faction NPCs drop only to ENEMY players (PvP kills);
a wolf slain by a guard drops nothing.

## 10. The Nether

A demonic cave land below the world for level 60 characters, the place the main line's
last lines point to ([story.md](story.md)). **Rounds 90 and 91 built it**; Round 92
completes it (below). The design is the
[Nether's concept](../planning/nether-concept.md) (the user's rulings of 2026-11-29) with
the rulings made during Round 90 ([round90-plan.md](../planning/round90-plan.md) §2.4 and
§7) and Round 91 ([round91-plan.md](../planning/round91-plan.md) §2); the generator's
numbers are [nether-generator.md](../technical/nether-generator.md)'s, the hazards'
implementation [nether-hazards.md](../technical/nether-hazards.md)'s, the boss's
[nether-altar.md](../technical/nether-altar.md),
[nether-yokehorn.md](../technical/nether-yokehorn.md) and
[nether-demonic-lava.md](../technical/nether-demonic-lava.md). It
replaces the direction of 2026-08-06 (island crossings as a travel layer between portal
pairs); the questions still open live in `TODO-design-nether.md`.

- **The band:** one map chunk of indestructible **border rock**, y = −5072..−4993, never
  mined; below it solid **brimstone** (indestructible for now), into which the level is
  cut. The first level reaches down to y = −7952; deeper levels may follow later, each a
  band of its own, unlocked by conquering the one above (the user's "seven hells"; the
  generator takes the level as a parameter). No forced bound on x and z. Everything at and
  below the border chunk's top (y = −4993) is one zone that every rule asks the same way
  (`grug_core.nether.place_at`): T6 and the deep contested rule end there (§4c, §2c).
- **The level:** a generated three-dimensional graph of caverns and ways on several
  floors, with loops, dead ends and cross connections: floor tunnels, the lava's stair
  channels, stairwells from a cavern's rim down to the cavern under it, drop shafts into the
  poison lake below, chasms two floors tall crossed by rock bridges from the gallery above.
  Shipped size (the user, 2026-11-30): **8 floors**, about 475 caverns (57 to 62 a
  floor). After the user's first test each floor is packed for itself (Round 90 PACK, the
  user's ruling 14): a cavern is placed beside one already there as close as the way
  between them allows, so most ways are a few nodes of rock (median rim to rim about 14
  nodes walked, 99 % within 35, a third of them openings of 10 nodes or less), a floor
  spans about 400 nodes, and about 25 stairwells of two flights (about 55 stairs walked)
  join each two floors; chasms about 28 a layout (five galleries a floor where they fit,
  for Round 91's bone bridge). Cavern types, never two alike side by side: the arrival hall, lava lake,
  poison lake, statue gallery, worm field, sulphur grotto, plain, chasm. The caves are
  irregular in outline, walls and roof, and their floors are uneven height fields; every
  change of height on a way or a floor is a stair. Ways are 4 nodes high. The band is
  generated while players explore, not in advance (one emerge thread writes about 18
  chunks a second).
- **Proved for every layout** before it is used (a failing layout is rolled again from a
  derived seed): every rise is a stair; a body two nodes wide and three high passes every
  way; no pack can be walked round inside its cavern; every lava channel has a bank a
  player walks upstream to the hall; every point of a poison lake lies within 12 nodes of
  a bank; every lake, pool and channel has a way out at its surface (a swimmer climbs
  only onto the liquid's top row, so low shelves of rock lie there); every cavern but the
  hall holds creatures, and none stands where it could notice or reach a player in the
  arrival hall or its doorways (creatures may act into neighbouring caverns and ways,
  the hall stays calm); a poison lake is guarded by Wicklings, not by a worm whose shot
  would reach a boat on it; the hall's exits are distinct.
- **The one rule of orientation** (ruling): every lava channel flows away from the
  entrance, so following lava upstream always leads back to the arrival hall. The lava
  springs in the hall's pool and branches down to several lava lakes: one course runs to
  the deepest lava lake, the altar's long hall (Round 91: a beach every way into it
  arrives at, a path three wide and 34 long over a corridor of lava, a plateau of radius 16
  (13 until Round 91.1) on three terraces in a pool, the altar on its far rim, its walls and vault natural rock
  like the caverns' with no rock in its lava; no creature in it, nothing else
  within 34 of the plateau), so a player who follows that course down gets there (proved);
  the others end at other lava lakes.
  Nothing else leads to the altar: it is found by searching. Places of interest (four a floor,
  eight kinds, Round 91: [the generator](../technical/nether-generator.md#the-places-of-interest))
  and the mini-boss sites (one or two a floor) move with every reset.
- **No time target** (the user, 2026-11-30, after his first test): the time to the
  boss's cave is not a goal or a measure, so that no target makes the ways long again; a
  way is dead time, the level is an exploration full of action.
- **Getting in:** the gated portal at the rift (§4b). Its gate asks level 60 and Isquarre
  the Tithe-Eater defeated at least once (the user's ruling of 2026-12-02; the kill the
  boss ledger credits, so every member of the group; a turned-in quest against him passes
  too), else it names what is missing (in the message feed, one line per sentence,
  each shown 15 s). Where Isquarre is missing, a second line says when he
  rises: only for players who have reached the finale of their faction's story questline,
  and then always, about five minutes after each defeat (Round 91.1). A third line then
  names the character's next story quest, the first quest of the finale's chain of
  prerequisites not yet turned in: with its giver, the giver's settlement and its
  coordinates when it may be taken ("Your next story quest: …"), with the level it opens
  at when the character is below it, as "Continue your story quest: …" when one is in
  the log, and nothing once the finale is held; the
  trip lands in the **arrival hall**, the highest cavern, with three or four exits. The ways out
  are the hall's portal up to the rift, the hall's waystone once discovered (§6) and
  Return Home under its standing rules ([home_travel.md](home_travel.md)). Each refuses
  in combat, the ordinary check (while a creature fights you, 5 s after any other hit, 10 s after PvP contact), Return Home also on its own
  cooldown; nothing special for leaving the hall, and the PvP flag is not asked (the
  user, 2026-11-29). A death anywhere in the Nether respawns in the hall; a reconnect
  stands where the character stood.
- **The arrival hall** is a peaceful place for both factions, a class of place of its
  own ([pvp.md](pvp.md) §1), and no creature takes or keeps a target in it.
- **Its rules:** contested, and every player in it is flagged ([pvp.md](pvp.md) §1).
  Nobody settles: no claims, no homes. Nothing is dug and nothing is placed but a torch:
  anyone places any torch and anyone takes any torch, of whichever faction, the hall
  included (the user, 2026-11-29); nothing else alters the ground, fire and gas
  included. No riding or flying mount ([mounts.md](mounts.md) §4.0a); boats sail its
  poison water. Both map views are blank and no party member shows across the border
  ([world_map.md](world_map.md)). No ordinary spawn row and no depth arrival reaches it
  ([biomes_mobs.md](biomes_mobs.md) §4.1). It has no sound of its own yet.
- **The environment:** dark (a torch gives 12). Sparse, faint lights are part of the
  layout (the user's ruling 18 of 2026-12-01, which replaced "only lava lights the
  Nether"): a node of **glowing brimstone** here and there in a cavern's walls, roof and
  floor and, more thinly, a way's, a little more beside the ways out and in the
  stairwells, so a room's shape shows from points of light and the rock round them; since
  Round 91 (the user's word of 2026-12-01, "a sensible lighting of the scenes") also in
  the floor of every dry cavern, two beside each place of interest's key spots (about light
  5 there) and seventeen on the altar's plateau (thirteen until Round 91.1's wider
  plateau): about 62 a floor that a player can stand on
  (light 8: about half the walking cells stay dark, and no glowing node lights a cell as a
  torch does; the lava's and a torch's light stay the strong ones). A glowing node in a floor
  hurts a player standing on it (5 % of maximum health a second), never a creature; none
  lies in the arrival hall's floor, a way's mouth, a stairwell, a bridge or at a place's
  or creature's spot. The user picked the dense density and light 8 (2026-12-01, after
  shots at three densities and three lights); both stay one constant each for tuning;
  no sun, moon or stars, a near-black fog, a warmer one in the hall. **Nether lava** is a
  node of its own that never flows and burns as lava does. **Poison water** (green) costs
  a swimmer 5 % of maximum health a second; a boat floats on it and its seated rider
  takes nothing, and hazard damage never throws a rider out, only an attack does
  ([boats.md](boats.md) §6). **Gas** clouds in the sulphur grottos burst when fire lights
  them (a torch, lava beside them, a Wickling): a quarter of the maximum health of every
  player inside, never a creature (the user's ruling 13 of 2026-11-30: gas is for players
  to dodge, not a weapon against the creatures), a bounded chain through linked clouds,
  torches in reach thrown down as items, the cloud back after 30 s. Numbers:
  [combat_stats.md](combat_stats.md) (environment damage).
- **Creatures:** all new, on the themes of poison and fire, level 65, placed by the
  layout in every cavern but the arrival hall and the altar's hall, never by spawn rows:
  about 1,500 a layout since Round 91's families took part of the packs' places (1,700 to
  1,750 before; the Round 91 whole-round review's two layouts). Where worms stand, a pack of Wicklings mostly
  stands with them (the user's ruling 16 of 2026-12-01; worms alone stand in the statue
  galleries too large for a pack's rule, the lava lakes, the altar's lake, the sulphur
  grottos the lava runs through and a few caverns where no pack's spot fits: about a
  third of the caverns that hold worms); a worm lies buried until a player comes near;
  a cleared place comes back after its time. Round 90 has the **Suturemaw**, the **Wickling** and the mini-boss
  **Cradleback** at every mini-boss site ([biomes_mobs.md](biomes_mobs.md), "Round 90
  the Nether's cast"); Round 91 the **Latchstone**, the **Bankbreaker** and the
  **Stillvoice** at a part of the pack places and in the places of interest, and the
  mini-bosses **Lintel Wardens**, **Widow of Echoes** and **Plumb Collector**, each holding
  one place of its family (the Cradleback may hold a Worm Nest), one or two mini-bosses a
  floor ([biomes_mobs.md](biomes_mobs.md), "Round 91 the Nether's next three families" and
  "the Nether's mini-bosses"); names are proposals. Every move of a player a creature makes
  rides along the floor and stops short of lava, water, a chasm or an edge. Succubi are
  clearly female and never sexualised (ruling).
- **Rewards:** the creatures drop **branded coins** (one an ordinary creature or a brood
  sac, ten to each player a mini-boss's kill credits), the currency of the Tithe Altar;
  traders never buy them ([economy.md](economy.md)). Each mini-boss also gives its own item
  of the boss-drop band once per character and Nether reset; a Counting House's strongbox
  gives each character 3 coins and a Fallen Camp's pack torches, potions and a coin, once
  per place and Nether reset: 16 coins a character and reset are fixed, the rest comes
  from fights (a mini-boss's ten to each player every 30 minutes, a creature's or sac's
  one); a summoning costs 40. In the story, defeating Isquarre
  makes a player immune to the coins' effect, which is why they can pick them up and use
  them ([story.md](story.md)).
- **The Nether reset** ([upgrade contract](../technical/upgrade-contract.md) §6): with
  the server stopped the platform deletes the band's map blocks and raises a counter;
  the overworld stays. It runs on the operator's word, not on a schedule (the user,
  2026-11-29), and once with the first Nether release; a full map reset includes it. The
  next start clears the Nether's stored state, generates a new layout from the world
  seed and the new record, and sends a character that stood in the band home at its next
  join, keeping everything else; the discovered hall waystone stays discovered.
- **The places of interest** (Round 91, the user's rulings of 2026-11-30 and 2026-12-01,
  [round91-plan.md](../planning/round91-plan.md) §2.2 and §2.6;
  [the generator](../technical/nether-generator.md#the-places-of-interest)): four a floor,
  32 a layout, each a cavern with its own creatures: **Sulphur Geysers** (vents bursting on
  a clock; the bloom's boon Sulphur-cured: a gas burst costs half), **Counting House** (a
  strongbox of 3 coins per character and its audit of Wicklings), **Gargoyle Cathedral**
  (statues, some of them Latchstones; the lectern's boon Stone Ward: a Bankbreaker's throws
  carry half as far), **Hall of Voices** (Stillvoices behind buttresses; once they are dead
  the speaking stone's boon Voice Ward: a Stillvoice's first draw breaks), **Bone Bridge**
  (a railed deck over a chasm, never a lethal fall), **Fallen Camp** (a supply pack per
  character), **Worm Nest** (brood sacs that ripen into worms), four of each, and four
  **Ember Waystones**, one on every second floor (§6). A boon lasts ten minutes. Takes and
  discoveries carry the Nether record, so a reset renews them.
- **The Tithe Altar and Yokehorn** (Round 91; the user's rulings §2.3 and §2.6;
  [nether-altar.md](../technical/nether-altar.md),
  [nether-yokehorn.md](../technical/nether-yokehorn.md)): at the end of the lava's course
  the altar's long hall; an offering of **40 branded coins** in one stack at the altar
  covers the path with demonic lava six seconds later and seals in every living player on
  the plateau, of either faction (the roster); only the roster fights and is fought, a
  joiner on the plateau or path is moved to the beach, and no torch burns there while the
  altar is busy. **Yokehorn**, level 70, built for four, not stronger for more (his
  Bailiffs one per two roster players, at most four alive), fights with flowing demonic
  lava, debt paid at the altar and a foreclosure at nine minutes. A wipe spends the coins; a
  crash, a restart or a Nether reset during an offering gives them back; a kill gives each
  roster player who took part two gold items of item level 70 with a 24-hour lockout. The
  demonic lava is written only into air in the arena and always returns to air.
- **Round 92** (planned, [the concept](../planning/nether-concept.md) §9–§10): a demonic
  material and demonic armour, a new tier with its own look, from the boss.
