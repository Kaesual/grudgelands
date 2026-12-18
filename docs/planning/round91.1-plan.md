# Round 91.1 — Fixes after the Nether's release

**Planned 2026-12-16**; complete on the branch `round91.1`, awaiting the user's test and
release. Release 0.91.1, a **Nether reset** over
0.91.0 (the platform of Yokehorn's hall grows); everything else is compatible. A follow-up
round of Round 91: six reports from the user and the community, each checked read-only
against the code first (six Opus 5.5 audits, 2026-12-16; the coordinator read the cited
places itself). What the audits found is §3; what the user ruled is §2.

## 1. Lanes and waves

| Wave | Lane | Deliverable | Upgrade | Model |
|---|---|---|---|---|
| 0 | (coordinator) | The round branch `round91.1` from main with this plan. | — | — |
| 1 | TEXTS | The Nether portal's hint explains the story questline and names the character's next story quest and its giver; tall crops say how much room they need. | compatible | Opus |
| 1 | RIFT | The Rift Spawn's burst is a real burst; it gets loot of its own (the user picks from the lane's proposals). | compatible | Opus |
| 1 | BIRDS | Air fliers never spawn in or over liquid, never steer into it, get out if they are in it, and give up a target that dives. | compatible | Opus |
| 1 | CHEST | Locked chests inside an account claim belong to the account; a claim takes over the locked chests it is placed over. | compatible | Opus |
| 1 | YOKE-TUNE | Yokehorn's poured lava is smaller and shorter-lived, phase 3 marks at most three players, the altar stays reachable, lava gives no Debt. | compatible | Opus |
| 1, ending in 2 | YOKE-HALL | Yokehorn's platform grows from radius 13 to 16. | Nether reset | Opus |
| last | D | The round's records, the version and the upgrade declaration. | — | Opus |

Wave 1's lanes share no code file, so all six start together. YOKE-HALL works on the
Nether's generator alone at first (the hall, the proofs, the seed check: the round's
longest piece); its second part, everything outside the generator (`Y.BREACH_R`, the
live-cell cap, the fight's and the lava's fixtures, the flow shapes on the new plateau),
starts when YOKE-TUNE has merged and the round branch is merged into the lane. Every lane
gets an independent Opus review.

## 2. User rulings

Of 2026-12-16; the burst's targets (ruling 5), the takeover's reading (ruling 10) and
rulings 14 and 15 of 2026-12-17.

1. **The round is 91.1.** Opus 5.5 subagents audit, implement and review; the coordinator
   orchestrates.
2. **A Nether reset is no problem.** The Nether is in production (0.91.0 runs there).
3. **The portal's hint** takes the proposed wording (§3, TEXTS).
4. **A personal line** tells the player which story quest comes next and at which NPC,
   with the NPC's coordinates, as in the table of §3.
5. **The Rift Spawn's burst** must be clearly stronger: at least 70 % of the weakest
   health pool of a player of its level (Mage and Priest, class factor 0.80). Armour
   protects. The tier factor applies as for any damage: an elite's burst may kill a Mage
   without armour. **The burst hurts players only:** no other mob takes damage from it.
6. **The Rift Spawn's loot:** the lane proposes two or three items; the user picks.
7. **Sugar cane:** only the tooltip changes. A cane stopped by a ceiling stays unripe.
8. **Locked chests in an account claim belong to the account:** every member opens them
   and may dig them, nobody else, whoever placed them (a permitted stranger's chest
   too). Members are the characters of the account and faction that chose the account
   stone. Without fuel the chest stays locked and the members keep their access while
   the stone stands; once the stone is gone it answers only its placer again.
9. **A claim without fuel protects nothing,** as today (housing ruling 11).
10. **A locked chest nobody else can dig stays as it is,** empty ones too. One exception:
    a player who places a claim where a locked chest stands, empty or full, takes that
    chest over. No immediate check is needed: the takeover may happen at the first
    access attempt, by the former owner or the new one. The user confirmed the reading of
    §3 (CHEST): inside an active claim, a chest whose owner holds no permission there.
11. **Yokehorn:** the pour spreads 2 steps instead of 3 (5 across on flat ground), at most
    24 cells, and lives 8 s; phase 3 marks at most 3 players; the altar's cells stay free
    of lava; standing in lava gives no Debt; lava damage stays 20 % of the pool a second.
    The platform grows by **3**, not 5 (radius 13 to 16); the cavern may grow if needed.
12. **Birds:** as proposed (§3, BIRDS). A player who flees under water can no longer be
    reached: the bird takes its next valid target or resets.
13. **To BACKLOG, not into this round:** a locked chest's owner is a character name that a
    new character can reuse; item frames on a claim's edge; nothing is claimed below
    y = −100.
14. **Lanes run no more tests than strictly necessary.** Earlier rounds lost much CPU
    time to needless and repeated fixture runs in the lanes. The coordinator runs the
    fixtures once the subagents have delivered (§6). Each lane works in its own worktree.
15. **The round runs on this machine** (not the workstation; §7).

## 3. Shared conventions

Coordinator defaults unless marked as a ruling; the user may overrule each. Numbers are
first values for the user's test, not targets. Every finding below is a hypothesis the
lane re-checks at the base commit (round workflow §2 step 4).

**TEXTS, the portal.** The portal opens at level 60 with Isquarre the Tithe-Eater defeated
once (`grug_nether_portal/rules.lua` `M.gate`); its hint names no quest today. Isquarre
rises at the rift once a nearby player holds or has turned in the faction's finale quest
(`grug_mobs/rift_core.lua` `M.eligible`), never twice at once, five minutes after his
death, and not while a player stands on his spot. The hint's tail (ruling 3), on the
boss-only line and on the level-and-boss line:

