# Yokehorn: the encounter

> **Copied into the repository by Round 91 lane D (2026-12-01).** The boss design lane's
> document as written on 2026-11-30, before the user's rulings; it was not edited since but
> for its links. The rulings ([round91-plan.md](round91-plan.md) §2.3 and §2.6) changed it
> (40 coins, his health not scaled by the roster, the Bailiffs' count), and where the built
> fight differs from it the plan's [Completion](round91-plan.md#completion-2026-12-01),
> [nether-yokehorn.md](../technical/nether-yokehorn.md),
> [nether-altar.md](../technical/nether-altar.md) and
> [nether-demonic-lava.md](../technical/nether-demonic-lava.md) say so. Its two drawings
> (`yokehorn-arena-plan.svg`, `yokehorn-arena-side.svg`) stay in the coordinator's round
> folder, not in the repository.

The description of Round 91's Nether boss for the user's acceptance, before anything is
built. A design lane's work: nothing in the repository changed. Read on `round90` at
`2424b853`.

**Sources:** [nether-concept.md](nether-concept.md) §7–§11,
`round90-plan.md` (rulings, the user's choices, "After the first test", the carry-overs),
`round89.2-plan.md` and `grug_mobs/boss_kit.lua`, `bosses.lua`, `boss_floor.lua`,
`duewarden.lua`, `rift.lua`, `boss_dragons.lua`, `dragon_arena.lua`, `nether_*.lua`; the
hazard prototype (`r90-protohazard`, `tools/r90_proto_hazard/`); the generator
(`grug_mapgen/nether/`, `docs/technical/nether-generator.md`); SIZE's route data
(`r90/reports/size-data/b/route_*.json`); the creature draft (`r90-netherdraft`,
`tools/r90_nether_draft/`).

**What is fixed (the user):** a boss that outshines every boss so far, with new abilities
and fight concepts; a large fat demon with a double axe who lives in the lava (the picked
look: Yokehorn, the red heavy-bellied drover with an ox yoke grown through his brow, whose
gut carries a brand that shows when he throws his head back); summoned by coins at an
altar on a plateau in a lava lake, stepping out of a lava column, surprised to find
people; sized for four; the arena cut off while the fight runs by temporary demonic lava
over the narrow path; temporary lava sources whose lava flows and vanishes after 10 to
20 s; ground effects and adds allowed. The Nether is contested (PvP), silent, particles
in the hundreds, nothing of the world damaged, every written node restored, small
mechanisms first.

**How to read the numbers:** every number of a skill (warning time, share of health,
area, interval) is a **first number** for the user's test, not a target. A share is of
the level-60 neutral pool, `grug_core.base_pool(60)` = **2,696**; a Priest or Mage has
0.8 of it (2,157), a Scout 1.0, a Warrior 1.2 (3,235), before gear.

---

## 1. The fight as a player lives it

### 1.1 The summoning

The group has come down the lava's course to the deepest lava lake. They stand on **the
beach**, the dry end of a long lava hall where every way into it arrives. A **path**
three nodes wide runs 34 nodes over the lava, two nodes above it, to a round **plateau**
standing in a pool of lava at the hall's far end. On the plateau's far rim stands the
**altar**, facing the lake. Nothing lives in this hall: the boss is its creature, and he
is not there until someone pays.

| Time | What happens | What the player sees |
|---|---|---|
| 0 s | One player on the plateau right-clicks the altar with the coins in hand; the price is taken from that stack. | Warning line to everyone in the hall: "The altar takes the coins. The lake answers." The altar's slot glows. |
| 0–6 s | The path's warning. Anyone may still leave or come. | Embers run along both edges of the path; line "The path begins to burn." |
| 6 s | **The closure.** Demonic lava covers the whole path and its shelves. The **roster** is taken: every living player standing on the plateau now, of either faction. | The path is a river of crimson lava; line "The way back is lava now." A "Sealed" status on each roster player. |
| 6–9 s | The **column**: a 3 × 3 pillar of demonic lava rises 10 nodes out of the pool behind the altar; Yokehorn climbs out of it onto the landing (clip `rise`). | |
| 9–12 s | **The surprise.** He looks into his open hand for the coins and finds the group instead (clip `surprised`). He does not attack, move or turn; he takes damage as always. The column falls. | Line "Yokehorn expected coins, not you." This is the free opening. |
| 12 s | The fight. | |

### 1.2 The skills, phase by phase

Three phases by his health. The kit's rule holds throughout: one skill at a time, each
with its wind-up; what a skill leaves in the world (lava, adds) does not hold the next
skill back. That is where the danger comes from: the lava of the last skill still lies
when the next warning comes.

| Skill | Phases | When (first numbers) | The warning | Area and hit (first numbers) | Debt | The right answer | A group that misses it |
|---|---|---|---|---|---|---|---|
| **Sweep** (his axe) | all | every 10 s, only with a player in his reach | clip `sweep_windup` 1.5 s: the axe drawn far back; a 120° arc of motes on the floor | front 120°, reach 5 from his centre; **45 %** | +2 to each hit | the Warrior turns him away from the group; nobody else stands in front | 45 % each and two stacks of debt |
| **The Pour** | all | P1: every 16 s (first at 8 s) on 2 players; P2: every 14 s on 3; P3: every 12 s on every player | line "Yokehorn points the axe at <names>."; a ring attached to each carrier and a status icon on the carrier's own screen; clip `point`; **4 s** | at the end a lava source falls at the carrier's feet: **30 %** to every player within 2 nodes, once; then its lava **flows down the plateau's relief** for 12 s and drains (§4.4) | +2 to each hit; +1 per second in lava | carry it to the **rim's outer edge**, away from the others: most of it pours into the lake (5–8 cells) | dropped on the middle ring: a tongue of lava 3–4 wide runs to the lake and cuts the plateau for 15 s (20–30 cells); dropped on the crown: a puddle takes the high ground and pours down its sides (30–48 cells) |
| **The Yoke** (charge) | P1, P2 | every 25 s (first at 15 s) | line "Yokehorn lowers the yoke toward <name>."; clip `yoke_lower`; the kit's two rails on the floor; **1.5 s** | toward the farthest player, the straight line at 10 nodes a second, body 3 wide (the kit's charge); **50 %** to each player passed and a push aside; then 1.5 s dazed. **His hooves leave a furrow:** the line's cells become demonic lava for **8 s** | +2 | step off the line; the farthest player chooses where the furrow will lie (along the rim, not across the crown) | 50 % and debt, and a wall of lava splitting the plateau in two for 8 s |
| **Collection** | all | every 30 s (first at 30 s); P3 every 20 s | line "Yokehorn counts what you owe."; clip `count` (open hand, counting); every debt icon shows its count; **3 s** | every roster player on the plateau takes **3 % per stack** (P3: **4 %**), 81 and 108 points per stack at 60; armour does not reduce it, a shield soaks it | — | the healer shields and tops up the most indebted before it lands; pay before (below) | 20 stacks cost 60 % (75 % of a Priest); 34 stacks kill a full neutral pool |
| **Payment and the window** | all | at any time | a player standing beside the altar for 2 s (no lava under them) pays all their stacks; status "Paying" | when one payment is **8 stacks or more**, Yokehorn takes it: he throws his head back and bares the branded gut, the brand glows (clip `paid`, the lit texture): **5 s** in which he does not attack, move or turn and takes **+50 %** damage; at most one window in 20 s | clears the payer's | the Warrior pays when the group is ready to burn; the others save their cooldowns for it | without payments debt grows and the collections become lethal; without windows the fight is longer |
| **Into the lake** | at 65 % and at 30 % | once each | line "Yokehorn wades into the lake. The rim will flood."; clip `wade`; **2 s** | he sinks (hidden, untargetable) for **12 s**. Two opposite quarters of the rim (about 60 cells each) flood with demonic lava for 10 s. Two Bailiffs climb out (below). At 10 s the lake heaves beside the rim point nearest the most indebted player (motes, line "The lake heaves beside <name>."), **2 s**; then he **breaches** there (clip `breach`): **45 %** within 6 nodes and a push away, held on the plateau | +2 | climb to the middle ring and the crown; the indebted player moves the breach away from the group | lava under the feet on the rim, and the breach in the middle of the group |
| **Bailiffs** (adds) | P2, P3 | two at each lake dive, then every 40 s; one per two roster players, at most four alive | they climb out at the plateau's side shelves; line "Bailiffs climb out of the lake." | each walks to the roster player with the most debt; a level-65 ordinary creature's melee (+1 debt a hit); a level-65 ordinary creature's health (3,134; players deal 0.75 of their damage against level 65) | **their death pays:** every roster player within 4 nodes of a dying Bailiff loses 4 stacks | kill them beside the most indebted player | they reach the indebted and pile more debt on them |
| **Foreclosure** | at 9:00 of fight | once | line "Yokehorn forecloses. The lake climbs the plateau."; clip `foreclose`; **3 s** | the whole rim floods, the middle ring 10 s later, the crown 10 s after that; the lava stays until the attempt ends | — | finish him first | the wipe |

**Debt** is the fight's resource: a stack count on each player, shown as a status icon
whose caption is the count. It comes from mistakes and from the Warrior's work (each
landed sweep or swing on the tank: +1 for a swing, +2 for a sweep), it is collected every
30 s and kept, and it leaves only by payment at the altar or by a Bailiff's death nearby.
A player who holds debt is the breach's and the Bailiffs' target. Nothing about it is
hidden: the count is on the screen, the collection is announced three seconds ahead.

