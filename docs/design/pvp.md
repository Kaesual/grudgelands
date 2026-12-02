# PvP

Geographic PvP (WP41) and the V1 PvP points of interest (the PvP part of
WP42), as built in Round 31. Decided by the user on 2026-10-03
([pvp-plan.md](../planning/pvp-plan.md) rulings 1–24 and its coordinator
defaults, changed during the round by
[round31-plan.md](../planning/round31-plan.md) §6 items 8–16). This file
replaces the PvP transaction of the former `world_zones.md` §4 and §15.

Guiding rule (user): a server where 50 players play smoothly with simple PvP
rules beats one that lags at 10 with perfect ones, and PvE combat must not
notice PvP at all. Code: `mods/PLAYER/grug_pvp` (pure rules in
`rules.lua`); seams in [combat_stats.md](combat_stats.md) §2 "PvP
eligibility and flag".

## 1. Geography

| Ground | `pvp_rule_at` | Effect on the location flag |
|---|---|---|
| A faction's level-1–30 zones and its three capitals (its territory) | peaceful | own faction: clears it; the other faction: flags it ("Enemy Territory") |
| Every level-31–60 zone (the six contested approaches, the four Battlegrounds zones, Ashenward March and Bannerbreak Mesa included) and both dragon islands | contested | flags it ("Contested Territory") |
| Every non-ocean land column at **y = −501 and below** (depth tier T4 and deeper) down to the Nether's border chunk, under any surface zone | contested | flags it |
| Inside a hall of the arena Breach Road (its interior, upper stair and balcony boxes, in 3D; §6.4) | peaceful, the hall's faction | own faction: clears it; the other faction: flags it ("Enemy Territory") |
| **The Nether** (Round 90): everything at and below the border chunk's top, **y = −4993**, under every column, deep ocean included | contested | flags it |
| The Nether's **arrival hall** (its box, in 3D) | peaceful, no faction | clears it for **both** factions ("Friendly Territory") |
| Deep ocean and the dragon channels (above the Nether) | neither | keeps the last value |

- **Depth (round31-plan §6 item 15):** under peaceful land the tiers T1–T3
  (down to y = −500) behave like the surface above: the owners stay
  unflagged, a visitor of the other faction is flagged by enemy territory,
  and the other faction may not dig or build, except that it may gather
  herbs, spices, found food, apples, berries, the wild cooking and alchemy
  sources and the small ground plants (grass, ferns, flowers)
  ([world.md](world.md) R2; Round 88 ruling 6). From T4
  (`CONTESTED_DEPTH_Y = −501`, `grug_mapgen/wp40/zones.lua`) every player is
  flagged by location and every player may dig and place blocks
  ([world.md](world.md) §4c).
- Enemy territory is the other faction's start, home and capital zones
  (`grug_zones.faction_at`).
- **The Nether (Round 90):** one zone answers for it, before every other rule
  (`grug_core.nether.place_at`, read by `rules.lua` `R.zone_answers`); the
  deep rule above thus ends at the border chunk's top. Its arrival hall is a
  class of place of its own: peaceful for both factions, so the location
  flag ends there for everyone. The standing timers stay: the contact and
  the button keep a player flagged for 60 s inside it, a flagged player
  there can still fight and be fought, and an unflagged player in it can
  neither attack out of it nor heal a flagged ally (§2). Leaving it (its
  portal, its waystone, Return Home) asks only the ordinary in-combat check
  (while a creature fights you, 5 s after any other hit, 10 s after PvP contact; Return Home also its own cooldown), nothing special,
  never the flag, so a player still flagged may leave (the user's ruling of
  2026-11-29; [home_travel.md](home_travel.md)). Eligibility by
  faction, the combat logout and the kill credit are unchanged there (§3).

## 2. The flag

- **PvP happens only between two flagged enemy players.** If either is
  unflagged, neither can harm the other.
