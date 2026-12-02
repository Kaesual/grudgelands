# Round 89.2 — The Expedition bosses reworked

**Built 2026-11-29** ([Completion](#completion-2026-11-29)) on the local branch `round89.2`,
waiting for the user's test; it lands on main after the user's acceptance. Release 0.89.2,
**compatible** with 0.89.1.
The three Expedition bosses stop being large health pools on borrowed bodies: each gets
a body of its own and a fight whose skills ask the party to move, announced by a line in
the middle of the screen. The user's verdict that started it (2026-11-29): Flintback and
Duewarden are "bullet sponges", boring and one-sided, on recoloured mob meshes; Auditor
Nemm's fight is the one that feels round, because of his effect on the floor.

The bodies were picked by the user on GPT-6.2 Astra's draft page (branch `bosses-draft`,
`tools/boss_draft/`, two passes): **Seam Mantle** for Flintback, **Ledger Clerk** for
Auditor Nemm, **Walking Die** for Duewarden.

## 1. Lanes and waves

| Wave | Lane | Deliverable | Model |
|---|---|---|---|
| 0 | (coordinator) | The round branch `round89.2` from main; the draft branch `bosses-draft` merged into it (tools only). | — |
| 1 | KIT | The bosses' shared helpers in `grug_mobs`: one skill at a time with a wind-up, the warning line on the screen, the charge along a line and the daze, everything taken back on a reset or a death. | Opus |
| 1 | ROOM | What a boss's skill needs from its Expedition, in `grug_expeditions`: several marked spots counted once per player, a mark that follows a player and bursts, the floor brand, adds bound to one attempt, the players of a boss's fight and the sight test for other mods. | Opus |
| 1 | MODELS | The three picked bodies as meshes and textures in the game, their clips and boxes as one data table, proven in the real client and shown to the user on screenshots (merged only after the user's go). | Opus |
| 2 | FLINT | Flintback's fight on his new body. | Opus |
| 2 | NEMM | Auditor Nemm's fight on his new body. | Opus |
| 2 | DUE | Duewarden's fight on his new body. | Opus |
| last | D | The round's records. | Opus |
| after the review | CC | Bosses refuse a player's root, slow and stun (ruling 10). | Opus |

Wave 1's three lanes share no file. Wave 2 starts when KIT and ROOM have merged; its
lanes code against the body table of §3 and take MODELS in (through the round branch)
before their review. Every code lane gets an independent Opus review. The plan was
reviewed by a fresh GPT-6.2 Astra before the start (2026-11-29); its twelve findings
were checked at the code and are worked in.

## 2. User rulings

All of 2026-11-29.

1. **Mistakes are expensive, never an instant death.** A skill a player fails to answer
   costs much health and the healer's mana; it does not kill a healthy player alone.
2. **Adds are allowed** in a boss fight. This ends "no adds, no phases".
3. **Nemm may gain more** if something good comes up; his fight stays in its core.
4. **Only what the engine does cheaply.** No very expensive effects; work with what is
   easy to build. The coordinator's reading of the engine and the code is §3.
5. **Skills that ask the party to react are announced** by a short warning text in the
   middle of the screen shortly before, where that makes sense, so that things do not
   "simply happen". The user's example: "Auditor Nemm is staring intensely at
   <player_name>".
6. **Flintback's roll.** He rolls; the player is forced to dodge, because a hit by the
   roll does much damage. At the wall he stands dazed for one to two seconds and attacks
   nobody; he does **not** take more damage then.
7. **The bodies:** Seam Mantle, Ledger Clerk, Walking Die, as on the draft page. One
   change, made in the draft's second pass: the Ledger Clerk holds his book so that "he
   himself can read in it".
8. **Nemm stays a ranged fighter.** He hurls glowing brands with his iron instead of
   arrows, with the values of today.
9. **The round is 89.2**; Opus 5.5 subagents implement and review, the coordinator
   orchestrates.
10. **Bosses cannot be rooted or slowed by players**, as they cannot be stunned: "all
    bosses, kings and dragons too" (given after the whole-round review; lane CC). It
    replaces the open question of a root or a slow on Flintback's roll. And, on lane CC's
    question: "Royal guards, bodyguards and all adds shall be slowable and rootable. Only
    the bosses themselves are immune." And on the stun: "Guards and bodyguards may be
    stunned too; only the bosses are immune."

## 3. Shared conventions

Coordinator defaults unless marked as a ruling; the user may overrule each. Numbers are
first values for the user's test, not targets.

**What is cheap here, and what the round avoids** (ruling 4; read at main `ba60f486`):

- Cheap: a marked ring and its delayed hit (`grug_expeditions/traps.lua` `T.strike`,
  Nemm's skill today); a node laid on the floor and taken away (the trap's mark is one);
  an object attached to a player (the shield bubble, Round 89); a body's texture, glow or
  clip changed; a burst of particles of at most a second; the sight test between two
  points (`traps.lua` `clear_between`); a mob added to a pack (`packs.lua` `P.add`).
- Avoided: a particle spawner that lasts over a second or is attached (the engine sends
  it to every player on the server; `grug_core/particles.lua` forbids both); any change
  to terrain; free physics for a rolling body; a new state of the mob AI (a mob that
  ignores players and walks to a moving goal); new sounds (the sound approval gate: this
  round ships none; a skill may use a shipped one).
- `grug_mobs.stun` refuses the boss himself (`is_boss`; since ruling 10 his guards can
  be stunned), on purpose: players cannot stun one. Flintback's daze is therefore a
  state of the kit, not that stun.

**One skill at a time.** A boss winds up or runs one skill; the next waits. With ruling 1
this keeps two hits from landing together. A wind-up pauses his ordinary swings and
shots, as the elite wind-up does today (`mobs/api.lua` `grug_winding_up`, which knows
only the elite wind-up's own field today). The automatic elite wind-up runs before a
mob's own step (`grug_mobs/init.lua`), so for these three bosses the kit takes it under
the same decision: Duewarden's becomes the die strike, Nemm's stays with today's
numbers as one of his skills, Flintback's is off. What lies in the world after a skill
(a brand, living adds) does not hold the next skill back. All skill state lives in
`self.temp`, counts down in the mob's own step (never `core.after` on the mob) and ends
with a reset, an evade or a death; whatever a skill put into the world (rings, brands,
marks, adds, a heated texture) is taken back then. The boss's 15 s clock
(`boss_floor.lua`) runs on through every phase of a skill.

**The players of a fight** are the living players on the boss's list who stand in his
room. The warning line goes to them, and a skill picks its target among them. A hit on
a place keeps the traps' rule (every living player of the run within its radius and in
sight).

**Damage** is a share of the run level's neutral health pool and takes the path of a
trap's hit (`traps.lua` `T.damage` and `hurt`: 45 % today, then dodge, armour and
absorbs), so the skills weigh the same at 20 and at 69. The shares are the amounts
that reach that path, whatever the global mob damage scale is set to: a rock and the
marked spot 45 % (the spot as today), the roll 60 % (the dearest single hit of the
round), the press 50 %, the wage brand 45 %, standing on floor brands 15 % a second
however many overlap. **One skill hits a player once:** rings that overlap count once
per player and rockfall. The measure for ruling 1: a Priest has 0.8 of the neutral pool
(`combat_stats.md` §2), so 60 % is three quarters of an ungeared Priest's health; a
healthy player with no gear at all survives any one skill. Each boss lane proves that
with its numbers.

**Health** comes down, because the skills now carry the fight: Flintback 8 → 6 times an
elite's, Nemm and Duewarden 14 → 9. By the Expeditions' balance models that is roughly
1.6 to 2.3 minutes at the run's own level and about 4 minutes at 69 (unmeasured: scaled
from the models' published times; each boss lane reruns its model and reports).

**The warning line** (ruling 5). One line in the middle of the screen for about three
seconds, in an element of its own so that it and the level-up banner or the red flash
line do not replace each other; shown to the players of the boss's fight only, with the
shipped `telegraph` sound. Lines, final unless the user changes them:

| Skill | Line |
|---|---|
| Flintback, rockfall | The dome groans above Flintback. |
| Flintback, the roll | Flintback curls up and turns toward <name>. |
| Nemm, wage brand | Auditor Nemm stares intensely at <name>. (the user's line) |
| Nemm, shift change | Auditor Nemm rings the shift bell. |
| Duewarden, the press | The eyes of the press flare up. |
| Duewarden, dues | Duewarden calls in what he is owed. |

Nemm's marked spot and Duewarden's die strike get no line: they come every few seconds,
and their wind-up and ring are the warning. (The draft page shows lines for both; they
are not taken.)

**The fights.**

*Flintback* (two lessons for a first boss: leave a ring, step off a line). The automatic
elite wind-up is off for him.
- Rockfall, about every 18 s: he stamps; a ring under each player of his fight (The
  Stilled Seam takes three players, `catalogue.lua`) and one more at random on his
  floor, a rock into each 1.5 s later.
- The roll, first after about 12 s, then about every 25 s: two seconds of curling up,
  facing the living player of his fight farthest away; then he travels the straight line
  toward that player at about 10 nodes a second, along the floor and its single steps,
  until a wall, a drop, lava or the edge of his room stops him. The line is worked out
  when the curl starts and shown on the floor; it does not follow the player. The whole
  rolled body (about 1.8 nodes wide) must fit along it, not only its middle line, so no
  corner of a step and no lava edge is clipped. Every player the body passes is hit
  once and thrown aside. Then 1.5 s dazed: no attack, no turning; he takes damage as
  always. With a wall right before him he is dazed at once. A Taunt may change whom he
  fights afterwards, never the line; a root or a slow waits until the roll is over
  (ruling 10 made this moot: a player cannot root or slow a boss).

*Auditor Nemm* (ranged, as today; ruling 8).
- The marked spot stays as it is, every 12 s.
- Wage brand, about every 20 s: one player of his fight who is not his current target
  carries a visible mark for 4 s; then it bursts where that player stands, on everyone
  within 3 nodes. The carrier who got away from the others takes 25 % instead of 45 %,
  so leaving pays for them too (a proposal of the review). The carrier sees it on their
  own screen as well (the line names them, and a status icon counts down): an object
  attached to a player is hidden from that player in first person. A carrier who dies,
  logs out or leaves the room loses the mark without a burst. With nobody but his
  target in the fight it is skipped.
- Shift change, once at half health: two Buried Miners (normal tier, the run's level)
  join his fight from the galleries.

*Duewarden.*
- Die strike: the elite wind-up he has today (2 s, the frontal hit, the next one 10 s
  after it resolved, only with a target in melee reach) becomes the die strike. Where
  it lands, a glowing brand of about 2.5 nodes radius lies on the floor for 20 s, so
  about two lie at a time and the tank moves him. The brand shows its whole area, on
  steps too. Whether it is drawn as flat nodes, as the trap's mark is, or as one flat
  object is ROOM's choice by look and cost; either way only the game's own code writes
  it, it never covers or removes a room trap's mark, and it is gone after a reset.
- The press, about every 30 s: the two eyes of the press in the north wall flare; 4 s
  later heat sweeps the hall and hits every player either eye can see. The eyes are
  lamp nodes in the wall, so the sight line starts at a named point in the open cell
  before each eye and ends at one fixed chest height; the hit and the proof use the
  same two points. Measured that way on the template (the traps' sight rule): 67 of
  about 730 floor cells are hidden from both eyes, four patches of a dozen cells or
  more behind the four columns, 10 to 14 nodes from the arena's middle; about five
  more lie hidden under the arena's north rim, one of them a node from his marker.
  That rim patch may stay as a find; the user decides on DUE's map.
- Dues, at 70 % and at 40 % health: Ember Wisps join his fight until two are alive
  (the second call fills only what is free). Each living one heats him: his melee and
  die strike deal 20 % more, and his body shows it (one furnace slit lit at rest, one
  more per living add, counted, not remembered).

**Adds belong to one attempt.** `packs.lua` brings a pack's dead members back at a wipe
and replaces a member whose body is lost; an add must do neither. It joins the boss's
fight, is taken out cleanly at a wipe, a reset and the boss's death, and a new attempt
calls its own. Adds give no experience and drop nothing (as the ambush pays nothing),
and they change nobody's credit for the boss.

**A reset and a death.** A wipe or a reset removes the adds, the brands, the marks and
every pending hit and restores the body's look; the boss fights anew from full health
(`boss_floor.lua`'s rules are unchanged: the room as his range, the one-way window and
its Taunt, the 15 s rule). A skill that had a player in its area is an attack for the
15 s rule (`grug_mobs.boss_attacked`), as Nemm's spot is. The boss's death removes his
adds too.

**With particles off** (`grug_particle_scale` 0) rings and the roll's line are not
drawn, as the traps' rings are not today. The warning line and the body's clip are the
cues that do not depend on particles; the brand and the wage mark are no particles.

**The body table.** MODELS writes one table, `grug_mobs.boss_bodies[<boss>]`, with the
mesh, the textures (Duewarden's three heat states), the visual size, the collision and
selection boxes, the engine's walk, stand, attack and death ranges and the named skill
clips with their frames and speed (Flintback: stamp, curl, roll, dazed; Nemm: marked
spot, shift change, wage brand; Duewarden: die strike, press call, dues). The boss lanes
apply it. The elite tier scales a body by 1.4 (`levels.lua`): the sizes on the draft
page are the sizes in the game, so the table accounts for that factor.

**Names and saved state.** The entities keep their names (`grug_mobs:flintback`,
`auditor_nemm`, `duewarden`), their fixed display names, their ledger and their credit.
An Expedition's mob is saved with its map block and removed at its next activation
when its pack no longer knows it (`packs.lua`); an add follows the same rule. A brand
left by a crash is overwritten by the next run's template.

## 4. Lane goals

**KIT.** A small set of helpers, not a framework: the clock of a boss's skills (one at a
time, wind-up, cancel), the warning line (`grug_core`: its own HUD element and anchor,
a call that takes the players of a fight), and the charge (the line found on the walk
grid or the nodes at the curl's start, its mark on the floor within the particle
budget, the travel without physics, the hits along it with the knockback the game has,
the stop, the daze), and the elite wind-up of a kit boss under the same decision. A mob
that uses no kit behaves exactly as today. The helpers do not assume an Expedition where
they need none: Round 91 plans a boss outside one. The lane writes the skill rule into
`docs/design/combat_stats.md` §3 and §4 and proves with a fixture: the order and
spacing of skills, a reset, a death and a target's leaving in every phase of a skill,
that no special clip is overwritten by a walk or attack clip, a charge across steps and
into each kind of stop (with a large step time too), and that the boss never leaves his
room's floor.

**ROOM.** In `grug_expeditions`, through `grug_mobs.expedition_*` calls as Nemm's mark
is today: several strikes that count once per player; a mark attached to a player with
its cue on the carrier's own screen, bursting at their position or dropped; the floor
brand (its drawing, its life, one tick a second per player, its removal, a room trap's
mark kept); adds bound to one attempt, placed at a template's named places; who the
players of a boss's fight are; the sight test between two points for the boss lanes.
Its first commit fixes the signatures of these calls in the module guide, so that the
wave 2 briefs can cite them.

**MODELS.** Takes over `tools/boss_draft/` (the three picked bodies only) into the
game: meshes and textures under `grug_mobs`, the body table, the licence and credit
lines (original work, painted by GPT-6.2 Astra), a `--check`. **First step, before
anything else: one of the files loaded and animated in the real client** (the capture
route with Xvfb the tools already use). If the engine refuses the writer's files or
plays them wrong and a fix to the writer does not settle it, the lane stops and reports
with the options (the engine also loads glTF). Then: the boxes against each room (the
walk grid is built for bodies up to two nodes wide), the look in each boss room's real
light, every clip, Duewarden's three heat states, each beside a player. The screenshots
go to the user; look fixes go back to the lane. The engine's loader ignores the speed
stored in a B3D file, so the table carries every clip's speed and the proof shows the
clips at that speed on a registered mob, at the elite size, with the selection box
drawn and Duewarden's three textures. The review read the three files' bytes: one bone
of weight 1 per vertex, the key format and the frame offset fit the loader. The lane
also updates the fixture that reads the bosses' boxes from their old families
(`tools/r78_boss`).

**FLINT, NEMM, DUE.** Each moves its boss into a file of its own, applies its body and
builds its fight from §3 with KIT's and ROOM's helpers. Each reruns its Expedition's
balance model with the new health and reports the fight's length at the run's own level
and at 69, updates the fixtures that pin its boss (found by grep for the boss's name
under `tools/`; in a fixture that pins all three, such as `tools/r73_hpcap`, only its
own boss's lines), writes its own section of `docs/design/expeditions.md` in place and
proposes a human test: one clean attempt and one with a missed warning, with what each
cost the healer. NEMM also replaces the arrow by the hurled brand (a shipped texture;
no new art) and adds the miners' two places to The Second Shift's source, shown to lead
to the court floor on the walk grid. DUE owns the press: the two eye points and the
dues' places in The Last Mint's source, the blast with ROOM's sight test, its heat in
the client within the particle budget (if the particle helper needs one flag so that
the heat stops at the columns, the lane adds it and names its cost), and the cover map
from the built template with the rim patch. A template source changes only by named
places; its lane runs the template gates of `checks.md`.

**D.** CHANGELOG (0.89.2), `game.conf` and `tools/web_data/upgrade.json` (the version;
no map reset, no migration), STATUS (Round 89's row widened), the boss rows of
`docs/design/biomes_mobs.md`, `expeditions.md` §8 (the boss rules: adds, the warning
line), the Expeditions module guide, the Completion.

## 5. Rules

- Every lane states its upgrade classification; the planned outcome is compatible.
- No lane changes a pack, a trap, a room's cells, the reward, the chest, the quest, the
  boss reset rules or another mob. The three templates change only by named places.
- Particles stay in the hundreds in total; every new effect goes through the one
  catalogue (`grug_core/particle_effects.lua`). Nothing damages terrain.
- No new sound. No reference to another game anywhere. The word is Expedition.
- MODELS is merged only on the user's go on its screenshots.

## 6. Verification

- Fixtures per lane (above), each lane's own plus those that test what it changes.
- One headless boot per code lane; one real-client capture run in MODELS.
- Round end, on the round branch: the gates of the round workflow §3, the full fixture
  run once, the whole-round review, then the sync for the user's test.
- **Human tests offered:** each boss with a full party (three in The Stilled Seam, four
  in the others) at the Expedition's own level and at 69, on desktop and web: are the
  warnings in time, is the roll's line readable on the uneven floor, does the cover
  behind the columns feel fair and can a first-time party find it, is the healer's work
  still comfortable without potions (the user's measure for today's fights).

## 7. Orchestration and open points

- **Start state.** main `ba60f486` (0.89.1). Round 90 (the Nether) is planned in another
  session; its plan names `grug_mobs/bosses.lua`, the design tables and the round's
  records as touch points and wants this round's boss helpers as pieces Round 91 can
  use. **0.89.2 must land before 0.90.0** (a lower version after a higher one is a
  downgrade for the upgrade check). If Round 90 lands first, this round takes main in
  and the user decides its new number.
- **Process budget.** The one shared Lua queue (`r45/lua_run.sh`), at most 8 Lua
  processes workstation-wide including the other session's lanes.
- **Private folder:** `~/projects/grudgelands-orchestration/r892/`; worktrees
  `.claude/worktrees/r892-<lane>`, branches `r892-<lane>`, tools `tools/r892_<lane>/`.
- **Shared files and merge order.** KIT owns `grug_mobs/boss_kit.lua` (new),
  `grug_core/feed.lua`, `hud_layout.lua`, the wind-up's pause in `mobs/api.lua`,
  `telegraph.lua` and `combat_stats.md`; ROOM owns `grug_expeditions/*.lua` and the
  Expeditions module guide's calls; NEMM and DUE own their template source and its
  built file; DUE may add its blast as a file of its own under `grug_expeditions`;
  MODELS owns `grug_mobs/models`, `textures`, the body table's
  file and `LICENSE-media.md`; FLINT, NEMM and DUE own `flintback.lua`,
  `auditor_nemm.lua` and `duewarden.lua` (new) and the lines they take out of
  `golem.lua`, `skeleton_raider.lua` and `land_guard.lua`. Shared by appending:
  `grug_mobs/init.lua` (the load lines), `particle_effects.lua`, `expeditions.md`
  (a section each). Order: KIT, ROOM, MODELS (after the go), FLINT, NEMM, DUE, D.
- **Compaction checkpoints:** before the start; after wave 1's merges; after wave 2's
  merges; after D and the round-end run.
- **Decided during the round:** the user's go on MODELS' screenshots; the numbers of §3
  after the user's test; whether the rim patch under the press stays.

## Completion (2026-11-29)

Six code lanes and lane D, all Opus, each code lane independently reviewed (Opus). Release
**0.89.2**, **compatible** with 0.89.1: every lane classified its change compatible, so
`tools/web_data/upgrade.json` only names the version (`map_reset`, `migrate` and
`new_server` unchanged). Merge order into `round89.2`: the draft branch `bosses-draft`
(c5c99ccc, tools only), ROOM (82e56fc3), MODELS (5f37d4da), KIT (8ae3852a), NEMM
(bcbca955), FLINT (4486ada6), DUE (4a831275), then lane D. Evidence: the lane folders
`tools/r892_kit`, `r892_room`, `r892_models`, `r892_flint`, `r892_nemm`, `r892_due`; shots
in the coordinator's round folder.

**Saved keys:** none. Skill state lives in `self.temp` (`grug_kit`, `grug_kit_clip`,
`grug_nemm_mark`, `grug_nemm_clocks`, `grug_due_heat`), the Expedition's side in the run's
memory (`boss_skills.lua`'s states, `pack.adds`). An add carries `_grug_add` in its
staticdata and, like every pack copy, removes itself at an activation its pack no longer
knows. Brand nodes lie in the run's box only while they last; a crash's go with the slot's
next preparation. Duewarden's heated base texture and `self.damage` ride on the existing
saved fields and are recounted every step. The templates' new `place` lines are read when
a run is prepared. The entities keep their names, display names, ledger and credit.

**What shipped:**

- **KIT** (`grug_mobs/boss_kit.lua`, whose header lists the calls; rule in
  `combat_stats.md` §3 "Boss skills" and §4): `grug_mobs.boss_kit(name, def, kit)` wraps a
  boss's `do_custom`; skills timed (`every`, `first`) or at a health share (`at`), one use
  at a time, `KIT_GAP` 2 s between uses, thresholds first; a winding or holding use skips
  mobs_redo's AI step, and after it the swing and shot clocks restart. A reset
  (`leash_reset`), an evade, `settle_mob_death` and `on_deactivate` end the use (its `undo`
  once) and the attempt (`kit.clear`). The elite wind-up of a kit boss starts only on the
  kit's yes (`telegraph.lua`; `elite = false` or `{clip, landed, sight}`). The charge
  (`kit_charge`, `kit_line`): the line over the whole body's disc read with `nav.cell` at
  the curl's start, two rails of `boss_charge_line` on the floor, travel by `move_to` at any
  step time, each passed player hit once and pushed by `grug_core.push_player`, the daze.
  One `GRUG PATCH` in `mobs/api.lua` `set_animation` keeps a skill's clip. The warning line
  `grug_core.warning_line(players, text)` (`feed.lua`): its own HUD element at the anchor
  `warning` (`hud_layout.lua`, 6 HUD px below the flash line, 1.5 × the text size, bold) for
  3 s, with the sound event `boss_warning` (the shipped `grug_sounds_telegraph`, personal,
  no interval). Fix round: the cone's sight from 1.1 over both ends for a kit boss, the shot
  clock restarted too, the charge's end as an attack. Fixture `tools/r892_kit` (651 checks);
  the warning line shot at 1280 × 720 and 800 × 450.
- **ROOM** (`grug_expeditions/boss_skills.lua`; the adds in `packs.lua`; the calls in the
  module guide's "Boss skills (Round 89.2)"): `expedition_fight_players`, `expedition_hit`
  (a share of `grug_core.base_pool(run.level)` through `traps.lua` `hurt`, once per `use`),
  `expedition_strikes`, `expedition_mark_player` (a gold ring attached to the carrier and the
  status `expedition_mark`, a new entry in `grug_core/status_icons.lua`), `expedition_brand`
  (nodes `grug_expeditions:floor_brand`, about 21 per brand of radius 2.5, `light_source` 4),
  `expedition_add`, `expedition_add_count`, `expedition_clear`, `expedition_cancel`,
  `expedition_in_sight` (`traps.lua` `clear_between`), and in the fix round
  `expedition_place`. Adds are no members: a wipe does not bring them back, `hunt` does not
  replace them, the boss pack's wipe and death end the attempt (`M._on_attempt_end`). Fix
  round: `can_strike` from 1.1 over the feet, a brand over an unfired trap's cell with
  `T.fired_at` writing the mark when it goes, the adds' threat forgotten with the members',
  `expedition_place`. Engine probe on the Test Vault at 25: a brand of 20–21 cells, 3 ticks
  of 84 (15 % of 558) in 3 s, a lone carrier's burst 140 (25 %). Fixture `tools/r892_room`
  (164 checks).
- **MODELS** (`grug_mobs/boss_bodies.lua`, three meshes and three textures): the load proof
  in the real client came first (the Seam Mantle on a throwaway mob, stand, stamp and roll
  played right). `tools/r892_models/build.py --check` verifies the 7 files byte for byte
  against the draft's writer; licence lines in `grug_mobs/LICENSE-media.md` (CC0, original
  work painted by GPT-6.2 Astra). At the elite size: Flintback's box 1.90 wide (selection
  2.02 × 2.06 × 3.75, rolled 1.80 × 1.97), Nemm's 0.92 (1.96 × 2.80 × 1.52), Duewarden's 1.65
  (2.70 × 3.23 × 1.12); each reaches all of his room's one-node floor from his marker.
  `tools/r78_boss` reads a boss's boxes from the table once his file names it. Fixture
  `tools/r892_models` (199 checks); the screenshot page with every clip and Duewarden's
  three heat states.
- **NEMM** (`grug_mobs/auditor_nemm.lua`; `skeleton_raider.lua` keeps the raider): the
  Ledger Clerk, ×9, the raider's ranged numbers with the projectile `grug_mobs:nemm_brand`
  (the shipped mote tinted gold, glow 14); the marked spot as a kit skill without hold; the
  wage brand (1.2 s held wind-up, then he shoots on; the use lasts until the burst); the
  shift change at `shift_miner_west` and `shift_miner_south` (`second_shift.py`
  `MINER_PLACES`, 15 and 14 walk-grid cells to the court); the elite wind-up kept. Fixture
  `tools/r892_nemm` (295 checks); `r72_shift`, `r73_hpcap`, `r74_nav` (width 0.657),
  `r78_boss` and the balance model updated; one capture run (8 shots), one smoke boot.
- **FLINT** (`grug_mobs/flintback.lua`; `golem.lua` without him): the Seam Mantle, ×6, the
  golem's rocks and melee, rockfall through `expedition_strikes` with the effect
  `flintback_rockfall`, the roll through `kit_charge` sized from the live scale, elite off.
  One `GRUG PATCH` in `mobs/grug_obstacle.lua` `melee_measure`: the prototype's
  `_grug_stop_gap` (VENDOR.md). The court for the roll (fixture M, on the built template):
  506 floor cells for his body; from his marker 6.5 to 13.5 nodes toward the eight sides;
  of 1,983 lines between cells at least 6 apart the median is 10 nodes, 50 % reach the
  target's place, 34 % stop within 3; no line over lava or off his floor. Fixture
  `tools/r892_flint` (2,567 checks); `r71_l20`, `r73_hpcap`, `r74_nav` (1.357), `r78_boss`
  updated; five capture boots (the last with all 16 checks passed), one smoke boot.
- **DUE** (`grug_mobs/duewarden.lua`; `land_guard.lua` keeps the Sentinel): the Walking Die,
  ×9, the die strike as the elite wind-up with its `landed` brand and the traps' sight rule
  (`kit.elite.sight`), the press from `press_eye_west`/`press_eye_east` (`last_mint.py`
  `EYES`) with `boss_press_flare` (24 per eye) and `boss_press_heat` (96 per eye, the new
  emitter flag `collide` in `grug_core/particles.lua`): 240 particles per press over about
  5 s; the dues at `dues_west`/`dues_east` (`DUES`); the heat counted every step through
  `set_base_texture`. Cover map from the built template: 66 of 730 floor cells hidden from
  both eyes (15, 15, 15 and 10 behind the columns, 8 round his marker under the north rim,
  3 elsewhere). Engine run: die strike 803, brand 21 nodes, the press 1,348 in the open and
  0 behind a column, two adds ×1.40 and the second texture, death with credit, the door,
  no adds, brands or items left. Fixture `tools/r892_due` (168 checks); `r72_mint`,
  `r73_hpcap`, `r74_nav` (1.179), `r541_glow` updated; one smoke boot.
- **Lane D:** the version, CHANGELOG, STATUS, this section, the boss rows of
  `biomes_mobs.md` (Nemm's added), `expeditions.md` §8 and corrections in §13 and §15, a
  line in `combat_stats.md` §3, the module guides (mobs: the bodies, the three boss files,
  the stop gap; Expeditions: the named places and the press; the particle flag), the mod
  map, and Flintback's `base` in `tools/r38_names/inventory.py` (a label only).

**Reviews:** ROOM MERGE AFTER FIXES (four findings, all fixed in fix round 1), delta review
MERGE. MODELS MERGE, and the user's go on the screenshots. KIT MERGE AFTER FIXES (fix
round 1), delta review MERGE. NEMM MERGE AFTER FIXES (fix round 1 tools only: a probe's pin
of his old health and a README line). FLINT MERGE. DUE MERGE.

**The numbers as built against §3's first numbers:** every first number of §3 is built as
planned: health ×6, ×9, ×9; rockfall every 18 s with rocks 1.5 s after the rings; the roll
at 12 s, then every 25 s, 2 s curled, 10 nodes a second, 1.8 nodes wide at the elite size,
dazed 1.5 s; the marked spot every 12 s; the wage brand every 20 s, 4 s, 3 nodes; the shift
change at half health; the die strike's brand 2.5 nodes for 20 s; the press every 30 s with
4 s to its heat; the dues at 70 % and 40 %, two wisps, +20 % each. The shares reach the
traps' path as planned: rock and marked spot 45 %, roll 60 %, press 50 %, wage brand 45 %
(25 % alone), brand 15 % a second. Added by the lanes as named constants: the stamp's 1 s
wind-up, the wage brand's first use at 20 s and its 1.2 s wind-up, the shift change's 2 s,
the press's first use at 20 s, the dues' 1.5 s. **Ruling 1** against an ungeared Priest
(0.8 of the pool): a rock or a marked spot 56 %, the roll 75 %, the wage brand 56 % (31 %
alone), the press 62 %, a brand tick 19 %, the die strike 37 % at 60 and 46 % at 69, heated
by two adds 52 % and 64 %. Two in a row without a heal kill one on all three bosses: a roll
and a rock 131 %, a marked spot and a wage brand 112 % (at least 3.5 s apart), the press and
a heated die strike 115 % at 60 and 126 % at 69 (at least 4 s apart); the press and a brand
tick do not (81 %). **Fight lengths** (the balance models rerun with the new health;
Flintback's and Duewarden's know no skill, Nemm's counts the marked spot's and the wage
brand's step-outs and the two miners, not the holds or wind-ups): Flintback 1.5 minutes at 20–60 and 3.6 at 69 (2.0 and 4.8 at ×8), the run
8.8 and 13.2; Nemm 1.9 at 40–60 and 4.4 at 69 (2.7 and 6.4 at ×14), the run 8.3 and 12.4;
Duewarden 1.6 at 60 and 3.8 at 69, the run 9.9 and 14.1. §3 expected 1.6 to 2.3 minutes and
about 4 at 69. **Nemm's shots** over two minutes at range: 48 today, 48 with the marked spot
alone, 44 with every skill.

**The user's choices during the round (2026-11-29):** the go for the round; the go on
MODELS' screenshots, the bosses without the elite's gold tint (`no_tint`).

**The coordinator's rulings** (each with its code place):

- A floor brand shows no hole over an unfired room trap: it covers the cell, and when it
  goes a trap that fired under it gets its mark (`boss_skills.lua` `brand_cell`,
  `drop_brand`; `traps.lua` `T.fired_at`).
- A charge whose body travelled counts as the boss's attack when its travel ends, hit or
  not, so his attack clock restarts (`boss_kit.lua` `kit_charge` step, the
  `boss_attacked` call at the line's end).
- **The boss himself refuses a player's root, slow and stun** (ruling 10, lane CC and
  its two fix rounds): one rule in `grug_mobs/init.lua`'s speed verbs, `is_boss`:
  `_grug_royal_king`, or an encounter's ledger id `_grug_boss_id` that is not a royal
  group's (`king:`, `general:`). `start_npcs.lua` writes `_grug_royal_king` on a king and
  a General when it places him, so he is the boss before his first tick. The mobs' own
  holds (the elite wind-up in `telegraph.lua`, the rift boss's pulse in `rift.lua`) pass
  `own` to `root` and keep holding; Ice Nova sets its frost look (`_grug_nova_left`,
  `kits_mage.lua`) only when the root took hold. So no root or slow reaches Flintback's
  roll. Immune: the Expeditions' bosses, the kings and Generals, the dragons, the rift's
  boss. The royal guards and bodyguards, who share their encounter's ledger id and
  refused the stun until then, are rooted, slowed and stunned like any mob: a stunned
  guard stands for the stun's 0.75 s (mobs_redo's step returns before his tick, so he
  neither follows nor fights), then follows his king again; his group's reset is
  unchanged. Fixture `tools/r892_cc`.
- Sight toward a foot cell is tested from 1.1 above the feet, so a flat brand or a trap's
  mark under a player below y 0 does not hide them (`packs.lua` `can_strike`,
  `telegraph.lua` `KIT_SIGHT_LIFT`).
- Nemm's marked spot does not restart his shot clock (`auditor_nemm.lua`: the marked
  spot's `step` saves the clocks, his `do_custom` restores them); the holding skills keep
  the kit's restart.
- Flintback cornered rolls a line of zero length and is dazed at once, without a warning
  line or a floor line (`boss_kit.lua` `kit_charge` start and fire; `flintback.lua` warns
  only for a line longer than 0).
- His melee stop gap is 1.5 (`flintback.lua` `STOP_GAP`, `_grug_stop_gap`;
  `grug_obstacle.lua` `melee_measure`).
- The traps' sight rule on the elite wind-up (`kit.elite.sight`) is kept for Duewarden and
  is a no-op for every other mob (`telegraph.lua` passes it only for a kit boss;
  `duewarden.lua` `elite.sight`).
- The press followed by a heated die strike is accepted as built (at least 4 s apart).
- The merge order was ROOM, MODELS, KIT, then NEMM, FLINT, DUE (the plan named KIT, ROOM,
  MODELS, then FLINT, NEMM, DUE); each later lane of wave 2 took the round branch in before
  its merge.

**Deviations from the plan:**

- The merge order above.
- Edits outside the lanes' file lists, each accepted by the coordinator: the sound event
  `boss_warning` in `grug_sounds/init.lua` (KIT; the shipped file, no new sound), the
  status `expedition_mark` in `grug_core/status_icons.lua` (ROOM), `kit.elite.sight` in
  `telegraph.lua` and the `boss_kit.lua` header and the particle flag `collide` (DUE), the
  `GRUG PATCH` in `mobs/grug_obstacle.lua` (FLINT), each boss's slot in
  `tools/r38_names/inventory.py`, the `levels.lua` comment on the engine's health limit.
- The floor brand is nodes, not one flat object (one object cannot follow a step); the
  wage mark's ring borrows `grug_map_ring.png`, tinted gold, and scales with the carrier's
  stature.
- Lane CC after the whole-round review, for ruling 10 (above). Nemm's marked spot counts
  the kit's fight time: a target that dies no longer restarts it, and a pending hit still
  lands.
- The skills' wind-ups that §3 did not name (above), as constants in each boss's file.

**Round-end gates:** owed (the coordinator, on `round89.2` after lane D's merge): the full
fixture run once, one smoke boot (it also covers MODELS', which a full `/tmp` prevented),
`check_fresh_server.py`, `check_upgrade.py`, `r28_design/validate.py --game`, the template
gates, then the whole-round review and the sync for the user's test.

### Human tests

Proposed by the plan (§6) and the lanes:

- Each boss with a full party (three in The Stilled Seam, four in the others) at the
  Expedition's own level and at 69, on desktop and web: one clean attempt and one with a
  missed warning, with what each cost the healer; are the warnings in time, is the work
  comfortable without potions.
- Two missed skills in a row without a heal kill an ungeared Priest on all three bosses;
  one never does.
- Flintback: is the roll's line readable on the uneven floor and the stairs; how often he
  is cornered and cannot roll (a third of the lines stop within 3 nodes; near a corner a
  line of 0.5 to 0.8 nodes still gets the full warning and daze); his stop gap 1.5 under
  lag (1.05 measured under heavy load).
- Nemm: does the carrier walk out; are the miners readable as coming from the galleries;
  his 44 shots in two minutes with all skills.
- Duewarden: does the cover behind the columns feel fair and can a first-time party find
  it; the 8 hidden cells round his marker on the cover map (the user decides whether the
  rim patch stays); the heat fan in motion; whether the wisps fly too high for melee in his
  tall hall.
- The brand's muted colour in a dark room (a brighter tile or `light_source` is one line);
  the warning line in a small window and on the web client (at 800 × 450 it sits a few
  pixels under the flash line and over nametags in the world).

## Carry-overs

- **Bosses refuse roots and slows** (ruling 10): settled; the question of a root or a
  slow on Flintback's roll is gone; the royal guards and bodyguards are stunned, rooted
  and slowed like any mob (the user's second and third sentences). A boss spawned by an admin outside an Expedition has
  no ledger id, so the rule does not reach him (below).
- **A boss spawned outside an Expedition** by an admin shows the shift-change or dues line
  without adds (`auditor_nemm.lua` and `duewarden.lua` test only that `expedition_add`
  exists); Flintback has no skill there, Duewarden keeps the die strike without its brand.
- **The engine probes `tools/r72_mint` and `tools/r72_shift`:** their boss sections were
  not rerun with the new skills (DUE removed a stale health pin from the first).
- **A reload ends the attempt** (the kit's `gone`): the adds and brands go, and the health
  thresholds re-arm at the saved health, so a boss below them calls his shift change or
  dues again.
- **Brands after a reload:** `drop_brand` skips a cell whose block is unloaded, and a brand
  ticks on after the boss's body was replaced by a reload (only the 15 s report is lost).
- **The roll's travel** ignores the boss's own step height and jump; mobs_redo's
  `do_jump` can still fire while he holds (an old quirk of bosses with `walk_chance` 0,
  hidden by the clip patch). Cornered he cannot roll at all, since the line tests the
  whole body's disc from its first step; skipping the columns behind the travel direction
  would let him.
- **The snout under load:** the contact run overshoots by its speed times the step time;
  stopping it one step early in `mobs/api.lua` (every mob) would be the cleaner fix.
- **The selection boxes** show in the client only with `show_entity_selectionbox`
  (default off); the collision height is clamped to 1.95 for movement while the look and
  the selection box stay full height. The run clip's 36 fps is a look value.
- **A boss saved by 0.89.1 outside an Expedition** (an admin's spawn) reloads on his new
  mesh with the saved old texture and box (`base_texture`, `base_colbox` and the other
  `base_*` fields are in the staticdata, `base_mesh` is not), about one node off the
  floor; Duewarden's heat resets his texture. Inside an Expedition a restart removes
  every saved copy (`packs.lua` `live_claim`). Removing or respawning the admin's boss
  settles it (whole-round review).
- **A stun during the elite wind-up** of a boss outside an Expedition clears
  `grug_tg_left` without the kit's `kit_elite_resolved`, so the die strike's clip stays
  until the next skill or wind-up (about 10 s); an Expedition's boss refuses stuns. It
  matters for a kit boss outside an Expedition (whole-round review).
- **The roll hits the players of the fight only** (`kit_charge` takes `kit_players`); a
  player in the court who is not yet on the boss's list is passed, while the rockfall
  and the press hit them (whole-round review, not tried in play).
- **The balance models:** Flintback's and Duewarden's know no skill; Nemm's counts the
  marked spot's and the wage brand's step-outs and the two miners, but no hold or wind-up.
  Duewarden's run at 60, 9.9 minutes, is just under the old 10–20 target.