**What changes from phase to phase:** P1 (100–65 %): sweep, pour on two, the yoke,
collection. P2 (65–30 %): pour on three, Bailiffs. P3 (30–0 %): the yoke stops, every
player is marked for every pour, collection every 20 s at 4 %. Health: **9 × an elite's
at level 70 = 97,308** for four (an Expedition boss's factor at the boss's level 70;
§7 Q2 for more than four). He refuses roots, slows and stuns like every boss (`is_boss`,
his ledger id `nether:yokehorn`).

### 1.3 What makes him new

Against the reworked Expedition bosses (rings, a charge line, a marked player who bursts,
floor brands, adds, a blast with cover):

- **No way out.** The fight is sealed: the path is lava, the roster is fixed at the
  closure, and only victory or death ends it. No Expedition boss traps the group.
- **The floor moves.** His lava *flows* along the plateau's relief and drains, the
  charge leaves a furrow, the rim floods during his dives, the lake climbs the plateau
  at the end. The Expedition bosses' ground effects are static rings and brands.
- **A resource across the whole fight.** Debt turns each mistake into a recurring cost
  and gives the group a decision: pay now (a window) or hold (the next collection hurts
  more). His weakness is being paid.
- **Adds that are also the cure.** A Bailiff is a threat to the indebted and, killed in
  the right place, their payment.
- **He leaves the arena.** He sinks into his lake and comes up where the most indebted
  player stands.

**The concept's proposals:** taken: **debt**, **the plateau's relief**, **adds**, the
boss loot never on the ground, an enemy hidden on the plateau shut in with the group, the
offering spent by a failed fight (pending §7 Q1). **Not taken: the lake changing between
lava and poison.** It rewrites thousands of the lake's cells and their restore, and a
group that never leaves the plateau would barely use the poison; the flooding terraces
and the foreclosure carry "the ground changes" at a bounded cost (§7 Q5).

### 1.4 Why four need each other

- **The Warrior** holds him facing away (the sweep), gathers debt fastest from the
  swings, and pays at the altar on the group's call: the payment opens the window.
- **The Priest** reads the collection three seconds ahead: shields on the indebted
  (a shield soaks the collection, never the lava), heals after the pours.
- **Two damage dealers** kill the Bailiffs where the indebted stand (their death pays),
  carry their pour marks to the rim, and spend their cooldowns in the windows.
- **Everyone** carries a pour mark to the rim's edge, never onto the crown.

One or two players cannot cover payment, Bailiffs and healing at once; the collection
outruns them.

### 1.5 How long, and what a wipe looks like

