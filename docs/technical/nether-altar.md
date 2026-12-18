# The Tithe Altar and its arena (implementation)

Round 91 lane ALTAR. The summoning and the encounter's boundary of the Nether's boss (the
boss design [round91-yokehorn-design.md](../planning/round91-yokehorn-design.md) sections
1.1, 1.5, 3 and 5.3; [round91-plan.md](../planning/round91-plan.md) §4
ALTAR and the rulings 2.3 and 2.6). The boss and his adds are the boss lane's: the arena
knows no boss, only the hooks one registers. Code:
`mods/ITEMS/grug_nether/tithe_altar.lua` (the node) and
`mods/ENTITIES/grug_mobs/nether_altar.lua` (the arena, `grug_mobs.nether_altar`), with
two extensions in `bosses.lua` (the settle by roster) and `grug_quality` (the reward kind
`nether`). The fixture is `tools/r91_altar/portable_test.lua`, the engine probe
`tools/r91_altar/capture.sh` with `grug_probe_r91_altar`.

## The node

`grug_nether:tithe_altar`: a node box within one node (a plinth, a body, a table top,
two horns at the back), tiles drawn by `tools/r91_altar/altar_tex.py` (`--check`; CC0,
original): basalt with crimson veins, the coin slot lit on the front (the −z face), a lit
bowl on top. Solid, never dug, never blown up, drops nothing, no ground content (like
brimstone). `paramtype2 = "facedir"`: the generator writes it at the layout's
`altar.node` with `param2 = core.dir_to_facedir(altar.axis)`, which turns the slot
toward the path and the beach. Nothing places it at runtime (the probe does, for its
test only).