> He appears at the rift only for players who have reached the finale of their faction's
> story questline, and then always, about five minutes after each defeat.

A fixture asserts today that the hint holds no "quest" (`tools/r90_entry`); it changes
with the text.

**TEXTS, the personal line** (ruling 4): a second feed notice when the portal refuses for
the boss. The story is the finale quest's chain of prerequisites (`accord_main_collector`,
`throng_main_finale`; a quest's `requires`); the line names the first quest of that chain,
in prerequisite order, the character has not turned in. A giver's place is its
settlement socket (`grug_quests/labels.lua` `giver_position`).

| The character | Line |
|---|---|
| may accept the next quest | Your next story quest: ‹title› – ‹NPC›, ‹settlement› (x, z). |
| has a story quest in the log | Continue your story quest: ‹title›. |
| is below the next quest's level | Your next story quest opens at level N: ‹title› – ‹NPC›, ‹settlement› (x, z). |
| holds the finale | no quest line; the hint's tail says the rest |

**TEXTS, tall crops** (ruling 7). Sugar cane is ripe only at four nodes; a ceiling holds
it at three for good, and digging an unripe crop returns one seed (`grug_farming/init.lua`
`dig_crop`, `transition_crop`). Corn and bamboo need three nodes the same way. The seed's
tooltip gains the room the crop needs, read from its profile's heights; `farming.md` gets
the sentence.

**RIFT.** The burst is one melee swing today (`rift_spawn.lua` `burst_due` punches with
`self.damage`): about 5.5 % of a same-level pool. New (ruling 5): a normal Rift Spawn's
burst costs a player without armour 0.70 × 0.80 × P(L) health, L the Rift Spawn's level
and P the class-neutral pool (`grug_core.base_pool`): 1,156 at 52, 1,510 at 60. A rare's
is 1.4 times that, an elite's 1.8 (`levels.lua`). It goes the way a boss's skill hit goes
(a share of the pool, then dodge, armour and absorbs). It hurts players only (ruling 5):
mobs and NPCs in the radius, which take one swing today, take nothing. Radius, fuse and
the fuse's reset stay. The Rift Spawn drops
Slime Gel at every level from a static row of Round 9 and has no band table
(`data/drops.json`); a Rift Spawn that bursts drops nothing and gives no experience,
which stays.

**BIRDS.** A flier in liquid looks for air only one node away, then sinks at 5 nodes a
second in its standing clip (`mobs/api.lua` `attempt_flight_correction`, the flop), while
our drift pushes it up (`grug_mobs/flight.lua`): the bob players see. Spawning refuses
only walkable nodes (`can_spawn`, the spawn ABM's height loop), so a liquid cell passes.
How a bird enters water in flight is inferred, not reproduced. The fix lives in the
shared flight code so every air flier has it:

- never spawn with the body in liquid or directly over it;
- a flier that is descending with liquid below or ahead stops descending, in an attack
  and on the run too;
- a submerged flier rises straight to the nearest air (searching up to about 32 nodes, at
  about 3 nodes a second) and is removed when it finds none or stays under for about 10 s;
- a target whose head is under water for about 2 s is given up: the next valid target of
  the threat list, else the reset mobs already have (`grug_mobs.leash_reset`). A swimmer
  at the surface stays a target. Dragons and other bosses keep their own rules.

**CHEST.** No way was found for a stranger to take from a chest inside a fuelled claim:
every node's right-click, form and three inventory callbacks carry the claim's guard
(`grug_housing/interaction.lua`). The likely sources of the reports are by design: a
claim without fuel or a draft, a chest outside the stone's map chunk, below y = −100, or
a player with "interact". A locked chest answers only the character that placed it
(`default/functions.lua` `can_interact_with_node`, `default/containers.lua` `owner_only`),
inside a claim or not, and only that character digs it, empty.

- **Account claims** (ruling 8): while an activated account claim's stone stands, fuelled
  or empty, a locked chest in its chunk answers its members and nobody else, for
  opening, taking, sorting, the label, the upgrade and digging. Nothing is stored for
  it: the claim and the membership are read at the access, so no saved state changes and
  the chest answers its placer again when the stone is gone.
- **The takeover** (ruling 10, the reading the user confirmed):
  inside an **active** personal claim, a locked chest whose owner holds no permission in
  that claim becomes the claim owner's at the owner's first access (the chest's owner
  field is rewritten). A chest of a player with "interact" or "everything" stays theirs,
  as today; if that permission is taken away, the chest falls to the claim's owner the
  same way. A draft or an empty claim takes nothing over. What follows from the ruling:
  a locked chest in the open world is safe until somebody claims its chunk, and a home
  whose fuel ran out and whose stone was dug loses its locked chests to the next claim.

**YOKE-TUNE** (ruling 11). The pour's flow uses the shared lava numbers today
(`grug_nether/demonic_lava.lua`: 3 level steps, 48 cells, 12 s): 25 cells on flat ground,
32 to 36 on the middle ring, and a pool outlives phase 3's 12 s between pours, so with
five players about a third of the 528 standing cells is lava for good. New, as the
pour's own numbers in `yokehorn_rules.lua`: 2 level steps (13 cells, 5 across, on flat
ground), 24 cells, 8 s. Phase 3 marks at most 3 players. No pour, furrow or dive flood
writes a cell within the payment radius of the altar; the enrage still takes everything.
`Y.DEBT_LAVA` is 0. The furrow, the floods, the shares, his health and the 20 % a second
stay.