- A player is **flagged** while any of these holds:
  - **location:** standing on contested ground or in enemy territory (§1);
  - **the button** "Flag me for PvP" (Social tab): 60 s from the press; a
    second press restarts the 60 s;
  - **PvP contact** (§3): 60 s after the last contact.
- **Only own peaceful territory clears the location flag**, and the player
  is safe there once the button and contact timers have run out. Deep ocean
  and the dragon channels keep the last value (sail out unflagged → stay
  unflagged; sail home from an island → flagged until own land).
- No flag modes: no flag by attacking, healing or area effects, no "always
  on", no manual unflag.
- **Death clears** the button timer, the contact time and the location flag
  (respawn is always in own peaceful land).
- The location is sampled **once a second** per player (never on the combat
  path); at join it is recomputed from the position (ocean keeps the stored
  value). Timers are absolute times (`os.time()`), so offline time counts.
  Stored in player meta: the location flag, the button and contact times,
  a pending logout death with its answer on durability (§3) and the counters
  (§5).

## 3. Combat

- **An unflagged enemy is no valid hostile target:** the crosshair shows
  neutral (reason `protected`) and the enemy blocks the ray like a friendly
  player; no swing, no cast and no cost; area effects skip them; casts and
  projectiles re-check at impact.
- **Support is one-way:** an unflagged helper cannot Heal, Shield or Mend a
  flagged ally (Heal's splash included); such a cast is refused with "You
  must be flagged for PvP to support a flagged ally." and costs nothing (no
  self-cast). A flagged helper may support anyone of the own faction; aiming
  at no ally still casts on oneself.
- **PvP contact** is (a) hostile damage that lands between two enemy players
  (HP lost or absorb consumed), for both dealer and receiver, and (b) an
  effective Heal, Shield or Mend cast on an own-faction player who is in PvP
  combat, for the helper. Effects over time count only at application (Mend
  ticks never do). Fighting guards, kings, Generals, captains or any other
  NPC is **never** PvP contact, nor are environmental, arena hazard or
  dragon's-wrath damage.
- **PvP combat** = PvP contact within the last **10 s**. It sets the shared
  combat state for 10 s (`PVP_COMBAT_TIMEOUT`; mob combat keeps its rules),
  which blocks mounting and boats, food, travel home and waystones.
- **Logout in PvP combat while flagged is death.** The enemy players who
  landed damage in the last 15 s and are online get the kill at once, with
  the death message "… fled the fight and fell."; the character starts dead
  at the next login and respawns at home. A disconnect counts
  the same; a server shutdown does not.
- **Kill credit:** every online enemy player who landed damage on the victim
  in the last 15 s gets a player kill; the owner of the lethal hit also gets
  the killing blow (a logout death has none).
- **A PvP death costs no durability** (Round 70): a death counts as PvP when
  an enemy player landed a hit on the victim in the last **30 s**, a window of
  its own beside the 15 s kill credit; the rule and what counts are in
  [durability_repair.md](durability_repair.md) (a character below level 10
  pays for no death at all). A logout death is decided at
  the logout and saved with its mark: `1` (a PvP death, and every mark from
  before Round 70) or `wear`.
- **Flight is unchanged** ([mounts.md](mounts.md) §4): own peaceful land to
  contested ground and back is seamless; enemy peaceful land and the islands
  dismount with the existing warning band. Riding and boats work everywhere
  except in an enemy start town or capital (Round 72, [mounts.md](mounts.md)
  §4.4): no mount or boat is summoned there, and a rider who crosses into one
  is dismounted with one feed line.

## 4. NPCs and the map

- **Guards, royal guards, kings, the Generals, their bodyguards and the camp
  captains need no zone check:** they attack enemy players everywhere and are
  attackable everywhere, whatever the player's flag. Design keeps them out
  of enemy peaceful land; a kited guard is accepted. They give no quests.
