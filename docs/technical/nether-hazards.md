# The Nether's hazards (implementation)

Round 90 lane HAZARD. The rules are the design files' ([combat_stats.md
"Environmental damage"](../design/combat_stats.md), [boats.md §6](../design/boats.md));
this file holds the seams the other Nether lanes code against. The mod is
`grug_nether` (`mods/ITEMS/grug_nether`); its rock is `rock.lua` (lane GEN),
everything here is `hazards.lua`, `gas_chain.lua`, `gas.lua` and `torch.lua`, and the
glowing rock's floor damage `glow.lua` (Round 90 GEN2).
Every rule asks `grug_core.nether.place_at(pos)` (lane ZONE) for "in the
Nether"; nothing compares y on its own.

## Nodes

| Node | What it is | Damage path |
|---|---|---|
| `grug_nether:lava` | not a liquid: `glasslike`, never flows, light 13, `liquid_move_physics` with `move_resistance` 7 (it moves like lava: a body sinks slowly and swims out), not pointable, groups `lava = 3`, `igniter = 1` | the `lava` group: a player's engine node-damage tick becomes 20 % of the pool (`combat.lua`), a mob's mobs_redo lava branch 20 % (`grug_mobs/env_damage.lua`); mobs keep off it (`is_node_dangerous`) |
| `grug_nether:glowing_brimstone` (Round 90 GEN2, `glow.lua`) | solid rock like brimstone (not dug, not blown up, no drop, no ground content), light 8 (`N.GLOW_LIGHT`, the user's pick), the brimstone sheet with ember cracks (`tools/r90_gen/glow/texture.py`) | in a floor: a player standing on it (the node 0.1 below the feet, `floor(y + 0.4)`; the 1 s player pass) loses `ceil(5 %)` of the pool per whole tick of the visit's elapsed time (rounded as `grug_core/environment_damage.lua` counts ticks, at most 2 a visit, `CAP_TICKS`), a `set_hp` with `custom_type` `grug_nether:glow` (hazard damage, its own death line); no `damage_per_second`, so no creature takes anything |
| `grug_nether:poison_water_source`, `_flowing` | default water's fields, green, `liquid_range` 0 (never flows), not renewable, not buildable, groups `water = 3`, `liquid = 3`, `grug_pool_damage = 5` | `grug_core.node_pool_damage`: 5 % of a swimmer's pool a second; drowning like water; boat water by the `water` group |

The lava guard is not involved (nothing flows). The generator writes these
nodes by name.

## Gas clouds

Clouds are memory, not saved state: the layout's owner adds them at each
start (after `grug_nether` has loaded) and a Nether reset needs no stored
clear. `grug_nether.gas`:

| Call | Does |
|---|---|
| `add(id, {x, y, z, r})` | adds or replaces cloud `id` (number or string); `0 < r <= gas.MAX_RADIUS` (8); false for invalid input |
| `remove(id)`, `clear()`, `count()` | the set |
| `ignite_at(pos)` | fire at `pos`: lights every ready cloud whose sphere, widened by `gas.REACH` (1), holds it; returns the number lit. The seam for any later fire (a fire ability's impact, scripted lava, a mob's blast) |
| `clouds_at(pos)` | the clouds whose sphere holds `pos` |

What lights a cloud today: a torch placed within reach (`torch.lua`), and
fire standing within reach of a ready cloud near a player (a torch or a
`group:igniter` node, Nether lava among them: one `find_node_near` per cloud
at most every `gas.FIRE_CHECK` = 5 s, in the look pass below). A cloud beside
lava therefore bursts again each time it has grown back (about 31 s measured).

The chain (`gas_chain.lua`, pure): clouds whose spheres come within
`LINK` (1) nodes are linked; a burst lights each ready linked cloud `HOP`
(0.3 s) later. Each cloud bursts at most once per chain, a chain schedules at
most `MAX_CHAIN` (32) bursts, a burst cloud is spent for `REGROW` (30 s),
longer than any chain ((32 − 1) × 0.3 = 9.3 s). Since Round 91 (PLACES) a cloud may
carry its own `regrow` (at least `MIN_REGROW`, 2 s: a Sulphur Geysers' vent grows back
within its place's period, its owner's `regrow = period − 1`, grug_mapgen main.lua),
and a chain keeps its own record (`seen`) so it schedules no cloud twice whatever the
regrow; the Sulphur Geysers' clock (grug_nether places.lua) bursts each vent's cloud
through `ignite_at` once a period at its phase while a player is within 48 nodes, six
rising motes over the vent 1.5 s before. A burst costs every player
inside the sphere 25 % of its maximum health (half, rounded up, under the Sulphur-cured
boon of a Sulphur Geysers' bloom: `gas.cured`, Round 91 PLACES) (`set_hp` with
`custom_type = "grug_nether:gas"`, naming nobody) and no creature anything (the
user's ruling 13, Round 90 FIGHT: gas is for players to dodge, not a weapon against
the creatures), and changes no terrain.

**A burst throws torches down** (the user's proposal, Round 90): every torch
(group `torch`) in the band within the fire check's reach of the cloud, the
cube of half-size ceil(r + 1) round its centre's node (larger than the
sphere, so no torch that would light the cloud again survives; the fire check
uses the same integer centre and cube), comes off and lies there as
the item a dig gives. This is a burst's one node change; a placed torch is no
terrain, and it goes through `grug_nether.remove_torch`, which asks nothing
but "a torch in the band". Lava beside a cloud stays, so a lava-fed cloud
keeps its rhythm, while a placed torch lights its cloud once. The work is one
`find_nodes_in_area` over that cube (at most 19³ = 6,859 nodes at r 8, 9³ at
r 2.5). One burst leaves at most `DROP_SINGLES` (3) item entities plus one
stack per kind of torch item beyond full stacks: the first three torches drop
where they stood, the rest lie as one stack per kind (split at the item's
stack max) at the last torch's place; with the two kinds today (the ordinary
and the Anthracite torch) at most 5. A dropped torch that lands in Nether lava
burns up, as any flammable item in lava does.

