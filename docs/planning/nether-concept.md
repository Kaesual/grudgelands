# The Nether: concept of the first version

The record of the design discussion of 2026-11-29 between the user and the coordinator.
It replaces the direction of 2026-08-06 (island crossings as a travel layer) for the first
version. Rounds 90 and 91 built the first two parts; what is built is described in
[world.md §10](../design/world.md#10-the-nether), which outranks this file where they
differ. For Round 92 this file stays the plan's source.

Lines marked **Ruling** are the user's decisions of 2026-11-29. Lines marked **Proposal**
are the coordinator's and stand until the user rules otherwise. §11 lists what is open.

## 1. What it is

A demonic dimension below the world, the place the main line's last lines point to
([story.md](../design/story.md)): a large, branching cave land in the manner of a hell.
Sulphur, poisonous gas, lava, and poisonous water in green or purple that a boat crosses
and a swimmer takes damage in. It is an open-world Expedition in spirit: authored rules,
generated ground, fought through by a group, with a boss at an unknown place.

**Rulings:**

- Level 60 players only. Its mobs are level 65, some of them elites; its boss is level 70.
- Nobody settles there: no claims, no homes. The Nether is reset independently of the
  overworld map, as often as wanted (§3).
- It may be limited in size in the first version (no forced bound on x and z, §3) and has
  its own map generator, active only there.
- It is contested ground and every player in it is flagged for PvP automatically. The one
  exception is the arrival hall (§2): it is the respawn point for a death in the Nether,
  and therefore protected, friendly territory for both factions. No mob spawns in it.
  (An earlier ruling of the same day left the hall unprotected; the respawn changed it.)
- No mounts in the first version.
- Its map is empty: the minimap and the atlas show nothing there.
- Nothing can be dug in the first version, and the only thing a player places is a torch.
  Every place without lava is dark; there is a lot of lava. (Replaced by the user's
  ruling 18 of 2026-12-01: sparse, faint glowing rock is part of the layout, darkness
  still prevails; [round90-plan.md](round90-plan.md#after-the-first-test-2026-11-30).)
- A first exploration to the boss cave takes a group 45–90 minutes. (Dropped by the
  user's ruling 2 of 2026-11-30: the time to the altar is no target and no measure.)

**What the levels mean today:** a player's damage against a mob above their level is
multiplied by `max(0.25, 1 − 0.05 × gap)` ([combat_stats.md §2](../design/combat_stats.md)):
0.75 against the level 65 mobs and 0.50 against the level 70 boss. The Nether's numbers are
tuned on top of that, and the 45–90 minutes are measured with fighting, wrong turns and
regrouping, not as walking time.

## 2. Getting in

**Rulings:**

- The entrance is at the rift, the main line's finale site where Isquarre the Tithe-Eater
  falls ([world.md §4b](../design/world.md)): a **portal** close to his spawn point, far
  enough from it that nobody has to defeat him each time to pass.
- A player must have defeated Isquarre the Tithe-Eater at least once (the user's ruling
  of 2026-12-02, replacing "the Isquarre quest finished": "Level 60 + Isquarre defeated
  once; that is better than the full quest line"). To anyone else the portal shows a hint
  naming what is missing. Level 60 is required as well (§1).
- A death in the Nether respawns in the arrival hall. The hall is protected: friendly
  territory for both factions, and no mob spawns there.

**Proposal:**

- The portal is placed at the site at runtime, once per world and recorded, as the crack
  was (`grug_mobs/rift.lua`), so the overworld needs no map reset for it. The arrival is
  validated like any teleport, and the same portal in the hall leads back up.
- **A hall that is peaceful for both factions is new.** Today a place is peaceful for one
  faction and enemy territory for the other, the arena's halls included
  ([pvp.md §1](../design/pvp.md)); the hall becomes a new class of place that clears the
  location flag for both. The standing timers stay: a player keeps the flag for 60 s
  after the last PvP contact, so the hall is no instant escape from a fight, and an
  unflagged player can neither attack out of it nor heal a flagged ally
  ([combat_stats.md](../design/combat_stats.md), PvP eligibility). Respawn in peaceful
  land, the standing rule, holds.
- The hall has several exits, as the arena's halls taught: an enemy at one door must not
  hold the room.
- **Return Home** is the second way out, under its standing rules: alive, outside combat,
  its 30-minute cooldown ready ([home_travel.md](../design/home_travel.md)). It is not a
  rescue from a fight.

**Story (the user):** defeating Isquarre makes a player immune to the effect of the
branded coins. That is why a player can pick the coins up in the Nether and use them (§8).

## 3. The dimension and its reset

**Ruling:** the Nether is reset in a short weekly maintenance window, with the server
stopped: the Nether's map blocks are deleted from the PostgreSQL map and the Nether comes
back with a new random layout. Not at runtime: deleting a growing Nether block by block on
a live server does not scale. The overworld map stays. A map reset thus has two
dimensions from now on, and the overworld can be kept while the Nether is reset.

**Placement and operation** (rulings marked; the rest are proposals):

- **Ruling:** the Nether lies under the world. One whole map chunk of indestructible rock
  is the border, and the Nether begins below it. Every bound of a Nether level lies
  exactly on a map chunk border. With the world's chunk size of 5 map blocks a chunk is
  80 nodes high and its borders lie at y = 80k − 32: a border chunk near −5000 is
  y = −5072 to −4993, and the first level begins at −5073. A level may be large, a few
  thousand nodes high: the first is 36 chunks, down to −7952 (ruling), which leaves room for
  later levels; the map reaches down to
  about −31000. T6 rock and mining ([world.md §4c](../design/world.md)) end at the
  border chunk instead of the map floor.
- **Ruling:** no forced bound on x and z; the Nether uses as much room as it wants.
- **Ruling (direction):** the normal generator stops at the border; below it only the
  Nether's generator decides. The band is solid **brimstone**, indestructible for now,
  and the labyrinth's caverns and tunnels are cut into it. Brimstone can become mineable
  later; the border chunk's rock never does.
- **Ruling:** whether an existing world holds blocks that deep does not matter. The first
  release is a partial map reset: the border chunk and everything below it are deleted.
- What follows (proposal): the engine cannot switch its generator off by depth (dungeons
  have a depth setting, caves and ores as configured today do not), so "stops" means that
  the Nether's pass writes every chunk at and below the border whole: the border chunk
  all indestructible rock, a Nether chunk all brimstone and then the cut. Nothing native
  survives there, no cave that would open an unplanned way into the labyrinth, and the
  result does not depend on the native generator's settings. The price is one full write
  per chunk, also for chunks the layout does not touch; Round 90 measures it.
- The engine's PostgreSQL map stores a block's position in columns, so deleting a band
  is one statement over a range of y. Emptying the map is the platform's job today (the
  map reset of the [upgrade contract §1](../technical/upgrade-contract.md#1-four-outcomes));
  the Nether reset is a second, smaller operation of the same kind, and needs the same
  for a world on SQLite.
- The game follows the map reset's pattern
  ([upgrade contract §3.1](../technical/upgrade-contract.md#31-setting-and-records)): a
  platform-owned setting that the platform raises after the delete, a **Nether record**
  in the world's mod storage, and a record on each character. A setting above the record
  triggers the Nether's world part at that start: Nether-bound state is cleared (placed
  torches' records, mob, mini-boss and boss state, any stored position), and the
  generator takes its layout seed from the world seed and the new record. A character
  whose record is below the world's is moved out at its next join, before movement or a
  mount is restored: nobody wakes up inside new rock.
- The map lives in PostgreSQL and mod storage in SQLite, so the two steps are never one
  transaction, and the game cannot see which rows the platform deleted. The operation is
  therefore specified with the platform as the map reset was: its order, what a repeat
  after a failure does, and that the server does not start in between. A delete without
  the raised setting gives the old layout back without its torches, with stale state
  beside it; a raised setting without the delete leaves seams between old and new ground.
  Neither is acceptable.
- **The first release** is the partial map reset above. The
  upgrade contract gets a new outcome beside its four (a Nether reset: the band emptied,
  the overworld kept), and the first Nether version declares it. A full map reset
  includes a Nether reset.
- **Later, "the seven hells"** (the user): deeper levels, each harder and unlocked once by
  conquering the one above. Each level is its own y-band, and the generator takes the
  level as a parameter from the start. Not planned further here.
- **One boundary for every system.** Everything below the border chunk's top is one zone that every rule asks the same
  way, on arrival and on reconnect. Without it the standing rules reach the Nether by
  accident: the deep contested rule lets both factions dig and place below y = −501,
  and the surface zone above a place would still name its level, owner and map. What the boundary switches:
  the automatic flag; no digging, torches as the only placement; no flight; no ordinary
  spawn rows and no depth arrivals ([biomes_mobs.md §4.1](../design/biomes_mobs.md)); both
  map views blank, and no arrow of a party member in the Nether on a map outside it
  ([world_map.md](../design/world_map.md)). What it must not change: PvP eligibility by
  faction, the combat logout, and who a kill belongs to when lava, gas or poison finishes
  a player whom an enemy brought low ([pvp.md](../design/pvp.md)).
- Whether the band is generated while players explore or pregenerated in the maintenance
  window is decided by a measurement: the generator is Lua, and the server runs one
  emerge thread ([upstream workarounds](../technical/upstream-workarounds.md)).

## 4. The map generator

**Ruling:** a generated graph. Caverns are its nodes and tunnels its edges; the network is
three-dimensional, large and confusing, never flat. It uses stairs as the Expeditions do,
for good terrain shapes. It is a labyrinth without a rule for finding the boss: the boss
is found by searching. Places of interest and mini-bosses change their places with every
reset.

**Ruling, the one rule of orientation:** every lava channel flows away from the entrance.
Following lava upstream always leads back to the entrance.

**Proposal:**

- The entrance is the highest point. The lava channels form a network that descends from
  it. Not every tunnel carries lava: the dry tunnels and the poison-water stretches are the
  real maze, and a player who finds lava has found a way home.
- The channels end in several lava lakes. Each has a plateau; only one carries the altar
  (§8). A found lake does not give the boss away.
- Many loops and cross connections over several levels: shafts, spiral ramps, and
  galleries that look down into the cavern below. A tree would be a row of dead ends.
- The Expeditions' floor rules carry over
  ([expeditions.md §1](../design/expeditions.md#1-the-set)) per floor: every change of
  height on a way is a stair, free height for the tallest mob, and no pack that can be
  walked round inside its own cavern (a loop around a cavern is the maze's point, not a
  way round a pack). "One walking surface per column" cannot hold for the whole Nether:
  galleries and spiral ramps lie over other floors, and the Expeditions' walk grid stores
  one floor per column
  ([template format](../technical/expedition-template-format.md)). The rule becomes one
  surface per column *of a floor*, and the Nether needs its own walk data.
- The upstream rule is a guarantee, so the generator proves it: beside every lava channel
  runs a bank a player can walk upstream, past every fork, lava fall and lake, up to the
  entrance.
- Cavern types, each with one theme, never two alike side by side: a poison lake crossed
  by boat, a lava-fall hall, a statue gallery, a worm field, a sulphur grotto with gas.
- The layout is computed once per Nether record on the server and handed to the mapgen
  environment, as the overworld's road and capital layouts are; noise shapes only the
  walls.

## 5. The environment

- **Lava** lights the place and marks the way home. It stays where the generator wrote
  it, under the same guard that holds the Expeditions' lava. (Built otherwise in Round 90:
  Nether lava is a node of its own that never flows, no guard is involved; glowing rock
  lights the place faintly too.)
- **Poison water** (green or purple): a boat crosses it, a swimmer takes damage. Damage
  throws a rider out of a boat already, so mobs that attack boats make a crossing tense.
  What boats are today ([boats.md](../design/boats.md)): they need water-group nodes,
  carry their one owner, allow no attack from the seat, and cannot be summoned in combat.
  A thrown-out rider is therefore swimming in poison, in combat, without a boat: every
  poison lake needs a bank a swimmer reaches alive.
- **Gas** (proposal): clouds that are harmless or a nuisance until fire lights them, for
  players and mobs alike. A group can use that, and can be caught by it. (Replaced by the
  user's ruling 13 of 2026-11-30: a burst hurts players only.)
- **Darkness and torches:** torches are a player's light and their way marks. **Ruling:** an enemy may remove
  them, and there is no limit per player (replaced on 2026-11-29: everyone places and
  removes any torch, round90-plan.md §2.4). A reset clears them. The Nether's mobs are placed by the
  generator's layout, not by the light-bound spawn rows, so a torch keeps nothing away.
- **No digging, no building.** Later, parts may become mineable. Proposal for that later
  step: veins of a Nether material in solid rock, not freely mineable ground.
- **Terrain is never damaged** by an explosion or fire there either: such effects hurt
  creatures only.

## 6. Places of interest

**Ruling:** the Nether needs places of interest that fit its style. **Proposal**, set by
the generator as special graph nodes:

| Place | Idea |
|---|---|
| Counting house of the Undertithe | a ruin with desks and coin stacks; ties to the branded coins |
| Gargoyle cathedral | a hall of statues, some of them alive |
| Worm nest | a cavern riddled with holes, with brood |
| Sulphur geysers | a field of gas bursts in a rhythm to be timed |
| Bone bridge | a narrow crossing over a poison lake; an ambush place |
| Hall of Voices | the succubi's place, the only quiet one, and suspicious for it |

## 7. Mobs

All new, with new abilities, on the themes of poison and fire. **Ruling:** GPT-6.2 Astra
designs how they look; the mechanics are developed by the coordinator together with Astra.
**Ruling:** succubi are not sexualised. Clearly female, never erotic: no large breasts, no
revealing clothing.

Mechanics as a basis for that discussion (**proposals**):

| Mob | Idea |
|---|---|
| Worm or serpent | lurks in holes in floor and wall, breaks out after a warning (tremor, dust), spits poison. A fixed lurker is far cheaper than a long crawling body |
| Gargoyle | sits as a statue among real statues, nearly invulnerable as stone, attacks once the group has passed |
| Winged demon (elite) | a large, muscular humanoid; a charge and a wing gust with knockback. At lava and poison edges a player's position becomes the main thing |
| Succubus | a ban: the player is drawn to her and cannot attack until a companion hits her or the line of sight breaks; life drain. Survivable alone |
| Sulphur imp | small fodder that explodes in gas; keeps the gas and fire system alive |

**Mini-bosses (ruling: they exist and move with every reset).** Proposal: one per family,
the worms' brood mother, a pair of gargoyle wardens, the succubi's matron and a winged
collector. Each drops a large bundle of coins, about half a summoning.

**The meshes are new ground.** The game's creature meshes are animated models taken from
other projects, most with our own textures. The humanoids (bandits, guards, kings) use our
NPC model, which our generator derives from the engine game's character model: it keeps
that model's body, skeleton and keys and appends boxes, polygon parts, bones and clips
(`tools/r33_c3/gen_cloak_model.py`, `grug_visuals/LICENSE-media.md`). The game has never
built a creature's skeleton, weights and clips from nothing. Whether the Nether's mobs
reuse shipped rigs, get models of their own, or both, is the first question of Astra's
design lane.

## 8. The boss

**Rulings:**

- A boss that outshines every boss so far, with new abilities and new fight concepts.
  Direction of the look, not final: a large, fat demon with a double axe or a whip, living
  in a lava pool.
- Players summon him; nobody waits for a respawn. Nether mobs drop the branded coins (or a
  currency of the Nether's own). An altar stands on a plateau in a lava lake. Offering
  10 or 20 coins there raises a column of lava in the middle of the lake, and the boss
  steps out of it to collect. He is surprised to find humanoids and attacks them.
- The fight is sized for four players.
- **The arena is cut off while the fight runs.** The altar's plateau is large enough to
  fight on. The way to it is a narrow path only a few nodes above the lake. When the fight
  starts, the boss raises temporary "demonic lava" over the path. It cuts off the group's
  retreat and keeps the other faction out.
- He places temporary lava sources whose lava flows and vanishes again after 10–20
  seconds. Ground effects and adds are possible.

**Proposals:**

- Demonic lava is a node of its own, spread and removed by script on an exact clock, in a
  bounded number of cells, restoring what lay under it, also after an unload or a restart
  in the middle of a fight. The expectation that the engine's own liquid flow is too slow
  and too loose in its timing is not measured; the lava guard holds ordinary lava still on
  purpose (`grug_core/lava_guard.lua`).
- The plateau has relief: terraces and channels of stairs, so that the lava runs in
  courses and the group moves uphill. The arena is part of the fight.
- The plateau lies farther from the lake's shore than the longest bow or spell reaches;
  otherwise the cut-off protects nothing.
- An enemy who hid on the plateau before the summoning is shut in with the group. That is
  PvP: the group secures the plateau first. Boss loot never lies on the ground, so a group
  caught on the way out loses none.
- The coins are spent by the summoning, also when the group dies. A dead player does not
  come back into the fight.
- **The encounter's boundary is Round 91's to specify.** Four is the balance target, not
  a cap: a party holds ten ([parties.md](../design/parties.md)), and whoever hits the boss
  joins his ledger (`grug_mobs/bosses.lua`). To settle: who counts as inside when the path
  closes, and whether more than four may be; a player who logged out on the plateau and
  joins after the closure; two offerings at once; ways across that are not the path (a
  teleporting ability, a ledge, healing from the shore, a crossing paid in health); what a
  wipe cleans up and that an offering is paid exactly once; the personal lockout; and
  whether a death to his lava counts as a death in the encounter (the ledger's rule looks
  at the killer today). The dragon arenas are the model: a player outside the arena is
  never targeted and holds no threat ([world.md §4b](../design/world.md)).
- **Debt as a mechanic,** from the story (he is the creditor whose collector Isquarre
  was): certain hits add stacks of debt, at intervals he collects with damage per stack,
  and a stack is paid off at a place in the arena or by an add's death.
- The lake changes between lava and poison in phases, and with it his abilities and the
  safe ground.

## 9. Rewards (later)

**Ruling (direction, not built with the first version):** a new Nether material named
"demonic …", and demonic armour pieces of a new tier T7 from the level 70 boss, with a look
players get nowhere else. The pieces may bring new meshes on the player model (for example
spiked shoulder pieces); Astra works on them in parallel.

**Notes:** T6 has no ore of its own ([expeditions.md §1](../design/expeditions.md#1-the-set)),
a natural place for the Nether's material. "T7" exists today as the item-level band 61–70
(boss drops and crowned items, [item_tiers.md](../design/item_tiers.md)); what is new is a
seventh *material and armour* tier, worn by level 60 characters. A crowned T6 item reaches
item level 70 today ([items_crafting.md](../design/items_crafting.md)), so the demonic
pieces must lie above that or pay in another way. The player models already carry shoulder elements up to a spike
([character_visuals.md](../design/character_visuals.md)). Proposal for the material's
name: Demonic Brimstone.

## 10. Rounds

**Proposal:** three rounds. Astra's design lane for mobs, mini-bosses and the boss starts
before the first (lane NETHERDRAFT); the armour's design is a lane of its own, started
once the creatures' look is picked, so that the armour follows it.

| Round | Content |
|---|---|
| 90 | the border chunk and the brimstone band, the generator, the Nether record and reset, the entrance at the rift, the environment (lava, poison water, gas, darkness, torches), the zone's boundary, two mobs and one mini-boss with a reward, so that the first version already pays for a visit |
| 91 | the other mobs and mini-bosses, the coins, the altar and the boss |
| 92 | the demonic material and armour with new meshes, priced against what Rounds 90 and 91 pay |

**Before Round 90 commits to its plan, three things are prototyped or measured** (the
review of 2026-11-29):

1. **The reset operation with the platform:** the band, the delete, the setting, a repeat
   after a failure, the first upgrade's outcome (§3).
2. **One stacked junction:** a gallery over a cavern with a spiral ramp, a lava channel
   with its upstream bank through it, generated from a layout handed to the mapgen
   environment across a chunk border; the widest mob chases and returns over its stairs.
   Measured there: the layout's size, generation stalls with one emerge thread, and a
   large lit cavern's frame times on the desktop and the web client. That decides
   generating while exploring against pregenerating (§3).
3. **One hazard crossing:** scripted lava with its restore, a gas cloud lit by fire with
   a bounded chain, a boat on poison water with a rider thrown out, a torch's light and a
   warning's visibility in real darkness, and a sideways pull on a player around stairs
   (the Kraken pulls downward today, `grug_mobs/kraken.lua`), with a timed release for a
   player alone.

## 11. Open

- What a player alone finds worth doing there: a coin-bearing goal within reach of one
  player, and the walk back.
- The old direction's open points
  ([TODO-design-nether.md](../../TODO-design-nether.md)): the Nether dragon lord was V2's
  capstone boss; the portals and island crossings. They are settled or dropped when
  world.md §10 is rewritten.
- The demonic pieces' equip requirement and item level (§9).
- What a torch costs in the Nether (the ordinary torches, or one of its own).
- The currency: the branded coins themselves or one of the Nether's own; the price of a
  summoning; whether a failed fight spends it.
- Generating while exploring or pregenerating in the maintenance window (a measurement).
- The Nether's size in nodes, from the 45–90 minutes of §1 and a measured walking pace.
- The mob meshes' route (§7).
- The platform side of the Nether reset (the stack's maintenance window and its delete).
