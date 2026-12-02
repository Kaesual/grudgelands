# Places of the Nether

> **Copied into the repository by Round 91 lane D (2026-12-01).** The POI design lane's
> document as written on 2026-11-30, before the user's rulings; it was not edited since but for
> the notes marked "Since built". The
> rulings ([round91-plan.md](round91-plan.md) §2.2 and §2.6) changed it (no Wager Pit, no Lava
> Sluice, the Ember Waystones built, the Hall of Voices' boon, the Bone Bridge on a chasm), and
> where the built places differ from it the plan's
> [Completion](round91-plan.md#completion-2026-12-01) and
> [the generator](../technical/nether-generator.md#the-places-of-interest) say so. Its drawings
> (`index.html`) stay in the coordinator's round folder, not in the repository.

Round 91 design lane POI: candidate kinds of place for the Nether's layout, for the user to choose from (2026-11-30). The drawings, to scale in nodes, are in `index.html` beside this file; this document carries the same content in a form the round's plan can quote.

Round 90 reserves 24 spots for places of interest (3 a floor, each kind several times, never two of a kind side by side) and builds nothing there. Round 91 builds them in a lane of its own. This page offers **ten candidate kinds**: the concept's six, each reworked, and four new ones. For each it says what a group sees, **what a player does there**, which creatures stand in it, how its occurrences differ, a plan drawn to scale in nodes, what it costs and what can go wrong. The recommendation, the questions for the user and what the generator must provide follow at the end.

Designed for the compact labyrinth the COMPACT lane is building (ways of 15 to 30 nodes, floors about 24 apart, a wider spread of cavern sizes, long, bent and lobed outlines, creatures that may act into neighbouring caverns). A place is a cavern with a purpose; it is never empty: every place keeps creatures, and its creatures replace the cavern's ordinary ones.

## Principles

- **A reason to go in, of five sorts.** Each kind gives one clear thing: **coins** (the altar's currency), **supplies** a player needs down there (torches), a **boon** (ten minutes of protection against one hazard elsewhere), **knowledge** (where the altar lies), or a **way** (a dry crossing, a shortcut). Different kinds give different sorts, so a group has reasons to seek several and to remember where they were.
- **Every family gets a home.** The three new families each get a place built around their trick: the Latchstone the cathedral of statues, the Stillvoice the hall whose buttresses are the answer to her draw, the Bankbreaker the bridge where his gust matters. The Wickling gets the geysers, the Suturemaw the nest. The places are where a family is at its most interesting; the families still stand in ordinary caverns too.
- **Variation inside a kind.** Every kind proposed for Round 91 has **three forms** (a different floor plan, not a resized one), dealt in turn so that a layout's occurrences of a kind use all three before one repeats, and never one form twice on a floor. On top: the size follows the cavern, counts and positions are drawn from the site's seed, and the creature mix comes from a small table per form.
- **Few small mechanisms, used several times.** No new framework. Six pieces carry most of the kinds: the place record from the generator; an interactable node found by its position (no node metadata); a per-character take, once per place and Nether reset, keyed by the Nether record; a pack that appears at marked spots on an event (the Expeditions' ambush idea); a timed boon on one damage path (`grug_core.set_status`, read in `push_player` or in the gas burst); and gas clouds on a clock (HAZARD's `ignite_at`). Only the Wager Pit (a small wave state machine) and the Worm Nest (a minimal sac entity) add a piece of their own.
- **The standing rules hold.** Nothing is dug, nothing is placed but a torch, nothing alters the ground; everything a place writes is the generator's. Rewards are per character, so nobody takes anything from anyone else; what two factions fight over is the place, not its loot. Silent: every warning is seen, never heard. Light stays the ruling's: every lit place is lit by Nether lava (a basin, a niche behind a lip), so the generator's light model is unchanged. Particles stay in the dozens per place.

## The ten at a glance

| # | Place | Origin | The reason to go in | Families | Cost | Proposal |
|---|---|---|---|---|---|---|
| 1 | Sulphur Geysers | Concept §6, reworked | boon | Wickling, Suturemaw | small | build, #1 |
| 2 | Counting House of the Undertithe | Concept §6, reworked | coins | Wickling, Stillvoice, Bankbreaker | medium | build, #2 |
| 3 | Gargoyle Cathedral | Concept §6, reworked | boon | Latchstone | medium | build, #3 |
| 4 | Hall of Voices | Concept §6, reworked | knowledge | Stillvoice | medium | build, #4 |
| 5 | Bone Bridge | Concept §6, reworked | a way | Bankbreaker, Latchstone | medium | build, #5 |
| 6 | Fallen Camp | New | supplies | Wickling, Stillvoice | small | build, #6 |
| 7 | Worm Nest | Concept §6, reworked | coins | Suturemaw, Wickling | medium | build, #7 |
| 8 | Wager Pit | New | coins (a stake) | the whole cast | large | build, #8 |
| 9 | Ember Waystone | New | a way | Bankbreaker or Wickling | medium | later |
| 10 | Lava Sluice | New | a way, a vault | Bankbreaker, Wickling | large | later |

## 1. Sulphur Geysers

*Concept §6, reworked · cost small · build, #1*

A grotto of sulphur vents that burst on a visible clock: a field to cross at the right moment and a weapon to time against the creatures that live in it.

**What a group sees.** A low yellow-crusted grotto, gas hanging in pockets over flat vent stones laid in a pattern. Every few seconds a vent's gas swells and glows for a moment, then bursts. At the far end, on a low dais, a crust of sulphur flowers.

**What a player does there.**

- **Fight with a twist:** a burst hurts every body in it, the Wicklings too (25 % of their health). Pull the pack onto a vent about to fire, or let a Wickling's fuse set off the whole row under its own pack. A careless group gets the same treatment.
- **Risk for a reward:** the **bloom** on the dais gives each player who touches it the boon **Sulphur-cured** for 10 minutes: a gas burst costs half. That makes every sulphur grotto and every Wickling pack in the next floors less dangerous.
- **Cross by the clock:** the refuges between the rows are outside every cloud; a player alone crosses row by row.

**Creatures.** One Wickling pack (3 to 5) in a refuge, in the large forms a second pack or a Suturemaw on a terrace that shoots across the field.

**Forms.**

- **Lanes:** rows of vents across a long grotto; the rows fire as a wave that runs toward the bloom (drawn)
- **Ring:** vents in a ring round the bloom's dais; opposite pairs fire in turn, so the safe sector turns round the ring
- **Terraces:** vents on three or four stepped terraces climbing to the bloom; each terrace's vents fire together, from the bottom up

**How its occurrences differ.** Form; 4 to 9 vents; the period 6 to 10 s; cloud radius 2 to 3; one or two packs; whether a worm overlooks the field. Two occurrences on one floor never share a form.

**Footprint.** Lanes 18 × 30 (needs an elongated grotto, rmin 8 along its short axis); Ring and Terraces r 11 to 14. Roof at least 6 rows over the highest vent (the plume).

**The cavern it needs.** sulphur grotto (today's type), no lava pool in it (a pool would light the clouds off the clock), not beside the arrival hall.

**Drawings** (index.html §1): Plan: Lanes form, 18 × 30; The clock of one period (time, not nodes): a warning bar, then the burst.

**Cost: small.** It is the existing gas with a timer. The boon is one status and one factor in the burst's damage.

| | |
|---|---|
| Generator | a vent pattern per form on soft-zone floor, the bloom's dais, gas sites with a phase and a radius per vent instead of the grotto's two clouds |
| Nodes/models | a flat vent stone, the bloom (a nodebox) |
| Mechanics | HAZARD's clouds get a per-cloud `regrow` and a clock that calls `ignite_at` while a player is within 48 nodes; the warning: 6 motes rising over the vent for 1.5 s; the boon |
| Saved state | none (clouds and boons are runtime) |

**Risks.**

- **Griefing:** a torch placed in a cloud sets it off out of turn, as in every grotto today; it hurts whoever stands there (PvP on contested ground) and alters nothing.
- **Torches:** every burst throws torches in reach down (HAZARD's rule); in a field that fires every few seconds a torch lasts one period. That is the place's character; a group lights it from outside the clouds.
- **Particles:** a burst is 10 public particles and a warning 6; 9 vents at 8 s is about 18 a second, plus the idle motes HAZARD already caps at 96 a client.
- **Regrow and chains:** a geyser's regrow (4 to 8 s) is shorter than a chain's longest span (9.3 s); HAZARD's rule "each cloud bursts once per chain" must hold by the chain's own record, not by the regrow.
- **Proof:** every refuge cell lies outside every cloud plus `GAS_REACH`; the chain between vents is either deliberate (Lanes) or impossible (vents farther apart than `LINK`); the gas proof keeps every cloud's reach inside its grotto.

## 2. Counting House of the Undertithe

*Concept §6, reworked · cost medium · build, #2*

A ruined office of the creditor's clerks with a strongbox for every visitor: open yours for branded coins, and the house calls its audit.

**What a group sees.** Rows of stone desks with heaps of coins glinting in lava light, a raised counter at the back between two lava braziers, and behind it a heavy strongbox. Dark doorways behind the counter that lead nowhere.

**What a player does there.**

- **A coin goal for one player** (the concept's open question §11): each character opens **its own** strongbox once per place and Nether reset and finds **3 branded coins** (a proposal; Q4). Nobody can empty it for anyone else.
- **Risk for the reward:** opening the box starts the **audit**: two or three Wicklings step out of the dark doorways behind the counter at once and go for the opener. Clear the house first and fight the audit alone, or open it in the middle of the fight and take both.
- The desks are low cover against a worm's shot and break a pack's line; the counter's single stair run is a choke point.

**Creatures.** The house's guard: a Wickling pack among the desks (small form), a Stillvoice behind the counter (medium), a Bankbreaker before the counter (Ledger Hall, Strongroom). The audit: 2 or 3 Wicklings from the alcoves.

**Forms.**

- **Clerks' Office:** small: three short desk rows facing a low counter, the box in a niche
- **Ledger Hall:** desks in rows round a lower floor, the counter on a dais two levels up, one stair run (drawn)
- **Strongroom:** a counter wall across the whole cavern with one gap; the box in a vault lobe behind it, the guard in the gap

**How its occurrences differ.** Form; desk rows 2 to 4; alcoves 2 to 4; the guard by form; coin heaps placed by the site's seed; the coins in the box 2 to 4 by size (3 at the median).

**Footprint.** Office r 9 to 11, Ledger Hall r 12 to 15 (drawn: r 13, 26 × 26 plus alcoves), Strongroom r 13 to 16. Roof at least 7 rows over the dais.

**The cavern it needs.** plain (today's type), dry, no drop's hole within 6 of the counter.

**Drawings** (index.html §2): Plan: Ledger Hall form, r 13 (alcoves marked a).

**Cost: medium.** Three new decor nodes and one new shape (the alcove) that four other kinds reuse; the take and the audit are each a few dozen lines.

| | |
|---|---|
| Generator | desk rows and the counter (obstacle cells in the walk data), the dais with its stair run (relief keep zones), 2 to 4 alcoves cut into the wall (dark, dead end, fit a Wickling), two lava basins |
| Nodes/models | a ledger desk, a coin heap, the strongbox (nodeboxes); the counter in brimstone slabs |
| Mechanics | the per-character take; the audit = a pack added at the alcove spots on the box's opening, through the cast's `add_mob` |
| Saved state | player meta: the places taken, keyed by the Nether record |

**Risks.**

- **Griefing:** none; the box is per character, the audit takes only its opener.
- **Coin flow:** about 3 houses a layout give a solo player 9 coins a reset plus his kills; the altar's price (10 or 20) is set after the test.
- **Proof:** the box's front cell is reached by the 2 × 3 body from every mouth; each alcove fits its creature and leads nowhere; desks never block the pack rule's cut (desks are not walking cells, the cut is read on what is).

## 3. Gargoyle Cathedral

*Concept §6, reworked · cost medium · build, #3*

A nave of crouching stone statues on plinths, some of them Latchstones that wake once the group has passed, with a lectern at its head that steadies the feet.

**What a group sees.** A long, tall hall, two rows of gargoyles on plinths facing the aisle, all alike. At the far end, a step up, a lectern between two lava basins. Nothing moves.

**What a player does there.**

- **A fight with a twist:** of 8 to 14 statues, 2 to 4 are Latchstones. A living one wakes when a player has passed its plinth, lands one body length behind that player and fights from the rear. Perched it is stone (a quarter of the damage).
- **A secret for the careful:** a living statue's slit shows a faint ember when a player holding a torch stands within 4 nodes; dead stone shows nothing. A group that probes the nave with a torch can wake them one at a time.
- **The reward:** the lectern gives each player who touches it the boon **Stone Ward** for 10 minutes: knockback carries half as far (the Bankbreaker's gust 2 nodes instead of 4). The answer for the bone bridge and every lake edge.

**Creatures.** Latchstones only (2 to 4 living among the statues). In one occurrence a layout the Lintel Wardens may take the apse (Q6).

**Forms.**

- **Nave:** two rows along a long hall, the lectern at the head (drawn)
- **Crossing:** a cross of four short arms; statues round the crossing face inward, so they wake on every side
- **Chapter Ring:** a round hall with the statues along the wall facing a central lectern; the group is never past them all

**How its occurrences differ.** Form; statue count 8 to 16; living 2 to 4, at positions drawn per occurrence; some statues broken (half height) as decor; aisle width 5 to 8.

**Footprint.** Nave 20 × 38 (drawn), Crossing 28 × 28, Chapter Ring r 13 to 16. Roof 10 or more (the statue's launch).

**The cavern it needs.** statue gallery (today's type); the Nave wants COMPACT's elongated outline, the other two a round one.

**Drawings** (index.html §3): Plan: Nave form, 20 × 38 (red ring: living); Side view: cross-section of the nave.

**Cost: medium.** Most of the work is the family itself (CAST); the cathedral adds plinths, a static statue node and one boon.

| | |
|---|---|
| Generator | plinths and statue nodes on the rows, the lectern's dais, the nave's axis and the order of the plinths along it (for "passed") |
| Nodes/models | a statue node that looks exactly like a perched Latchstone (a static mesh of its perch pose with its texture: MODEL91 exports it with the creature), a plinth, the lectern |
| Mechanics | the Latchstone is CAST's; the place gives its spots and the nave's axis; the torch tell (a texture glow while a torch-holder is near, checked once a second); the boon in `push_player` |
| Saved state | none |

**Risks.**

- **Griefing:** none; the statues are the layout's, the boon is each player's own.
- **The look:** a statue node and a perched Latchstone must be indistinguishable at 3 nodes, or the twist is gone; one model export, one texture.
- **Statues that never fight:** a living statue the group never passes stays perched; that is allowed (the occupied proof counts it as the cavern's creature).
- **Proof:** plinth spots beside walking cells; the aisle passes the 2 × 3 body; the lectern's front reached from every mouth; a landing spot behind each plinth is a walking cell.

## 4. Hall of Voices

*Concept §6, reworked · cost medium · build, #4*

The one orderly hall in the Nether, lit by lava behind lips in the walls, where Stillvoices in the alcoves draw intruders across a sunken pool; whoever silences them is shown which way the creditor waits.

**What a group sees.** A calm, symmetric hall with a clean floor, a long sunken pool of poison down its middle, buttresses along both walls and steady ember light from niches. No creature in sight: the Stillvoices stand in the alcoves behind the buttresses. The only place that looks empty.

**What a player does there.**

- **A fight with a twist:** a Stillvoice's draw pulls her target up to 3 nodes toward her, so a player on the far walkway is pulled into the pool (it hurts, it does not kill). The buttresses break her line; the group moves buttress to buttress and a companion breaks a ban.
- **Knowledge:** when the hall's Stillvoices are dead, the **speaking stone** at its head answers anyone who touches it: a line of pale motes drifts from it toward the altar's lake for 5 s, and the flash line names the floors between ("The creditor waits three floors below."). Coarse, honest, and itself found only by searching (Q2).

**Creatures.** Stillvoices, 2 to 4 (never sexualised: grave women in high coifs and closed coats). In one occurrence a layout the Widow of Echoes may hold the hall (Q6).

**Forms.**

- **Colonnade:** a long hall, the pool down the middle with one causeway, alcoves along both walls (drawn)
- **Rotunda:** a round hall, a ring pool, the stone on an island reached by one causeway, alcoves round the wall
- **Choir:** rows of terraces stepping down to a pool at the front; the Stillvoices on the upper rows, the stone below by the water

**How its occurrences differ.** Form; Stillvoices 2 to 4 and which alcoves hold them; pool length; buttress spacing; one or two causeways.

**Footprint.** Colonnade 20 × 34 (drawn), Rotunda and Choir r 13 to 16. Alcoves 2 × 3 × 4 (a Stillvoice is 0.76 × 2.1).

**The cavern it needs.** plain (today's type), or COMPACT's elongated outline for the Colonnade; dry apart from its own pool; floors 2 to 8 (never the first).

**Drawings** (index.html §4): Plan: Colonnade form, 20 × 34; Side view: cross-section with an alcove and the pool.

**Cost: medium.** Geometry pieces the other kinds share, one interactable and a bearing.

| | |
|---|---|
| Generator | the pool (the existing pool shape with its shelves), buttresses, alcoves (the counting house's shape), ember niches (one lava cell behind a lip), the stone's dais; the altar's position and floor are already in the layout |
| Nodes/models | the speaking stone (a nodebox) |
| Mechanics | the stone answers when no Stillvoice of its place lives (asked of the cast); 12 motes along the bearing; a flash line |
| Saved state | none (the answer is the same each time) |

**Risks.**

- **Griefing:** none; the stone answers everyone alike and keeps nothing.
- **The ruling "found by searching":** a pointer toward the altar softens it; it is coarse (a direction and a floor count, not a route), and the hall must be found first. The user decides (Q2).
- **Ember niches** are Nether lava cells; the exits proof must skip them (no swimmer fits a 1 × 1 niche), and they light the hall through the layout's own light model.
- **Proof:** every point of the pool within 12 of an exit (the existing rule); alcove spots are walking cells; the stone's front reached from every mouth.

## 5. Bone Bridge

*Concept §6, reworked · cost medium · build, #5*

A long bridge of bone across a poison lake, the dry way over the water, and the hunting ground of the winged demons who throw travellers off it.

**What a group sees.** A lake cavern; where the shore meets the water a deck of vertebrae under ribs as tall as a man climbs by a few stairs and runs five rows above the green water to the far shore, sagging in the middle onto an islet piled with bones. Gargoyles crouch on the bridge's head posts.

**What a player does there.**

- **A way:** the bridge crosses dry where the lake would otherwise need a boat or a swim. The generator may make it the only dry link on a loop, so it is worth taking.
- **A fight about position:** the Bankbreaker on the islet charges along the deck and his gust carries a player 4 nodes sideways: off the 3-wide deck into the lake. The fall only hurts; the player swims to a shelf and climbs back alone. Stone Ward (the cathedral) halves it; standing behind a rib breaks it.
- **Choice:** a group can cross by boat under the bridge instead; it avoids the deck but lands its players one by one at a shelf, strung out along the shore. Each Latchstone on a head post wakes when a player has passed it onto the deck and lands behind him.

**Creatures.** A Bankbreaker on the islet, two Latchstones on the head posts; no worm (Round 90's ruling 8: the lake's own creatures do not shoot boats from the shore here). The Plumb Collector fits one occurrence (his weight falls from the deck to the islet below, Q6).

**Forms.**

- **Straight:** one span with the islet in the middle (drawn)
- **Dogleg:** two spans meeting at the islet at an angle, for mouths that are not opposite
- **Broken:** two half-bridges from both shores ending short of the islet; the last stretch is a causeway of shelves at the water's top row

**How its occurrences differ.** Form; the deck 3 to 5 rows over the water, its sag; ribs every 3 to 5 nodes; rails on parts of one side; the islet's size; one or two Latchstones.

**Footprint.** The lake cavern, r 17 to 20 (drawn: r 19), its water within r 11 (the poison rule); the deck 3 wide and about 24 long, over the water and its stairs; the islet r 3 to 4. Roof at least 6 rows over the deck.

**The cavern it needs.** poison lake (today's type) with two ways whose mouths lie within 30 degrees of a line through the centre (Straight) or any two (Dogleg); not the altar's lake.

**Drawings** (index.html §5): Plan: Straight form in a lake of r 19; Side view: along the deck.

**Cost: medium.** The largest generator piece of the set, but a known one: the chasm bridges are built and proved the same way.

| | |
|---|---|
| Generator | a span across a lake (the chasm galleries' `span` writer with a sag, laid between two mouths), the islet as a pier, rib nodes; the lake's exits proof with the piers; the deck on the floor's walk grid (the water under it is no walking cell, so one surface per column holds) |
| Nodes/models | a bone deck (slab-like), a rib (a nodebox arch), a head post |
| Mechanics | none of its own: the gust is CAST's |
| Saved state | none |

**Risks.**

- **A lethal fall** (Round 90 carry-over for the chasm bridges) must not exist here: proved, every deck edge cell has poison water below with no rock between, or ground at most 2 rows below (the stairs at the shore).
- **PvP:** an enemy can knock a player off; that is contested ground, and the fall only hurts.
- **Proof:** the body walks the deck end to end; every lake point within 12 of an exit; the pack rule holds for the islet's elite on a line-shaped place.

## 6. Fallen Camp

*New · cost small · build, #6*

The camp of an earlier party that never came back, with supplies the living need, if the creatures feeding there are driven off.

**What a group sees.** A barricade of crates with two gaps, bedrolls round a cold fire ring, bones, a torn banner of no faction, and a pack of Wicklings rummaging through it.

**What a player does there.**

- **Something to use:** each character takes from the camp's **supply pack** once per place and Nether reset: **16 torches** (the dark needs them, and the Nether sells none), one healing potion of the level's kind and one branded coin.
- **A note:** a page of the dead party's journal, one line from a small pool written for the Nether (story texts, like the Expeditions' notes).
- **A fight in a fort:** the barricade's two gaps are the only ways in for melee; a group can hold one gap, the pack comes through the other.

**Creatures.** A Wickling pack (scavengers); in one form a Stillvoice in mourning at the banner.

**Forms.**

- **Barricade:** crates in a ring with two gaps round the fire (drawn)
- **Ledge camp:** the camp on a terrace two levels up, one stair run, the pack below
- **Scattered:** no fort: tents and crates thrown about, the supply pack under a collapsed tent in a corner

**How its occurrences differ.** Form; bedrolls 2 to 5; the guard; the journal line; the supply's mix by floor (deeper: a second potion instead of torches).

**Footprint.** r 9 to 12 (drawn: r 11). Any roof.

**The cavern it needs.** any dry cavern (plain, worm field, a chasm's floor); floors 1 to 5 (supplies are worth most early).

**Drawings** (index.html §6): Plan: Barricade form, r 11.

**Cost: small.** Decor and one interactable on a mechanism the counting house already needs.

| | |
|---|---|
| Generator | crates and bedrolls as obstacle and decor cells, the fire ring, a soft-zone floor; for the ledge form a terrace (relief keep zone) |
| Nodes/models | crate, bedroll, cold fire ring, banner (nodeboxes and a plantlike banner) |
| Mechanics | the per-character take (shared with the counting house); a text pool |
| Saved state | the same player-meta set as the counting house |

**Risks.**

- **Griefing:** none (per character).
- **The banner** must belong to neither faction (no Accord or Throng colours).
- **Proof:** the supply pack's front reached from every mouth; a gap 3 wide at least.

## 7. Worm Nest

*Concept §6, reworked · cost medium · build, #7*

A cavern of vents where brood sacs ripen into new Suturemaws unless the group bursts them in time.

> **Since built** (Round 91 WIRE and NEST, the user's answers of 2026-12-01): a sac pays nothing,
> burst or as the worm it becomes ("a danger, not a reward"), so the nest gives no coins of its
> own beyond its buried worms and its mini-boss; seven or eight sacs on the nest's rim, spread so
> nobody bursts them all from one spot, never on a vent or in a way's mouth; ripening 20 to
> 30 s; at most nine worms a nest, up to nine vents; a killed sac back after 5 minutes. Since Round
> 91 VENT (the user's re-test of 2026-12-02): no vent stones, a nest's vents are its plain floor,
> and a buried worm's rim shows only a few torn tips at the floor. The rules
> as built: [biomes_mobs.md](../design/biomes_mobs.md) "The Worm Nest's brood sacs" and
> [the generator](../technical/nether-generator.md#the-places-of-interest).

**What a group sees.** A floor and rim pocked with vent stones, two or three worms rooted in them, and clusters of pale, pulsing sacs on the floor between.

**What a player does there.**

- **A fight against the clock:** from the moment a player enters, each sac ripens in about a minute; a ripe sac sinks into the nearest empty vent and a new Suturemaw rises there, up to six worms in the nest. A sac has a third of a Wickling's health and never attacks; a group splits between the sacs and the worms.
- **Coins:** each sac burst drops one branded coin, like a creature (the bosses' ledger).
- A player alone clears the sacs nearest the worms he can avoid, or comes back after the nest has ripened into a stand of worms, which is slower but safe.

**Creatures.** Suturemaws (2 or 3 at the start, up to 6), the sacs (a new, minimal entity), a Wickling pack in the largest form. The Cradleback may hold one nest a layout (Q6).

**Forms.**

- **Pit:** a bowl two levels deep, the vents on its rim, the sacs in the bowl: the worms shoot down (drawn)
- **Wall:** vents in terraces along one wall, sacs on the open floor before them
- **Field:** vents scattered over an uneven floor, sacs in clusters between

**How its occurrences differ.** Form; vents 5 to 9; sacs 3 to 6; ripening 45 to 75 s by size; worms at the start 2 or 3; a pack or none.

**Footprint.** r 10 to 14 (drawn: r 12, the pit r 6 inside r 8).

**The cavern it needs.** worm field (today's type), not beside the arrival hall (a new worm's reach).

**Drawings** (index.html §7): Plan: Pit form, r 12; Side view: through the pit.

**Cost: medium.** One small new entity and a spawn at a spot, on the cast's placement pass.

| | |
|---|---|
| Generator | vent stones on walking cells (a flat node, not a hole, so the stair rule is untouched), the pit or terraces as relief zones, the sac spots |
| Nodes/models | the vent stone; a sac entity (a simple mesh, two frames of a pulse, from MODEL91 or a nodebox-like cube mesh) |
| Mechanics | the sac: health, a ripening clock, at the end one `add_mob` of a worm at a vent; the cap |
| Saved state | none (sacs are placed like the cast and never saved) |

**Risks.**

- **Griefing:** a group can leave a nest to ripen; its worms stay rooted in their cavern, so it is a harder room for the next group, not a trap.
- **Damage spike:** six homing worms in one cavern can be lethal; the cap and the ripening time are the levers (the user's test).
- **Entities:** at most 6 sacs and 6 worms a nest, only while a player is within 48 nodes.
- **Proof:** every vent is a walking cell; a new worm's reach from any vent does not touch the hall (COMPACT's calm-hall proof run on the vents too).

## 8. Wager Pit

*New · cost large · build, #8*

A sunken fighting pit where players stake branded coins at the tally post and must survive the waves their stake calls to win them back doubled.

**What a group sees.** A round pit two levels down behind a low parapet, two stair runs into it, scorched brand marks on its floor, and on the rim a tall post hung with tally irons. A pack of Wicklings lounges on the rim.

**What a player does there.**

- **Risk for a reward:** at the post each player stakes 1 to 5 coins for himself. When the first staker steps down into the pit, three waves rise from the brand marks: Wicklings, then a mixed wave, then a Bankbreaker. Every staker alive in the pit when the last wave falls gets **twice his stake** back; a staker who dies or climbs out loses it.
- Once per character, pit and reset. A group decides together how much to risk; a player alone stakes little and fights three small waves.

**Creatures.** The resident Wickling pack on the rim (the cavern's own), the waves from the whole cast, harder on deeper floors.

**Forms.**

- **Round Pit:** a round pit, two stair runs (drawn)
- **Twin Pits:** two smaller pits side by side with one post: two groups can wager at once
- **Gas Pit:** the pit's floor holds two geyser vents (the geysers' clock): the waves and the players both use them

**How its occurrences differ.** Form; pit r 6 to 9; the waves' make-up by floor; the stair runs' positions.

**Footprint.** r 13 to 16 (drawn: r 15, the pit r 8).

**The cavern it needs.** plain (today's type), floors 3 to 8.

**Drawings** (index.html §8): Plan: Round Pit form, r 15; Side view: section.

**Cost: large.** The one genuinely new mechanism of the set: a small state machine with a payout, a restart path and PvP edges.

| | |
|---|---|
| Generator | the pit as a relief zone two levels down, the parapet (obstacle cells), two stair runs, the post, three brand-mark spots |
| Nodes/models | the tally post, the brand mark (a flat node) |
| Mechanics | a stake window (formspec), a wave state machine (start, three waves, end, forfeit), payout; the only kind with a fight that is started by players |
| Saved state | the stake held in player meta until the wager ends (a restart in the middle refunds it) |

**Risks.**

- **Griefing:** an enemy cannot cancel a wager (walking in changes nothing); he can fight in it, which is PvP on contested ground. Waves take only stakers as targets.
- **Coin farming:** capped at 5 a player, once per pit and reset.
- **Proof:** the pit's floor reached by both runs; the brand marks are walking cells; nothing of the waves reaches the hall.

## 9. Ember Waystone

*New · cost medium · later*

A hidden waystone deep in the labyrinth: once a player has touched it, the arrival hall's waystone sends him there until the next reset.

**What a group sees.** A ring of six standing stones round a low dais, a waystone in the middle burning faintly, two lava basins, and a Bankbreaker keeping it.

**What a player does there.**

- **A way:** after a wipe near the altar, or on a later evening of the same reset, a player travels from the hall's waystone to every Ember Waystone he has touched himself (the waystones' rule), and back.
- Found by searching like everything else; one or two a layout, floors 4 to 6.

**Creatures.** A Bankbreaker or a Wickling pack, the cavern's ordinary guard.

**Forms.**

- **Ring:** the standing stones round the dais (drawn); the only form, it is rare

**How its occurrences differ.** Guard; the number of stones; the dais' height.

**Footprint.** r 10 to 13 (drawn: r 12).

**The cavern it needs.** plain, floors 4 to 6, at least two floors or three cells from the altar's lake.

**Drawings** (index.html §9): Plan: Ring, r 12.

**Cost: medium.** ENTRY built the hall's waystone with the flags this needs; the work is the per-record id and the Nether-only route.

| | |
|---|---|
| Generator | the dais, the stones, the stone's spot (the hall's waystone proof reused) |
| Nodes/models | none new (ENTRY's waystone in the Nether's look) |
| Mechanics | registration at load with the Nether record in its id (so an old one vanishes by itself), travel only from Nether waystones, the arrival validated like any teleport |
| Saved state | the discovery (the waystones' own per-character record) |

**Risks.**

- **The labyrinth's point:** a shortcut down shortens what the compact layout already shortened; better judged after the second test (Q7).
- **Arrival:** an enemy can wait at it; arrivals are visible. No protection proposed.

## 10. Lava Sluice

*New · cost large · later*

A hall where curtains of lava pour from slots in the roof across the way on a clock, a gate to time while its creatures press the group toward the falls.

**What a group sees.** A tall hall with glowing slots in its roof and grates in its floor; every few seconds a curtain of lava falls between them across the whole width, and stops.

**What a player does there.**

- **A fight about timing and position:** the Bankbreaker's gust into an open curtain's line is the danger; the refuges in the walls are the answer.
- **A way and a vault:** the hall guards a short way past a ramp, or a side vault with a per-character cache.

**Creatures.** A Bankbreaker between the curtains, Wicklings at the entrance.

**Forms.**

- **Gate:** three curtains across a long hall (drawn)
- **Fan:** curtains radiating from a central pillar, open in turn

**How its occurrences differ.** Curtains 2 to 4; the period; the vault or none.

**Footprint.** 16 × 28 (drawn), roof 10 or more.

**The cavern it needs.** any dry elongated cavern, ideally on a lava channel's course.

**Drawings** (index.html §10): Plan: Gate form, 16 × 28; Side view: along the hall, one curtain open.

**Cost: large.** It depends on the boss's scripted lava being done and proved first; built before it, it would be a second implementation.

| | |
|---|---|
| Generator | roof slots, floor grates, refuges |
| Nodes/models | the demonic lava node of Round 91's LAVA lane |
| Mechanics | the scripted lava on a clock with its restore (LAVA's), and the 60 cells a distant client never received in Round 90's prototype |
| Saved state | LAVA's journal |

**Risks.**

- **Client sync:** a curtain that a client does not see but the server applies kills unfairly; the prototype's lost cells must be solved first.
- **Trapping:** curtains never close a dead end; every segment keeps a refuge.

## Recommendation

**Build eight in Round 91**, in this order; if the round must cut, cut from the end. The first five give every family a home (Wickling, Latchstone, Stillvoice, Bankbreaker) and answer the concept's open question of what a player alone does there (the counting house); the camp is cheap and fills the torch need; the nest and the pit come last because they add an entity and a state machine.

**Not in Round 91:** the Ember Waystone (decide after the second test whether the walk down still hurts in the compact layout) and the Lava Sluice (after the boss's scripted lava has been built and proved; it would reuse it).

**Four places a floor (32 a layout) instead of three** (Q1): with about 475 caverns, a group that crosses 40 to 60 of them in an evening meets four or five places instead of three. The counts below are for 32; the 24 column keeps today's three a floor.

| Order | Place | At 4 a floor (32) | At 3 a floor (24) | Floors | Why |
|---|---|---|---|---|---|
| 1 | Sulphur Geysers | 5 | 4 | 1–8 | cheap, the Wickling's home, the boon matters on every floor |
| 2 | Counting House of the Undertithe | 5 | 4 | 1–8 | the solo coin goal; one on the first two floors at least |
| 3 | Gargoyle Cathedral | 4 | 3 | 2–8 | the Latchstone's home; its boon prepares the bridges |
| 4 | Hall of Voices | 4 | 3 | 2–8 | never the first floor: the pointer is a find |
| 5 | Bone Bridge | 4 | 3 | 1–8 | as many as lakes allow; on a loop |
| 6 | Fallen Camp | 4 | 3 | 1–5 | supplies early |
| 7 | Worm Nest | 4 | 3 | 1–8 | the worms' twist |
| 8 | Wager Pit | 2 | 1 | 3–8 | rare on purpose |
| | **Sum** | **32** | **24** | | |

If the round must cut:

- **Six kinds:** drop the pit and the nest; at 32: geysers 6, house 6, cathedral 5, voices 5, bridge 5, camp 5
- **Five kinds:** also drop the camp; at 32: 7, 7, 6, 6, 6

## Questions for the user

**Q1. How many places a floor?**

1. 3 a floor (24 a layout): today's number
2. 4 a floor (32): more to find in a compact layout, still under 7 % of the caverns **(recommended)**
3. 5 a floor (40): one cavern in twelve; each kind's forms repeat sooner

**Q2. What does the Hall of Voices give?**

1. A pointer toward the altar: a drift of motes toward the altar's lake and the number of floors between; coarse, and the hall is itself found by searching **(recommended)**
2. A boon against the draw: ten minutes in which a Stillvoice's first draw breaks at once
3. Only the fight: no reward but the coins

**Q3. Boons from places (Stone Ward from the cathedral, Sulphur-cured from the geysers)?**

1. Yes, both: ten minutes each, one shared mechanism, a reason to seek the place and a link between places **(recommended)**
2. No: places give coins, supplies, knowledge and ways only

**Q4. The counting house's strongbox (per character, once per place and reset)?**

1. 3 coins, with the audit: about 9 coins a reset for a player alone from three houses **(recommended)**
2. 5 coins, with the audit: more weight for the solo goal
3. 3 coins, no audit: a plain cache

**Q5. The Wager Pit?**

1. With coin stakes: 1 to 5 coins a player, doubled on success, once per pit and reset; last of the eight **(recommended)**
2. Without stakes: a fixed reward of 3 coins for surviving the waves, same limits
3. Not at all

**Q6. May a mini-boss hold one occurrence of its family's place?**

1. Yes: per layout at most one each: the Lintel Wardens a cathedral's apse, the Widow of Echoes a Hall of Voices, the Plumb Collector a bone bridge, the Cradleback a nest; that occurrence also counts as one of the floor's mini-boss sites **(recommended)**
2. No: mini-boss sites stay their own caverns, as Round 90 placed them

**Q7. The Ember Waystone (a hidden shortcut down)?**

1. Later: decide after the second test of the compact layout **(recommended)**
2. In Round 91: one or two a layout, floors 4 to 6
3. Never: the walk down is part of the labyrinth

**Q8. The Lava Sluice (curtains of scripted lava)?**

1. After the boss's lava: reuse LAVA's node and clock once it is proved, in a later round **(recommended)**
2. In Round 91 if LAVA lands early: risks the client-sync problem in a second place
3. Drop it

## What the generator must provide

For the lane that builds the places (PLACES, after COMPACT has merged). Everything here is data the layout already almost has; the new parts are a few writers and their proofs.

### The place record (in `placements.pois`)

| Field | |
|---|---|
| `kind` | the kind's id (`geysers`, `counting_house`, `cathedral`, `voices`, `bone_bridge`, `camp`, `nest`, `pit`) |
| `form` | the form's id; forms dealt in turn per kind over the layout, never one form twice on a floor |
| `id` | stable within a layout (`<site>`), used in the per-character take's key with the Nether record |
| `site`, `floor`, `pos` | as today: the cavern, its floor, the place's centre on its ground |
| `axis` | a unit vector along the place's long axis toward its head (the lectern, the stone, the counter, the bloom); for round forms the direction from the main mouth inward |
| `size` | the half extents the form was laid out with (along and across `axis`) |
| `spots` | named lists, each spot `{x, y, z, facing}` on a walking cell or, for decor, the cell it fills: `statues` (+ `living` indices, `order` along `axis`), `vents` (+ `phase`, `radius`), `alcoves`, `box`/`stone`/`lectern`/`bloom`/`post`/`stash` (the interactable and its front cell), `sacs`, `brands`, `deck` (a polyline) and `islet` |
| `creatures` | the place's own placements in the existing shape (`packs`, `lurks`, and new `families` entries for CAST's Latchstone, Bankbreaker, Stillvoice), replacing the cavern's arrangement |
| `seed` | the site's seed, from which counts and positions were drawn |

### Choosing the caverns

- Each kind takes caverns of its type and size (table below); COMPACT's spread of sizes and its elongated outlines are what make the forms fit, so the outline's `axis` and extents must be known to the layout, not only to the rasterizer.
- Places per floor `pois` (3 today, 4 recommended), kinds dealt from a weighted list (the counts of the recommendation), each kind's depth band, never two of a kind side by side (today's rule), never a place beside the arrival hall.
- A place's cavern holds no stalagmites (like a pack's), no drop's hole within 6 of `pos`, and for every kind but the bridge no lava pool.

### Sizes

| Place | Cavern type | Footprint | Height |
|---|---|---|---|
| Sulphur Geysers | sulphur grotto | Lanes 18 × 30 (elongated); Ring, Terraces r 11–14 | 6 rows over the highest vent |
| Counting House | plain | Office r 9–11, Ledger Hall r 12–15, Strongroom r 13–16 | 7 rows over the dais |
| Gargoyle Cathedral | statue gallery | Nave 20 × 38 (elongated); Crossing 28 × 28; Ring r 13–16 | 10 rows |
| Hall of Voices | plain | Colonnade 20 × 34 (elongated); Rotunda, Choir r 13–16 | 8 rows |
| Bone Bridge | poison lake | cavern r 17–20, water r ≤ 11; deck 3 wide, about 24 long; islet r 3–4 | deck 3–5 over the water, roof 6 over the deck |
| Fallen Camp | any dry | r 9–12 | any |
| Worm Nest | worm field | r 10–14; pit r 6 inside r 8 | 8 rows |
| Wager Pit | plain | r 13–16; pit r 6–9, 2 levels down | 8 rows over the rim |

### Writers

- **alcove**: a dead-end niche cut into a cavern's wall, w × d × h (2 × 3 × 4 for a Stillvoice, 2 × 2 × 3 for a Wickling), its floor at the cavern's ground there, dark (counting house, voices, and the audit's spawn spots).
- **obstacle rows**: desks, counters, crates, plinths, buttresses as cells that are not walking cells, written after the floor and before the walk grid is read.
- **dais / pit / terrace**: relief keep zones at fixed levels with stair runs (the existing zone mechanism; the stair rule unchanged).
- **vent**: a flat full node on a walking cell (no hole, so no new height change).
- **lava basin and ember niche**: one Nether lava cell in a floor basin or behind a lip in a wall; they light the place through `R.light` as they are layout lava; the exits proof skips cells no swimmer fits (1 × 1, enclosed).
- **lake span**: the chasm galleries' `span` laid across a poison lake between two mouths, with piers and the islet; the lake's exits written after it.
- **decor nodes** written by the layout: statue, plinth, lectern, desk, coin heap, strongbox, speaking stone, bloom, crate, bedroll, fire ring, banner, rib, bone deck, tally post, brand mark (all `grug_nether:*`, not diggable, never in group `nether_keep`: the layout owns them).

### Proofs

- **occupied** extended: every place holds creatures (its own placements), every spot of a creature is a walking cell, and every interactable's front cell is one.
- **reach**: the 2 × 3 body walks from every mouth of the place's cavern to every interactable's front cell and along the bridge's deck end to end.
- **alcove**: each alcove fits its creature, leads nowhere and opens onto a walking cell.
- **geysers**: every refuge cell lies outside every vent's cloud plus `GAS_REACH`; vents not meant to chain lie farther apart than `LINK`; the existing gas proof per vent.
- **bridge**: every deck edge cell has poison water below with no rock between, or ground at most 2 rows below (no lethal fall); the lake's exits rule with the piers; one walking surface per column of the floor.
- **calm hall**: no place's creature, vent or new worm (a nest's vents) can reach the arrival hall or its doorways (COMPACT's proof, run over the places' spots too).
- **stairs and body**: the existing proofs over the new relief and obstacles.
- A new `N.SCHEMA` and `PROOF_VERSION`, the output pin, and the seed check over many layouts (the counts per kind and form, the share of places that found a fitting cavern, how often a kind fell back).

### Readers

- `grug_mapgen.nether.placements.pois` keeps its name and gains the record above; CAST and the places' runtime read `spots` and `creatures`, nothing else of the layout.
- The altar's position and floor (for the Hall of Voices' pointer) are read from the layout as they are.

## Verification

This lane changed no code and ran no fixture, no engine and no Lua: a design lane. It read the Round 90 plan, the concept, the generator's document and code, the design documents and the creature draft. Names are proposals (Round 90 plan §3.6).
