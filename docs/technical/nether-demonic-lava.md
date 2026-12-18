# Demonic lava (implementation)

Round 91 lane LAVA. The mechanism of the boss encounter's scripted lava (the design
[round91-yokehorn-design.md](../planning/round91-yokehorn-design.md) §4): one
node and one writer that lays it and takes it away again. The code is
`mods/ITEMS/grug_nether/demonic_lava.lua`, the table `grug_nether.demonic_lava`; it
knows no boss, hall or altar. The fixture is `tools/r91_lava/portable_test.lua`, the
engine probe `tools/r91_lava/run.sh` with `grug_probe_r91_lava` (a stand-in arena,
`stand.lua`, that the fixture builds too).

## The node

`grug_nether:demonic_lava`: the Nether lava's tile turned crimson
(`tools/r91_lava/tint.py`, a hue shift of the palette of default's animated lava),
`glasslike`, no liquid (the engine moves nothing, the lava guard is not involved),
`walkable` false, `liquid_move_physics` with `move_resistance` 3 (the lake's is 7),
not pointable, diggable, buildable or floodable, no drop, no blast. **Air's lighting
flags** (`paramtype` light, `sunlight_propagates`, `light_source` 0): a swap between
air and it keeps the cell's light without a lighting update (`map.cpp`
`addNodeAndUpdate`). Group **`lava`**: the engine's node-damage tick, which
`combat.lua` turns into 20 % of the pool a second that no shield soaks
(`grug_core.is_engine_lava_damage`, `bypasses_absorb`); mobs_redo's lava branch (20 %
of a creature's pool, `grug_mobs/env_damage.lua`) and its danger test
(`is_node_dangerous`, so creatures and `grug_nav` keep off it); hazard damage for a
boat's rider. `damage_per_second` is Nether lava's 8 (only the tick's switch). Not in
`nether_keep`: the generator's rewrite of a neighbouring chunk erases it, which is a
restore too.

## The rules

- **Written only into air**, only inside an open session's box. A cell that holds
  anything else (a torch, a block, the lake) is skipped; a flow treats it as blocked.
  So whatever lava covered, its restore is air, and nothing needs remembering.
- **A vanish swaps back to air only a cell that still holds demonic lava**: safe to
  repeat, and it never removes a node someone put there in between.
- **One absolute clock** (`L.now()`, `core.get_us_time` in seconds). Every cell has
  its due times; a late server step makes that step late and shifts nothing after it.
- **At most `MAX_PER_STEP` (128) events a server step** (appearances and vanishes,
  every session together), the rest on the next steps in due order (equal times in
  the order scheduled): the path (140 cells with its shelves) in two steps, a rim
  quarter (about 94 on the plateau of radius 16, Round 91.1) in one. The design had 64; the probe's cost (below) allowed more, and the boss
  lane's client measurement on the real arena found no reason for 256 (Round 91 BOSS:
  no cell lost on either client). An event a drain
  or a join made stale costs nothing, and when stale events outnumber current ones
  (or none is current) the heap is rebuilt from the current ones, so a closed,
  settled session leaves nothing behind.
- **"Until drained":** a `vanish_at` of `math.huge` is allowed (the path's closure,
  the foreclosure); once the cell is drained it costs nothing. An `appear_at` must be
  finite.
- **At most `MAX_LIVE` (1,050) live cells a session** (900 until Round 91.1: Yokehorn's
  plateau at radius 16 holds at most 1,026 at once, the foreclosure's 886 stand columns and
  the closed path's 140; 758 at radius 13; `tools/r911_yoke_hall` counts them). A cell that
  comes due while the session holds the cap is cut; since the writer goes in due order, the latest due (a
  flow's farthest ring, a list's tail) are the ones cut.
- **Nothing is saved.** The live set is memory. An LBM run at every block activation
  (`grug_nether:demonic_lava_sweep`, `run_at_every_load`) swaps every demonic lava
  node not in the live set back to air: after a restart the live set is empty, so
  every cell the map saved goes at its block's first activation; a block unloaded and
  activated again during a fight keeps its live cells. A cell whose block is not
  loaded when it should vanish is left alone and leaves the live set, so the sweep
  takes it at the next activation. A block that is loaded but never activated (no
  player or forceload near it) keeps saved lava until it is; it hurts nobody there,
  since bodies stand only in active blocks.
- **The terrain rule** (AGENTS.md, terrain-damage guard): the band answers
  `world_alterable` false everywhere; this writer is a recorded exception like the
  generator's own writes: only air is covered, only inside the box the encounter
  opens, and every cell goes back to air on its clock, at the drain or at the next
  activation.
- **Two more deliberate departures from AGENTS.md** ("Performance basics"):
  - *An unthrottled globalstep.* The rule asks for a dtime accumulator. The writer
    runs every step because a due cell must be at most one step late (an accumulator
    would make every cell up to its period late, and the clock is absolute anyway).
    With an empty heap a step returns at once (0.001 µs measured), with only far
    events it reads the clock and the heap's top (0.03 µs).
  - *A `run_at_every_load` LBM as the restore.* The rule keeps LBMs for activation at
    the current version. The sweep must run at every activation because the live set
    is memory: after a restart or an unload during a fight only an every-load check
    can tell saved lava from live lava, and it is what makes a journal unnecessary.
    It costs ordinary blocks no extra scan (the engine's LBM lookup is shared with the
    every-load LBMs that already exist, `blockmodifier.cpp`).

## The interface (`grug_nether.demonic_lava`)

| Call | Does |
|---|---|
| `open({minp, maxp, heights})` | a session over the box (inclusive) with its height grid `heights[x][z]` = the floor node's y (nil: no floor, the lake). Returns the session, or nil and `"busy"` (the box overlaps an open session's, or a closed one's still draining), `"outside the Nether"` (the box reaches above the band), `"no box"`, `"empty box"`. Sessions are independent; the step cap is shared |
| `read_heights(minp, maxp)` | the grid from the map: one VoxelManip read; scanning down each column, the first walkable node is the floor, a liquid or lava first means none; air, demonic lava and nodes a body passes (a torch) are looked through. `scan_heights(minp, maxp, name_at)` is the same on any reader |
| `height(s, x, z)`, `feet(s, x, z)` | the grid's floor; the feet cell over it (nil off the grid or the box) |
| `schedule(s, pos, appear_at, vanish_at, report)` | one cell on the clock; false outside the box, for a closed session, an `appear_at` that is not finite or an empty span (`vanish_at` may be `math.huge`). A cell already live in the session when this one comes due keeps the later vanish (a join). With `report` (from `new_report()`) its outcome is counted there |
| `fill(s, cells, appear_at, vanish_at)` | a list with one span, in list order (the bound cuts its tail); returns the number taken and its report |
| `flow(s, pos, at, life, budget, max_cells, keep)` | a flow from the column of `pos` (below); `budget`, `max_cells` and `keep(x, z)` (a column it never enters) are optional, each left out takes the shared default; returns the flow, a report with `planned`, or nil over the lake or from a kept column |
| `furrow_cells(s, from, to, width)` | the feet cells of the columns within `width / 2` (`FURROW_WIDTH` 3) across the line and half a node past its ends, in order along it, each with `d` (its distance from `from`) |
| `furrow(s, from, to, at, speed, life, width)` | those cells as a body travels the line: each appears at `at + d / speed` (`FURROW_SPEED` 10) and lives `life` (`FURROW_LIFE` 8); returns the number taken and its report |
| `drain(s, at, filter)` | every cell for which `filter(record)` is true (all without one; a record has `x`, `y`, `z`): a pending one is cancelled, a live one vanishes at `at` (now) unless sooner. A flow whose cells are cancelled spreads no further. The session stays open |
| `close(s, at)` | drains everything at `at` (now; a cell drained sooner keeps its time) and takes nothing new; the box is free once the last cell is gone. `drain(s, now, on_plateau)` then `close(s, now + 10)` ends an attempt in one go |
| `count(s)` | live and pending cells |
| `stats()` | events in the heap, sessions in the list, live cells over all sessions |
| `is_live(pos)` | whether the cell is in the live set |
| `now()` | the clock |

Round 91 BOSS ([nether-yokehorn.md](nether-yokehorn.md)) ships the node as it is (light 0;
the lit variant measured on the real arena, the plateau lit by its glowing floor) and keeps
the cap of 128. The boss lane's uses, by the design: the path's closure is a `fill` of the path and
its shelves; the column a `fill` of its 3 × 3 × 10 cells over the pool; a pour a
`flow` with its own numbers and the altar's kept columns (Round 91.1, below); the yoke's
furrow the `furrow_cells` of each stretch the body travels, scheduled at once without the
altar's kept columns; the rim floods and the foreclosure `fill`s of the rings built from
`feet` (the path and the foreclosure with `vanish_at = math.huge`, "until drained");
the attempt's end `drain(s, now, on_plateau)` then `close(s, now + 10)`. The Tithe
Altar's arena ([nether-altar.md](nether-altar.md), Round 91 ALTAR) opens the session at
the offering, fills the path, ends the attempt and hands the open session to the boss
(`A.session()`). A torch cell is skipped, so torches would keep cells dry: the arena
removes every torch in its box at the offering and refuses new ones while the altar is
not idle (the user's ruling "torches beat the lava" made that its rule). A pour on the
rim's outermost cell writes one cell (the boss lane's). One boss fights at a time per
layout: the arena's second `open` is refused while the first is open or draining.

**The report** (`new_report()`, returned by `fill`, `furrow` and `flow`): `taken`,
`written`, `joined` (live lava lay there already, the later vanish kept) and
`skipped`, a list of `{x, y, z, why}` filled in as the cells come due: `"blocked"` (a
node other than air: a torch, a block, or for a flow live lava), `"unloaded"` (the
block was not in memory) or `"cut"` (the session held `MAX_LIVE`). Cancelled cells
are not listed. A fill came whole once `written + joined == taken`; the arena reads
the path's report after its due time and cancels the summoning when it is not whole.

## The flow

A source at column s: its feet cell at `at`, then one ring every `FLOW_TICK` (0.25 s),
decided as each cell is written, against the world as it is then. A front cell
looks at its four neighbours: a column of the box without a floor is the lake (it
pours away there, nothing is written); a lower column whose feet cell is air, not lava
and not yet this flow's is a way down; a level one is a way on. If it has a way down
or borders the lake it spreads **only down**, and a cell reached so gets
`FLOW_BUDGET` (3) level steps; otherwise it spreads level with its budget less one.
It never climbs and never leaves the box. At most `FLOW_MAX_CELLS` (48) cells; each
lives `FLOW_LIFE` (12 s) from its due arrival, so it drains in the order it came, the
source first. These three are the shared defaults; a caller may pass its own budget, cap
and life, and a `keep(x, z)` whose columns are walls to the flow (a source in one writes
nothing). Yokehorn's pour passes its own since Round 91.1 (ruling 11; `yokehorn_rules.lua`
`POUR_FLOW_BUDGET` 2, `POUR_FLOW_CELLS` 24, `POUR_FLOW_LIFE` 8 s) and the altar's kept
columns (`Y.altar_keep`).

On the stand-in plateau (rim 0, middle ring +1, crown +2, radius 16 since Round 91.1 with
the terraces 11.5 and 6.5, its lake 5 past the rim; the fixture's printed shapes): a source
on the rim's outermost cell writes 1 cell (it borders the lake), one cell in from it 13, in
the middle of the rim ring 20; on the middle ring 39 (16 of them run down onto the rim), at
its inner edge 17; on the crown's edge 17 (16 down on the middle ring); in the crown's middle
25 (a puddle of radius 3 that stays on the crown); on the path 17. At radius 13: 1, 12, 17,
32 to 36, 33, 25 and 17. The design's first numbers were 5 to 8, 20 to 30 and a
puddle of radius 3 to 4.

The pour's numbers on the same stand and sources (`tools/r911_yoke_tune`, Round 91.1, the
stand at radius 16): the rim's outermost cell 1, one in from it 8, the middle of the rim ring
12; the middle ring 22 (9 of them down on the rim), its inner edge 9; the crown's edge 10 (9
down on the middle ring); the crown's middle 13 (a diamond of radius 2, 5 across); the path 11
(at radius 13: 1, 8, 11, 21, 9, 10, 13, 11). On the real plateau of radius 16 (every feet cell
of the plateau, its shelves and the landing a source, outside the altar's kept columns): 1 to
24 cells, 106 of 873 sources at the cap of 24 (12 more in the kept columns pour nothing), the
longest pool gone 9.25 s after it landed (radius 13: 84 of 605 at the cap).

## Costs (the probe, stand-in arena)

One headless boot, no client, the engine's default server step of 0.09 s
(`tools/r91_lava/run.sh`, Round 91 lane LAVA):

| What | Measured |
|---|---|
| the idle step (no session; a session with one cell due in an hour) | 0.001 µs; 0.03 µs a call |
| a step at the old cap (64 events: get_node_raw and swap_node each) | covering 979 cells: p50 0.17 ms, max 0.34 ms; a full drain of 900: p50 0.14 ms, max 0.23 ms |
| the path's 102 cells (cover and vanish) | 4 steps, max 0.27 ms |
| three flows at once (25 + 36 + 17 cells) | max 0.29 ms a step; at most one step late (max 87 ms) |
| `read_heights` over 75 × 14 × 43 | 0.73 ms |

**The cap is the clock's limit, not its cost** (measured at 64, raised to 128 after
the review): at one step every 0.09 s, 64 a step is
about 710 cells a second, so the path's 102 cells take two steps (the second 90 ms
late), the plateau's 530 nine (0.8 s), and 979 at once sixteen (the last 1.4 s late),
while a full step costs a fifth of the design's estimate of 1.6 ms. Each step of four
or more edits also resends the touched blocks to every client that holds them
(`server.cpp`); the client side is the arena's measurement (design §4.6, §4.7).