**YOKE-HALL** (ruling 11). `N.HALL.R` 13 to 16, each terrace one node wider (`MIDDLE` 9.5
to 11.5, `CROWN` 5.5 to 6.5): about 800 standing cells instead of 528. Everything
measured from the plateau follows (the lake and its rough edge, the ledges' radii, the
landing, the column, the path's and the corridor's ends, the altar's place on the outer
ring, the floor's glow cells, the beach clip, `Y.BREACH_R`); the cavern grows as far as
the generator's proofs need. The live-cell cap (`L.MAX_LIVE` 900) is measured against
the enrage on the new plateau and raised only as far as needed.

## 4. Lane goals

**TEXTS.** The two hint lines with the tail; the personal line as a pure function of the
character's quest state, proven for both factions over the whole chain (every position,
the Throng's two-prerequisite step, a character below level 42, the finale held or turned
in); the tall crops' tooltip line and the sentence in `farming.md`. The story's design
file gets the hint's rule in place.

**RIFT.** The burst's amount and its way through the hit path, proven with a fixture: an
unarmoured same-level Mage loses 70 % to a normal Rift Spawn, armour lowers it, the rare
and the elite scale, a mob or an NPC in the radius takes nothing, one burst hits a player
once. **First report, before the loot is built:** two or three proposals for the Rift
Spawn's loot from items the game has, each with its reason, its price and what else
drops it; the coordinator takes them to the user. Then the band rows with the picked
item, the trader drop audit and the design table.

**BIRDS.** The four properties of §3 in the shared flight code and the spawn check, with
a fixture that loads the real `flight.lua`: no spawn into or over liquid by any spawn
path, no descent into liquid in any state, the way out from several depths, the removal,
the diving target (the next target taken, the reset, the swimmer at the surface kept),
and that table-form fliers (`fly_in = {"air"}`) are covered. The flight document's
missing fixture reference and the eagle's header comment are corrected. Before and after
numbers for the per-step cost on a flock.

**CHEST.** Both rules of §3 at the one place every locked-chest check asks, with a
fixture: a member, a non-member character of the same account, a permitted stranger and
a stranger against a chest placed by each of them, in a fuelled and an empty account
claim and after the stone is gone; the takeover in a personal claim in each state
(draft, active, empty), with and without the old owner's permission. `housing.md` and
the inventory design's container rules change in place.

**YOKE-TUNE.** The numbers of §3, the altar's kept cells and the phase-3 marks, with the
fight's and the lava's fixtures brought along; the flow shapes' table in the lava
document measured anew; the balance model rerun and reported.

**YOKE-HALL.** The hall at radius 16 on every seed of the Nether's seed check, the
proofs green, every cell of the plateau lit as before, the altar and the breach point in
place, the enrage complete under the cell cap; the fight's, the altar's and the hall's
fixtures and the stand-in arena brought along; the generator document and world.md §10
changed in place. A cavern that cannot take the hall on some seed, or a generator cost
that grows noticeably, goes to the user with options.

**D.** CHANGELOG (0.91.1), `game.conf`'s version and `tools/web_data/upgrade.json`
(0.91.1 in `nether_reset`), this plan's Completion and Carry-overs, Round 91's STATUS row
widened (0.91.0–0.91.1) and its production line (0.91.0, the user, 2026-12-16), the
three BACKLOG notes of ruling 13.

## 5. Rules

- Only YOKE-HALL changes world generation, only in the Nether's generator. No lane
  changes another mob, another boss, a quest's data, a price or a claim's rules beyond §3.
- Terrain is never damaged: demonic lava is written only into air inside the arena's box
  and returns to air. Particles stay in the hundreds. No new sound.
- No reference to another game anywhere. The word is Expedition.
- A decision reserved for the user or a design made clearly more complex ends in the
  report's `## Blockers / questions`.

### 5.1 The upgrade classification expected

- **YOKE-HALL:** a **Nether reset** (what the Nether's generator writes changes; upgrade
  contract §6). No new Nether-bound state is expected.
- **CHEST:** compatible. The account rule stores nothing; the takeover rewrites a chest's
  existing owner field in its existing format.
- **TEXTS, RIFT, BIRDS, YOKE-TUNE:** compatible (texts, numbers, unsaved runtime state, a
  drop table).
- No map reset, migration or new server is expected; one is reported before it is built.

## 6. Verification

Ruling 14 narrows the round workflow's fixture rule for this round: who runs what.

- **A lane** runs `tools/check_lua.sh` on the Lua files it changed and its own new
  fixture, `tools/r911_<lane>/portable_test.lua`, while it builds it. Nothing else: no
  existing fixture, no engine boot, no wider selection. Its report names the existing
  fixtures that test the behaviour it changed (found by grep, each with the reason) and
  the ones it had to change.
- **YOKE-HALL** alone runs more, because it is its work: the Nether generator's proofs
  and the Nether's seed check, each after a projection, through the queue, as few times
  as the hall's fit needs. The seed fleet is not owed while nothing outside the Nether's
  generator changes in `mods/MAPGEN`.
- **A reviewer** runs nothing. It reads the lane's and the coordinator's receipts and
  names a fixture only for a concrete doubt; the coordinator runs it.