- **The NPC's faction decides service, not the place:** quest givers,
  vendors, profession and riding trainers, the Shipwright, innkeepers,
  Housing Stewards, Crownbinders and waystones serve only their own faction; everyone else
  hears "<NPC> I serve only The Accord." (or The Throng), at most once every
  two seconds ([settlements.md](settlements.md)).
- **Map and minimap** show only the own faction's NPC markers. Every
  settlement, the enemy's starts, capitals, villages, outposts and fortress
  included, every king and both dragons are the same for both factions:
  baked into the minimap's image (Round 44 ruling 5, which ended Round 31's
  hiding of the enemy's places) and, since Round 47, markers of the map
  window's settlement, place and boss layers showing both factions (ruling
  5 of the map layers; [world_map.md](world_map.md#map-window)).
- Enemy guards drop War Trophies and heavy cloth only to an enemy player's
  kill (`grug_mobs/guard.lua`).

## 5. Interface

- **The PvP section of the Social tab** (Round 44: one tab with the
  party, no inventory; since Round 67 a card below the party box, since
  Round 76 below the Online Players list on the right, the
  state and the button left, the statistics right; `grug_pvp/page.lua`
  installs it into `grug_parties`'s page): the "Flag me for PvP"
  button; the state — "Safe", "Flagged: Contested Territory", "Flagged:
  Enemy Territory" or "Flagged for N s" (button or contact) — with one
  explanatory line; "In PvP combat: no mount, food or travel." while it
  runs; and **statistics only** (no rank, title or reward):

  | Counter | Counts |
  |---|---|
  | Player kills | participation (§3 kill credit) |
  | Killing blows | the lethal hit |
  | Deaths to players | a death that credited at least one enemy player, logout deaths included |
  | Enemy guards killed | faction guards, royal guards, the Generals' bodyguards |
  | Enemy captains killed | Battlegrounds camp captains and the two war commanders |
  | Enemy generals killed | the two fortress Generals |
  | Enemy kings killed | the six kings |

  The open tab is re-sent only while its text changes, checked once a
  second and since Round 67 at most once per 2 s (the Social tab's limit,
  [parties.md](parties.md)), so a countdown steps by 2 s; the player's own
  press re-sends at once.
- **Status icons** ([inventory_equipment.md](inventory_equipment.md)):
  `pvp_contested` ("Contested Territory" or "Enemy Territory", untimed)
  while the location flags the player; `pvp_tagged` ("PvP flagged") with
  the countdown while the button or contact does.
- **Zone banner territory line** (Round 32, replacing the Round 31
  subtitle): the territory at the player's position, from §1's rule and
  never from the flag ([world_map.md](world_map.md), "Zone and town
  names"): "Friendly Territory" in green, "Contested Territory (PvP)" in
  yellow (contested zones and every land column from y −501), "Enemy
  Territory (PvP)" in red, under the zone name in the same colour; the
  minimap's location line takes the colour too. A player flagged by the
  button in own land still reads "Friendly Territory".
- **Target frame:** an enemy player's line shows "(flagged)" or
  "(protected)" from their own flag; it is red only while both can fight,
  else grey.
- Admin: `/pvpstate [<player>]` (privilege `server`) shows the flag, timers
  and counters.

## 6. PvP points of interest

One fortress per faction and 16 Battlegrounds camps, anchors 101–118
(since Round 58 also the six camps under construction, §6.3, anchors
139–144) placed per world by rules since Round 46 (placement rules, spacing and
protection: [world_zones.md](world_zones.md) §8.5 and §16; garrison and respawn rules:
[world.md](world.md) §4). All are protected POIs with a 10-node margin,
refuse ambient hostile spawns and nudge idle roaming mobs away (a mob in
combat may follow its target in).

### 6.1 Fortresses

| | Accord | Throng |
|---|---|---|
| Name | Ashenward Bastion | Bannerbreak Warhold |
| Zone, position | Ashenward March, east of the middle road | Bannerbreak Mesa, west of the middle road |
| General | General Haldren Ashward | General Grask Oathscar |
| Seat race (registry, General's look) | human | orc |

- **Layout** (49 × 49): a two-node stone curtain wall six high with towers,
  **exactly one gate**, a keep, barracks, the Quartermaster's store, an
  armoury, a drill yard and the waystone pad; faction stone, the seat race's
  timber inside. A 3-wide trail leaves through the gate to the middle road.
  No flight ban over it.
- **Garrison:** 2 gate and 10 inner guards, level-60 elites, each rolling a
  race of the faction (a mixed garrison); the **General** (level-65 elite,
  the seat race's king chassis and kit without the crown, a fixed look in
  the royal tabard, his weapon in the seat king's enchant colours) with
  **2 bodyguards** (level-60 elites, royal-guard rules). Like a king, the
  General holds his seat in the keep (Round 41): he never wanders, faces
  the seat's authored direction and walks back to it after a fight or a
  leash reset; his bodyguards follow him. Guards respawn after
  3–6 min; the General's group returns like a king's (15 min of wall-clock
  time after the General's death).
- **Services:** three protected quest givers (Warmaster, Drillmaster,
  Outrider), one Quartermaster (the faction's general vendor), the
  **waystone** — the faction's seventh of eight ([world.md](world.md) §6). No
  innkeeper: respawn stays in peaceful land. An enemy fortress's waystone is
  inert.
- **The General's drops:** his War Trophies and, on an enemy player's kill,
  a boss's two gear items at item level 65, each blue or gold at even odds
  (Round 33, [items_crafting.md](items_crafting.md) §5.1).
  His bodyguards drop no gear.

### 6.2 Battlegrounds camps

- **Per Battlegrounds zone and faction** one lower camp ("<zone> <Faction>
  Picket", 23 × 23) and one higher camp ("… War Camp", 27 × 27, with
  watchtowers): palisade, faction-cloth tents, a command tent and a shelter,
  gate toward the own continent. 8 camps per faction, 16 in total.
- **Race:** each camp rolls one race of its faction per world (SHA-256 of
  the world seed and the anchor number) and builds in that race's signature
  materials; its garrison is of that race.
- **Levels** from the zone's range: lower camp the bottom three levels,
  higher camp the top three (the 41–50 zones, The Broken Causeway and The
  Shattered Line: 41–43 and 48–50; the 51–60 zones, Gravesalt Escarpment
  and The Skyglass Canopy: 51–53 and 58–60).
- **Garrison:** 4 (lower) or 5 (higher) faction guards at the camp's levels,
  never elite, respawning after 100–140 s; one **named captain** at the
  band's top level, a normal-tier leader with the start-zone leaders'
  factors (1.15 × size, 1.5 × HP), respawning after 270–330 s. 48 captain
  names (one per camp and possible race) and the two Generals are by GPT-6
  Astra (`grug_mobs/data/pvp_names.json`).
- **War commanders** (Round 36, round36-plan.md §2.3): the Throng War Camp of
  Gravesalt Escarpment and the Accord War Camp of The Skyglass Canopy, and
  only these two, also hold a **named war commander**: a level-60 elite with
  the leaders' factors (1.15 × size, 1.5 × HP on top of the elite's), the
  guard chassis, respawning after 270–330 s like a captain and counted as a
  captain on the Social tab. He has no authored socket: he stands five nodes
  beside the captain, across from the camp's west yard post. He is the main
  line's optional party fight in that camp; the captain stays its solo
  target. His name lives in `pvp_names.json` (`commanders`): War Commander
  Greyvow in the Accord camp, War Commander Stonegrudge in the Throng camp
  (the Round 36 story bible). He looks like a guard of the camp's race in
  his faction's colours (Round 54): the armour's cloth parts in his tabard's
  colour and its fittings in its trim, the way the royal armour is coloured
  ([character_visuals.md](character_visuals.md) §3), with his faction's
  tabard (`grug_mobs_commander_<faction>_overlay.png`) on the skin under the
  chest armour.
- Own-faction players find shelter: the guards treat them as friends; enemy
  guards are hostile. Kiting enemy guards to an own camp is accepted.
- **Mining camps too** (Round 58): every camp is also a mining camp of its
  faction's Miner's Guild, with a lift to the rooms of every tier down to
  its zone's (tier 5 in the 41–50 zones, tier 6 in the 51–60 zones), a
  foreman and a camp vendor beside the command tent
  ([settlements.md](settlements.md) "Round 58 mining camps and camps under
  construction"). The garrison, the raid quests and the protection stay as
  above.

### 6.3 Camps under construction (Round 58)

- One enemy camp under construction in each contested level-31–40 zone,
  built by the other faction (by the race of the zone across the front:
  Stormvault Heights, Ashenward March and Glassroot Wilds get an undead,
  orc and troll camp of The Throng; Blackwind Rise, Bannerbreak Mesa and
  Thunderroot Wilds a dwarf, human and elf camp of The Accord), anchors
  139–144, in the zone's highest level third (toward the front).
- A protected POI like a war camp (kind `war_camp`, the 10-node margin, no
  ambient hostile spawns, the idle push; a war camp's icon on the map).
- **Garrison:** 2 gate and 2 yard guards at the top three levels of the
  zone (38–40), never elite, named "Accord Stakeguard" or "Throng
  Stakeguard" by their slot of `data/names.json` (Round 58 GUILDQUESTS), and
  a **named captain** at level 40 (the war camps' captain rules and
  respawns; names in `pvp_names.json`).
- **Nothing of use to the enemy:** no lift, no vendor, no bed (the worker
  tents and their straw mats are set dressing, Round 69).
  The foreman of the own T4 mining camp gives the quest against it
  (`camp_site_raid`: its four guards and its captain, miners_guild.md §11).

### 6.4 The arena Breach Road (Round 85)

The arena on the middle road near the map's centre
([world_zones.md](world_zones.md) §8.6: its site, ground and road;
round85-plan.md rulings 1, 10–13, 19, 21). Every position comes from its
layout (`grug_mapgen/wp40/breach_layout.lua`, published as
`grug_mapgen.breach`); the site differs per seed.

- **Territory:** each hall's **friendly boxes** are its faction's peaceful
  ground, in 3D (`grug_pvp/rules.lua` `R.hall_at`, asked before the zone in
  `R.zone_answers`; the list `world().halls[faction].friendly` of
  `breach_layout.lua`): the **interior** (the closed room behind its sills,
  from the air above its floor to the roof's underside, with the stair's
  lower flight and turn), the **upper stair** under its hood and the
  **balcony** (its deck, the parapet's rail and the air up to the underside
  of its own roof, ending at the barrier's inner face; Round 89 ruling 3).
  The sills and doorways, the hall's roof and the balcony's roof, the
  barrier and the air beyond it, the gate court under the balcony, the
  courts, the galleries, the field and everything outside stay what the
  zone says: contested. The flag rules are §2's unchanged: entering the own hall clears
  the location flag at the next sample, so a player without PvP contact in
  the last 60 s and without a running button is unflagged at once; one who
  comes in from a fight stays flagged for 60 s after the last contact and can
  be attacked inside. An enemy inside a hall is in enemy territory (flagged).
  Area effects reach through walls as everywhere. The zone banner reads
  "Friendly Territory" or "Enemy Territory (PvP)" inside a hall.
- **No guards, no flight rule, no mount rule** in the halls (rulings 10, 12,
  19): an enemy may stand in a hall unharmed; whatever holds for riding and
  flying in the Battlegrounds holds inside. Both roofs are contested ground:
  a player on a flying mount may land and mount there (Round 89 ruling 3).
- **The stair and the balcony** (Round 89, rulings 3 and 4; the approved
  draft `tools/r89_balcony_draft/`): a stair inside each hall climbs by half
  steps, without a jump, from the room's floor along the side wall, turns
  under a hood and arrives at a roofed balcony at roof level that juts out
  of the building toward the road: a deck for two rows of six, a parapet
  (a timber rail a player may stand on), its own roof, solid end walls and a
  closed wall toward the hall's roof, so on foot it is reached only by the
  stair. The Accord's in pale sandstone and slate, the Throng's in timber;
  the same function. No new PvP rule: an enemy in the balcony is in enemy
  territory like in the hall.
- **The barrier** (Round 89, "The barrier"): the balcony's open side is
  closed by one sheet of invisible solid blocks (`grug_mapgen:arena_barrier`,
  45 per hall) directly in front of the parapet, from the deck's floor
  layer to the roof's underside, between the end walls. Nobody walks,
  jumps, falls or flies through it, in either direction; a client points
  nothing on it (no outline, no dig, no punch or placement through it), and
  every server ray (the combat and aiming rays, heals and skill targets,
  mob sight and their shot locks, blink, the area anchors) stops at it as at
  a wall, so no shot or spell is aimed and no projectile launched through
  it; a homing projectile already in flight follows its target wherever it
  goes, through the barrier as through every wall. Light and sight pass:
  spectators see the fight, and nametags stay
  visible (shown by distance alone, 25 to 30 nodes:
  [combat_stats.md](combat_stats.md) §6). Area effects reach through
  it like through every wall (above).
- **Waystones:** one ordinary waystone per hall, the eighth of its faction's
  network ([world.md](world.md) §6), discovered by visiting like every other,
  with the Expeditions tab: **Breachward Hall** (The Accord, the east hall)
  and **Breakfang Hall** (The Throng, the west hall). Ids
  `breach_road_accord`, `breach_road_throng`.
- **Protection:** the whole site (the footprint's bounds from 10 below the
  datum to 35 above it) is a world-protection box of kind `arena`: nobody
  digs or builds there ("Arena – protected"), and a world alteration guard
  keeps fire, explosions, liquids and growth out of the same box
  (`grug_core.world_alterable`).
- **No hostile spawns, no quest content** (ruling 13): no ambient
  non-critter mob spawns on any column of the footprint and its fringe (the
  hull's bounds grown by the blend's reach); the spawn-region builder puts no
  camp, leader or quest place on a cell that meets that rectangle
  ([spawn_regions.md](spawn_regions.md)), and the POI placement keeps a
  rare's patrol points off it. Mobs may walk in.
- **Name:** "Breach Road" on the location line over the footprint and as a
  marker of the map window's Places layer (the clash sites' crossed swords;
  the PvP layer until Round 88).

## 7. Quests

- **Player kills are never quest objectives** (players may be offline); PvP
  quests target enemy garrisons: guards, captains and the two war
  commanders within a camp's area.
- **PvP quests start at level 41** ([progression.md](progression.md) §4)
  and, since Round 65, open at 39 like every quest (acceptance at quest
  level − 2; the user, 2026-10-27).
- Per faction 12 fortress quests: one **solo** raid per enemy camp (8: the
  camp's guards and captain), three ordinary fortress quests and one entry
  quest from an outpost of the fortress's zone
  ([quests.md](quests.md#pvp-fortress-quests)).

## 8. Not built

Dropped with the Round 31 rules (pvp-plan §3): the four-row peaceful
transaction and tagging by attack, the blocked-swing cadence cost, the AoE
snapshot, synchronous zone checks per hit, the forced 60 s tail on leaving
contested ground and the "Contested Territory" rule for safe enemy visitors.
The scripted war-front battles of [world_zones.md](world_zones.md) §16 stay
after V1 (WP42).