**Length:** about **5 minutes** for a group that plays it well (the Expeditions' balance
model's terms: a player's benchmark of a level-60 pool / 8 a second, four players at
0.83 for the healer's share, ×0.8 against an elite's armour, ×0.5 against a level-70
boss, about 0.75 uptime: 337 a second → 97,308 in 4.8 min, plus two dives of 14 s,
minus the windows). Unmeasured; the boss lane reruns the model. **Hard limit 9:00**
(the foreclosure).

**A wipe:** usually not one hit. Missed pours leave lava where the group must stand;
the tank, cut off, takes sweeps; debt grows, the collections spike, the Priest's mana
runs out, the next pour lands on a group with nowhere to stand. Or, slower groups, the
foreclosure: the lake climbs the terraces and the last players stand on the crown.

When no roster player is alive on the plateau any more (dead, logged out or gone by
Return Home), the attempt ends: Yokehorn turns away satisfied and sinks (clip `sink`,
line to the hall "Yokehorn sinks back into the lake, counting."), the Bailiffs go, his
lava drains (the plateau's first, the path's last, 10 s later), every debt status ends,
the ledger is reset. The dead respawn in the arrival hall (the Nether's rule) and walk
back; the coins are gone (§7 Q1). The altar accepts the next offering once the path is
clear.

### 1.6 The damage check

One answer missed never kills a healthy player; two in a row kill a cloth wearer
without a heal (Round 89.2's measure, kept): the largest single hit is the yoke, **50 %**
of the neutral pool, 63 % of an ungeared Priest; the yoke and a pour together take all of
an ungeared Priest's health (1,348 + 809 of 2,157). Lava
costs **20 % of the player's own pool a second** (the Nether's lava rule), never soaked
by a shield. What can kill on its own is **held debt** (the collection has no cap) and the
**foreclosure**: both are failures of the group over minutes, never of one reaction. The
user's verdict after the first test (a warning that is easy to read and to walk out of
made an attack harmless) is answered by the terrain, not by shorter warnings: the
warnings stay readable (1.5 to 4 s, each with a line), but the ground to step onto is
scarce, because earlier lava still lies.

