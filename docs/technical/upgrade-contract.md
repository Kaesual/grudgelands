# Upgrade contract

Release mode starts with 0.41.0 (Round 41, the user's ruling 9 of
2026-10-07; [round 41 plan](../planning/round41-plan.md) §2.9–§2.10). The
hosting platform runs Grudgelands worlds (map, players and auth in
PostgreSQL, mod storage in SQLite) and is built against this contract (the
platform's task files `~/projects/kaesual-stack/.local/grudgelands-upgrade-contract-task.md`
and, since Round 43, `grudgelands-migration-contract-task.md` revision 2 in
the same folder; not in this repository; the pre-reset pass of §3.5 was
agreed on 2026-10-16, [round 50 plan](../planning/round50-plan.md) §2
"Platform agreement"). This file owns the game's side of it. The working
rules are in [AGENTS.md "Release mode"](../../AGENTS.md#release-mode).

<a id="1-four-outcomes"></a>

## 1. Outcomes

An upgrade of a world to a newer Grudgelands version is exactly one of the
first four, or a Nether reset beside them (since 0.90.0):

- **compatible:** nothing to do; the new code boots the world and reads every
  saved state. A best-effort intent, also for worlds in full-preparation mode:
  no saved test worlds prove it.
- **map reset:** the platform stops the server, runs the pre-reset pass of
  the target's tool (§3.5; for a target at or above the declaration's
  `map_reset_pass`), empties the map table, raises the setting
  `grug_reset_world` and starts the server; the game does the rest (§3).
  The seed and `map_meta.txt` survive.
- **migrate** (since Round 43): with the server stopped and the world backed
  up, the target version's migration tool converts the world offline, and the
  game finishes a step's online work at the next load and at each affected
  character's next join (§5).
- **new server:** the platform refuses the in-place upgrade.
- **Nether reset** (since Round 90, §6): the platform stops the server,
  deletes the Nether's map blocks (the band below the world, the bound in the
  declaration), raises the setting `grug_reset_nether` and starts the server;
  the overworld map stays. It also runs without any version move, on the
  operator's word; no scheduled job (§6.5).

Upgrades only go forward. A move's outcome is classified exactly as
`check_upgrade.py` `outcome()` decides it, from the entries the move crosses
(not as a first match down a list):

| Crossed | Outcome |
|---|---|
| any `new_server` entry | new server (whatever else is crossed) |
| a `map_reset` entry and a `migrate` entry (with or without `nether_reset`) | map reset + migrate |
| a `map_reset` entry (with or without `nether_reset`), no `migrate` | map reset |
| a `nether_reset` entry and a `migrate` entry, no `map_reset` | Nether reset + migrate |
| a `nether_reset` entry, no `map_reset`, no `migrate` | Nether reset |
| `migrate` entries only | migrate |
| nothing | compatible |

