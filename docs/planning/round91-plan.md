# Round 91 — The Nether: the cast, the places and Yokehorn

**Planned 2026-12-01** on the local branch `round91`, from `round90` (0.90.0) before the
user has accepted Round 90; Round 90's fixes were merged into it as they landed (§7).
**Built 2026-12-01** (the [Completion](#completion-2026-12-01)): release **0.91.0**, a
**Nether reset**; it lands on main after the user's acceptance and after Round 90, and the
Nether reaches production only once Rounds 90–92 are all accepted (the user, 2026-11-30,
[Round 90](round90-plan.md#the-users-choices-during-the-round)). The round adds three
creature families, the places of interest, three mini-bosses, the Tithe Altar and the boss
Yokehorn with his scripted demonic lava; Round 92 brings the demonic material and armour.

**Sources.** The base stays [the concept](nether-concept.md) (§6–§8) and [Round
90's plan](round90-plan.md) with its rulings 1–19 ["After the first
test"](round90-plan.md#after-the-first-test-2026-11-30) and its
[carry-overs](round90-plan.md#carry-overs). The detail is in two designs by Opus design
lanes (2026-11-30), copied into the repository by lane D as they were written before the
rulings: **the POI design** [round91-places-design.md](round91-places-design.md) (its
drawings, `index.html`, stay in the coordinator's round folder) and **the boss design**
[round91-yokehorn-design.md](round91-yokehorn-design.md) (its two SVGs likewise). The
user's rulings (§2) outrank both; where they differ, §2 says what changes, and where the
built round differs from them the Completion's
[deviations](#deviations-from-the-designs-and-the-plan) say so. The creatures' mechanics
start from Astra's creature draft (`tools/r90_nether_draft/`), their bodies from MODEL (§4).

## 1. Lanes and waves

| Wave | Lane | Who | Deliverable | Waits for |
|---|---|---|---|---|
| 0 (done) | POI, BOSS design | Opus | the two designs, ruled (§2) | — |
| 0 (built) | MODEL | GPT-6.2 Astra | the round's eight creature models, two statue meshes, the Bailiff's texture | the Opus review of its files (running); merges only on the user's word about the look |
| 0 (running) | LAVA | Opus | the scripted demonic lava, a file of its own in `grug_nether` | — |
| 1 | CAST | Opus | Latchstone, Bankbreaker, Stillvoice: behaviour and placement | Round 90's LURK merged into `round91` (same files) |
| 1 | HALL | Opus | the altar's long hall in the generator | Round 90's GEN2 merged into `round91` (same generator) |
| 2 | PLACES | Opus | the eight kinds of place: generator, nodes, game logic | HALL merged (serial, §7) |
| 2 | ALTAR | Opus | the Tithe Altar, the summoning, the encounter's boundary | LAVA, HALL |
| 3 | MINIBOSS | Opus | Lintel Wardens, Widow of Echoes, Plumb Collector | CAST; PLACES (a place held by its family) |
| 3 | BOSS | Opus | Yokehorn and the Bailiffs on Round 89.2's boss kit | ALTAR; Round 89.2 on the base (§7) |
| last | D | Opus | the round's records | all |

Not in this round: the Wager Pit and the Lava Sluice, the lake's change between lava and
poison (all dropped, §2); the demonic material and armour (Round 92); mining; mounts; the
worm ideas Round 90 ruling 16 kept (a slowing shot, a worm that burrows closer).

## 2. User rulings

### 2.1 Standing

Round 90's rulings stand (the concept's as Round 90 §2 amended them, and rulings 1–19).
This round leans on: creatures act into neighbouring caverns, the arrival hall stays calm
(4); a lake's worm lets a boat come close (8); gas does not hurt creatures (13); mixed
caverns are the rule, "Round 91's families later" (16); respawn times stay (17); a
glowing floor block hurts players only (18); the Nether reset is triggered by hand
(Round 90 §2 item 4). Female demons are clearly female, never erotic (concept §7).

### 2.2 The places of interest (the user, 2026-11-30, on the POI design's Q1–Q8)

1. **Four a floor, 32 a layout** (Q1, as recommended; the layout carries `pois = 4`).
2. **Eight kinds:** Sulphur Geysers, Counting House, Gargoyle Cathedral, Hall of Voices,
   Bone Bridge, Fallen Camp, Worm Nest, Ember Waystones. **No Wager Pit** (the user does
   not like staking coins) and **no Lava Sluice** (too costly). *Change:* the design's
   eight had the pit and left the waystone for later; its count table no longer holds
   (§9).
3. **Timed boons from places: yes** (Q3).
4. **The Hall of Voices gives a boon against the pull,** not a pointer to the altar (Q2,
   the design's second option; it recommended the pointer). *Change:* the stone's motes
   and floor count go; the boon's effect and condition are open (§9).
5. **The strongbox holds 3 coins, with the audit** (Q4). *Change:* the design's 2 to 4
   by the place's size is not built.
6. **A mini-boss may hold one occurrence of its family's place** (Q6: at most one each a
   layout, counted as one of its floor's mini-boss sites).
7. **Ember Waystones are built** (Q7; the design said "later"): several a layout, a
   network of their own, reachable only from the arrival hall's waystone, never from
   outside the Nether, not in the ordinary waystone list. **Coordinator's reading, not yet
   confirmed by the user:** from the hall's stone to a stone the player has discovered and
   back, forgotten at the Nether reset.
8. **Gas and geysers never hurt creatures** (ruling 13): the geysers are a dodge task.
   *Change:* the design's burst on the Wicklings (25 %) and the pack lured onto a vent
   go.

### 2.3 Yokehorn (the user, 2026-11-30, on the boss design's Q1–Q7)

1. **A summoning costs 40 coins,** spent on a wipe (Q1; the design recommended 20).
2. **More than four are allowed; the Bailiffs scale a little, the boss does not** (more
   players make him easier, on purpose). *Change to Q2 (a):* his health is not
   multiplied by the roster; the Bailiffs' scale is open (§9).
3. **The long hall** (Q3 (a)).
4. **Debt without a cap, and the enrage** at 9:00 (Q4 (a)).
5. **No change of the lake** between lava and poison (Q5 (a)).
6. **The reward:** two items of item level 70, always of gold quality, with the 24-hour
   loot lockout (Q6 (a)).
7. **The Bailiffs:** the Wickling's body with a texture of their own (Q7 (a)).

### 2.4 For the whole round

Gas, geysers and glowing rock hurt players only, never creatures. The round ships
silent unless the user picks sounds on a listening page ([sound](../design/sound.md)).

### 2.5 Coordinator defaults, not ruled

- **The Pour's mark is shortened and at least one attack becomes lethal when ignored,**
  after the Cradleback's test (a readable warning easy to leave made her attack harmless,
  ruling 7). Against the boss design §1.6, which keeps the warnings (the mark 4 s) and
  answers with scarce ground. No number is set: BOSS proposes.
- **Chasms 25 to 30 a layout** (about 12 to 15 after PACK), in Round 90's GEN2, for the
  Bone Bridge (§9 asks its cavern). **The floors' gap stays 36.** Both were put to the
  user twice in Round 90 and not answered.

### 2.6 The user's answers of 2026-12-01 (on §9's questions as first written)

1. **The Bone Bridge takes the simpler variant:** it stands where Round 90's generator
   already reserves it, on a chasm (the chasms' bridges exist); not over a poison lake as
   the design drew it. Chasms therefore rise toward 25 to 30 a layout (Round 90's GEN2).
2. **Ember Waystones: one every two floors** (four a layout; the user: two in all is
   also fine if that is simpler). Coordinator's split of the 32: the design's counts with
   the geysers and the counting house at 4 instead of 5 (28), plus 4 waystones; PLACES
   may fall back to two waystones and the design's counts if four do not fit, and says so.
3. **The Ember Waystones' reading is confirmed:** from the arrival hall's stone to a
   discovered stone and back; forgotten with the weekly reset.
4. **The Hall of Voices' boon as designed:** for ten minutes a Stillvoice's first draw
   breaks at once; given only once the hall's Stillvoices are dead.
5. **The Bailiffs as designed:** one per two roster players, at most four alive; the last
   phase's pour keeps marking every roster player above four. (The roster is taken at
   the closure: every living player standing on the plateau six seconds after the
   offering; fixed for the attempt.)
6. **Directly at a lake stand only creatures that do not shoot** (also with the three new
   families).

## 3. Shared conventions

Coordinator defaults; a lane that finds a reason against one reports it.

- **The place record.** `grug_mapgen.nether.placements.pois` keeps its name and gains the
  POI design's record ("What the generator must provide"). Its `creatures` replace the
  cavern's arrangement and carry `families` entries for the new families; CAST, the
  places' runtime and MINIBOSS read `spots` and `creatures` only. CAST starts before
  PLACES writes it, so the `families` shape is settled in both briefs first.
- **One generator lane at a time.** Only HALL, then PLACES, edit
  `mods/MAPGEN/grug_mapgen/nether/`. Another lane's need from the layout (a family's
  placement data; a mini-boss site's room, which MODEL's handover gives as 8 × 8 nodes
  and 5 overhead for the Wardens, 7 × 7 and 4 for the Widow, 9 × 9 with an upper gallery
  for the Plumb Collector) goes into that lane's brief.
- **Nether-bound state** registers its clear with `grug_core.nether_reset.clear(owner,
  fn)` in the same change ([upgrade contract
  §6.4](../technical/upgrade-contract.md#64-adding-nether-bound-state)); per-character
  records of places carry the Nether record in their key (POI design). Creatures, the
  fight, debt and the demonic lava are never saved (boss design §5.3).
- **One hit box** ([Round 90 §3.4](round90-plan.md#34-one-hit-box)): the perched
  Latchstone's stone, the Wardens' exposed throat and Yokehorn's window are states of the
  whole mob.
- **Boons:** one timed status through `grug_core.set_status`, ten minutes, read on the
  one path it changes (POI design): Sulphur-cured halves a gas burst, Stone Ward halves
  knockback, the Hall of Voices' boon acts on the pull. PLACES owns the statuses; the gas
  code, `grug_core.push_player` and the Stillvoice's draw (CAST) read them.
- **Coins:** the branded coin is a plain item a group pools (boss design §6.1). A
  creature drops one, a mini-boss ten to every credited player with its item once per
  player and reset (Round 90 §2 item 4; ten at every site, 2026-11-30). New sources: the
  strongbox (3), the camp's pack and each burst sac (one each, POI design). Yokehorn
  drops none.
- **Names and bodies** ([Round 90 §3.6](round90-plan.md#36-names)): player-facing names
  are proposals until the user confirms them; ids stay neutral (MODEL's
  `grug_mobs_nether_gargoyle`, `_demon`, `_succubus`, …). Boxes, clips, frames and
  sockets come from MODEL's handover (`tools/r91_model/HANDOVER.md` on `r91-model`);
  before MODEL merges a lane uses those names and a placeholder body. No clip ends in a
  frozen pose (ruling 6).

## 4. Lane goals

**MODEL (built, GPT-6.2 Astra).** On `r91-model` (from Round 90's `r90-skin`, not
merged): Latchstone with a statue and a broken statue as static meshes and an ember skin,
Bankbreaker, Stillvoice, the Lintel Wardens as two meshes (pale and ember), Widow of
Echoes, Plumb Collector, Yokehorn with a lit-brand skin, the Bailiff's texture on the
Wickling; a builder with `--check`, the look page, a clean real-client capture. Open: the
running review, its corrections, the user's look; merged only on his explicit word. For
the other lanes: Yokehorn stands 5.2 nodes (the design: about 5) and has a `pour` clip
the design did not list; there is no sac model (the POI design allows a simple mesh).

**LAVA (running).** The boss design §4 as a small API for the boss lane (a session over a
box with a height grid; cells scheduled to appear and vanish; a flow, a furrow, a fill, a
drain), tested on a stand-in plateau: the node `grug_nether:demonic_lava`, one writer on
an absolute clock that writes only into air and removes only its own cells, at most 900
live cells and 64 writes a step, the flow (a ring every 0.25 s, never climbing, 48 cells
a source, 12 s a cell), the drain at an attempt's end and the load-time sweep, the
engine's lava tick (20 % of the pool a second, no shield). *Changes to the design:* a
file of its own instead of `hazards.lua` (Round 90's fixes edit it); no journal (the
design's §4.5). At most three engine runs.

**CAST.** The three families from the creature draft, as the POI design meets them,
level 65, one coin each. The **Latchstone** is stone while perched (a quarter of the
damage), cannot be told from the statue at 3 nodes, wakes when a player has passed its
plinth, lands one body length behind him, and shows an ember while a torch holder is
within 4 nodes (POI §3). The **Bankbreaker** charges, and its gust throws a player 4
nodes sideways (POI §5), half under Stone Ward. The **Stillvoice** draws her target up to
3 nodes (POI §4) until a companion hits her or the sight line breaks, drains life, is
survivable alone, and pulls through a carrier the player is attached to (Round 90
[§2](round90-plan.md#2-user-rulings) item 3). Placement in ordinary caverns, mixed with
worms as the rule (ruling 16), reach into neighbouring caverns, a calm hall; the readers
of `families`; the new respawn times proposed by the lane. Each mechanic states its
warning and the answer alone and in a group; a real-client proof.

**HALL.** The boss design §2.4: the altar's site becomes the long hall (a beach, a path 3
wide and 34 long two nodes over the lava, a plateau of radius 13 on three terraces, the
altar on its far rim, a landing, six shelves), ways in only at the beach; the proofs
*reach* (every walking cell off the plateau, path and shelves at least 34 nodes from the
plateau; the longest measured reach is 31), *arena* and *creatures*; no creatures in the
hall; the encounter's data (`altar`) in the read interface; `N.SCHEMA`, `PROOF_VERSION`,
the output pin, the Nether's seed check over 40 layouts. Drawn against COMPACT, which
PACK replaced: if the 82 × 42 footprint does not fit, the corridor narrows first, never
the path (design §5.4). A plan-view page of real layouts before the merge.

**PLACES.** The eight kinds of §2.2 from the POI design, three forms each (the Ember
Waystone one): the generator's part (the record, the choice of caverns, writers, decor
nodes, proofs, the Bone Bridge without a lethal fall, new schema and proof version, the
seed check with counts per kind and form and the fallbacks), the mini-boss sites' room
(§3), and the game logic (the per-character take, the audit, the boons, the geysers'
clock on HAZARD's clouds, the sacs, the camp's pack, the Ember Waystones on ENTRY's
waystone flags and the one travel path). The rulings' changes of §2.2 apply. The design's
"every lit place is lit by Nether lava" predates ruling 18: GEN2's glowing blocks belong
to places too. The design assumed COMPACT (floors about 24 apart); PLACES measures its
footprints on PACK's caverns.

**ALTAR.** The boss design §3: the altar (the layout's node) with one state (idle,
summoning, fight, clearing); 40 coins taken in the same callback as the state change, a
second offering refused with its coins kept; the 6 s warning and the closure that covers
the path with LAVA's lava and takes the roster (every living player on the plateau,
either faction); only the roster targeted, a hit from off the plateau does nothing; a
joiner on the plateau or path during a fight moved to the beach, a roster player who logs
out dropped; the wipe's clean-up; the open offering in mod storage and its refund at the
next join after a crash or restart (the Nether reset's clear refunds first); the settle
by roster, the reward kind `nether` at item level 70, the 24-hour lockout. An engine run
with two clients.

**MINIBOSS.** The Lintel Wardens (a damaging seam between the pair), the Widow of Echoes
(a draw from a second sightline) and the Plumb Collector (a weight through a gallery
shaft), from the creature draft and MODEL's clips, elite encounters of level 65 like the
Cradleback, on the mini-boss sites (one or two a floor, all Cradlebacks today) assigned
by family, each holding at most one place of its family (Wardens a cathedral, Widow a
Hall of Voices, Plumb Collector a Bone Bridge, Cradleback a nest). On the kit where it
fits; the Cradleback stays as built. The reward of §3.

**BOSS.** The boss design §1 on the kit (§5.1): the column and the surprise, Sweep, The
Pour, The Yoke and its furrow, Collection, Payment and the window, the dives at 65 % and
30 %, the Bailiffs, the Foreclosure at 9:00; debt as a counted status; health 97,308
(nine times an elite's at level 70), not scaled by the roster; the Bailiffs' scale as
ruled (§9); the kit's two extensions (an armed skill, the charge's push and trail); a hit
and a pour mark outside an Expedition; particles under 250 at the peak; the balance model
rerun; §2.5's default; the client check of the design's §4.6 on the real arena, desktop
and web. MODEL's body after the user's go, a placeholder until then.

**D.** CHANGELOG (0.91.0), the STATUS row, this plan's Completion and Carry-overs; in
place: [world.md §10](../design/world.md#10-the-nether), the [Nether's
cast](../design/biomes_mobs.md#round-90-the-nethers-cast),
[the generator](../technical/nether-generator.md), the upgrade contract's Nether rows,
the mod map and module guide, `TODO-design-nether.md` items 3 and 4 (§9), BACKLOG,
ROADMAP.

## 5. Rules

- Only HALL and PLACES change world generation, only below y = −4993. The seed fleet is
  not owed while `git diff` shows nothing outside the Nether's generator in
  `mods/MAPGEN` (Round 90's practice); each generator lane runs the Nether's seed check.
- Terrain is never damaged: demonic lava is written only into air inside the arena's box
  and returns to air (boss design §4.8); nothing is dug, nothing placed but a torch.
- Particles in the hundreds, never thousands (a place in the dozens, the boss under 250:
  the designs). No sound without the user's pick. Never sexualised; no references to
  existing games; Expedition; the Fallen Camp's banner belongs to neither The Accord nor
  The Throng (POI design).
- A decision reserved for the user or a design made clearly more complex ends in the
  report's `## Blockers / questions`.

### 5.1 The upgrade classification expected

- **HALL and PLACES** change what the Nether's generator writes: a **Nether reset**
  ([upgrade contract §6](../technical/upgrade-contract.md#6-the-nether-reset)), 0.91.0 in
  `nether_reset` beside 0.90.0; free while nothing of the Nether is released.
- **LAVA, CAST, MINIBOSS:** compatible (a new node; new creatures as unsaved entities).
- **ALTAR, BOSS:** new `grug_mobs` mod-storage keys `yokehorn_open` and
  `yokehorn_refund:<player>` beside the existing lockout and loot-queue keys (boss design
  §5.3): compatible; `yokehorn_open` registers its Nether-reset clear.
- **PLACES:** the takes in player meta and the Ember Waystones' discoveries, keyed by the
  Nether record: compatible.
- No map reset and no migration expected. Every lane reports its classification with the
  reason and every saved key with its clear; PLACES says whether an old record's takes
  and discoveries are cleared or only go stale; a map reset, migration or new server is
  reported before it is built.

## 6. Verification

- **Fixtures** (round workflow [§3](../process/round-workflow.md#3-gates)): every launch
  prompt and the common brief carry, verbatim: "Fixtures: run only the fixtures that are
  strictly needed, your own and those that really test the behaviour you change, as few
  times as possible; no full run (the coordinator runs it once at the round's end); name
  what you ran and why." Each code lane writes `tools/r91_<lane>/portable_test.lua`; the
  full run happens once, at the round's end.
- **Per lane:** `check_lua.sh`, `check_fresh_server.py`, the classification, a smoke
  boot; `r28_design/validate.py --game` for mob data (CAST, MINIBOSS, BOSS);
  `r29_e4/income.py --check` for coins and loot (PLACES, MINIBOSS, ALTAR, BOSS); the
  Nether's seed check (HALL, PLACES); engine runs inside the budget.
- **Reviews:** an independent review of every lane, a delta review of every fix delta that
  changes game logic; a lane whose screenshots go to the user (MODEL, PLACES' look) merges
  only on his explicit word; one whole-round review; `check_upgrade.py` at the end; a sync
  from `round91` for the user's test; landing only after his acceptance.

### Human tests

The plan's first list (twelve points) became the one list for the user's joint test of
Rounds 90 and 91 in the Completion's [Human tests](#human-tests-rounds-90-and-91).

## 7. Orchestration

- **Start:** `round91` from `round90` at Round 90 lane PACK's merge (0.90.0). Round 90's
  fix lanes LURK (the buried worm, the field, the clutch's aim) and GEN2 (glowing blocks,
  mixed caverns, chasms) run from `round90`; each Round 90 fix is merged into `round91`
  as it lands, and main is merged in when Round 90 lands.
- **The kit:** `boss_kit.lua` (Round 89.2) must be on the base before BOSS starts. It is:
  Round 89.2 was merged into `round90` and so is in `round91`. It is **not on main yet**;
  should the base ever be rebuilt from main, `round89.2` is merged first.
- **Routing:** the coordinator orchestrates, Opus implements and reviews, GPT-6.2 Astra
  does art; the user decides per session ([policy](../process/agent-model-policy.md)).
  The 8-process cap through the shared queue and the engine-run budget hold.
- **Merge order:** MODEL (on the user's word, any time), LAVA, CAST, HALL, PLACES,
  ALTAR, MINIBOSS, BOSS, D; a lane merges the round branch into itself before its review
  when a shared file changed. **Shared files:** the generator (HALL, then PLACES);
  `nether_mobs.lua`, `nether_cast.lua`, `nether_places.lua` (LURK, CAST, MINIBOSS; BOSS
  keeps Yokehorn and the Bailiff in a file of its own); `grug_nether` (LAVA's file and one
  `init.lua` line; PLACES' nodes in a file of their own and the geysers in the gas code
  after GEN2); `bosses.lua` and the reward kind (ALTAR only); `boss_kit.lua` (BOSS only);
  the waystones (PLACES only).
- **Why HALL and PLACES are serial:** both edit `layout.lua`, `raster.lua`, `proofs.lua`,
  `N.SCHEMA`, `PROOF_VERSION` and the output pin, and HALL changes the growth itself (a
  reserved footprint, ways in only at the beach, no neighbour near the corridor or pool),
  so PLACES' choice of caverns, its proofs near the altar and its seed-check counts would
  be measured on a layout that changes under it. HALL goes first: it is smaller, and
  ALTAR and BOSS wait for it.
- **Compaction checkpoints:** C1 when wave 1 is launched with its briefs on disk; C2 when
  wave 2 has merged; C3 when wave 3 has merged; C4 after lane D, the round-end run and the
  whole-round review, before the sync.

## 8. Carried from Round 90

- **The 60 lava cells a client never received:** the boss design §4.6 reads them as
  blocks the engine never sent (view cone and occlusion; a step of 4 or more edits marks
  far blocks unsent) and answers with server-side damage, warnings that never wait for a
  node, an open arena. LAVA reports a stand-in probe if it ran one; HALL and BOSS check
  the real arena on desktop and web.
- **The worms on the altar's lake shore** (`layout.lua` arranges `shore`/`shores` there):
  they go; the long hall holds no creature but Yokehorn (boss design §2.4).
- **Mini-boss sites beyond the first** take the new kinds: MINIBOSS.
- **Coins:** at a full inventory they drop at the feet (the loot queue in `bosses.lua` is
  private); they can be lost to the trash box, a despawned or burnt drop, the mail; death
  keeps them. At 40 a summoning this matters; ALTAR's refund uses the queue's pattern; the
  user's ruling is open (§9).
- **The cast's state machines** stay beside the kit: Yokehorn on it, the mini-bosses where
  it fits, the Bailiffs without one.
- **Mixed caverns with Round 91's families** (ruling 16): CAST.
- **`nether.links()`** costs 4.9 s at first use: a caller builds it outside a step.
- **The worm's reach** is 23.8 of 24 by the layout's constants: checked by HALL's
  *creatures* proof and in PLACES' larger caverns.
- **A fall from a bridge into its chasm is lethal:** the Bone Bridge proves it has none.
- **`TODO-design-nether.md` items 3 and 4:** the summoning is ruled; a player alone gets
  the strongbox and the camp (§9).
- **Round 90's second test:** its fixes reach this branch by the merges of §7.

## 9. Questions for the user

Answered on 2026-12-01 (§2.6): questions 2, 3, 4, 5, 6 and 10; of question 8 the chasms; question 1
by the user's go on the look (MODEL merged with CAST). The rest is in the Completion's
[questions](#human-tests-rounds-90-and-91) or settled by the lanes (7: the Pour's variants).

1. **MODEL's look:** the go to merge Astra's eight models, or changes.
2. **Ember Waystones:** is §2.2.7's reading right? How many a layout, on which floors (the
   design: one or two, floors 4 to 6; the ruling: several)?
3. **Counts at 32:** the design's counts for the seven kept kinds sum to 30 (geysers 5,
   house 5, cathedral 4, voices 4, bridge 4, camp 4, nest 4); what do the waystones take?
4. **The Hall of Voices' boon:** the design's second option (for ten minutes a
   Stillvoice's first draw breaks at once) or another; given only once the hall's
   Stillvoices are dead, as the pointer was?
5. **The Bone Bridge's cavern:** the design lays it over a poison lake; Round 90's
   generator reserves it on a chasm's gallery (`layout.lua`), the reason chasms were to
   rise to 25–30. Lake or chasm, and are more chasms still wanted?
6. **The Bailiffs "a little":** the design's one per two roster players (at most four
   alive) or fewer; and does P3's pour on every player stay above four?
7. **The Pour and a lethal attack** (§2.5): keep the default, and which attack?
8. **The floors' gap (36) and chasms (25 to 30)**, asked twice in Round 90.
9. **Coins** at a full inventory, in the trash box, on a lost drop, in the mail.
10. **Lake caverns** hold packs and no worm today: worms again once three more families
    exist, or only creatures that do not shoot (ruling 8 allows either)?
11. **Balance** after Round 90's second test: the worms against the Wicklings.
12. **Sound:** a listening page for the new events, or silent this round.
13. **A player alone:** do the strongbox and the camp answer the concept's open question,
    so that lane D settles `TODO-design-nether.md` item 3?

## Completion (2026-12-01)

**The lanes:** two design lanes of wave 0 (Opus: the POI design and the boss design, ruled
in §2), one art lane (GPT-6.2 Astra: MODEL), seven code lanes (Opus: LAVA, CAST, HALL,
PLACES, ALTAR, BOSS, MINIBOSS), two lanes the plan did not have (Opus: the families' sight, a
follow-up after Round 90's sight helper; PROBE, the user's test commands, tools only) and
lane D. Every lane was independently reviewed (Opus), every fix round with logic
delta-reviewed; MODEL merged on the user's go on the look. Merge order into `round91`: the
plan (1cf126fe) and the user's answers (ed5db9e7), LAVA (84849c36), Round 90's LURK and
GEN2's rest (89498aa5), the eggs' push removed (f0b6546f), MODEL with CAST (0e1bb706),
Round 90's sight helper and glow (5798d84c), the families' sight (8f1f61b8), Round 90's
records (501cda59), HALL (b30e5cf9), ALTAR (1fbdf86a), BOSS (a4b24576), PLACES (682bc3c5),
PROBE (6da2f070), MINIBOSS (459c88ad), then lane D and the round-end fix (below). BOSS
merged before PLACES, not after MINIBOSS as §7 planned: it needed only HALL's hall and
ALTAR's arena, and its probe placed the altar's node itself until PLACES wrote it. Evidence: the lane folders
`tools/r91_lava`, `r91_model`, `r91_cast`, `r91_hall`, `r91_places`, `r91_altar`,
`r91_boss`, `r91_miniboss`, `r91_test`; reports, reviews, shots and pages in the
coordinator's round folder.

**Upgrade:** **Nether reset**. HALL (`N.SCHEMA` v11, `PROOF_VERSION` 11) and PLACES (v12,
`PROOF_VERSION` 12, cut once for all its fixes since v12 never shipped) change what the
Nether's generator writes; LAVA, CAST, ALTAR, BOSS and MINIBOSS are compatible (a new node,
new unsaved creatures, new keys that start empty). `tools/web_data/upgrade.json`: version
0.91.0, `nether_reset` `["0.90.0", "0.91.0"]`; `map_reset`, `migrate`, `new_server` and the
bound unchanged. A world on 0.90.0 crosses the Nether reset alone; one on 0.89.1 or 0.89.2
crosses 0.90.0 and 0.91.0, one Nether reset; one on 0.88.0 or older also the steps 0.89.0
and 0.89.1 (Nether reset + migrate). No Nether has been released, so no player loses
anything. `python3 tools/check_upgrade.py` passes against `origin/main` (0.89.1, schema 3:
Round 90 is not pushed yet).

**Saved keys** (rows in the [upgrade contract](../technical/upgrade-contract.md) §3.2,
§6.2 and §6.3): `grug_mobs` mod storage `yokehorn_open` (the open offering; every start and
the Nether reset's clear turn it into a refund first) and `yokehorn_refund:<player>` (coins
owed, given at the next join; both resets keep it, a character's deletion clears it through
`grug_mobs.forget_character`, `grug_mobs` added to `grug_core.character_delete.MODS`);
`nether_due` gains the new places' and the sacs' respawn times (cleared by the Nether
reset); player meta `grug_nether:places` (the takes, keyed by the Nether record, cleared at
the catch-up), `grug_mobs:nether_wardens_loot`, `_widow_loot`, `_plumb_loot` (each
mini-boss's item, cleared at the catch-up) and in `grug_home:waypoints` the rows
`nether_ember_<record>_<n>` (go stale after a reset); the existing lockout key
`grug_boss_lockout:nether:yokehorn` and loot queue `grug_mobs:pending_boss_loot`.
`grug_mobs/map_reset.lua` keeps the two altar keys (ALTAR, outside its list, approved).

### What shipped

The state of the code is described in [world.md §10](../design/world.md#10-the-nether),
[biomes_mobs.md](../design/biomes_mobs.md) "Round 91 the Nether's next three families" and
"Round 91 the Nether's mini-bosses", [the generator](../technical/nether-generator.md)
("The altar's long hall", "The places of interest"),
[nether-demonic-lava.md](../technical/nether-demonic-lava.md),
[nether-altar.md](../technical/nether-altar.md) and
[nether-yokehorn.md](../technical/nether-yokehorn.md).

- **MODEL** (Astra; `tools/r91_model`, B3D meshes and textures in `grug_mobs`): the
  Latchstone with a statue and a broken statue as static meshes, the Bankbreaker, the
  Stillvoice, the Lintel Wardens as two meshes (pale, ember), the Widow of Echoes, the Plumb
  Collector, Yokehorn (5.2 nodes, a lit-brand skin, the design's clips and a `pour`), the
  Bailiff's texture on the Wickling; `build.py --check`, the look page, a clean capture (127
  shots). Review MERGE AFTER FIXES (Yokehorn's `die` ended standing, the page was 19.3 MB:
  both fixed, the page 6.6 MB); merged with CAST on the user's go.
- **LAVA** (`grug_nether/demonic_lava.lua`, `grug_nether.demonic_lava`): the node
  `grug_nether:demonic_lava` (the Nether lava's tile turned crimson, light 0, the engine's
  lava tick: 20 % of the pool a second, no shield soaks it, creatures treat it as
  dangerous), one writer on an absolute clock that writes only into air and removes only its
  own cells, at most 900 live cells and **128** events a step, sessions over a box with a
  height grid (`open`, `schedule`, `fill`, `flow`, `furrow`, `drain`, `close(s, at)`, a
  report of skipped cells), the restore by the drain and an every-load sweep (no journal).
  Fixture 146 checks; two engine boots proved the restore after an unload and a restart (631
  saved cells cleared at the first activation). A step at the cap of 64 cost 0.17–0.34 ms.
  Review MERGE AFTER FIXES (a drained cell's far event kept the attempt in memory: 85.6 MB
  over 200 attempts, 431 KB after; `close` without a time; no report), delta review MERGE.
- **CAST** (`nether_cast.lua`, `nether_families.lua` new, `nether_places.lua`;
  `grug_achievements/creatures.lua`; `kits_mage.lua` and `combat.lua` two lines each): the
  **Latchstone** (3,134; stone while perched, a quarter of a hit, wakes when a player has
  passed it, leaps one body length behind him, its nape 1.5× while it lands, an ember by
  torch within 4 nodes), the **Bankbreaker** (4,701; a charge down a marked lane, a gust that
  throws 4 nodes, 2 under Stone Ward), the **Stillvoice** (2,507; a draw of at most 3 nodes
  on a carrier, broken by a companion's hit or the sight line, a drain); all level 65,
  normal, one coin, back after 10 minutes. Every throw and draw rides a carrier laid along
  the floor (`C.floor_end`): a push carries a real client only v²/40 nodes (0.53 nodes at
  4.6 m/s). A pack place becomes a family by cavern and record; over three layouts the
  members went 5,173 → 4,358 (Wicklings 3,789 → 2,474; Bankbreakers 318, Stillvoices 154,
  Latchstones 28). Fixture `r91_cast` 304 checks; six engine runs and two captures in its fix
  round with a real client (the gust threw 4.23 nodes, 2.30 under Stone Ward). Review MERGE AFTER FIXES (throws ignored the floor, a
  draw's carrier drifted after her death or stun, teleports and blink while carried, the
  landing, the drain), delta review MERGE. The brief's CAST section reached the lane only
  after its hand-back (a slip); the fix round measured it against it.
- **The families' sight** (follow-up): every sight test of the three families asks
  `grug_mobs.nether_sees` (a torch hides nobody). Review MERGE.
- **HALL** (`grug_mapgen/nether/`): the altar's long hall: a beach every way in arrives at,
  a path 3 wide and 34 long two over a lava corridor, a plateau of radius 13 on three
  terraces in a pool, the altar's cell on its far rim, a landing, twelve shelves, the
  column; footprint **90 × 43** on every layout (the design's 82 × 42: the beach 21 deep),
  placed first on its floor; proofs *arena*, *reach* (nothing else within 34 of a plateau
  cell, in 3D), *ways*, *creatures*, *exits*; the encounter's data `grug_mapgen.nether.altar`.
  Seed check: 40 of 40 built, 39 at the first attempt (38 before), proofs median 7.4 →
  7.5 s; engine first start 6.9 s. Review MERGE (its findings L1, L2, M2 went to PLACES).
- **PLACES** (the generator; `grug_nether` `place_nodes.lua`, `places.lua`,
  `place_boons.lua`, `place_geysers.lua`, `place_embers.lua`; `grug_home` `waypoints.lua`,
  `waypoints_core.lua`; a few lines in `gas.lua`, `gas_chain.lua`): 32 places a layout, 4 a
  floor: Sulphur Geysers, Counting House, Gargoyle Cathedral, Hall of Voices, Bone Bridge,
  Fallen Camp, Worm Nest four each and four **Ember Waystones** (floors 2, 4, 6, 8); three
  forms a kind; the strongbox (3 coins once per character, place and reset, and an audit of
  Wicklings that drop nothing), the camp's supply pack (16 torches, a healing potion and a
  coin on floors 1–3; 8 torches, two potions and a coin deeper; a journal line), the boons Stone
  Ward (lectern), Voice Ward (the speaking stone, once the hall's Stillvoices are dead) and
  Sulphur-cured (the bloom), ten minutes each; the geysers' clock (6 to 10 s, motes 1.5 s
  before); the Ember Waystones' own circle in `grug_home`. HALL's items: every beach way
  proved to the return point, the altar's node and the Ember stone written by the generator,
  the hall's walls and vault glowing. **The light** (the user's word): 13 glowing floor
  nodes on the plateau (every plateau cell light 3 or more, the crown's middle 7), glowing
  floor nodes in ordinary caverns and two beside each place's key spots (about 62 standable
  a floor over 40 layouts, 16 before; 51.7 % of the walking cells dark on 12345/0, 54.5 %
  before; a key spot about light 5). Seed check: 40 built, 38 at the first attempt, every
  layout 32 places, 9 of 1,280 slots fell back, held places 40/40/39/38 of 40; proofs median
  7.8 s, payload 1.121 MB. Reviews: generator MERGE AFTER FIXES (the strongroom's counter
  could be walked round, a held mini-boss near its floor's other one, two contracts only in
  the fixture, the forms the scaling breaks), game logic MERGE AFTER FIXES (a crash on an
  Ember trip after a restart, the strongbox paid 5 to 7, the audit outlived its opener, the
  stone silent after a restart); both delta reviews MERGE.
- **ALTAR** (`grug_nether/tithe_altar.lua`, `grug_mobs/nether_altar.lua`; `bosses.lua` the
  settle by roster, `grug_quality` the reward kind `nether`): the Tithe Altar (light 9), one
  state (idle, summoning, fight, clearing), **40 branded coins in one stack** taken in the
  same callback as the state change, a second offering refused with its coins kept, every
  torch in the arena removed at the offering and none placed while it is not idle, the
  6 s warning and the closure (the path covered, the roster: every living player on the
  plateau, its shelves and landing, either faction), the guard (only the roster targets and
  is targeted), joiners and outsiders moved to the beach, the wipe's clean-up, the refund
  after a crash, a restart or a Nether reset, the settle by roster with two gold items of
  item level 70 and the 24-hour lockout, the cast's calm in the arena while it is not idle.
  Fixture 222 checks; three engine runs with two clients (the third all PASS). Review MERGE
  AFTER FIXES (the refund key and a character's deletion, the order of the end, a failed
  summon's clear, the line for split stacks), delta review MERGE.
- **BOSS** (`grug_mobs/yokehorn.lua`, `yokehorn_rules.lua`; `boss_kit.lua` an armed skill and
  the charge's push and trail; four statuses, six particle effects): Yokehorn, level 70,
  97,308 health not scaled by the roster, the column and the surprise, Sweep, the Pour (three
  variants, default c), the Yoke and its furrow, Collection, Payment and the window, the dives
  at 65 % and 30 % with the breach, the Bailiffs (floor(roster/2), at least one, at most four
  alive), the Foreclosure at 9:00 (the crown, the shelves and the landing included), debt;
  every move of a player on CAST's carrier, sight through `nether_sees`. Balance model: four
  players 5:36 with windows (6:16 without), eight 2:58, two reach the foreclosure; particles
  226 at the peak. Fixture 388 checks; two engine runs with two clients on the real arena;
  the client scan (§4.6): no lava cell lost, a cell behind a player arrives only when he
  turns (the furrow got motes for its life); the lit variant measured and not taken; the cap
  stays 128. Review MERGE AFTER FIXES (the foreclosure could be sat out on the shelves, the
  scan's analysis, the breach into the altar, debt on a dodge, two status texts), delta review
  MERGE.
- **PROBE** (`tools/r91_test/`, never shipped): `/r91 <what> [n]` for every kind of place,
  family, mini-boss, the hall's beach, plateau and altar, coins, the Pour's variant, the
  lockout, the boons, a glowing floor node, a floor, the hall, the gate and the rift. Three
  real-client captures (the third all PASS but `ledger`, which seed 12345 lacks). Review
  MERGE AFTER FIXES (a mounted or carried tester, a dead caller, a line in a fight).
- **MINIBOSS** (`grug_mobs/nether_minibosses.lua`; `nether_cast.lua`, `nether_places.lua`;
  one line each in `nether_families.lua`, `place_boons.lua`, `creatures.lua`; `yokehorn.lua`
  the "gone" end): the **Lintel Wardens** (10,341 each, a seam between the pair every 12 s),
  the **Widow of Echoes** (18,802, a draw, then an echo from a side mask), the **Plumb
  Collector** (20,682, the Bankbreaker's gust and a weight on a marked cell), elite
  encounters of level 65 with the Cradleback's reward (ten coins and its own item once per
  character and reset), back after 30 minutes, each holding its family's place; the **brood
  sacs** of the Worm Nest (627 health, one coin, ripening in 45 to 75 s into a buried worm, at
  most six worms a nest); a Yokehorn removed by the engine ends his attempt as "gone" with
  the coins back. Mini-bosses about 11.7 a layout as in Round 90 (1 to 2 a floor, none without; each held place replaces its floor's ordinary site: 8 to 10 Cradlebacks and one of each new one; 7.7 was the state after PLACES, with the held places still empty). Fixture
  1,258 checks; two captures. Review MERGE AFTER FIXES (the nest's cap, the Wardens' seam
  clock, the count), delta review MERGE.
- **The round-end fix** (lane `r91-fix`, after the whole-round review's verdict FIX FIRST):
  the altar's top, one jump over the rim (the altar's cell left the plateau in PLACES' v12),
  was dry ground outside the roster's: a player standing there was never marked, collected
  or foreclosed, so the enrage could not end a fight. The fix adds the altar's column to
  ALTAR's and BOSS's standing ground, to `Y.terraces` and to the Foreclosure's last wave;
  Yokehorn and the Bailiff are classified for the kill counters; the stale code comments
  the review named are corrected. It is `r91-fix` 2f66ae22, merged as a477adc7; the whole-round reviewer's delta review: MERGE (all 618 standing cells of the arena filled by the Foreclosure). This Completion describes the state after the fix.

**The whole-round review** (Opus, on `round91` at 459c88ad): FIX FIRST (above). Every
ruling met (2.1, 2.2.1–8, 2.3.1–7, 2.4, 2.6.1–6), the enrage (2.3.4) only once the fix
lands. **Numbers** (its count and the lanes'): creatures a layout 1,694 → 1,480 and 1,753 →
1,513 on two layouts (the families replace a part of the packs; the densest 97 × 41 × 97 box
34 → 32 and 35 → 31); mini-bosses about 11.7 a layout as in Round 90 (each held place replaces its floor's ordinary site; MINIBOSS, three layouts); no new
pass over all players, one per-player pass a second for the places, a creature's step 4 to
26 µs. The generation: the first start of a record 5.7 → 6.9 s and a band chunk 67.8 →
75.1 ms in the engine (HALL; two different layouts, the offline proofs' median rose only
7.4 → 7.5 s), proofs median 7.8 s after PLACES. **The coins** (a character and a Nether
reset): 16 fixed (12 from the four strongboxes, 4 from the four camps); repeatable, a
mini-boss kill pays 10 to each credited player (every 30 minutes; four players and one kill
make one summoning), every creature and sac one coin (back after 5 to 30 minutes); the
audit, Yokehorn and the Bailiffs pay none; a summoning costs 40. A second character takes
the fixed 16 again, and coins can be mailed (a question for the user).

### The user's choices during the round

- **2026-11-30:** the POI design's Q1–Q8 and the boss design's Q1–Q7 (§2.2, §2.3).
- **2026-12-01:** the answers of §2.6 (the Bone Bridge on a chasm, four Ember Waystones,
  their reading, the Hall of Voices' boon, the Bailiffs as designed, only creatures that do
  not shoot at a lake); the go on MODEL's look (its merge with CAST); after ALTAR's light
  measurement, the plateau's 13 glowing floor nodes and glowing floor nodes in the caverns
  and at the places, "a sensible lighting of the scenes" (PLACES' fix round, `N.FLOOR_GLOW`
  and `N.HALL.FLOOR_GLOW` for him to tune).

### The coordinator's decisions (open to the user's word)

- **The Pour:** three variants built, **(c) the default** (3 s; the carrier who still
  stands within 2 of another roster player takes 80 %, everyone else 30 %); (a) 80 % to
  everyone in a shared splash; (b) the design's 4 s and 30 %. `/r91 pour a|b|c` switches.
- **Bailiffs:** max(1, floor(roster/2)) a wave (1–3 players 1, 4–5 2, 6–7 3, 8 and more
  4), a wave at each dive and every 40 s, at most four alive.
- **The glow's amounts:** the plateau's 13 glowing nodes hurt like any glowing floor; about
  62 standable a floor, up to four a place (`N.FLOOR_GLOW`).
- **Torches beat the lava** (LAVA's review): the altar removes every torch in its box at the
  offering and refuses one while it is not idle ("The altar's heat snuffs the torch."); a
  path not covered whole cancels the summoning and gives the coins back.
- **The altar's light:** a light source of 9 on its node (the reviewer's option (a)); the
  crown's light then came from the user's glow.
- **The demonic lava stays unlit** (BOSS measured the lit variant on the real arena) and
  **the step cap is 128** (LAVA's reviewer; BOSS kept it after the client scan).
- **The Plumb Collector without his stand:** the generator built none (no stand or landing
  fits the bridge's forms cheaply); he fights on the islet, rises as far as the rows of air
  allow (2.89 nodes on every islet measured) and drops his weight only on a player within
  9 nodes of his home.
- **The sacs** went from PLACES to MINIBOSS; they come back after 30 minutes (a nest pays
  about a quarter to two fifths more than a worm field of the same worms).
- **The arena's calm** at runtime: while the altar is not idle no creature of the cast
  reaches the plateau, path or shelves (a wrap of `grug_mobs.nether_reaches`).
- **Proposals built for the user's word:** the families' shares (`C.PACK_FAMILIES`), the
  Bankbreaker as normal tier, the Stillvoice's speed (walk 1.2, run 2.5), the families' 10 minutes; each
  mini-boss its own item key; the supply mix and the journal lines; "Floor N Ember".
- **Accepted outside the lanes' lists:** `grug_mobs/map_reset.lua` and the line in
  `character_delete.lua` (ALTAR), `kits_mage.lua` and `combat.lua` (CAST), the export in
  `nether_families.lua` (BOSS), `place_boons.lua` and `yokehorn.lua` (MINIBOSS).

### Deviations from the designs and the plan

- **The places** ([round91-places-design.md](round91-places-design.md); the full list is
  [the generator](../technical/nether-generator.md#the-places-of-interest) "Deviations from
  the design"): the rulings' set (no Wager Pit, no Lava Sluice, four Ember Waystones, the
  Bone Bridge on a chasm's gallery, the boon instead of the pointer, 3 coins); PACK's small
  caverns shrink every form (most at a narrowest radius of 7); the Ember Waystone's dais is
  never built; the rotunda is rare and the strongroom rarer (about 30 of 160 counting
  houses); vents under the design's minimum are refused, so the geysers' terraces form is
  gone and the nest's pit and wall forms are rare; alcoves, ember niches and lava basins are
  not built; about 57 of 158 Bone Bridges are spurs (dead-end piers); the places are lit by
  glowing rock, not by Nether lava.
- **The Plumb Collector without his stand** (above).
- **The light:** the plateau's 13 glowing floor nodes and floor glow in every dry cavern and
  place (the design: nothing on the plateau but the altar; ruling 18 had made floor glow
  rare).
- **The fight** ([round91-yokehorn-design.md](round91-yokehorn-design.md)): the Pour's three
  variants with (c) as default; the Bailiffs floor(roster/2) with at least one; his health
  not scaled (ruling 2.3.2); every move of a player a carrier's, not a push; the furrow's
  motes; the foreclosure's last wave on the shelves and the landing.
- **The arena:** the hall's footprint 90 × 43; torches cleared at the offering and refused
  during the attempt; the altar's light 9; a 3D reach rule leaves a hole of about 37 round
  the plateau on the floor above.
- **The lava:** a file of its own (not `hazards.lua`), `damage_per_second` 8 (Nether lava's,
  the amount replaced by 20 % either way), no journal, unlit, a step cap of 128 (the design
  64); a pour on the rim's outer edge writes 1 cell (the design 5 to 8).
- **The sacs:** the Bog Ooze's cube body tinted (no art of its own).
- **The plan:** BOSS merged before PLACES; two lanes more (the families' sight, PROBE).

### Lane D

The version (`game.conf`, the declaration), this Completion, the Human tests and the
Carry-overs, the plan's header and sources, the two designs copied into `docs/planning/`,
CHANGELOG, STATUS, README's current state, world.md §10 and the coins' lines in
`economy.md`, `biomes_mobs.md` (the sight of the families, the coin's use),
the generator doc (the hall's light, the cost), the three Round 91 technical documents'
design links and stale lines, the upgrade contract's pointers and its history (0.91.0),
the mod map (`grug_mobs`, `grug_nether`, `grug_mapgen`), the module guide's references and
the travel module (the Ember Waystones' circle), `TODO-design-nether.md` (item 4 settled),
BACKLOG's Nether section, ROADMAP's Nether goal, `tools/README.md` (the MODEL line in its
round's group).

**Round-end gates** (2026-12-01, on `round91`): the full fixture run 422 of 426 at b6049bca
(the four failures were old fixtures' shared mob-file loader, `tools/r24_density_xp/roster.lua`,
whose fake engine lacked what three of the round's files read at load; repaired in tools only,
`r91-fx`), then 426 of 426 at 43aecdfc; `check_fresh_server.py`, `check_upgrade.py` (0.91.0
against origin/main at 0.89.1), `r28_design/validate.py --game` (0 errors), `r29_e4/income.py
--check`, `building_templates/check.py` and the bat mesh check pass; the smoke boot passes
(290 s, no error line) at b6049bca, whose game code is the final one; the whole-round review:
FIX FIRST for the altar's table top, closed by `r91-fix` with its delta review MERGE; the
records' review: six text corrections applied. No seed fleet: nothing outside the Nether's
generator changed in `mods/MAPGEN` in this round. Synced into the user's game from `round91`
for the joint test of Rounds 90 and 91.

### Human tests (Rounds 90 and 91)

One list for the user's joint test of both rounds in his own client: Round 90's groups are
in [its plan's Human tests](round90-plan.md#human-tests) and are only summarised here with
what Round 91 changed; Round 91's follow. **[E]** marks what is essential, **[O]** what is
optional; the essential part fits two sessions of about two hours (session 1: groups 0 to
5; session 2: groups 6 to 8). Every step starts with its command.

**0. Setup** [E] (the coordinator stages it)
- Sync from `round91` (`tools/sync_to_luanti.sh`), then copy
  `tools/r90_mobs/grug_probe_r90_mobs` and `tools/r91_test/grug_probe_r91` into the synced
  game's `mods` folder (every sync removes them; the two share no command).
- **A new world:** the shipped level (`N.SCHEMA` v12) differs from Round 90's sync (v10); a
  band generated before would meet the new layout in seams.
- `/grant <name> server` if the character lacks it, `/r91 gate` (level 60, Isquarre
  defeated once; since the round's GATE no quest), `/giveme default:torch 99`. A second character without `gate` only for
  Round 90's gate hint. `/r91 list` prints the counts per kind and floor.

**1. Round 90's groups, briefly** [E]
- `/r91 floor 1`, then walk: Round 90 group 1 (the compact labyrinth, stairwells, chasms,
  climbing out of a poison lake, a lava lake and a channel). New since: the families stand
  in about a third of the former Wickling packs.
- `/r90_mobs worm`: group 2 (the buried worms, their rim, the field breaking out, back
  under).
- `/r90_mobs brood`: group 3 (the Cradleback's clutch at the named player, her shoulder).
- [O] `/r90_mobs rift` and `/r91 hall`: group 5 (the portal, the hall, the rules below, the
  ways out, a restart; the reset on a copy of the world).

**2. The light** [E] (replaces Round 90's group 4)
- `/r91 glow`: step onto the glowing node, land on it from a jump: 5 % of your health a
  second, nothing once off; a creature on one takes nothing. Does it read as something to
  avoid before you step on it?
- Walk two or three caverns of floors 1 and 4 without a torch (`/r91 floor 4`): glowing
  floor nodes now in every dry cavern (about 62 standable a floor, 16 before), never in a
  way, a mouth, a stairwell or on a bridge; about half the ground stays dark. Enough light,
  too much, or too many nodes that hurt? (The knobs are `N.FLOOR_GLOW`.)
- At any place below: its key spot (the strongbox, the lectern, …) reads about light 5 from
  two glowing nodes beside it.

**3. The places** [E] (each kind once; `[n]` takes the n-th)
- `/r91 geysers`: watch two or three periods (6 to 10 s; six motes rise over a vent 1.5 s
  before it bursts), cross refuge to refuge to the bloom, right-click it: Sulphur-cured
  (`/r91 boons`); a burst then costs half. Creatures in a burst take nothing.
- `/r91 house` (also `/r91 office`, `/r91 strongroom`; `/r91 ledger` if `list` shows one):
  right-click the strongbox: 3 coins, once; Wicklings step out from behind the counter and
  go for you, drop nothing, and leave 5 s after they lose you. A second right-click gives
  nothing; [O] a second character gets its own 3. In a strongroom the box is reached only
  through the counter's gap. [O] With a full inventory, at a box near lava: the coins drop
  at your feet (and can burn).
- `/r91 cathedral`: torch in hand, walk the aisle: within 4 nodes a living statue's slit
  glows; can you tell one at 3 nodes without the torch? Walk past one: 1.5 s on its plinth
  ("!!"), a leap behind you, its nape open for 0.65 s; without a target it walks home and
  turns to stone. Right-click the lectern: Stone Ward.
- `/r91 voices`: the Stillvoices stand behind the buttresses; during her 1.5 s warning step
  behind a buttress: no draw. The speaking stone answers "The stone is silent while its keepers listen." while one lives;
  once all are dead, right-click it: Voice Ward, and the next Stillvoice's first draw breaks
  ("Her draw breaks on you").
- `/r91 bridge`: the railed deck over the chasm; let the islet's Bankbreaker gust you, with
  and without Stone Ward (4 and 2 nodes): nothing throws you off. [O] `/r91 bridge 2` …: is a
  spur (a dead-end pier) acceptable as a Bone Bridge?
- `/r91 camp`: right-click the supply pack: on floors 1–3 16 torches, a healing potion and a
  coin (deeper 8 torches, two potions and a coin), with a journal line; once.
- `/r91 nest`: stay: each pale sac ripens 45 to 75 s after you arrived (its last 6 s a fast
  warmer pulse, "!!", motes), sinks into a free vent and a buried worm lies there; burst one
  first for its coin. At most six worms. Does the sac (a tinted cube) look acceptable, and
  is its pace (back after 30 minutes, one coin each) right against the altar's 40?
- `/r91 ember`: stand beside it: "Waypoint discovered: Floor 2 Ember"; right-click: only the
  arrival hall's stone and the Ember Waystones you found. `/r91 hall`, right-click the hall's
  stone: the Ember Waystones listed, travel down and back. An overworld stone and your Claim
  Stone never list them.

**4. The families** [E] (`/r91 latchstone`, `/r91 bankbreaker`, `/r91 stillvoice`)
- The Latchstone as in group 3; a hit on the stone takes a quarter and wakes it.
- The Bankbreaker: the charge (its lane marked 1.2 s, "!!"; a hit and a throw of 2 down the
  lane), the gust (the strip outlined 1.5 s; a throw of 4 to his left); step out or put rock
  at your back; his recovery takes 1.5×. Near lava, a chasm or water a throw stops half a
  node short. A charge in a tight cavern: does his large body get stuck?
- The Stillvoice: her palm and the line naming you, the draw of at most 3 nodes along the
  floor, then a drain of about 330; a companion's hit or breaking her sight releases you
  without it. She walks 1.2 and runs 2.5: can a ranged player keep her off for good?

**5. The mini-bosses** [E] (one each; ten coins and, once per character and reset, an item)
- `/r91 wardens`: the seam every 12 s: 2 s warning (the sending stone lit, an amber band
  marked on the floor), then 3 s in which the band hurts every half second (about 300 a
  tick). Cross early or stay off; hit the sender's throat (1.5×). Kill one: the other fights
  alone; reset the survivor: both come back.
- `/r91 widow`: her draw, then a side mask glows 2 s and draws from its own eye; a pillar
  between you and that mask breaks it; she folds the ruff for 1 s (1.5×). Her hall's stone
  stays silent while she lives; kill her and its Stillvoices, then take Voice Ward from it.
- `/r91 plumb`: on the islet: his gust (4 nodes, never off the islet; the islet is 9 × 9, so
  a throw often ends short), his weight every 16 s: a shadow round the farthest player
  within 9 nodes of his home, 2 s, then about 1,200 to whoever stays in it. Pull him out
  along the spans: past 9 nodes he drops no weight. Is that right?
- `/r91 cradleback`, `/r91 cradleback 2`: as Round 90's group 3; one of her sites may be a
  nest she holds.

**6. The altar and the summoning** [E]
- `/r91 beach`, then look along the path: does the plateau read from the beach (it was a
  dark silhouette in the fog before the plateau's glow)? [O] a bow shot or a heal from the
  beach falls short (34 nodes, the longest reach 31).
- `/r91 altar`, place a torch on the plateau first, then `/r91 coins`: **right-click the
  altar with the stack in hand** (the probe only ever called it directly): the coins go, the
  torch is removed, "The path begins to burn." and embers for 6 s, then the path is crimson
  lava and "Sealed" shows. A torch placed now is refused. A second right-click: "The altar
  is still warm." with your coins kept. [O] 30 + 10 coins in two stacks are refused.
- The column, the climb and the surprise (6 s without an attack).
- [O] With a second client: one player logs out on the plateau during the fight and logs in
  again: he stands on the beach.

**7. The fight** [E] (alone or two clients; [O] four and more)
- Read each warning: the sweep's arc (in front of him within 5), the Pour (a ring on you,
  the status counting 3 s, run to the rim's outer edge away from others), the Yoke (rails,
  1.5 s, step off the line; a hit carries you 3 nodes aside, the furrow burns 8 s), the
  Collection (3 s, the count on your Debt status), the payment (2 s beside the altar with no
  lava under you; 8 stacks or more opens the window: 5 s, the lit brand, 1.5×), the dives at
  65 % and 30 % (the rim floods, a Bailiff wave, the heave and the breach beside the most
  indebted), the Bailiffs' chase and their death taking 4 stacks within 4, the Foreclosure at
  9:00 (rim, middle ring, then the crown with the shelves and the landing).
- The points the reviews left to a person: after a Yoke passed behind you, turn round: the
  furrow's motes show it, its lava may appear only when you face it (desktop and web);
  stand on a plateau shelf through a whole phase: what still reaches you there; jump onto
  the altar during the fight and during the Foreclosure (since the round-end fix a player
  there is on the roster, marked, collected and flooded like any other); dodge the Pour
  among the plateau's 13 glowing nodes (the straight line from the path to the altar crosses
  three); does his
  3-wide body walk the terraces cleanly; is the default Pour (c) right, or (a) or (b)
  (`/r91 pour a|b|c` before the next offering)?
- A wipe: the coins are spent, his lava drains (the plateau at once, the path 10 s later),
  every status ends, the altar takes the next offering when the path is clear.
- A kill: two gold items of item level 70 (into a full inventory: queued), the lockout;
  `/r91 lockout` before a second kill.
- [O] Four players (the model: 5:36 with windows), eight (2:58: too easy?); the Pour (c)
  with 2, 4 and 6 players.

**8. The web client** [E] (short, one session's end)
- The same world in the web client: a glowing cavern, the arena from the beach and the
  plateau, a pour's flow and the path's closure: do the lava cells show, and is the frame
  rate acceptable?
- [O] Silence: no new event plays a sound; the warning lines play the shipped boss wind-up:
  does it fit here?

**Questions for the user after the test** (the defaults stand until his word; Round 90's
questions in [its Human tests](round90-plan.md#human-tests) stay open beside these, except 4 (the
chasms, answered in §2.6.1); its 3 is 12 below):
1. **The Pour:** (c), the default, (a) or (b)?
2. **The Bailiffs:** floor(roster/2) with at least one, as built, or ceil (one more for 3, 5
   and 7)?
3. **The light:** the cavern and place floor glow (about 62 standable nodes a floor) and the
   plateau's 13: enough, too much, too many nodes that hurt?
4. **The Plumb Collector:** his weight only within 9 nodes of his home and no stand above
   the islet; is a follow-up generator lane for a stand wanted, or the alternative (with
   nobody in his room he marks the nearest player and drops from where he stands)?
5. **The Worm Nest:** keep the sacs' 30 minutes (a nest pays a quarter to two fifths more
   than a worm field) or 60 (halves the difference)? The sac's look: the tinted cube, a
   weaker tint, or a mesh from MODEL?
6. **The mini-bosses' items:** each its own (four items a reset across the four families, as
   built) or one shared key?
7. **The Bone Bridges as spurs** (about a third are dead-end piers): acceptable?
8. **The families' proposals:** the shares, the Bankbreaker as normal tier, the Stillvoice's
   speed (walk 1.2, run 2.5), 10 minutes back.
9. **The places' proposals:** the camp's supply mix and journal lines, the label "Floor N
   Ember".
10. **A player alone** (`TODO-design-nether.md` item 3): do the strongbox (3 coins), the
    camp's pack and the nest's sacs answer it?
11. **Coins:** lost to a full inventory (they drop at the feet and can burn), the trash box
    or a lost drop, still open since Round 90; and a second character takes the fixed 16 a
    reset again and can mail them. At 40 a summoning both matter more.
12. **The floors' gap** (36), asked in Round 90 and in §9, still unanswered.
13. **Sound:** a listening page for the Nether's new events, or silent; and the shipped
    wind-up on the warning lines.
14. **The hole over the plateau** (about 37 on the floor above, the 3D reach rule): keep it,
    or a rule by line of sight?

## After the joint test (2026-12-01)

The user tested Rounds 90 and 91 together in his own client (a fresh world "test", both
probes). Session 2 (the altar, the summoning, the fight, the web client) passed without a
finding. Session 1's findings and his ruling on the hall follow; nothing below is built
yet. The fix round runs on `round91` (Round 90's creatures are fixed there too and the
fixes are not carried back to `round90`: both rounds are accepted and landed together).

### The user's findings

1. **The Worm Nest's sacs look broken:** plain coloured cuboids, no mesh, no texture. And
   he saw no regrowth (his question: does the 45 to 75 s clock run only while a player is
   near?). As built: the clock runs from a player's arrival within 16 nodes and stops 5 s
   after the last one left; a ripe sac becomes a buried worm at a free vent; a killed sac
   comes back after 30 minutes. The lane verifies in the engine what he saw (a sac that
   never ripens, or the cap, or the missing tell) before changing anything.
2. **The Cradleback's clutch starts so far behind her that a melee player at her body is
   never in it.** It should start in her middle.
3. **The Cradleback has no death animation:** she was simply gone.
4. **`/r91 strongroom`: "no strongroom in this layout"** (the form became rare when its
   counter was made unbypassable: 24 to 30 of about 160 counting houses).
5. **The Bone Bridge:** the rail's elements do not connect properly, the outer corners of
   the rails are missing, and the white material does not read as bone.
6. **The Fallen Camp looks dull.**
7. **The arrival hall had no portal and no waystone** after `/r91 hall`; after his death
   and respawn both were there.
8. **A dead worm falls, then stands up again shortly before it vanishes.**

### The user's ruling on the hall (2026-12-01)

The altar's long hall looks too uniform beside the caverns. **Walls and vault get an
irregular, natural look** (the corridor's and the pool's walls with a random outline, the
vault with uneven height, ledges and teeth); **no rocks in the lava and no ragged
plateau rim** (his words: 1 and 2 are enough, 3 and 4 are not needed). The path, the
plateau, the shelves, the distances and every proof stay as they are.

### Lanes (parallel where files allow; each with an independent review)

| Lane | Who | Goal |
|---|---|---|
| SHAPE | Opus | the generator: the hall's walls and vault irregular per layout (ruling above; the arena, reach, ways and exits proofs unchanged and passing; no walking cell appears on a wall's ledge; the sight from the beach to the plateau stays open); the Bone Bridge's rails connected with their outer corners (finding 5: node boxes or placement, whichever is wrong); at least one strongroom a layout where a cavern allows it, and `list` saying how many (finding 4; coordinator's default: guarantee one, more stay rare); the arrival hall's portal and waystone present however a player arrives (finding 7: find the cause first: if they are written at a player's first arrival through the gate, write them by the generator's writer ids as the altar's node and the Ember stones are); the camp's layout richer if ART delivers nodes (finding 6); schema and proof version, pin, the 40-layout check |
| DEATH | Opus | the creatures: the clutch's grooves start in the Cradleback's middle so a player at her body stands in the middle groove (finding 2; the warning, the numbers and the aim at the named player unchanged; fixture and one client shot from a melee player's spot); her death clip plays before she is removed (finding 3: find why it does not: the clip's range, the removal's timing, the mini-boss path); a dead worm stays down (finding 8: its `die` range ends on a standing frame, as Yokehorn's did; check every Nether creature's death clip's last frame in the engine: families, mini-bosses, Bailiffs); the sacs' behaviour verified against finding 1 and a visible tell that a sac is alive and ripening |
| ART | GPT-6.2 Astra | a sac mesh and texture (an egg sac of the worm family on its vent, with a ripening pulse the code can drive; replaces the tinted cube); a bone material for the bridge's deck and rails that reads as bone (texture, and rail and corner shapes if the node boxes are the fault); props for the Fallen Camp (a few original pieces: what a routed party leaves; the look page for the user before the merge); original work, CC0, no references to existing games |
| PROBE2 | Opus | tools: `/r91 hall` and every teleport arrive the way the game expects (finding 7's probe side, after SHAPE says where the cause lies); `strongroom` after SHAPE; a `sac` command |

Order: ART and DEATH start at once; SHAPE at once (it owns `mods/MAPGEN`; it takes ART's
nodes when they exist, else the camp's layout waits for a small follow-up); PROBE2 last.
Then the fixtures the lanes name, a whole-round delta review, the full fixture run only if
a merge conflicted in game code, a smoke boot, the sync from `round91` with both probes,
and the user's re-test of the eight points and the hall (a fresh world: the layout changes).

### The fix round as built (2026-12-01, evening)

Merged into `round91` (each lane with an independent review, logic deltas with delta
reviews; reports in the coordinator's folder `r91/reports/`): DEATH (every Nether creature
plays its death clip to its dead pose and lies 2 s, the name tag gone at death; the worms'
`die` range ends on the hook; the Cradleback's middle groove starts at her collision front
on her aim line; the sacs' visible states), SHAPE (the hall's irregular walls and vault, the
rails round every deck cell, a strongroom in every layout, schema v13), PROBE2 (the probe's
teleports go through the game's travel, `sac` and `death` commands), a seam fix (the
arena's bound follows the lake's outline), WIRE (the brood sac's mesh, the bone bridge and
the Fallen Camp in GPT-6.2 Astra's accepted art, schema v14). Finding 7 was the probe's raw
teleport: every arrival path of the game writes the hall's portal and waystone; no game
change.

The user's answers (2026-12-01, evening): the sac, the camp and the bone bridge accepted;
the sacs stand on ordinary floor; a dead creature lies 2 s without its name tag; a killed
sac returns after 5 minutes (was 30); sacs ripen faster (coordinator's number: 20 to 30 s,
was 45 to 75); the open points above stand as recommended (one strongroom guaranteed;
the camp richer). The winged demons' second pass (lane LOOK: a continuous ribcage, an evil
face, painted muscle; Yokehorn's small wings between the shoulder blades) waits for his
word on its last draft and is not merged.

The user's later answers (2026-12-01 night, 2026-12-02): the winged demons' second pass and
Yokehorn's wings accepted after three more steps (an evil face, painted muscle; the wings
small, between the shoulder blades, in red-brown leather with red veins) and merged (LOOK).
"The sacs should never give coins. They are a danger, not a reward. They should drop
nothing at all", and more sacs and a higher worm cap "a little": built by NEST (a sac and a
worm that rose from a sac pay nothing: no drop, coin bag, gear, XP, quest or achievement
credit, the risen worm by the coordinator's default; seven or eight sacs on a nest's rim,
up to nine vents, at most nine worms out; schema v15). The ripening span of 20 to 30 s
confirmed.

Open with the user: whether a group that ignores the sacs meets a real problem it can
recover from, or loses a player at once (the lane's model, `tools/r91_nest/fight.lua`,
shares the group's health and has no cover: with seven worms on one player he dies in about
half a minute even healed; a human test); the sac count and the cap are single constants.
Notes left: about two fifths of barricade camps in caverns crowded with ways lose banner
and fly; `R.RAIL_ARMS` is unread; `tools/r91_shape`'s probe counts only the old rail names;
gone risen places stay in the places' tables until a restart; a risen worm's target frame
still shows XP.

### After the user's re-test (2026-12-02)

He tested the fix round on a fresh world: "everything else fits", two findings and one
ruling, then his release ("after that everything can be squash committed to main and
pushed").

- **The Worm Nest's floor and the buried worm (lane VENT, review MERGE).** His words:
  the worms' head spikes stick out of the ground and the yellow-green blocks are still
  there; they should be ordinary blocks. A nest's vents write no vent stone any more
  (schema v16; the Sulphur Geysers keep theirs). What stuck out was the rim's seven
  lips as Round 90 designed them, not the crown: a Heel override (`W.lips` 0.16) lowers
  them, so at most three tips break the floor by 0.04 nodes and the buried worm is
  practically unseen at four nodes. That drops the coordinator's Round 90 default of
  the rim as a tell read by torchlight; one constant brings a faint ring back.
- **The winged demons' dead body (LOOK step 6, Astra, review MERGE).** His words: the
  Bankbreaker's and the Plumb Collector's body floats, resting on its wings; the wings
  may go into the floor. The `die` clip's end grounds the torso (1.53 and 1.79 nodes
  above the floor before, 0 now); the wings reach up to about 1.5 nodes below it.
- **The portal's condition (lane GATE, review MERGE).** His ruling: "Level 60 + Isquarre
  defeated once; that is better than 'the full quest line'." The gate reads the
  achievement counter `boss:rift` (every participant of the kill, per character); a
  turned-in quest still passes. No new saved key.

Gates on the merged branch (2026-12-02): the one full fixture run 431 passed, 0 failed;
`check_fresh_server.py`, `check_upgrade.py` (0.91.0 against origin/main) and a headless
boot pass. The user released the landing of Rounds 89.2, 90 and 91.

Left as notes: after an aborted wake a client that receives the rim later replays the
sink once (since Round 90; set the rest overrides again without interpolation);
`tools/r91_wire`'s "no sac on a vent stone" case is now always true for nests; on a
floor one node thick the dead demons' wingtips may show from below for the two-second
hold.

### Open with the user (defaults stand until his word)

- One strongroom guaranteed a layout: enough, or should the form be common again (then
  its counter rule must be relaxed)?
- The camp: which direction (more props and a clearer story of a routed party is the
  default; he has not said what is missing).
- The questions of the Human tests' list (14) and Round 90's stay open; he answered none
  yet beyond "Session 2 passes" and "the defaults can stay for now".

## Carry-overs

The open points with the user are the questions at the end of the
[Human tests](#human-tests-rounds-90-and-91); Round 90's carry-overs stand
([Round 90](round90-plan.md#carry-overs)). What follows is work left behind, with its
source.

- **For Round 92:** the demonic material joins Yokehorn's roll (the boss design §6.3); the
  Bone Bridge's stand for the Plumb Collector needs a generator lane if the user wants it
  (PLACES); the sound if the user picks one.
- **The lava** (LAVA and its review): after a crash with lava lying, a player who joins
  standing in it may take one or two ticks before his block's sweep (the active-block
  interval, 2 s); a block loaded but never activated keeps saved lava until it is; a pour
  on the rim's outer edge writes 1 cell.
- **The cast** (CAST and its reviews): an ordinary statue gallery's statues are brimstone
  pillars, so a Latchstone beside them can be told apart (only a cathedral's statues hide
  it); the charge's lane reads feet rows only (headroom, a human test); the Stillvoice's
  sleeve clips into a two-wide alcove's wall (MODEL's review, visual).
- **The hall** (HALL and its review): the beach of 5 of 40 layouts has only the lava's
  channel as its way in; the floor above the plateau keeps a hole of about 37 (the 3D reach
  rule).
- **The places** (PLACES and its reviews): whether the altar's node is registered never
  enters the layout's digest (a start without it writes air for good; always registered
  since the merge); the glow's "must stand" rules are the seed check's and the fixtures'
  `glow_check`, not a proof at load; a step's foot cell beside a short stair run is a
  theoretical exception to `way_round`; without a layout at a start no Ember row is
  registered (a `[GRUG-SEVERE]` start only); Sulphur-cured shows the tinted "poisoned"
  plate; the straight line from the path to the altar crosses three plateau glow cells (a
  human test).
- **The altar** (ALTAR's review): a hard kill between the engine's saves of mod storage and
  player data can still refund a reward already given (engine level); the warning lines
  reuse the shipped wind-up sound (against the sound gate: no new file).
- **Yokehorn** (BOSS and its reviews): not checked on the web client; his swings' damage on
  the tank and the healing it costs are not in the balance model; his walk over the
  terraces not studied; a heal in the same step can hide a landed swing's debt, another hit
  can make a dodged one count (an exact `register_on_player_hpchange` would fix both).
- **The mini-bosses** (MINIBOSS and its review): a Warden's half kill pays nothing and the
  survivor's reset restores its twin; one Warden unloaded mid-fight leaves the other's kill
  unpaid; the Plumb Collector may glide up to about 16 nodes off his islet (the leash brings
  him back); headroom reads one column; risen worms' places stay until a restart; the gust's
  4 nodes were not shown on a real client on the islet (0.62 at its edge).
- **The probe:** the dead caller's refusal and the fight warning were not proven in the
  engine; `ledger` not on a real layout (PROBE).
- **The whole-round review's notes:** `nether_kit.wanted` bypasses ALTAR's wrap of the
  reach (`nether_mobs.lua`; harmless while the 34-node proof holds); `boss_kit.lua`'s charge
  still pushes with `grug_core.push_player` where no `push` hook is given (the Expedition
  bosses); the debug hooks `yokehorn.set_pour` and `L.trace` are reachable by no player;
  Stone Ward does not act on Yokehorn's carries, as its text says.
- **The records:** AGENTS.md's terrain-damage guard names two recorded exceptions; the
  demonic lava's writer is a third, recorded only in
  [nether-demonic-lava.md](../technical/nether-demonic-lava.md) (a working rule: the
  coordinator's); code comments in `grug_mobs`, `grug_nether`, `grug_mapgen` and two tools
  still name the designs' old place in the coordinator's folder, now
  [round91-places-design.md](round91-places-design.md) and
  [round91-yokehorn-design.md](round91-yokehorn-design.md) (lane D changes no Lua).