**Readable without sound and without particles:** every skill has its warning line and
its clip; the pour's mark is an attached object, not particles; the lava is nodes.
Particles are extra. Peak particles alive: the path's embers (about 120 over 6 s), the
column (40 a second for 3 s), a sweep's arc (about 30), the yoke's rails (the kit's), the
heave (40): **under 250**.

---

## 2. The arena

Drawn to scale (1 node = 8 px): a plan view and a side view (`yokehorn-arena-plan.svg`,
`yokehorn-arena-side.svg`, in the coordinator's round folder).

### 2.1 The longest reach, measured in the data

| What | Reach | Where |
|---|---|---|
| A Scout's bow (Loose, True Draw, Snare Shot, Split Shot, Arrowfall) | 25, +3 by the talent "range_add:bow" rank 3, +3 the elves' race perk = **31** | `grug_abilities/scout.lua` (range 25, the arrow's `max_distance` = `get_range`), `talent_graph_scout.lua:77`, `grug_classes/init.lua:209` (`ability_range_bonus` 3), `grug_abilities/init.lua` `get_range` |
| A Mage's Fire Rain (a ground area) | 20 + 3 + radius 5 + 0.75 = 28.75 | `kits_mage.lua`, `talent_graph_mage.lua:97` |
| A Priest's Smite, Rebuke, Word of Ruin, Final Word | 20 + 3 + 3 = 26 | `kits_priest.lua`, `talent_graph_priest.lua:146` |
| A Priest's Heal, Shield, Mend | 15 + 3 = **18** | `kits_priest.lua` |
| A Warrior's Charge | 12 (a hostile target) | `kits_warrior.lua` |
| A Mage's Blink | 10 | `kits_mage.lua` |
| The worm's shot (a creature) | 24 | `nether_cast.lua` |

**The longest reach is 31 nodes.** The plateau lies **34 nodes** from the nearest cell
anyone can stand on outside it (the path's beach end): 31 and a margin of 3. Healing from
the beach falls 16 nodes short.

### 2.2 The hall

A long lava hall instead of a round lake (why: §2.3). In the hall's own axis, the
plateau's centre at 0 and the beach toward −x (first numbers):

| Part | Size | Notes |
|---|---|---|
| **Beach** | about 14 × 32, the floor at 0 | every way into the hall arrives here, the lava's course included (its channel pours into the lake here); the regroup place |
| **Corridor lake** | 34 long, 20 wide | Nether lava one row deep, its surface 2 below the floor, as every lava lake today; walls rise straight out of it and lean inward (never a ledge) |
| **Path** | 34 long, **3 wide**, its walking surface at 0 | the user's "narrow path only a few nodes above the lake" (2 over the lava); shelves beside it every 10 nodes as ways out of the corridor (§2.4) |
| **Pool** | radius 21 round the plateau | the deepest lava lake: the lava's course ends in this hall |
| **Plateau** | radius **13** (26 across, about 530 walking cells) | three terraces: the **rim** (r 9.5–13) at 0, the **middle ring** (r 5.5–9.5) at +1, the **crown** (r ≤ 5.5) at +2; every rise a stair (the generator's rule); no stalagmites, nothing on it but the altar |
| **Altar** | one node on the far rim (r 11), its 8 neighbours level floor | written by the generator; offering and payment place |
| **Landing** | 5 wide, 3 deep, on the far side | a stair from the lava up to the rim: where Yokehorn climbs out, and a way out of the pool |
| **Column** | 3 × 3, 10 high | in the pool 2 nodes beyond the landing, only during the summoning |
| **Plateau shelves** | six, at 45°, 90°, 135° and the mirrored ones | ways out of the pool; the two at 90° and 270° are where the Bailiffs climb out |
| **Roof** | at least **12 rows** over the crown, 8 over the beach | Yokehorn is about 5 nodes tall, the column 10 |

**Footprint:** about 82 × 42 nodes (from the beach's back wall to the pool's far wall),
the hall's long axis along its inflow, away from the neighbour the lava comes from.

### 2.3 Why this shape

Three ways to keep the shore out of reach were weighed:

1. **Today's round lake, enlarged** (plateau 13, lake radius ≥ 46, cavern about 105
   across): the plain answer, but the middle of a 33-node-wide lava ring lies beyond any
   way out, against the user's ruling of Round 90 that a player who falls into lava can
   get out, and the cavern is twice the size of any other.
2. **Today's lake (gap about 13) and an arena rule** refusing every hit, heal and
   shield across the plateau's edge while the fight runs: no bigger cavern, but a new rule
   in the central combat seams (targeting, projectiles at impact, area effects, heals'
   splash) for one place.
3. **The long hall (recommended):** the reach rule holds by distance alone, every lava
   cell lies within 10 nodes of a way out (the corridor's half width; the pool's ring is 8
   wide), the hall is smaller than (1), and the approach over the path toward the altar is
   the hall's picture. No combat rule changes. §7 Q3.

### 2.4 What the generator must change

GEN's owner, after the parallel compaction lane (COMPACT) has merged:

1. **The altar's site becomes the hall** of §2.2: a new shape for the altar lake only
   (beach, corridor, pool, path, terraced plateau, landing, altar node, shelves), its long
   axis along the lava's inflow. Every other lava lake stays as it is.
2. **Ways into the hall only at the beach.** The altar's site keeps the lava's inflow and
   at most one or two more ways, all entering the beach; no ramp walker, drop or way meets
   the corridor or the pool. The layout reserves the footprint against the neighbours
   (COMPACT's spacing decides how; the checks "two shapes that share no cavern never meet"
   stay).
3. **The plateau as a relief zone with fixed levels** (rim 0, middle +1, crown +2,
   `plan_relief`'s hard zones), and the corridor's and pool's walls with no walkable cell.
4. **Ways out:** the existing exit writer on the corridor (the path's sides as its bank)
   and on the pool (the plateau's rim as its bank, plus the landing), so every lava cell
   lies within 12 nodes of an exit (the `exits` proof as today; the hall's numbers give
   at most about 10).
5. **New proofs:** *reach*: every walking cell that is not the plateau, the path or the
   path's shelves lies at least 34 nodes (3D) from every plateau cell; *arena*: the
   plateau's cells, the altar's neighbours and the landing as §2.2 says, 12 rows of air
   over the crown; *creatures*: no creature's place or reach meets the plateau (the
   worms' 24).
6. **No creatures in the hall** (the carry-over on the worms at the altar's shore): the
   hall is Yokehorn's; the `occupied` proof exempts it as it does the arrival hall. The
   beach is where a group regroups after a wipe.
7. **Data for the encounter** in the read interface: `altar` (the node, the plateau's
   centre and cells with their levels, the path's cells and shelves, the landing, the
   column's spot, the Bailiffs' shelves, the beach's return point).
8. `N.SCHEMA` raised (a Nether reset, already Round 90's outcome; the Nether is not
   released yet).

---

## 3. The boundary, point by point

The concept's list (§8, "The encounter's boundary is Round 91's to specify"), each with
its rule, its reason, and the code it leans on.

| Point | The rule | Why | Leans on |
|---|---|---|---|
| **Who is inside when the path closes** | The **roster** is every living player standing on a plateau cell (its shelves and landing included) at the closure, 6 s after the offering, of either faction. Only roster players are targeted by him and his Bailiffs; a player off the plateau is never targeted and holds no threat; a hit from off the plateau on him or a Bailiff does nothing ("Out of its reach"). | The six seconds and the line let anyone choose to stay or leave; the dragon arenas' rule that an outsider is no part of the fight. | `nether_places.lua`'s target veto and its hint (a hit from outside a creature's place does nothing); `dragon_arena.lua` (the arena edge as the leash); the kit's `players` function returns the roster |
| **More than four** | Allowed; the fight scales with the roster: his health × max(4, roster)/4, one Bailiff per two players, pour marks per call by roster (§1.2). A smaller group fights the four-player numbers. | Four is the balance target, not a cap (a party holds ten); scaling is one line at the closure, a cap needs a refusal with no good answer for the sixth player on the plateau. §7 Q2. | `levels.lua` (health above the engine's u16 is kept in Lua) |
| **A player who logged out on the plateau and joins after the closure** | At join, a player whose position lies on the plateau or the path while a fight runs there is moved to the beach before movement is restored, roster or not. A roster player who logs out leaves the roster (no credit). With no fight running, a player who joins on the plateau stays. | Nobody hides by logging out and appears inside a sealed fight; no re-entry after leaving. | RESET's relocation at join before movement (`grug_core/nether_reset.lua`, `grug_home.respawn`); PvP's combat logout unchanged |
| **Two offerings at once** | One altar per layout with one state: idle → summoning → fight → clearing → idle. An offering is taken only when idle; the check and the coins' removal happen in the same callback. A second offering hears "The altar is still warm." and keeps the coins. | The server's Lua runs one callback at a time: check and take cannot interleave. | the altar node's `on_rightclick` |
| **Other ways across** | None exists. *Teleports:* the game's only teleports are waystones, the Expedition doors, the Nether's portal and Return Home (`grug_home.travel` callers); none leads onto the plateau, and a future one must ask the arena. *Blink* (10) and *Charge* (12, a hostile target) fall short of 34. *A ledge:* the generator's reach proof (§2.4). *Healing from the shore:* 18 against 34; and since credit goes by roster, an outsider who somehow supported the group is never credited. *A crossing paid in health:* 34 nodes of demonic lava (or of the lake) at 20 % of the pool a second, never soaked by a shield, kill any walker; no mount or flight in the Nether, and boats float only on water-group nodes. | Distance does the work; no new combat rule. | §2.1; `grug_core.bypasses_absorb` (lava); ZONE's mount and flight refusal; `boats.md` |
| **What a wipe cleans** | The attempt ends when no roster player is alive on the plateau: the boss sinks (removed), the Bailiffs are removed, every demonic lava cell drains (§4), the debt statuses end, the ledger is reset, the roster is cleared, the altar goes idle when the path is clear. The same at his death, plus the settle. | The kit's `clear`, an add bound to one attempt (Round 89.2's rule), the ledger reset. | `boss_kit.lua` `end_attempt`/`kit.clear`; `grug_mobs.boss_attempt_reset`; the royal summons' and whelps' removal pattern (`bosses.lua`, `boss_dragons.lua`) |
| **The offering is paid exactly once** | Taken in the altar's callback together with the state change and an **open offering** record in mod storage (offerer, price). A kill or a wipe deletes the record. A start that finds a record (a crash or restart in the middle of a fight) converts it into a refund that the offerer receives at their next join, then deletes it. | No double payment, no coins lost to a restart. | the boss loot queue's pattern (`bosses.lua` `give_or_queue`, given at join) |
| **The personal lockout** | The world bosses' rule: per character a rolling 24-hour loot lockout on `nether:yokehorn`, started by receiving his reward; a kill inside it credits (achievements) and gives nothing. Anyone may pay and fight inside their lockout to help others. | The kings' and dragons' rule; Nether resets are by hand, so "once per reset" has no fixed length. §7 Q6. | `bosses.lua` `LOOT_LOCKOUT`, `lockout_key`, the reward hooks |
| **A death to his lava** | Every roster player's death during the fight is the encounter's, whatever killed them (his lava, the lake, a Bailiff, an enemy player). **Credit goes by roster, not by range or grace:** at his death every roster player who took part (the ledger: hit him or a Bailiff, healed or shielded a participant) and is online is credited, dead or alive. A dead player does not come back into the fight (the hall is far, the path is lava). PvP kill credit and durability are unchanged. | The ledger's rule looks at the killer and allows 60 s of grace and 60 nodes; inside a sealed fight the roster is the exact answer. | `bosses.lua` `settle_boss` (extended with a roster), `register_on_player_hit_mob`, the heal and absorb hooks |

**PvP inside:** an enemy who hid on the plateau before the summoning is on the roster
and shut in with the group (the concept's proposal); the group secures the plateau
first. The boss fights everyone on the roster. Loot goes into the inventory (or the
existing queue), never onto the ground. Enemies waiting on the beach afterwards are the
Nether's ordinary PvP.

**The reset rules of other bosses do not apply.** He has no 15 s rule and no one-way
window (`boss_floor.lua` asks `reset_kind`, which answers nil for him): a sealed fight
cannot be kited, and his dives are 14 s without an attack by design. The attempt ends
only by the wipe or his death.

---

## 4. The scripted lava

One mechanism serves every lava of the encounter: the path's closure, the column, the
pours' flows, the furrow, the rim's floods and the foreclosure.

### 4.1 The node

`grug_nether:demonic_lava`, in HAZARD's `hazards.lua`, beside Nether lava:

- the Nether lava's tile tinted crimson so it reads apart from the lake; `light_source`
  **0** by default: the hall is lit by the lake, and a swap between air and a node with
  the same lighting flags keeps the light without an update (`map.cpp`
  `addNodeAndUpdate`, the generator's note on kept nodes); a lit variant is one field,
  measured by the lane;
- `walkable = false`, `liquid_move_physics = true`, `move_resistance` **3** (the
  prototype's: a player walks out of a 2- or 3-cell course in about a second; the lake's
  lava has 7), `pointable`, `diggable`, `buildable_to`, `floodable` false,
  `is_ground_content = false`, `drop = ""`, `on_blast` none;
- group **`lava`** with `damage_per_second = 1`: the engine's tick becomes **20 % of the
  pool a second** and no shield soaks it (`grug_core.is_engine_lava_damage`,
  `bypasses_absorb`), the creatures' navigation treats it as dangerous, and a boat's
  rider stays seated (hazard damage); **not** in `nether_keep`, so a neighbouring chunk's
  write may erase it but never keeps it.

### 4.2 The clock and the writer

- **One writer** for the fight, one globalstep. Every cell carries its due time to
  appear and its due time to vanish on an absolute clock (the prototype's: a late server
  step makes one step late and shifts nothing after it; measured late by p50 44 ms, max
  91 ms, one step).
- **The rule that makes the restore simple: demonic lava is written only into air**, in
  the feet row over a plateau or path cell, the path's shelves, or over the pool for the
  column. A cell that holds anything else (a player's torch) is skipped and the flow
  treats it as blocked. So whatever it covered, the restore is always air.
- Writes by `core.swap_node`; a vanish swaps back to air **only if the cell still holds
  demonic lava** (idempotent, safe to repeat, never touches a cell someone changed).
- **At most 64 cells a server step**; the rest wait for the next step in due order (the
  path's 120 cells: two steps; a flooded rim quarter: one).

### 4.3 The bound

At most **900 live cells** at once, all inside the arena's box (the plateau's cylinder,
the path with its shelves, the column's spot). An effect that would exceed it is cut
short (its farthest cells are not written). The largest at once: the path 120, the
column 90, four flows of at most 48 (192), a furrow at most 78 (26 × 3), two rim
quarters about 124; the foreclosure's whole plateau 530 (the pours stop then).

### 4.4 The flow

The plateau's height grid (the floor level per column) is read once at the summoning (one
VoxelManip read of about 27 × 27 columns × 8 rows) or taken from the layout's relief. A
source at cell s:

- every 0.25 s the front grows by one ring (4 cells a second): a front cell spreads to its
  four neighbours on the plateau whose feet cell is air and not lava; **if it has a lower
  neighbour it spreads only down** (one level: the relief changes by one at most), and a
  cell reached by pouring down gets a level budget of 3; **otherwise** it spreads to its
  level neighbours with its budget − 1; lava **never climbs**;
- a rim cell over the lake's edge pours into the lake (nothing written in the lake);
- at most **48 cells** per source;
- each cell lives **12 s** from its arrival, so the flow drains in the order it came,
  the source first.

What the relief makes of it: dropped at the rim's outer edge, 5 to 8 cells, most of it
pours into the lake; on the middle ring, a tongue 3 to 4 wide down the stairs to the
lake, 20 to 30 cells; on the crown, a puddle of radius 3 to 4 that takes the high ground,
and from the crown's edge, tongues down both terraces. The **furrow** is the yoke's line
(3 cells wide, written under his body as he travels, 8 s each). The **rim floods** are
two opposite quarters of the rim ring (10 s); the **foreclosure** floods the rim, then the
middle ring, then the crown (until the end). The **path** is covered whole at the closure
and drained last.

### 4.5 The restore after an unload or a restart

- **At the end of every attempt** the writer drains its live set (§1.5).
- **A cell in a block that is not loaded** when it should vanish is left alone.
- **An LBM** (`run_at_every_load`) on `grug_nether:demonic_lava` swaps every such node
  that is **not in the live set** back to air when its block loads. After a restart the
  live set is empty, so every demonic lava cell the map had saved goes at its first load;
  a block unloaded and reloaded during a running fight keeps its live cells.
- **Why no journal:** the prototype wrote a journal of what lay under each cell, and found
  that the journal (mod storage, committed every 5.3 s) and the map save are separate, so a
  crash between them leaves orphan lava; it proposed a load-time sweep. Because only air
  is ever covered, the sweep is the whole restore and nothing needs remembering. The
  prototype's restore was exact in every case (path 30/30, pool 197/197, after an unload
  30/30, after a restart 197/197).
- The generator's rewrite of a neighbour chunk (`blitBackAll` over the shell) writes the
  layout's air where lava stood, which is a restore too; the vanish then finds air and
  skips.

### 4.6 The 60 cells a client never received

The prototype's client scan (`evidence/c_lava_boat/client_scan.txt`) shows that cells
31–90 of the pool, the pool's rows with z ≤ −17, two map blocks in one row about 25 nodes
from the stand, **never appeared on the client at all**, neither the lava nor the air
before it: the client never held those blocks during the whole run (every other cell
first read nil, then air). So no write was lost; the blocks were never sent. In the
engine (`clientiface.cpp`, the block selection) a block is sent only when it lies in the
camera's view cone (`isBlockInSightEx`) and passes the server's occlusion test
(`isBlockOccluded`, setting `server_side_occlusion_culling`, on by default). And when a
step holds 4 or more map edits, the node packets give way for players farther than 5
nodes: their blocks are marked unsent (`server.cpp` 994–1027, `sendNodeChangePkt`) and go
through the same selection again, which is why the pool's edits arrived after about
120 ms against 23 ms for single swaps. This is the engine's ordinary block streaming for
every terrain, not a lava problem. The answers:

1. **Damage is the server's:** the lava hurts by the engine's node tick at the player's
   own position, whose block every client holds.
2. **No warning depends on a lava node arriving:** every placement is announced before
   it by the warning line, the mark attached to the carrier, the rails or motes (objects
   and particles go to every player in range, independent of map blocks); a flow spreads
   at 4 cells a second from a source the group saw marked.
3. **The arena is open:** no wall or pillar stands on the plateau, the relief is two
   steps, every arena block lies within 2 blocks of a player on it; a player who turns
   gets the block at once (the selection restarts when the view turns by a tenth of the
   field of view).
4. **The lane checks it on the real arena:** the prototype's client scan with one client
   on the plateau turning a full circle and one on the beach facing it, the delay per
   cell, then once with `server_side_occlusion_culling = false` to confirm the cause; on
   the web client too (the user's test). A cell in sight that still never arrives is
   reported.

### 4.7 The cost

- **Per step:** the due cells, at most 64 swaps: the prototype measured 0.06 to 0.4 ms for
  its steps and 2.2 to 5.1 ms to clear 197 cells by swaps, so the cap keeps a step under
  about 1.6 ms; a new flow's search touches at most 48 cells of a cached grid (µs).
- **Per client:** a step with 4 or more edits resends each touched block once to each
  client that holds it; the plateau spans about 9 to 18 blocks, a pour step touches a few:
  an estimated tens of kB a second per client at the peak. The lane measures it on the
  web client.
- **The fight's own logic:** the roster and debt once a second, the altar's step twice a
  second, the kit's step: µs.

### 4.8 Inside the terrain rules

Demonic lava is written only into air, only inside the hall's arena box, never onto
brimstone, the altar, a torch or anything else, and every cell goes back to air: at the
attempt's end, on its clock, or at the next load. Nothing in the Nether can be dug, and no
town, place or overworld node lies near it. No explosion and no fire touches terrain.

---

## 5. What it needs

### 5.1 From the boss kit

| | What | Where |
|---|---|---|
| **Reused as is** | `grug_mobs.boss_kit` (skills timed or at a health share, wind-up, hold, clip, `start`/`fire`/`step`/`undo`, `players`, `clear`); `kit_warn` → `grug_core.warning_line`; `kit_clip`; `kit_farthest`; `kit_charge` with `room`, `floor`, `victims`, `hit`, `clips`, `start`; the attempt's end on reset, death and unload | `boss_kit.lua`, `grug_core/feed.lua` |
| **Extended** | (1) **an armed skill**: `grug_mobs.kit_arm(self, id)` makes a skill due like a reached threshold, for the window after a payment; (2) **the charge's push and trail**: an optional `push(self, player, from)` (Yokehorn's clamps it to the plateau with the dragon arenas' `push`) and `trail(self, s, d0, d1)` called each step of the travel (the furrow); (3) **the settle by roster**: `boss_settle` takes an optional list of names that replaces the 60-node range and 60 s grace; (4) the **reward kind** `nether` in `grug_quality` (`BOSS_DROPS.ilvl.nether = 70`) | `boss_kit.lua`, `bosses.lua`, `grug_quality/init.lua` |
| **New** | the demonic lava node, its writer, the LBM and the flow (`grug_nether`, §4); the arena (the altar, the offering, the roster, the closure, the join rule, the wipe, the open offering and refunds); Yokehorn's file (his skills, debt, the window, the dives); the Bailiff; a hit for skills outside an Expedition (a share of `base_pool(60)` through the traps' `hurt` path: armour, then dodge and absorb, once per use and player, counted as his attack); the pour's mark outside an Expedition (ROOM's attached ring and status, `boss_skills.lua` `expedition_mark_player`, made callable without a run, or a twin: the smaller); the debt status with a count caption (the status row already shows a value instead of a countdown, `status_icons.lua`); particle effects (path embers, column, sweep arc, heave, altar glow) in the one catalogue | |

**What the kit lacks, and how this design gets around it:** the kit knows no room
outside an Expedition (the roster comes in through `players`, the plateau through the
charge's `room` and `floor`); it has no event-armed skill (extension 1); the Expedition's
hit, strikes, mark and adds are `grug_mobs.expedition_*` calls bound to a run (Nether
equivalents above); and nothing in it writes terrain (§4). Phases need nothing new: the
thresholds at 65 % and 30 % are skills (the dives) that also switch the boss's own phase
numbers.

**Other pieces reused:** `grug_mobs.add_entity_unsaved` (the rift boss's path: never
saved, a saved copy removes itself) for him and the Bailiffs; the royal summons' and
dragon whelps' pattern for adds bound to an attempt (`_grug_boss_summon` = his id, so a
hit on a Bailiff makes a participant); the boss immunity to root, slow and stun
(`init.lua`, `is_boss`); `grug_core.push_player` and `dragon_arena.lua` `push` (no push
throws anyone off the plateau); the ledger, the 24-hour lockout, the loot queue and the
achievement hook (`bosses.lua`, `register_on_boss_kill`); `nether_places.lua`'s veto and
"Out of its reach".

**The carry-over on the cast's state machines:** Yokehorn is built on the kit; the
Bailiffs are ordinary melee creatures with no state machine.

### 5.2 The body: clips for the artist

Yokehorn as picked on the draft page (`yokehorn_*` renders): about **5 nodes tall** and 3
wide at his final size (the kit's charge width 3), an original rig. Two textures: plain,
and **the brand lit** on the belly (the window), as Duewarden's heat textures are swapped.
Round 90's finding 6 (frozen poses between clips) is part of the brief: every clip ends in
a pose that blends back into `stand`, every hold is a loop.

| Clip | Loop | First length | What it tells the player |
|---|---|---|---|
| `rise` | no | 3 s | he climbs out of the lava column onto the landing: the fight is coming |
| `surprised` | no | 3 s | he looks into his open hand for the coins, finds people, recoils: the free opening |
| `stand` | yes | | in the fight, horns level, axe across the body |
| `walk` | yes | | a heavy waddle (he never runs) |
| `swing` | no | 0.8 s | the ordinary axe chop |
| `sweep_windup` | hold | 1.5 s | the axe drawn far back to one side: the front arc is coming |
| `sweep` | no | 0.6 s | the arc |
| `point` | no | 1 s | the axe extended at a player: a pour is marked on them |
| `yoke_lower` | hold | 1.5 s | head down, the yoke level toward someone: he will charge along the line |
| `yoke_run` | yes | | the head-down trot of the charge |
| `yoke_stagger` | no | 1.5 s | stumbles, shakes his head: dazed after the charge |
| `count` | hold | 3 s | the open receiving hand, fingers counting, the brand flickers: the collection |
| `collect` | no | 0.6 s | the fist closes: the collection lands |
| `paid` | hold | 5 s | throws his head back, the branded gut bared and lit: the window |
| `wade` | no | 2 s | turns to the lake and sinks: the dive |
| `breach` | no | 1.5 s | bursts out of the lava and slams the axe |
| `foreclose` | no | 2 s | arms wide, a stamp: the lake rises |
| `sink` | no | 3 s | turns away satisfied and sinks: the wipe |
| `die` | no | 2.5 s | topples backward |

**The Bailiff:** the Wickling's shipped body and clips with a texture of its own (a dark
blood red, a coin chain; the user's direction for the worms' new textures); climbing out
of the lake is a placement with a burst of lava motes, no new clip. §7 Q7.

### 5.3 Saved state

| Key | Where | Life |
|---|---|---|
| `yokehorn_open` (offerer, price, time) | `grug_mobs` mod storage | from the offering to the kill or wipe; a start that finds it turns it into a refund |
| `yokehorn_refund:<player>` (coins owed) | `grug_mobs` mod storage | until that player's next join; survives a Nether reset (coins are not Nether-bound) |
| `grug_boss_lockout:nether:yokehorn` | player meta | existing key pattern (`bosses.lua`) |
| `grug_mobs:pending_boss_loot` | player meta | existing queue |

**Not saved:** the boss and the Bailiffs (unsaved entities), the fight, the roster, the
debt (runtime statuses), the altar's state (idle at every start), the lava (the LBM).
The altar node is the layout's. The Nether reset's world part clears `yokehorn_open`
after converting it into a refund (RESET's `clear(owner, fn)` hook, registered in the
same change).

### 5.4 Lanes, order and risks

| Wave | Lane | Who | Deliverable | Depends on |
|---|---|---|---|---|
| 1 | **BODY** | GPT-6.2 Astra | Yokehorn's rig, clips (§5.2) and two textures, the Bailiff's texture, a pick page and the engine load proof; merged on the user's go | the picked look |
| 1 | **LAVA** | Opus | §4: the node, the writer, the bound, the flow (pure, with its fixture), the LBM, the client check of §4.6, the costs; on a probe room | — |
| 1 (after COMPACT) | **HALL** | Opus (GEN's owner) | §2.4 in the generator, its proofs and a plan-view page of real layouts before the merge | COMPACT merged |
| 2 | **ALTAR** | Opus | the boundary of §3: altar, offering, closure, roster, join rule, wipe, open offering and refunds, the reset hook, the settle by roster, the reward kind, the lockout; an engine run with two clients (two offerings, a logout and rejoin, a restart in the middle of a fight) | LAVA, HALL |
| 3 | **YOKEHORN** | Opus | the fight (§1.2) on the kit with its two extensions, debt, the window, the dives, the Bailiffs, the numbers, the balance model rerun, the fixture; a smoke boot; the human test | ALTAR; BODY's table (a placeholder body until the user's go) |
| last | **D** | Opus | the records | all |

Every code lane gets an independent review; the shared files are the kit
(`boss_kit.lua`: YOKEHORN only), `bosses.lua` (ALTAR only), `grug_nether` (LAVA only),
the generator (HALL only).

**Risks:**

- **The body** is the longest path: an original heavyweight rig (the draft estimated 4–5
  artist-days), and the frozen-pose defect of Round 90. A placeholder body (the Dungeon
  Master's mesh, as the rift boss) keeps YOKEHORN moving.
- **HALL against COMPACT:** the hall's 82 × 42 footprint and its single entry side must
  fit COMPACT's tighter lattice; if they do not, the hall shrinks first in the corridor's
  width, never in the path's length.
- **The lava on the web client:** block resends at the peak (§4.7); a 0.5 s front step
  halves them if needed.
- **The balance** is a model until the user's test; debt and the foreclosure are new
  kinds of pressure.
- **His navigation and his own lava:** creatures avoid lava, so his lava blocks him too.
  First version: he walks round it (it can steer him); letting him wade through it (he
  lives in it) would need a navigation exception and is left out.

---

## 6. Coins

### 6.1 What the creatures drop today

| Creature | Coins | Respawn | Per layout (SIZE's seed check, 16 layouts: min / median / max) |
|---|---|---|---|
| Suturemaw (worm) | 1 per kill, to the killer (`drops` chance 1) | 5 min | 499 / 518 / 550 |
| Wickling (pack member) | 1 per kill, to the killer | 10 min after the pack's last | 200 / 222 / 234 packs, 2 to 5 members (mean 3.1) |
| Cradleback (mini-boss) | **10 to every credited player** per kill (and the boss-drop item once per player and reset) | 30 min | 11 / 13 / 14 |

`nether_cast.lua`, `nether_mobs.lua` (`drops`), `nether_places.lua` (the Cradleback's
reward), `r90/reports/size-data/b/route_*.json`.

**On the way from the hall to the altar** (the shortest route, the same 16 layouts):
6 / 9.5 / 15 caverns, 0 / 3.5 / 21 pack members, 3 / 10 / 15 worms in notice of the
route, no mini-boss on it. A group that clears what it meets earns about **14 coins**
(median; 3 to 36) between its killers; the side caverns the pace model's middle group
visits add about 19 members and 17 worms (about **50** in all); each Cradleback adds 10
per player (**40 for four**). COMPACT shortens the ways but keeps the caverns, so these
counts hold. Coins are plain items: a group pools them by handing them to the offerer.

### 6.2 What a summoning could cost (three anchors)

| Anchor | Price | What it means |
|---|---|---|
| A | **10** | one Cradleback kill pays one player's summoning, so one mini-boss kill gives a group four tries; a group that only walks the route can pay too |
| B | **20** | the concept's own arithmetic: a mini-boss pays "about half a summoning" per player; one Cradleback kill gives a group two tries; without a mini-boss, the route and a few side caverns |
| C | **40** | the whole group's share of one Cradleback; one try per mini-boss kill, or a long exploration |

Recommendation for the first test: **B, 20**. The user sets the price after his test.

### 6.3 What the boss pays

Per credited player outside the lockout (proposal): **two items of the boss-drop band at
item level 70**, as a king or a dragon gives (`BOSS_DROPS`, count 2), but **always gold**
(the kings and dragons 50 %), as the hardest boss of the game; the achievement credit; no
coins (they are his). Round 92's demonic material joins this roll. Inside the lockout:
credit only.

---

## 7. Questions for the user

**Q1. The price, and a failed fight.** The price after your test, from the anchors of §6.2
(10, 20, 40). And: does a wipe spend the coins? (a) spent (the concept's proposal: every
attempt costs); (b) refunded on a wipe (only the kill spends them). **Recommended: 20 for
the test, (a) spent.**

**Q2. More than four on the plateau.** (a) allowed, the fight scales with the roster
(health, Bailiffs, pour marks); (b) a cap: the altar refuses while more than four players
stand on the plateau, and a fifth who steps on during the six seconds is shut in anyway;
(c) allowed without scaling (more players, an easier fight). **Recommended: (a).**

**Q3. The altar's hall.** (a) the long lava hall of §2: a beach, a 34-node path over a
lava corridor, the plateau in a round pool; the reach rule by distance, every lava cell
within reach of a way out; (b) today's round lake enlarged to radius 46: the middle of the
lake lies beyond any way out (against your ruling that a fallen player can get out); (c)
today's lake and an arena rule that refuses every hit, heal and shield across the
plateau's edge during the fight. **Recommended: (a).**

**Q4. Danger.** One mistake never kills a healthy player (the largest hit 50 %), but held
debt can (the collection has no cap) and the foreclosure ends the fight at 9 minutes.
(a) as described; (b) the collection capped at 60 % of a player's health; (c) no
foreclosure. **Recommended: (a).**

**Q5. The lake changing between lava and poison** (a concept proposal) is not taken: it
costs thousands of rewritten cells for little use on the plateau; the floods carry the
changing ground. (a) agree; (b) you want it, as a later step. **Recommended: (a).**

**Q6. The reward and the lockout.** (a) two items at item level 70, always gold, a
24-hour lockout; (b) as kings and dragons (gold at 50 %), 24 hours; (c) always gold, once
per Nether reset (resets are by hand, so its length varies). **Recommended: (a).**

**Q7. The Bailiffs' look.** (a) the Wickling's body with a texture of its own (no new
model); (b) a small model of their own (an art lane more). **Recommended: (a).**

---

## Verification

A design lane: no code changed, **no fixture, no engine and no Lua run** (the brief's
rule). Read only: the files named above; one short Python read of the prototype's client
scan (which cells ever appeared) and of SIZE's route data (the coin counts), and a Python
script in the scratchpad that draws the two SVGs from §2.2's numbers. The Luanti source
read for §4.6 is the stack's checkout (`kaesual-stack/luanti/src/server/clientiface.cpp`,
`src/server.cpp`). Upgrade classification of this lane: none (no repository change); the
plan it proposes is a Nether reset (HALL), compatible otherwise.