A burst has **no line-of-sight test**: it reaches every body within its
radius (up to 8 nodes), through a thin wall too, so the generator keeps a
cloud's sphere away from the neighbouring ways it should not reach.

Particles go through `grug_core.particles` (spawners of at most 1 s). The
look pass (`grug_core.register_player_pass`, 1 s) shows each player in the
Nether, on its own visit, the 12 nearest ready clouds within 32 nodes, to that
player alone (`frame.viewer`, the helper's one private use): a player near a
cloud sees it within about a second however many others are in the Nether. A
cloud's spawner is 2 motes of up to 3 s, so about 6 alive per cloud and
**about 72 idle motes on a client, at most 96** (the client spreads a spawner's
motes over its second, so four spawners can overlap); server-wide at most 12 one-player spawners a
second per player in the Nether. A visit costs one nearest-cloud lookup and
never walks all players or all clouds. A burst is public: 10 particles of
0.6 s. Measured costs (engine probe `tools/r90_hazard`, the final boot of the
lane on the merged branch, under shared load, while a burst still hurt mobs): a
burst 42 µs, the nearest
lookup 17 µs, a fire check 10 µs.

## Torches

`torch.lua`, after the user's ruling of 2026-11-29: everyone may place and
remove torches in the Nether, whoever placed them. In the band
`core.is_protected` refuses everyone (lane ZONE, `protection.lua`) except a
torch being placed through `placement.lua`'s seam
(`grug_core.placement.torch_placer`; group `torch`, in the arrival hall too)
and what a world exception allows. `grug_nether.torch_rule(pos)` is that
exception (`grug_core.register_world_exception`): true for any torch in the
band, the hall included, so any player digs it and gets it as an ordinary dig
gives it; nil for every other cell, so ZONE's rule and its hint ("only
torches can be placed") answer there. Nothing is recorded: the torches are
nodes in the band's map blocks, which the platform's delete takes at a Nether
reset. A mob's script removes one with `grug_nether.remove_torch(pos)`. A
torch placed within a cloud's reach lights it (`gas.ignite_at`), and the
burst throws it down (above).

## Hazard damage and the boat

`grug_core.is_hazard_damage(reason)` (`environment_damage.lua`): the engine's
node-damage tick, drowning, suffocation and every `custom_type` registered
with `grug_core.register_hazard_damage` (the gas and the glowing floor). The mount HP observer
(`grug_mounts/entity.lua`) keeps a boat's rider seated through it; mounts are
unchanged. `grug_core.register_death_cause(key, category, lines)`
(`death_messages.lua`) gives poison water, gas and the glowing floor their death
lines.

## Mood

`grug_core/atmosphere_zones.lua`: `mood_key_at` asks `place_at` first; the
moods `nether` and `nether_hall` hide sun, moon and stars, which
`set_atmosphere` (`atmosphere.lua`) sends only into and out of such a mood
(nil resets them to the engine's defaults). Their fog is near black, so a
sealed cavern stays at light 0 and reads dark at any distance, but for the few
nodes of glowing brimstone in its walls, roof and floor (light 8, GEN2), which leave
about half of the walking cells dark.
