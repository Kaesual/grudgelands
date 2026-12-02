# Round 90 — The Nether, first version

**Built 2026-11-29 to 2026-12-01** ([Completion](#completion-2026-12-01)) on the local
branch `round90`, after Round 89.2 (0.89.2), which was merged into it: the planned lanes,
then after the user's two tests the lanes of [After the first test](#after-the-first-test-2026-11-30)
(FIGHT, SKIN, PACK, LURK, GEN2 and two small follow-ups). It lands on main after the
user's acceptance, and the Nether reaches production only once Rounds 90–92 are
finished and accepted (the user, 2026-11-30). Release 0.90.0, a **Nether reset** (new,
§3.1). The round builds the ground of the Nether and a first reason to go
there: the band under the world and its generator, the reset, the entrance at the rift,
the environment, the zone's rules, two mobs and one mini-boss. The other mobs, the coins'
altar and the boss follow in Round 91, the demonic material and armour in Round 92.

Source: [the Nether's concept](nether-concept.md) (rulings and proposals of 2026-11-29).
This plan does not repeat it; §2 lists what was ruled or measured since.

## 1. Lanes and waves

| Wave | Lane | Deliverable |
|---|---|---|
| 0 (done) | NETHERDRAFT, PROTOJUNCTION, PROTOHAZARD | Astra's creature draft and the two prototypes (§2.2, §2.3). |
| 1 | ZONE | The Nether as one zone every system asks (§3.2), and the rules it switches. |
| 1 | RESET | The Nether record, the setting, the character's relocation, the upgrade contract's new outcome. |
| 1 | GEN | The border chunk, the brimstone band and the generator with its layout, walk data and proofs. The only lane that touches `mods/MAPGEN`. |
| 1 | HAZARD | Nether lava, poison water with the boat, gas, darkness, the torch rule, the Nether's mood. |
| 1 | MODEL (Astra) | The three picked creatures as game-ready models with textures and clips, loaded once in the engine. |
| 2 | ENTRY | The portal at the rift, its gate, the arrival hall as a protected place, respawn, the way back. |
| 2 | MOBS | The two mobs and the mini-boss: mechanics, placement from the layout, the reward. |
| 3 | SIZE | The level's size and content tuned to the 45–90 minutes, the Nether's seed check, the performance report. |
| last | D | The round's records, world.md §10 rewritten. |

Not in this round: the other three mob families and mini-bosses, the coins' altar, the
boss and his scripted lava (Round 91); demonic material and armour (Round 92); mining in
the Nether; mounts.

## 2. User rulings

1. **The concept's rulings stand** ([nether-concept.md](nether-concept.md) §1–§8): level
   60, mobs 65, contested and auto-flagged, the protected arrival hall for both factions
   as respawn point with no mob spawns, no mounts, blank maps, no digging, torches only
   (an enemy may remove them, no limit), the portal near Isquarre's spawn point behind
   the finished Isquarre quest, the border chunk y = −5072..−4993 and the first level
   down to −7952, no forced x/z bound, brimstone, the weekly reset with the server
   stopped, the generated 3D graph with stairs, lava flowing away from the entrance,
   places of interest and mini-bosses that move with every reset, succubi never
   sexualised.
2. **The creature draft** (the user, 2026-11-29, on NETHERDRAFT's pick page): the five
   mob families and four mini-bosses are good as a first version (Suturemaw, Latchstone,
   Bankbreaker, Stillvoice, Wickling; Cradleback, Lintel Wardens, Widow of Echoes, Plumb
   Collector). Both first boss designs were rejected as jumbled; the direction "a large,
   fat demon with a double axe" stays. Astra's second pass offers three takes (Yokehorn,
   The Last Candle, The Hollow Hand): **the user's pick is open** and belongs to Round
   91.
3. **Measured by the prototypes** (2026-11-29; proposals from them are in §3):
   - The full overwrite of every chunk at and below the border works and leaves nothing
     native, the chunk's shell included; it cannot be skipped (native caves write lava
     into air). Our pass costs about 31 ms per chunk, 22 ms with a fast path for chunks
     the layout does not touch; a chunk is done about 65 ms after its request against
     28.5 ms in the unchanged game (comparisons under shared load).
   - The engine's light is correct at once. The layout crosses to the mapgen
     environment in one payload (300 junctions: 203 kB). The result does not depend on
     the order chunks are generated in.
   - One emerge thread generates 15–20 band chunks a second: **the Nether is generated
     while players explore**, not pregenerated (the user saw good frame rates in the
     prototype's lit cavern and walked its spiral ramp well).
   - Engine lava does not stay where the generator writes it (the falls flowed and
     covered the bank), and it cannot serve as temporary lava.
   - A seated boat rider takes no damage from poison water, but any loss of health
     except a fall throws a rider out today, a gas burst included.
   - A sealed cavern has light 0 and a torch gives 12. The minimap shows the surface
     down there today, and the ordinary deep spawns reach the band (the user was killed
     by them in the prototype).
   - A sideways pull works reliably with a carrier the player is attached to, over
     stairs and ledges and at 150 ms; impulses fall short.

4. **Ruled on the plan's open points** (the user, 2026-11-29):
   - the round builds **Suturemaw, Wickling and Cradleback**;
   - a torch in the Nether is the ordinary torch;
   - damage from a hazard does not throw a rider out of the boat, only an attack does;
   - poison water costs a swimmer 5 % of maximum health a second, and every point of a
     lake lies within 12 nodes of a bank or stair;
   - the round's reward: the mobs already drop branded coins, one a mob and ten the
     mini-boss, kept for Round 91; the mini-boss also drops an item of the boss-drop
     band once per player and reset;
   - the boss is **Yokehorn** (Round 91).
   - **torches (2026-11-29, during wave 1):** everyone may place and remove torches in
     the Nether, whoever placed them and of whichever faction, the arrival hall
     included. This replaces the concept's "an enemy may remove them" wherever this
     plan repeats it (item 1 above, lane HAZARD);
   - **the Nether reset is triggered by hand (2026-11-29, during wave 1):** no automatic
     weekly job for now; the user wants no automatic server resets. The operation and
     the game's side are unchanged, the platform runs it on the operator's word (and
     once with the first Nether release). Where this plan says "weekly", read "at each
     Nether reset".

**Open before RESET can finish:** the platform's answers on the Nether reset
(`platform-message-draft.md` in the round's private folder). The other lanes do not wait
for them.

## 3. Shared conventions

Coordinator defaults unless marked; a lane that finds a reason against one reports it.

### 3.1 The Nether reset

- Setting `grug_reset_nether` (platform-owned, int, the shape of `grug_reset_world`);
  world record in `grug_core`'s mod storage, character record in player meta; a setting
  above the record triggers the world part at that start, and a raised `grug_reset_world`
  counts as a Nether reset too.
- The band in map blocks is `posy <= -313`. The declaration
  (`tools/web_data/upgrade.json`) gains a list `nether_reset` beside `map_reset` with a
  schema bump, and `tools/check_upgrade.py` learns it. Both follow the platform's
  answers.
- Every lane that stores state bound to the Nether registers its clear with RESET's
  hook in the same change (the rule of
  [upgrade contract §3.4](../technical/upgrade-contract.md#34-adding-map-bound-state)).
- The layout seed comes from the world seed and the Nether record, nothing else.

### 3.2 The zone

One function answers "is this position in the Nether, and in which place of it"
(`nether`, `hall`, `border`), from y alone plus the layout's hall box. Every rule asks
it; nobody compares y on their own. ZONE owns the function, each lane its rule's use.

### 3.3 Nodes and sizes

- **Nether lava is not a liquid**: a node of its own with lava's light and damage that
  never flows (the generator's channels, falls and lakes). The lava guard is not
  involved.
- Brimstone and the border rock are not ground content, cannot be dug and are not
  alterable by anything.
- Ways are **4 nodes high** (the tallest ordinary mob of the cast is 3) and ramps and
  tunnels **at least 3 wide**; the working body for walk proofs is 2 wide and 3 high.
- Walk data is one grid per floor in the Expeditions' format plus links where floors
  meet; the layout graph serves long-range routing.
- Mobs are placed by the layout. No spawn row and no depth arrival reaches the band.

### 3.4 One hit box

A mob has one selection box today, and the round keeps that. Where the draft says a
creature "exposes" its throat, neck or belly, the game builds it as a **state of the
whole mob**: a window in which it takes full or raised damage and outside which it takes
little, shown by the pose, and where the draft asks for a side (behind the raised wing,
past the pedestal) as a check of where the attacker stands relative to the mob's facing.
No second hit zone and no attached target entity.

### 3.5 The contracts of the round's start

The round branch carries three small pieces before any lane starts, so the parallel lanes
code against one shape and never create the same file:

- `grug_core.nether` (`mods/CORE/grug_core/nether.lua`, pure, also loadable in the mapgen
  environment): the band's constants, `place_at(pos)` and `set_hall(box)`. ZONE owns it.
- `grug_core.nether_reset` (`nether_reset.lua`): `applied`, `pending()` and
  `clear(owner, fn)`, the shape of `grug_core.map_reset`. A stub until RESET fills it.
- The mod `grug_nether` (`mods/ITEMS/grug_nether`): `rock.lua` (GEN: `grug_nether:brimstone`,
  `grug_nether:border_rock`) and `hazards.lua` (HAZARD: `grug_nether:lava`,
  `grug_nether:poison_water_source` and what else hurts). Stub registrations until each
  owner replaces its file.

### 3.6 Names

Player-facing names of Astra's cast are proposals until the user confirms them; ids are
neutral (`grug_mobs:nether_worm`, …) so a rename costs no migration.

## 4. Lane goals

**ZONE.** The function of §3.2 and what it switches, each with its fixture: the automatic
PvP flag below the border and its end in the hall; the hall as a place peaceful for both
factions (a new class beside per-faction peace; the 60 s after the last PvP contact and
the rules against attacking out or healing a flagged ally stay); no dig and no placement
but a torch; no mount and no flight; no ordinary spawn rows and no depth arrivals; both
map views blank and no arrow of a party member across the border; the deep contested
rule and T6 mining end at the border chunk's top. What must not change is tested too:
PvP eligibility by faction, the combat logout, and a kill's owner when the environment
finishes a player an enemy brought low.

**RESET.** §3.1 after the pattern of `grug_core/map_reset.lua`: the records, the world
part with a hook other mods register clears on, the character's relocation at the next
join before movement is restored (to the capital's respawn, never into rock), the
contract's fifth outcome written with the platform's answers, the declaration, the
check, and a test in the manner of the map reset's (a world with a generated band, the
band deleted and the setting raised, a boot, the checks; also each half alone, which
must be reported loudly rather than played on).

**GEN.** From the prototype's probe to the generator: the full write with the fast path;
a layout computed once per Nether record in the main environment (a graph of caverns
and tunnels over several floors, loops and cross connections, shafts, spiral ramps,
galleries; the entrance highest; lava channels that descend from it to several lakes,
one of which keeps a plateau reserved for Round 91's altar; poison lakes; dry maze;
cavern types never alike side by side; places of interest and mini-boss sites as graph
nodes; the arrival hall with several exits); the rasterizer; the walk data; mob and
mini-boss placements as data for MOBS. Proofs on generated layouts, as fixtures over
several seeds and records: every height change on a way is a stair, the working body
passes every way, no pack can be walked round inside its own cavern, every lava channel
has a bank that walks upstream to the entrance, every poison lake meets ruling 4, the
hall's exits are distinct. The level takes its number as a parameter. Size comes from
SIZE; GEN starts with a level a group crosses in minutes.

**HAZARD.** Nether lava (§3.3); poison water on which the shipped boat floats and a
swimmer is hurt, with ruling 4's change to what throws a rider out; gas clouds that fire
lights, bounded as the prototype's (a cloud bursts once per chain, a cap on the chain),
hurting players and mobs alike and never terrain; the torch rule (placed and removed
by anyone, §2.4; a mob's script may remove one too); the
Nether's own mood (sky, fog) in place of "underground". Scripted temporary lava is Round
91's; the prototype's journal design is its starting point.

**MODEL (Astra).** The three picked creatures from the draft as models the engine loads,
with stand, walk, attack and die clips and original textures, from a committed script
with a check; each loaded once in the engine with its collision box, by a probe. No
change to the picked look without the user.

**ENTRY.** The portal at the rift, placed at runtime once per world and recorded; the
gate (the finished Isquarre quest and level 60, a hint otherwise); arrival in the hall,
validated like any teleport; the same portal back up; respawn in the hall after a death
in the Nether; Return Home under its standing rules; a reconnect below the border; the
character moved out after a reset (with RESET).

**MOBS.** The picked mobs and the mini-boss with the draft's mechanics as their basis,
tuned with the coordinator: level 65, the mini-boss an elite encounter that moves with
the reset; placement and leashes from the layout and its walk data; the reward of ruling
4. Each mechanic states its warning and a player's answer alone and in a group, as the
draft does.

**SIZE.** The measured walking and fighting pace against the 45–90 minutes to the boss
cave's future place, the level's node count from it, the number of caverns, mobs and
sites; a check of many layout seeds (every proof of GEN, the layout's cost, the
payload's size); frame times and generation stalls in the largest cavern as a report.

**D.** CHANGELOG, STATUS, the Completion, and the owners edited in place: world.md §10
rewritten from the concept, the design files for mobs, PvP places, boats and maps where
lanes left gaps, `TODO-design-nether.md` settled or removed.

## 5. Rules

- Every lane states its upgrade classification. Planned: Nether reset for GEN's band;
  everything else compatible (new records start at 0, new nodes and mobs, the portal
  placed at runtime). A lane that finds a need for a map reset, a migration or a new
  server reports before it builds.
- Only GEN changes world generation. The overworld above the border chunk generates
  byte for byte as before; GEN proves it with the seed fleet's digests.
- Terrain is never damaged; particles stay in the hundreds; no sound ships without the
  user's pick (the round ships silent where none is picked).
- No references to existing games, in names, comments or texts.

## 6. Verification

- Fixtures per lane as §4 names them; the full run once at the round's end.
- The seed fleet `quick` after GEN merges (the overworld unchanged), `full` at the
  round's end; SIZE's layout-seed check for the Nether itself.
- RESET's test of the operation and its two half-failures.
- **Human tests offered:** the walk from the portal into the first caverns on desktop
  and web (darkness, torches, lava's light, frame rate); a boat crossing with a worm on
  the bank; gas with a Wickling; two factions meeting at the hall's exits.

## 7. Orchestration and open points

- Start from main 0.89.1 on the local round branch `round90`. Routing as the user set
  it: the coordinator orchestrates, Opus implements and reviews, GPT-6.2 Astra for art.
  Every lane gets an independent review; MODEL's look goes to the user.
- **Parallel work:** the user reworks the Expedition bosses in a session of their own.
  Whoever lands second rebases and takes the next version; boss abilities built there
  should be shared pieces Round 91 can use. Touch points here: `grug_mobs/bosses.lua`
  (MOBS), the design tables, the round's records.
- **Shared files and merge order:** ZONE, RESET, HAZARD, GEN, then ENTRY, MOBS, SIZE.
  ZONE's function is merged first and the others merge the round branch before their
  review. GEN and HAZARD share the mod `grug_nether` by file (§3.5): HAZARD owns Nether lava,
  poison water, gas and the torch rule, GEN owns the rock and writes the hazards' nodes
  by name. GEN wires its gas sites to HAZARD's interface after HAZARD has merged.
- **Compaction checkpoints:** C1 when wave 1's lanes are launched and their briefs are
  on disk; C2 when wave 1 has merged; C3 when wave 2 has merged; C4 after lane D, the
  round-end run and the whole-round review, before the sync for the user's test.
- **Decided during the round:** the level's size (SIZE, with the user), the mobs'
  numbers (after the user's test), names (§3.6).
- **The size, decided (the user, 2026-11-30; SIZE part B):** size B, 9 × 9 cells on 8
  floors 36 apart, spacing 128, ramps of two turns, the altar on the deepest lava lake (the
  lava runs from the hall down to it); every cavern but the hall holds creatures (no empty
  rooms); one or two mini-boss sites a floor; places of interest several per kind, three a
  floor. **Deviation from §4 SIZE:** the 45–90 minutes are not reached by the pace model for
  four players (middle estimate 29 minutes, 17–48; one player 50, 28–89); the user's test
  calibrates the pace. Details: `docs/technical/nether-generator.md`, SIZE's report.
- **Open:** the platform's answers (§2); the 60 lava cells a client never received 21 nodes
  away in the hazard prototype (Round 91's scripted lava must answer it); a mob chasing
  over two floors was proved on walk data only, not in the engine (MOBS).

## Completion (2026-12-01)

**The first build (to 2026-11-30):** seven code lanes (Opus), two art lanes (GPT-6.2
Astra: MODEL, and ROCK, added during the
round) and lane D, after the three studies of wave 0 (NETHERDRAFT, PROTOJUNCTION,
PROTOHAZARD; never merged). **After the user's two tests (2026-11-30 and 2026-12-01):**
five more code lanes and two follow-ups (Opus: FIGHT, COMPACT, PACK, LURK, GEN2, the egg's
push, the cast's sight), one art lane (Astra: SKIN) and lane D2; COMPACT was superseded by
PACK and never merged; each is in the table of
[After the first test](#the-lanes-after-the-tests)
with its reviews. Every code lane was independently reviewed (Opus), and every
fix round with logic delta-reviewed: most during the round, and four small logic deltas
the coordinator had first checked alone (MOBS `2642d9f6..7f819cb6`; ENTRY
`a23cc3e8..925d76ba`, `e7ed22c2..243b58b4` and its step after GEN's merge to `d424532a`)
at the round's end by the owed delta review (Opus; all four hold, no finding with a
severity). Two whole-round reviews (Opus) read the merged branch: the seams and the
server, and the records and release rules; a whole-round delta review over the lanes
after the tests (`f69472b0..896e19eb`) found the branch ready for the user's test (one
ruling only partly met, a question for him; doc drift, fixed by lane D2). Look changes
merged on the user's go. Merge order into
`round90`: the start contracts (e1ee7e3a), ZONE (abb76a76), RESET (2c2672fb, again
7d4b48a4), MODEL (de2cbf4d), HAZARD (685c1a0d, then b9539f35, 89427e85, 7edfb7a0), GEN
(b15db6b4 with its interim state, then a3adb103 with ROCK's breccia inside; comments
9d73e8a4), ENTRY (26b8528f), MOBS (b0e6a7d4), Round 89.2 (6ce5c819, from `round89.2`), SIZE
(8038bee5), then lane D, then the round-end fix round (the hall's waystone after a restart,
the worms' boolean `floats`, five older fixtures following the round's code, the records);
after the user's tests FIGHT (01f9cb7a), FIGHT step 2 with SKIN (298c6eab), PACK
(84e5dcbe), GEN2's rest (cba53d33), LURK (0c912e01), the egg's push removed (b26ffa2d),
the cast's sight (aad7d865), GEN2's glow (896e19eb, on the user's pick), then lane D2; the
user's rulings went in as plan commits (2424b853, a740337b, f69472b0).
The coordinator's own commits: the spawn fixture `r81_spawn` on the real band (546df712)
and comment corrections after GEN's merge. Evidence: the lane folders `tools/r90_zone`, `r90_reset`, `r90_hazard`, `r90_gen`, `r90_model`, `r90_rock`,
`r90_entry`, `r90_mobs`, `r90_size`, `r90_compact`, `r90_skin`, `r90_gen/glow` (and
`r90_nether_draft`, the creature draft); reports,
reviews, shots and pages in the coordinator's round folder.

**Upgrade:** **Nether reset**. GEN's band (and SIZE's change of it) changes what is
generated at and below y = −4993; every other change is compatible (new records start at
0, new nodes and mobs, the portal at the rift placed at runtime). `tools/web_data/upgrade.json`
moves to schema 4 with `nether_reset: ["0.90.0"]` and `nether_band_posy` −313;
`map_reset`, `migrate` and `new_server` are unchanged. A world on 0.89.1 or 0.89.2 crosses
the Nether reset alone, one on 0.88.0 or older also the steps 0.89.0 and 0.89.1 (Nether
reset + migrate, upgrade contract §1). `python3 tools/check_upgrade.py` passes. The lanes
after the user's tests stay inside that outcome: the generator's output changed again
(`N.SCHEMA` v10, `PROOF_VERSION` 10 since GEN2), nothing else is saved, and no Nether
of 0.90.0 was ever released.

**Saved keys:** the setting `grug_reset_nether` (platform-owned); `grug_core` mod storage
`reset_nether`, `reset_nether_marker`, `reset_nether_unraised`; player meta
`grug_core:reset_nether`; `grug_mapgen` mod storage `nether_layout`, `nether_proved`
(since PACK also the rejected attempts' digests, `;-<digest>`),
`kept:<bx>,<by>,<bz>` (cleared by both resets); `grug_nether_portal` mod storage
`rift_portal` (overworld-bound: a map reset clears it, a Nether reset keeps it);
`grug_mobs` mod storage `nether_due` (cleared by the Nether reset); player meta
`grug_mobs:nether_brood_loot` (cleared when a character catches up with a reset); the row
`nether_hall` in the existing `grug_home:waypoints`. HAZARD keeps none (its torch record
went with the user's torch ruling). The rows are in the upgrade contract §6.2–§6.3.

### What shipped

The first build, by lane, as merged before the user's first test. Where a lane after his
tests replaced a part, the bullet says so in brackets; those lanes are in
[After the first test](#the-lanes-after-the-tests),
and the state of the code is described in [world.md §10](../design/world.md#10-the-nether),
[biomes_mobs.md](../design/biomes_mobs.md) "Round 90 the Nether's cast" and
[the generator](../technical/nether-generator.md).

- **ZONE** (`grug_core/nether.lua`: `place_at`, `in_band_y`, `set_hall`, `NAMES`): one
  zone every rule asks. PvP: the Nether answers first, contested under every column, deep
  ocean included; the hall peaceful for both factions, a new class of place (the 60 s
  timers, `can_harm` and `can_support` unchanged). Protection: in the band
  `core.is_protected` refuses everyone, a group-`torch` node passes while it is placed
  (`placement.torch_placer`), `world_alterable` is false; the seam
  `grug_core.register_world_exception` for the torch rule. Mounts refused at the summon
  and dismounted at the border (`nether_refusal`), boats pass. Spawns: every row refused
  in the band, the merged spawn ABMs end at −4992, the depth pulse rolls nothing. Maps: a
  dark minimap disc with the arrows, the map window's "No map here" box, party arrows by
  side of the border (`atlas.same_side`), the location line and banner. The guild's T6
  band ends at −4992. Fixture `tools/r90_zone` (121 checks) and Nether cases in eleven
  mechanism fixtures; one smoke boot with a probe confirmed every switch in the real load.
  Minimap cost per update 6.6 µs before, 5.8 µs after (noise).
- **RESET** (`grug_core/nether_reset.lua`, `grug_classes/selection.lua`, settingtypes,
  the declaration, `tools/check_upgrade.py`, upgrade contract §1, §2 and §6): the Nether's
  number is `grug_reset_nether` plus the map reset's applied value, so a full map reset is
  a Nether reset too and both at once count once; the world part runs the owners' clears;
  a character behind the record that stands in the band is held at the waiting point and
  sent home through `grug_home.respawn` once the world is ready, every other one catches
  up in place. The start's check reads one marker block (0, −313, 0) without generating
  it: a raise without the delete stops the server at its first step and holds the stop on
  every start until the repair; a delete without the raise reports at every start and
  plays on (the user's ruling); the marker's emerge waits 15 s past the first mod-storage
  commit. Fixture `tools/r90_reset` (192 checks); `tools/r90_reset/engine.sh`, seven boots
  of one world with real clients, passed (rerun after GEN's band writer by GEN). The
  platform answered the proposal (contract §6.7); the round's one reply with the final
  declaration was written for the user to pass on.
- **HAZARD** (`grug_nether`: `hazards.lua`, `gas.lua`, `gas_chain.lua`, `torch.lua`;
  additions to `environment_damage.lua`, `death_messages.lua`, `atmosphere.lua`,
  `atmosphere_zones.lua`, `particles.lua`, `grug_mounts/entity.lua`): Nether lava (never
  flows, light 13, lava's damage and physics); poison water (5 % a second, boat water,
  `liquid_range` 0); the rider rule (hazard damage keeps a boat's rider seated, an attack
  ejects; mounts unchanged); gas clouds with the interface `add`, `remove`, `clear`,
  `count`, `ignite_at`, `clouds_at` (a chain bursts each cloud once, at most 32 bursts,
  0.3 s hops, regrow 30 s; 25 % to players and mobs [players only since FIGHT step 2, the
  user's ruling 13]; lit by a placed torch or a torch or
  lava within reach near a player; every torch in the fire's reach thrown down as an item,
  at most 3 single drops plus a stack per kind); the torch rule as a world exception (any
  torch, anyone, the hall included); the moods `nether` and `nether_hall`. Each player in
  the Nether is shown its own 12 nearest ready clouds (about 72 idle motes on a client, at
  most 96). Fixture `tools/r90_hazard` (432 checks); the final smoke boot 28 checks PASS
  and 7 shots; costs on the merged branch: a burst 35–42 µs, the nearest-cloud lookup
  12–17 µs, a fire check 10–12 µs.
- **GEN** (`grug_mapgen/nether/`: `layout.lua`, `raster.lua`, `walk.lua`, `proofs.lua`,
  `main.lua`, `mapgen.lua`; `grug_nether/rock.lua`; one step in `wp40/r7_mapgen.lua`;
  [the generator](../technical/nether-generator.md)): every chunk at and below the border
  written whole with a cached all-brimstone fast path; the layout once per Nether record
  from the world seed, the record and the level, handed to the mapgen environment by IPC;
  the band's light computed from the layout (`R.light`, no `calc_lighting`); runtime nodes
  (torches, group `nether_keep`) kept and relit when a neighbour chunk generates; the read
  interface `grug_mapgen.nether`; gas sites wired to HAZARD's clouds; `hall.portal` and
  `hall.waystone` for ENTRY; leash boxes for MOBS. The look, worked over four follow-ups
  on the user's word: irregular outlines, leaning walls and vaults, floors as height
  fields (−5..+5, every rise a stair), ways that bend, widen and climb in waves, a helical
  ramp in a round shaft [a stairwell of two flights since COMPACT step 2, at the caverns'
  ports since PACK], ragged sagging bridges, stalagmites and stalactites, the breccia
  rock. [The band's light: lava and, since GEN2, glowing brimstone.] Ways out of every liquid (shelves in the top liquid row, lava lakes a shelf and a
  step, niches along the channels), after the finding that no liquid body had one. The
  proofs on the written nodes (stairs, the 2 × 3 body, bank, pack as a path cut, poison,
  exits, leash, gas, hall, portal and waystone, one surface per floor column, links), each
  shown failing a broken copy; an output pin per `N.SCHEMA`. Engine census: 0 differing
  nodes and 0 wrong light of 150,001 cells, the overworld's digests above the border
  unchanged in both generation orders; seed fleet `quick` 97 of 100 under heavy load, the
  other 3 built when rerun alone. Fixture `tools/r90_gen`. Measured like for like (local
  range within 8 nodes, read as flat at 0–1): Nether caverns 0–12 % flat, ways 47 %, the
  Expedition templates 60–81 %.
- **MODEL** (Astra; `tools/r90_model`, three B3D meshes and textures in `grug_mobs`): the
  three picked creatures with stand, walk, attack and die clips and their own (23 clips
  in all), `build.py --check`; loaded in the engine by a probe (3 entities) and captured
  in a real client (39 shots, no media warning, no mesh defect). [The two worms' bodies
  rooted in the ground and their texture Lacquer since SKIN; the Wickling unchanged.]
- **ROCK** (Astra, added after the user rejected the flecked texture; `tools/r90_rock`):
  three directions on a pick page, the user picked the breccia; it is the only shipped
  rock (world-aligned 256 px tiles at scale 16), the studies kept in the tools folder.
- **ENTRY** (`grug_nether_portal`: `rules.lua`, `init.lua`; the seam
  `grug_mobs.register_on_rift_near` in `rift.lua`; `grug_home/waypoints.lua`,
  `waypoints_core.lua`, `grug_housing/stone_form.lua`): the gate placed at the rift on its
  pass once per world (rings 30–44 from Isquarre's spot, 64 directions, nearest first; its
  ground guarded against digging, placing, liquids, falling nodes, growth and blasts);
  the gate (level 60 and `accord_main_collector` or `throng_main_finale` completed, a hint
  naming what is missing) [since Round 91's GATE, the user's ruling of 2026-12-02: level 60
  and Isquarre defeated once, grug_achievements' `boss:rift` count of the ledger's credited
  kills; a turned-in quest still passes]; the trips through `grug_home.travel` with the player held;
  respawn in the hall for a death in the band; the hall's gate at GEN's `hall.portal`; the
  hall's waystone `nether_hall` ("Arrival Hall"), hidden until discovered, in both
  factions' networks, written at GEN's `hall.waystone` (`register_waystone` with the
  flags `any`, `hidden`, `no_map`, `travel_waypoints`, `place_waystone`). The look went
  from a framed gate (rejected by the coordinator before the user saw it) to a tear of the
  rift's kind and back to the framed gate on the user's pick: cut stone, an ember pane
  (the lava tile darkened, 8 s), a keystone; the hall's frame in breccia. Placement on six
  further seeds: every one fits (198 to 2,796 fitting candidates of 3,840). Fixture
  `tools/r90_entry` (207 checks) and `r29_w`'s section R90; `tools/r90_entry/engine.sh`
  on seed 12345 passed 39 checks after GEN's merge and 41 after SIZE's (down, up, death
  and respawn, reconnect, Return Home, the stone both ways).
- **MOBS** (`grug_mobs/nether_cast.lua` pure, `nether_mobs.lua`, `nether_places.lua`; the
  item `grug_mobs:branded_coin`; `grug_achievements/creatures.lua`, the coin on
  `grug_traders`' never list): the Suturemaw, the Wickling and the Cradleback
  ([biomes_mobs.md](../design/biomes_mobs.md), "Round 90 the Nether's cast"). [Since the
  user's tests: the worm's homing shot without a warning or window, reach across caverns
  instead of places, no hop and no held pose, the Cradleback's strike the worm's and her
  clutch dangerous (FIGHT); rooted bodies in Lacquer (SKIN); the worm buried until a
  player comes near, a field breaking out together, the clutch aimed at its target
  (LURK); no push from the eggs; one sight helper.] Placement
  from the layout, filled by a one-second player pass within 48 nodes, never saved; a
  creature's place is the generator's leash box cut to its disc and 7 rows over the site
  [FIGHT: `C.may_reach`, no place box];
  respawn 5, 10 and 30 minutes, saved over a restart; the reward through the bosses'
  ledger (`credit_as`). Ranges: Suturemaw 24, Cradleback 20, every point of a place within
  reach by the layout's constants (23.8 and 18.5). Fix rounds: the fuse locked against
  knockback, windows on the clock, a stun cancels a warning and a phase starts whole; the
  give-up for a player rock shields from both aims (three tries, 15 s or 8 nodes, a set
  per creature, part of the target veto); a hit from outside a place does nothing; the
  flash-line hints "Out of its reach" and "It cannot reach you here". Fixture
  `tools/r90_mobs` (3,934 checks at its merge, 56,361 over SIZE's layouts). Engine: every
  creature's cycle, a burst in a real cloud, a worm hitting a player below the old box, a
  chasm pack untouched from its bridge 48 rows up, a pack chasing over four rows of stairs
  and home again in 7.2 s. Costs: the pass 3.0 µs a visit, a Wickling step 6.6 µs, a worm
  12.3 µs, the Cradleback 21.7 µs.
- **SIZE** (`layout.lua` `N.DEFAULTS`, `proofs.lua`, `walk.lua`; `tools/r90_size`) [the
  cells, the spacing and the ramps replaced by PACK's growth; the pace model dropped by the
  user's ruling 2; the floors, the caverns' number, the occupied rule and the altar
  stay]: part
  A measured the route and modelled the pace for three proposals, the user chose B. Size
  B: 9 × 9 cells on 8 floors 36 apart, spacing 128, ramps of two turns, larger halls,
  lakes and galleries, the altar on the deepest lava lake, every cavern but the hall
  occupied (proof `occupied`, read on the nodes), the lava proved as a way from the hall
  to the altar (proof `lava`), mini-boss sites one or two a floor with a Cradleback at
  each, places of interest three a floor; walk grids read tile by tile (byte-identical).
  `N.SCHEMA` v5, `PROOF_VERSION` 5. Seed check over 100 layouts (20 world seeds × 5
  records): every proof passed at the first proof run, 0 empty caverns; per layout
  451/476/498 caverns, 200/221/244 packs (2 to 5, mean 3.1), 482/521/567 worms, 9/12/16
  mini-boss sites, 24 places (min/median/max). Fix round: a placement census found 66 of
  40,450 placements off a walking cell (hole-fallback worms in statues, places of
  interest over pools), 0 after.

**The numbers of the size and the pace** (SIZE's report; E = modelled, M = measured; the
last column is the shipped level after PACK and GEN2, from their reports; the pace model
was dropped by the user's ruling 2, so it has no last value):

| | before (5 × 5 × 4) | size B | shipped (PACK, GEN2) |
|---|---|---|---|
| route hall → altar, nodes (M, min/median/max) | 111 / 321 / 601 | 641 / 1,139 / 1,865 | about 1,040 (median, PACK) |
| four players to the altar, middle (E) | 6.5 min | 29 min (17–48) | – |
| one player, middle (E) | 8.9 min | 50 min (28–89) | – |
| client frame update, walking round the largest cavern (M) | 3.8 ms | 9.8 ms | not measured |
| client frame update, down a ramp (M) | 3.8 ms | 6.4 ms | not measured (stairwells) |
| first start of a record: layout and proofs (M) | 2.5 s | 15.7 s | 6.4 s (GEN2, seed 12345) |
| every start: the cast's walk grids (M) | 0.43 s | 2.6–3.8 s | 0.1 s a floor, the places read in 1.0 s (PACK) |
| Lua heap after loading (M) | 1,050 MiB | 283 MiB | 238 MiB (GEN2) |
| emerge wait arriving at a cavern (M) | 0.5 s | 0.5 s | not measured |

A band chunk costs 5.8–6.2 ms (write and light, offline, mean) and the engine generated
17.8 chunks a second at GEN's light fix; the longest server step while walking was 93 ms
before and 94 ms with size B. With GEN2's glow (dense, light 8) a chunk costs 24.0 ms
offline against 10.3 ms on PACK's level without it (GEN2's set of 132 chunks with their
shells; median 19.7, worst 83), and in the engine twelve band chunks took 82 ms each
against 66 ms, 19.3 chunks a second against 20.6; the payload to the mapgen environment
grew from 0.84 to 1.04 MB (GEN2's report). The server step with many creatures in range
(up to about 50 within 48 nodes since PACK and GEN2) was not measured.

### The user's choices during the round

- **2026-11-29:** the round builds Suturemaw, Wickling and Cradleback; the ordinary
  torch; hazard damage never throws a rider out, an attack does; poison water 5 % a
  second, every lake point within 12 nodes of a bank or stair; the reward (one coin a
  mob, ten a mini-boss, the item once per player and reset); the boss is Yokehorn (Round
  91); everyone places and removes any torch in the Nether, the hall included; the Nether
  reset is triggered by hand (no scheduled job); the go for MODEL and HAZARD; a delete
  without the raise only reports; the caves must read as an irregular cave network like
  the Expedition rooms; floors far too flat and the rock too light; the bridges reworked
  too, "the whole Nether should be this irregular"; the height profile needs variance, the
  flecked texture rejected; the breccia rock picked; GEN's look approved, with the
  requirement that a player who fell into lava or water can get out; go to merge GEN; the
  framed gate preferred over the tear ("the resemblance does not matter"), the pane's
  colour ours; a waystone in the arrival hall, hidden until unlocked; the go on the
  gate's look; leaving the hall keeps the ordinary in-combat rule (while a creature
  fights you, 5 s after any other hit, 10 s after PvP contact), nothing special, no PvP
  rule.
- **2026-11-30:** the go to merge MOBS (his judgement of the fights in the round-end
  test) and yes to a hint for hits that do nothing; size B; no empty rooms, creatures
  everywhere, a Nether that is not monotonous; the other three families and mini-bosses
  stay in Round 91; the Nether is deployed only after Rounds 90–92 are finished and
  accepted; the places of interest are built in a lane of their own in Round 91, several
  of a kind per layout; one to two mini-boss sites a floor; the go to merge SIZE; the
  Cradleback's reward stays ten coins at every site (about 12 a layout), the altar's
  price is set after the first test. After his first test: rulings 1 to 10 (the ways far
  too long, no time target, more irregular shapes, reach into neighbouring
  caverns, the rooted worm with its homing shot, no frozen poses, a dangerous clutch, the
  lakes and boats, the balance kept, new textures), then 11 to 14 (the Lacquer texture,
  the Cradleback's strike the worm's, gas spares creatures, the placement rebuilt); all
  in [After the first test](#after-the-first-test-2026-11-30).
- **2026-12-01:** rulings 15 to 19 after his second test (PACK's compact level liked and
  merged, the buried worms and mixed caverns, respawn times kept, the glowing rock, the
  clutch at the named player); the glow's pick from GEN2's page: **dense, at light 8**
  (shots of three densities at light 4 and of the middle density at 4, 6 and 8), and with
  it the go to merge the glow.

### The coordinator's decisions (open to the user's word)

- The pack rule is proved as the plan states it, a path cut (the cells a pack notices cut
  its cavern; no unnoticed part joins two of its ways or places), instead of "every cell
  in sight", which forced every pack cavern into a bowl.
- Chasms stay eligible for packs and mini-bosses; a chasm's bridges one floor up lie out
  of their reach (MOBS capped a place at 7 rows over its site; since FIGHT step 2 the
  Wickling reaches 12 rows from its own feet and the shots 24 and 20 nodes, with the
  floors 36 apart).
- A punch from a player the creature cannot reach does nothing (no damage, no answer, no
  reset; MOBS: from outside its place, FIGHT: out of its reach).
- A creature gives up a player rock shields from both aims after three tries (15 s or 8
  nodes), turns only to a player it can strike now, else resets healed.
- A stun cancels a running warning; windows end by their own clock.
- The worm's shot leaves 1.01 nodes over the tread (so it clears a stair's lip: 0.65 over
  the first model's mouth, 0.28 over the rooted body's since FIGHT step 2); a Wickling's
  melee may land up to 1 s after its target left the place (MOBS).
- The first framed gate with a violet pane was sent back before the user saw it (it
  read as an existing game's portal); the user then chose the framed form again, in the
  Nether's colours and our own stone.
- A torch that the engine's own caves carve out of a shell block before the Nether's
  write is accepted as the engine's rule (0 of 62 in the runs); the exact fix would change
  overworld bytes.
- Built as the lanes recommended, put to the user and not answered in the round: a moved
  character goes to the ordinary death home (Claim Stone, bound innkeeper, start), not
  always the capital; mounts keep "any damage dismounts"; a cloud regrows in 30 s; every
  node of group `torch` counts as a torch (the Anthracite torch too).
- **After the user's tests** (each built as stated and open to his word):
  - The Cradleback takes 0.4 of a hit outside her shoulder window (0.25 before), the
    coordinator's consequence of ruling 12, so that her fight stays about as long as it
    was: about 29 s with her shoulder used and 39 s without for four players at level 60
    (FIGHT step 2; about 36 s and 48 s with her armour counted, FIGHT's delta review 2).
  - The Wickling reaches 12 rows up or down from its own feet (FIGHT: 7, then 12 in step
    2), so a player on a ledge it cannot reach cannot hurt it unanswered; it needs floors
    at least 23 apart.
  - The eggs push nobody (the follow-up after LURK: a push of 3 m/s carried a player about
    0.23 nodes); their hit and poison stay.
  - The cast's sight stops only at what stops a body (rock, a slab's or a stair's half)
    and at poison water; a torch on the line hides nobody (the follow-up after LURK).
    Nether lava, no engine liquid and not pointable, does not stop it either (found by
    Round 91's review).
  - The buried worm wakes at 11 nodes (the default was 10 to 12); out of the ground a worm
    takes a target within its reach (24) in sight (14 before), so a whole field fights; a
    field mate wakes only for a player it would take (ruling 16 says the field emerges),
    and while its field is out by its whole reach;
    a worm respawned during a fight stays buried until its own wake (LURK; the review
    agreed).
  - The grooves the coordinator thought fixed in the terrain did not exist (LURK refuted
    it): the clutch now lays its grooves toward the named player.
  - A glowing floor node costs 5 % of the pool a second, in whole ticks of the 1 s visit,
    at most two a visit (GEN2).
  - Mixed caverns: the default was at most about one worm-holding cavern in ten with worms
    alone; built, 34 % (GEN2: the statue galleries too large for the pack rule, the lava
    lakes, the altar's lake and the grottos the lava runs through keep worms alone).
    `gallery_guards`, a guard pack in a large gallery, is built and off (7–8 % worms
    alone, but 24–33 % more creatures).
  - Chasms toward 25 to 30 a layout (built: median 28, 13 to 37 over GEN2's measured
    layouts; 28.9 a layout in its fixture) and the floors' gap of 36 kept, both put to
    the user twice and not answered.

### Deviations from the plan

- **The pace:** the 45–90 minutes of §4 SIZE were not reached by the pace model for four
  players (29 minutes, 17–48; one player 50); after his first test the user dropped the
  time to the altar as a target and a measure (ruling 2), and PACK made the ways short.
- **More than planned:** the look work on GEN (four follow-ups), the ROCK lane, the ways
  out of every liquid, the hall's waystone, every cavern occupied with a Cradleback at
  every mini-boss site (§4 MOBS named one mini-boss), the lava as a proved way to the
  altar.
- **The cast as built against the draft:** the grooves are read and marked at runtime on
  the floor as it is (since LURK laid toward the named player at each clutch, never
  shapes in the terrain), the eggs are particles, the Cradleback is fixed in place like the
  worm and without the elite's generic wind-up, the creatures spawn as unsaved entities
  (`add_entity_unsaved`, the rift boss's path); `telegraph.lua` is the elite wind-up and
  was not used for the marks. The draft's worm breaks out after a warning (tremor,
  dust); since LURK it breaks out without one, and its broken rim on the floor is the
  tell.
- **A chase over two floors** was tried once in the engine and is not solid; the cavern
  leash kept every fight on one floor (§7's open point), since FIGHT the Wickling's 12 rows
  from its own feet do.
- **After the user's tests:** COMPACT's two steps reached ways of about 55 nodes and found
  the shared lattice the limit, so PACK rebuilt the placement and COMPACT was never merged;
  worms alone stay in 34 % of the worm-holding caverns, not the default's one in ten
  (above); floor glow is rare (about 16 standable glowing nodes a floor at dense, 130 on
  seed 12345 record 0), because level ground away from every zone is scarce.
- **Edits outside the lanes' file lists**, each accepted by the coordinator: `rift.lua`'s
  seam, `grug_home/waypoints.lua`, `waypoints_core.lua` and `grug_housing/stone_form.lua`
  (ENTRY); `grug_achievements/creatures.lua`, `grug_traders` (`prices.lua`, `init.lua`) and
  `tools/gen_mob_item_textures.py` (MOBS); `environment_damage.lua`,
  `death_messages.lua`, `atmosphere.lua`, `atmosphere_zones.lua`, `particles.lua`
  (`frame.viewer`) and `grug_mounts/entity.lua` (HAZARD); `grug_classes/selection.lua`
  and three fixtures' stubs (RESET); `nether_cast.lua`, `nether_places.lua` and both
  fixtures (SIZE).
- **Edits outside the lanes' file lists after the tests**, each accepted by the
  coordinator: `grug_nether/gas.lua`, the hazard fixture and probe and `combat_stats.md`
  (FIGHT step 2, ruling 13); `tools/r90_model` (text only, LURK); `combat_stats.md`,
  `tools/r90_size` (GEN2).
- **Round 89.2** was merged into the round branch after wave 2 (six conflicts in docs,
  `particles.lua` and the declaration); since then the Cradleback, which carries a boss
  id, refuses a player's root and slow as well as a stun.

### Lane D

The version (`game.conf`, the declaration), this section, CHANGELOG, STATUS, README's
current state and its hosting line, world.md §10 rewritten from the concept to what was
built (and its §4b and §6 lines on the old crossings and the dragon lord), the leaving
rule in `pvp.md` §1, `story.md` (the portal, the coins' story), `TODO-design-nether.md`
settled down to its open questions, AGENTS.md "Release mode", the round workflow's
classification and the brief template (the fifth outcome), the upgrade contract's
pointers and its history (0.89.2, 0.90.0), the mod map (grug_core, grug_home, grug_mobs,
grug_traders, grug_mapgen, a new row for grug_nether), the module guide and three module
files (the Nether seams), the generator doc's cavern count, ROADMAP's Nether goal, BACKLOG
(a Nether section with the carry-overs below), the concept's header.

**Lane D2** (after the fix round, documents only): this section's header, intro, numbers,
choices, decisions, deviations and human tests, the chapter "After the first test" (its
lanes, the open points), the carry-overs; CHANGELOG's entry (the level, the light, the
creatures, the gas); world.md §10 (the cavern mix, chasms and creatures a floor, the gas);
`biomes_mobs.md` (where a worm or a pack stands, what stops the cast's sight); the
generator doc (the stairwells, the lakes' creatures, numbers after GEN2, `nether_proved`);
the upgrade contract's `nether_proved` row; the hazards doc (the gas spares creatures, the
glow's file); the mobs module (the walk grids, the sight and lava); the mod map
(`grug_nether`'s glow, `grug_mobs`' sight helper, the Round 90 roles of `grug_classes` and
`grug_mounts`); the concept's statements the round replaced; STATUS's link to this
section. With the findings of the whole-round delta review 2.

**Round-end gates:** after lane D (2026-11-30, the coordinator, on `round90` at 0819dd9e):
the full fixture run once (413 passed, 6 failed: five pins or stubs of older fixtures and
one rule breach, the worms' `floats`, all fixed and the six rerun with `r90_entry` and
`r90_mobs`: 8 passed), the seed fleet `full` (304 of 304 seeds build), one smoke boot
(PASS), `check_fresh_server.py`, `check_upgrade.py` (0.90.0) and
`r28_design/validate.py --game` (PASS); the whole-round reviews: the seams LAND, the
records LAND AFTER FIXES (fixed). **After the lanes that followed the tests**
(2026-12-01, the coordinator, on `round90` at 896e19eb): one smoke boot (PASS),
`check_fresh_server.py`, `check_upgrade.py` (0.90.0) and `validate.py --game` (0
errors), the whole-round delta review 2 (READY FOR THE USER'S TEST; its documents'
findings are lane D2's); `r90_gen`, `r90_hazard` and `r90_mobs` passed after LURK's merge,
and GEN2 ran `r90_gen` on the glow's last commit. **Owed after lane D2's merge:** the
fixtures that read the documents D2 changed (`r37_dc`, which D2 ran) and, if the
coordinator wants the final state covered, the three Nether fixtures once; the full run
again only if a merge conflicted in game code; the seed fleet only if something outside
the Nether's generator changed in `mods/MAPGEN` (nothing did after the full run); then the
sync for the user's test.

### Human tests

The list for the user's next test of the whole round, in his own client after a sync from
`round90`: what the two earlier tests did not cover, what the lanes after them changed,
and the rules that were tried only briefly. Each step says what to look for. The test
helper is the MOBS probe `grug_probe_r90_mobs` (`tools/r90_mobs/`, never part of the
game): `/r90_mobs worm`, `imp`, `gas` and `brood` put the caller in front of the first
place of that kind in the layout (`list` counts them), `gate` raises the caller to level
60 with its faction's quest against Isquarre turned in, `rift` puts the caller beside the
rift; privilege `server`, which the world's admin has.

**Setup** (the coordinator stages it): sync from `round90` (`tools/sync_to_luanti.sh`),
then copy `tools/r90_mobs/grug_probe_r90_mobs` into the synced game's `mods` folder (every
sync removes it again). **A new world:** the shipped level (`N.SCHEMA` v10, the glow
dense at light 8) differs from every earlier sync (PACK, which he tested, was v8), so a
band generated before would meet the new layout in seams. Two characters: one made ready
with `/r90_mobs gate`, one without it for the gate's hint; `/giveme default:torch 99`.

**1. The layout and the light** (desktop, then web)
- Walk from the hall through the first caverns of floor 1 and down a few stairwells. The
  ways are short (most a few nodes of rock, a third mere openings), a stairwell is two
  flights of 18 stairs at the caverns' rims (about 55 stairs walked), the floors below are
  reached only by stairwells, the lava's descents and the drop shafts into poison
  lakes: does it read as a compact labyrinth, still irregular enough (rulings 1 and 3)?
- The light, dense at light 8 (the pick from the page): from the points of glowing
  brimstone in walls, roofs and floors, can a room's shape be guessed; are the ways out
  and the stairwells (a little more glow there) found without a torch; does darkness
  still prevail (about half the walking cells stay dark), and is a torch still clearly
  worth placing?
- The chasms (about 28 a layout now): cross a few bridges and look down.
- The frame rate and the server's steps where many creatures stand near (up to about 50
  within 48 nodes) and where the glow is dense, and while new ground generates as you
  walk: stutter, creatures jumping back, a slow answer to a hit?
- The liquids once more: fall into a poison lake, a lava lake and a channel and climb out
  by the shelves and niches.

**2. The buried worms and their fields** (rulings 16 and 17)
- Walk from a way's mouth into a worm cavern with a torch (`/r90_mobs worm` puts you in
  the middle of one, which wakes its field at once: use it for the fight, not the rim).
  Is the rim (dark shards, seven torn lips round a vent) readable as the tell? A buried
  worm shows no name tag or health bar, and no targeting, skill or swing reaches it.
- At about 11 nodes it breaks out: the body rises out of the rim with no name tag (0.7 s),
  then the worm stands with its tag and shoots about 1.4 s after the wake. Every worm of
  that cavern that sees you within 24 nodes follows, 0.3 s apart; one out of sight comes
  out once you step into its sight while the field is out. Running in, you may get to
  about 7 nodes first (the check runs once a second).
- Its shot homes and comes without a warning; it turns to you, never hops, and holds no
  pose. Is being shot from up to 24 nodes after the wake fair? A torch between you and it
  no longer hides you (nor does lava; rock and poison water do).
- Stand on the rim of a buried worm while another worm of its cavern wakes the field:
  how does its breaking out under you look and play?
- Walk out of its reach or sight: it slides back under (0.6 s), the rim returns, and it
  comes out whole the next time. Does going under and coming out look right?
- The mixed caverns: worms now stand with a Wickling pack in about two thirds of the caverns that hold worms. Is a worm
  cavern dangerous now, and are the Wicklings still the harder part (ruling 16; damage,
  health and cooldowns unchanged since ruling 9)? Find a statue gallery with worms only:
  does it answer ruling 16 as it is?
- Kill one worm of a field and stay: it comes back buried after 5 minutes, and while
  the rest of its field still fights it breaks out again for a player in its reach and
  sight. From the arrival hall no worm wakes or shoots.

**3. The Cradleback's clutch** (`/r90_mobs brood` puts you in her middle groove)
- Her strike: a homing shot at once, no warning, no window after it (ruling 12).
- The clutch: her needle, the line "The Cradleback raises her needle at <name>.", orange
  marks along both edges of two grooves, yours (the middle one) and a neighbour. **Stand
  beside her and behind her:** the grooves must run toward you each time (ruling 19).
  With a second player, the clutch runs at the named one.
- 1.65 s to step sideways out of your groove (three nodes, the marks show the dry side);
  the sweep hits once (about 900 health at level 60) without moving you; its poison lies
  on the last five nodes for 5 s (about 300 a tick), again without a push. Is the clutch
  still dangerous without the push?
- Her shoulder: open for 2 s right after the release, 1.5 times from her exposed side, 0.4 from anywhere
  else. Time the fight (computed: about 29 to 36 s for four players at level 60 using her
  shoulder, about 39 to 48 s without it; alone much longer).
- The clutch's warning line plays the shipped boss warning sound: does it fit here?
- Her ten coins and, once per character and reset, the item.

**4. The glowing floor** (ruling 18)
- Find a glowing node in a cavern's floor (on level ground away from the ways; none in
  the hall, in a lake or lava cavern, on a bridge, a stairwell or a creature's spot).
  Step onto it, land on it from a jump, stand on its edge: the hurt flash and 5 % of your
  health a second, nothing once you step off. Stay until you die: the death line names
  the glow. A creature standing on one takes nothing.
- Does the node (brimstone with ember cracks) read as something to avoid before you step
  on it? Floor glow is rare (about 16 standable nodes a floor): enough?

**5. The entrance, the zone and the reset** (tried only briefly before)
- The rift (`/r90_mobs rift`): the portal appears on the rift's next pass (the server log
  names its place), the framed gate, the hint for the character without `gate`; Isquarre
  rises but does not engage.
- Down: the hold, the hall's gate, its waystone discovered, "Friendly Territory" and the
  flag ending, both maps blank, "Arrival Hall". A Wickling chasing you goes home when you
  step into the hall.
- The rules below: only torches placed (anyone takes any torch, the hall included),
  nothing dug; a mount refused at the summon; a boat on poison water (a shot from a worm
  of a neighbouring cavern throws the rider out, the poison does not; a lake's own guards
  are Wicklings on its shore); a torch placed in a sulphur grotto's cloud
  sets it off (the burst hurts players only and throws torches down; `/r90_mobs gas` for
  a Wickling's fuse).
- Two factions at the hall's exits if a second client is at hand: flagged below,
  peaceful in the hall.
- The ways out: the gate up, the hall's waystone from another stone and back, Return Home
  (refused in combat); a death in a cavern respawns in the hall; a reconnect below; after
  a server restart, a rejoin in a cavern and the hall's waystone answering.
- The reset, optional, on a copy of the test world after a visit to the hall: stop the
  server, raise `grug_reset_nether` by one without deleting anything: the next start
  must stop with a `[GRUG-SEVERE]` line naming the repair. (The whole reset, the delete
  included, was run in RESET's seven engine boots; on the realm the platform runs it.)

**Questions for the user after the test** (the coordinator's defaults stand until his
word):
1. Ruling 16 is only partly met: worms alone stand in about 34 % of the worm-holding
   caverns (78 % of the statue galleries, and the kinds of question 2). `gallery_guards`,
   built and off: a guard pack in the large statue galleries, so that worms alone stay in
   about 7–8 %, at 24–33 % more creatures. On or off (the reviews advise off, or packs of
   2 if on)?
2. The other caverns with worms alone: the lava lakes (island and shore), the altar's lake
   (Round 91 decides its shore) and the sulphur grottos the lava runs through. A pack
   there too, for example a lava lake's shore worm turned into a shore pack?
3. The floors' gap: 36 stays, or 30 with lower vaults in the large caverns (PACK
   measured: six stairs less a stairwell, about two thirds of the lakes and galleries 4
   rows lower at the middle)?
4. The chasms: about 28 a layout, for Round 91's bone bridge: right?
5. The Cradleback's fight length and her 0.4 outside the shoulder window.
6. The server's step and the frame rate where up to about 50 creatures stand within 48
   nodes: acceptable, or fewer creatures?
7. The worm's wake at 11 nodes, its rim as the tell, and the balance of worms against
   Wicklings now. Two decisions of LURK the rulings do not cover: out of the ground a worm
   takes any player within 24 nodes in its sight (14 before), so a woken field fights
   whoever stands in its reach; and a field mate breaks out only if it would take a
   player itself (ruling 16 says the field emerges), joining later while its field is out.
8. Ruling 8 says "a poison lake only hurts, it does not kill"; the code lets poison water
   kill (5 % a second with no floor on health). Was that sentence a rule (then a floor
   is owed) or a description?
9. Lane D's five points, built without his word: a character a Nether reset moves out goes
   to the ordinary death home (Claim Stone, bound innkeeper, start), not always the
   capital; mounts keep "any damage dismounts"; a gas cloud grows back in 30 s; every
   node of group `torch` counts as a torch (the Anthracite torch too); branded coins can
   be lost (to the trash box, a drop that despawns or burns, mail; death keeps them, a
   full inventory drops them at the feet).
10. The warning sound at the clutch (the shipped boss warning) and the glow's look in play.

## After the first test (2026-11-30)

The user tested `round90` (0.90.0) on 2026-11-30 and PACK's compact level on 2026-12-01;
he has not accepted the round yet. What he found and ruled, and the lanes that followed
before the landing. The version stays 0.90.0 and the outcome a Nether reset (nothing of
the Nether is released).

### The user's findings and rulings

1. **The ways between caverns are far too long.** The level feels like a long journey,
   not an exploration full of action; a way is dead time for a player. The ways become
   much shorter and the caverns move together: the whole labyrinth is clearly more
   compact. The number of caverns and the graph (size B) stay: the level is large enough.
2. **The time to the altar is no longer a target or a measure.** The user says so
   expressly so that no time target produces long ways again: five minutes on the best
   route would be fine, the labyrinth makes players take longer anyway. The 45 to 90
   minutes and the pace model are dropped.
3. **The caverns' and ways' shapes are good but still too even:** more irregularity.
4. **Creatures may act into neighbouring caverns and ways** (it makes the place more
   exciting). The arrival hall stays a calm place.
5. **The Suturemaw stays rooted, and must look it:** part of its body is in the ground;
   today it hops and looks as if it could crawl. Its shot **homes like the surface
   mobs' projectiles and comes without any warning** (the ground line goes). It turns to
   its target all the time, not only when it shoots. It is **always normally
   vulnerable**: no stuck or exposed window (there is no warning a player could read it
   from).
6. **Frozen poses:** the Suturemaw and the Cradleback often stand still between clips,
   for example head bowed after a shot. That is a defect.
7. **The Cradleback's special attack is harmless today** (the warning along the grooves
   is easy to read and to leave, only two projectiles at the sides, the middle of the
   lane free, the poison at the far end easy to avoid). It becomes dangerous: the shot
   fills a groove across its width, it takes the target's groove and a neighbouring one,
   the warning is shorter, the poison stays for some seconds and denies ground.
8. **Lakes and boats:** a poison lake only hurts, it does not kill. A lake cavern's own
   worm stands so that a boat can come close to the shore before the worm can shoot, or
   the cavern holds creatures that do not shoot. Worms of neighbouring caverns may reach
   in (ruling 4).
9. **Balance:** a level 60 warrior in poor gear cleared a worm cavern easily and found
   the Wicklings clearly harder. The worms' fix comes first; damage, health and
   cooldowns stay as they are until the next test.
10. **Looks:** the Wicklings are liked. The worms' and the Cradleback's **meshes are
    liked, their textures not**: too colourful, too little demonic. New texture drafts:
    a very dark blood red as the main colour, no stripes. The user picks from a page.

### The user's second set of rulings (2026-11-30, after the lanes' first results)

11. **The worm family's texture is "Lacquer"** (SKIN's pick page); with the pick the
    rooted models enter the round branch.
12. **The Cradleback's own strike becomes the worm's:** homing, without a warning and
    without a stuck window. (The coordinator's consequence, open to his word: how much
    damage she takes outside her shoulder window rises so that the fight's length stays
    about what it was; judged in his second test.)
13. **Gas does not hurt creatures.** A gas burst (and Round 91's geysers) is something
    players dodge, not a weapon against the creatures; it would make fights too easy.
14. **The caverns' placement is rebuilt** (lane PACK, after COMPACT's two steps reached
    ways of about 55 and stairs of about 98 and found the cause: all eight floors share
    one lattice and stacked caverns hold each other apart). Each floor is packed for
    itself, neighbours touch or are joined by a short neck, stairs stand where a cavern
    of the next floor lies above or below.

### The user's third set of rulings (2026-12-01, after his test of the compact level)

15. **The compact level is liked** ("much better than before"); lane PACK merges into
    the round branch.
16. **The Suturemaws are harmless as they are, the Wicklings dangerous, and that is the
    right way round for the Wicklings.** A worm does not move, a player walks out of its
    range, and only one is in range at a time. So:
    - **A worm lies buried until a player is well inside its range:** unseen, without a
      name tag, invulnerable. Then it breaks out and shoots. (Coordinator's default: the
      trigger at about 10 to 12 of its 24 nodes; a reset buries it again; the broken rim
      on the floor stays visible as the tell an attentive player can read by torch.)
    - **A field breaks out together:** the worms of one field emerge when a player
      enters the trigger of any of them.
    - **Mixed caverns are the rule:** worms stand with a mobile creature (Wicklings now,
      Round 91's families later); a cavern of worms alone is the exception.
    - Not built now, kept as ideas: a shot that slows, a worm that burrows closer.
17. **Respawn times stay** for now (worm 5 min, pack 10 min, Cradleback 30 min).
18. **The Nether is not wholly black.** Sparse, faint lights are part of the layout: a
    solid glowing block here and there in walls, ceilings and floors, so that a room's
    shape can be guessed; darkness still prevails and nothing is lit out. **A glowing
    block in the floor hurts a player who steps on it; creatures are not hurt.** This
    replaces the earlier ruling that only lava lights the Nether.
19. **The Cradleback's clutch does not aim** (his finding): the warning names a player,
    but the attack always runs the same way, whatever side the player stands on. It
    must go at the named player.

Asked twice and not answered, built as the coordinator's defaults: the floors' gap stays
36; chasms are raised from about 12 to 15 a layout toward 25 to 30, because Round 91's bone
bridge needs them several times per layout (GEN2: median 28). These and the other points
open with the user are the questions at the end of the [Human tests](#human-tests).

### The lanes after the tests

Each from `round90` (PACK from COMPACT's branch), each with an independent review (Opus),
every logic delta with a delta review; the reports and reviews are in the coordinator's
round folder.

| Lane | Who | Goal | Built | Reviews, merge |
|---|---|---|---|---|
| COMPACT | Opus | the generator: short ways, caverns close together, more irregular shapes, the lake rule (rulings 1 to 4, 8) | two steps: the caverns' sizes spread with drawn lobes and stretch, the lake rule (a poison lake guarded by Wicklings on its shore) and the hall's calm proved, the spiral ramps replaced by stairwells of two flights; the floor ways' median 106 → 55 nodes rim to rim, and the finding that all eight floors sharing one lattice held the caverns apart | not merged on its own: PACK grew from its branch (ruling 14), and PACK's review read its part |
| FIGHT | Opus | the creatures' behaviour (rulings 4 to 7, 9); step 2 rulings 12 and 13 and the seam to SKIN | the Suturemaw's homing shot without a warning or window, turning at every step, its cycle 8.2 s; reach by `C.may_reach` (24 and 20 nodes, never the hall) instead of the places; jump height 0 (the hop's cause), every clip followed by the next, blend 0.2 s; the clutch at the target's groove and a neighbour, 1.65 s of warning, a sweep across the whole groove at 10 nodes a second (three times her hit), poison on the last five nodes for six ticks; step 2: her strike the worm's, 0.4 outside her shoulder, gas hurting players only, the Wickling's 12 rows, the rooted bodies' mouths and boxes. `r90_mobs` 14,399 checks, four client captures | review MERGE AFTER FIXES (every poison tick pushed the player out of the poison; the pool clock), delta reviews 1 and 2 MERGE; merged in two steps |
| SKIN | GPT-6.2 Astra | the worm family's models: rooted in the ground, calm clips, texture drafts on a pick page (rulings 5, 6, 10) | the Suturemaw 0.55 and the Cradleback 0.42 nodes in the ground, clips that move, three skins; the user picked **Lacquer** (ruling 11); client capture clean | the media, licence and `build.py --check` in FIGHT's delta review 2 (MERGE); merged inside FIGHT step 2 on the pick |
| PACK | Opus | the caverns' placement rebuilt (ruling 14) | no lattice: each floor grown round the middle from the lava's course, a cavern at a free port of a placed one at the least distance its way allows; floor ways median 14 nodes rim to rim (99 % within 35), stairwells at both caverns' ports (55 stairs walked, about 25 a floor pair), a floor about 410 nodes across, chasms about 15; the proof cache keeps rejected attempts; `N.SCHEMA` v8, `PROOF_VERSION` 9; 38 of 40 layouts at their first attempt, a first start 6.4 s | review MERGE AFTER FIXES (the poison-lake exits proof judged a neighbour lake's water), delta review 1 MERGE AFTER ONE FIX (the "far" worm left worm fields empty), delta review 2 MERGE; merged on the user's ruling 15 |
| GEN2, the rest | Opus | mixed caverns (ruling 16), chasms toward 25 to 30, the place-of-interest spot off a stair | worms alone in 34 % of the worm-holding caverns (59 % before); creatures a layout about 1,525 → 1,745 (+14 %; most within 48 nodes 36–45 → 40–51); chasms median 13 → 28; a cavern whose centre's zones conflict holds no place of interest; `N.SCHEMA` v9, `PROOF_VERSION` 10 | review MERGE |
| LURK | Opus | buried worms (ruling 16), the clutch's aim (ruling 19) | the worm buried as its rim (no creature) until a player in its sight comes within 11 nodes, its field breaking out with it, back under without a target; the clutch's cause found (her grooves were picked once at load, `nether_places.lua` `C.pick_grooves`, and she turned to that facing at every clutch) and fixed (`C.aim_grooves` toward the named player); `r90_mobs` 15,225 checks, client capture all PASS | review MERGE, delta review 1 MERGE AFTER FIXES (a field mate the wake passed by stayed buried while its field fought), delta review 2 MERGE |
| the eggs' push | Opus | a follow-up | the sweep's push of 3 m/s removed: it carried a player about 0.23 nodes (a client brakes a push in the air at 20 nodes/s²); hit and poison unchanged | review MERGE, no findings |
| the cast's sight | Opus | a follow-up | one helper, `grug_mobs.nether_sees`, for every sight test of the cast: rock, a slab's or stair's box and poison water stop it, a torch does not (nor Nether lava, no engine liquid: found later by Round 91's review) | review MERGE (one comment corrected) |
| GEN2, the glow | Opus | the glowing rock (ruling 18), three densities for the user's pick | `grug_nether:glowing_brimstone` in walls, roofs and floors, more at the ways out and the stairwells, its light written by the generator; the user's pick **dense at light 8**: 13,362 nodes on seed 12345 record 0, 130 a player can stand on, about half the walking cells dark (96 % without glow); a floor node costs a player 5 % a second, never a creature; a chunk 10.3 → 24.0 ms offline, twelve band chunks 66 → 82 ms in the engine; `N.SCHEMA` v10 | review MERGE on the pick, delta reviews 1 (two Lows fixed) and 2 MERGE; merged on the user's pick |

Afterwards (owed, the coordinator): the checks named under the Completion's round-end
gates on the merged branch, the sync and the user's test of the whole round
([Human tests](#human-tests)).

## Carry-overs

The open points with the user are the questions at the end of the
[Human tests](#human-tests); what follows is work left behind, with its source.

- **Orientation:** the time to the altar is no target (ruling 2); getting lost still grows
  with the level, and a sign of the way beyond the lava's course was suggested (SIZE).
- **Start cost:** every start builds the walk grids of the floors the cast stands on (0.1 s
  a floor, the places read in 1.0 s, PACK's smoke boot); a record's first start runs the
  proofs (6.4 s in the engine on seed 12345; offline median 7.4 s, worst 22 s with two
  rejected attempts, GEN2). A rejected attempt is no longer proved again at later starts
  (PACK); only when all eight attempts fail is nothing stored, and every start proves all
  of them again (about 100 s, about 1e-7 likely; PACK's review). `nether.links()` cost
  4.9 s at its first use at size B before PACK, not measured since; no game code calls it
  yet, and a caller must build it outside a step (SIZE).
- **The cast's state machines** stay beside Round 89.2's `boss_kit.lua`; Round 91's boss
  is built on the kit (the coordinator, after the 89.2 merge).
- **Coins to a full inventory** drop at the player's feet; the bosses' loot queue in
  `bosses.lua` is private, also after 89.2 (MOBS). Coins can also be lost to the trash
  box, a drop that despawns or burns, or sent away by mail; death keeps them (a question
  for the user).
- **Placements:** the "far" worm takes a spot on a way's mouth band where no other fits
  and may stand on a stairwell's connector or a lava channel's mouth (PACK and its
  reviews), and a worm there can rise inside a player who stands on its rim when its
  field breaks out (the whole-round delta review 2); a turned grotto worm can stand 4.1 nodes from a gas spot of radius 4;
  `soft_value` resolves a conflicting soft and hard bound to the soft side while the
  relief grid lets the hard zone win (GEN2 keeps places of interest off such centres and
  counts a spot's disc at least a node wide for the glow; the `occupied` proof catches the
  rest); GEN2's step 5b may add stairwells beyond `wells` (SIZE, PACK and GEN2 reviews).
- **The Wickling's sight** is 14 nodes, the pack proof's `notice` 16; GEN's delta review 3
  found no walk-round at 14 on 8 layouts of the old size, not re-measured since PACK.
- **Round 91's scripted lava** must answer the prototype's 60 lava cells that a client 21
  nodes away never received (§7). Round 91 also decides whether the worms on the altar's
  lake shore stay, and the mini-boss sites beyond the first take the new mini-bosses'
  kinds (SIZE).
- **The rift's portal on the production seed** is unmeasured: `tools/r90_entry/sites.sh`
  takes it (ENTRY).
- **The platform's side** of the Nether reset is not built yet (upgrade contract §6.7).
  Two no-effect guards in `nether_reset.lua` skip rewriting the marker confirmation under
  a mismatch; a map reset's half-failure gets the Nether-only advice (RESET and its
  reviews).
- **The generator:** the engine's own caves can carve a torch out of a shell block before
  the write (accepted); kept-node notes are pruned only by nearby generation, and a crash
  between the map save and the storage save can lose one; the output pin covers one
  seed's nodes and placements, not light; `math.atan2` is the one libm call that could
  flip the pin across machines; a fall from a bridge into its chasm is lethal; the exit
  writer's dead candidates are caught only by the proof (GEN's reviews). The layout's
  digest omits `N.GLOW_LIGHT`: a change of the glow's light alone needs a `N.SCHEMA` raise
  (GEN2's delta review 2). The glow costs about 2.3 times the chunk's write and light
  offline (24.0 against 10.3 ms) and +24 % in the engine (GEN2).
- **Hazards:** a burst has no line of sight and reaches through thin walls within its
  radius (the generator keeps clouds away from other ways); the ambience plays the
  ordinary cave layer (no Nether sound picked); fishing works in poison water; mobs in
  poison water take mobs_redo's flat tick, not 5 %; `chain.near` takes the 12 nearest
  clouds before the ready filter; a future group-`torch` node is takeable in the band
  (HAZARD and its review).
- **The zone:** a solo player's open map window is re-sent at the border only on its next
  event; `pvp_rule_at` answers nil under deep ocean at every depth above the Nether; the
  mapgen's deep constant and the T6 row still read −31000; at a join a character may read
  "contested" for about a second at its capital (ZONE and its review).
- **The portal:** an erased hall gate or stone heals only at the next start (both stand in
  the hall chunk's interior); digging three rows under the rift gate's foot could drop
  falling ground (the rift's biomes are dirt); water or lava beside the guard floods and
  reverts about once a second; an emerge stall gets a warning, not a severe line (ENTRY's
  reviews).
- **The cast:** a put-out fuse's ring stays until it times out (single particles); a
  burst kill has no killer (MOBS' reviews); a dodged or absorbed spit still poisons, and a
  boss reset mid-clutch lets the clutch run to its end (FIGHT's review); a running player
  can come to about 7 nodes before a worm wakes (the 1 s pass); a rim on a slab or stair
  cell may sit half a node off its worm's spot (no `place_on_ground`); the site check
  measures the grooves along her first facing only, so a clutch toward a wall gets short
  grooves unreported (safe); a sinking worm counts as out for 0.6 s (no effect) (LURK and
  its reviews); her pools are judged in the frame of the current aim, harmless while they
  end about 7 s before the next warning (the whole-round delta review 2); the shot's lock lets liquids through where the cast's sight does not,
  which matters only for a line dipping into liquid (the sight review).
- **The models:** the worm model has no burrow clip (going under is a bone slide); the
  model tools' handover prints the cast's old collision heights (1.45, 2.2; the game uses
  1.2 and 2.15) (LURK).
- **Tools:** `tools/r90_size/pace.py` still reads fields PACK removed; no fixture runs it
  and ruling 2 dropped it (FIGHT).
- **The whole-round reviews:** the kept-node notes grow for a Nether's life (each new
  block with a torch writes the storage and sends the whole table to the mapgen threads,
  which copy it per chunk; a dug torch's note stays); every start serialises the layout
  once more only for the log line's size; the hall's box is square round a round hall, so
  a way's first nodes near a corner count as the peaceful hall (accepted; a Wickling
  chasing through such a corner resets each time, FIGHT's delta review 1).