- **The coordinator** runs, once per lane after its report and before its review, the
  lane's own fixture and the selection the report names; after a fix round only what the
  fix touches. It boots the round branch once after wave 1's merges and once at the end.
  Round end, on the round branch: the gates of the round workflow §3 with the full
  fixture run once (the round spans several areas and the generator), the whole-round
  review, then the sync for the user's test.
- **Before the start,** on main: the full fixture run once and one boot, as this
  machine's baseline (another architecture than the workstation's; a fixture with pinned
  digests that differs here is known before the round, not at its end).
- Every launch prompt carries the workflow's launch sentence verbatim and, after it:
  "This round (user, 2026-12-17): run only `check_lua.sh` and your own new fixture; name
  in your report the existing fixtures that test what you changed. The coordinator runs
  them, and every boot."
- **Human tests offered:** Yokehorn with a full group (is the pour's pool readable and
  small enough, is the altar reachable in every phase, does phase 3 leave room); a coast
  and a lake at day with gulls and crows, and a dive away from an attacking bird; a Rift
  Spawn's burst with and without armour; a locked chest with two characters of one
  account and with a stranger; the portal's two lines with a character in mid-story.

## 7. Orchestration and open points

- **Start state.** main `75a41d4e` (0.91.0); the round branch `round91.1` exists locally
  with this plan.