**Light:** `light_source` 9, about 8 beside it. The hall is lit by its lake, and the
plateau's crown reads 0 from the lake alone (Round 91 HALL). Measured on the real hall of
radius 13 (seed 12345, the engine probe, Round 91), without → with the node: beside the altar 4 → **8**, the
crown's edge toward it (5 from the centre) 0 → **1**, the crown's middle **0 → 0**, the
middle ring on the beach side 1 → 1, the rim there 7 → 7 (the lake). So the altar lights
its own corner of the rim and nothing of the crown. The user's answer (2026-12-01) was
light from the floor: since Round 91 PLACES glowing floor nodes on the plateau
(`altar.glow`, `N.HALL.FLOOR_GLOW`; seventeen since Round 91.1's plateau of radius 16,
thirteen before) bring every plateau cell to light 3 or more (at radius 16 the rim 3 to 9,
the middle ring and the crown 3 to 7; `tools/r911_yoke_hall`)
([the generator](nether-generator.md#the-altars-long-hall)).

## The state

One altar a layout, one state: **idle → summoning → fight → clearing → idle**. Nothing of
it is saved but the open offering (below); every start is idle.

| Step | When | What happens |
|---|---|---|
| **The offering** | a right-click on the altar with `PRICE` (40) branded coins in hand, only while idle | every test that can refuse comes first (no hall, no boss registered: "The altar is cold."; not idle: "The altar is still warm."; fewer than 40 coins in the stack in hand (the price is taken from that one stack, never across stacks): "The altar asks for 40 branded coins in one stack."; LAVA's session refused: warm). Then, in the same callback: the state becomes summoning, the torches go, the path is scheduled, and last the open offering is written and the coins are taken from that stack (an error before that takes no coins and leaves no record). Two offerings in one server step take one price: the second keeps its coins. The offering opens LAVA's session over the arena's box (one height-grid read), removes every torch in the box through the torch rule (`grug_nether.remove_torch`) and schedules the path and its shelves to turn to lava at the closure, "until drained". Line to the hall: "The altar takes the coins. The lake answers." |
| **The warning** | `WARNING` (6 s) | embers along both edges of the path, the slot's glow; at 2 s "The path begins to burn."; anyone may leave or come |
| **The closure** | at 6 s | the **roster**: every living player on or over a cell of the plateau, its six shelves, the landing or the altar's table top (the cell over its node: one jump over the rim), of either faction. A player on or over the path is moved to the beach. Then, once LAVA's report has every path cell's outcome (at most `CLOSE_WAIT`, 2 s): the fight begins only if the path is **whole** (`written + joined == taken`, and `taken` = every path column) and the roster holds someone; the boss's `summon` hook runs; line "The way back is lava now." Otherwise the summoning is **cancelled**: the lava drains at once, the coins go back to the offerer (into the inventory now, or owed), and a line says why ("The lava does not close the path", "Nobody stands on the plateau", "The lake does not answer": `summon` returned false) |
| **The fight** | until a wipe or a kill | once a `CHECK` (1 s): a roster player who died stays on the roster as dead (credited at a kill); one who logged out or is alive outside the arena (Return Home, any teleport; at once for grug_home's teleports) leaves it; any other living player in the arena is moved to the beach; with no roster player alive in the arena the attempt is a **wipe** |
| **The end** (`A.finish`) | a kill (`A.boss_died`), a wipe, a cancel, a boss lost ("gone") | first the coins (below), then the boss's `clear` hook (for every `summon` that was called, one that answered false too), the ledger reset, the plateau's lava now and the path's `PATH_DRAIN` (10 s) later (`drain` then `close`); a kill and a wipe spend the coins (ruling 2.3.1), a cancel and "gone" give them back; the roster goes; **clearing** until the session's last cell is gone, then idle |

"The arena" (`A.inside`) is the fight's space: within `A.inside_r()` of the plateau's
centre, the bound of the pool's natural outline the generator publishes (the altar data's
`pool_hi`, 29: the outline runs 23.5 to 29 from the centre since Round 91.1, 20.5 to 26
before) and `INSIDE_MARGIN` (2), so 31 (28 before), from 6 rows under the rim to 14 over it, or on or over the
path. So the whole lake round the plateau is the arena: a roster player wading it stays on
the roster, an outsider wading it is moved to the beach; the corridor's lava beyond that
circle and the beach are outside. "On or over a cell" is from 1.5 under its feet row to 14
over it, so a jumping player counts. The lines go to the hall's players: from 14 behind the
beach's return point to the lake's far side along the axis (the arena's radius), 24 to each
side (the corridor's walls lie 9 to 13 from the axis), and the whole lake within the
arena's radius, 20 rows up or down. The fixture's case E fails if the generator's outline
outgrows `pool_hi`.

## The boundary, point by point (the design's §3)

| Point | How it is met |
|---|---|
| Who is inside when the path closes | the roster at the closure (above); only roster players alive in the arena are targets of the encounter (`A.targetable`, `A.players` as the kit's `players`), and a hit on the encounter's own creatures from anyone else does nothing, with the hint "Out of its reach" (`A.guard`) |
| More than four | allowed; the arena counts nobody and caps nothing (the Bailiffs' scale and the pour marks are the boss lane's, ruling 2.6.5; his health is not scaled, ruling 2.3.2) |
| A player who logged out on the plateau and joins after the closure | the join callback moves any player in the arena to the beach while a fight runs, before the first server step (`grug_core.cancel_dash`, then `set_pos`); a roster player who logs out leaves the roster at once (no credit); with no fight a joiner stays |
| Two offerings at once | one state, the test and the coins' removal in one callback: the second offering hears "The altar is still warm." and keeps its coins |
| Other ways across | none besides lava: no teleport leads onto the plateau (a future one asks `A.inside`), the reach proof of the generator; a living outsider found in the arena during a fight (one who waded the lava) is moved to the beach |
| What a wipe cleans | `A.finish("wipe")`: the boss's `clear` (the boss, the adds, his statuses), the ledger, every lava cell (plateau now, path 10 s later), the roster; idle when the path is clear |
| The offering is paid exactly once | taken with the state change and `yokehorn_open` in one callback; a kill or a wipe deletes it; a start that finds it (a crash or restart in any state) turns it into a refund given at the next join |
| The personal lockout | the world bosses' rule: `grug_boss_lockout:nether:yokehorn` in player meta, 24 hours from receiving the reward; a kill inside it credits (the boss-kill callbacks) and gives nothing; the offering and the fight are never locked |
| A death to his lava | credit by roster: at his death every roster player the ledger names (hit him or an add, healed or shielded a participant) and who is online is credited, dead or alive (`grug_mobs.boss_settle` with the roster, no range, no grace) |

**Also while the altar is not idle:** no creature of the Nether's cast targets or enters
the plateau, path or shelves (`grug_mobs.nether_reaches` answers false for a player there
and for a creature standing there; its target veto, punch rule and leash ask it,
`nether_places.lua`), and no torch is placed in the arena's box ("The altar's heat
snuffs the torch.", a wrap of `core.item_place_node`). A push carries a player only
v²/40 nodes: nothing here moves a player by a push; every relocation is
`grug_core.cancel_dash` then `set_pos` to the beach's return point.

## The boss lane's API (`grug_mobs.nether_altar`)

| Call | Does |
|---|---|
| `register_boss({summon = fn(A) -> bool, clear = fn(A, why)})` | once. `summon` at the closure starts the fight (the column, the rise); false cancels with the coins back. `clear` at the attempt's end takes back what the boss left: why `"kill"`, `"wipe"`, `"cancel"`, `"gone"`; it runs for every `summon` that was called (also one that answered false, which may have spawned something), never before one, and after the coins are settled (spent or given back), so a failing hook can neither refund a paid kill nor keep a record |
| `attempt()` | the attempt's number, raised at every closure: an add or a timer stamps it and compares, so nothing of an earlier attempt acts in a later one |
| `register_on_roster(fn(name, why))` | a roster player died (`"dead"`: it stays on the roster, credited at a kill) or left the fight (`"left"` a logout, `"teleport"` a grug_home teleport out of the arena, `"moved"` found alive outside the arena by the once-a-second look): debt and marks need no polling |
| `state()` | `"idle"`, `"summoning"`, `"fight"`, `"clearing"` |
| `hall()` | the layout's altar table (`grug_mapgen.nether.altar`, read-only) or nil |
| `session()` | the open LAVA session during the fight and the clearing (the boss's column, pours, furrow, floods: they drain with the attempt) |
| `roster()` | `{name -> "in" \| "dead"}` |
| `players()` | the roster players alive in the arena, by name: the kit's `players` |
| `targetable(player)` | a fight runs and the player is such a roster player |
| `guard(entity_name)` | on a registered entity: the target veto (`targetable`) and the punch rule (a hit from anyone else does nothing, "Out of its reach"). It wraps the **prototype's** `on_punch`: an entity that sets its own `on_punch` per instance must call through to the prototype's, or it bypasses the rule |
| `boss_died(self)` | the settle by roster under `BOSS_ID` (`"nether:yokehorn"`: the ledger, the reward kind `nether`, the lockout), then `finish("kill")` |
| `finish(why)` | ends the attempt (`"wipe"`, `"gone"`, `"cancel"`); the arena calls it itself for a wipe and a cancel |
| `line(text)`, `hall_players()` | a warning line to the hall's players |
| `on_plateau(pos)`, `on_path(pos)`, `inside(pos)`, `inside_r()` | the geometry above (`inside_r()` the arena's radius, nil without a hall) |

The boss's entity sets `_grug_boss_id = BOSS_ID` (his adds `_grug_boss_summon = BOSS_ID`,
so a hit on them makes a participant) and calls `guard` on his and their names. Yokehorn
holds the hooks since Round 91 BOSS ([nether-yokehorn.md](nether-yokehorn.md)): his
`summon` sets the "Sealed" status (`nether_sealed`) on every roster player, his `clear`
takes it back with the debt. `finish` runs once per attempt: an ending flag answers a call
that re-enters it (a `clear` that removes the boss reaches `finish("gone")` from his
`on_deactivate`) with false. A probe that wants a stand-in calls `forget_boss` first. The
reward: `grug_quality`'s `BOSS_DROPS` kind `nether`, two items at item level 70, always
gold (`gold_of.nether = 100`); nothing inside the lockout. Only the id `nether:yokehorn`
is that kind: the Cradleback's `nether:<record>:<site>` settles with a credit id and pays
her own reward.

## Saved state

| Key | Where | Life | Nether reset | Map reset |
|---|---|---|---|---|
| `yokehorn_open` `{offerer, price, time}` | `grug_mobs` mod storage | from the offering to the attempt's end | its clear turns it into a refund first, then deletes it; every start does the same | kept by `map_reset.lua` for that start, which turns it into a refund |
| `yokehorn_refund:<player>` (coins owed) | `grug_mobs` mod storage | until that player's next join; what does not fit stays owed, with a feed line; **a character's deletion clears it** and blanks the offerer of an open offering it made (`grug_mobs.forget_character`, listed in `grug_core.character_delete.MODS`), so no later character of the name receives it | kept (coins are not Nether-bound) | kept |
| `grug_boss_lockout:nether:yokehorn` | player meta | the existing lockout pattern (`bosses.lua`) | kept | kept |
| `grug_mobs:pending_boss_loot` | player meta | the existing loot queue | kept | kept |

Not saved: the state, the roster, the session's lava (LAVA's sweep takes it at the next
activation), the boss.

## Effects and cost

Particles: the path's embers, two lines of at most 16 motes twice a second for the 6 s
warning (about 50 alive, about 290 in all), the slot's glow (a spawner of 3 a second,
about 36). While idle the arena's step is one comparison; a running attempt looks at the
roster and the connected players once a second, and its own step runs every 0.2 s. The
offering reads the box's height grid once (LAVA measured 0.73 ms for a larger box).

## The fixture and the engine probe

`tools/r91_altar/portable_test.lua` (a fake engine; the real `demonic_lava.lua`,
`torch.lua`, `tithe_altar.lua`, `nether_altar.lua`, `map_reset.lua`, the hall data of
`N.arena_data`, the settle cut out of `bosses.lua`, the particle helper and, last,
`grug_quality`): the node; the offering's refusals and two in one step; the torches; the
closure's roster (both factions, in the air, a shelf, the landing; not the dead, the
logged out, the path, the beach); a path not whole (a blocked cell, an unloaded block),
an empty roster and a failed summon, each with the coins back; the fight's logout,
death, teleport, rejoin and outsider; the guard; the cast's calm; the kill's settle by
roster, reward, full inventory and lockout; the lava's drain; the wipe; a restart and a
Nether reset in each state with the refund at the next join; the map reset's keys; the
reward kind's roll.

`tools/r91_altar/capture.sh OUT_DIR` (`XVFB=`, three queue slots) runs two real clients
and two boots on one world (seed 12345). Its receipts (Round 91 ALTAR, every line PASS):
two offerings in one step (the offering's callback 1.3 ms with the height read, the
session and the fill), the torches removed and one refused, the closure with the path's
140 cells all lava and nothing else, the roster of both factions, a logout and a rejoin
on the beach in the join callback, the wipe (the plateau's lava at once, the path's
later, idle, no cell left), a guarded stand-in (an outsider's hit nothing, the roster's
landed), the kill's settle into a full inventory's queue and the 24-hour lockout, a
shutdown in a fight; at the next boot the refund of 40 coins and the two gold items at
item level 70 at the join, no open offering, no lava in the arena once its blocks were
active, the altar idle.
