# World preparation

Decided 2026-09-21 (last revised 2026-10-15, Round 49); implemented.


### Preparation modes and readiness

- Option B only: preparation before players enter normal gameplay. No background
  idle-generation mode and no separately implemented LuaJIT world writer.
- Exactly one Grudgelands boolean in `minetest.conf` selects full-world versus
  starts-only preparation at the **first startup of a fresh world**.
- Persist the selected mode immediately, before queueing preparation. It is
  immutable for that world. Later configuration edits cannot switch the mode.
- A **map reset** of the hosting platform's
  [upgrade contract](../technical/upgrade-contract.md) (§3) keeps the mode and
  discards the plan and its progress: the world's selected preparation starts
  again from its first unit at that start, and players wait as on a new world.
- Full-world mode replaces starts-only mode; do not queue both schedulers.
- One waiting UI handles both modes, shows actual progress and an estimated
  remaining time when enough timing evidence exists. Players cannot enter the
  unprepared world while the selected preparation plan is incomplete.
- Both modes must stop on a normal server-shutdown request and resume their
  deterministic chunk traversal after restart. Do not complete all remaining
  starts or the full world before shutting down.
- Bounds are named code constants, not additional configuration settings:
  x_min/x_max/z_min/z_max. Select heights per horizontal tile (see "Full-column
  extent"), not one global y_min/y_max slab. Cover both continents, the mainland
  frontier, both islands and a generous ocean margin.
- The ocean margin is **20 mapblocks = 320 nodes** around the map's extent
  (x ±4050, z ±3600 since Round 51; ±3600 × ±3200 before), rounded outward to
  actual generation boundaries; it covers the world's query bounds
  (±4190 × ±3740).
- A finished full preparation leaves nothing for the engine to generate while
  players walk, swim, ride or fly mounts up to the flight ceiling, or look around
  at the surface. On-demand generation remains only for:
  - mining deeper than the generate reach below the prepared bottom of a tile;
  - players building above the prepared top minus the reach (feet above
    y ≈ 671 where the column ends at 847);
  - admins above the flight ceiling;
  - positions outside the bounds;
  - servers whose `active_block_range` exceeds the generate reach: block
    activation emerges with generation (`ServerEnvironment::step`,
    `getBlockOrEmerge(p, true)`, serverenvironment.cpp:946-947); the engine
    default 4 lies inside.

### Full-column extent

- **Generate reach** R = (`max_block_generate_distance` + 1) mapblocks in nodes:
  the engine generates Chebyshev block shells up to that distance around the
  block of the player's base position predicted one block ahead
  (`RemoteClient::GetNextBlocks`). 176 nodes at the engine default 10. The
  effective setting is read once when the world's plan is created and persisted
  with it; a later edit does not reinterpret the plan (logged).
- **Neighbourhood window:** ceil((distance + 1) / chunksize) tiles on each
  horizontal axis (±3 tiles at chunksize 5 and distance 10), clamped to the
  bounds: every tile a player can stand in while this tile is within reach.
- **Top** of a tile's column: the higher of the flight ceiling
  (`grug_core.FLIGHT_CEILING`, shared with grug_mounts) plus 8 nodes of flight
  headroom and the window's highest surface/content plus 3 nodes of standing
  headroom, plus R, rounded outward to mapchunks.
- **Bottom:** the window's lowest surface envelope minus R, but never above
  the terrain fill floor y = −37 (`preparation_plan.lua` `FILL_FLOOR`, the
  mapgen's authored floor), rounded outward (Round 49, ruling 8 of the
  [native-first plan](../planning/mapgen-native-plan.md)). Where our surface
  lies above v7's, the mapgen's own Lua fills the terrain down to y −37, so
  the chunk holding that floor (y −112…−33) is always prepared and everything
  left below a tile's bottom is plain v7 work. Only tiles whose whole window
  lies at or above about y 144 (high massifs) reach lower than before. An
  existing world never takes the new bottom: its persisted preparation
  authority digests `preparation_plan.lua` and refuses the changed code, and
  a map reset starts a new plan.
- Surface and content heights are the surface envelope: land surfaces, the real
  bed of sea, lake and river water on the bottom side (players dive to any bed;
  user ruling 2026-09-28) and the water surface on the top side, functional
  surfaces, waterfalls,
  road decks and rails, decoded template reach, fitted
  settlement/POI/anchor boxes. Start readiness envelopes still apply over their
  tiles.

### Implementation constraints

- One scheduler and one immutable ordered work list definition for both modes.
  Starts-only uses the deduplicated union of all six necessary start envelopes;
  full-world resolves and generates one horizontal tile's column at a time in
  deterministic z/x order, bottom-up. No whole-world height prepass or global 3D
  list: surface statistics are scanned per tile, running ahead of selection by
  the neighbourhood window, and only the window's rows are kept (bounded memory).
  Use actual terrain/water/functional/content authority with boundary neighbors;
  center/corner-only samples must not miss narrow peaks or exposed cliff faces.
- Store mode, resolved bounds/order/chunk geometry and the contiguous completed
  cursor together so resume cannot reinterpret the same index differently.
  Full mode persists horizontal tile and inner-chunk progress plus the resolved
  current selection. Do not lose partial-tile completion on normal restart.
  This is current-world persistence, not compatibility with earlier versions.
- Supply the single native emerge worker through at most **two** outstanding
  mapchunk-sized requests. Refill from the main loop only, including selection
  while earlier work runs. Each request owns its outcome; persist only the
  contiguous successful prefix, never a later success across a pending/failed
  head. Failed requests pause new filling and retry their exact coordinates.
  There is no persistent out-of-order journal or custom worker fleet.
- Full preparation scans surface columns in cooperative **100 ms** slices
  per server step, checked after batches of 16 columns with an 8,192-column
  ceiling across that step. One source call/batch can exceed the time budget;
  this is not a hard real-time deadline. Stop early when the bounded queue is
  supplied; never busy-wait for native completion. There is no additional
  work-interval timer; UI notifications retain their separate 200 ms cadence.
  This work applies only while preparation is incomplete. Starts-only mode
  uses the same bounded request pipeline without surface scans. Completed worlds
  perform no preparation scans or dispatches, including after restart.
  Ordinary on-demand generation (including deep caves) retains the engine's
  existing behavior; global server-step and emerge-thread settings are unchanged.
- Derive the aligned mapgen-chunk grid from the engine's actual chunk origin
  and size, including negative coordinates. Each dispatched unit identifies exactly
  one aligned 3D mapchunk and its expected mapblock set. Count distinct successful
  block positions, accepting generated/memory/disk outcomes; duplicate callbacks
  or one successful corner must not mark the whole chunk complete.
- CANCELLED/ERRORED requests never advance the cursor. Bound retries and show
  an actionable stopped/error state rather than incorrectly reaching 100%.
- A completed emerge callback means generated/loaded, not necessarily already
  durable on disk. Verify the normal shutdown save ordering against the shipped
  engine. A partially completed final request may be re-requested on restart;
  existing blocks load instead of being overwritten. Do not promise zero replay.
- Graceful shutdown may finish the current native work unit and necessary
  saves. Do not promise cancellation halfway through a chunk. Lua shutdown hooks
  run after emerge workers stop; do not enqueue work from emerge callbacks or
  rely exclusively on a shutdown hook to break a pre-existing giant queue.
- Before implementing the scheduler, verify the actual stop path: server-step
  termination must prevent deferred dispatch from submitting another unit during
  teardown, while pending emerge callbacks settle without enqueueing directly.
  Prove this with the targeted native stop/resume test; a comment or shutdown
  boolean set only in the late Lua hook is insufficient. If the supported engine
  path cannot provide bounded stopping, report that blocker instead of silently
  adding an engine patch or claiming the contract is met.
- Diagnose the reported starts-only shutdown delay with a small native case;
  do not assert its root cause before measuring the actual engine path.
- Do not guarantee power-loss transactionality between separate map and mod
  storage databases. Any crash-hardening beyond safe bounded replay must be
  justified explicitly; clean stop/restart is the required acceptance case.
- An immutable world mode overrides later config edits visibly in the server
  log. Completed worlds skip preparation on later starts.
- Full-mode progress counts fully completed horizontal tiles, each only after
  all required Y chunks succeed. Starts-only retains completed chunk progress.
  Neither mode counts callbacks or attempts as completed work.
  ETA is approximate; show “estimating” initially, not a made-up duration.
- Retain the existing safe creation/stasis gate; full-world completion satisfies
  the start-readiness interface without running a second generation pass.
- No promise of zero subsequent loading: disk reads, network transfer, client
  mesh construction and travel outside the prepared volume still cost time.
- Do not confuse mapblocks (16 nodes per axis) with generation chunks
  (normally 80 nodes per axis). No 1,600-node ocean margin is required.

Surface travel, including mounted flight up to the ceiling, is the coverage
objective; deep mines are not. Exact savings are not a deliverable.
The initial ETA can be pessimistic and naturally fall after early progress; this
is accepted and must not trigger estimator tuning. An optional final runtime
estimate may use exactly one 60–120-second generation sample after implementation,
then normal shutdown; no repeated development timing runs or full-world test.

### Surface selection and current-world resume

Full mode walks horizontal tiles in z/x order and each tile's column bottom-up.
A tile's surface statistic reads every terrain column in its local rectangle,
including neighboring columns for cliff exposure and the decoded horizontal reach
of vegetation roots; its column then follows the window rule above.
Water columns contribute their real bed, however deep, to the bottom side and
their water surface to the top side. Functional
crossings and waterfall upper/lower heights join the same local envelope.

Decoded tree rotations provide conservative content height
allowances. Fitted settlement blueprints contribute their actual world boxes;
terrain-relative plots use the writer's reference-column height. Capital avenues
also include their authored neighboring-ground reach. Every start's full readiness
box is included wherever its horizontal footprint intersects a tile. Conservative
content allowances may apply where that content does not spawn.

Scanning advances in bounded local batches, ahead of the tile's first emerge
request by the neighbourhood window; after a restart it restarts at the window of
the next unresolved tile.
The current head's resolved Y interval and successful inner-chunk cursor are
stored together. Forward selections and request outcomes are bounded ephemeral
lookahead. On interruption they can be deterministically recomputed/re-requested
from the committed prefix; speculative chunks may already exist and then load
again. This does not advance saved progress over a gap or require a new saved
format. Resume validates engine geometry and stable semantic source/seed and
content-extents identity. Runtime content IDs are excluded from this identity,
because a normal restart may assign different IDs to the same registered nodes.
A mismatch stops preparation with a restoration message; there is no fallback
volume, old-plan reader or migration.

The persisted surface authority also binds a fixed, bounded source digest of
its live terrain/layout constructors and selection adapters. This is calculated
once at load and excludes engine-assigned content IDs; unchanged restarts must
remain stable, while changed terrain or selection semantics reject reuse.

## Scheduling and waiting

Use bounded productive work without artificial selection pauses; decouple UI
notification cadence from scheduler work. Preserve the surface envelope, one
emerge thread, ordered successful-prefix persistence and stop/resume. Constant
CPU utilization is not an invariant. Estimate remaining time from committed
tile progress and elapsed wall time, without summing overlapping request times;
the accepted approximate early-estimation behavior remains.

Pending preparation comes before faction/race/class creation; both page display
and receive-fields actions honor it. Escape dismisses the form without releasing
stasis, allowing the native menu on a subsequent Escape. Nothing reopens it by
itself: progress and a new failure update an open waiting screen or, when it was
dismissed, only the screen hint and the inventory formspec (which always shows
the current step, including the retry form; world.md §7, Round 24 ruling 32).
Readiness replaces an open waiting screen with the creation window (one
window since Round 35), changes only the hint when it was dismissed, and
releases an existing complete character without regranting its kit.

### The waiting point

The engine generates map around every connected player, frozen or not (the
active blocks and the block sending's view cone), so a waiting player would
compete with the preparation for the one emerge thread. Every player whose
wait ends in a teleport therefore waits at one fixed **waiting point,
(0, 31000, 0)**, from the moment the session starts
(`grug_classes/selection.lua`, `lock_player`, reached from `on_newplayer`
and `on_joinplayer`):

- **Moved:** a character with a map-reset backlog
  (`grug_core.map_reset.needs_relocation`; the relocation teleport ends the
  wait, [upgrade contract](../technical/upgrade-contract.md) §3.3), a
  complete character behind a Nether reset that stands in the Nether's band
  or still waits at the waiting point (Round 90; its trip home ends the wait,
  [upgrade contract](../technical/upgrade-contract.md) §6.3) and every
  character that is not complete: new, drafting, or created but not arrived
  (the arrival teleport ends the wait). This holds during and after the
  preparation.
- **Not moved:** a complete character without a backlog. It leaves the wait
  without a teleport, so it keeps its position (the Round 14 rule; today
  unreachable, because readiness is monotonic and a map reset gives every
  complete character a backlog, and kept as a guard).
- **A disconnect at the waiting point is safe:** the backlog record or the
  arriving mark stays until its teleport, so the next join comes back to the
  same wait (a Nether-reset backlog is recognised by the position itself: a
  complete character behind the Nether's record at the waiting point). The
  old position is not kept; none of the moved cases needs it.
- **Why this point:** with `mapgen_limit = 31007` and `chunksize = 5` the
  outermost generatable chunk ends at y = 30927 (`get_mapgen_edges`). Every
  chunk above fails `ServerMap::initBlockMake`, so its requests are cancelled
  without mapgen; at y = 31000 the whole active-block sphere lies there, and
  the point is inside the object limit. The client treats the unloaded blocks
  as solid (no fall). The block sender stalls at the player's own block,
  whose chunk can never be generated, so nothing below y = 30927 is requested
  either (0 chunks measured, `tools/r46_wt` engine run).
- **Join timing:** player meta is loaded before any callback, the map reset's
  applied value is fixed at mod load, and `on_newplayer` runs before the
  engine sends the first position, so a new client never sees the engine's
  spawn. `on_joinplayer` runs before the next environment step, so nothing is
  emerged at an old position; a stale client position is reset by the
  movement check like after any teleport.
- **Not used:** `static_spawnpoint` (builtin's spawn hook would also move
  every respawn there), a point anywhere else (its active blocks would be
  generated), spreading players over x/z (one shared point: any chunk a
  waiting player could ever cause would be generated once).
- **Accepted:** waiting players see each other at the point, and the
  atmosphere mood (resolved by x/z) is the Battlegrounds'. PvP location
  sampling and the location HUD skip creation stasis.

## Air-chunk fast path (emerge environment)

Chunks the writer provably cannot change cost next to nothing on the Lua side,
wherever they are generated (preparation or play). A chunk skips the writer
transaction when it lies above water level, the engine heightmap of the chunk
shows no native walkable node inside the owner, and the owner lies more than one
mapblock above the writer's surface/content envelope of its columns and their
content reach (the same envelope as full preparation). The transaction would
then return without any VoxelManip write, so content, param2 and light of the
chunk and its shell are identical. The envelope is per owner column, memoized
for recent columns; the fitted boxes and the owner's own columns are read
before the content-reach ring round them (Round 49), so a chunk its own
ground reaches decides at once. It never scans the world. Chunks with native
ground in the owner or near the envelope keep the full writer.

## Chunks below the writers (emerge environment, Round 49)

Underground chunks skip the writer transaction too, before any planning,
when their top lies more than one mapblock below the authored floor (y −37,
where the terrain fill, the strata and every other broad pass of the writer
stop) and below the bottom of every fitted settlement, POI and anchor box
over them. Since Round 49 native v7 places the ores, gems and cave plants of
native rock and nothing else of ours writes that deep, so the transaction
would change nothing there. With chunks at −32 + 80k every chunk from
y −113 down is skipped unless a fitted box reaches within a mapblock of it;
the chunk −112…−33 holds the fill floor and keeps the full writer. The test
reads neither columns nor the heightmap, so mining and caving deep cost the
engine's own chunk generation only. The argument per writer stands in
`wp40/air_chunks.lua`; a new pass of the writer that writes below y −37
outside a fitted box has to extend it first. The Miner's Guild rooms (Round
58) are no pass of the writer: their own step runs after it in every chunk a
room box meets, skipped chunks included, and writes only the room boxes
and their exits' plugs
([module guide](../technical/module-guide.md#mapgen-and-biomes)).
