# Yokehorn and the Bailiffs (implementation)

Round 91 lane BOSS. The Nether's boss on Round 89.2's boss kit, inside the Tithe Altar's
arena ([nether-altar.md](nether-altar.md)) with the scripted demonic lava
([nether-demonic-lava.md](nether-demonic-lava.md)). The design is the boss design
[round91-yokehorn-design.md](../planning/round91-yokehorn-design.md) §1, with the
user's rulings of [round91-plan.md](../planning/round91-plan.md) §2.3 and §2.6 and the
coordinator's default §2.5; tuned by Round 91.1 YOKE-TUNE
([round91.1-plan.md](../planning/round91.1-plan.md) ruling 11: the pour's smaller flow, at
most three marks, the altar's kept columns, no debt for the lava). Code: `mods/ENTITIES/grug_mobs/yokehorn.lua` (the fight, the
Bailiff, the pour's ring) and `yokehorn_rules.lua` (every number and the pure rules, `Y`),
two extensions in `boss_kit.lua`, four statuses in `grug_core/status_icons.lua`, six effects
in `grug_core/particle_effects.lua`. The body is Astra's (`tools/r91_model/HANDOVER.md`):
`grug_mobs_nether_boss.b3d`, its plain and lit-brand skins; the Bailiff is the Wickling's
mesh with `grug_mobs_nether_bailiff.png`.

## The entities

| | Yokehorn (`grug_mobs:nether_boss`) | Bailiff (`grug_mobs:nether_bailiff`) |
|---|---|---|
| level, tier | 70, elite | 65, normal (the cast's level) |
| health | an elite's at 70 x `HP_SCALE` 9 = **97,308**, never scaled by the roster (ruling 2.3.2) | 3,134 |
| body | 5.2 nodes to the horns: the handover's boxes divided by the elite's 1.4; `glow` 6; no tint | the Wickling's boxes; `glow` 4 |
| melee | mobs_redo's dogfight, the clip `swing`, reach 4 | dogfight, reach 2 |
| saved | never (`_grug_unsaved`, `add_entity_unsaved`; a body of no attempt removes itself) | never; one of another attempt or after the end removes itself (`_yk_attempt` against `A.attempt()`) |
| leash | none (`_grug_no_leash`): a sealed fight never resets; `boss_floor.lua`'s 15 s rule does not apply (`reset_kind` nil) | none |
| lava | `lava_damage` 0 (he lives in it) | 0 (they climb out of the lake) |
| targets, hits | `A.guard`: only roster players in the arena; a hit from anyone else does nothing ("Out of its reach") | the same; `_grug_boss_summon` = `nether:yokehorn`, so a hit on one makes a participant |

## The fight

At the closure the arena calls `summon`: the column (`altar.column`, 3 x 3 x 10 over the
pool) comes up row by row over `RISE` (3 s) and falls through `SURPRISE` (3 s); Yokehorn is
added at its foot and climbs to the landing's top middle cell (clip `rise`, no gravity, no
collision), then looks for the coins (clip `surprised`, line "Yokehorn expected coins, not
you."): he neither moves nor attacks for those 6 s, and takes damage as always. The intro is
the kit's first skill (a threshold at full health). Every roster player gets "Sealed".

The fight's clock starts when the surprise ends. One use at a time (the kit; gap `GAP` 1 s
instead of the kit's 2, so his many skills fit). The timed skills are checked every 0.5 s
of the kit's clock and answer by their own phase-dependent clock (`Y.next_at`), so the
phases need nothing new of the kit.

| Skill | When | Warning | Hit and effect | Debt |
|---|---|---|---|---|
| **Sweep** | every 10 s, only with a roster player within 5 of his centre in his front 120° | 30 motes on the floor along the arc (`yokehorn_sweep_arc`), clip `sweep_windup` 1.5 s | every roster player in the arc within 5 (and in sight, `grug_mobs.nether_sees`): **45 %** | +2 |
| **The Pour** | P1 every 16 s from 8 s on 2 players, P2 every 14 s on 3, P3 every 12 s on 3 (`POUR_MARKS`; fewer when fewer stand on the plateau); none after the foreclosure | line "Yokehorn points the axe at …", a crimson ring attached to each carrier, the status "The Pour" counting down the variant's time (**3 s** by default), clip `point` | at the carrier's feet: everyone within 2 nodes takes **30 %**; the carrier who still stands with another roster player in his splash takes **80 %** (the ignored mark; the variants below); a player in two splashes is hit once, with the higher share; then a flow of demonic lava from that column down the relief (LAVA's `flow` with the pour's own numbers: `POUR_FLOW_BUDGET` 2 level steps, 13 cells and 5 across on flat ground; at most `POUR_FLOW_CELLS` 24; `POUR_FLOW_LIFE` 8 s a cell, so every pool is gone before the next pour lands; never into the altar's kept columns, and none from a carrier standing in them); clip `pour` | +2 each |
| **The Yoke** | P1 and P2, every 25 s from 15 s | line "Yokehorn lowers the yoke toward …", the kit's rails, clip `yoke_lower` 1.5 s | the kit's charge toward the farthest roster player on the plateau, 3 wide, 10 nodes a second, on the plateau's cells only (`room`, `floor`), then dazed 1.5 s (`yoke_stagger`); a passed player takes **50 %** and is carried **3 nodes** aside; the furrow: the cells under his body turn to lava as he passes and live **8 s**, none in the altar's kept columns; motes along it for its life (its tell, below) | +2 |
| **Collection** | every 30 s from 30 s; P3 every 20 s | line "Yokehorn counts what you owe.", clip `count` 3 s, the brand flickering (the two skins every 0.3 s) | every roster player on the plateau loses debt x **3 %** (P3 **4 %**) of the level-60 pool: a `set_hp` of its own type (`grug_mobs:yokehorn_collection`), so armour does not reduce it, a shield soaks it, no dodge; clip `collect` | — |
| **Payment, the window** | a roster player with debt beside the altar (within 2 nodes, no lava under the feet) for 2 s pays all of it (status "Paying"); the altar's kept columns, every column whose centre lies within `PAY_RADIUS` 2 of the altar's node (`Y.altar_keep`), never take a pour's, the furrow's or a flood's lava, so the altar is reachable in every phase until the foreclosure | the line "Yokehorn takes the payment and bares the brand." | a payment of **8 stacks** or more, at most one in **20 s**, arms the window (`kit_arm`): 5 s, the lit skin, clip `paid`, he does nothing and takes **x1.5** (the fleshy group the punch reads, set just before it resolves) | clears the payer's |
| **Into the lake** | at 65 % and at 30 % | line "Yokehorn wades into the lake. The rim will flood.", clip `wade` 2 s | hidden 12 s (invisible, not pointable, no collision, no gravity, his hits refused, the name tag gone); two opposite quarters of the rim flood 10 s (the first dive quarters 1 and 3, the second 2 and 4, by angle from the axis; the altar's kept columns stay dry); a wave of Bailiffs; at 10 s the lake heaves beside the rim point toward the most indebted roster player on the plateau (40 motes, line "The lake heaves beside …"); at 12 s he **breaches** there (`BREACH_IN` 1.5 inside the plateau's edge: 14.5 from the centre, 11.5 before Round 91.1; on the rim, turned along the rim when that lies within 2.5 of the altar's node; clip `breach`): **45 %** within 6 and in sight, each carried **4 nodes** away | +2 |
| **Bailiffs** | a wave at each dive and every 40 s after the first, in P2 and P3 | line "Bailiffs climb out of the lake.", 12 motes at the shelf | a wave is one per two roster players as taken at the closure, at least one (1 to 3 players: 1; 4, 5: 2; 6, 7: 3; 8 and more: 4), never more than **4** alive (ruling 2.6.5); they come up on the two Bailiff shelves (`altar.bailiffs`) in turn; each goes for the roster player on the plateau with the most debt, once a second | +1 a hit; its death takes 4 stacks from every roster player within 4 |
| **Foreclosure** | at **9:00** of fight | line "Yokehorn forecloses. The lake climbs the plateau.", clip `foreclose`, 3 s | the rim floods, the middle ring 10 s later, the crown with the plateau's six shelves, the landing and the cell over the altar (its table top is one jump over the rim) 10 s after that (every cell of the roster's ground, the altar's kept columns too), each "until drained"; the pours stop | — |

**Debt** is a count per roster player: the status "Debt" (`nether_debt`, untimed) shows it as
its caption. +2 a skill's hit, +1 each of his swings and each Bailiff hit
(`core.register_on_punchplayer`, counted a step later); his lava brings none (`DEBT_LAVA` 0
since Round 91.1, its 20 % of the pool a second stays); a hit
counts only when it landed (the player's health or shield went down): a dodge brings no debt; it goes by payment or by a
dying Bailiff, and with the player when he leaves the roster (any reason) or at the
attempt's end.

**A skill's hit** is a share of `grug_core.base_pool(60)` (2,696) through the traps' path:
armour at his level, then the central modifier's dodge and absorb, once per use and player,
counted as his attack.

**Moves.** A push carries a player only v²/40 nodes on a real client (Round 91 CAST), so
every move rides CAST's carrier through its one helper, `grug_mobs.nether_carry`
(`nether_families.lua`'s `carry`, exported), toward an end laid by `nether_cast.lua`
`C.throw_end` over the plateau's own feet rows (plateau, landing): cut half a node before a
column off the plateau, a step of two or a column whose feet cell holds live demonic lava
(LAVA's `is_live`), so no carry leaves the plateau or ends in his lava; a player who rides
something already is not carried. The kit's charge takes this through its new `push` hook
instead of `grug_core.push_player`.

**What the edge of the plateau gives.** ALTAR's roster ground is the plateau, its six shelves
(r 16 to 19.7, levels 0 to -2; 13 to 16.7 before Round 91.1) and the landing. A player who waits on a shelf through a whole
fight: the pours mark him and their splashes and flows reach him there (a shelf is on the
plateau for the marks), the Bailiffs walk to him, collection takes him, the yoke may pick him
(its line stops at the plateau's edge), the sweep and breach reach him when Yokehorn stands
near; the dives' rim floods do not cover the shelves (a shelf is one of the answers there, as
the middle ring is); the foreclosure's last wave covers them and the landing, so no cell of
the roster's ground stays dry.

**Lit floor cells.** The plateau's glowing brimstone (PLACES, `altar.glow`) is floor like any
other: lava is written into the air over it, the marks, the Bailiffs and the breach treat it
as any cell. It is a small standing hazard the group reads, lost ground in the damage check.

## The Pour: three variants until the user rules

Constants in `yokehorn_rules.lua` (`POUR_VARIANTS`, `POUR_DEFAULT`, `POUR_SHARE` 30 %,
`POUR_CROWD_SHARE` 80 %, an ungeared Priest's whole pool; with a second in the lava it leaves
under the feet, a healthy neutral pool's):

| Variant | Mark | Who takes 80 % | Everyone else in the splash |
|---|---|---|---|
| **c** (the default: the coordinator's, the reviewer's option) | 3 s | the carrier himself, when another roster player still stands within 2 of him as it lands (he ignored the answer) | 30 % (a bystander, and a carrier who moved away) |
| a (the lane's first build) | 3 s | everyone in a shared splash | — |
| b (the design's §1.6) | 4 s | nobody | 30 % |

The fixture tests each; `grug_mobs.yokehorn.set_pour("a" | "b" | "c")` switches an attempt.

## The kit's two extensions (`boss_kit.lua`)

- **An armed skill:** a skill with `armed = true` (neither `every` nor `at`) is due only after
  `grug_mobs.kit_arm(self, id)`, once per arming, after the thresholds and before the timed
  skills. `kit_arm` answers false without a running attempt or for no armed skill of his.
- **The charge's push and trail:** `kit_charge` takes `push(self, player, from)` in place of
  `grug_core.push_player` and `trail(self, s, d0, d1)` each step of the travel with the
  stretch covered (Yokehorn's furrow).

## The end

The arena's `clear` (kill, wipe, cancel, gone): every ring and status of the attempt, the
Bailiffs, and the boss: at a wipe he turns away and sinks (clip `sink`, the line "Yokehorn
sinks back into the lake, counting.") and goes 3 s later; at a kill his death clip plays
(`grug_mobs.nether_death`: the clip, lying from its frame 744, then held 2 s before he goes;
Round 91 DEATH) after the settle by roster (`A.boss_died`, his `on_die`); a dying Bailiff
the same; otherwise he goes at once. The arena drains the lava. A boss lost without a death (removed by the engine, his
block unloaded: the kit's end "gone") ends the attempt `finish("gone")`, the coins back;
`finish` runs once (the arena's ending flag, Round 91 BOSS: a `clear` that removes the boss
re-entered it from his `on_deactivate`).

**Saved state: none new.** The boss, the Bailiffs and the rings are never saved, debt and the
statuses are runtime; a restart mid-fight is the arena's (the open offering becomes a
refund) and LAVA's (the sweep).

## Effects and cost

Particles (`particle_effects.lua`): the sweep's arc 30, the column 40 a second for 3 s, the
heave 40, the breach 24, a Bailiff's climb 12, a pour's fall 10; with the kit's charge rails
(about 88 across the plateau) the worst overlap the fixture plays is 226, under 250.

The boss's own step carries the fight's pass (no globalstep): the marks each step, the
payment four times a second, the Bailiffs' clock once a second (and the lava debt, skipped
while `DEBT_LAVA` is 0), over the roster.

**Measured on the real arena** (seed 12345, two real clients, `capture.sh`, Round 91 BOSS; the plateau of radius 13):

| Window | the writer's step (LAVA's `L.step`), p50 / max | the boss's step, p50 / max |
|---|---|---|
| the closure (the path, 140 cells, and the column) | 0.002 / 0.60 ms | 0.019 / 0.13 ms |
| a pour and its flow | 0.001 / 0.25 ms | 0.023 / 0.29 ms |
| the yoke and its furrow (100 cells) | 0.002 / 0.13 ms | 0.021 / 1.01 ms (the line's read at the curl) |
| a dive (118 flooded cells, a Bailiff, the breach) | 0.001 / 0.56 ms | 0.015 / 0.44 ms |
| the foreclosure (529 cells in three waves) | 0.001 / 0.52 ms | 0.017 / 0.31 ms |
| the lit variant (light 7): the closure / the foreclosure / the drain | 0.001 / 0.63, 0.63, 1.19 ms | |

Measured on the plateau of radius 13. On Round 91.1's plateau of radius 16 (not measured in
the engine; the counts from the level's data) a dive floods 179 or 184 cells (118 before: two
rim quarters of about 94, less the altar's kept columns) and the foreclosure 886 (the rim 375,
the middle ring 284, then the crown's 137 with the shelves', the landing's and the altar's top
90), so at LAVA's 128 events a step a wave takes up to three steps (0.27 s) where it took two;
a step's cost stays the cap's.

**The lit variant** (light 7, an override for that boot only; measured at radius 13) adds the engine's lighting
update to each swap: the writer's worst step rose from 0.60 to 0.63 ms at the closure and
from 0.58 to 1.19 ms at the drain, and the light changed in 2 map blocks (21 cells) for the
path and in 4 map blocks (2,373 cells) for the foreclosure, blocks that hold the lava and
are resent for its nodes anyway; the shipped node changes no light. Both read clearly in the
shots, now that the plateau has its glowing floor: **the node stays at light 0** (the
coordinator's default after the user's lit floor).

**The client scan** (the design's 4.6; `analyze.py`, which counts a sighting only while the
server held the cell: between its write and its vanish, 0.5 s of latency allowed; Round 91
BOSS fix round 1, second capture, at radius 13). The client on the beach facing the plateau held every
cell of every burst within 100 to 330 ms. The client on the plateau held what lay in his
view within 35 to 150 ms (the pour, a flood, the foreclosure's waves, the wipe's path); the
path's 104 watched cells behind him (the closure) arrived only when he turned, 78 to 80 s
later (the path lives until drained); and of the yoke's furrow (66 watched cells, alive 8 s)
he showed the 33 in his view and **never the 33 behind him**: the engine sends a block
outside the view cone only once the view turns to it, and the furrow was gone first.

**What warns of each lava without its map block (the design's 4.6 point 2).** The path: the
lines "The path begins to burn." and "The way back is lava now." and the embers along both
edges. A pour: the line naming the carriers, the ring attached to each and his countdown
status; its flow spreads from that marked spot. The yoke's furrow: the line, the rails for
the wind-up, his own body cutting it, and since this fix round motes along it for its whole
life (`yokehorn_furrow`: a line of at most 50 motes played three times 3 s apart, at most 50
alive; particles go to every player in range whatever blocks he holds). The rim floods: the
line "The rim will flood." (the answer is to leave the rim, wherever it floods). The
foreclosure: its line, the waves rim, middle ring, crown in that order. The breach: the
heave's motes and line. The damage is the server's at the player's own position, whose block
he always holds.

## Balance (the model, `tools/r91_boss/balance.lua`)

The design's terms (a player's benchmark of the level-60 pool / 8 a second, one healer at a
third, x0.8 against an elite's armour, x0.5 against level 70, uptime 0.75) with the built
numbers: his 15.5 s under the lake at each dive, the Bailiffs killed first (x0.75 against
level 65), the windows. Four players with one healer: **5:36** with windows (14 Bailiffs, 14
windows), 6:16 without; eight with two healers: **2:58** (he is not scaled); two players
reach the foreclosure. The damage check (§1.6): the largest answerable hit is the yoke, 1,348
(an ungeared Priest has 2,157); the yoke and a pour together kill her; a carrier who ignored his pour (80 %)
kills her outright.

## The fixture and the engine probe

`tools/r91_boss/portable_test.lua` (a fake engine; the real kit, boss floor key, navigation
cell test, arena, demonic lava, hall data, carrier rule, settle, particle catalogue and status
registry): the definitions; the summoning; each skill's warning, hit and miss; the Pour in a
crowd and the alternative; debt, collection, payment and the window; both dives with floods,
heave, breach and the phases; the Bailiffs by roster from 1 to 10, their target, debt and
payment; the foreclosure; the kill's settle; a wipe in each phase and attempts in a row
leaving nothing; the boss lost and the ending flag; a roster player who leaves mid-mark; the
damage check and the particle peak.

**The plateau at radius 16** (Round 91.1 YOKE-HALL, the user's ruling 11): the roster's ground
grew from 528 plateau cells to 796 (the rim 375, the middle ring 284, the crown 137; with the
six shelves, the landing and the altar's top 886 cells, 618 before). A pour's pool on flat ground
(13 cells) is 1.6 % of the plateau (2.5 % before); phase 3's worst case, three pools of at most
24, is 72 cells, 9.0 % (13.6 % before). The breach point lies `BREACH_IN` inside the edge, so it
stays on the rim at any radius; the altar's 13 kept columns (`PAY_RADIUS` 2 round its node at u
14) are all rim cells, none over the lake (`tools/r911_yoke_hall`).

`tools/r911_yoke_tune/portable_test.lua` (Round 91.1, on the same fake engine and arena,
cut from the BOSS fixture): the pour's flow on flat ground and down a slope, every pour on
the real plateau (at most 24 cells, none in the altar's kept columns, the longest pool 9.25 s
against 12 s between pours in phase 3), the marks by phase, the kept columns against a pour,
a furrow and a flood with a payment while it runs, the foreclosure taking them, no debt in
the lava.

`tools/r91_boss/capture.sh OUT_DIR` (`XVFB=`, three queue slots; `OCCLUSION=off`) with
`grug_probe_r91_boss` and the client mod `bossscan`: two real clients on the real arena (seed
12345), boot 1 the fight with the shipped node, boot 2 the lit variant; shots from the plateau
and the beach; `analyze.py OUT_DIR` reports what each client received of the lava and when.