So a realm moving from 0.87.0 to 0.90.0 (crossing 0.89.0, 0.89.1 and
0.90.0) is Nether reset + migrate, not migrate alone. **A map reset includes
a Nether reset** (an empty map has no band, and the game counts a raised
`grug_reset_world` as a Nether reset, §6.1): the platform raises
`grug_reset_world` alone and leaves `grug_reset_nether` unchanged, whatever
it was, which the game's check accepts. **The Nether reset is never
skipped:** when a move crosses both a `map_reset` and a `nether_reset` entry
and the operator skips the map reset, the Nether reset still runs (the
delete and the raised `grug_reset_nether`, §6.5). **The steps of a combined
pass** run in this order: the backup, the tool, then the map's truncate
(map reset) or the Nether's delete (Nether reset), then the setting, then
the start. **The tool runs first** (since 0.50.0, the
declaration's `map_reset_pass`): before every emptying of the map one tool
run `--world <dir> --map-reset` packs the claims' containers from the old
map (the pre-reset pass, §3.5) and then runs the due steps; only after its
exit 0, with the `done` line carrying `"map_reset": true`, does the
platform empty the map and raise `grug_reset_world`. A step never reads the
map and never relies on map-bound mod storage (§3.2), which the game clears
only at the next load. For a target below `map_reset_pass` the old order
stays: the platform empties the map first, then runs the tool without
`--map-reset`.

What a change needs:

| Change | Outcome |
|---|---|
| Nothing saved changes meaning | compatible |
| World generation, or map-bound state (§3.2) the new code cannot read | map reset |
| A removed item: a step replaces or removes it in inventories, offline characters included, and the waiting packed belongings in `grug_housing`'s `recovered:*` entries and the item strings of their contents in the `packed:*` content keys (and in the `lists` of a pass the game has not cleaned yet; a step never reads the map: items in node inventories on the map stay, and at a map reset the pre-reset pass packs those in claims, whose unregistered items the game drops at the next load, §3.5), in the mail (since 0.48.0: the item strings of letter attachments in `grug_mail`'s mod storage, keys `box:<name>`, and the player list `grug_mail_out`), in the boss loot that did not fit (player meta `grug_mobs:pending_boss_loot`, a `core.serialize`d list of item strings handed out at the next join) and in the crafting jobs (player meta `grug_jobs:job` and `grug_jobs:queue`: the `consumed` stacks and an enchant or upgrade job's `target`, the gear stack it works on, as an item string); the first, 0.44.0, removes the mount items and every skill outside the hotbar (§5.8) | migrate |
| Restructured character state (talents, saved formats): a step converts it, offline or as online work at the character's next join | migrate |
| A reworked quest (its objectives, prerequisites or order changed): it takes a new id, and the old id is dropped as an unknown id (§4; Round 57 ruling 21) | compatible |
| Saved character or world state the new code cannot read that is not map-bound, when the round decides not to migrate it | new server |
| A protected composition rewritten inside its unchanged box, by a migration's online part (§5.9; the deliberate exception of Round 69 ruling 5 to "world generation needs a map reset") | migrate |
| A change to a validated world-creation scalar (`game.conf`'s mapgen pins, `r7_runtime.lua` `validate_live_scalars`) | new server |
| A change to a validated world-creation scalar the game forces over `map_meta.txt` itself (`core.set_mapgen_setting*` with `override_meta`, `r7_native.lua` `apply_and_validate_main`: the six v7 terrain and climate noise params and, since Round 49, `mgv7_spflags`) | map reset |

**Data migrations only through the tool, with a test:** a change to state
that is not map-bound and that the new code cannot read is converted by a
declared step (§5) whose test runs the step end to end, or declared a new
server; never converted at load by code
scattered over the mods (`tools/check_fresh_server.py` guards the retired
mechanisms and keeps the markers in grug_core's runner). Ids of items,
achievements and waypoints stay stable; a renamed item may keep its old
name with `register_alias` (`tools/check_fresh_server.py` allows it).
Quest ids change only for a good reason, and a quest whose objectives
change takes a new id (Round 57 ruling 21); unknown ids never crash (§4).
Mapgen parameters a version needs keep being set by the game itself.

Every lane states its change's outcome in its report and the reviewer checks
it ([round workflow §3](../process/round-workflow.md#3-gates)); the round's
declaration follows from them.

## 2. The declaration

`tools/web_data/upgrade.json`, exactly this shape (schema 4 since Round 90,
which added `nether_reset` and `nether_band_posy`; schema 3 since Round 50
added `map_reset_pass`; schema 2 since Round 43 added the `migrate` list of
the platform's migration contract):

```json
{"schema": 4, "version": "0.90.0", "map_reset": ["0.40.1", "0.46.0"], "new_server": [], "migrate": ["0.44.0", "0.45.0"], "map_reset_pass": "0.50.0", "nether_reset": ["0.90.0"], "nether_band_posy": -313}
```

- `version` equals `game.conf`'s `version`. Versions are
  `major.minor.patch`, compared numerically per component, and never
  decrease.
- Each list holds, strictly ascending, the versions that need that outcome
  when a world crosses them: a move from `a` to `b` crosses every entry `v`
  with `a < v <= b`. Entries are never edited or removed, every entry is at
  most `version`, and a new entry comes only together with a version bump.
- Each `migrate` entry `v` has exactly one step, which migrates a world of
  the previous version to `v` (§5.2). A pushed step is never changed; a fix
  is a later, new step.
- `map_reset_pass` is the first version whose tool runs the pre-reset pass
  (`--map-reset`, §3.5): 0.50.0, at most `version`, never edited once
  pushed. The platform reads it from the target's (its built-in pin's)
  declaration and runs the pass before every emptying of the map when the
  target is at or above it.
- `nether_reset` lists the versions whose upgrade is a Nether reset (§6),
  under the list rules above; the first is 0.90.0, the first Nether release
  (a world may hold old deep rock there). The upgrade's Nether reset is
  never skipped, also when the operator skips a map reset the same move
  crosses (§1). `nether_band_posy` is the **highest map-block `posy` of
  the band, inclusive**: the platform runs
  `DELETE FROM blocks WHERE posy <= <nether_band_posy>`. It is the map block
  of the border chunk's top (`grug_core/nether.lua` `TOP_Y` = −4993, so
  −313). The platform reads it from the declaration of the commit the realm
  runs (at an upgrade: the target's) and holds no constant; a commit that
  declares no bound gets no Nether reset. **The bound is fixed once
  released:** `check_upgrade.py` refuses an edit of a pushed value, and if it
  ever has to move, that version needs a `nether_reset` entry; moving it
  downward would leave old Nether blocks above the new bound, which nobody
  cleans up. A declaration of schema 1 to 3 has no Nether: no
  `nether_reset` entries and no bound.
- `tools/check_upgrade.py` checks these rules against the last pushed commit
  (`origin/main`; `--base REF` for another) and runs its own self-test of the
  rules first (also alone: `--self-test`). A missing earlier declaration is
  accepted once; a pushed schema-1 declaration counts as one without
  `migrate` entries, a pushed schema-1 or schema-2 one as one without
  `map_reset_pass`, a pushed schema-1 to schema-3 one as one without
  `nether_reset` entries and without a bound. It also proves the declared
  bound equal to the map block of `TOP_Y` in `grug_core/nether.lua`, the
  game's step registry
  (`grug_core.migrations` `versions`, which the start guard reads) equal to
  `migrate`, and that each `migrate` entry's step file
  `tools/migration/steps/vX_Y_Z.py` exists and, once pushed, is unchanged.
  Since Round 81 it also compares the bytes of the files
  `preparation_identity.lua` lists with the pushed commit's: a difference
  needs a new `map_reset` entry or, for a release without one, a line naming
  `grug_prepare_full_world` in the new version's CHANGELOG section (the
  server admins' note; §5.9 "Preparation authority"). It runs at every
  round end.
- Why each release from 0.41.0 to 0.91.0 declared its map reset, step,
  Nether reset or neither: the [declared releases](upgrade-contract-history.md).
- **History:** released commits stay reachable on `origin/main`; its history
  is never rewritten. The platform fetches older released commits to create
  test realms and to restore backups, and builds its tool runner from the
  target commit.

## 3. The map reset

### 3.1 Setting and records

- `grug_reset_world` (`settingtypes.txt`, int, default 0, min 0, marked
  platform-owned; nobody else changes it).
- **World record:** `grug_core`'s mod storage, key `reset_world`.
  **Character record:** player meta `grug_core:reset_world`. A missing record
  is 0.
- A setting strictly above the world record triggers the world part at that
  start. The world's applied value is then the setting, else the record.
- A character whose record is below the world's applied value is relocated
  at its next join.
- Code: `grug_core/map_reset.lua` (`grug_core.map_reset`).

### 3.2 Map-bound state

Each mod clears its own map-bound mod-storage state during its own load,
through `grug_core.map_reset.clear(owner, fn)`, before it reads that state.
Clears are idempotent (a start that stops before the record is written runs
them again), keep monotonic counters and the world's preparation mode; a
clear that raises stops the load with an error naming it. The world record is
written in `register_on_mods_loaded`, after every clear.

| Mod storage | Map-bound, cleared | Kept |
|---|---|---|
| `grug_core` `world_preparation` (`starts_preload.lua`) | the plan and its progress: total, cursor, order, geometry, reach, authority digest, selection | `mode` (starts or full): the selected plan starts again |
| `grug_mobs` (`map_reset.lua`) | every record of the world's authored actors: `startnpc:` and `startnpcdue:` (settlement NPC markers and respawn times), `rare_alive:` and `rare_next:`, `boss:dragon:<id>:alive/due/warned`, `leader_next:`, `rift_crack:` and `rift_boss_due:`, `live_pos:` and `live_absent:` | `live_gen:<key>`, the liveness generations (monotonic: a copy of an older generation never returns); the Tithe Altar's coins (Round 91): `yokehorn_refund:<player>` (owed coins are no map's) and `yokehorn_open` (this start turns it into a refund, §6.2) |
| `grug_nether_portal` (Round 90) | `rift_portal`, the place of the Nether's portal at the rift: a new map gets its portal anew when a player first comes to the rift | — |
| `grug_housing` (`registry.lua` `map_reset`) | every `claim:<id>`, whatever its record version (`v2` until 0.84.x, `v3` since 0.85.0, §3.5), so also a record the running version cannot read, personal and account claims (kind `account`, 0.86.0) alike, with their home names; a `player:<name>` whose stone stood becomes `needs_stone` | `next_id` (monotonic), every other player record (a carried stone stays carried; a member of an account claim, `v2\|member\|<owner text>` since 0.86.0, stays a member: Round 86 ruling 14), the pre-reset pass's `recovered:*` (its `recovered:<player>:<seq>:<n>` and the game's clean-up entries `recovered:<player>:<seq>:<n>.<k>` and `recovered:<player>:<seq>:0.<k>`, until their items are taken; since 0.86.0 also an account claim's, `recovered:account:<account id>:<faction>:<seq>:<n>[.<k>]`, which stay when the claim ends: Round 86 ruling 13), the packed containers' contents `packed:<player>:<seq>:<n>[.<k>]` and `packed:account:<account id>:<faction>:<seq>:<n>[.<k>]` (until the container is placed) and `pack_seq` (§3.5) |
| `grug_housing`'s world-folder file `grug_claim_mask.txt` (Round 85, `mask.lua`; not mod storage) | the claim mask's snapshot of the map (the mask and its per-chunk fingerprints): the first start after the reset writes it anew for the new map (its header names the seed and the map-reset record, [format](claim-mask-format.md)) | — |
| `grug_housing` world file `grug_road_chunks.txt` | first start of the new map captures its housing-area road chunks | the preceding recorded map's set for this seed, beside the new current set in one atomic write ([format](claim-mask-format.md#grug_road_chunkstxt)) |
| `grug_mapgen` (Round 69, `camp_rewrite.lua`) | `camp_rewrite`, the pending box rewrite (§5.9): a new map generates the new blueprint | — |
| `grug_mapgen` (Round 89, `hall_rewrite.lua`) | `hall_rewrite`, the pending rewrite of the arena's two hall boxes (§5.9): a new map generates the new halls | — |
| `grug_core` `map_reset_pack:<seq>` (§3.5) | — | the pass's marker until the game's handler has run at the next load |
| `grug_core` `reset_world` | — | the world record itself |
| `grug_home` `claim_lost:<name>` | — | pending notices of a past pick-up, destruction or admin removal (since 0.86.0 one per member of an account claim, and a member's own leaving: `left`, `unlinked`, `faction`) |
| `grug_parties` `parties`, `grug_repair` `item_serial` | — | not map-bound; the serial is a monotonic counter |
| `grug_mail` (Round 48): `box:<name>`, `sent:<name>` (Round 66), `tickets`, `broadcasts`, `factions`, `next_id` | — | not map-bound: letters, attachments, sent copies, tickets and announcements survive a map reset; `next_id` is a monotonic counter |
| `grug_clans` (Round 76): `clans` (and `clans_unreadable`, an unreadable save kept aside) | — | not map-bound: clans and their members |
| `grug_achievements` `queue:<name>` | — | not map-bound: queued manual awards for a character |
| `grug_accounts` (Round 79): `list`, `id:<name>` | — | not map-bound: account bindings and their index; since 0.86.0 the list also holds the website's `default_rewards` |
| `grug_bridge` `banlist` | — | not map-bound: the hosting platform's bans |

The world-folder caches (world layouts, region maps, the claim mask's column
scans `grug_claim_ground.txt`, the world-map tiles and zone grid) derive from
the seed and the code and stay valid. The settlement
NPCs, rares, dragons, leaders and the rift return as on a fresh world.
The claim placement quota (Round 85) keeps no state of its own: its taken
columns are rebuilt from the claim records, so the cleared `claim:` keys clear
it too. The arena Breach Road (Round 85) stores nothing but the pending
hall rewrite above; its two hall waystones are ordinary discovered waypoints
(kept below).

| Player meta | Map-bound |
|---|---|
| the position (engine) | moved to the race start (§3.3) |
| `grug_home:claim` (the Claim Stone as travel home) | cleared at the relocation (`register_on_relocate`); the travel home falls back to the innkeeper. The Claim Stone does not come back: the Housing Steward hands out a new one, as after losing it ([housing](../design/housing.md) §3) |
| `grug_pvp:loc` | not cleared: sampled again from the new position after the release |

Nothing else about a character changes: level, XP, money, inventory,
equipment, talents, quests, achievements, professions, mounts, discovered
waypoints, parties, the bound innkeeper (a stable id).

### 3.3 The player part

- On join, a created character (`grug_classes:race` stored) whose record is
  below the world's is held by character creation's own hold
  (`grug_classes/selection.lua`: frozen, immortal, the waiting screen) and
  moved at once to the waiting point (0, 31000, 0), where the engine
  generates no map ([world preparation](../design/world_preparation.md#the-waiting-point)).
  Its old position is not kept: a disconnect there leaves the record
  unwritten, and the next join comes back to the same wait.
- Once the preparation is ready and its race start has loaded
  (`grug_factions.prepare_spawn`), it is moved there without the arrival
  flow or the welcome, its map-bound player state is cleared
  (`grug_core.map_reset.register_on_relocate`) and only then its record is
  written (`grug_core.map_reset.relocated`).
- A failed load is logged at error level, leaves the record unwritten and
  disconnects the player with a short message; the next join tries again.
- **New characters:** `on_newplayer`, and a join without a stored
  `grug_classes:race`, record the world's applied value and need no
  relocation; they wait at the waiting point like every unfinished character
  and arrive at their race start. The creation stasis
  (`grug_core.player_in_creation_stasis`) decides nothing.
  A created character that had not arrived yet takes the arrival teleport to
  its race start, which writes the record too.

### 3.4 Adding map-bound state

New state that describes the map (a position, a placed node or entity, a
generated feature) gets its clear in the same change: a
`grug_core.map_reset.clear` call in the owner's load for mod storage, a
`grug_core.map_reset.register_on_relocate` callback for player meta. The
fixture is `tools/r41_up/portable_test.lua`. State bound to the Nether
registers with the Nether reset instead (§6.4), which a map reset runs too.

### 3.5 The pre-reset pass

Round 50 rulings 4, 5, 8 and 9 ([round 50 plan](../planning/round50-plan.md)
§2 and §3): at every map reset from 0.50.0 on, the containers in the
housing claims come back to their owners. The migration tool packs them
from the old map while the server is stopped; the game hands them out
after the reset (the Claim Stone, [housing](../design/housing.md)).

- **When:** before every emptying of the map of a world whose target is at
  or above `map_reset_pass` (§2): a version move that crosses a `map_reset`
  entry, one that crosses `migrate` entries as well, and the operator's
  manual "Reset the map" of a world already at the target.
- **The order on the stopped realm:** the automatic backup; the target's
  tool `--world <dir> --map-reset` (the pass, then the due steps, in one
  run); after exit 0 with the `done` line's `"map_reset": true`, the map is
  emptied; `server.conf` with the raised `grug_reset_world`; the
  acknowledgement. Exit 2 (refused before any write) leaves the realm
  stopped with its old map; exit 1, or any failure after the pass began,
  needs the backup restored in place. The map is never emptied after a
  failure, and nothing repeats automatically.
- **What it reads:** every claim record (`grug_housing` mod storage
  `claim:<id>`, drafts and claims without fuel included), in either version
  the game has written, each with its own area from y = −100 upward (x, y,
  z is the stone):
  - `v2|owner|x|y|z|placed_at|activated_at|paid_until|expired_for|perms`
    (0.50.0 to 0.84.x): x ± 50, z ± 50. The tool keeps this record and its
    area frozen, because the game no longer reads it;
  - `v3|owner|x|y|z|placed_at|activated_at|paid_until|expired_for|perms|kind|name`
    (since 0.85.0, [round 85 plan](../planning/round85-plan.md) §3.3; `kind`
    and `name` are not read): the map chunk of 80 × 80 that holds the stone,
    `cx = floor((floor(x / 16) + 2) / 5)`, x from `80·cx − 32` to
    `80·cx + 47`, the same in z.

  A record of another version, or one that does not decode, is skipped, as
  the game's load drops it, and counted in `pack_done` and the dry run
  (`skipped`: `unknown_version`, `undecodable`). In each claim's area the
  pass reads the map blocks that exist, nothing else. Every node whose metadata
  has an inventory with at least one list is packed, whoever placed it,
  an empty one too (Round 50 ruling 13: the game's first start turns it
  into its node's own item). A personal workspace record (node meta
  `grug_jobs:workspace:<name>`) that holds items is packed as a chest
  holding its stacks.
- **What it writes,** only `grug_housing` and `grug_core` mod storage rows,
  only new keys, in one transaction, never a player, auth or map row:
  - `recovered:<owner>:<seq>:<n>`, one item string each: a
    `grug_housing:packed_container` with item meta `node` (the node name as
    stored, so a lit furnace is `default:furnace_active`), `lists` (a
    `core.serialize`d table of list name → one item string per slot, `""`
    for an empty one, each exactly as the map stores it) and `seq`; or
    charcoal (`grug_smelting:charcoal`, stacks of at most 99): the claim's
    remaining paid time (`paid_until` minus the pass's wall-clock time)
    divided by `LUMP_SECONDS`, rounded up. `<owner>` is the record's owner
    verbatim: a player's name, or for an account claim (since 0.86.0) its
    owner text `account:<account id>:<faction>`, giving
    `recovered:account:<id>:<faction>:<seq>:<n>`, a key the game's player
    pattern cannot read (a name holds no colon) and its account pattern
    does; a draft of the account stone is its placer's. `n` counts from 1
    per owner and pass: containers in claim id and position order, then the
    charcoal;
  - `pack_seq`, the pass number (`seq`), one above the last;
  - `grug_core` `map_reset_pack:<seq>`, the marker the game's next load
    handles (it drops items the running version does not register, keeps
    stacks a smaller list cannot hold, writes the descriptions, then
    deletes the marker; safe to run again, §5.6).
  Every entry is proved to read back to exactly what was packed before the
  transaction begins; inside it, every `recovered:` key is checked to be
  new, every written key to read back and the row count to grow by exactly
  the new keys.
- **Old claims at a change of the claim's shape** (0.85.0, Round 85 ruling
  4: the claim becomes one map chunk): nothing converts a claim. The pass
  packs each old claim's containers from its old area, the map reset clears
  its record like every claim record (§3.2), its placed stone does not come
  back, its owner takes a new stone from the Housing Steward and places it
  under the new rules, and a travel home set to it falls back to the
  innkeeper (§3.2, player meta). The release is a map reset anyway (world
  generation changes); a claim record of an older version is never read by
  the game again.
- **Later passes append:** earlier entries stay until their items are
  taken; the pass number grows. Every existing `recovered:` key is opaque
  to the pass (the game's first-start clean-up adds
  `recovered:<player>:<seq>:<n>.<k>` keys of its own, plan D6, and since
  0.86.0 moves a joining member's entries to its account's under their own
  `seq`): never parsed, renumbered or deleted; a pass only adds keys under
  its new `seq`. A pass on a restored backup writes the same rows (only the
  charcoal follows the clock). Waiting entries are long-lived player-owned
  item storage: the game cleans each pass only once, at the next load, so
  a later step that removes or transforms an item must also cover the
  `recovered:*` entries, the item strings of the packed contents in the
  `packed:*` content keys (the clean-up moves them there out of the
  items) and those nested in the `lists` of a pass not cleaned yet
  (§5.2).
- **Refused before any write** (exit 2): a claim whose owner is neither a
  player name nor an account owner text (`internal`: the game could not
  hand out its entries, Round 86); a world below 0.48.0
  (`pack_baseline`, Round 50 ruling 9: the production version 0.48.1, with
  the floor at 0.48.0 because a world moved compatibly to 0.48.1 and never
  started still records 0.48.0, and 0.48.1 changed no saved state the pass
  reads; a world without a record counts as 0.41.0); a pending
  `map_reset_pack:` marker (`pack_pending`: an earlier pass the game never
  loaded, so its map may already be gone and a second pass would hand out
  its charcoal twice; restore the backup taken before it); a block in a
  claim that does not decode (`map_block`); claims but
  not one block in the map (`map_empty`: the map was emptied first).
- **Map block format:** 29 only, the one format every engine since 5.5.0
  writes (zstd, reference_projects/luanti commit d1624a552 of 2021-08-31;
  `src/serialization.h` `SER_FMT_VER_HIGHEST_WRITE`, every save in
  `servermap.cpp` `saveBlock`). A 0.48.1 world's map was generated after
  the 0.48.0 map reset by the engine the game needs, so it holds no other
  format; another one is refused (`map_block`), never skipped.
- **Not packed:** dropped items and other objects, nodes outside the claims,
  among them the personal workspaces of the authored public furnaces and
  dual furnaces in towns and POIs (node meta `grug_jobs:workspace:<name>` at
  a settlement socket): what a player leaves there goes with the old map
  (Round 81 ruling 8; the pass is not extended),
  and what plan D7 leaves out (a furnace's burning, a locked chest's former
  owner, a node's facing).
- **Code and tests:** `tools/migration/mapblock.py` (the map, read-only, and
  the decoder, with the engine lines it follows), `pack.py` (the pass);
  `tools/r50_ptool/run.sh` (§5.7); both record versions and the reset that
  follows them: `tools/r85_reset`.

## 4. Unknown ids in saved state

Unknown quest ids, item names, achievement ids and waypoint ids in saved
state never crash; they are ignored or dropped:

- quests: `grug_quests/state.lua` drops an unregistered id from the active
  and tracked lists when it decodes a state; `completed` and `cooldowns` are
  only looked up by id;
- waypoints: the discovered set is only consulted for registered stones and
  the next write keeps registered ids only (`waypoints_core.lua`);
- achievements: tiers and counters are read per catalogue row, unknown cloaks
  are ignored and an unknown selected cloak reads as No cloak
  (`grug_achievements/core.lua`);
- items: the engine keeps an unknown item as an unknown-item stack; every
  lookup of a held stack's definition in our code is nil-guarded (audited in
  Round 41).

## 5. Migrations

Round 43 built the mechanism ([round 43 plan](../planning/round43-plan.md),
completion with the platform summary); 0.43.0 declared no step, 0.44.0 the
first (§5.8). The
tool's interface in full (every event and its fields, every refusal and
failure reason) is owned by
[tools/README.md "The migration tool"](../../tools/README.md#the-migration-tool);
hosts follow the README's
[hosting steps](../../README.md#play-with-luanti).

### 5.1 The tool

- `python3 tools/migrate.py --world <dir>` migrates a **stopped** world to
  the checkout's `game.conf` version: every due step in ascending order.
  `--check` reports the world's version and the due steps and changes
  nothing; it proves write access with a real write on every backend, rolled
  back (SQLite under `BEGIN IMMEDIATE`, PostgreSQL waiting at most 5 s for a
  lock). `--map-reset` runs the pre-reset pass (§3.5) first and then the due
  steps, in one run; a world at the target with nothing due still packs and
  exits 0 (`"applied": []`). `--check --map-reset` is the pass's complete
  **dry run** (since 0.50.1): the pass's own code up to its transaction
  reads and decodes every block of every claim, builds every entry and
  proves it reads back, with the same refusals and reasons (`pack_baseline`,
  `pack_pending`, `map_empty`, `map_block`, `internal`); it also selects and
  decodes one map block, which proves zstd importable even without claims,
  and keeps the rolled-back write on mod storage, where the pass writes. It
  writes nothing. Its `done` line carries `"pack"`: `seq`, `counts`,
  `nodes`, `empty` and `skipped` exactly as the pass's `pack_done` would (only
  `charcoal` follows the clock), and `seconds`. A check that passed leaves
  the pass on the same unchanged world only failures the check cannot
  test: a lock taken after the check, or the transaction itself failing
  (exit 1, `pack`). The tool cannot detect a running server: stopping it is
  the caller's duty.
- It runs from the repository root of a full export of the commit (every
  tracked file except `reference_projects/`), on Python 3.13 or newer with
  the standard library; `psycopg` 3 only for a PostgreSQL world, and zstd
  for the map blocks of the pre-reset pass (Python 3.14's
  `compression.zstd`, else `zstandard`), both imported lazily
  (`tools/migration/requirements.txt` for self-hosters; the platform uses
  Debian trixie's packages, `python3-psycopg` and `python3-zstandard`).
- The world comes from `world.mt` only: `player_backend`, `auth_backend`,
  `mod_storage_backend`, each `sqlite3` or `postgresql`, and the matching
  `pgsql_*_connection` strings handed to libpq (a password may come from
  `PGPASSFILE`). Anything else (files, leveldb, a missing key) is refused.
  The map, read only by the pre-reset pass: `backend` (`sqlite3`, also
  when the key is missing, as in the engine, or `postgresql`) and
  `pgsql_connection`; `map.sqlite` is opened read-only, PostgreSQL in a
  read-only session, and the tool reads `blocks` by position ranges per
  claim; it never writes, deletes or alters a map row. Emptying the map is
  the platform's job.
  The engine's table layouts are checked; the tool never writes `world.mt`,
  never creates, alters or drops a table, and never creates a database file.
  A missing `players.sqlite` or `auth.sqlite` (nobody ever joined) counts as
  empty; a missing `mod_storage.sqlite` is refused.
- **Exit codes:** `0` migrated, nothing to do, or checked; `2` refused before
  anything was written (a newer world, an unsupported backend or layout, an
  invalid `world.mt`, a failed connection, a lock not acquired); `1` failed
  once the first step had begun: the world is undefined, restore the backup.
- **Output:** one JSON object per line on stdout (`start`, with
  `--map-reset` `pack_start` and `pack_done` with the counts `claims`,
  `players`, `containers`, `items`, `charcoal` and `blocks_read`, then
  `step_start`, `step_done` with counts, `done` (with `--map-reset` also
  `"map_reset": true`, and `backends` names `map`), or `refusal` with its
  reason at exit 2, `failed` at exit 1), the same as text on stderr. The
  platform counts a pass as done only on exit 0 with that `done` line.

### 5.2 Steps and the data API

- A step is `tools/migration/steps/v<major>_<minor>_<patch>.py` exporting
  `migrate(world)`; the tool takes the steps from the declaration's
  `migrate` list. Each step runs in one transaction per backend, committed
  after the step (player, auth, then mod storage carrying the world version)
  or all rolled back when it raises.
- The data API (`tools/migration/data.py`): every character, offline ones
  included; its player meta, inventory (lists, sizes, items with count, wear
  and meta) and position; auth entries and their privileges (writes:
  privileges only); mod storage per mod (read, write, delete); the markers
  (§5.6); the raw SQLite or PostgreSQL connection of a backend as the escape
  hatch. Codecs (`tools/migration/codec.py`): `core.serialize` /
  `core.deserialize` (references and cycles read), `core.write_json` /
  `core.parse_json`, item strings, each verified against the engine's code.
- **Limits:** a step never creates, renames or deletes a character or an
  auth entry and never changes a table layout; the tool checks this after the
  step, also for raw-connection writes, and rolls back (exit 1). The world
  version is the tool's own key. A step never reads the map (Round 50
  platform agreement); map blocks are read only by the pre-reset pass
  (§3.5), before the steps and outside their reach.
- **The baseline rule:** a step relies only on the state the previous
  `migrate` step or map reset left, plus what the versions in between write
  without a load. Never on data a compatible version writes lazily at a
  load (a world can jump from 0.42 to 0.45 without loading under 0.43), and
  never on an earlier step's online work having finished (a character who
  has not joined since still carries that step's marker).
- A step that needs the game's Lua or native code at offline time is
  reported to the platform before it is built; online work (§5.6) is the
  usual way to reuse game Lua.

### 5.3 The world version record

- `grug_core`'s mod storage, key `world_version`, a `major.minor.patch`
  string. A missing record on an existing world is **0.41.0**, the baseline
  (a 0.40.0 world arrives only with the 0.40.1 map reset and counts the
  same); a record that is no `major.minor.patch` refuses the start and the
  tool (`record`).
- The tool writes it after each step, in that step's mod-storage
  transaction; with nothing due it writes nothing.
- The game writes its own version when no step lies between: a recognised
  new world at the guard, an existing world at the first server step once
  the load has succeeded (`core.after(0)` from `register_on_mods_loaded`),
  so a failed load never bumps it.
- It is independent of the map reset's `reset_world` (§3.1): that one counts
  resets and drives the clears, this one names the version that last
  started the world and drives the guard.
- Code: `grug_core/world_version.lua` (`grug_core.world_version`).

### 5.4 The start guard

- It runs at the top of `grug_core` (`init.lua` loads `migrations.lua`, then
  `world_version.lua`), before any of the game's code reads or writes saved
  state, the map-reset clears included. The mods that can load before
  `grug_core` (everything that does not depend on it) write no saved state at
  load. There is no separate guard mod: a mod's storage is bound to the
  loading mod (`builtin/common/mod_storage.lua`), so it could not read
  `grug_core`'s record.
- After a mod-load error the engine skips the environment's saves but still
  commits the mod-storage transaction (`server.cpp`, the destructor); the
  guard writes nothing before it refuses.
- The decision compares the record with `game.conf`'s version and the
  registry `grug_core.migrations.versions` (the runtime tree has no `tools/`,
  so the guard cannot read the declaration; `check_upgrade.py` proves the two
  equal):
  - newer world: *"This world is at version X, newer than this game's
    version Y; the server does not start: downgrade to X to continue."*
  - a step between: *"This world is at version X and needs the migration
    step V before this game's version Y can start it; the server does not
    start: back up the world and run the tool from the game's repository
    root: python3 tools/migrate.py --world &lt;world path&gt;"* (several steps:
    "steps V1, V2");
  - otherwise the start goes on. A move that combines a map reset with a
    step passes the guard (the tool already ran) and then resets.
- Each message carries the prefix `[grug_core]` and stops the load as a
  mod error.

### 5.5 New-world recognition

Conservative: in doubt, a world is existing; one wrongly taken for new would
skip its due steps.

- **The game:** new only when `grug_core`'s storage holds no key (every
  start that loaded `grug_core` writes the world preparation's mode), the
  world directory holds no `env_meta.txt` (the engine writes it whenever an
  environment ran) and no `players.sqlite` and no `players/` directory.
  Auth entries are never looked at (a platform may create them before the
  first start); a PostgreSQL player backend is covered by the first two.
  A new world counts as the game's version and is stamped at once.
- **The tool:** the game's rule, tightened to no mod-storage entry of any
  mod and no row of the player backend; a world new to the tool is new to
  the game. Nothing is due and nothing is written; the game stamps it at its
  first start.

### 5.6 Online work

- A step that leaves online work writes markers in its own transactions:
  the world part in `grug_core`'s mod storage, key
  `migrate_world:<version>`; a character part in player meta,
  `grug_core:migrate:<version>` (the tool's `world.mark_world()` and
  `world.mark_character(name)`; the value is handed to the handler).
- The game's handlers live in `grug_core.migrations.handlers[version]`
  (`world(marker)`, `character(player, marker)`). World markers run in
  `register_on_mods_loaded`, after every map-reset clear; character markers
  run in the first join callback of all, before the map reset's relocation.
  Several pending markers run in step order; each is deleted only after its
  handler succeeded.
- A failing world handler stops the load; a failing character handler
  reports through `grug_core.severe`, disconnects the player and keeps the
  marker, so the next load or join runs it again. A handler must be safe to
  rerun over what the failed attempt and the game's own load or join left.
  A marker of an unregistered version is ignored.

### 5.7 Tests

- **Each declared step has its test** (contract R8): a minimal world at the
  previous version, the step, a headless boot of the new version on the
  result, then the checks, its online work at load and at a join included.
  Round 43's integration suite `tools/r43_it/run.sh` is the pattern; its
  test steps lie below the declared ones, so its tool runs and guard
  messages include the declaration's `migrate` list (since 0.44.0). The
  step 0.44.0's test is `tools/r44_ms/run.sh`, 0.45.0's
  `tools/r45_ms/run.sh` with the join part's fixture
  `tools/r45_ms/portable_test.lua`, 0.47.0's `tools/r47_ms/run.sh` with
  `tools/r47_ms/portable_test.lua`, 0.48.0's `tools/r48_bags/run.sh` with
  `tools/r48_bags/portable_test.lua`, 0.53.0's `tools/r53_ms/run.sh` with
  `tools/r53_ms/portable_test.lua`, 0.67.0's `tools/r67_craft/run.sh` (no
  online work, so no join fixture), 0.69.0's `tools/r69_camp/run.sh` with
  `tools/r69_camp/portable_test.lua` (§5.8, §5.9), 0.89.0's `tools/r89_rewrite/run.sh`
  with `tools/r89_rewrite/portable_test.lua` (§5.8, §5.9; run then with
  `OLD=023f420d NEW_VERSION=0.89.0`), 0.89.1's the same test and fixture
  (its defaults since Round 89.1: `OLD=round-89 NEW_VERSION=0.89.1`). A tool run on a world before a
  step also runs every later declared step, so an older step's exact checks
  read a copy migrated by that step alone (the tool in-process, pinned to its
  checkout), and the mechanism's checks leave the declared steps' markers
  out.
- Whenever `tools/migrate.py` or `tools/migration/` changes, the test of
  **every** declared step runs in the `debian:trixie` container (older steps
  run on the shared helpers); the tool's unit tests are
  `tools/r43_mt/container_test.sh`, the pre-reset pass's
  `tools/r50_ptool/run.sh` (unit tests and PostgreSQL in the runner's image,
  then a boot whose probe reads the packed entries back). The online-work fixtures of every
  declared step stay in `tools/run_fixtures.sh` for good (old handlers run
  against new game code).
- **Test hooks** for undeclared, test-only steps; neither is reachable from
  a shipped game or the command line:
  - the game: the setting `grug_test_migrations = true` (no shipped
    configuration sets it, `settingtypes.txt` does not list it) makes
    `grug_core` load `<world>/grug_test_migrations.lua` before the guard; it
    returns `{ {version =, world =, character =}, ... }`, and those steps join
    the guard and the runner;
  - the tool: `migration.cli.main(argv, test_steps={version: module})`.


### 5.8 The declared steps

| Step | What it does | Online work | Test |
|---|---|---|---|
| 0.44.0 (Round 44, the UI rework) | For every character, offline ones included: every mount item leaves every list, every skill every list but the hotbar (`main` slots 1–8); nothing else changes, the purchased mounts stay in player meta (`grug_mounts:*_tier`) and the quickbar reads them; a character's inventory is written only when something goes. Player inventories only: a crafting station's grid (a detached inventory saved in node meta) may still hold such an item and would need the deferred map part (rare; nothing is lost); a dropped one is deleted | none | `tools/r44_ms/run.sh`: unit tests, then a 0.43.0 world built by the 0.43.0 game, the shipped tool in the runner's container, a boot and joins of 0.44.0 |
| 0.45.0 (Round 45, the crafting rework) | For every character, offline ones included, in this order: every `grug_alchemy:mixture_*` stack leaves every list (alchemy makes finished potions, the mixtures are inert); the stacks of the engine `craft` grid, then of the engine list `craftresult` (a craft whose follow-up move failed left real items there), move in slot order into **empty** slots of `main[9..]`, the equipped bags (bag slot order, only slots the bag's size holds) and then the hotbar (the give helper's order; empty slots only, the tool cannot read `stack_max`), an empty grid is stored with size 0, `craftresult` keeps its size 1, and what does not fit stays in its list; every gear stack of the 0.44.0 game (weapons, shields, spellbooks, armour, trinkets) without an item level of its own (`grug_ilvl` missing or not above 0) gets the 0.44.0 definition's item level as `grug_ilvl` and, unless it has one, its requirement as `grug_req_level`, in every list (crafted, rolled, upgraded and crowned gear is never touched); the dead `craftpreview` stack and the player meta `grug_jobs:seen_items` go; every character gets the marker. A character's inventory is written only when something changed. Player inventories only: gear and mixtures in node inventories on the map follow the new definitions (accepted, spec §6) | Each character's next join (`grug_core.migrations.handlers["0.45.0"]`, first join callback): what the grid and `craftresult` still hold goes through the give helper, then into the output area `grug_craft_out`, then drops at the feet (ruling 6; a failed drop keeps the rest in the grid and fails the handler); the tool capabilities of a weapon whose damage no longer matches its item level are rewritten (`grug_items.refresh_capabilities`: unmodified first-tier weapons, whose damage the ladder lowered; a broken one keeps them for the repair); every gear tooltip is rebuilt. `grug_inventory`'s own join callback then drops the equipment caches | `tools/r45_ms/run.sh`: unit tests, then a 0.44.0 world built by the 0.44.0 game, the shipped tool in the runner's container (also on PostgreSQL, every row equal to the SQLite result), a boot and joins of 0.45.0; the join part's fixture `tools/r45_ms/portable_test.lua`; the chain from a 0.43.0 world and from a record-less (0.41.0) copy through 0.44.0 and 0.45.0 in one run: `tools/r44_ms/run.sh` |
| 0.47.0 (Round 47, the pick level scale) | Every character, offline ones included, gets the marker; nothing else is written (the rebuild needs the new definitions, which only the game has) | Each character's next join (`grug_core.migrations.handlers["0.47.0"]`, first join callback): every tool stack (grug_quality family `tool`: picks, axes, shovels, hoes) that keeps a copy of its capabilities in item meta (`tool_capabilities`, written by every craft) or the copy for the repair (`_grug_repair_caps`, a broken tool) is rebuilt from its current definition (`grug_items.refresh_capabilities`, the craft path's own rebuild; a broken stack stays broken), in every list of the player's inventory: main and the hotbar, the bags' content lists, the crafting output area and every other list. A tool without a copy follows its definition and is not touched; only a changed stack is written. Not covered and not needed: tools in node inventories (chests, stations) and dropped ones are map-bound and go with the map reset; no other player-bound storage holds items (detached inventories are rebuilt per session; station jobs never take a tool). Note (Round 81, audit X5-01): two player-bound stores already held items then, the boss loot that did not fit and an enchant or upgrade job's `target` (§1); the pushed step stays as it is, since neither holds a tool | `tools/r47_ms/run.sh`: unit tests, then a 0.45.1 world built by the 0.45.1 game, the tool in the runner's container, a boot and a join of 0.47.0; the join part's fixture `tools/r47_ms/portable_test.lua` |
| 0.48.0 (Round 48, the bags at half size) | Every character, offline ones included, gets the marker; nothing else is written (the layout needs the game's sort order and stack sizes, the leftovers the game's mail) | Each character's next join (`grug_core.migrations.handlers["0.48.0"]`, first join callback, so before the bags' join callback sizes the content lists): a character with bags has `main[9..]` and the bags' content lists sorted once into the new sizes (4 / 8 / 12 / 16 instead of 8 / 16 / 24 / 32) through the one sort path (`grug_inventory.sort` with target sizes); the hotbar is not touched; soulbound and bound items keep a cell; what does not fit (the end of the sort order) is sent as "npc" letters from "Lost and Found", four stacks each (`grug_mail.send_system` with stacks), each stack leaving its cell only once its letter is sent; then the content lists shrink, and one feed line follows the join when letters were sent. A character without bags only loses the marker. A failed send fails the handler with the unsent stacks still beyond the new sizes; the bags' join callback never shrinks a list over items, so the next join sends only the rest. Not covered and not needed: node inventories hold no bag contents; the step only adds letters to `grug_mail`'s storage. Since 0.62.0 the bags are 8 / 12 / 16 / 20 (no step: the join grows the lists), and the handler reads the live sizes, so a character still carrying the 0.48.0 marker now sorts into those (harmless: fewer stacks go to letters; its letter's "half as much" is then only roughly right) | `tools/r48_bags/run.sh`: unit tests, then a 0.47.0 world built by the 0.47.0 game, the tool in the runner's container, a boot and joins of 0.48.0; the join part's fixture `tools/r48_bags/portable_test.lua` |
| 0.53.0 (Round 53, the new classes) | For every character, offline ones included: the player meta `grug_classes:talents` (the spent ranks; the points follow from the level, so every point is refunded), `grug_classes:respec_used` (the next respec is free again), every `grug_classes:talent_ready:<id>` and `grug_classes:unbroken_ready` and `grug_classes:untouchable_ready` (the 0.52.1 talent windows' stored cooldowns) are deleted; every stack of the retired skills `grug_abilities:cinderfall`, `:glacial_ward` and `:pinning_shot` leaves every list (the shown hotbar, the other layout `grug_hotbar_store`, a stray copy in `main[9..]` or a bag; a skill is a bound item that no node or detached inventory and no letter takes, and a dropped one is deleted); every character gets the marker. A character's inventory is written only when a retired skill went. The skills the new kits lock or swap are registered and left to the game's join (`grug_abilities.normalize_kit`); the Priest's Smite is not moved into Strike's slot | Each character's next join (`grug_core.migrations.handlers["0.53.0"]`, first join callback): a character with a class gets one chat line, "Your talent points have been reset.", and nothing else. The lower maximum HP of the Mage and the Priest is the stats' own join (`apply_stats` clamps the current HP) | `tools/r53_ms/run.sh`: unit tests, then a 0.52.1 world built by the 0.52.1 game (one character per class at level 30 with spent talents, stored windows and the retired skills on both layouts and in a bag), the shipped tool in the runner's container, boots and joins of 0.53.0; the join part's fixture `tools/r53_ms/portable_test.lua` |
| 0.67.0 (Round 67, the playtest's crafting notes) | The six metal rods (`grug_professions:metal_rod_<metal>`) left the game (ruling 13): every rod stack becomes ceil(N / 2) bars of its metal (`grug_materials:<metal>_bar`), in place, its wear and meta dropped, in every store a removed item covers (§1), offline characters included: every list of every character's inventory; the `consumed` stacks of the running job (player meta `grug_jobs:job`) and of the waiting ones (`grug_jobs:queue`; a job whose recipe is gone returns them when it ends); `grug_housing`'s `recovered:*` entries (a rod stack, and the `lists` item meta of a packed container not cleaned yet) and the `packed:*` content keys; `grug_mail`'s `box:<name>` letters' attachments. A value is written only when it held a rod. Not covered (accepted, ruling default "Metal rods in saved state"): rods in node inventories on the map stay unknown items (a step never reads the map), and a cleaned packed container's tooltip text keeps naming the rods its stored contents no longer hold | none | `tools/r67_craft/run.sh`: unit tests in the runner's container, then a 0.66.1 world built by the 0.66.1 game (rods in main, the other hotbar, the overflow, a running and a waiting job, a letter, three Claim Stone entries; an offline character), the shipped tool in the runner's container, a refused boot and a boot and join of 0.67.0 (the jobs end and return bars) |
| 0.69.0 (Round 69, the camps under construction) | The world marker `migrate_world:0.69.0`; nothing else is written (a step never reads the map) | The next load (`grug_core.migrations.handlers["0.69.0"]`, a world part): the handler records the job in `grug_mapgen`'s mod storage, key `camp_rewrite`, and after the load `grug_mapgen/camp_rewrite.lua` rewrites the six camps' boxes (§5.9). No character part | `tools/r69_camp/run.sh`: a 0.68.0 world built by the 0.68.0 game, the shipped tool in the runner's container, a refused boot, a boot killed during the job, the next boot finishing it with a join, a new world of the same seed compared cell by cell, a repeat, and the step with a map reset; the job's fixture `tools/r69_camp/portable_test.lua` |
| 0.89.0 (Round 89, the arena halls' stairs and balconies) | The world marker `migrate_world:0.89.0`; nothing else is written (a step never reads the map) | The next load (`grug_core.migrations.handlers["0.89.0"]`, a world part): the handler records the job in `grug_mapgen`'s mod storage, key `hall_rewrite`, and after the load `grug_mapgen/hall_rewrite.lua` rewrites the two hall template boxes of the arena Breach Road (§5.9). No character part | `tools/r89_rewrite/run.sh`: a world of the previous version built by its game (the commit `OLD`), the shipped tool in the runner's container, a refused boot, a boot killed during the job, the next boot finishing it with a join of a character who discovered the Accord's hall stone, a new world of the same seed compared cell by cell, the stones, a repeat, and the step with a map reset; the job's fixture `tools/r89_rewrite/portable_test.lua` |
| 0.89.1 (Round 89.1, the halls' stair pockets closed) | The world marker `migrate_world:0.89.1`; nothing else is written | The next load (`grug_core.migrations.handlers["0.89.1"]`, a world part): the same record as 0.89.0's, the job `hall_rewrite` rewrites both hall boxes with the current templates; a world that takes 0.89.0 and 0.89.1 in one update records the key twice and runs the job once. No character part | `tools/r89_rewrite/run.sh` with `OLD=round-89 NEW_VERSION=0.89.1` (its defaults): the same boots and comparisons on a 0.89.0 world; the fixture `tools/r89_rewrite/portable_test.lua` checks both handlers |

0.49.0 to 0.52.1, 0.53.1 to 0.66.1, 0.68.0, 0.69.1 and 0.70.0 to 0.88.0 declare no step. The pre-reset pass (§3.5) is no step: it
has no version of its own, runs at every map reset from 0.50.0 on, and
writes no world version.

The 0.44.0 step identifies the items by the 0.43.0 game's names, frozen in
the step: a skill is any item of `grug_abilities` (`grug_abilities:<id>`,
registered only by `register_ability`), a mount item one of the six tier
items of the 0.43.0 `grug_mounts/catalog.lua` (aliases of nothing since
0.81.0); its end-to-end test proves both against
the registrations of a running 0.43.0 game.

The 0.45.0 step's tables are the 0.44.0 game's, frozen in the step: the 156
gear items built from `grug_gear.MATERIALS`, the weapon families, the armour
lines and slots and the trinket identities, each with its bracket's
(`_grug_ilvl`, `_grug_req_level`): 3/1, 10/10, 20/20, 30/30, 40/40, 50/50;
the eight bags and their sizes; the mixture prefix (ST's 40 ids). Its
end-to-end test proves them against the registrations of a running 0.44.0
game (every equipment item with an item level, no other equipment, no alias
to any of them) and shows that every pinned item's 0.45.0 definition
differs.

### 5.9 A protected composition rewritten online

World generation needs a map reset; nothing else may replace what a world
already generated. The one exception is the user's ruling of 2026-11-04
([round 69 plan](../planning/round69-plan.md) §2, rulings 4 to 6): a
composition inside an **unchanged box** may be rewritten by a migration's
online part, because the map reset it would otherwise need is out of
proportion to six small camps, and because nothing a player made can be in
the way. A later round may use it only under the same conditions, with the
same proof:

- **The box is the player's limit too:** a position inside it is protected
  from every player, and no claim can reach it. The six camps: protection
  kind `war_camp`, 10 nodes beyond the box in x and z, from 10 below its
  floor to 10 above its top (`world_protection.lua`, `settlement_boxes`), and
  a claim keeps clear of such a box (`grug_housing`, ruling 27). Only the
  `protection_bypass` privilege passes, so an administrator's own edits in a
  box go.
- **Footprint, anchor, protection, terrain fitting and sockets are unchanged,**
  and the composition writes every cell of the box (the blueprint refuses a
  gap), so no old cell survives and the box depends on nothing around it.
- **The same cells as generation:** the writer's prepared blueprint, base and
  skipped anchor root, checked against the published identity
  (`r7_settlement.anchor_cells`). A VoxelManip write keeps node metadata and
  timers, so the job clears those first, and it runs no `on_construct`, as
  generation does not. The engine's light update replaces generation's own
  light solve. **The composition holds no node that needs an initialisation**
  (`on_construct`, a timer, an LBM): an LBM would miss a block already active
  during the job. The proof reads this from the live registrations.
- **Not at load:** the world handler only records the job, durably and
  map-bound (§3.2, §3.4). The job emerges one box at a time after the load, so
  it blocks no join. A chunk that is missing generates the new blueprint and
  the write repeats it; the write itself is one VoxelManip in one server step.
- **A player in the way:** a player who logged out in a box, or stands there
  during the job, may stand inside a new solid cell. The engine lets a body
  leave a node it overlaps by more than half (`src/collision.cpp`
  `axisAlignedCollision`), so they walk or fall out, and a full cube at head
  height suffocates (5 % of the pool per second) until they do.
  `tools/r69_camp/check_escape.py` finds a way out from every cell-centred
  body position; it does not model a body straddling two columns and is no
  engine test (movement is client-side). The backstop is Return Home, out of
  combat and off its cooldown. A later composition needs the same check.
- **Crash and repeat:** the pending key goes only after two map save
  intervals past the last write (the engine saves map and mod storage apart),
  and a repeat writes the same bytes. A failed emerge or write reports
  `[GRUG-SEVERE]` and keeps the key for the next start.
- **Read back before the key goes:** a chunk generating beside a box during a
  write can undo that write in its one-block shell
  ([upstream workarounds](upstream-workarounds.md)). So at that moment every
  box is compared with the blueprint in node and param2, the anchor root left
  out. A difference or an unreadable box runs the job again, three passes in
  all, then `[GRUG-SEVERE]` with the key kept for the next start. A generation
  that outlasts the settling time can still undo a write after the read-back.
- **Preparation authority:** the files `preparation_identity.lua` lists stay
  byte-identical, or a world in `full` preparation mode stops at its next
  start. So the job's seam lives outside them (`r69_camp_sites.lua`,
  `r89_hall_sites.lua`).
  `tools/check_upgrade.py` holds a change of those files to a new map reset
  entry or the CHANGELOG's `grug_prepare_full_world` admin line.
- **A map reset in between:** the clear drops the key, and a start that resets
  the map records nothing: the new map generates the new blueprint.
- **The proof,** on a real world of the previous version (the two-boot proof,
  `tools/r69_camp/e2e.py`): whole, half generated and untouched camps; after
  the job every box cell equals a new world of the same seed (node and
  param2), and a ring outside each box equals both the old world and the new
  world; old metadata and timers gone.

**The arena's halls (Round 89, the migration 0.89.0).** The second use, on
the same conditions: each hall template's box (21 × 19 × 31 cells from the
floor layer up, placed on the layout's waystone cell) lies inside the arena's
protected box (kind `arena`, the footprint from 10 below the datum to 35
above: no digging or building for anyone, `world_protection.lua`
`arena_box`), and claims keep off the arena's hull (`exclude_breach_v1`).
The arena's outer measures, its footprint, layout and protection do not
change (round89-plan.md ruling 5); `r89_hall_sites.lua` refuses a template
whose box differs from 0.88.0's. The cells are the arena writer's
(`breach_writer.lua` over `breach_model.lua`), every template cell being a
plain node or air, so the box is whole; the writer's clear above a hall
(`CLEAR_ABOVE`) is air in every world and stays out of the write. The
waystone is the same plain node on the same cell, with no metadata, timer
or object; its discovery lives in player meta. `grug_mapgen/hall_rewrite.lua`
is `camp_rewrite.lua`'s flow with its own key (`hall_rewrite`), emerge,
write, read-back and severe report. A player standing in a hall during the
job meets the same case as in a camp (above); the arrival, muster and
waystone cells stay free in the templates. The proof is
`tools/r89_rewrite/e2e.py` (old game at a commit, new working tree).

`tools/check_upgrade.py`'s town comparison sees neither this nor any other
POI: it compares what the start towns and capitals build.

## 6. The Nether reset

Round 90 ([round 90 plan](../planning/round90-plan.md) §3.1,
[the Nether's concept](../planning/nether-concept.md) §3). The Nether is a
band below the world, generated from a layout seed and thrown away
regularly: the border chunk of indestructible rock (y = −5072 to −4993) and
everything below it. Nobody builds or stores anything there. The platform
answered this section's proposal on 2026-11-29 (§6.7); nothing is built on
its side yet.

### 6.1 Setting and records

- `grug_reset_nether` (`settingtypes.txt`, int, default 0, min 0, marked
  platform-owned; nobody else changes it).
- **The Nether's number** is `grug_reset_nether` plus the map reset's
  applied value (§3.1). A full map reset therefore raises it too, and a
  start that applies both counts once: one clear, one new layout.
- **World record:** `grug_core`'s mod storage, key `reset_nether`, the
  number last applied. **Character record:** player meta
  `grug_core:reset_nether`. A missing record is 0.
- A number strictly above the world record triggers the Nether's world part
  at that start; the applied value (`grug_core.nether_reset.applied`) is
  then the number, else the record. **The layout's seed comes from the world
  seed and the applied value, nothing else.** A number below the record (a
  lowered setting) applies nothing and is reported `[GRUG-SEVERE]` with the
  value the next Nether reset needs (record − the map reset's applied value
  + 1).
- Code: `grug_core/nether_reset.lua` (`grug_core.nether_reset`).

### 6.2 The world part

Each owner clears its Nether-bound mod-storage state during its own load
through `grug_core.nether_reset.clear(owner, fn)`, before it reads that
state, with the rules of §3.2: idempotent, a raising clear stops the load,
the world record is written in `register_on_mods_loaded` after every clear.
Because a map reset raises the number, one registration covers both resets.

| Mod storage | Nether-bound, cleared | Kept |
|---|---|---|
| `grug_core` `reset_nether` | — | the world record itself |
| `grug_core` `reset_nether_marker` | — | the number of the last start that saw the marker block in the map (§6.5) |
| `grug_core` `reset_nether_unraised` | — | the number of a Nether whose band was deleted without a raise (§6.5); a start that applies a reset cleanly drops it |
| `grug_nether_portal` `rift_portal` | — | the portal at the rift stands on the overworld map (§3.2); the hall's portal keeps no record: its nodes go with the band and it is placed again when a player first needs it |
| `grug_mapgen` `nether_layout` | cleared | `"<number>:<level>:<digest>"` of the layout the band was generated with ([the generator](nether-generator.md)) |
| `grug_mapgen` `nether_proved` | cleared | `"<proof version>:<digest>"` of the last layout whose proofs passed, then `";-<digest>"` for each attempt of that record they rejected before it (a later start skips those unproved) |
| `grug_mapgen` `kept:<bx>,<by>,<bz>` | cleared | a map block of the band in which a node that stays (a torch, ENTRY's portal) was built; the generator keeps it when a neighbour chunk generates and sets its light again ([the generator](nether-generator.md)) |
| `grug_mobs` `nether_due` | cleared | the respawn times (wall-clock seconds) of the Nether cast's cleared places, by place id (`grug_mobs/nether_places.lua`); the creatures themselves are never saved |
| `grug_mobs` `yokehorn_open` | cleared, a refund first | the Tithe Altar's open offering `{offerer, price, time}`, from the offering to the attempt's end (`grug_mobs/nether_altar.lua`, Round 91). The fight is never saved: every start, a Nether reset's included, turns a record it finds into a refund for the offerer, then deletes it |
| `grug_mobs` `yokehorn_refund:<player>` | — | branded coins the altar owes that player (a cancelled summoning, a start that found an open offering), given at the next join; what does not fit stays owed. Coins are not Nether-bound: both resets keep it; a character's deletion clears it (`grug_mobs.forget_character`) |

New Nether-bound state adds its row here with its clear (§6.4). Placed
torches keep no record beyond the generator's `kept:` notes above: their nodes
go with the band.

**A release that changes what the Nether generator produces must declare a
Nether reset** (its layout, a shape or a node it writes; as a change of world
generation declares a map reset): the band already generated would otherwise
meet the new layout in seams. A start whose stored `nether_layout` holds the
applied number with another digest reports it once, `[GRUG-SEVERE]` with the
key `nether:changed` ("the Nether's generator changed without a Nether reset:
the band already generated does not match the new layout"), and plays on.

### 6.3 The player part

- On join, a created character (`grug_classes:race` stored) whose record is
  below the world's and that stands in the band (`grug_core.nether.place_at`
  answers anything but nil), or still at the waiting point because a
  disconnect interrupted its move, is held by character creation's own hold
  (as §3.3) and moved at once to the waiting point. Its old position is
  not kept: the new layout has new rock there.
- Once the preparation is ready it goes the way a death outside the Nether
  goes (`grug_home.respawn`: the Claim Stone set as home, else the bound
  innkeeper, else the starting town's, each validated on arrival and held
  until then; [home and travel](../design/home_travel.md)). Its
  Nether-bound player state is cleared first
  (`grug_core.nether_reset.register_on_relocate`), its record is written
  once the respawn's first teleport has taken it out of the waiting point.
  Nothing else about the character changes; this is not a map reset.
- A home that cannot be prepared at all is logged at error level, leaves
  the record unwritten and disconnects the player; the next join tries
  again.
- Any other created character behind the record catches up where it
  stands: its Nether-bound player state is cleared, the record written.
- A map reset's relocation (§3.3) catches up with the Nether in the same
  step. New characters (`on_newplayer`, a join without a stored race) record
  the world's applied value.

| Player meta | Nether-bound |
|---|---|
| the position (engine), in the band | moved home (above) |
| `grug_core:reset_nether` | the character record |
| `grug_mobs:nether_brood_loot` | cleared when the character catches up (`register_on_relocate`, moved out of the band or where it stands): the Nether's number at which it took the Cradleback's item, so the item comes once per character and Nether reset |
| `grug_mobs:nether_wardens_loot`, `grug_mobs:nether_widow_loot`, `grug_mobs:nether_plumb_loot` | the same for the Lintel Wardens', the Widow of Echoes' and the Plumb Collector's own items (Round 91 MINIBOSS, `nether_cast.lua` `C.REWARDS`): cleared when the character catches up; each mini-boss's item comes once per character and Nether reset |
| `grug_home:waypoints`, its row `nether_hall` | kept by both resets: the discovery of the arrival hall's waystone, whose place follows the current layout ([world.md](../design/world.md) §6) |
| `grug_home:waypoints`, its rows `nether_ember_<record>_<n>` | go stale (Round 91 PLACES): an Ember Waystone's id carries the Nether record, so after a reset no row has it, it is never listed and it leaves the stored list at the character's next discovery (the current record's stay while a start could not read the layout: `grug_home.keep_unlisted`) |
| `grug_nether:places` | cleared when the character catches up (`register_on_relocate`), and read as empty under any other record (Round 91 PLACES): "<record> <place id> ...", the places of interest this character took from (a Counting House's strongbox, a Fallen Camp's pack), once per character, place and Nether reset |

### 6.4 Adding Nether-bound state

New state that describes the Nether (a position below the border, a placed
torch, a mob's or a boss's state, anything derived from the layout) gets its
clear in the same change: `grug_core.nether_reset.clear` in the owner's load
for mod storage, `grug_core.nether_reset.register_on_relocate` for player
meta. A full map reset needs no second registration. The fixture is
`tools/r90_reset/portable_test.lua`.

### 6.5 The operation and its check

**On the stopped realm,** in this order (proposed to the platform and confirmed in its
answer of 2026-11-29, §6.7; nothing is built there yet):

1. the realm is stopped (the operator stops it before "Reset the Nether",
   as for "Reset the map"; an upgrade stops it anyway);
2. with a version move that crosses `migrate` entries too: the automatic
   backup and the target's tool, as §5 (a step never reads the map);
3. delete the band's map blocks with the bound from the declaration
   (`nether_band_posy`), PostgreSQL only:
   `DELETE FROM blocks WHERE posy <= -313`, as the world's own database
   role. No realm keeps its map in SQLite; the game's local engine test
   (`tools/r90_reset/engine.sh`, the headless runner's SQLite map, Luanti
   5.12 or later) runs `DELETE FROM blocks WHERE y <= -313`;
4. write `grug_reset_nether` as the platform's stored target value (the
   value before the operation plus one, raised once when the operation is
   filed, never per attempt) and acknowledge it;
5. the operator starts the realm; a start is refused until the
   acknowledgement.

**When:** once with the upgrade to a version listed in `nether_reset`
(0.90.0: a world that existed before may hold ordinary deep rock there),
and otherwise on the operator's word, without a version move. There is no
scheduled job (the user's ruling of 2026-11-29: no automatic server resets
for now). A full map reset is one already (§1); nothing extra runs.
No pre-reset pass and no tool run belong to the Nether reset alone: the
housing claims reach down to y = −100 and nothing a player owns lies in
the band. A Nether reset alone needs no backup, whether the operator's or
an upgrade's. The backup belongs to `migrate` and to a map reset: a move
that also crosses `migrate` entries takes the automatic backup and runs the
tool first (step 2), then the delete and the setting; a move that crosses a
map reset follows §3.5 and needs no Nether reset of its own.

**What must hold:** delete and setting belong together and the realm does
not start in between. A repeat of steps 3–4 after a failure is safe: the
delete can run any number of times, and the game compares only "number
above record". The platform keeps an intended and an acknowledged value of
the counter, as for `grug_reset_world`, so on its own path delete and
setting are one unit; a half-finished state comes only from manual work or
a failure outside it. `grug_reset_nether` is absent from `server.conf`
until its first raise (the game reads 0).

**What the check decides from:** only the world's own stored state against
the settings: the Nether's number (`grug_reset_nether` plus the map reset's
applied value) against the world record `reset_nether`; whether the
marker block is in the map; the confirmation `reset_nether_marker` and the
remembered mismatch `reset_nether_unraised`, all in `grug_core`'s mod
storage. No clock, no file outside the world, no memory of earlier
processes. A restore that brings back map, mod storage and the platform's
counters together therefore starts like the state it restores, also one
from before a later reset. These states pass without a stop and without a
severe line: a realm whose Nether was never generated (no blocks, no
marker, setting 0 or absent); a realm after a full map reset
(`grug_reset_world` raised, `grug_reset_nether` unchanged); a realm reset
again while nobody entered the Nether (its marker generated or not).

**The game's check of the two half-failures.** The game cannot see which
rows were deleted, so at the first server step it reads one **marker
block**, the band's topmost layer at x = z = 0 (node (0, −4993, 0), map
block (0, −313, 0): the bound itself, so a delete that stops one layer
short is caught too), from the map without generating it
(`core.load_area` loads a block from the database and leaves a missing one
blank). The platform's delete is one statement over the whole band, so one
block stands for it.

- **A raised setting without the delete:** this start applied a reset and
  the marker block is still in the map. Seams between old and new ground
  would follow.
- **A delete without the raised setting:** no reset applied, the marker
  block is gone, and an earlier start of this Nether saw it in the map
  (`reset_nether_marker` equals the applied value). The same layout comes
  back (the seed did not change), without its torches and with the old
  Nether's state beside it, uncleared; characters are not moved.

The two halves are handled differently (the user's ruling of 2026-11-29 for
the second):

- **A raise without the delete** is reported `[GRUG-SEVERE]` and the game
  shuts the server down at once (`core.request_shutdown`, no reconnect),
  before anyone plays; the log names the repair (run the delete, the setting
  as it is). The stop holds on every start until the repair: the world
  record goes back to its value before that start, so each start applies
  the reset again, runs its clears again and stops again, and the repair's
  start applies it, clears and plays on. The platform restarts a stopped
  realm every 10 s until the operator stops it; every such start writes the
  severe line again and leaves the mod storage exactly as it was (the
  record written after the load and put back before the shutdown, nothing
  confirmed, nothing generated; `grug_core.severe` keeps nothing between
  processes).
- **A delete without the raise** is reported `[GRUG-SEVERE]` and the server
  plays on: nothing applies, nothing is cleared, nobody is moved. The game
  remembers the mismatch (`reset_nether_unraised`, the applied number) and
  reports it at every start until a reset applies cleanly, with the value
  the setting needs. **Its repair is a whole Nether reset, the delete
  included** (the platform's "run the reset again"): stop, delete the band
  again (the band the realm played on since is old-layout ground), set
  `grug_reset_nether` to the value the log names (one above the last
  applied), start. With the platform's ordering this state cannot arise by
  itself. The game generates the marker block again while it plays on, so
  a repair that only raises the setting applies a reset at its start, finds
  the block in the map and stops as a raise without the delete; the whole reset's
  start clears, moves the characters out of the band, drops the mismatch and
  plays on.

A good start
generates a missing marker block and confirms it: at once when it is in the
map, else at the shutdown that saves it (a crash before that confirms
nothing, so the next reset's delete-only failure goes unseen rather than
being reported falsely). The marker's emerge waits 15 s, past the first commit of
the mod storage (10 s of server time; the map saves every 5.3 s), so a hard
kill can never leave the new marker block in the map beside the old record,
which the next start would judge a missing delete. A stopped start
generates and confirms nothing, so its repair can still be judged.

**Limits:** the marker sees the delete's reach at one block, not every
row. A raise without the delete is seen only when the marker block was in
the map; at the first 0.90.0 upgrade no earlier version generated it, so a
missing delete then goes unseen (the old band holds only ordinary deep rock
where anyone dug that deep). When no start of a Nether got the marker block
saved and confirmed (a stop or crash in its first 15 s, or before the
shutdown that saves it), the next start cannot see a delete without the
raise. After a delete without the raise, a raise-only repair is caught only
once the marker block is back in the map: a stop or crash in the first 15 s
of the start that played on, with the raise right after, goes unseen. A
lowered setting is reported, not stopped.

### 6.6 Code and tests

- `grug_core/nether_reset.lua` (records, clears, the check),
  `grug_classes/selection.lua` (the hold and the trip home),
  `settingtypes.txt`, `tools/web_data/upgrade.json` (schema 4),
  `tools/check_upgrade.py` (the list, the bound, the outcomes).
- `tools/r90_reset/portable_test.lua`: the number and the records, both
  resets at once, the check's verdicts and repairs, the character on the
  real character creation (band, border chunk, above it, an interrupted
  move, a home that fails, a map reset at the same time, a new character),
  the declaration.
- `tools/r90_reset/engine.sh`: seven boots of one world with real clients:
  the operation, a raise without the delete with its stop, a restart without
  the repair that stops again, the repair, a delete without the raise that
  plays on with its report, and a raise-only repair of it that stops.

### 6.7 The platform's answer

The platform's answer of 2026-11-29 (to the round's
`platform-message-draft.md`) settles:

1. **The trigger:** "Reset the Nether" is an operator action (the
   Administration and the operator CLI) on a realm the operator has
   stopped; the operator starts it again. The upgrade's Nether reset is part
   of the move and cannot be skipped. No scheduled job.
2. **The downtime** is not measured yet: the engine's shutdown, the delete
   and the start with the game's clears. The delete is a full scan of
   `blocks` (its primary key leads with `posx`), so it grows with the whole
   map; the platform measures it on its rehearsal realm.
3. **PostgreSQL only.** No realm keeps its map in SQLite.
4. **The counter pair:** an intended and an acknowledged value of
   `grug_reset_nether`, as for `grug_reset_world` (§6.5).
5. **No automatic detection** of a half-failure on the platform's side: the
   `[GRUG-SEVERE]` line in the Logs tab is the signal, and the operator
   watches the first start after each reset.
6. **The first release:** the 0.90.0 move's procedure counts the rows at
   `posy <= nether_band_posy` (0 before the first start), the check the game
   cannot make there (§6.5 limits).
7. **The declaration first:** the platform's reader accepts exact shapes
   only, so it must learn schema 4 before 0.90.0 can be pinned; the final
   schema-4 declaration goes to the platform before that pin.