- **This machine is not the workstation** (ruling 15): four cores, aarch64. Set up on
  2026-12-17: `luajit`, `luanti`, ripgrep, a C compiler and the OpenSSL and zlib
  development links (the tools' checksums and compression load them), the Luanti Flatpak
  (the headless launcher starts it), the Luanti reference submodule, a fresh
  orchestration folder with the queue template under `r45/`. `tools/bin` is built by
  `tools/build_lua51.sh` before the start.
- **Process budget.** The one shared Lua queue; at most 4 Lua processes on this
  four-core machine.
- **Private folder:** `~/projects/grudgelands-orchestration/r911/`; worktrees
  `.claude/worktrees/r911-<lane>`, branches `r911-<lane>`, tools `tools/r911_<lane>/`.
- **Shared files and merge order.** TEXTS owns `grug_nether_portal`, the next-story-quest
  helper in `grug_quests` and `grug_farming/tooltips.lua`; RIFT owns `rift_spawn.lua` and
  the Rift Spawn's rows in `data/drops.json`; BIRDS owns `flight.lua`, the flight wrapper
  in `grug_mobs/init.lua`, its patches in `mobs/api.lua` and the target rule in
  `aggro.lua`; CHEST owns `default/chests.lua`, `containers.lua`, the ownership check in
  `default/functions.lua` and what it needs from `grug_housing`; YOKE-TUNE owns
  `yokehorn_rules.lua`, `yokehorn.lua`, `demonic_lava.lua`; YOKE-HALL owns the Nether's
  generator files from the start and takes those three over after YOKE-TUNE's merge. Shared by section:
  `biomes_mobs.md` and the mobs module guide (RIFT, BIRDS). Order: TEXTS, RIFT, BIRDS,
  CHEST, YOKE-TUNE, YOKE-HALL, D.
- **Compaction checkpoints:** before the start; after wave 1's merges; after YOKE-HALL;
  after D and the round-end run.
- **Decided during the round:** the user's pick of the Rift Spawn's loot; the numbers of
  §3 after the user's test.

## Completion (2026-12-17)

**The lanes:** six code lanes (Opus 5.5: TEXTS, RIFT, BIRDS, CHEST, YOKE-TUNE, YOKE-HALL)
and lane D, each code lane independently reviewed (Opus 5.5). Merge order into
`round91.1`: the plan (f4d64996), YOKE-TUNE (6bd97263), RIFT step 1 with 1b (7238213d),
CHEST (b24b47d2), TEXTS (2f2a8e79), RIFT step 2 (725193e9), BIRDS (45ce5a5d), RIFT's final
chances (11c624cb), YOKE-HALL (67fbdf13), then lane D. YOKE-TUNE merged first, not fifth
as §7 planned: it shared no file with the other wave-1 lanes but the append-only
`tools/README.md`, and YOKE-HALL's second part waited for it. Evidence: the lane folders
`tools/r911_texts`, `r911_rift`, `r911_birds`, `r911_chest`, `r911_yoke_tune`,
`r911_yoke_hall`; reports, reviews, the coordinator's log and the fixture receipts in the
coordinator's round folder (`r911/`).

**Upgrade:** **Nether reset** (YOKE-HALL: what the Nether's generator writes changed,
`N.SCHEMA` v16 → v17). Every other lane is compatible: texts, numbers, unsaved runtime
state, static drop rows; CHEST's takeover rewrites a locked chest's existing node meta
`owner` in its existing format (a character name) and its `infotext`; the account rule
stores nothing. No new saved key: BIRDS keeps its new keys in the unsaved `self.temp`
(`grug_liquid_top`, `grug_rise`, `grug_dive`, `grug_dive_acc`); TEXTS reads `grug_quests`'
state only through `quest_held`. `tools/web_data/upgrade.json`: version 0.91.1,
`nether_reset` `["0.90.0", "0.91.0", "0.91.1"]`; `map_reset`, `migrate`, `new_server` and
the bound unchanged. It is the first Nether reset of a realm whose Nether is played
(production runs 0.91.0, the user, 2026-12-16): characters standing in the band are moved
home and the Nether-bound state of the [upgrade contract](../technical/upgrade-contract.md)
§6.2 and §6.3 is cleared. `python3 tools/check_upgrade.py` passes against `origin/main`
(0.91.0); the full-preparation files are unchanged, so no `grug_prepare_full_world` line.

### What shipped

The state of the code is described in [world.md §10](../design/world.md#10-the-nether)
(the portal's lines, the hall), [farming.md](../design/farming.md) (tall crops),
[biomes_mobs.md](../design/biomes_mobs.md) (the Rift Spawn, the fliers),
[housing.md](../design/housing.md) §6.3 (locked chests),
[the generator](../technical/nether-generator.md),
[nether-yokehorn.md](../technical/nether-yokehorn.md),
[nether-demonic-lava.md](../technical/nether-demonic-lava.md) and
[nether-altar.md](../technical/nether-altar.md).

- **TEXTS** (`grug_nether_portal`, new `grug_quests/story.lua`, `grug_core/feed.lua`,
  `grug_farming/tooltips.lua`): the portal's refusal comes as up to three feed lines under
  their own keys, each living 15 s (`NOTICE_LIFE`; the feed's default 2.5 s): the
  requirement as before, the ruling's tail where Isquarre is missing, and the personal
  line of ruling 4 (`grug_quests.story`, a pure function of the quest state: "Your next
  story quest: …", "Continue your story quest: …", "… opens at level N: …", nothing once
  the finale is held). The level-only refusal also lives 15 s. N is the next quest's own
  acceptance level (its level − 2): 40 for each story's first quest. The Accord's chain
  has 16 quests, the Throng's 13; the Throng's two-prerequisite step is linear in the shipped data
  (`kz_front_04` itself requires `bw_front_ashveil_04`), and the fixture proves the other
  order on a copy. Tall crops' seeds: "Grows N blocks tall: needs that much room above the
  soil to ripen." (sugar cane 4, corn and bamboo 3, from the profiles' `heights`).
  `r911_texts` 242 checks (it runs the real `feed.lua` with a fake HUD and clock);
  `r90_entry` edited (223 checks).
- **RIFT** (`rift_spawn.lua`, `levels.lua`, `death_messages.lua`): the burst hits each
  player in its radius once, `floor(0.56 × base_pool(L) × tier factor + 0.5)` at the Rift
  Spawn's level L: 1,156 at 52 and 1,510 at 60, 70.0 % of an unarmoured Mage's pool
  (1,652 and 2,157); a rare 1.4 times, an elite 1.8 (2,718 at 60, which kills an
  unarmoured Mage). Armour at L through `grug_core.apply_player_armor`, then the central
  modifier's dodge and absorb (`ARMOR_APPLIED_CUSTOM_TYPE`, no puncher: no pressure fit,
  no second armour pass); an immortal player is left alone. Mobs and NPCs take nothing.
  The death line names the Rift Spawn (`reason.grug_actor`). The loot: two static rows,
  Abyssal Crystal 1 in 2 and Rough Diamond 1 in 10, independent rolls; the Slime Gel row
  is gone; `drops.json` untouched (no band table); the coin bag as before. Value per kill
  60c (40c from the diamond, 20c from the crystal) against about 250c for the band's other
  families. `r911_rift` 54 checks (real `combat.lua`, `levels.lua`, `rift_spawn.lua`, the
  real price rules and source index).
- **BIRDS** (`flight.lua`, `aggro.lua` `give_up_diver`, `init.lua`, `eagle.lua`'s header):
  for every air flier (both `fly_in` forms; bosses, kings and `_grug_no_leash` excluded)
  a liquid probe on the drift's 0.75 s clock; no descent closer than one node over a
  liquid in any state (and the column ahead while descending); a submerged flier rises
  straight up at 3 nodes a second after one search of 32 nodes and is removed without air
  or after 10 s; a target whose head is under a liquid for 2 s is given up (the next
  threat target, else `give_up_target`); `on_flop` hovers; a stunned air flier stops
  every descent (`grug_mobs.stun` asks `stun_vertical`); spawning refuses a body in or
  right over a liquid through a `mobs:can_spawn` wrapper and `spawn_abm_check`. Node
  reads per bird and second (16 birds, 60 s): free flight 4.51 → 5.80, an attack over
  water 0 → 6.79, fleeing over water 0 → 4.94. `r911_birds` 72 checks; `r892_cc`'s stub
  edited. "Liquid" is any liquid, lava too.
- **CHEST** (`default/containers.lua` `locked_access`, `default/chests.lua`,
  `grug_housing.locked_chest_rule`): one ownership question for every access to a locked
  chest (right-click, the three inventory callbacks, digging, Sort, the label, the
  upgrade). An activated account claim, fuelled or empty: its members and nobody else; a
  draft decides nothing; after the stone is gone the placer again. An active personal
  claim: a chest whose owner holds no permission there is the claim owner's, rewritten at
  the claim owner's first access (owner, infotext, one action log line). Elsewhere the
  rule of before. `r911_chest` 1,139 checks (a mutation without the rule fails 179);
  `r67_containers` edited (266 checks). `housing.md` §6.3, `inventory_equipment.md`,
  VENDOR.md.
- **YOKE-TUNE** (`yokehorn_rules.lua`, `yokehorn.lua`, `demonic_lava.lua`): the pour's own
  flow, 2 level steps, at most 24 cells, 8 s (13 cells, 5 across, on flat ground; the
  shared 3/48/12 stay for other callers, `L.flow`'s new optional arguments); phase 3 marks
  at most 3 (`POUR_MARKS` {2, 3, 3}); `Y.altar_keep`: no pour, furrow or dive flood writes
  a column within `PAY_RADIUS` 2 of the altar's node (13 columns), the foreclosure does;
  `DEBT_LAVA` 0, the 20 % a second unchanged. The balance model is unchanged (4 players
  5:36 with windows, 6:16 without; 8 players 2:58 and 3:11). `r911_yoke_tune` 73 checks;
  `r91_boss` edited.
- **YOKE-HALL** (`nether/layout.lua`, `raster.lua`, `main.lua`; `yokehorn_rules.lua`,
  `demonic_lava.lua`, `nether_altar.lua`'s comment): the plateau at radius 16 (middle
  ring 11.5, crown 6.5): 796 standing cells instead of 528 (rim 375, middle 284, crown
  137; 886 with its shelves, landing and the altar's top instead of 618), the altar at u
  14 on the rim, everything measured from the plateau derived from `HALL_R`; 17 glowing
  floor nodes instead of 13 (every plateau cell at light 3 or more; the mean slightly
  dimmer); the corridor's widening toward the pool (the sight lines from the beach);
  `Y.BREACH_IN` 1.5 (the breach point 14.5 from the centre, on the rim at any radius);
  `L.MAX_LIVE` 900 → 1,050 (the exact bound 1,026). A pour's 13 cells are 1.6 % of the
  plateau (2.5 % before), phase 3's worst case of three full pools 9.0 % (13.6 %). The
  seed check: 40 of 40 layouts built (38 at the first attempt), proofs median 14.1 s
  (worst 27.6), payload 1.135 MB, 0 blocked sight lines; on 12345/0 the proofs 15.2 →
  13.6 s and the payload 1.155 → 1.169 MB, no noticeable generator cost. The signed zero
  (below) fixed. Fixtures brought along: `r90_gen` (pin per architecture), `r91_hall`,
  `r91_places`, `r91_shape`, `r91_boss`, `r91_altar`, `r91_lava` with its stand-in arena,
  `r911_yoke_tune`, `r91_test`'s probe, `r90_size`.

**Reviews** (every lane MERGE, no Critical, High or Medium finding):

- TEXTS: MERGE; fix ordered before the merge (Fix 1: the feed's `life`, three lines,
  15 s), delta review MERGE, then one fixture case running the real `feed.lua`.
- RIFT: step 1 MERGE; step 1b ordered before the merge (the death line, the immortal
  check), delta review MERGE; step 2 (the drop rows) delta review MERGE; the final chances
  merged after the coordinator's run (two numbers, the fixture and the design table).
- BIRDS: MERGE, the lane's five questions all kept; two text fixes before the merge.
- CHEST: MERGE; Fix 2 before the merge (`r67_containers`' Enter check, the VENDOR wording,
  `housing.md`'s timing sentence; no logic).
- YOKE-TUNE: MERGE, unchanged.
- YOKE-HALL: one review of parts 1, 2 and the signed-zero fix, MERGE; four small fixes
  before the merge (`r91_boss`' yoke case on the rim, `r90_gen`'s message without a pin
  line, the generator document's lake, `mirror()` through `nz`).

### The user's choices during the round

- **The Rift Spawn's loot** (ruling 6, 2026-12-17): proposals 1 and 2 combined, Abyssal
  Crystal and Rough Diamond. First with both chances halved (1 in 4, 1 in 20; built and
  merged), then, after the lane's value table, **not halved: Abyssal Crystal 1 in 2,
  Rough Diamond 1 in 10**; a kill worth about a quarter of the band's other creatures is
  accepted for now.
- **No compaction checkpoint** after wave 1's merges (2026-12-17): the round went on.

### The coordinator's decisions (open to the user's word)

- **The portal's lines:** the feed gained an optional `life` argument
  (`grug_core.feed(player, kind, text, key, life)`), and the hint was split into the
  requirement, the tail and the story line, each 15 s (TEXTS' review: one unwrapped line
  of about 230 characters for 2.5 s could not be read).
- **The burst's death line:** an optional actor field (`reason.grug_actor`) in
  `death_messages.lua`, and an early return for an immortal player (RIFT's review).
- **The Slime Gel row is gone** (the user did not object); **static drop rows** in
  `rift_spawn.lua` instead of a band table in `drops.json`, as its peers of the deep carry
  theirs.
- **17 glowing floor nodes** on the plateau (13 left 56 cells under light 3 at radius 16)
  and **the corridor's widening** toward the pool (two sight lines from the beach to the
  far rim hit the wall on 12345/0 without it).
- **The output pin per architecture** (`tools/r90_gen/output_pin.txt`, one line per
  `jit.arch`), with no hunt for the x86_64/arm64 difference beyond a bounded look.
- **YOKE-TUNE merged ahead of the plan's order** (above).
- **Accepted as the lanes and reviews recommended:** RIFT's helper
  `grug_mobs.tier_damage_factor`; BIRDS' five questions (a stunned air flier stops every
  descent; the spawn test as a wrapper; packs left out of the diver rule; `give_up_target`
  when no next target; any liquid, lava too); CHEST's side effect that Sort, the label and
  the upgrade follow the same question as opening (so `protection_bypass` and an ownerless
  chest allow them); YOKE-TUNE's fourth optional flow argument `keep`.

### Deviations from the plan

- **BIRDS:** no patch in `mobs/api.lua` (no VENDOR entry); a `mobs:can_spawn` wrapper and
  the flier's `on_flop` instead. `grug_mobs.stun` in `init.lua` changed, outside the
  lane's listed lines.
- **TEXTS:** `grug_core/feed.lua` (the fix above) and `grug_nether_portal/mod.conf`
  (`grug_factions` in its depends, already loaded through `grug_quests`). The plan's §3
  sentence "a ceiling holds it at three for good" is wrong: blocked growth retries on the
  root's timer and goes on once the ceiling is gone, as `farming.md` says; ruling 7 is
  unaffected.
- **RIFT:** the helper in `levels.lua`, the actor field in `death_messages.lua`; the loot
  as static rows, not band rows (§4).
- **YOKE-HALL:** the beach side moved out with the plateau (`PATH_FROM`, `BEACH_U`,
  `RETURN_U`, `SHELF_U`: the beach's clip at REACH + R would otherwise have left rock
  between the beach and the path); `main.lua`'s layout digest prints a zero as "0"; the
  signed-zero fix in `layout.lua` and `raster.lua`.
- **YOKE-TUNE:** `L.flow`'s fourth optional argument `keep` beyond the three planned.

### The machine and the signed zero

The round ran on an aarch64 machine with four cores, not the workstation (ruling 15). The
baseline full fixture run on main before the start (`r911/runs/baseline_full.txt`) passed
430 of 431 in 14 min 18 s wall clock (43 min CPU) with six lanes working beside it. The
one failure was `r90_gen` section 7: this machine built another level for seed 12345/0
than the pin written on x86_64. Two builds of 12345/0 in two processes on this machine
then differed in one place, a facing written "-0" or "0" (LuaJIT's arm64 dual-number
mode, interpreter against compiled code). The negative zero came from `layout.lua`
`place_dir` and the altar's facing, and it was a real defect: a place's decor and the
altar's node look up their `param2` by a text key, and a "-0" key missed its table and fell
to `param2` 0, so they faced the wrong way (sometimes on arm64, always on x86_64); the
layout's digest could also report a false `nether:changed`. YOKE-HALL normalises at the
source (`nz()`), and every digest serialiser writes a zero as "0". The pin file now holds
one line per architecture; only the arm64 line exists (`SCHEMA grug_nether_layout_v17
NODES 1512073713 PLACEMENTS 2127371603`, the same in three separate processes). The lane's
other lead (a fused multiply-add in `raster.lua`'s `hash`) was dropped by the coordinator:
`jit.status` shows no FMA here and compiled code equals interpreted code. Whether the
signed zero was the whole difference is open (carry-overs).

### Verification as run

Per ruling 14 the lanes ran only `tools/check_lua.sh` on their changed files, their own
new fixture and the cheap Python checks; YOKE-HALL also ran the generator's proofs and the
seed check through the queue. The reviewers ran no fixture (YOKE-HALL's reviewer ran a
scratch script on `layout.lua` and `check_upgrade.py`). The coordinator ran, once per
lane delivery and fix, the lane's fixture and the selection its report named (receipts in
`r911/runs/`): TEXTS 4, 6 and 2 fixtures; RIFT 5, 7, 7 and 3, with `validate.py --game` (0
errors) and `income.py --check` (pass) after each drop change; BIRDS 4, then the 50 other
fixtures that load `aggro.lua`, `flight.lua` or `grug_mobs/init.lua`; CHEST 8 (one failure
in the lane's own edit of `r67_containers`, fixed in the fixture), then 2 and 2;
YOKE-TUNE 5; YOKE-HALL the generator's five on part 1 (void after the signed-zero fix),
the fight's six and the generator's six on the final lane, the fight's six again after the
review fixes; all passed but the noted ones. Boots: the baseline boot of main and the boot
of `round91.1` after wave 1's merges (45ce5a5d) passed (`baseline_boot.txt`,
`wave1_boot.txt`). The round-end full run started on 67fbdf13, before lane D
(`roundend_full.txt`).

**Round-end gates** (2026-12-17, on `round91.1`; receipts `roundend_full.txt` and
`roundend_gates.txt`): the full fixture run once with all six code lanes merged
(67fbdf13): 437 passed, 0 failed, 14 min 53 s. After lane D's merge (a8b5cfed): the ten
fixtures that read the records or the version (`r31_c`, `r37_dc`, `r41_up`, `r43_gs`,
`r90_reset`, `r911_birds`, `r911_chest`, `r911_rift`, `r911_texts`, `web_data`) passed;
`check_fresh_server.py`, `check_upgrade.py` (declaration 0.91.1), `validate.py --game` (0
errors, 18 warnings), `income.py --check`, `building_templates/check.py` (286 templates, 0
errors, 61 warnings), `gen_bat_ride_mesh.py --check` and `check_lua.sh` on every changed
Lua file of our own mods and tools pass; the smoke boot passes. The whole-round review
(Opus, against main): MERGE, four Low findings, all in the records, fixed but for the
BACKLOG item on `sites.sh`, which waits for the user's answer. No seed fleet: nothing
outside the Nether's generator changed in `mods/MAPGEN` (the Nether's own seed check ran
in YOKE-HALL, 40 of 40 layouts). Before the round, on the unchanged tree: the baseline
above (430 of 431, the pin) and one boot, passed; after wave 1's merges one boot of the
round branch, passed.

The demonic lava's engine probe (`tools/r91_lava/run.sh`, once on a8b5cfed, because
YOKE-HALL changed its stand-in arena and the live-cell cap; receipts
`roundend_lava_probe*.txt`): both boots passed with no FAIL line (12 and 5 checks); the
writer at the cap holds 1,050 live cells of the 1,161 scheduled at once.

### Lane D

The version (`game.conf`, the declaration), the upgrade contract's pointer and its
history (0.91.1), CHANGELOG, this Completion and the Carry-overs, STATUS, BACKLOG (the
three notes of ruling 13 and the still wanted carry-overs), and on the coordinator's word
the plateau's glow in `nether-altar.md` (seventeen nodes, the radius-13 measurement
marked). README's current state is
unchanged: 0.91.1 changes nothing a visitor reads there. Ran `check_upgrade.py` and
`check_fresh_server.py`.

### Human tests

One list for the user's test; each in his own client.

1. **Yokehorn with a full group** (five): is a pour's pool readable and small enough, does
   phase 3 leave room, is the altar reachable in every phase (also during a dive's flood),
   does the foreclosure at 9:00 still cover it, does the breach come up on the rim's outer
   part. On the way in: is the larger plateau readable from the beach, is the far rim
   visible, are the four extra glowing floor nodes acceptable (they burn).
2. **A coast and a lake by day** with gulls and crows: no bird bobs or sinks over water; a
   crow attacking near water stops a node above the surface; dive and stay under for two
   seconds or more: the bird turns to a group member or flies off healed; a stunned bird
   over water hangs in place; a bat or wisp over a swimmer resting at the surface (it
   hovers just out of reach); a riftwing or an Ember Wisp over a deep lava lake below
   −1000 stops a node above the lava.
3. **A Rift Spawn's burst** at level 52 to 60 with a Mage: about 70 % of health without
   armour, clearly less in armour; a creature beside you keeps its health; a death from
   an elite's burst names the Rift Spawn.
4. **Locked chests:** two characters of one account that chose the account stone and a
   stranger: each places a locked chest in the fuelled claim, both members open and dig
   every one, the stranger none; the same without fuel; pick the stone up: each chest
   answers its placer. A personal claim: a friend without a permission places a chest
   during the draft; after activation the friend is refused and the owner's first
   right-click shows "owned by" the owner; and once with the claim's fuel run out before
   the owner's first access (the friend's chest then answers the friend again).
5. **The portal's lines** with a level 60 character without Isquarre's kill in mid-story
   and one of level 50: three lines (two for the level-only refusal), readable for 15 s,
   on desktop with a narrow window and on the web client (the tail is about 150
   characters on one unwrapped line).

## Carry-overs

What the round leaves behind, with its source. Round 91's carry-overs stand
([Round 91](round91-plan.md#carry-overs)).

- **The pin on x86_64** (YOKE-HALL, the coordinator): `tools/r90_gen/output_pin.txt` holds
  only the arm64 line; the x86_64 line is to be written on the workstation (`r90_gen`
  section 7 says how), and then it shows whether both architectures build the same level.
  The signed zero may have been the whole difference; `math.sin`, `cos` and `atan2` at
  half-way points remain a possible one (YOKE-HALL's review), the fused multiply-add lead
  a weaker one.
- **The Rift Spawn's loot value** (RIFT, the user): 60c a kill against about 250c for the
  band's other families, accepted for now; to look at after the user's test.
- **The portal's tail** (TEXTS' delta review): about 150 characters on one unwrapped feed
  line; a wrap in the feed would fix it for every long line.
- **The death line's actor and the immortal check** (RIFT): the Expedition traps and
  Yokehorn hurt without a puncher too, so their deaths print the fallback line, and they
  run the modifier on an immortal player (dodge text, absorb spent, armour wear); both
  could take `grug_actor` and the early return.
- **The burst** (RIFT and its review): no knockback any more (it was a punch); the
  `grug_mob_damage_scale` setting no longer affects it; a truce's bystanders are still hit.
- **The fliers** (BIRDS and its review): a reach-2 flier (bats, the riftwing, wisps, the
  glowwing) hovers just out of reach over a swimmer resting at the surface (not a
  regression); while a taunt's forced window runs, a diver's give-up resets the bird
  although other threat is left; a bird in another non-air invisible node hovers in state
  "flop"; the rise counts unloaded nodes as no air and searches the column only, so a
  flier under an overhang or below a waterfall deeper than 32 is removed; an Expedition
  pack respawns a removed member beside the nearest player; a submerged player can still be
  picked by sight, then is dropped after 2 s; list-form fliers still get no near-ground
  drift.
- **Locked chests** (CHEST and its review): an open form keeps showing a chest's contents
  after access is lost (its actions are refused); the hover text in an account claim names
  the placer, not the home; an account claim without members locks its chests for
  everybody but `protection_bypass` until the stone is gone; a former owner gets no notice
  of a takeover; the takeover lapses when the claim stops being active before the claim
  owner's first access; `key_lock_secret` survives a takeover (no key item exists in the
  game).
- **Yokehorn** (YOKE-TUNE and its review): a marked player standing in the altar's kept
  columns pours no lava (his splash still hits); the payment tests the exact position
  within 2 of the node while the lava reads the rounded column, so a player at (1.6, 1.2)
  pays from a column that is not kept; `nether-yokehorn.md`'s timings were measured at
  radius 13.
- **The records:** `docs/planning/round28/items/existing.json` (an engine dump) still
  lists the Rift Spawn's Slime Gel row (regenerate with `dump_items.sh`).
- **Fixtures' notes:** `r911_texts` builds the quest definitions from the JSON by hand,
  not through `loader.lua`; `r911_yoke_tune` imports the boss fixture's locals by name;
  `r91_lava`'s probe comment "the stand spans 30 blocks" is not re-counted.
- **Ruling 13, to BACKLOG:** a locked chest's owner is a character name that a new
  character of that name inherits; item frames on a claim's edge; nothing is claimed
  below y −100.
