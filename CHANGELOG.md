# Changelog

What changed in the game, newest first, one entry per development round.
The game shows its version on Help → About; versions count
`0.<round>.<patch>` and start with Round 37 (earlier rounds had none). An
entry that says **new world** needs a world created on that round or later:
some of its changes are part of world generation. From 0.41.0 on, worlds
are kept across versions: an entry that says **map reset** regenerates an
existing world's map from its seed while the characters stay
([upgrade contract](docs/technical/upgrade-contract.md)).

The development record behind each round (lanes, reviews, tests) is in its
round plan, section "Completion", linked from the
[project status](docs/STATUS.md).

## 0.91.1 — fixes after the Nether's release (2026-12-17)

**Nether reset** needed: the Nether's generator changed, so its band is emptied and
generated anew; the overworld map stays and characters keep everything but what the
Nether itself holds (last points). Yokehorn's hall is larger (his plateau grows), and the
places' decor and the Tithe Altar now face the way they were built to: some of them stood
turned before, through a fault in how the generator wrote their facing. The other changes
answer players' reports after 0.91.0.

- **The portal says how to get in.** When it refuses you for Isquarre the Tithe-Eater, the
  hint now adds that he appears at the rift only for players who have reached the finale
  of their faction's story questline, and then always, about five minutes after each
  defeat. A third line names your own next step: "Your next story quest: ‹quest› –
  ‹giver›, ‹settlement› (x, z).", "Continue your story quest: ‹quest›." while one is in
  your quest log, or "Your next story quest opens at level N: …" below that level, N being
  the level at which that quest's giver offers it (40 for each story's first quest); a
  character who already holds the finale gets no such line. Each sentence has a line of
  its own and stays 15 seconds instead of 2.5. The second line is about 150 characters
  long and is not wrapped, so in a narrow window it may run past the screen's edge.
- **Tall crops say how tall they grow:** the seeds of sugar cane (4 blocks), corn and
  bamboo (3 blocks each) gain a tooltip line: "Grows N blocks tall: needs that much room
  above the soil to ripen." Nothing else about them changes: a crop under a lower ceiling
  stays unripe until the ceiling is gone.
- **The Rift Spawn's burst hurts.** It used to be one ordinary swing; now a normal Rift
  Spawn's burst costs a Mage or Priest without armour of its level 70 % of their health
  (1,156 at level 52, 1,510 at level 60), a rare one's 1.4 times that and an elite's 1.8
  times, which can kill an unarmoured Mage. Armour lowers it and a dodge avoids it, as for
  a boss's skill. It hurts **players only**, each once: creatures and NPCs beside it take
  nothing. Its radius and fuse are unchanged. It no longer knocks you back, and a death
  from it now says the Rift Spawn killed you.
- **The Rift Spawn's loot:** an Abyssal Crystal (1 in 2) and a Rough Diamond (1 in 10),
  rolled separately; it no longer drops Slime Gel. A Rift Spawn that bursts still drops
  nothing and gives no experience, and the coin bag is as before.
- **Birds and other fliers keep out of water** (and out of lava): they never spawn in a
  liquid or right above one, stop a node above the surface instead of descending into it,
  whether they wander, attack or flee, and one that ends up under the surface rises
  straight to the air above; one that finds no air within 32 nodes, or is still under
  after 10 seconds, disappears. A flier gives you up once your head has been under water
  for two seconds: it turns to someone else it is fighting, or flies back healed. A
  swimmer at the surface is still a target. Bosses and packs keep their own rules. A
  stunned flier now hangs in the air where it is instead of sinking, anywhere.
- **Locked chests in a claim:**
  - inside an **account claim** whose stone stands, fuelled or not, a locked chest opens
    for every member of the claim and for nobody else, whoever placed it, for opening,
    taking, sorting, its label, its upgrade and digging it. Once the stone is gone, each
    chest answers the character that placed it again. Its hover text still names that
    character;
  - inside an **active personal claim**, a locked chest whose owner has no permission in
    the claim becomes the claim owner's the first time the claim owner uses it (its hover
    text changes with it). A chest of a player with the claim's "interact" or "everything"
    permission stays theirs, until that permission is taken away. A draft or a claim
    without fuel takes nothing over. So a locked chest in the open world becomes the
    property of whoever claims that ground and uses it.
- **Yokehorn:**
  - his **plateau** is larger: 796 standing cells instead of 528 (radius 16 instead of 13,
    each terrace one node wider), with seventeen glowing floor nodes instead of thirteen
    so that it is still lit everywhere; the hall and its lake grew with it, and his
    breach from the lake comes up on the rim as before;
  - **the pour** is smaller and shorter: 13 cells on flat ground (5 across) instead of 25,
    at most 24 cells, and each cell lives 8 seconds instead of 12, so a pool is gone before
    the next pour lands; in the last phase he marks at most **three** players, not
    everyone;
  - **the altar stays reachable:** no pour, furrow or flood writes lava within two nodes
    of the altar, so you can always stand there and pay; at nine minutes the lake still
    takes everything. A marked player standing there pours no lava (the splash still hits);
  - **his lava adds no debt** any more; it still costs 20 % of your health a second.
- **For the server's host:** a Nether reset as in 0.90.0 and 0.91.0 (the band's map blocks
  deleted, `grug_reset_nether` raised). It is the first on a realm whose Nether is played:
  a character standing in the Nether at the next join is moved home, the Ember Waystones
  must be found again, the places' strongboxes and packs and the mini-bosses' items come
  once more, and an offering open at the altar is refunded at the next join. A world on
  0.91.0 takes the Nether reset alone; one on 0.89.1 to 0.90.0 takes it once for all those
  versions; one on 0.89.0 first the migration step of 0.89.1, one on 0.88.0 or older first
  the steps of 0.89.0 and 0.89.1.
- Internal: the feed takes a line's own life (`grug_core.feed`), the death line an actor
  field for a hit without a puncher (`grug_core.death_message`), the locked chest one
  ownership question (`default.containers.locked_access`, `grug_housing.locked_chest_rule`),
  the flight code its liquid rules (`grug_mobs/flight.lua`), the demonic lava's flow its
  own numbers and kept columns (`L.flow`); the generator's `N.SCHEMA` v17
  ([the generator](docs/technical/nether-generator.md)).

## 0.91.0 — the Nether's places, creatures and boss (2026-12-01)

**Nether reset** needed again: the Nether's generator changed (the boss's hall and the
places of interest), so its band is emptied and generated anew; the overworld map stays
and characters keep everything. The second of three Nether versions: it adds three
creature families, places worth finding on every floor, three mini-bosses and the boss,
Yokehorn; the demonic armour follows in the next version. The creatures' and places'
names are working names, and the Nether still has no sound of its own.

- **The portal at the rift opens sooner:** a level 60 character who has defeated Isquarre
  the Tithe-Eater once may go down, from the moment he falls; no quest is needed any
  more, and every member of the group that fought him counts (0.90.0 asked for the
  finished quest; who turned it in still passes).
- **Places of interest, four on every floor** (32 a Nether), each a cavern with a purpose,
  its own creatures and, mostly, faint glowing rock beside what matters:
  - **Sulphur Geysers:** vents burst in turn on a clock (every 6 to 10 s; motes rise over a
    vent 1.5 s before). Cross from refuge to refuge to the **sulphur bloom**: for ten
    minutes a gas burst costs you half (**Sulphur-cured**). Creatures are never hurt by it.
  - **Counting House:** a strongbox gives each character **3 branded coins** once per
    house and Nether reset, and its opening calls an audit of Wicklings from behind the
    counter that goes for you (they drop no coins).
  - **Gargoyle Cathedral:** rows of statues on plinths, some of them living Latchstones;
    the lectern gives **Stone Ward** for ten minutes: a Bankbreaker's charge and gust carry
    you half as far.
  - **Hall of Voices:** Stillvoices behind buttresses over a sunken pool; once they are
    dead, the speaking stone gives **Voice Ward** for ten minutes: a Stillvoice's first draw
    breaks on you.
  - **Bone Bridge:** a railed deck of bone over a chasm to an islet (some end there as a pier);
    nothing throws you off it.
  - **Fallen Camp:** the supply pack of a lost party gives each character once torches,
    one or two healing potions and a coin, with a line of their journal.
  - **Worm Nest:** seven or eight brood sacs on its rim ripen 20 to 30 s after you arrive
    and become new buried worms (at most nine worms a nest); burst them first. A sac and
    a worm that came from one give nothing: no coin, no loot, no experience. A killed sac
    is back after five minutes. A buried worm shows almost nothing on the floor.
  - **Ember Waystones**, one on every second floor: stand at one to discover it; the
    arrival hall's waystone and the other Ember Waystones then take you there and back.
    They are listed nowhere else, and a Nether reset forgets them.
- **Three new creature families**, level 65, one branded coin each, back after ten
  minutes; every one warns before its move ("!!" in its name tag, marks on the floor):
  - the **Latchstone**, a gargoyle that sits as a statue: at three nodes nothing tells it
    from stone, but a torch within four nodes makes its slit glow. Walk past it and it
    wakes, leaps behind you and lands with its nape open;
  - the **Bankbreaker**, a winged demon: a charge down a marked lane and a gust that throws
    you four nodes aside (two under Stone Ward), never into lava, water, a chasm or off an
    edge;
  - the **Stillvoice**, a grave woman in a closed coat: her palm pales, a line names you,
    and she draws you up to three nodes toward her, then drains you; a companion's hit or a
    pillar between you breaks it.
- **Three new mini-bosses**, elite encounters of level 65 like the Cradleback (ten coins to
  each player of the fight and, once per character and Nether reset, an item; back after
  30 minutes), each holding one place of its family: the **Lintel Wardens**, a pair of
  gargoyles whose glowing seam burns whoever stands in the line between them; the **Widow
  of Echoes**, whose draw comes a second time from one of her side masks; the **Plumb
  Collector**, who lowers a brass weight onto a marked player and throws with his gust.
- **The Tithe Altar and Yokehorn.** The lava's course down from the arrival hall ends in
  the altar's long hall: a beach, a narrow path over a lava corridor, and a plateau in a
  lava pool with the altar on its far rim; no creature lives there. Offer **40 branded
  coins in one stack** at the altar: six seconds later the path turns to crimson demonic
  lava and everyone on the plateau is sealed in, of either faction. **Yokehorn**, a huge
  demon with a double axe, climbs out of a lava column, surprised to find you instead of
  his coins. He is level 70 and built for four players, but more may come (he does not grow
  stronger, his Bailiffs a little). He sweeps his axe, marks players for a pour of lava that
  flows down the plateau's terraces, charges and leaves a burning furrow, wades into the
  lake to breach beside the most indebted player, and keeps a **debt** on everyone he hits
  that he collects every 30 s (every 20 s in the last phase). Pay your debt at the altar: a large payment bares his brand,
  and for five seconds he takes half again as much damage. At nine minutes the lake climbs
  the plateau. A kill gives each player of the fight two items of item level 70, always of
  gold quality (once a day per character); a wipe spends the coins, and the altar is ready
  again once the lava has drained. A crash or a restart in the middle gives the coins back
  at the next join. At the offering every torch in the hall's arena goes out, and none can
  be placed there until the altar is ready again.
- **More light below:** glowing rock now also lies here and there in the floor of the
  ordinary caverns and beside every place's key spot, and the boss's plateau has thirteen
  glowing nodes; about half of the ground still stays dark, and a glowing floor node still
  burns a player who stands on it.
- **For the server's host:** the same as 0.90.0's Nether reset (the band's map blocks
  deleted, `grug_reset_nether` raised); a world on 0.90.0 takes the Nether reset alone, one
  on 0.89.1 or 0.89.2 takes it once for both versions, one on 0.88.0 or older also the
  migration steps of 0.89.0 and 0.89.1 first.
- Internal: the demonic lava's writer and its load-time sweep
  ([nether-demonic-lava.md](docs/technical/nether-demonic-lava.md)), the altar's arena
  ([nether-altar.md](docs/technical/nether-altar.md)), Yokehorn on the bosses' skill kit
  ([nether-yokehorn.md](docs/technical/nether-yokehorn.md)), the hall and the places in the
  generator (`N.SCHEMA` v12, [the generator](docs/technical/nether-generator.md)), the
  families and mini-bosses (`grug_mobs/nether_families.lua`, `nether_minibosses.lua`), the
  places' nodes and logic (`grug_nether/place_*.lua`, `places.lua`), the Ember Waystones'
  circle in `grug_home`, ten original B3D models (eight creatures and two statues).

## 0.90.0 — the Nether, first version (2026-12-01)

**Nether reset** needed, a new kind of upgrade: the band below the world is
emptied and generated anew, while the overworld map stays and characters keep
everything (last point). The first of three Nether versions: this one builds
the place, its dangers, the way in and three of its creatures; the boss, the
other creatures and the demonic armour follow in the next two versions. The
creatures' names are working names, and the Nether has no sound of its own
yet (the ordinary cave ambience plays there).

- **A cave land below the world.** Under a band of indestructible border
  rock (y −5072 to −4993) lies the Nether: a labyrinth of caverns and tunnels
  cut into dark brimstone on eight floors, with lava lakes and channels,
  poison lakes, statue galleries, worm fields, sulphur grottos with gas,
  plains and about 28 chasms crossed by rock bridges, never two
  caverns of a kind side by side. About 475 caverns packed close: most ways
  between two caverns are a few nodes of rock, a third of them mere openings,
  and a floor is about 400 nodes across. Its floors are uneven, every rise a
  stair; stairwells of two flights at the caverns' rims join the floors, and
  the lava's descents and drop shafts into poison lakes lead down too. It is
  generated while you explore and gets a new layout at every Nether
  reset.
- **The way in:** a portal stands 30 to 44 nodes from Isquarre the
  Tithe-Eater's spot at the rift, placed the first time a player comes near:
  a frame of charred cut stone five nodes wide and four high round a pane of
  banked embers, with a keystone at the lintel's middle. A right-click takes
  a level 60 character who has finished the quest against Isquarre down to
  the Nether's **Arrival Hall**; anyone else is told what is missing. Never
  in combat, and nothing travels as a party; a rider is dismounted first. You stand
  still until the hall is ready. Nobody can wall the portal in: its ground takes no digging,
  building, flowing liquid or falling sand.
- **The Arrival Hall** is the highest cavern, with four exits. It is
  friendly territory for both factions and the respawn point after a death
  anywhere in the Nether; no creature enters it. Its portal leads back up to
  the rift. Its **waystone**, "Arrival Hall", is hidden in every list until
  you have stood at it; from then on it is part of your faction's network,
  so you travel there from any waystone or your Claim Stone without the
  portal. Return Home works below as everywhere. Each way out refuses while
  you are in combat, the ordinary check (while a creature fights you, 5 s
  after any other hit, 10 s after PvP contact), and Return Home also while its
  30-minute cooldown runs; the PvP flag is not asked.
- **Its rules:** the whole Nether is contested and flags every player for
  PvP; the hall ends the location flag for both factions (contact and the
  button still keep it for 60 s). Nothing can be dug or built: the only
  thing anyone places is a torch, and anyone may take any torch, the hall
  included. No horse, no flying mount (a summon is refused, a ride ends at
  the border); boats work. Both maps are blank ("No map here: the Nether is
  uncharted."), no party member shows across the border, and the location
  line says "The Nether" or "Arrival Hall". No ordinary creature spawns or
  arrives from the depths below the border; the deep contested land and the
  sixth tier's mining end at the border rock.
- **Dark, hot and poisonous:** darkness prevails (a torch gives 12), with no
  sun, moon or stars and a near-black fog (the hall's a little warmer). Here
  and there in walls, roofs and floors a node of **glowing brimstone** gives a
  faint light, a little more of it beside the ways out and in the
  stairwells, so a room's shape shows; about half of the ground stays dark.
  Glowing brimstone in a floor burns a player standing on it, 5 % of the
  health a second; creatures do not mind it. Nether lava never flows and burns like
  lava, 20 % of your health a second. Green poison water costs a swimmer 5 %
  a second; a boat floats on it, and its rider takes nothing. Every lake,
  pool and lava channel has low shelves of rock at its surface, the only
  place a swimmer climbs out, and every point of a poison lake lies within
  12 nodes of one. Sulphur gas hangs in clouds: fire sets a cloud off (a
  torch, lava beside it, or a Wickling), and the burst costs every player in
  it a quarter of the health (creatures take nothing), runs on through the
  clouds linked to it, throws the torches in its reach down as items and
  grows back after 30 s.
- **Boats everywhere:** damage from the place (lava, poison water, drowning,
  suffocation, a gas burst) no longer throws a boat's rider out; an attack
  still does. Mounts keep their rule: any damage dismounts.
- **The way to follow:** lava always flows away from the hall. Its channels
  branch down from the hall's pool to several lava lakes: one course runs
  down to the deepest lava lake, whose plateau is kept for the boss's altar,
  and the others end at other lava lakes; following the lava upstream always
  leads back to the hall. Nothing else shows the way.
- **Three creatures, level 65, in every cavern but the hall**; where worms lie,
  a Wickling pack mostly stands with them:
  - the **Suturemaw**, a worm rooted in its vent, lies **buried**: only its
    broken rim shows on the floor, and nothing can see, target or hurt it.
    Come within about 11 nodes in its sight and it breaks out, and every worm
    of its cavern that sees you comes out with it. It turns to follow you and
    spits a homing shot of venom without warning about every 8 s (2.5 times
    its hit, with poison) whenever no rock blocks its line; stepping aside
    does not shake the shot, a dodge does. Out of the ground it takes full
    damage. With nobody left in
    reach it sinks back under, whole again;
  - the **Wickling**, a small runner in packs of 2 to 5: in a fight, standing
    in gas, it crouches and its fuse burns for about 2 s inside an orange ring
    on the floor, then sets the cloud off; pull it out of the gas or leave the
    ring;
  - the **Cradleback**, the worms' brood mother, an elite mini-boss at one or
    two places a floor: the worm's homing shot, then her clutch: her needle
    rises, a line names her target, and the groove he stands in and one
    beside it, laid toward him wherever he stands, light up orange; 1.65 s
    later two eggs sweep both grooves across their whole width and crack into
    poison at the far end for 5 s. The third groove stays dry, and from her
    open side she takes 1.5 times the damage for 2 s. No root, slow or stun
    holds her.

  A creature reaches into the caverns and ways around it, within its range
  (24 nodes for the worms' shots, 20 for hers), but never into the Arrival
  Hall. A hit on a creature that cannot reach you does nothing ("Out of its
  reach"), and a player rock shields from every strike is given up for 15 s
  ("It cannot reach you here"), with the creature healed when nobody else is
  there. Cleared places come back after 5 minutes (worms), 10 (packs) and 30
  (the Cradleback).
- **Branded coins:** each Suturemaw and Wickling drops one, a Cradleback
  gives ten to each player her kill credits, and once per character and
  Nether reset she also gives an item of the boss-drop band (item level 65,
  gold half the time). Traders never buy the coins: they will pay for the
  boss's summoning.
- **For the server's host:** the hosting platform runs the Nether reset
  with this upgrade (upgrade contract §6): with the server stopped it deletes
  the Nether's map blocks (every block with `posy <= -313`), raises
  `grug_reset_nether` and starts the server. No backup and no tool run
  belong to it alone; a world still on 0.88.0 or older also takes the
  migration steps of 0.89.0 and 0.89.1 first. Later Nether resets run the
  same way, on the operator's word. At the next start the game throws the
  old Nether's state away and lays out a new one; a character who logged out
  down there is sent home at its next join and keeps everything. A start
  whose setting was raised without the delete stops itself and names the
  repair (from the second Nether reset on; at this upgrade the game cannot
  see a missing delete); a delete without the raise is reported at every
  start until a whole reset is run.
- Internal: the zone (`grug_core/nether.lua`, `place_at`), the reset
  (`grug_core/nether_reset.lua`, declaration schema 4 with `nether_reset` and
  `nether_band_posy`), the generator (`grug_mapgen/nether/`: layout,
  rasterizer, walk grids and the proofs every layout passes,
  [the generator](docs/technical/nether-generator.md)), the nodes and hazards
  (`grug_nether`: rock, the glowing rock, lava, poison water, gas, the torch rule;
  [hazards](docs/technical/nether-hazards.md)), the portals and the hall's
  waystone (`grug_nether_portal`, `grug_home.register_waystone`), the cast
  (`grug_mobs/nether_cast.lua`, `nether_mobs.lua`, `nether_places.lua`, three
  original B3D models with their clips).

## 0.89.2 — the Expedition bosses reworked (2026-11-29)

Compatible with 0.89.1: no map reset, no new world, nothing for the host to
do. The three Expedition bosses were large health pools on borrowed bodies;
each now has a body of his own and a fight whose skills ask the party to move.

- **Bodies of their own:** Flintback is the Seam Mantle, the seam's last face
  on four feet with flint slabs across its back and a streak of gold down its
  flank, which folds into a shell to roll; Auditor Nemm the Ledger Clerk, a
  dead clerk reading the payroll book in his palm; Duewarden the Walking Die,
  a walking coining press with a square jaw and furnace slits. They keep their
  painted colours, without the elite's gold tint.
- **A warning in the middle of the screen:** a skill the party must answer is
  announced by one line near the middle of the screen, just under the red
  notice line, for about 3 seconds, with the dragons' wind-up growl, to the
  players of the fight only, for example "Auditor Nemm stares intensely at
  <name>." A boss uses one skill at a time, at least 2 seconds apart, and
  stands still while he winds one up.
- **Mistakes are expensive, never an instant death:** a skill that hits costs
  a large share of a player's health (dodge, armour and shields count) and
  hits each player once however many of its areas they stand in. A healthy
  player without gear survives any one skill; two in a row without a heal
  can kill a Priest without gear.
- **Flintback** (The Stilled Seam) throws rocks and fights in melee as
  before, and his stop leaves room for his snout. *Rockfall*, every 18 s:
  "The dome groans above Flintback.", he stamps, a ring lies under each
  player and one more on his floor, and 1.5 s later a rock falls into each.
  *The roll*, after 12 s and then every 25 s: "Flintback curls up and turns
  toward <name>." (the player farthest from him); for 2 s his straight line
  glows on the floor, then he rolls it fast until a wall, a drop, lava or his
  court's edge stops him. Whoever is in his way is hit hard and thrown
  aside; then he stands dazed for 1.5 s. He no longer has the elite's frontal
  wind-up. Health: 6 times an elite's (was 8).
- **Auditor Nemm** (The Second Shift) still fights at range with the same
  numbers, but hurls glowing brands instead of arrows, and his marked spot
  every 12 s stays as it was. *Wage brand*, every 20 s: a player other than
  his current target carries a gold ring and the "Wage brand" icon for 4 s,
  named in the warning line; then it bursts on everyone within 3 nodes. A
  carrier who walks away from the others takes much less. *Shift change*, once
  at half health: "Auditor Nemm rings the shift bell.", and two Buried Miners
  come down from the galleries. Health: 9 times an elite's (was 14).
- **Duewarden** (The Last Mint) keeps his frontal slam, now the *die strike*:
  where it lands a glowing brand lies on the floor for 20 s and burns whoever
  stands on it, so the tank moves him. *The press*, after 20 s and then every
  30 s: "The eyes of the press flare up.", and 4 s later heat sweeps the hall
  and hits everyone either eye of the press can see: the four columns are the
  cover. *Dues*, at 70 % and 40 % health: "Duewarden calls in what he is
  owed.", and Ember Wisps join until two are alive; each living one makes his
  blows 20 % harder and lights one more furnace slit. Health: 9 times an
  elite's (was 14).
- **No root, slow or stun on a boss:** a root, a slow or a stun from a player
  (Ice Nova, Ice Wave, Cold Spark, Winter Field, Hamstring, Halt, Snare Shot,
  Charge) no longer holds, slows or stuns any boss: the Expeditions' bosses,
  the kings and Generals, the dragons and the rift's boss. The hit still deals
  its damage and every other effect. The kings' royal guards and the Generals'
  bodyguards can now be stunned by Charge, and every other mob, adds and
  elites included, is rooted, slowed and stunned as before.
- **Adds belong to one attempt:** the miners and wisps give no experience,
  drop nothing and change nobody's credit; a wipe, a reset and the boss's
  death remove them, and the next attempt calls its own. A reset also takes
  back every pending ring, mark and brand and cools Duewarden.
- **Fight lengths** (modelled, at the Expedition's own level / at 69):
  Flintback about 1.5 / 3.6 minutes, Nemm about 1.9 / 4.4, Duewarden about
  1.6 / 3.8; the time spent dodging is not in Flintback's and Duewarden's
  models, and in Nemm's only as his skills' step-outs. The numbers are first
  values for testing.
- Internal: the skill clock, the warning line and the charge in
  `grug_mobs/boss_kit.lua` (the line in `grug_core.warning_line`, the sound
  event `boss_warning`), what a skill asks of its Expedition in
  `grug_expeditions/boss_skills.lua` (fight players, hits, strikes, the
  player mark, the floor brand node `grug_expeditions:floor_brand`, adds,
  sight, named places), the bodies in `grug_mobs/boss_bodies.lua`, each boss
  in a file of his own (`flintback.lua`, `auditor_nemm.lua`,
  `duewarden.lua`), a `collide` flag for particles, and new named places in
  The Second Shift's and The Last Mint's templates.

## 0.89.1 — no more pockets beside the arena halls' stairs (2026-11-29)

**Migration** needed: the server's host runs the migration tool once on the
stopped world, as for 0.89.0. No map reset, no new world.

- **Arena halls:** in each of Breach Road's halls the lower stair left a gap
  one block wide toward the wall, and the pillars split it into two pockets a
  player could drop into and only leave with Return Home. Beside the landing
  the gap is now filled up to the landing, so the landing reaches the wall;
  beside the steps it has a floor one block high, level with the lowest full
  step, from which one jump brings you back onto the stair.
- **For the server's host:** stop the server, back the world up, run
  `python3 tools/migrate.py --world <world directory>` from the new version's
  checkout and start it. The game then rebuilds the two halls once more, as
  after 0.89.0 (a few seconds per hall). A world still on 0.88.0 or older
  takes 0.89.0 and 0.89.1 in the same update and rebuilds the halls once.
  A character who logged out in a pocket beside the steps stands on the new
  floor and jumps out; one beside the landing joins inside a block, where it
  suffocates: it gets out with Return Home, or dies and respawns if that is on
  its cooldown.

## 0.89.0 — effect timers on the icons, the shield bubble, home names, the arena's balconies (2026-11-28)

**Migration** needed: the server's host runs the migration tool once on the
stopped world (last point). No map reset, no new world. The arena's two halls
change in place.

- **How long an effect still runs:** every effect that runs out now darkens
  its icon in the status row clockwise from twelve as its time passes, like
  the hotbar's cooldowns, until the icon is fully covered when it ends. The
  caption under the icon stays as it was: the shield shows its points, every
  other effect its countdown. A refreshed effect starts over; effects without
  an end (a mount, the territory) and Scorched and Dragon's Wrath, which last
  as long as their cause, stay uncovered. After a login the potion cooldown,
  the Deserter's Mark and the guild effect start uncovered.
- **A shield you can see:** while any shield is up, a half-transparent egg
  with fine, irregular veins surrounds the player: gold for the Priest's
  Shield, blue for the Mage's Rime Mantle and white to light grey for every
  other (Hold Ground, Unbroken, Parry, Close Dance, Last Light). With several
  shields it takes the colour of the one cast last, and there is only ever one
  bubble. It goes when the last shield is used up or runs out, and on death.
  You do not see your own in first person; other players and your
  third-person view do. It glows a little at night.
- **Your home by name:** the Waystones list shows your home's name instead of
  "Your Claim Stone", and so does the map's waypoint marker; the home marker
  reads "Your home: <name>". Without an active stone the greyed "Your Claim
  Stone" stays. The Waystones and Expeditions tabs' buttons now stand in one
  column.
- **Balconies on the arena's halls:** in Breach Road each faction's hall has a
  stair inside that climbs by half steps, without a jump, to a roofed balcony
  at roof level above a gate, facing the road: room for two rows of six
  spectators, the Accord's in pale sandstone and slate, the Throng's in timber.
  Stair and balcony are your faction's ground like the hall; the flag rules
  are unchanged. An invisible wall closes the balcony's open side: you can
  stand on the parapet rail and watch, but nobody walks, jumps, falls or flies
  through it, nobody aims a shot, a heal or a spell through it, and mobs do not
  see through it. Area effects still reach through it, as through every wall,
  and a homing shot already in flight still follows its target. The hall's
  roof and the balcony's roof stay contested: a flying mount may land there.
- **For the server's host:** stop the server, back the world up, run
  `python3 tools/migrate.py --world <world directory>` from the new version's
  checkout and start it
  ([updating a hosted world](README.md#your-own-world-or-server),
  [upgrade contract](docs/technical/upgrade-contract.md#59-a-protected-composition-rewritten-online)).
  Without the tool the start is refused and names the step. The tool only
  marks the world. In the first seconds after the start the game rebuilds the
  arena's two halls inside their fixed boxes and checks them (up to about 5 s
  per hall measured). No player can build on the arena, so nothing of a player's
  is lost; anything an administrator built inside a hall's box is replaced. A
  character who logged out where the new stair now stands joins inside a
  block, where it suffocates: it gets out with Return Home, or dies and
  respawns if that is on its cooldown. An older
  world moves to 0.89.0 in one update, crossing every map reset and step in
  between.
- Internal: the cover frames in `grug_core/status_icons.lua`, the bubble in
  `grug_core/shield_bubble.lua`, the node `grug_mapgen:arena_barrier` with a
  `core.raycast` wrapper in `grug_mapgen/world_nodes.lua` so every server ray
  stops at it, the friendly boxes in `breach_layout.lua`, the rewrite in
  `grug_mapgen/hall_rewrite.lua`.

## 0.88.0 — player feedback: knockback, the Character page, potion bottles (2026-11-27)

Compatible: no map reset, no new world, nothing for the host to do. This
round answers a batch of player feedback.

- **Knockback belongs to the attack.** How far a hit pushes you no longer
  depends on its damage or on anyone's level (from level 20 on almost every
  mob hit pushed equally hard).
  - A mob's melee and area hits push by its family's weight: none (critters,
    bats, wisps, oozes), light (rats, foxes, goblins, skeletons), medium
    (wolves, big cats, outlaws, zombies, spiders, boars, every guard and
    person) or heavy (bears, apes, tigers, crocodiles, treants, golems). An
    elite pushes a quarter more; the named rares and the bosses have their
    own push.
  - Arrows, bolts, thrown rocks, mud balls, hex bottles and breath push
    nothing.
  - Pushes do not add up: several wolves hitting at once push you about as
    far as the strongest of them. Every push is level with the ground with a
    small lift, so none drives you into the floor.
  - Player melee in PvP pushes a small fixed amount, whatever the weapon.
    Riders are not pushed. Some boss attacks push less than before (a King's
    Shatter).
- **The Character page's Stats mode is new.** The stats stand in a list,
  name left and value right: Maximum HP, Maximum mana (or rage), Strength,
  Intelligence, Dexterity, Armor, Dodge and Crit. Hovering Strength,
  Intelligence or Dexterity shows what it does for you. A click opens a
  scrolling detail box on the right: first what the stat does, then, smaller,
  where the value comes from (one line per source, such as your level, your
  class or each piece of gear by slot and name), then the rule. HP shows its
  calculation (base × class factor × (1 + the percentages of gear, talents
  and effects)), mana the same without the class factor, and Armor shows its
  damage reduction against
  enemies 5 levels below you, of your level, and 5 and 10 levels above. The
  page opens on Maximum HP. The Damage reduction row is gone (it is in the
  Armor detail). The cloak picker sits under the character model in every
  mode. A Scout's "Quiver N/500" is one line, with Home on the same row.
- **Every potion has a bottle of its own.** Each of the ten potion and elixir
  families (Healing, Mana, Vigor, Focus, Precision, Stoneskin, Antivenom,
  Swiftness, Cave, Deepwater) and the merchant's healing potion has its own
  picture, a bottle with its family's emblem. The tier shows in the bottle
  and its stopper: earthenware with a cork or wax (tiers I–II), blown glass
  with a silver disc or a gem (III–IV), cut crystal with a winged clasp or an
  amber sun (V–VI). The potion cooldown icon shows the merchant's bottle and
  the alchemist's sign the Healing Potion I. The old tinted flasks are gone.
- **Gathering in enemy land:** in the other faction's home territory you may
  now gather herbs, spices, apples, berries, wild crops, mushrooms and the
  other wild cooking and alchemy sources, and dig grass, ferns, flowers and
  small ground plants, by digging or right-click picking. Trees, leaves,
  blocks, ore and soil stay protected there, and so does building: you
  cannot place anything, not even into grass. Roads, villages, camps, towns,
  guild rooms and claims refuse as before. The Alchemy gate on the healing
  herbs still applies.
- **Quest markers show what is worth the walk:**
  - a giver whose quests for you are all 10 or more levels below yours shows
    a grey "!"; story quests never turn grey;
  - a quest you cannot take yet shows no marker any more (the grey "soon"
    "!" is gone); the giver's dialog still names the level of the next
    quest;
  - "ready" (yellow "?"), "in progress" (grey "?") and the story colour stay;
    a quest in progress shows before a grey "!". The head marker, the
    minimap and the map agree, and Help says so.
- **Professions advance on the level-up:** a profession whose crafts for the
  next tier are done advances as soon as your character reaches that tier's
  level, with the usual message, sound and new Basic recipes, without
  another craft. A character that was waiting for this advances at its next
  login. The Crafting tab says "Capped by your level: tier N comes at level
  M.", and the craft message names the level too.
- **Faster Swiftness and Sprint:** the Swiftness Draught gives +30 % movement
  speed for 5 s (was +10 %), and Sprint's cooldown is 180 s (was 300 s;
  +50 % for 10 s as before). Together they stay at Sprint's top speed.
- **One map filter less:** the PvP filter is gone. The fortresses, the
  Battlegrounds war camps, the camps under construction and the arena are
  under Places; a war camp's tooltip reads "War camp and mining camp:
  <name>".
- **The "Prepared … Mixture" items leave the game:** one still in a chest or
  stand becomes a glass bottle.
- Internal: the knockback numbers live in `grug_core.KNOCKBACK`, the weight
  classes in `grug_mobs/knockback.lua`; the gathering exception in
  `grug_gathering/territory.lua`; the stat sheet in
  `grug_inventory/stats.lua`, with per-slot sources from
  `grug_items.get_equipment_slot_sources`.

## 0.87.0 — Recording roads in housing areas (2026-11-22)

Compatible upgrade from 0.86.1. The world records which housing-area chunks its
roads already occupy. An offline study checks how future roads could spare chunks
where players placed homes. The first map after the scheduled full reset uses the usual
roads and claims.

## 0.86.1 — the Account page names the website's way to a link code (2026-11-22)

Compatible: no map reset, no new world, nothing for the host to do. A world
on 0.83.0 or 0.84.x still takes 0.86.0's map reset on the way.

- **Account page:** step 2 now names the website's real way to a link code:
  sign in, choose "Add character", then "Link with a code". In 0.86.0 it
  named a button "Create Character" that the website does not have. The
  code is still valid for 10 minutes, and linking with the character's name
  and password still works.

## 0.86.0 — the account Claim Stone, home names and the claim preview (2026-11-22)

**Map reset** needed: road cuts into hills take a new shape, so an existing
world's map is generated anew from its seed. Characters keep their level,
gear, inventory, money, quests, professions, mounts and waypoints, as in
every map reset; their position and home claim go with the old map, and the
containers in a claim come back through the Claim Stone's Belongings tab.
Every claim ends with this reset, personal and account claims alike. A
world on 0.83.0 or 0.84.x takes 0.85.0's reset and this one as one. No
migration step of its own.

- **The Claim Stone's preview shows the map's squares** (the known issue of
  0.85.0 is fixed). While you hold a Claim Stone of either kind, the
  minimap shows the squares of the map's grid:
  - every square that cannot be claimed in red, a faint line on every
    square's edge, the claims framed as without the stone, and the square
    you stand in framed in green, green inside too when it is free;
  - a line left of the minimap, on a dark box, about the square you stand
    in: "This square: free to claim", or why not, for example "This square:
    a road runs through it" or "This square: too near a quest place";
  - the quota per square: a square that would put more than half of a
    quest creature's ground under claims turns red and its line names the
    creatures' area, while a square with a smaller share of the same ground
    can stay free;
  - every placement and removal, by anyone, shows at once.

  A square shown free is never refused for the square's own sake; a stone
  can still be refused on its outermost row of nodes, below y −100, when
  the 3 × 3 × 3 space above it is not empty, or while your own stone stands
  elsewhere, and the refusal says why. If the world's claim map failed to
  build, every square is red and the line says that no Claim Stone can be
  placed. The old red per column and the square centred on you are gone.
  The stone's text, the Housing Steward and Help (a new **Housing** heading
  on the Basics page) describe the square and its rules.
- **The Account Claim Stone: one home for an account's characters of one
  faction.**
  - **Choosing:** the Housing Steward shows two columns, the personal
    **Claim Stone** (a home of your own) and the **Account Claim Stone**;
    either stone needs level 20. The account stone needs the character linked to an account on
    grudgelands.com/play (the Account tab); without one, the Steward says so
    in its place. A character with a placed personal stone picks it up
    first; a personal stone you carry vanishes when you choose the account,
    and the Steward asks you to confirm.
  - **Before the home stands,** every character that chose it gets an
    Account Claim Stone and may place it, but only one can be activated: at
    that moment the other placed stones of that account and faction crumble
    and their characters are told, and an account stone still carried
    crumbles when its character tries to place it ("Your account's home
    already stands: this Account Claim Stone crumbles."). **Once it
    stands,** a character joins it at the Steward ("Join your account's
    home") and gets no stone.
  - **Every member owns it in full:** opens its stone, fuels it, gives
    others access, picks it up, renames it and sets it as its own travel
    home ("Set as home", per character). The stone's form is headed "Your
    account's Claim Stone" and lists its owners. A character of the same
    account with a personal stone has no rights there unless the access
    list names it. A visitor's right-click reads "Account Claim Stone of"
    and the home's name.
  - **Leaving** only at the Steward, never while your own placed stone is
    still unactivated, and never as the last member of a standing home: the
    last one picks the stone up instead. A character that leaves may take a
    personal stone; its account stones vanish and its travel home there
    falls back to the innkeeper.
  - **Losing the link:** a member that is unlinked on the website, whose
    account leaves the website's list, whose faction an admin changes or
    that is deleted leaves the same way. When the website's list takes the
    last member, the home is not removed: it stands without an owner,
    protects while its fuel lasts and cannot be refuelled, then it is an
    empty stone that anyone with a pick can dig, like any claim whose owner
    stopped fuelling it. A character of that account and faction can join it
    at the Steward, owns it again and may refuel it; such a character is
    told at its login. The deletion of the last member, an admin's faction
    change of it, a pick-up and an admin's `/claim_remove` end the home at
    once.
  - **Belongings:** an account home's Belongings tab belongs to the account
    and faction: every member sees it and takes from it, and what one takes
    is gone for the others at once. A character's own waiting belongings
    move there for good when it joins. They stay the account's when the
    home ends and show again in the next account home of that account and
    faction.
  - The Account Claim Stone is soulbound like the personal one: dropping
    it destroys it, and while the home does not stand the Steward gives a
    new one.
- **Home names:** every home has a name, at first "<character>'s Home"
  after the character that placed its stone. An owner (in an account home
  every member) renames it on the stone's form, below the fuel: 1 to 24
  letters A–Z, digits, spaces, ' and -, not starting or ending with a
  space. The name shows with a house icon in the banner when you enter, in
  the line under the minimap, on the Map tab's "Current:" line and in the
  protection hint ("<home name> – protected"). Everybody reads the same
  name, the owner too: "Your Home" is gone. A visitor's right-click on a
  personal stone still names its owner.
- **The Claim Stone's new look:** a small house inside its block, its door
  turned toward you when you place it: one terracotta gable with a chimney
  for the personal stone, two slate gables for the account stone, in the
  world, in the hand and in the inventory. Only the fuelled stone gives
  light, brighter than before (level 8); an empty stone, its windows
  shuttered, and a placed stone not yet activated, pale and
  half-transparent, give none. The map's marker stays the claim icon.
- **The Account page, "The Charter":** a framed panel with the crest and a
  column with the steps.
  - **Before linking** the panel shows "Every linked account gets" and up
    to four rewards the website names for every linked account, each with
    its icon and name; with none named, only the crest. The column says how
    to link: open the website (**Open website**), sign in and press "Create
    Character" for a code valid for 10 minutes (or link there with the
    character's name and password), and enter the 10-character code with
    **Check code**; then **Confirm link** or **Cancel**. The rewards shown
    there are only shown: a character gets a reward only from its own
    account.
  - **Linked:** the panel names the account; the column lists "Your
    rewards" with where to use each, and how to reach a website
    administrator to unlink or for a missing reward.
  - A change of the website's setting shows on an open page at once. Help's
    website-account paragraph no longer says that every account gets the
    Cheer emote.
- **Road cuts fade into the hillside:** where a road is cut into a hill
  that rises faster than its cut slope, the cut used to end 24 nodes from
  the road's edge in a vertical wall, on some hills dozens of nodes high.
  Now the cut's face rises to meet the natural ground at that line, 24
  nodes out, so no wall is left there. The roads' routes do not change.
  **Not a gentle bank:** on a steep hillside the cut's outer part is a rock
  face at least as steep as the hill, beside a deep cut up to about 12
  nodes up per node, and the soil slope of the first six nodes beside such
  a cut, about one node up per node before, can rise 3 to 6 nodes per node.
  A later version reworks how roads are planned.
- **What the reset does to homes:** every claim ends, a placed but
  unactivated stone included, and its stone does not come back; carried
  stones stay. The containers in a personal claim wait in its owner's
  Belongings tab (in a world from before 0.85.0, those of the old
  101 × 101 square), those in an account home in the account's, and those
  of a placed Account Claim Stone not yet activated in its character's,
  which moves them to the account at its next login. A member of an
  account home stays a member and gets an Account Claim Stone at the
  Steward; everybody else gets a personal one there. The travel home falls
  back to your innkeeper.
- **Server admins:**
  - Stop the server, back the world up, run
    `python3 tools/migrate.py --world <world directory> --map-reset` from
    the new version's checkout (it packs every claim's containers, for an
    account claim under its account and faction), empty the map, raise
    `grug_reset_world` and start it
    ([updating a hosted world](README.md#your-own-world-or-server),
    [upgrade contract](docs/technical/upgrade-contract.md#35-the-pre-reset-pass)).
  - The first start on the new map builds the claim map (about 25 s, as
    since 0.85.0) and renders the world map's base once more (about 12 s:
    its code changed); the old Claim Stone overlay tiles
    `grug_map_claim_*` are deleted from the world folder.
  - `/claim_name_reset <player> | here` (the `server` privilege) gives a
    home its default name again; `/claim_remove <member>` removes an
    account home.
  - The realm now reports the capability `rewards.defaults` to its
    website, which may then send the list of rewards every linked account
    gets (`default_rewards`, [contract](docs/technical/web-accounts.md)).
    Nothing to set up in the game.
- Internal: the claim record's `kind` and `name` are in use (an account
  claim's owner is `account:<account id>:<faction>`); a member's record
  is `v2|member|<owner text>`; an account's belongings are stored under
  `recovered:account:…` and `packed:account:…`; the Claim Stones are node
  boxes facing the placer (`4dir`); the new items and nodes are
  `grug_housing:account_stone`, `_empty` and `_draft`
  ([housing](docs/design/housing.md), [upgrade contract](docs/technical/upgrade-contract.md)).

## 0.85.0 — the arena Breach Road and claims by map chunk (2026-11-22)

**Map reset** needed: the arena Breach Road joins world generation with the
middle road running through it, and a housing claim becomes one square of
the map's chunk grid, so an existing world's map is generated anew from its
seed. Characters keep their level, gear, inventory, money, quests,
professions, mounts and waypoints, as in every map reset; their position and
home claim go with the old map, and the containers in a housing claim come
back through the Claim Stone's Belongings tab. Every claim ends with this
reset: none is moved or converted. No migration step of its own.

- **Breach Road,** an arena on the middle road near the centre of the map,
  in the Battlegrounds (The Broken Causeway and The Shattered Line). World
  generation picks its site on every world, within 200 nodes of the centre,
  on dry land that needs little levelling close to the road's natural
  course, and blends the levelled ground into the land around it. The
  middle road between Highcourt and Gor Drazhak now runs straight through
  the arena, so its course changes and roads that join it may move with it.
  - **What you find there:** the road at the bottom, ruined galleries three
    nodes up, and on each side a hall and a lookout six nodes up, joined by
    stairs, among broken breastworks, piers and arches. Two cold hearths
    smoke. The ground and the trodden earth take the colours of the land
    the arena stands on.
  - **A hall for each faction:** The Accord's east of the road, The
    Throng's west. Inside your own hall you stand on your faction's
    peaceful ground: your PvP flag clears once 60 s have passed since your
    last PvP fight and since you last pressed Flag me for PvP; until then
    you stay flagged and enemies can still attack you there. An enemy in
    your hall stands in enemy territory and is flagged. There are no
    guards: a hall is a muster point, not a safe room. The doorways, the
    roofs, the courts and the field are contested like the land around.
  - **Two waystones:** **Breachward Hall** (The Accord) and **Breakfang
    Hall** (The Throng), one in each hall, discovered by visiting like every
    other and part of your faction's network, the Expeditions tab included.
  - **Protected:** nobody can dig or build on the arena ("Arena –
    protected"), and fire, explosions, liquids and growth stay out of it.
    The blended ground around it is ordinary land.
  - **No spawns:** no creature but small critters spawns on the arena or
    the ground round it, and no camp, zone leader, quest place or rare
    creature's path lies there. Creatures may still walk in.
  - **On the map:** "Breach Road" on the location line under the minimap,
    and a crossed-swords marker in the map's PvP layer.
- **A claim is one map chunk:** a Claim Stone claims the 80 × 80 square of
  the map's chunk grid it stands in, from y −100 upward, instead of a
  101 × 101 square round the stone. One claim per square; neighbouring
  claims touch edge to edge. The stone must stand at least one node inside
  its square's edge.
  - **Where:** in your faction's seven level 11–30 zones as before, and now
    also in its three capital zones, one whole square away from a capital
    city. The whole square must be your faction's ground, and no road may
    run through it; it may not come within 16 nodes of a town, village,
    camp, point of interest or protected landmark, of a zone leader's spot,
    a quest place or a rare creature's path, and no camp's grounds may reach
    into it.
  - **Room for quests:** for every kind of creature a quest sends you after,
    at most half of its ground may lie under claims; a square that would
    take more is refused, naming the creatures' area.
  - **Every refusal says why** in one line, for example "A road runs
    through this claim square (80 x 80)."
- **Old claims end with the reset:** nothing moves into the new squares.
  The containers of an old claim (its 101 × 101 square from y −100 up) wait
  packed in the Claim Stone's Belongings tab once you place and activate a
  stone again; a placed stone does not come back, and the Housing Steward
  gives you a new one; a carried stone stays. The travel home falls back to
  your innkeeper.
- **Known issue: the Claim Stone's minimap preview is still the old one.**
  With the stone in hand the minimap shows in red only the ground the stone
  can never reach column by column (other zones, the coast, the sea, towns
  and the 16 nodes round settlements) and every claim's square; roads,
  camps, leaders' spots, quest places, rare creatures' paths, the ring round
  a capital and the quota do not show. The green square is centred on you,
  not on the map chunk the stone would claim. Placement itself decides
  correctly and says why it refuses. A later version replaces the preview.
- **Server admins:**
  - Stop the server, back the world up, run
    `python3 tools/migrate.py --world <world directory> --map-reset` from
    the new version's checkout (it packs the claims' containers, the old
    101 × 101 claims too), empty the map, raise `grug_reset_world` and start
    it ([updating a hosted world](README.md#your-own-world-or-server),
    [upgrade contract](docs/technical/upgrade-contract.md#35-the-pre-reset-pass)).
  - The first start on the new map takes about 25 s longer: the game builds
    the claim map (which squares can hold a claim) and writes it with
    fingerprints per square into the world folder as `grug_claim_mask.txt`.
    Later starts add a fraction of a second; the claim map is built again
    (about 20 s) at the first start after an update that changes the code of
    world generation or of the claim map.
  - If the claim map cannot be built, the log shows a `[GRUG-SEVERE]` line
    and every Claim Stone placement is refused. If the middle road finds no
    route through the arena, the log shows a `[GRUG-SEVERE]` line too; the
    world still loads.
- Internal: the claim record is version 3 (twelve fields, the owner's kind
  and the home's name stored empty for a later round), and the pre-reset
  pass reads version 2 and 3 records and counts those it skips; the arena's
  layout is published as `grug_mapgen.breach`, the claim mask as
  `grug_housing.mask` ([claim mask format](docs/technical/claim-mask-format.md)).

## 0.84.1 — a short tap picks up drops with food in hand (2026-11-21)

Compatible: no map reset, no new world, nothing for the host to do.

- **Touch screens:** with food in hand, a short tap at a dropped item picks
  it up, as with any other item in hand (in 0.84.0 only a long tap did). A short tap at an NPC still talks, and a long press at the sky
  still eats. On desktop, a short right-click with food in hand at a
  dropped item now picks it up too. A full inventory leaves the item lying,
  as before.

## 0.84.0 — quantity buttons, the crown, no safe kiting (2026-11-21)

Compatible: no map reset, no new world, nothing for the host to do. This
round answers player reports.

- **Buy and sell in amounts:** every trade row has the buttons **1 / 5 /
  20 / Stack**, for buying and for selling. A button falls away when its
  amount is larger than the item's stack or repeats another one, so gear
  shows 1, a potion 1 / 5 / 20, arrows 1 / 5 / 20 / Stack 100 and most goods
  1 / 5 / 20 / Stack 99.
  - **Buying:** the row shows the price of one ("3c each"), and each
    button's tooltip the total of its amount. An amount you cannot pay for
    or carry is grey. You get the whole amount and pay for it at once, or
    nothing happens; buying used to give one item per click.
  - **Selling:** Stack replaces All and sells the whole slot of the row,
    also a part-filled one, and shows its count (13 potions: 1 / 5 / Stack
    13). Amounts above what the slot holds are not shown.
  - **Goods sold in lots** ("1c per 50") keep two buttons: one lot (the
    button shows its count) and All (every whole lot). The Miner's Guild's
    Trade-in and the Stonewright work the same way (one lot or one recipe,
    and All); the camp vendor's reputation page has the buy buttons, paid in
    reputation.
  - **A quick second click** sent from the window before it redrew no
    longer acts on the row that moved into its place (selling could sell the
    next item); it does nothing.
- **The crown works while it raises a number:** the Crownbinder now also
  takes a level 70 item when one of its enchants is below T7, and a crowned
  item can be crowned again: each crown lifts the item level to its tier's
  top + 10 (70 at most, never lower than it is) and every enchant below T7
  by one tier. The crown is refused only when it would raise nothing (the
  item level and every enchant's value would stay as they are), and then
  nothing is taken. As enchants stop at T7, an item takes at most six
  crowns (a lower-tier re-enchant opens further ones). Each crown costs
  the same fee (1g 48s) and one Fallen Crown.
  - The preview names every change with its value before and after ("T6
    Crit +4.3% becomes T7 +4.8%"), the item level only when it rises, and an
    empty enchant channel stays empty. A crowned item shows "Crowned" once,
    however often it was crowned. The window shows five items per page.
  - A quick double click no longer pays for a second crown.
- **No more safe kiting:**
  - **Mobs swim at their full land speed.** Water halved them until now,
    so a swimming player could kill a land mob from the water. Lava still
    slows mobs. The crocodile is now really as fast in water as on land.
  - **The Tortoise shoots back:** hit from range, it answers with a ball of
    mud that does normal ranged damage for its level and slows you by 45 %
    for 3 s (it shares the one slow slot with webs and hexes, so they do not
    stack), about every 2.5 s and up to 33 nodes away, a little farther
    than the longest player range. Close in it still bites. It runs 3 nodes
    per second on land (was 2) and 3.75 in water, faster than a swimming
    player. It stays neutral and attacks only when attacked. This holds for
    all six kinds of Tortoise, the Pond Terrapin of the start lakes too.
- **Zone leaders appear once:** a zone leader, the rift boss and the
  depth pulse's arrivals are never saved with the map any more, so a leader
  no longer comes back as a second copy beside the next one after you walk
  away and return. Copies that earlier versions saved of a leader or the
  rift boss remove themselves when their area loads, without a fight, loot
  or quest credit. Old copies of depth-pulse arrivals look like ordinary
  mobs and stay.
- **The map:**
  - **No map layer changes the zoom or the scroll position.** Choosing
    Zones no longer zooms to 2×; the zone names are small at 1× until you
    zoom in.
  - **Announcements get their own icon:** a shield with its own count (1–9,
    9+) beside the minimap. It stands under the letter icon, or in its place
    when no letter is unread, and the letter icon counts letters only. A
    new announcement also shows a line in the message feed ("New
    announcement: <subject>.") to everyone online.
- **Smaller changes:**
  - The cloak picker on the Character page lists "No cloak" first, then the
    cloaks by name (a leading "The" counts: "The Unbought Banner" under T).
  - **Death wear starts at level 10:** below level 10, dying costs your
    equipment no durability.
  - **Eating on a touch screen:** with food in hand, long-press the sky or
    anything out of reach; the ring runs and you eat one portion, as when
    holding the right mouse button. A short tap on a door or chest still
    opens it, and a short tap on an NPC or trader now talks to them (it
    used to punch). With food in hand, a long tap on a creature does no
    damage (as before), and a long tap picks up a dropped item (a short
    tap does too since 0.84.1). The food tooltip and Help say so.
- **Server admins:**
  - A saved copy of a leader or the rift boss that removes itself writes
    one `action` line to the server log ("a saved copy of … removed
    itself").
  - A zone leader or the rift boss spawned by hand (`/spawnentity`)
    removes itself at once with the same line; both are placed only by
    their spawners.
- Internal: one rule (`grug_traders.quantities`) gives every trade row its
  buttons, and the trade window gets a new form name at every redraw;
  `grug_guild.buy` takes a count; spawners add actors the map must never
  save through `grug_mobs.add_mob_unsaved` / `add_entity_unsaved`
  ([upstream workarounds](docs/technical/upstream-workarounds.md) §11).

## 0.83.0 — deleting a character from the website (2026-11-18)

Compatible: no map reset, no new world, nothing for the host to do.

- **A character can be deleted on the website** (a player's right to
  erasure): the website sends the game the new bridge command
  `character.delete`, and the game erases the character, online or
  offline. An online character is disconnected with "This character was
  deleted on the website."; the game waits until the engine has saved and
  dropped it, then deletes, and answers the website within about 8
  seconds.
- **What goes:** the login and the character itself (inventories,
  progress, settings), its mailbox and sent letters, its clan and party
  membership (a leader hands the lead on by the group's rule; a group of
  two dissolves; the others read "<name> is no longer a member."), every
  housing claim it owns (the Claim Stone is removed, the blocks and
  containers inside stay), its rights in other claims, its map-reset
  belongings, pending notices and achievement grants, and an Expedition
  it runs alone.
- **What stays:** letters it sent to other players (until they expire
  after 30 days), the owner name on locked chests, steel doors,
  trapdoors and furnace slots in the world (a new character of the same
  name gets access to them), crop marks, written books, sign texts, and
  ban lists. The full list is in the
  [bridge contract](docs/technical/web-bridge.md).
- **A new character of the same name starts fresh:** it gets a new
  character id and none of the old website bindings.
- **Old mail is cleared at every server start:** letters, sent copies
  and reports older than 30 days are removed when the server starts,
  not only when a list is opened.
- **Server admins:**
  - The deletion writes one `action` line to the server log with the
    name, the character id and the website admin who sent it.
  - The server administrator's own character (the server setting
    `name`) cannot be deleted from the website.
  - A deletion that stops halfway (an error or a lagging server) keeps
    the name locked at login until the website sends the command again,
    which finishes it.
- Internal: every mod that keeps data per character now defines how to
  forget it, listed in one place (`grug_core.character_delete`); the
  [module guide](docs/technical/module-guide.md) makes that a rule for
  new stores.

## 0.82.0 — faster world generation (2026-11-18)

Compatible: no map reset, no new world, nothing for the host to do (one
exception for worlds in full preparation mode, below).

- **New land is ready sooner:** the game does less work for every piece of
  the world it generates, and the world comes out exactly as before. On 20
  test worlds, 14 sample chunks each (every node and light value in them)
  and the worlds' layouts, buildings and waystones were compared with
  0.81.0, and a test region in the real engine as well. On that region (258
  chunks: a coast, a mountain, a river, a road, a village and the land just
  outside a start town) a new world was ready after about 64 s instead of
  about 78 s, and the preparation at its first start took about 20 s instead
  of about 24 s (one measurement each; the chunk generation itself is only
  a few seconds faster there, within the spread of two runs of the old
  version). Inside that, the chunk writer plans and writes
  about 15 % faster, settlements ask about a third as many questions about
  the ground they are built on (1.6 → 0.6 million on a test seed), and the
  road and river lookups per column take about 20–40 % less time.
- **A quicker restart:** the world's prepared settlements are now kept in
  the world's layout cache too, so a server restart no longer builds them
  again; in the test harness a restart's construction takes about half the
  time (10.8 → 5.7 s).
- **Less memory:** each capital reads its building templates and grows its
  trees once instead of several times; this round's last step alone cut the
  memory kept after building every capital and start town once from about
  105 MB to about 60 MB (test harness).
- **Server admins:**
  - The first start after the update rebuilds the world's cached layouts
    once (`grug_world_layouts.txt` in the world folder, now format 3, the
    same content and about 1 MB larger because it holds the settlements).
  - A world created with `grug_prepare_full_world = true` refuses to start
    after this update until its map is reset (`grug_reset_world`): its
    preparation fingerprint covers files this version changed in
    `grug_mapgen/wp40` (the chunk writer `r5.lua` and `r6.lua`; the
    settlement and capital preparation `r7_runtime.lua`,
    `capital_planner.lua`, `schemas.lua` and `r7_capital_blueprint.lua`;
    the terrain, zone, water and road lookups `source/simple_map.lua`,
    `simple_map.lua`, `zone_field.lua`, `zones.lua`, `height.lua`,
    `terrain_field.lua`, `deterministic.lua`, `index128.lua`,
    `water_layout.lua` and `road_layout.lua`). Worlds in the default
    start-town preparation mode, which the hosting platform uses, are not
    affected.
- Internal: the six capitals' copied plot builders are one shared plot
  engine now, with a short configuration per capital (about 3,200 lines
  fewer, no visible change), and dead world-generation code is removed.

## 0.81.0 — fixes from the code audit (2026-11-17)

Compatible: no map reset, no new world, nothing for the host to do.

- **Cooldowns survive a relog:** logging out and back in keeps your running
  ability cooldowns, skill charges and your mana for as long as the server
  keeps running (a server restart resets them). Rage still starts at 0.
- **No swing delay on a level-up:** levelling up mid-fight, or equipping
  gear with Strength or Dexterity, no longer restarts your weapon's swing
  timer.
- **Water stays off roads:** water poured from a bucket no longer flows onto
  roads and bridges or into the cores of villages, camps, fortresses and the
  other places on the map; it stops at their edge, as it already did at towns
  and capitals. Water that got there before can still drain away. Planned
  canals and rivers and Claim Stone claims are unchanged.
- **Logging in on a flyer:** if you use `/home`, move away or die while the
  game sets you down after a login in the air, it no longer pulls you back to
  where you logged out.
- **The Expedition Registrar's place:** the Expeditions notice and the
  Registrar's level-20 letter now send you to the door of a capital's great
  hall, where the Registrar has stood since 0.75.3 (letters already received
  keep their text).
- **Crops:** a crop that may no longer grow where it was planted (for example
  inside a claim that became active) no longer flashes the claim's
  "protected" line at its planter every 15 seconds; harvesting and digging
  still say so.
- **The weapon hint** comes only when you carry a weapon that your empty
  weapon slot takes at your level, and no longer while the slot holds a broken
  weapon.
- **Windows of NPCs** check the same things on every click: you must still be
  near, alive and of the right faction, and the NPC must still be at its
  place. A profession trainer's window now closes when you click after
  walking away, and the Crownbinder's closes with "You walked away from the
  Crownbinder."
- **Soulbound items** (Claim Stones, packed containers, quest items) can no
  longer be put into a crafting station, as their rules always said.
- **Mobs:**
  - elite mobs show their "!!" wind-up only against players; against other
    mobs they swing plainly;
  - a dragon's whelps count like a king's guards: hitting one puts you on the
    dragon's loot list, and a player a whelp kills keeps their claim to the
    loot for 60 s;
  - the Lava Seep now runs as fast as every other aggressive melee mob, so
    walking no longer outruns it;
  - the rift's crack, pulse and rise particles follow the game's particle
    scale setting.
- **Faster to notice a recipe:** a Basic recipe unlocked by an item you pick
  up or receive as a reward is announced within half a second instead of up
  to 10 s.
- **Six retired mount items** that older versions handed out now vanish
  wherever they still were (a crafting station's grid was the last place).
- **Less work per server step with many players online:** the per-player
  passes (status effects, regeneration, the target frame, the PvP zone, the
  Character page, the sky, drowning and suffocation, the held-item look,
  nametags, party frames, waystones) and the Claim Stone and settlement spawn
  checks now spread their work over time, and repeated reads are kept. While
  you shoot, the Character page's quiver total may lag by up to a second.
- **Server admins:** an error in an ability's hit is now reported as a
  `[GRUG-SEVERE]` line (and one red chat line); a crafted, very long answer
  from the coin, Claim Stone, profession or Help window is cut before the
  game reads it, so it can no longer stall the server; letters and account
  texts drop broken characters. The web bridge's address and token
  (`grug_bridge.url`, `grug_bridge.token`) are now listed in the game's
  settings; the main menu shows the token in plain text, so keep that screen
  private.
- Internal: dead code and stale comments removed, the documentation brought
  in line with the code, and about 270 MB of design-study images left the
  repository (its history keeps them).

## 0.80.1 — character creation for the website (2026-11-16)

Compatible: no map reset, no new world, nothing for the host to do. Nothing changes in the
game itself.

- **The website's Play page** can now show your character in front of your race's
  character-creation scene: the game's export for the website names the creation pictures,
  the creation camera, each race's default look and the race and class descriptions, and
  ships wide versions of the six race scenes and the opening for full-window display.

## 0.80.0 — Cheer, donor cloaks and five fixes (2026-11-16)

Compatible: no map reset, no new world, nothing for the host to do.

- **Cheer:** a new emote for every character linked to a website account.
  The arms fly up into a V and pump twice; on a mount you cheer seated.
  It appears in the quickbar (E) once the account has it, which the website
  grants to every account.
- **Emotes as icons:** the quickbar's emotes are now icon buttons, four to a
  row like the mounts, each a small picture of the emote with its name as the
  tooltip. Only the emotes you have are shown; Dance is greyed while riding
  and says why.
- **Six donor cloaks:** Emberwake, Veilstream, Pearlwing, Moonfall,
  Wintercourt and Frost Regent, each with wings, for players who support the
  game. An administrator grants them per website account; every linked
  character can then choose them on the Character page.
- **The Account tab** lists rewards in two columns and holds every reward
  the game can give.
- **Water breaks a fall sooner:** a fall from 30 nodes into deep water now
  stops about 7–8 nodes down instead of about 11, so water about 7 nodes
  deep saves you from it (from 60 nodes about 15). Shallow water still does
  not. Lava, the rift void and
  the dragon arena's Ice Water slow a fall a little sooner too; swimming is
  unchanged.
- **Heals at full health:** Heal and Hearten are no longer cast on someone
  at full health ("Target is at full health."), so they cost no mana and
  start no cooldown. Mend, Haven and Shield can still be cast ahead of
  damage.
- **Every skill states its cost:** tooltips and the talent tree show each
  cost once, a percentage with the mana it takes now ("9% base mana (54
  mana)"), or its rage, or "free". Shield, Mend, Haven, Broadstroke, Bellow
  and others showed no cost in the talent tree before.
- **Whole numbers:** party members' health in their nametags no longer shows
  fractions after a shield breaks; shields hold exactly the amount their
  tooltip shows.

## 0.79.0 — website accounts (2026-11-15)

Compatible: no map reset, no new world, nothing for the host to do. Nothing
changes on a realm whose website does not support accounts yet.

- **Website accounts:** link your characters to your account on the realm's
  website (grudgelands.com/play), and the rewards an administrator grants
  your account reach every linked character. Accounts are optional; a
  character without one plays exactly as before.
- **The Account tab** in the inventory names the linked account and lists
  its rewards. To link, sign in on the website and link the character there
  with its name and password, or create a link code there and enter it on
  the Account tab: the page asks the website (this takes a few seconds),
  then shows the account's name for you to confirm with **Link** or
  **Cancel**. Only an administrator can undo a link. The tab shows only on
  realms with the website; while you are still creating your character, it
  says to link afterwards.
- **The Supporter Cloak** is the first account reward: every linked
  character of an account that has it can choose it on the Character page.
  The Supporter Cloak granted to a character, as before, stays exactly as it
  is.
- **Messages** in the feed tell you when a character is linked or unlinked
  and when your account gains or loses a reward, also for a change made
  while you were offline.
- **For hosts and websites:** the web bridge speaks
  [website accounts](docs/technical/web-accounts.md), the contract a
  realm's website builds on: the website's list of accounts, bindings and
  rewards, the link by code and the direct binding by password, and setting a
  linked character's password from the website. For tests without a
  website, the fake bridge (`tools/r691_bridge/fake_bridge.py --accounts`)
  plays the website's part.

## 0.78.0 — game-night fixes (2026-11-12)

Compatible: no map reset, no new world, nothing for the host to do.

- **Bosses keep their distance:** a mob in melee stops about a node from its
  target instead of standing in it, and steps back when you walk into it.
  Every mob with a ranged and a melee attack (the Expedition bosses, archers,
  golems, the kings and others, in the open world too) now chooses by
  distance instead of on a timer: it melees within about 4 nodes and shoots
  beyond about 6.
- **Heals reach the tank:** Heal, Shield and Mend aimed through a boss or
  another hostile body land on the first friendly player behind it. Walls
  still block.
- **Expedition respawn wait:** dying in an Expedition while your group is
  still fighting shows "Your group is still fighting." and a Respawn button
  that unlocks after 10 s, or at once when the fight ends.
- **Expedition lights stay put:** the hanging lanterns, The Second Shift's
  wall torches and its bookshelf can no longer be knocked down or opened.
- **Nametags:** a player's nametag that went missing (after character
  creation, a waystone trip or mounting) comes back within a second.
- **Potions:** the shared potion cooldown is **30 s** (was 60 s) and shows in
  the status row as "Potion cooldown" with its countdown.
- **Repairs cost half** of what they did. Death wear stays at 10%.
- **Armor numbers ×10:** every armor rating is shown ten times larger and
  finer (a T6 cloth chest shows 55 instead of 5); damage reduction stays the
  same apart from rounding. Items in chests, on display stands and in mail
  keep their old text until they reach your inventory.
- **Emotes:** the quickbar (E) has **Wave** and **Dance**. Moving, jumping or
  attacking ends them; on a mount you wave seated, and Dance waits until you
  dismount.
- **Towering:** you can jump and place a block under yourself again; other
  players and mobs still block a placement.
- **Claim Stone:** activates with anthracite too, in any mix with charcoal and
  coal.
- **Ore Sense** no longer marks deposits you may not mine; in an Expedition
  its ores are still marked.
- **Capital guards** stand at street level, never on lamp posts; guards that
  stood on one step down to the street after the update.
- **Flying mounts** that lack room on a slope try once more one node higher.

## 0.76.2 — /home (2026-11-11)

Compatible: no map reset, no new world, nothing for the host to do.

- **/home:** type `/home` to return home. It is the same trip as the
  **Return home** button on the Character page and in the quickbar (E), with
  the same rules: not in combat, not from an Expedition's lava, and the same
  30-minute cooldown, shared with the button.

## 0.76.1 — a Party button in the clan list (2026-11-11)

Compatible: no map reset, no new world, nothing for the host to do.

- **Party from the clan list:** each online clan member's row in the clan
  card now ends in a **Party** button, like the one in Online Players, shown
  whenever you may invite that member to your party. A click invites without
  selecting the row; the answer shows under the clan list. To make room, the
  level and status columns of the party and clan lists sit a little further
  left.

## 0.76.0 — clans, party chat and clan chat (2026-11-11)

Compatible: no map reset, no new world, nothing for the host to do. Parties
stay exactly as they were.

- **Clans:** a second, purely social group beside your party, for up to
  **100 players** of your faction. A clan has no name, no HUD and no effect on
  XP, loot, quests or Expeditions; you can be in a clan and a party at once.
  Invite a player with the new **Clan** button in Online Players; when they
  accept, the clan exists with you as its **Leader**. The leader and
  **Captains** invite and remove members (captains only members); the leader
  makes captains and members and can hand over the lead. When the leader
  leaves, the first captain leads (or the first member). With one member
  left the clan dissolves. A "Clan invitations" switch turns clan invitations
  off without touching party invitations.
- **Party and clan chat:** **/p** writes to your party in blue, **/c** to
  your clan in green. Your clan sees when a member comes online or goes
  offline, joins, leaves, is removed or changes role.
- **The Social tab in four cards:** party and clan on the left, Online
  Players and PvP on the right. All three lists share one row style with
  clear columns; a click on a party or clan row selects it. The clan card has
  **Online** and **Offline** tabs with pages of seven and shows when an
  offline member was last online. Party rows now show Online or Offline
  instead of health (the Party HUD keeps the health bars), and party
  invitations appear as rows like clan invitations. Each Online Players row
  has a **Party** and a **Clan** button, and clan mates carry a small green
  mark.

## 0.75.5 — coherent town architecture (2026-11-11)

**Map reset**, joining the planned production reset. Ordinary homes, workshops
and civic buildings now use clear structural frames, continuous ties and calm
infill, with the approved material palette of each culture. Tall dwarf side
walls stay masonry up to the roof; timber starts in the actual gable. Troll
homes gain dark clay infill and brown reed roofs. Four reed stair/slab shapes
complete the existing material. Building shapes, openings, services and
furnishings keep their positions. All six miners' guild halls and ordinary
service/garrison buildings adopt the same cultural frames; guild yards and
machines remain unchanged. Camps stay outside the city pass. Silverleaf's
moon shrine now has marble supports, quiet silverwood wall fields and one
green accent course, keeping its pale roof and high roof lantern.

Royal halls, shrines, gates, towers, markets and other approved city structures
now share that vocabulary. Open stages and combat floors stay clear; ruins keep
their gaps and moss. Slender pillars retain their geometry with matching cultural
materials. Green grounds and monuments selected to remain unchanged are kept.
The six character-creation backdrops now show the revised buildings, and the
opening screen displays the new Grudgelands crest above its title.

## 0.75.4 — Return home to Lethariel and Kezamba (2026-11-11)

Compatible, no map reset. **Return home** to the Lethariel or Kezamba innkeeper
failed every time with "Home arrival is unavailable. Please try again.", and a
death there woke the player in their starting town: a stack of barrels stood on
the innkeeper's arrival spot. An innkeeper's arrival now uses the next free side
of the innkeeper when its own side is blocked, as waystones already do.

## 0.75.3 — the Registrar at the great hall (2026-11-10)

**Map reset** (joins 0.75.0's): the Expedition Registrar of every capital now
stands outside, a few steps from the door of the great hall (the king's hall, the
warlord hall, the mausoleum), facing the street, instead of at the waystone
plaza. The waystone where you arrive and return stays where it was.

## 0.75.2 — solid decoration surfaces and fuller interiors (2026-11-10)

**Map reset** for the additional city furnishings, joining the planned reset.
The material correction also applies to existing placed decorations after a
restart; no migration step is needed.

- Replace transparent inventory-icon surfaces on household props with complete
  material textures. Books, writing sets, scroll ties and alchemy vessels have
  distinct material parts; wall tools have clearer wooden handles and metal heads.
- Audit the full new decoration collection, including city copies, paintings
  and functional displays. The local textured inspection page now respects
  opaque mesh and nodebox materials instead of hiding their missing surfaces.
- Add purposeful details to large houses and all profession-trainer buildings.
  Royal halls receive only non-colliding wall art and heraldry; their earlier
  added floor displays are removed.

## 0.75.1 — tidier workshops and windows (2026-11-10)

**Map reset** (joins 0.75.0's): the changed town buildings appear in regenerated
buildings. Characters and items are untouched; there is no separate migration step.

- **No more floating slab over the workbench:** the half block that hung over the
  anvil (and the other races' workbenches) in every smithy, armoury, bakehouse,
  butcher and workshop of the start towns and capitals is gone.
- **Open windows in human towns:** the closed shutters in front of the windows of
  Dawnmere's and Highcourt's houses are gone, so the windows show.

## 0.75.0 — details for homes and cities (2026-11-10)

**Map reset:** city furnishings appear in regenerated buildings. Characters and
existing items keep their IDs; there is no separate migration step.

- **A fuller Decoration Merchant:** 128 offers, including tables, shelves,
  cushions, flowers, affordable household details, workshop props, rugs and
  varied lights. The Wagon Wheel now costs **2 silver**.
- **Display what you own:** craft a simple Item Frame from **4 wood planks** or
  an Armor Stand from **6**. Special frames and stands and a wall weapon holder
  are sold. Displayed gear keeps its metadata and survives saving and claim packing.
- **Original wall art:** 16 Grudgelands paintings, with small and large formats,
  actual inventory previews and a local motif gallery. Three expedition motifs
  are exclusive **2% personal Reward Chest drops**, one chance per run.
- **Lived-in cities:** restrained role-specific details in starts, capital cores
  and districts and peaceful regional villages. Doors, services and royal combat
  space stay clear; gates and other quiet spaces remain undressed. City props
  are static and provide no loot.

## 0.74.0 — the way home, the waiting cast, the coast (2026-11-10)

Compatible: no map reset, no new world, nothing for the host to do.

- **Skills fire in melee:** a self or support skill (Ruination, Hold Ground, Ice Nova,
  Blink, the heals and the others) that you press while your last swing or cast still
  holds it back now waits and fires as soon as it may, before your next swing, instead of
  "You are still busy." and a Strike. One short click is enough. A heal goes to the ally
  you aimed at, or to nobody if you look away from them. Not enough resource or a
  cooldown is still refused at once; switching the slot, a stun or death drops the wait.
- **The hotbar shows when you can cast:** while a swing or a cast holds them back, your
  other cast skills are covered like a cooldown, without a number, clearing in four
  steps. A skill waiting to fire has a gold frame.
- **Fly over the coast:** the coastal water in front of your own home and the contested
  land is open to flyers, out to the open sea 250 to 350 nodes off the shore. The coast
  in front of the enemy's land and of the dragon islands and the open sea stay no-fly;
  the minimap on a flyer shows it.
- **Your ride comes back:** log out on a flying mount, a ground mount or in a boat (or
  have the server restart) and you sit on it again at your next login, with no fall.
  Where that ride is no longer allowed, a flyer is set down on the ground below without
  damage.
- **Mobs find their way home:** in the open world, a mob that gives up the chase walks back
  the way it came instead of sticking at a wall. In an Expedition every mob knows the
  floor: it comes round pillars and corners to reach you and walks home without sticking;
  one that cannot walk home (across The Last Mint's lake) is put back at once.
- **Expeditions:** a finished or cancelled Expedition now closes after 30 seconds (was
  60), the Deserter's Mark lasts 2 minutes (was 5), and the wall traps of The Second
  Shift and The Last Mint fire every 2 seconds.

## 0.73.1 — character creation and capital polish (2026-11-10)

**Map reset** needed: the capitals' halls, gates and furniture, the tables in the start
towns and the Registrar's place change what world generation builds, so an existing
world's map is generated anew from its seed. Characters keep their level, gear,
inventory, money, quests, professions, mounts and waypoints, as in every map reset;
their position and home claim go with the old map, and the containers in a housing
claim come back through the Claim Stone's Belongings tab. No migration step of its own.

- **Character creation** fills the window, groups the peoples under their faction
  banners and shows a matching scene behind the character. Appearance, people and
  class descriptions sit to the right. The opening view shows the opposing fortresses
  until you pick a people.
- **Royal halls:** thrones sit lower, the side walls open into broad pillar bays, and
  the roof ridge and the gaps above the gable walls are repaired in all six capitals.
- **Gate arches** in the capitals use correctly turned corner stairs.
- **Tables and shop counters** in the start towns, the capitals and the market stalls
  are thin wooden tables with their legs joined.
- **Dawnmere's inn** keeps both rear beds inside its walls.
- **The Expedition Registrar** now stands at each capital's waystone plaza, beside the
  arrival point. The guild clerk is an ordinary resident again.

## 0.73.0 — the Expeditions redesigned (2026-11-10)

The Stilled Seam, The Second Shift and The Last Mint, rebuilt to feel like places. Compatible:
no map reset, no new world, nothing for the host to do.

- **Floors that rise and fall:** sunken floors, terraces, rubble ramps and a pit or arena for
  every boss, all joined by stairs you walk up and down without jumping. Some rooms stay
  flat and square on purpose.
- **Passages that wander:** they bend, narrow and widen, with niches and side bays on the
  way.
- **Light that belongs there:** candles on desks and crates, lamps set in the rock, a
  lantern over a work place, the glow of lava; no more rows of torches. Some passages are
  dark, but you always see the next light ahead.
- **The ambush:** in a long dark passage, never before your first fight, a small pack steps
  out of the walls when you cross. A faint puff of dust is the only warning. It happens once
  per run; each Expedition has two such places and arms one of them.
- **Lava falls** run down the walls into basins beside the floor, also where you fight. The
  mobs never walk in and the lava does not hurt them, but their hits can push you in.
- **Life in the mines:** moss, lichen, bones and cobwebs; a few bats, crawlers and weevils
  that flee from you (hitting one starts no fight and drops nothing); drips, dust, ash,
  paper scraps, embers and sparks in the air.
- **Bosses keep their health:** since 0.72.0 a boss with more than 65,535 health fell to
  65,535 on the first hit. Fixed; it matters for Duewarden at every level, Auditor Nemm from
  level 45, Flintback above level 60 and now the dragons.
- **Tougher apex bosses:** the dragons have 100,000 health (was 30,000) and are meant for
  five players; the Kings and the fortress Generals have three times their old health and
  are meant for four. Auditor Nemm is a little lighter (14 times an elite's health, was 20).

## 0.72.2 — clearer Finish and Cancel (2026-11-10)

Compatible: no map reset, no new world, nothing for the host to do.

- **Finish is green, Cancel is red**, and you only ever see one of them: Cancel before the
  boss is dead, Finish after.
- **Open windows catch up:** a Registrar window or a waystone's or Claim Stone's
  Expeditions tab that is open when the leader finishes or cancels, or when the Expedition
  ends, shows the news at once. The countdown itself stays the large line on screen.

## 0.72.1 — finish or cancel an Expedition (2026-11-09)

Your Expedition no longer holds you for ten minutes after the boss. Compatible: no map reset,
no new world, nothing for the host to do.

- **Finish:** once the boss is dead, the party leader (or a player on their own) finishes the
  Expedition at the Expedition Registrar, on the Expeditions tab of any waystone or the Claim
  Stone, or at a waystone inside. Everyone inside sees "This Expedition ends in N seconds."
  for a minute; you can still come in until ten seconds before the end, then everyone still
  inside goes back to the waystone they came in by. What nobody took from the chest is lost.
- **Cancel:** before the boss is dead the leader can cancel instead, after a confirmation.
  It also counts down a minute for anyone inside, and nobody can enter any more.
- **The Deserter's Mark:** whoever cancels, or leaves an unfinished Expedition of their own by
  joining another party, cannot open or enter an Expedition for five minutes. The mark shows
  in your status row and the Effects tab and keeps running while you are offline. Party
  members are never marked for their leader. An Expedition left empty for ten minutes still
  simply ends, with no mark.

## 0.72.0 — two more Expeditions, fights that end fairly, friend and foe (2026-11-08)

Two new Expeditions with traps, an easier way back in, and fights that start and end the
way they look. Compatible: no map reset, no new world, nothing for the host to do.

- **The Second Shift, levels 40 to 69, for four players:** a mine whose dead shift still
  works for Auditor Nemm's branded pay. Skeleton raiders and buried miners hold it, and Nemm
  marks the floor under his target every twelve seconds: step out of the red ring.
- **The Last Mint, levels 60 to 69, for four players:** a branding works behind a furnace
  that became a lava lake. Cross it by jumping from pillar to pillar between fireballs; a
  fall is death, and you cannot return home from the lava. Duewarden waits at the press.
- **Traps:** floor traps show a red ring for a moment before they strike and stay marked
  once they have fired; wall traps fire a fireball on a fixed beat. They hurt players only.
- **The Stilled Seam is reshaped:** smaller, shaped rooms, and in every Expedition the
  ceilings and walls have character while the floors stay flat. No pack can be walked
  past without it noticing you.
- **Undead characters beware:** Expedition mobs ignore the zombies' truce, and they notice a
  high-level player as early as anyone.
- **The Expeditions tab:** every waystone and your Claim Stone now have a tab that lists the
  Expedition you may enter and takes you in. The two waystones inside an Expedition take you
  to any of your waystones. At level 20 a letter from the Expedition Registrar tells you
  where to start. Each new Expedition has an optional party quest from the guild leaders.
- **Combat starts when you are targeted:** a mob that has picked you is a fight, even before
  it hits you, so you cannot mount, eat or travel away from it.
- **No building in a fight:** in combat you cannot place blocks, ladders, doors or water;
  torches still work. Nobody can place a block where someone stands, and sand that would
  land on someone falls as an item.
- **Kings and bosses:** a King who cannot reach you, or whom you lead too far from his
  throne, resets: healed, his guards back, the fight gone, unless a party member taunts
  him at once. A boss that has not attacked for 15 seconds resets too. The Elf, Undead and
  Troll Kings now shoot and walk round cover to see you.
- **Guards out of reach:** a guard or captain who cannot reach you heals and walks home
  untouchable within about a second. A ladder still gets you away.
- **No mounts in enemy towns:** you cannot ride or sail in an enemy start town or capital,
  and a rider who crosses into one is dismounted. In caves and mines deep below a town you
  may ride.
- **Friend and foe:** nametags show green for your side and red for the other; people who
  never fight are light green or light red. The red tag appears only when an enemy is near.
- **Bladecraft** now shows the bow in your hand after a shot and the blade after a swing.

## 0.71.0 — Expeditions and The Stilled Seam (2026-11-08)

The first Expedition: repeatable group content for up to three players. Compatible: no map
reset, no new world, nothing for the host to do.

- **The Expedition Registrar:** the Miner's Guild needs fighters. In every capital's guild
  house a registrar now stands in the clerk's place. A party leader, or a player without a
  party, picks an Expedition and its level. The window warns which party members are too low
  to enter.
- **The Stilled Seam, levels 20 to 69:** an abandoned gold working held by spiders, golems and
  Flintback, the rock the miners took for the seam's back wall. Pick a tier, then a level: mobs,
  the boss, their drops and the rewards follow it, and every ten levels the ore and gems in the
  walls follow the tier, from Anthracite and Jade at 20 to Abyssal Crystal and Diamond at 60. You may
  enter up to two levels below it.
- **Written for you:** every run is a fresh copy of the mine, far beyond the map. A party
  has 10 minutes to go in, and the run ends after 10 minutes with nobody inside. Each
  entry takes one of three places, and only leaving the party frees one.
- **Packs fight as one:** engage one mob and the whole pack comes. It never gives up and
  follows you anywhere inside; you stay in combat until it is dead, you are, or you leave the
  party. After a wipe a partly killed pack stands whole again, a dead pack stays dead.
  Logging out in combat with a pack counts as a death.
- **Bring a Warrior and a healer.** Without them the Expedition is hard or impossible.
- **Rules inside:** no mounts, no boats, no building. You respawn at the start waystone, with
  the usual durability loss. Waystones at the start and in the reward room take you back to your
  capital without a cooldown, out of combat; Return Home works too.
- **Rewards:** Flintback's death opens the store. Its chest has its own contents for each
  player: gear at the run's level, coins and crafting materials. Whatever you leave in it is
  lost when the run ends. Ore and gems come only from the marked nodes along the way, and the
  store holds most of them.
- **Party: The Stilled Seam:** an optional group quest from the six guild leaders, from level 18.

## 0.70.0 — castles, the Stonewright, new start towns and a price for dying (2026-11-07)

**Map reset** needed: the capitals, the start towns, the guild houses, the
rivers and where wild sources grow all change what world generation builds,
so an existing world's map is generated anew from its seed. Characters keep
their level, gear, inventory, money, quests, professions, mounts and
waypoints, as in every map reset; their position and home claim go with the
old map, and the containers in a housing claim come back through the Claim
Stone's Belongings tab. No migration step of its own.

- **Castles:** every King now rules from a castle in his people's stone,
  with a larger throne room, a carpet up the dais and a tall throne set with
  the five ornamented stones. The six capitals grew around it and their
  quarters were laid out anew. Lethariel's lake moved north, its quay follows
  the new shore, and a promenade between the colonnades ends at the quay's
  head; Kezamba's cenote moved north too, so one
  boardwalk crosses the water and the east avenue runs on land.
- **The Stonewright:** a new NPC at the Miner's Guild house of all six
  capitals turns stone for a small fee by your guild rank: Cobblestone into
  Gravel, Gravel and Cobblestone into Sand, Cobblestone into Stone; from
  rank 4 he makes one ornamented stone per metal, Iron to Abyssal Steel, for
  building. His grinder and his furnace, which always burns, stand behind him.
- **Start towns:** all six have a new layout with a clear centre; the
  waystone stands free near the middle, and no longer beside the
  Quartermaster.
- **Wayposts:** roads now have wayposts at junctions that name the towns they
  lead to.
- **Rare sources:** Rock Salt grows on the beaches of its three zones, never
  touching water; Stormkelp grows up to 10 nodes from water on low shores of
  all five zones; there is much more Frost Melon, Wild Cocoa, Bamboo Shoot and
  Sugar Cane, and Frost Melon follows the rivers of Frostbarrow and Ossuary
  Reach. Stormkelp, Frost Melon, Bamboo Shoot and Sugar Cane also return
  faster near you after a harvest.
- **Decorative plants:** Ruby Fans, ferns, lichen, bush leaves, corals,
  seagrass, waterlilies, lianas and the other decorative plants now drop
  themselves and can be placed where they grow. Their tooltip says that no
  recipe uses them; they sell for almost nothing.
- **Farming:** each crop stage takes 160 to 240 seconds, so a field no longer
  ripens all at once; the average is unchanged. Grown corn touches the ground.
- **Potion belt:** crafted, picked-up and rewarded potions go to your belt
  first, then to your bags. Potions on the belt can be sold and handed in.
- **Pick up with anything:** a click on a dropped item picks it up with a hoe,
  a potion or any other usable item in your hand.
- **Thread** has its own icon: a spool of yarn.
- **Dying now costs something:** each death wears your equipped weapons,
  shields, spellbooks and armor by 10% of their durability, and can break
  them; trinkets do not wear. A death within 30 seconds of a hit from an
  enemy player costs nothing. You keep your items and XP. Small lines on the
  HUD warn while a broken item is equipped or one is below 15%.
- **Stronger bosses:** Kings rise to level 70 and drop item level 70; Generals
  stay at 65; dragons keep level 70 and rise to 30,000 HP; the rift boss drops
  item level 60.
- **The Fallen Crown** raises an item to its tier's top + 10, at most 70, and
  no longer works on level 70 items; every enchant still gains a tier.
- **Fighting above your level:** you now deal 5% less damage per level a mob is
  above you, from the first level, down to 25% at 15 levels. It used to start
  at 6 levels.
- **Server admins:** stop the server, back the world up, run
  `python3 tools/migrate.py --world <world directory> --map-reset` from
  the new version's checkout (it packs the claims' containers), empty the
  map, raise `grug_reset_world` and start it
  ([updating a hosted world](README.md#your-own-world-or-server),
  [upgrade contract](docs/technical/upgrade-contract.md#35-the-pre-reset-pass)).
  An older world moves to 0.70.0 in one update, crossing every map reset and
  step in between.

## 0.69.1 — the web bridge (2026-11-07)

For server hosts. Compatible: no migration, no map reset. Nothing changes for
players on a world without the bridge's settings.

- **Web bridge:** the new mod `grug_bridge` lets the hosting platform's website
  administer a running realm: who is online, kick, name bans, public chat, the
  admin mail and fixed actions (money, XP, items, privileges for online
  characters). A player sees a line in the message feed when an administrator
  gives them money or an item. The mod does nothing until the host sets its
  [settings](docs/technical/web-bridge.md#settings).

## 0.69.0 — a Trash box, respawn at home, exact skill numbers and new camp sites (2026-11-04)

Players' reports and wishes. **Migration** needed: the server's host runs the
migration tool once on the stopped world (last point). No map reset, no new
world.

- **Trash box:** the Inventory tab has a Trash box under the Money box. Drag
  an item in and it is destroyed; **Undo** brings the last one back until you
  destroy another or log out. Soulbound and bound items, hotbar skills and
  mounts are refused with a hint.
- **Respawn at your home:** you now respawn wherever Return Home takes you,
  also at your Claim Stone, with or without fuel. If the stone's arrival is
  blocked you land at your innkeeper, then in your starting town, and you are
  held safely until you stand somewhere valid. A respawn has no cooldown.
- **Calmer homes:** idle aggressive mobs now walk away from a fuelled Claim
  Stone's land, as they do from roads and villages. In a fight they still
  follow you in.
- **Exact skill numbers:** every damaging skill now shows "N damage" with your
  level, weapon, gear and talents: Strike, Hamstring and Retort's plain swing
  show theirs for the first time, and Ice Nova says so plainly. The talent tree
  shows the same numbers on its skills, even before you learn them, and they
  follow your weapon and your food. Enemy armor, level and crits stay out.
- **Quest drops on the map:** the 14 quests that ask for an item from a named
  enemy mark that enemy on the map, with rings or a crosshair, until you carry
  the item, and the giver's offer, the quest log, the map's tooltips and the HUD
  name the source: "0/1 Runner's Packet from Trench Archer". A quest given in
  several zones now offers the enemies of the zone you take it in. Gathering,
  crafting and fishing quests stay unmarked. In Bannerbreak Mesa, Words Worth Bringing Back now says
  that some archers carry the Packet.
- **New camp sites:** the enemy camps under construction no longer look like
  half a broken camp: a finished wall, a working scaffold and new wall bays
  rising in the camps' own materials, for every race. Guards and captains stand
  where they stood.
- **Professions' order:** the Crafting tab now reads Basic, Cooking, Alchemy
  and your two primary professions; the overview follows.
- **For the server's host:** stop the server, back the world up, run
  `python3 tools/migrate.py --world <world directory>` from the new version's
  checkout and start it
  ([updating a hosted world](README.md#your-own-world-or-server),
  [upgrade contract](docs/technical/upgrade-contract.md#59-a-protected-composition-rewritten-online)).
  The tool only marks the world. In the first seconds after the start the game
  rebuilds the six camps inside their fixed boxes, whatever was generated
  there, and checks them; anything an administrator built inside a box is
  replaced. A player standing in a box then may end up inside a new block and
  walks out. The first start takes longer once (about 25 s against 8 s
  measured). An older world moves to 0.69.0 in one update, crossing every map
  reset and step in between.

## 0.68.0 — readable signs, wayposts and notice boards (2026-10-31)

Text you can read in the world. **Compatible:** no map reset and no
migration; signs and chest labels written before show their text at once
and drop their old pointing text when their area loads.

- **Text on signs and chests:** a wall sign's text now stands on its
  board (four lines of 15 characters, on walls, floors and ceilings), and
  a chest's label on its front below the lock (three lines of 13), readable
  from a distance without pointing at them. Text wraps at spaces; what
  does not fit is cut off. Pointing at a sign no longer repeats its text
  at the top left, and a chest shows only its name there.
- **Calmer wall signs:** the wooden and the iron sign have a plain board
  without the painted scribbles, so the writing stands out.
- **Standing Sign:** a board on a post that faces you, at any angle
  (1 Wooden Sign + 1 stick).
- **Waypost:** an arrow on a post that points the way you look, with up to
  14 characters readable from both sides. Click the top of a waypost to
  stack another one on it: one post, several arrows (1 Wooden Sign +
  1 stick).
- **Notice Board:** a roofed board two blocks wide for seven lines of 30
  characters (2 Wooden Signs + 2 sticks). It needs room for both halves
  and their roof and solid ground under both.
- Anyone may read every sign; in another player's claim writing needs the
  Everything permission. A new sign whose ground is dug away drops as an
  item.
- **New icons** for the metal bars, the goldsmith's settings, the gems
  (rough and cut), their storage blocks and the metal stairs and slabs:
  Garnet and Ruby are now easy to tell apart, and so are a rough and a cut
  gem.

## 0.67.0 — the Social tab, a bigger map, simpler crafting and chests in three tiers (2026-10-30)

Fixes and wishes from the group play session. **Migration** needed: the
server's host runs the migration tool once on the stopped world (last
point). No map reset, no new world.

- **New faction heraldry:** a hart's head for The Accord and a boar's head
  for The Throng, on weathered blue and wine-red shields, in the inventory
  header, the Social list and on the camp banners.
- **Social tab** (was "Party & PvP"): one box shows your party, or the
  invitations you hold while you are in none. Beside it, **Online Players**
  lists everyone online, both factions, with faction, class, race and
  level; star a player to keep them at the top of your faction's group,
  and invite with the button on their row. The list updates itself.
- **Invitations are hard to miss:** a box on screen names who invited you,
  counts down and tells you to answer in the Social tab ("+N more" if
  several are waiting).
- **Map window:** about 90 % of the screen, with the map as large as fits.
  Markers stay exactly where they belong and are a fifth smaller;
  your own and your party's arrows are always on top. A row of buttons
  above the map picks the layer. The quest list has one short line per
  quest, story quests first, each group by level; the quest boxes on
  screen follow the same order.
- **Flying:** flying mounts can be summoned and flown underground where
  their body fits (the no-fly zones still apply there), and climb and sink
  as fast as they fly forward.
- **Fewer names overhead:** plain townsfolk and small animals no longer
  carry a nametag; quest givers, vendors, trainers, guards and every
  creature you fight keep theirs.
- **Spiders** and other wide creatures appear only where they fit and no
  longer get stuck in cave walls; one that does is removed when nobody is
  near.
- **Crafting:** one row per item; where an item has several recipes,
  "Recipe 1/2" with arrows switches between them. Stairs and slabs no
  longer turn back into blocks, bush stems drop a plank when dug, and the
  metal rods are gone (swords, daggers and greataxes use a stick). The
  button reads plain "Craft", with "×N per craft" beside it where one craft
  makes several; "Details" sits by the star. The Creative category tabs
  show only on Creative pages.
- **Help → Materials:** search any material by name and see where it
  comes from.
- **Furnace fuel:** coal and charcoal burn 40 s, anthracite 60 s (half as
  long); one coal smelts four bars.
- **Chests:** a Sort button, and a label anyone may write in the open
  world (in someone else's claim only with its "Everything" right; a
  locked chest only its owner), shown when you point at the chest.
- **Steel-Reinforced and Abyssal** chests, locked chests, bookshelves and
  vessels shelves hold 64 and 96 slots. Craft them directly or press
  Upgrade on the one you have (8 Steel Bars, then 8 Abyssal Steel Bars);
  the contents stay. Bookshelves and vessels shelves now hold 32 at the
  base tier; old ones grow when opened. Long contents scroll.
- **For the server's host:** stop the server, back the world up, run
  `python3 tools/migrate.py --world <world directory>` from the new
  version's checkout and start it
  ([updating a hosted world](README.md#your-own-world-or-server),
  [upgrade contract](docs/technical/upgrade-contract.md#1-four-outcomes)).
  The tool turns every metal rod a character holds (bags, crafting jobs,
  Claim Stone belongings and mail included) into bars of its metal, one
  bar for two rods, rounded up. Rods left in chests in the world stay
  unknown items. An older world moves to 0.67.0 in one update, crossing
  every map reset and step in between.

## 0.66.1 — performance numbers in the server log (2026-10-29)

For server admins. **Compatible:** no map reset and no migration step.

- **Performance lines:** once a minute the server writes a `[GRUG-PERF]`
  line to its log with the step times, lag spikes, players and their ping,
  active objects, the minimap's cost and the memory in use, and a short
  line whenever a server step takes longer than 250 ms (at most one every
  10 seconds). The hosting platform's performance view reads them. On by
  default and cheap; the setting **`grug_perf_monitor`** turns it off.
- **Periodic profiles for lag hunting:** with the engine's profiler on
  (`profiler.load`), the new setting **`grug_perf_profile_minutes`** saves
  the engine's detailed profile (which mod took how much time) as a JSON
  file into the world folder every that many minutes, and the log names
  each file. Off by default; the profiler itself costs up to about 0.6 ms
  per server step, so switch it on for an event or a test, then off again.

## 0.66.0 — Two-handed swap, sent letters and bigger windows on 4K (2026-10-28)

Compatible update; no reset or migration.

- **Two-handed weapons:** shift-clicking a two-hander while you hold
  something in the offhand equips it and puts the offhand piece into your
  bag (it needs one free slot; otherwise nothing moves and you are told).
  The empty offhand shows the two-hander, dimmed, while it blocks the slot.
  Dragging still refuses, and the reason now shows on the Character page
  itself, telling you to shift-click instead.
- **The fishing rod** is a Basic recipe you know from the start.
- **Sent letters:** a new "Sent" tab in the mailbox keeps a copy of each
  letter you send, with its text and the names of its attachments, for
  30 days (the last 50). Nothing can be taken from a copy.
- **4K screens:** windows use up to two thirds of the screen height and
  their text grows with them. Smaller screens look as before.
- **Map icons on small screens** (phones, small windows) shrink with the
  map, in the map window and on the minimap, so they no longer cover it.
- **War camps** of The Accord are blue, The Throng's stay red; camps under
  construction hang cloth in their faction's colour.
- **Character creation:** both faction buttons wear their faction's colour,
  subdued until you choose; the chosen one is bright.
- **Priest:** Smite drops a small hammer onto the target, Final Word a
  large one down its column of light, and Censure a falling book.

## 0.65.0 — Shorter quest lists and a boxed quest tracker (2026-10-27)

Compatible update; no reset or migration. Quests you already accepted stay
in your log.

- **Shorter quest lists:** a quest giver lists only quests you can hand in,
  accept or are doing, ready ones first, with the Story on top. One grey
  line below them says "More quests at level N." A giver with nothing for
  you yet still talks to you and tells you when to come back.
- **Quests two levels above you:** you can accept any quest from two levels
  below its level.
- **The silver "!"** above a giver, on the minimap and on the map now means
  a new quest for you in one or two levels; a giver with nothing else for
  you whose next quest is further away shows no symbol.
- **The quest tracker** shows each tracked quest as a see-through box: the
  title, its level `[Lv N]` coloured by difficulty (grey, green, yellow,
  red), and the current objective below. The boxes are sorted by level; a
  small window shows as many as fit and "+N more".

## 0.64.0 — Shared map icons (2026-10-27)

Compatible presentation update; no new reset or migration. The world map
and minimap share the approved 32px icons, including one brown horse for
riding trainers. Icons retain their display size at every map zoom and sit
above minimap ground overlays. Placement considers visible pixels and moves
icons at most half their width from their anchors; dense groups can still
overlap. World-map tooltips follow the silhouettes. Terrain resolution stays
unchanged. Desktop and web GUI acceptance is pending.

## 0.63.0 — fortified mining outposts and faction banners (2026-10-26)

**Map reset** needed: all 36 completed mining camps use new templates and
relocated lift columns. Underground rooms follow their camp's lift. This
joins the already planned production map reset; no migration step.

- Canvas tents in muted faction colours, timber walls on stone plinths,
  a framed entrance and the capital guild houses' tall mining headframe.
- Attached banners for The Accord and The Throng, with matching heraldry
  in the inventory header. The larger war camps keep their watchtowers.
- Camp captains, guards, foremen, vendors and quest places keep their roles.
- UI follow-up (2026-10-27): clearer inventory, talents, help, Party and
  service layouts, flat buttons and text tabs; larger character preview and
  equally spaced character sub-tabs.
- Quest-giver, map quest and mailbox lists use taller selectable rows with
  status information. Windows stop growing beyond their equivalent Full-HD
  size when rebuilt; container and station sections share the inventory frame.
- Traders keep Repair in their navigation and offer quantity shortcuts;
  the double furnace has four output slots, preserving existing contents.
  These UI changes are compatible and add no migration or map reset.

## 0.62.0 — the front 41–60, the main line's story and bigger bags (2026-10-25)

**Map reset** needed: new quest places on the Battlegrounds, changed quest
targets there and two fixed capital buildings change what world
generation builds, so an existing world's map is generated anew from its
seed. Characters keep their level, gear, inventory, money, quests,
professions, mounts and waypoints, as in every map reset; a front quest
that no longer exists simply leaves the quest log. No migration step: your
bags simply grow at your next login, with every item where it was.

- **The front 41–60 reworked:** the hosts' and the capitals' envoys'
  quests for the Battlegrounds are offered from their level, with no
  chain to follow outside the story, and far fewer of them are hunts: light a lantern at the Causeway Return Stand, count who came
  back at the Shattered Relief Rest, check the shoring in Gravesalt, loosen
  the carriers' snares in the Skyglass Canopy, and bring Potatoes, Salt
  Crust, Stormkelp, Paper, Melons, Wild Cocoa and Torches where they are
  needed. Engine Nine and War Construct Last-Toll are optional "Party:"
  quests both factions share.
- **The main line is the story:** from the Warmaster's first order at 41
  to the finale at 60, every step is a story quest with a closing text
  that hands you on; it opens at 41 even if you skipped the earlier
  chapters, and The Throng now meets Paymaster Chirr after Watch-Captain
  Huskell.
- **New departures:** the hosts send you on to Dorrin Gateledger in Dur
  Brannoc, Thorga Roadspeaker in Gor Drazhak, Borin Splitbolt, Nalo
  Pathdrum, Eriath Boughwarden, Vaska Ashlistener and Ossa Quietregister,
  each with work waiting. The Throng gets its own island bounty: Kraits on
  Stormscale Summit, then a party against Last-Offering.
- **Quest rewards at 41–60:** a choice of Healing or Mana Potion V and
  VI, armor with an enchant, weapons with two, trinkets on the group
  quests, and a weapon choice at the end of the main line.
- **Bigger bags:** every bag holds four more slots (8, 12, 16 and 20) at
  the same price and recipe.
- **Two capital buildings fixed:** both leaves of Kezamba's moot-house
  door open properly, and visitors to Lethariel's mere shrines stand on
  the floor.

## 0.61.1 — refreshed vendor, quest and service windows (2026-10-25)

**Compatible:** no map reset and no migration step.

- **Vendors:** the offers are compact cards in two columns, each with a
  small icon, its name, its price and its own Buy button; a long shelf
  scrolls inside its pane and keeps its place after a purchase, so you
  can buy from the bottom of the list twice in a row. Reputation shops
  use the same smaller icons.
- **Quest givers:** the list of quests stands beside the quest's text
  and objectives, with the rewards in their own pane below them; a chosen
  reward still shows its full details.
- **The other service windows:** mail, trainers, mount trainers,
  innkeepers, waystones, mining lifts, the Housing Steward, repair (with
  durability and the total cost), character creation and the welcome
  window (its tips in two columns) share the new look; what each window
  does stays the same.
- **Crafting:** the recipe details use the same text sizes as the list,
  and the tier status reads more clearly; gathering sources show each
  zone's own level band.
- **Map & Quests:** the map and the quest column each take half the
  window. Zone names stay on one line, a little smaller at 1× and larger
  from 2×; choosing the Zones layer from the overview zooms in to 2×.

## 0.61.0 — the quests of levels 31–40 and the story's third chapter (2026-10-25)

**Map reset** needed: new quest places in the wilds of levels 31–40, a
few leaders gone and Provisioner Rattle at a new level change what world
generation builds, so an existing world's map is generated anew from its
seed. Characters keep their level, gear, inventory, money, quests,
professions, mounts and waypoints, as in every map reset; a quest of
levels 31–40 that no longer exists simply leaves the quest log. No
migration step. One known edge: if "Rattle's Bad Arithmetic" was in your
log before, it may already read ready without Rattle's kill.

- **Levels 31–40 reworked:** Stormvault Heights, Ashenward March and
  Glassroot Wilds (The Accord), Blackwind Rise, Bannerbreak Mesa and
  Thunderroot Wilds (The Throng) offer their quests at once from level
  30, each from its level, with no chain to follow outside the story.
  Far fewer of them are hunts: set a sighting frame at the Stormvault
  Survey Stand, loosen a snare on the Glassroot Carrier Path, secure a
  shroud bundle at the Blackwind Recovery Rest, seal a stolen storm
  vessel in Thunderroot, ready the reserve load, trim a signal lantern or
  secure a reading cord at the mining camps' loading grounds, and bring
  Corn, Melons, Chests, Iron Buckets, Wooden Ladders, Mushrooms and
  Frostfin to the outposts. Four zones end with a departure to the front;
  in Ashenward March and Bannerbreak Mesa the hosts give their front quests themselves.
  Rewards: a choice of Healing or Mana Potion IV, armor choices with an
  enchant and a weapon choice with two.
- **The story's third chapter:** at level 34 Toren Waterbarrel sends The
  Accord to a raided transport at the Ashenward Broken Load and on to
  Audra Wainholt, the Ashenward mining camp's foreman; at 35 Drek
  Rampbinder sends The Throng to the Bannerbreak Scattered Load and on to
  Greda Stonehaul of the Bannerbreak camp. After the camp raid, at 39 and
  40, the band's foremen send you to Nella Hedgeward or Yarra
  Standardmender, who point you to the Warmaster.
- **Optional group quests:** each zone's elite leader is one "Party:"
  quest at 38 with a choice of trinkets; nothing else needs it, so the
  band plays well alone.
- **A new quest item and object:** the Runner's Packet, which the bandit
  archers of the band's camps drop for "Words Worth Bringing Back", stays
  in your bags like every quest item; the storm vessel has its own look.

## 0.60.1 — a new look for every window (2026-10-25)

**Compatible:** no map reset and no migration step.

- **Every window looks new:** translucent dark panels with small rounded
  corners, clear buttons that light up under the mouse, tabs with their
  own icons and a gold line under the open one, and your faction and level
  in the header. Inventory, character, talents, crafting, furnaces,
  chests, vendors, trainers, mail, quests and the other windows all share
  this look; what each window does stays the same.
- **The map opens directly:** Z and the Map & Quests tab open the larger
  map at once, with the same tabs on top to move on to another page.
- **Readable in small windows:** the windows and their text stay readable
  in small game windows, at higher GUI scales and on high-density
  displays.
- **The Scout's quiver** shows its full arrow count beside the slot.

## 0.60.0 — the quests of levels 21–30, the capitals and the story's second chapter (2026-10-24)

**Map reset** needed: herbs and crops in new places, new quest places in
two band villages, every mining camp, Nhal Veyr and the wilds of levels
21–30 change what world generation builds, so an existing world's map is
generated anew from its seed. Characters keep their level, gear,
inventory, money, quests, professions, mounts and waypoints, as in every
map reset; a quest of levels 19–30 that no longer exists simply leaves
the quest log. No migration step.

- **Levels 21–30 reworked:** Frostbarrow Shelf, Whitebridge Shire,
  Lorindor and Moonfall Wood (The Accord), Ossuary Reach, Speargrass
  Reach, Whispering Reedlands and Totemwater Reach (The Throng) offer
  their quests at once, each from its level, with no chain to follow
  outside the story. Far fewer of them are hunts, and each zone's hunts
  ask for about three kinds of creature: trim a signal lantern at Rimebell
  Watch, check pickup records at Whitebridge's Market Close, cut snares,
  set up a sighting frame in Moonfall Wood, bring stolen banners home in
  Speargrass, free seized stores in the Reedlands, secure a reading cord
  in Totemwater, and bring Steel Bars to the six mines, whose leaders now
  work for their Miner's Guild. Each zone ends at its named troublemaker.
  Rewards: a choice of Healing or Mana Potion III early, two armor choices
  with an enchant and a weapon choice with two.
- **The six capitals reworked:** fewer, freer quests (47 instead of 64):
  torches for every envoy, the debtbound dead after dark and meat for the
  cooks in four of them, each capital's named culprit, and the cooks' and
  envoys' errands into the zones around, all open from their level.
- **An Alchemy lesson at your first capital visit:** at level 19 every
  envoy asks for an Elixir of Precision I. The capital's Alchemy trainer
  teaches the craft for free; Sunleaf and a Boar Tusk are found where you
  started (your start town's waystone takes you there), and the capital
  has a Brewing Stand.
- **The story's second chapter:** at level 24 the foreman of the
  Frostbarrow mining camp, Brodd Deeppeg, or of the Ossuary camp, Rellis
  Shalemark, sends you after the false papers; at 29 The Accord seals its
  finding at the Miner's Guild in Dur Brannoc, and The Throng posts a
  notice at the public register before Nhal Veyr's guild house.
- **Herbs for every level band:** Gravemoss and Sunleaf grow in every
  start zone, Dragonweed in every level-11 to 20 zone, Crimson Lotus at
  levels 21–40 on each faction's own half; Pumpkin grows in all six home
  zones and Frost Melon on The Throng's half too.
- **Quest items stay in your bags:** the Dispatch Folio and the Captain's
  Orders never go into a chest, the mail, a trade or the trash; dropping
  one destroys it, and it drops again while your quest needs it. With full
  bags nothing drops and a notice says so.
- **New quest objects and icons:** a signal lantern, a sighting frame,
  reading knots and a claim notice; the Dispatch Folio and both Captain's
  Orders show their own icons.

## 0.59.0 — the quests of levels 11–20 and the story's first chapter (2026-10-24)

**Map reset** needed: new quest places in the six capitals and in four
bandit camps change what world generation builds, so an existing world's
map is generated anew from its seed. Characters keep their level, gear,
inventory, money, quests, professions, mounts and waypoints, as in every
map reset; a quest of levels 11–20 that no longer exists simply leaves the
quest log. No migration step.

- **Levels 11–20 reworked:** Copperfell Foothills, Goldmead Vale and
  Starbough Vale (The Accord), Mournfen, Redtusk Savanna and Raincall
  Basin (The Throng) now offer 13 quests each, every one open from its
  level on, with no chain to follow (apart from the guild reports) and no need to arrive by the start
  zone's last quest. Far fewer of them are hunts: repairs, crafts and gathering
  for the villagers, a witness to find, records and supplies to recover
  in the bandit camp, snares to cut in the Lower Boughs and names to copy
  from the grave markers in Mournfen; each zone's hunts ask for three
  kinds of creature instead of eight to ten. Rewards: a potion choice
  early, two armor choices with an enchant and a weapon choice with two at
  the zone's end.
- **The story's first chapter:** at level 19 the envoy of every capital
  sends you to the Miner's Guild leader there; at 20 the leader sends you
  to a spot in the town (a yard, a landing, a court) to secure a record
  and decides the case when you return.
- **The quest log** names the zone of the place you took a quest in,
  also for a quest that several zones offer.
- **New quest objects:** a dispatch record, a witness record, held supplies
  and a snare bundle.

## 0.58.0 — the Miner's Guild and the town fixes (2026-10-24)

**Map reset** needed: new camps, rooms, lifts, guild houses and town fixes
change what world generation builds, so an existing world's map is
generated anew from its seed. Characters keep their level, gear,
inventory, money, quests, professions, mounts and waypoints, as in every
map reset; their position and home claim go with the old map, and the
containers in a housing claim come back through the Claim Stone's
Belongings tab. No migration step. Everybody's reputation starts at 0.

- **The Miner's Guild:** each faction has one, The Charter of Stone for
  The Accord and The Oathdelvers for The Throng; the game calls both
  "Miner's Guild". It serves only its own faction.
- **Mining camps:** 20 new camps, one in every level-11 to level-40 zone
  outside the capitals' zones, plus the 16 Battlegrounds war camps, each
  with a Foreman, a Camp Vendor and a lift. Camps show on the map's POI
  layer.
- **Lifts and rooms:** a camp's lift (a rope-drum hoist) takes you to a
  room at each ore tier's depth down to the camp's own tier: Level 1 at
  y −50, then −250, −450, −650, −950 and −1050. Right-click it and pick a
  level: free, no cooldown, not in combat. Rooms are lit and protected, no
  monster spawns in them, and water and lava stay out; three exits end in
  a plug of rock you dig through to start mining.
- **Reputation:** trade ores, gems, stone and sand (stone and sand at 1
  point per 50) at a Camp Vendor or at the Miner's Guild Exchange in your
  capital. Ranks 0 to 10 follow everything you have ever earned, so
  spending never lowers your rank; the Character page shows rank and
  reputation. Selling the same goods for copper still works. The mason no
  longer sells Cobblestone or Gravel.
- **The Camp Vendor** buys like every vendor, repairs your gear and sells
  the guild's goods for reputation, one row per tier, each opening at
  Reputation Rank 1 to 6.
- **Ore Sense and Treasure Hunt** (I to VI, one per tier, usable from
  levels 1, 11, 21, 31, 41 and 51, each only in its own depth, 30 minutes):
  Ore Sense marks a random ore or gem deposit within 16 nodes every 1–2
  minutes for 5 seconds, through the rock and for you alone. Treasure Hunt
  hides a Miner's Remains in solid rock 12–24 nodes away and marks it
  while you are near: dig it for coins, the tier's bar and sometimes a cut
  gem; it vanishes when you go more than 48 nodes away or log out, and the
  next appears about 90 seconds later. Both use their own slot, one at a
  time; the time left pauses while you are offline and goes on when you
  log back in, and a death does not end them.
- **Cloaks:** reach Reputation Rank 3, 6 and 10 for the three cloaks of
  the Miner's Guild achievement; the last one has wings.
- **Guild houses:** every capital has a Miner's Guild house in its trades
  district, with a headframe and an ore yard, the guild's leader and the
  Exchange counter.
- **Guild quests** (30): two gather quests for each depth from level 11
  on, offered at every own camp whose lift reaches that depth; with both
  done, a report to the guild's leader in the capital, which carries the
  guild's own story; a hunt near every camp with a choice of leather,
  cloth or bars; and in each contested level-31 to level-40 zone a raid
  on the enemy's camp under construction, with four guards and a named
  captain.
- **Town fixes:** Lethariel's bough stairs and the hall doors on its
  platforms are free to walk; the gatehouses of the five capitals with one
  have an inner stair with a landing and a wider opening to the deck; two
  gate guards walk opposite rounds on the city side while the third stands
  on the deck; every king's royal guards stand beside him and return there
  after a fight; Silverleaf's terrace stair has its missing step; every
  start town's waystone and mailbox stand at its centre by the
  Quartermaster.
- **Server admins:** stop the server, back the world up, run
  `python3 tools/migrate.py --world <world directory> --map-reset` from
  the new version's checkout (it packs the claims' containers), empty the
  map, raise `grug_reset_world` and start it
  ([updating a hosted world](README.md#your-own-world-or-server),
  [upgrade contract](docs/technical/upgrade-contract.md#35-the-pre-reset-pass)).

## 0.57.0 — the crafting window and the new start zones (2026-10-23)

**Compatible:** no map reset and no migration step.

- **A crafting queue:** while a job runs, the big button reads "Queue ×N"
  instead of "Craft ×N" and adds the next job: up to 5 jobs in all,
  crafts, enchants and upgrades alike, one after the other, while you are
  offline too. Their ingredients (and an enchant's item) are taken when
  you queue them; View Queue lists the waiting jobs, ✕ cancels one and
  gives everything back, and the small ■ beside the bar stops the running
  one. What does not fit into your inventory waits in the Overflow, which
  grows as needed, so a finished job is never dropped at your feet.
- **A wider crafting window:** one wide recipe box, the button beside Max,
  and under every box the bar, the stop button, one line naming the job
  and View Queue.
- **Recipe details:** "Recipe details" (and "Details" in the enchant and
  upgrade boxes) opens a page that names where each ingredient comes from:
  recipes, vendors with their price, creatures by level, the zones where it
  grows, the mining depth, trees, fishing and farming. "Open ▶" walks down
  the chain and "◀ Back" returns; an ingredient of several kinds opens a
  page of its kinds; "Select this recipe" chooses a recipe you know.
- **Favorites:** the star on a recipe marks it, and "Favorites only"
  beside "Craftable only" lists them.
- **Basic recipes come with your profession:** learning a profession or
  reaching a new tier also unlocks every Basic recipe its recipes need,
  such as Thread and the Patch Bolt; existing characters get them at their
  next login.
- **New start zones:** the six start towns offer fewer, broader quests
  (30 instead of 92), all of them at once: the boar and rat hunts from the
  first minute, three rats in one night. A task that is the same in every
  town is one quest: done in one town, it is done everywhere. A character
  above level 10 can take the new ones too; its level-11 quests stay.
- **Reward choices:** some quests let you pick your reward: two healing or
  mana potions, an armor piece of item level 5 and one of level 7 or 8
  with an enchant (cloth, leather or metal), and at each zone's last quest
  a weapon with a prefix and a suffix. The offer and the turn-in show the
  choices with their enchants; Complete waits until you pick one.
- **Story quests and closing words:** story quests get violet symbols and
  their own "Story" heading in the quest log (the start zones are free
  play; the story comes later), and a quest can end with a few closing
  lines at the turn-in, as each start zone's last quest does.
- **Simpler alloys and woods:** Embersteel is Steel + Emberglass and
  Abyssal Steel is Steel + Abyssal Crystal (no longer the alloy of the tier
  below); each graded wood is 2 planks plus its tier's ingredient (Iron
  Bar, Anthracite, Silver Bar, Emberglass, Abyssal Crystal). Embersteel and
  Abyssal Steel bars and the goods made from them sell for less (the
  Abyssal Steel Sword 125c → 88c), and the graded woods above Seasoned
  sell for 1c to 40c.
  Steel Bars, the iron bars of the bar door and trapdoor, are craftable: 6 Steel Bars (the metal) make 16.
- **Every dye can be made:** White from Bone, Yellow from Sunleaf, Red
  from Apple and Cyan from Marshbloom; the other colours and every wool
  follow from the mixes.
- **Vendors no longer sell leather, cloth or bars:** Leather, Light
  Leather, Linen Scrap and the Bronze Bar left the shelves; creatures drop
  them, and Bronze is Copper + Tin in the Dual Furnace. Thread and the
  tailor's wool stay. Selling a Bronze Bar now pays 2c instead of 1c, and
  the goods made from it a little more.
- **Flying over bays:** a bay's water near its shore now follows its
  zone's flight rule, so you no longer drop off your mount there; the open
  sea and the bay mouths stay no-fly.
- **Open chin, underneath too:** the cloth and leather head pieces with the
  open chin strip are see-through under the chin as well.
- **Server admins:** a world created with `grug_prepare_full_world = true`
  refuses to start after this update until its map is reset
  (`grug_reset_world`): its preparation fingerprint covers the changed
  water rules. Worlds in the default start-town preparation mode, which
  the hosting platform uses, are not affected.

## 0.56.1 — the hood (2026-10-22)

**Compatible:** no map reset and no migration step.

- **Cloth and leather head pieces have a hood:** it sits over the top and
  the back of the head in the piece's own colour, with a lining and small
  stitching or fasteners at its edge that grow finer with each tier, and an
  enchanted head piece colours that edge too. Bandits wear it as well.
  Metal helmets stay as they are.

## 0.56.0 — fixes from the big playtest (2026-10-22)

Fixes and wishes from the playtest with many players on 2026-10-21.
**Compatible:** no map reset and no migration step.

- **Monsters far below your level leave you alone:** from six levels below
  you, a monster's notice range shrinks by a fifth per level, and one ten
  or more levels below attacks only when you walk right into it or hit it.
  A monster you hit still fights back.
- **Calling for help:** a monster you hit calls the kin around itself, not
  around you, and the ones it calls don't call any others.
- **Archers come closer:** a ranged monster that cannot reach you walks
  (or flies) closer and then shoots, instead of standing still and firing
  arrows that never arrive. The Bandit Archer now moves its arm when it
  shoots.
- **Mounts fall and jump like you do:** a land mount falls as fast as you
  on foot and jumps just over two blocks. Riding, a fall hurts only when it
  is five blocks deeper than one that would hurt on foot, and a fall never
  throws you off; a hit from a monster or a player still does.
- **Sell from your second hotbar:** the vendor's Sell tab lists the items
  on the hotbar you are not showing too.
- **Quartermasters serve the whole faction:** every Quartermaster trades
  with all players of its faction; your own race's Quartermaster still
  gives you 10 % off.
- **Mana food for everyone:** a Warrior can eat a caster's dish and gets
  its health part.
- **Items float:** a dropped item or loot that lands in water rises to the
  surface and stays there.
- **Clearer enchants:** item tooltips mark the enchant lines `Prefix:` and
  `Suffix:`, and the enchanting station shows what a new enchant replaces
  ("Replaces prefix: …"); the line is orange, with a warning when you point
  at it, if the new enchant is a lower tier. Enchanted items in chests show
  the new lines after your next login, equipment change or level-up.
- **Open chin:** the bottom row of the helmet's front is see-through on
  every cloth head piece and on leather ones up to tier 5, so the chin
  shows.
- The town buildings are now stored as building templates that can be
  edited with a developer tool; towns and capitals look exactly as before.

## 0.55.1 — the profession debug command (2026-10-21)

For server admins. **Compatible:** no map reset and no migration step.

- **`/prof`** shows and sets an online player's professions, for testing:
  `/prof show <player>`, `/prof set <player> 1 weaponsmith T6` (or
  `/prof set <player> cooking 3` for Cooking and Alchemy), `/prof learn`,
  `/prof unlearn` and `/prof clear <player> <slot>`. The tier never goes
  above what the character's level allows: a level 12 character asked for
  T6 gets T2, and the answer says so. A profession it replaces loses its
  progress, as at a trainer. The player gets one chat line about it.

## 0.55.0 — shields, spellbooks and the Supporter Cloak (2026-10-21)

Your character now carries its offhand gear where everyone can see it.
**Compatible:** no map reset and no migration step; your character takes
the new look at its next login.

- **Shields and spellbooks in the hand:** a Warrior holds the shield on
  the left arm and raises it in front of the chest for Hold Ground and
  Unbroken; it grows a little with the tier. Mages and Priests hold their
  spellbook open in the left hand and lift it for frost and healing spells.
  Enchant colours and cracks show on both, as on armor.
- **The Scout's second weapon** hangs on the back as a flat image: the
  bow while you fight with the blade, the blade while you shoot, on your
  cloak when you wear one.
- **New shield and spellbook art:** every tier has its own shield and
  spellbook, in the hand and as a new icon; shields and spellbooks you
  already own take the new look too.
- **Simpler armor icons:** all 72 armor icons are redrawn with one bold,
  clear shape each, so helmets, chest pieces, leg armor and boots are easy
  to tell apart even in the small inventory slots.
- **The Supporter Cloak**, the first cloak with wings, for players who
  helped shape the game early on. It is not earned by playing: a server
  admin grants it with `/achievement grant <player> supporter` (and takes
  it back with `revoke`), even while the player is offline.
- The server setting **"Show shields, spellbooks and back weapons on
  characters"** turns the new look off again.

## 0.54.1 — glowing particle effects (2026-10-21)

The particle effects get stronger colours and shine in the dark.
**Compatible:** no map reset and no migration step.

- **Glowing and vivid:** every skill and proc effect shows its colour as
  intended instead of a greyish brown: holy gold, fire orange, frost blue.
  Lights, sparks, magic and fire shine at night and in caves without
  lighting up their surroundings; dust, smoke, mist and blood don't glow.
  Boss and monster effects, critical hits, absorbed hits and the level-up
  burst glow the same way.
- **Smite** now looks like a small Final Word: a short beam of light
  strikes the target and a small golden ring springs from its feet.
- **Meteor and Censure** fall faster: the burning rock and the seal of light
  appear later and drop quickly, still landing exactly with the impact.

## 0.54.0 — new armor (2026-10-21)

All armor is redrawn and gets real shapes. **Compatible:** no map reset and
no migration step; your character takes the new look at its next login.

- **Real shapes:** helmets, shoulder plates, bracers, skirts and boots stand
  out from the body. Each tier looks bigger and richer than the one below;
  metal is the bulkiest, leather layered, cloth smooth with ornaments.
- **New art for all three lines**, every tier in its own colours and with a
  new icon. Enchant colours sit on the cloth parts (prefix) and the
  fittings (suffix); a broken piece shows cracked.
- **Skirts and robes swing** with your legs when you walk, and your cloak
  hangs a little further back so it never cuts through them.
- **Helmets** hide the hair; the face shows through the opening, except
  for the closed metal helmets of the top two tiers.
- **Character page:** the model wears your armor and holds your weapon.
- **Guards, bandits and their kin** wear the new armor. Kings, royal guards
  and the fortress Generals wear royal armor in their people's colours and
  gold, without the gold elite glow; kings show their crown. The War
  Commanders wear their faction's colours.
- **Leather tier 4 is now "Hardened"** (Hardened Hood, Jerkin, Pants,
  Boots); your items keep working and take the new name after your next
  equipment change.

## 0.53.1 — fixes to the new classes (2026-10-20)

Fixes and wishes from the first look at 0.53.0. **Compatible:** no map
reset and no migration step of its own; a world still on 0.52 runs the
0.53.0 step once, as described there.

- **Area skills, cones and group heals** reach everything in their circle
  and up to 3 m above or below, through walls, step edges and corners; a
  floor 4 m or more away still stops them.
- **Tooltips show "Range: N m"** for every aimed skill, your talents and
  race included.
- **Flying:** the border warning starts 40 nodes out (was 48) and stays
  while you are near; on a flying mount the minimap shows where you may
  not fly in red.
- **Shields and spellbooks** name the classes that can really use them
  (shield: Warrior; spellbook: Mage, Priest).
- **The same trinket twice:** you may wear two copies. Bonuses add up to
  their cap; Last Light and Reclaimer's Mark fire once, and the second
  copy strengthens the effect by 5–30 % by its tier.
- **Races:** zombies and husks leave Undead alone by day and by night
  unless attacked; Elves get +3 m ability range (was +5); Dwarves' Thick
  Skin gives +5 % armor rating instead of less fall damage.
- **Skeleton archers** hold a bow.
- **Right-click** a ripe blueberry bush or an apple to pick it; left-click
  still works. Where you may not dig (towns, villages), you may not pick
  either.
- **36 skill and talent icons** replaced by simpler ones, readable at small
  size, weapons in their natural colours; eight of them return to their
  earlier look.

## 0.53.0 — the new classes (2026-10-20)

Every class plays anew: new skills, new talent trees and a new Talents
page. **Migration** needed: the server's host runs the migration tool once
on the stopped world (last point). No map reset, no new world. Your talent
points are reset: spend them again; your next respec is free.

- **Your own starting skills:** Warriors start with Strike and Charge,
  Mages with Fiery Spark and Ice Wave, Priests with Smite and Heal, Scouts
  with Loose, Sidestep and Sprint. Everything else comes from your
  talents.
- **New talent trees,** two per class, drawn as a map on the Talents &
  Skills page: a click buys a rank, a locked talent says what it needs.
  They unlock new skills (Flame Lance, Meteor, Rime Mantle, Bellow,
  Broadstroke, Hearten, Rebuke, Censure, True Draw, Split Shot, Parry,
  Flourish and more), turn some skills into others in place (Fiery Spark
  into Cold Spark, Strike into Retort, Loose into Bladecraft …) and end in
  one ultimate per tree from level 42: Fire Rain, Winter Field, Unbroken,
  Ruination, Haven, Final Word, Arrowfall or Close Dance. A new skill waits
  in the skill row until you drag it onto a hotbar.
- **A free basic attack for everyone,** first on a new character's
  hotbar; hold the button to keep attacking. If the selected skill cannot
  act, your basic attack fires once instead.
- **Every skill is instant.** A heavy one keeps you busy for a moment
  afterwards, and a weapon swing holds your next skill back by one swing.
- **Area skills** land on the ground under your crosshair after a short
  warning (also in caves); aimed at the sky they say "No ground found."
  and cost nothing. Area hits never crit.
- **Scouts no longer draw the bow:** Loose shoots at once and keeps
  shooting while held; with Bladecraft, left click swings your blade and
  right click shoots.
- **Health by class:** Warriors have more, Mages and Priests less (×1.2,
  ×0.8 and ×0.8; Scouts unchanged).
- **Gone:** Cinderfall, Glacial Ward and Pinning Shot, and every old
  talent.
- **New look and sound:** 25 new skill icons, new skill effects in each
  tree's colours and 20 new skill sounds (Blink has one now).
- **For the server's host:** stop the server, back the world up, run
  `python3 tools/migrate.py --world <world directory>` from the new
  version's checkout and start it
  ([updating a hosted world](README.md#your-own-world-or-server),
  [upgrade contract](docs/technical/upgrade-contract.md#1-four-outcomes)).
  The tool resets every character's talents (all points back), clears the
  old talent timers and removes the three retired skills from both
  hotbars and the bags; at the next join each character with a class sees
  one line, "Your talent points have been reset.". An older world moves
  to 0.53.0 in one update, crossing every map reset and step in between.

## 0.52.1 — surf at the coast, a sound under water, towns that sound like they look (2026-10-20)

Three ambience wishes from the 0.52.0 check. **Compatible:** no map reset
and no migration step; characters keep everything.

- **Surf at the coast:** within about 16 nodes of the sea the landscape's
  bed blends into the sea surf, full at the water line; on the water and
  over the open sea only the surf plays. Whether water is sea now comes
  from the map, so lakes, ponds, swamp pools and rivers inland never play
  the surf, and a cliff top above the sea still hears it. Beaches no
  longer play the surf by themselves (many lie far inland); they keep the
  bed of the land around them. No owls or other calls over the sea.
- **Under water:** diving plays a calm underwater bed (two recordings the
  user picked, one at random per dive) and nothing else.
- **Start towns:** a start town sounds like its own ground, whatever
  landscape lies under it: the human, elf and dwarf towns the temperate
  meadow and forest bed, the orc town the savanna, the troll town the
  jungle, the undead town the blight.
- `/ambience debug` shows the sea share, both levels and the playing file.

## 0.52.0 — ambience by landscape and height, the class rework's groundwork (2026-10-20)

The background sounds follow the landscape under you and your height above
or below the ground, real caves sound different from tunnels you dig, and
animals call now and then. The first step of the class rework is in: your
classes and talents play as before (only Mend's timing changes), the skill
row scrolls, most skill icons are redrawn and the selected skill shows a
small glow on your weapon. **Compatible:** no map reset and no migration
step; characters keep everything.

- **Sounds by landscape:** the background bed follows the landscape you
  stand in instead of the people's region. All temperate forests and
  meadows share one bed (the elves' and the dwarves' forests too), the
  savanna has the orcs' bed and the jungle the trolls'. New beds: quiet
  desert birds and crickets in the badlands, frogs in the swamp, mountain
  air and birds in the crags (silent at night), a snowy afternoon in the
  snowy crags (day and night), and "Abandoned Fields" on the
  Battlegrounds. New nights: owls and insects in the temperate lands, four
  night choruses in the jungle, frogs and a late evening in the swamp,
  crickets in the badlands. Walking from one forest into another no longer
  changes the bed.
- **Sounds by height:** digging down, the bed fades out by 15 nodes below
  the ground; building or flying up, it fades between 10 and 60 nodes
  above it, and a soft wind rises from 30 nodes up. On the highest peaks
  a quiet wind plays under the bed. Swimming and boats count from the
  water surface, so the bed stays there. Towers count as up, the ground
  around them decides.
- **Caves:** a real cave fades in a quiet cave bed (deep below, the
  crystal-cave bed); a tunnel you dig stays silent. A large dug hall counts
  as a cave.
- **Animal calls,** now and then and far off: crows by day on the
  Battlegrounds and in the blighted lands, hawks by day in the crags and
  the badlands, owls at night in the temperate lands, wolves at night in
  the crags and the pine hills. None underground or high on a tower.
- **Fires and water underground:** a burning furnace or flowing water near
  you is now heard in a mine as well.
- **The underground sky and fog** switch by the depth below the ground
  (more than 20 nodes down, back above 16) instead of at a fixed height,
  so a tunnel inside a mountain looks like underground too, and a level
  tunnel under hills does not flicker.
- **Dropped sounds:** the elves' blackbirds, the graveyard wind, the
  orcs' wind, the dwarves' storm and two dark cave beds.
- **`/ambience debug`** shows a line with the landscape, its sound group,
  your depth, the cave reading and the beds' levels.
- **Mend** heals 3 s after the cast and then every 3 s, four times, each
  heal counting from your own cast (before, all Mends ticked on one shared
  beat).
- **The skill row** in Talents & Skills scrolls sideways once you own more
  skills than fit; the talent text above it is a little shorter.
- **Redrawn skill icons:** 19 of the 22 skills have new icons in one
  painted style; Cinderfall, Glacial Ward and Pinning Shot keep theirs for
  now.
- **A glow on your weapon:** the selected skill shows a small animated
  accent of its talent tree on the weapon in your hand, in first person:
  embers, rime, steel, rage, warm healing light, judgment gold, wild green
  and shadow, drawn for each weapon type (the bow follows its draw). Strike
  and an empty hand show none; other players do not see it.
- **Groundwork for the new classes** (not playable yet): the new talent
  trees exist with their backgrounds and talent icons, and admins can look
  at them read-only (`/talent_preview`). Your talents stay as they are
  until the class update, which will reset every character's talents with
  all points refunded.

## 0.51.0 — land zones and the sea (2026-10-19)

A larger sea with a wide coastal belt, natural bays and channels, seabed
meadows, shipwrecks and creatures of their own, the sea coloured by depth
on the map, and a few characteristic changes in every land zone: calm
ground textures, new plants, ruins, graveyards, cairns, statues and
varied bones. **Map reset** needed: world generation changed, so an
existing world's map is generated anew from its seed. Characters keep
their level, gear, inventory, money, quests, professions, mounts and
waypoints, as in every map reset; their position and home claim go with
the old map, and the containers in a housing claim come back through the
Claim Stone's Belongings tab (since 0.50.0). No migration step: the new
version reads every character as it is.

- **A larger world:** the sea reaches 450 nodes farther east and west and
  400 farther north and south. The land stays exactly where it was.
- **Bays:** no more specks of open sea at a bay's rim, and a bay opens into
  the sea through a natural mouth instead of a straight cut.
- **The coastal belt:** the open sea now begins about 250–350 nodes off
  the coast (was 80). The belt belongs to the zone on the land beside it:
  its level, faction and PvP rule. It deepens gently, about 3 nodes deep
  25 nodes out, 11 at 150 and 18 at 300.
- **Dragon channels:** the straits to the two dragon islands are shallow
  natural channels, 9–11 nodes deep, with their island's level 60; a boat
  passes everywhere. They still have no PvP rule.
- **Protected water:** bay, belt and channel water 24 nodes or more off the
  coast cannot be built on, dug (the seabed included) or claimed, like the
  open sea; a refused try says "Deep water – protected". The shore nearer
  than 24 nodes stays as editable as its zone, and lakes and rivers are
  never protected. A Claim Stone may reach bay water only within 24 nodes
  of the coast.
- **Seabed growth:** coral patches down to about 10 nodes, kelp meadows
  down to about 20 (never reaching the surface) and seagrass meadows in
  three kinds down to about 14, in the belt, the bays and the channels.
  The open sea stays bare. Meadows thin out toward their edges, with
  single tufts beyond, and coral patches have ragged rims. Seagrass, kelp
  (now a kelp of our own) and the lakes' waterweed sway gently for every
  player, with or without the "Waving plants" setting. Seagrass and kelp
  you dig leave sand and grow back near players; coral does not.
- **Shipwrecks:** four kinds (a hull, a bow, a stern and a debris field)
  lie on the protected seabed of the belt and the bays, up to 14 nodes deep
  (mostly 7–11),
  at most four per zone and about 55 per world, with kelp growing round
  them. A hull's broken mast reaches near the surface.
- **Water creatures:** five new families, all silent:
  - the **tortoise** (Pond Terrapin to Stoneback Tortoise) in the coastal
    shallows and at lakes, neutral, following you ashore when struck;
  - the **frog** (Marsh Frog to Blackwater Toad) at lakes, rivers and swamp
    pools, hostile, following you ashore;
  - the **stingray** (Sand Ray to Thornback Ray) in deeper belt, bay and
    channel water at least 16 nodes from land, and the level-60 Wyrmwake
    Ray in the dragon channels;
  - the **Bay Shark** (level 30) in the deep middle of the bays and the
    rare elite **Abyssal Shark** (level 70) in the open sea beside the
    Kraken;
  - the **Tide Goby**, a small fish in any sea water (no XP).

  The tortoise, the frog and the stingray take the level of the zone around
  them (the sharks have fixed levels); the level 1–2 home belts
  have no frogs and no stingrays. Each drops its band's fish (the tortoise
  and the frog sometimes meat too; the Abyssal Shark 3–6 Storm Tuna), and
  quests can name the tortoise, frog and stingray like any zone creature.
- **Amphibians swim:** the tortoise, the frog, the crocodile and the crabs
  swim at one height just under the surface instead of bobbing up and
  down, and water never hurts them; the frog swims with a stroke. Other
  creatures still keep their heads above water as before.
- **Fish in lakes:** Reed Angelfish swim in wild lakes and in the lakes of
  Kezamba and Lethariel; no fighting creature lives in a capital's lake.
- **Swimmers let go at the shore:** a stingray or shark whose target
  leaves the water onto a beach, bank or pier gives up, heals, ignores
  that player for a moment and swims back. In the water or in a boat you
  stay in reach.
- **The map:** the sea is coloured by depth: light at the coast, a middle
  blue over the belt, the bays and the channels, dark over the open sea,
  blending softly into each other. Bay shores get the coast line. The map
  covers the larger world, at 1215 × 1080 (normal) or 3600 × 3200 (high);
  at 1x, names and icons look a little smaller. It is rendered anew at the
  first start (about 14 seconds at normal quality, about a minute at high).
- **Calm grounds:** many ground textures are larger and calmer, one
  picture over 2 × 2 nodes with no visible grid: the swamp's wet grass and
  mud, dry mud, both moss soils, the undead bone litter and blight dirt,
  the jungle's canopy litter, the elves' silver litter, mesa clay and sand,
  above and under water.
- **The swamp:** its own muted Swamp Moss ground (digging gives mud), and
  the elf forest's moss soil is muted too. Hanging moss hangs as one
  continuous strand with a tapered tip; digging the lowest piece moves the
  tip up, digging a middle piece drops the pieces below it. The papyrus
  on dirt pedestals is gone (see the shores below).
- **The jungle:** lianas hang from the leaves of jungle and kapok trees
  (Kezamba's too), with Ruby Fan, Ember Star and Violet Fan flowers, ferns,
  jungle bushes and fallen kapok logs.
- **The undead lands:** small graveyards with steles and crosses, fallen
  and sunken gravestones and a fence here and there; ruined arches,
  columns and wall corners, a collapsed crypt now and then, kneeling
  mourner statues, obelisks, fallen gravewood logs and stumps, grave
  mounds. Bones are rarer and varied: skulls, ribcages, spines, scattered
  long bones and fragments instead of one bone pile.
- **The dwarves' crags:** boulders, two kinds of cairns, sparse lichen
  patches on gravel and stone, Alpine Cushion and Alpine Windshrub, dead
  pines on the snow, and small ice patches in the snowy crags.
- **The orc badlands:** steep slopes and mountains show ochre, sienna,
  chalk and umber clay bands by height; flat ground stays mesa clay. Bones
  and withered bushes lie about.
- **The elves' forests:** ruins, statues, fallen logs and the pastel
  flowers Blush Star, Lilac Bells and Cream Cups.
- **Beaches and shores:** small gravel patches in dry sand (on lake and
  river banks too); papyrus grows 2–4 tall right on the sand by the water
  in the warm zones, no longer on a pedestal; marram grass on dry sand and
  driftwood on the beaches.
- **Lakes:** wild lakes have lily pads near the shore and waterweed on the
  bed, and both grow back near players; Kezamba's and Lethariel's lakes
  have lily pads and waterweed too, as do the start towns' ponds.
- **Towns:** the start towns have about half as many trees; Stillgrave
  keeps its graveyards and has only scattered bones elsewhere; the
  capitals' cores have much less and patchier ground cover (Nhal Veyr far
  fewer bones), and the rest of each capital's ground has sparse plants of
  its zone (a few bones at Nhal Veyr).
- **Town graveyards:** every town's graves are the new gravestones
  (Stillgrave, Nhal Veyr, Kezamba, Highcourt, Gor Drazhak, Dur Brannoc and
  Lethariel), and the bones in Stillgrave and Nhal Veyr are the varied
  pieces.
- **Drops:** a decorative block gives an ordinary block (cobblestone,
  stone, silver sandstone, wood, a stick; a clay band gives mesa clay, the
  swamp moss mud). Decorative plants and bones give nothing; that now
  includes ferns and marram grass everywhere.
- **Plants that come back:** the new flowers, alpine plants, lichen,
  papyrus and marram grow back near players like the other wild plants.
  Lianas and hanging moss come only with their tree, bushes and coral not
  at all.
- **Server admins:** a server on 0.50.x (the production world) moves to
  0.51.0 with this one map reset and no migration step; a world on 0.48.x
  also crosses 0.49.0's reset, and one reset covers both. Before
  the map is emptied, the migration tool's pre-reset pass packs every
  claim's containers (declaration `map_reset_pass` 0.50.0). The first
  start renders the larger map; a full preparation covers about a quarter
  more tiles, all of them sea.

## 0.50.2 — where a Claim Stone may go, and where claims are (2026-10-17)

Existing worlds play on: no migration step, no map reset, no new world. The
world map re-renders once at the first start (about 10 seconds longer).

- **Claim Stone preview:** while you hold your Claim Stone, the minimap
  shows where it may go. Ground a claim may not cover is red: the other
  faction's land, level 1–10 and 31+ zones, capital zones, land that is not
  your faction's home, the coastal shelf and the sea, and towns, villages,
  camps, points of interest and landmarks with their 16-node distance.
  Every other claim is red too, drafts included; a draft another player
  places nearby shows at once and goes when it is picked up or crumbles.
  Your own 101 × 101 square is green on your arrow: where it touches no
  red, the claim fits (the stone itself still needs room above it and must
  stand at y −100 or higher). The red is drawn a little generously, so a
  square that only touches red may still fit.
- With the minimap switched off, it appears while you hold the stone and
  goes again afterwards. Any other item in your hand shows the normal
  minimap.
- The placement rules and their messages are unchanged.
- **Your home by name:** inside a claim the line under the minimap, the
  zone banner and the map window say "Your Home" in your own claim and
  "<name>'s Home" in anyone else's, right to its edge and from y −100
  upwards, so you can see where its protection ends. The territory line
  stays.
- **Claims on the minimap:** without the stone in hand, the minimap frames
  your own claim in green and every other claim in yellow. With the stone
  in hand, the preview above shows instead.
- **Zone banner:** a new place or territory now replaces a banner that is
  still showing at once, and the last one stays its full 4 seconds; until
  now a showing banner held the next one back.

## 0.50.1 — a complete dry run before a map reset (2026-10-17)

Existing worlds play on: no migration step, no map reset, no new world.
Nothing changes in the game.

- **Server admins:** `tools/migrate.py --check --map-reset` is now a
  complete dry run of the pre-reset pass. It reads every map block of every
  housing claim, refuses for the same reasons as the pass, reports what
  the pass would pack and writes nothing. A check that passes means the
  pass will not refuse on the same unchanged world.
- **Server admins:** the pass also accepts a world recorded as 0.48.0 (a
  world moved to 0.48.1 and not started since); 0.48.1 changed nothing the
  pass reads.

## 0.50.0 — two hotbars and belongings kept across a map reset (2026-10-16)

Existing worlds play on: no migration step, no map reset, no new world.

- **Hotbar A and B:** two buttons, "A" and "B", switch between two hotbar
  layouts. They sit next to the hotbar on every inventory page, at every
  station (furnace, workspaces, chests, bookshelf, vessels shelf, Claim
  Stone), in the mail's Write tab and in the quick menu (E). Your current
  hotbar is A; B starts empty. A skill may lie on both. Switching works in
  a fight too: it cancels a cast, a draw or eating in progress, at most
  about four times a second. Crafting, arrows, quest turn-ins and the
  Claim Stone's fuel take from the hidden layout last; the merchant does
  not offer to buy what lies there, and the repair quote includes it.
- **Talent unlocks** no longer put the new skill on your hotbar: drag it
  from Talents & Skills to the layout you want. The class kit still lands
  on the hotbar you see.
- **Belongings across a map reset:** when the server regenerates its map,
  everything in your housing claim that holds items comes back: chests,
  locked chests, furnaces, bookshelves and vessels shelves with their
  contents, other stations as plain items with their contents in a packed
  chest, and the Claim Stone's remaining fuel as charcoal. They wait in a new **Belongings** tab of your Claim Stone
  once you place a new one and activate it with coal; you are told at
  login, and the Housing Steward says so too. A packed container is
  bound to you (it cannot be dropped, stored, mailed or sold) and becomes
  the container with its exact contents when you place it. Empty
  containers come back as plain items. Nothing waiting is lost when the
  stone is picked up or destroyed. **Server admins:** this happens at
  every map reset from this version on, run by the migration tool before
  the map is emptied (upgrade declaration schema 3, `map_reset_pass`).

## 0.49.1 — fix after the first 0.49.0 feedback (2026-10-16)

Existing worlds play on: no migration step, no map reset, no new world.

- **Mail:** letters, replies and messages to the admin hold up to 4,000
  characters (was 1,500), and a hint under the message field says so. A
  longer text is not sent: the status line names its length and the
  limit, and the text, the attachments and your money stay. A reply quotes
  at most 500 characters of the original, ending in " [...]".
- **Stations:** the furnace, chests, the bookshelf, the vessels shelf,
  the Claim Stone and the profession workspaces show your whole bag: the
  hotbar below, the rest of your inventory and your bags scrolling in three
  rows above it. Shift-click moves items between the station and your bags.
- **Furnace:** the fire and the arrow run smoothly over the burn and
  cooking time, and the window is no longer sent again every second (about
  a tenth of the traffic while a furnace is open), so scrolling the bag is
  no longer interrupted.
- **Doors before people:** a right-click on a closed door opens it, also
  when a villager, quest giver or vendor stands right behind it.
- **Drops:** a drop that kept sliding slowly over the ground and could not
  be picked up now settles where it really lies, and a click on a drop in
  reach picks it up. It happened when a network packet was lost, more
  often in busy places.
- **Walking legs:** guards, leaders, bandits, mirefolk, villagers and
  goblins move their legs at a pace that fits their walking speed.
- **PvP fortresses:** the floating wagon wheel is gone from fortresses
  generated from now on. A world coming from 0.48.x or earlier passes
  0.49.0's map reset on this update, so its fortresses are built anew
  without the wheel. **Server admins:** only a world that already runs
  0.49.0 keeps its wheels; dig them by hand in both fortresses (Ashenward
  Bastion and Bannerbreak Warhold).

## 0.49.0 — faster world generation and gameplay polish (2026-10-16)

The world generates much faster, above all underground, with ores, gems
and cave plants now placed by the engine's own map generator, and a round
of gameplay polish: postage at Send, item tooltips when selling, the Claim
Stone in your bags, the starter kit on the hotbar, kill XP and the rare
tier, creatures that find their way round bushes and trees, smaller
blocks in the hand and a half-buried onion. **Map reset** needed: world
generation changed, so an existing world's map is generated anew from its
seed. Characters keep their level, gear, inventory, money, quests,
professions, mounts and waypoints, as in every map reset; their position
and home claim go with the old map. No migration step: the new version
reads every character as it is.

- **Ores, gems and cave plants** come from the engine's own map generator.
  Every depth layer holds them about as often as before (counted within a
  few percent of the table); gems lie as single nodes or pairs, coal and
  ores in clumps. Ores and gems now also lie under towns and deep water.
  Mountains and raised land the game builds above the engine's ground
  hold ores at the same rate. Cave Cap and Ember Moss grow on cave floors
  in their depth bands, about one in every 1,500 to 2,000 floors as
  before, under towns too.
- **Faster world generation:** going deep now generates almost
  instantly: a chunk below about y −113 costs the game no work of its own
  (about 40 chunks per second instead of about 2 on one core). New land at
  the surface generates about twice as fast, the next chunk of a column
  about two and a half times as fast. The engine's own v7 mountains are
  switched off; the land you see is the game's and stays as it was, but
  fewer caves open in the top tens of blocks under hills and highlands.
- **Trees and decorations are placed anew:** every tree, plant and
  gathering node is drawn by a faster rule, as many as before at other
  spots; tree shapes and rotations still vary.
- **Town protection:** the protected ground under a town now ends 80
  blocks below the town (was 100). Digging beside and under a town works
  from there; the town's own ground still cannot be dug through.
- **Mail and selling:** the Write tab shows the postage rule ("Postage:
  5c per letter + 30c per filled slot", paid when you send); Send charges the
  attachments as they are at the click, once, and the line names the
  amount ("Letter sent to X. Postage paid: 65c."); the text you typed
  stays. On the merchant's Sell tab, hovering an item shows its tooltip
  with its quality, stats and enchants.
- **The Claim Stone** may lie in any of your bags as well as the main
  inventory and the hotbar, and sorting leaves it where it is; chests,
  stations, equipment slots, trades and mail still refuse it, and
  dropping it still destroys it. The Housing Steward shows "Receive Claim
  Stone" only when you can receive one; otherwise the reason stands in
  its place (below level 20, a stone already placed, a stone already
  carried). With a full inventory the button stays and the click asks you
  to make room.
- **Starter kit and skills:** a new character finds its apples on hotbar
  slot 7 and its torches on 8. When a skill a talent unlocks finds the
  hotbar full, the rightmost item that is not a skill moves into your
  inventory and the skill takes its slot; with no room there either, the
  skill waits in the skill row as before.
- **Kill XP and the rare tier:** a kill pays 10 % less per level below
  yours (was 15 %): 3 below 70 %, 9 below 10 %; from 10 below it pays
  nothing and the name line shows gray with (no XP) (was 7 below). Above
  your level nothing changed. A rare (★, violet, twice the size) now sits
  between a normal and an elite: 2.5 times a normal's health, 1.4 times its
  damage and twice its XP (was 5, 2.2 and 6 times), with its size, tint,
  warning and loot as before.
- **Creatures that chase you:** zombies, giant rats and other creatures
  reach you behind bushes and tree trunks, also one or two blocks above
  them: their route steps round low leaves and, for wide creatures,
  round trunks, and a creature that gets stuck looks further round each
  time. Archers and other creatures with a ranged attack that lose sight
  of you walk round the cover until they see you again, then stop and
  shoot; they never shoot into cover. Flyers and the kings behave as
  before.
- **Looks:** a block held in the hand (dirt, stone, slabs, stairs) shows
  at 70 % of its old size in third-person view and to other players, NPCs
  included; tools, torches, plants and the first-person view are
  unchanged. The wild onion and the grown field onion sit half in the
  ground; the onion item is unchanged.
- **This release needs a map reset** (for the server's host): stop the
  server, back the world up, empty the map, raise `grug_reset_world` and
  start it ([updating a hosted world](README.md#your-own-world-or-server),
  [upgrade contract](docs/technical/upgrade-contract.md#1-four-outcomes)).
  No migration step for 0.49.0; a world older than 0.48.0 still runs
  `python3 tools/migrate.py --world <world directory>` for the steps it
  crosses. The game now sets the v7 flag `nomountains` itself and writes
  it over the world's `map_meta.txt` at every start, so a world created
  with the old flags needs nothing beyond the map reset. The first start
  after the reset, like a new world's, is ready about 13 s sooner (66
  instead of 79 s on the measuring PC). The server uses about 30–40 MiB
  more memory for the map generator's larger column cache.

## 0.48.1 — fix after the first 0.48.0 playtest (2026-10-14)

Existing worlds play on: no migration step, no map reset, no new world.

- **Inventory:** the bags' slots flow on in rows of eight. A bag starts
  right after the last slot of the one before, so three Small Bags fill
  one and a half rows instead of three half-empty ones.

## 0.48.0 — mail, plants and light, selling, smaller bags (2026-10-14)

Mailboxes beside every waystone of the capitals and starting villages,
letters with attachments between players and to the admin, plants that
need light (and some that do not), Melon and Mushroom as crops, a salt
pan, a vendor that buys almost everything, leaves and cactus as fuel, a
daytime band beside the minimap and bags at half size. **Map reset**
needed: the mailboxes are placed by world generation, so an existing
world's map is generated anew from its seed. Characters keep their level,
gear, inventory, money, quests, professions, mounts and waypoints; their
position and home claim go with the old map. **Plus a migration step:**
the bags shrink at each character's next join, and what no longer fits
arrives by mail (the "Bags" point below).

- **Mail and mailboxes:** every capital and every starting village has a
  mailbox on its waystone's pad, two blocks east and one north of the
  stone. It opens a window with Letters, Announcements, Write and To the
  admin. Write to any character of your own faction, online or not, once
  it has joined since the update: postage is 5c a letter plus 30c for
  each attached stack, up to four stacks ("Send (65c)"; if you change
  the attachments after the window was drawn, the first Send shows the
  new postage and the second pays it). Soulbound items, skills and mount items cannot be sent. A mailbox
  holds 50 player letters; every letter is deleted 30 days after it
  arrived, its attachments too. Take all moves every attachment into your
  bags or none. Reply quotes the letter; Report sends a player letter to
  the admin. An envelope beside the minimap counts unread letters (1–9,
  then 9+).
- **The starter quest and letters:** every character gets the quest "Use
  a mailbox in one of the cities" (30 XP and 25c) and a welcome letter;
  existing characters get both at their first join. At level 15 the
  Riding Trainer writes (only while you own no riding tier), at level 20
  the Housing Steward (only if you never had a Claim Stone).
- **Writing to the admin** is free: pick a topic (Feedback, Bug report,
  Question, Player report, Other); the game version and the mailbox are
  attached. Up to five open messages; each shows Open, Answered or Closed,
  and an answer arrives as a letter from "Server Admin". The admin can
  also send letters to one player or announcements to all.
- **Plants and light:** a growing crop needs daylight or torchlight (light
  8, measured as at noon, so outdoor fields still grow at night and a
  torchlit field grows indoors); in the dark it pauses and keeps its
  progress. Cave Cap, Mushroom and Ember Moss grow in the dark. Papyrus
  grows on any soil or sand near water, cactus on sand or mesa clay, both
  indoors by torchlight; digging a piece takes every piece above it, so
  leaving the bottom piece keeps the plant. Saplings grow only in
  daylight (a glass roof lets it through; torches do not help).
- **New crops, spores and salt:** Melon and Mushroom are crops (Melon
  Seeds, Mushroom Spores); the seeds of Cave Cap, Mushroom and Ember Moss
  are called Spores. Salt Crust is no longer a crop: the **Salt Pan** (3
  Embersteel Bars, a Water Bucket and a Salt Crust) placed near water
  fills with Salt Crust, also in the dark; right-click scrapes it. Salt
  Crust Seeds you still hold become Salt Crust. Rock Salt and Salt Crust
  now regrow in the wild. A bucket of river water is a "River Water
  Bucket" and goes into no recipe; a Water Bucket filled in 0.47 must be
  poured and refilled once before the Salt Pan recipe takes it. Every
  plant item has a line on how it grows or where it is found, and the
  wild crops (Potato and Corn in the meadows, Melon in the jungle) look
  like grown plants.
- **Selling almost everything:** vendors buy potions, dishes, seeds,
  tools, crafted bags, stations, blocks and building materials. Cheap goods
  sell in lots: "Cobblestone x143 · 1c per 50 · All (2c)" sells 100 and
  leaves 43; below one lot the row is greyed ("Need 50 to sell"). Stone,
  sand, gravel, leaves and saplings sell at 1c per 50, logs and cactus at
  1c per 20, planks at 1c per 99; the Mason's cobblestone, gravel and
  bricks now sell in these lots too. Crafted goods pay half the value of
  their materials, storage blocks nine times their item. **Everything that
  sold in 0.47 sells for exactly the same price**; only the Small Bag's
  buy-back follows its new price (1c). The Bag of Coins, the Fallen Crown,
  the Captain's Orders, soulbound items, dirt and the like stay unsellable,
  and so does the Salt Pan for now. All takes from your main inventory
  and the hotbar before the bags.
- **Fuel:** cactus burns 15 s in a furnace (about one and a half bars),
  leaves 2 s (five per bar).
- **The daytime band:** a small band shows where the day stands, without
  numbers: the long day with the sun, the short night with the moon, the
  coming phase entering from the right. It stands in one row with the mail
  icon, the same height, left of the minimap along its top edge; with the
  minimap hidden the row moves into the top-right corner with "Now
  playing" right below it, and the quest tracker keeps its place.
- **Bags:** every bag holds half as much: 4, 8, 12 and 16 slots (were 8,
  16, 24 and 32). The Small Bag costs 20c (was 80c). At each existing
  character's first join after the update, the inventory and bags are
  sorted once into the new sizes (the hotbar and equipped gear stay as
  they are); what no longer fits arrives as "Lost and Found" letters of
  four stacks each, with one line in the feed. Make room, then Take all.
- **New art:** the mailbox, the envelope icon, the daytime band with sun
  and moon, the admin shield and the NPC seal; Cassava, Wild Onion,
  Pumpkin, Melon, Mushroom, Sunleaf, Gravemoss, Wild Cocoa and the Salt
  Pan.
- **This release needs a map reset and a migration step** (for the
  server's host): stop the server, back the world up, empty the map, run
  `python3 tools/migrate.py --world <world directory>` from the new
  version's checkout, raise `grug_reset_world` and start it
  ([updating a hosted world](README.md#your-own-world-or-server),
  [upgrade contract](docs/technical/upgrade-contract.md#1-four-outcomes)).
  The tool only marks each character; at its next join the game sorts its
  bags into the new sizes and mails the rest. Mail lives in the world's
  mod storage, not in the map, so letters survive this and later map
  resets. The new privilege `mail_admin` opens the Admin Mail tab
  (messages to the admin, answers, admin letters and announcements); the
  server's admin has it, anyone else needs `/grant <name> mail_admin`. A
  world on 0.45.1 (or 0.47.0) moves to 0.48.0 in one update, crossing
  every map reset and step in between (0.46.0, 0.47.0 and 0.48.0).

## 0.47.0 — trees, mining progression and crafting feedback (2026-10-14)

New trees grown from each world's seed, a swamp worth walking through, a
mining ladder with Anthracite and Steel, quieter furnaces, crafts that land
in your bags and recipes you discover by holding their ingredients.
**Map reset** needed: world generation changed, so an existing world's map
is generated anew from its seed. Characters keep their level, gear,
inventory, money, quests, professions, mounts and waypoints; their
position and home claim go with the old map. **Plus a migration step:**
the copies of tool capabilities that crafted and broken tools keep are
rebuilt at each character's next join (last point below).

- **Trees and forests:** every tree species grows from a generator with a
  stem, limbs, twigs and round, uneven crowns, and every world has its own
  trees: 32 shapes per species (16 for the kapok) made from the world's
  seed at each start. Thick trunks have slanted, eight-sided sides,
  limbs join the trunk, twigs reach into the leaves, and apple, jungle and
  kapok trees put roots on the ground around them. A partly felled thick
  trunk shows cut wood. Jungle trees have a new deep red-brown bark. Every
  trunk piece drops its log; the pieces cannot be placed. Leaves decay
  once no wood of their tree is within 3 blocks. Wild forests are about
  as dense as before, with crowns that sometimes interleave, and a
  planted sapling grows a tree of the same kind (apples on it regrow).
- **Towns and capitals:** town trees come from the same generator. Town
  groves are denser and never empty, start towns gain trees on free
  ground, and the six capitals get trees on the open grass between their
  districts and in their yards (about 1,560 on a world, different on
  every world), never on streets, squares, doors or near an NPC. The
  stone kerb round each capital plot is gone.
- **The swamp:** the ground mixes mud, lighter and mottled mud, wet grass
  and moss soil. Small pools one or two blocks deep with waterlilies and
  reeds lie on flat ground and never spill; reeds, cattails, ferns, tall
  grass and moss carpets grow round them. Swamp trees stand low and
  crooked on short stilts, with sparse olive leaves and hanging moss.
  Crocodiles, bog oozes and bog fowl spawn on all the new grounds.
- **Mining and ores:** an ore that belongs to the next layer lies only in
  the lower half of the layer above it: no Iron above y −50, Silver
  below −400, Emberglass below −600, Abyssal Crystal below −850. Iron now
  needs a Bronze pick ("Requires a Bronze pick"); Wood and Stone picks no
  longer dig it, and every other dig time stays the same. **Anthracite**
  is a new ore from y −200 (with an Iron pick) that replaces Coal from
  y −300 down; below −300 there is no Coal. Anthracite burns 120 s in a
  furnace (Coal 80 s), and 1 Anthracite and 1 Stick make 10 Anthracite
  Torches, which light wider (14) and keep cave creatures about 6 blocks
  away (a Coal torch 4).
- **Steel and furnaces:** Steel is Iron Bar + Anthracite in the Dual
  Furnace, and only that. Every alloy takes 10 s, like a bar. The Dual
  Furnace now plays the furnace's fire sound, both furnaces play it at
  60 % of the old volume (camp fires are unchanged), and a dug furnace
  falls silent within a quarter second.
- **Claim Stone:** its fuel limit is time, about 30 days (99 lumps'
  worth); Anthracite counts as one and a half lumps. A piece goes in only
  if all of its time fits, otherwise the stone says how much more it
  takes. Picking the stone up still refunds the rest in Charcoal, and
  activation still takes 5 Coal or Charcoal. T2 armour enchants take any
  coal (Charcoal too), T3 sword and armour enchants take Anthracite.
- **Crafting:** finished items go straight into your inventory, one by
  one as each craft finishes. A craft starts only if its result fits once
  the ingredients are taken ("Not enough room in inventory"; Max counts
  the room). If your bags fill up meanwhile, the rest waits in an
  **Overflow** area that shows only then and empties itself as soon as
  there is room; Take all is gone. Enchants and upgrades also deliver into
  the inventory. **Basic recipes unlock** once you have held every
  ingredient at least once (any kind counts for "any wood" and the like):
  "New recipe: …" tells you. Sticks and the wooden tools are known from
  the start; an existing character's bags are scanned silently at its
  first login.
- **NPCs and zones:** town, village, camp and capital NPCs no longer stand
  facing a wall. The zone banner stays 4 s. The first time a character
  enters a zone it gains about a quarter of a quest's XP at the zone's
  level (or its own, if lower) with the level-up chime; towns, capital
  zones and the open sea do not count. After the map reset every
  character starts in its start zone, so the zones it knew before pay
  once more.
- **The map window:** buttons under the map pick one layer at a time:
  Quests, Bosses, Trainers, Towns, POIs, PvP, Zones or None; every marker
  has a tooltip with its name. Selecting a quest shows only its targets,
  each with its objective lines, and its hand-in NPC. Party members'
  arrows carry their names and move every 2 s. The world map image no
  longer has icons baked in (the minimap keeps them); zone names show on
  one line with their level band ("Dawnmere Fields 1–10").
- **This release needs a map reset and a migration step** (for the
  server's host): stop the server, back the world up, empty the map, run
  `python3 tools/migrate.py --world <world directory>` from the new
  version's checkout, raise `grug_reset_world` and start it
  ([updating a hosted world](README.md#your-own-world-or-server),
  [upgrade contract](docs/technical/upgrade-contract.md#1-four-outcomes)).
  The tool only marks each character; at its next join the game rebuilds
  its picks, axes, shovels and hoes from their current definition, so an
  Iron pick crafted before keeps digging T2 rock (a broken tool stays
  broken). 0.46.0
  was never deployed on its own: a world on 0.45.1 crosses both map
  resets and the 0.47.0 step in this one update, and gets every 0.46.0
  change below with it (0.47.0's ore rows replace 0.46.0's extra Coal in
  the Steel layer: no Coal below −300).

## 0.46.0 — world generation and player feedback (2026-10-13)

Villages, camps, mines and the PvP places are placed anew on every world,
the ore and gem table is revised, and the players' feedback of 2026-10-12
is answered: XP, caves, rage, loot, cooking, repairs. **Map reset**
needed: world generation changed, so an existing world's map is generated
anew from its seed. Characters keep their level, gear, inventory, money,
quests, professions, mounts and waypoints, as in every map reset; their
position and home claim go with the old map. No migration step: the new
version reads every character as it is. The production server stays on
0.45.1 for now and moves later, with one update that combines several
releases.

- **World and map:** villages, outposts, bandit and Mirefolk camps, mines,
  clash sites, rare creature dens, the sixteen PvP war camps and the two
  fortresses no longer stand at fixed spots: every world places them by
  rules for each kind, on dry, fitting ground in their own zone and level
  band, away from towns, rivers and the coast. Two worlds with different
  seeds look different. Start towns, capitals, the dragon arenas, the apex
  mines and the four rift sites stay where they were, and each fortress
  keeps its side of the middle road. Roads lead to the new places and
  quest markers point to them. Seeds that failed to load (a river covering
  a camp) now load. A new world's first start takes about a second longer.
- **Mining and gathering:** every gem is also found one layer deeper (at
  half its usual rate) and two layers deeper (at a quarter), and it still
  needs its own layer's pick. The Steel layer (y −301 to −500) holds more
  Coal and Iron. Ore and gems give half the XP they did (a gem still twice
  an ore), and ore, gems and fish above your level pay as at your level.
  One Coal Lump or Charcoal and one Stick make 10 torches instead of 4, in
  one recipe; Charcoal also makes black dye.
- **XP and quests:** a kill pays XP by the level difference: 15 % less per
  level below yours, none from 7 levels below; 10 % more per level above,
  up to one and a half times at 5 above. Elites still pay four times,
  rares six times; in a party everyone still counts. The name line over
  what you look at shades from green through yellow at your level to red
  at 5 above, and every creature that gives you no XP (7 below, small
  animals, your own faction's guards) shows grey with (no XP). The 55
  repeatable bounty quests are gone; a bounty in your quest log simply
  disappears. Apprentice Riding and the Boat cost 1s 10c, the bracket-5
  respec 5s 50c.
- **Combat:** a Warrior's rage per hit follows the weapon's speed: a dagger
  gives less per hit, a battle axe more, every weapon the same rage per
  second (the Strike tooltip shows the value). A Mage's or Priest's spells
  take half their base damage from the equipped staff or wand: with
  own-level gear nothing changes, an old staff hits a little weaker, no
  staff or wand hits at half the base. Their damage talents follow the
  same base; staff, wand and talent tooltips say so.
- **Loot, money and crafting:** creatures no longer drop the 23 items that
  were only good for selling. Instead about one kill in eight drops a Bag
  of Coins of the area's worth; with the new Auto box beside the coin slot
  ticked (the default), a picked-up bag goes straight to your money.
  Creatures that drop cloth (zombies, outlaws and the like) now drop it on
  every looted kill, one or two at a time, and spiders roam the level
  41–50 zones again by night, so silk has a source there. In the crafting
  box, an ingredient that several kinds you carry can fill has a dropdown:
  Automatic, or the kind to use.
- **Cooking:** a new kind of dish, **plain**: tier healing and a little
  regeneration, no extra stat, always weaker than the other dishes. Six
  plain dishes, one per tier, from few local ingredients (Spiced Skewer,
  Pan-Fried Trout, Mire Carp Stew, Frostfin Fillet, Smoked Ember Eel,
  Kelp-Steamed Tuna); Cooked Meat, the Meat Block, Cooked Fish and Bread
  are plain now. Carrot and Cassava count as staples, so every start zone
  and every level 11–20 zone can cook with what grows there. The fish
  dishes that needed Raw Fish take any raw fish, and five recipes changed
  an ingredient (Mushroom Skewer, Raw Forager's Pot, Salt-Crusted Fish and
  Stormkelp Broth, Cocoa-Rubbed Game).
- **The underground and the depth pulse:** cave creatures appear from just
  below y 0 down, in shallow caves too, and in more of the dark: within 4
  blocks of a torch none appear, from the fifth they can. They notice you
  from about 26 blocks, and about one in 25 from level 5 on is an elite
  with the usual warning. Below y −300 the **depth pulse** sends flying
  servants after miners: after a silent two-second violet glow a Blood
  Bat, Glowwing, Ember Wisp or, below −1000, the new Riftwing, a Rift
  Spawn or a Bedrock Sentinel appears 6 to 14 blocks away in sight. One
  comes about every two minutes at −300, every minute at −1000 and every
  30 seconds from −2000, never more than a few at once, never in claims or
  towns; it fades when it loses you and pays full XP and its family's
  loot, but no Bag of Coins.
- **Towns and repair:** gear is repaired only in towns, by the profession
  trainers and the mender of Grudge-Free Repairs; claim furnaces no longer
  repair. The mender has a hammer-and-anvil icon on the map and the
  minimap.
- **Joining a server:** a new character, one still being created, and every
  character after a map reset wait at a quiet spot high above the world,
  where nothing loads around them, until their start town is ready; then
  they arrive there.

## 0.45.1 — fix round after the 0.45.0 playtest (2026-10-10)

Fixes from the 0.45.0 playtest. Existing worlds play on: no migration
step, no map reset, no new world. Town NPCs that had sunk into the floor
are put back on their feet the next time their area loads.

- **Riding:** every mount has its own camera, first and third person: you
  look out from the rider's seat with the mount's neck and head low in
  the view. The stag, the wolf, the bats and the rowboat are larger, the
  sailboat a little smaller; you sit on the backs of the stag and the
  tiger, an eagle is centred under you, and a ridden ibex or bat no
  longer bobs its head or body. While you ride, the quickbar (`E`) has a
  Dismount button under the mounts, on a boat too. After you buy your
  first riding mount, a note says "Press E to summon your mount". Flying
  mounts beat their wings only in the air, hovering included; on the
  ground they rest still and silent. A boat comes only at the water's
  surface; deeper down you are asked to swim up.
- **Combat:** Charge runs down (and up) stairs and gentle slopes all the
  way to its target instead of stopping at the first step, without the
  camera dipping on a landing. Self and support skills (Ice Nova, Blink,
  Glacial Ward, Hold Ground, Sidestep, Sprint, Heal, Shield, Mend) cast
  on every normal click, also when the crosshair moves during the click;
  holding the button still digs. Self skills also cast when you point at
  an ally, an NPC, a trader, a tamed creature or a player you may not
  fight, and a Heal, Shield or Mend tapped at the ground goes to the ally
  under the crosshair when you let go. Food now tells a quick
  right-click (plant, open) from a hold (eat) reliably too; the eating
  ring appears a moment later.
- **Crafting:** an ingredient that several items can fill names them
  ("Carrot or Cassava") or its kind ("Any wool"), and its icon shows the
  one you carry most of. The amount has − and + beside it (− on an amount
  above the maximum jumps to the maximum); × beside the search clears it
  and shows the whole list at once. The Map tab is now called Map &
  Quests and comes before Help: the tabs end Party & PvP · Map & Quests
  · Help.
- **Quests and towns:** a quest giver opens on the first quest you can
  hand in, else the first you can take, and moves on to the next after
  Complete or Accept. Town NPCs wait for their floor instead of sinking
  into it. Trainers greet you with a line of their own and have all their
  buttons in one row at the bottom; the mender's window is called
  Grudge-Free Repairs and greets you too.
- **Map and windows:** zooming the map keeps you in the middle until you
  scroll it yourself; from then on it keeps the place you scrolled to,
  and back at 1x it follows you again. The inventory key (`I`) now also
  closes Talents & Skills, Party & PvP, Crafting, Help, the map, quest
  givers, trainers, the Crownbinder, the character creation, the Claim
  Stone, the withdraw dialog and a written book (not while you type in a
  field). Space and
  Enter no longer send you home from the Character tab or sort your
  bags on the Inventory tab.
- **Music:** in a capital, a small "Now playing" box under the minimap
  shows the title and artist of the track that is playing.

## 0.45.0 — Round 45, "Crafting rework" (2026-10-09)

Crafting without the grid and the recipe books, gear only from the
professions, and the fixes from the playtest. **Migration** needed: the
server's host runs the migration tool once on the stopped world (last
point below). No map reset, no new world.

- **Recipe lists instead of the grid and the books:** the Crafting tab
  has an area for Basic, Cooking, your two primary professions and
  Alchemy, each with its tier progress. A list of ten recipes a page with
  a search and "Craftable only"; ×N shows how many you can make. Pick a
  recipe to see the item with its description (crafted gear exactly as it
  will come out), what it needs against what you carry, the most you can
  make and an amount field with Max. Basic lists every recipe; a
  profession area lists its recipes up to your tier. The 3×3 grid, the
  recipe books and the discovery are gone.
- **Crafting takes time:** Craft now starts a job: 1 s per Basic item,
  dish or material, 2 s per potion, 3 s per piece of gear or bag. A bar
  shows its progress (reopening the window shows it from its last update
  until your next click). One job at a time; it goes on while the window
  is closed or you are offline, and a line tells you "… is ready". The
  results wait in a four-slot output area on the tab; Take all moves them
  into your inventory. Stop gives everything back when there is room.
  Ingredients come from your bags first and the hotbar last.
- **Professions make all gear:** weapons, armour, shields, spellbooks,
  bags and jewellery come from their profession at the tier of the item;
  Basic makes tools, blocks, arrows and the like. Spellbooks and bags no
  longer need a character level beyond the profession tier.
- **Profession stations work nearby:** a profession recipe needs its
  station within 4 blocks (the forge for weapon- and armorsmiths, the
  four benches, the brewing stand); stations open no window any more.
  Furnaces and dual furnaces still do. Five stations got a new look: the
  tanning rack, the tailor bench, the carving bench, the jeweller's bench
  and the brewing stand. The forge and the brewing stand play their sound
  when someone starts a job there; the forge no longer hammers with nobody
  at work.
- **A new item level ladder:** new gear starts at item level 1, 11, 21,
  31, 41 or 51 by tier, and its level requirement is its item level
  (tier-1 gear has none). New tier-1 gear is a little weaker than before
  (a bronze sword deals 4 instead of 5). Every piece of jewellery has its
  own icon per tier.
- **Enchants and upgrades are jobs:** in a primary profession's area,
  "Enchant an item" and "Upgrade an item" take the item into a target
  slot. Enchanting lists the enchants that fit it up to your tier with
  their values, shows the result before you start and takes 5 s.
  Upgrading adds item levels one at a time (1 s and one material of the
  item's own kind each, plus a stick for weapons) up to ten times the
  item's tier, with a warning when the result needs a higher level than
  yours; upgrades give no profession XP. Cancel gives the item back, and
  an item left in the slot returns to your inventory at login. Three
  signatures (Campaign Purse, Scarred and Blighted Bear Claw) have no use
  left.
- **Cooking from the start:** every character knows Cooking; there are no
  Cooking trainers. Simple dishes are made directly, good dishes as a raw
  dish finished in a furnace.
- **Finished potions:** Alchemy makes potions and elixirs directly at the
  brewing stand; mixtures and the stand's automatic brewing are gone (an
  old mixture says "No longer used").
- **Grudge-Free Repairs:** in every start town and capital, where the
  Cooking trainer stood, an NPC repairs your gear and does nothing else.
  Inside your claim only furnaces and dual furnaces repair now.
- **Inventory:** seven rows in the same window size, each area in its own
  box; your money, Withdraw, the coin slot and Sort in one row above the
  hotbar; the hotbar stays in place on every tab. The Character tab has
  three views: Stats (your character beside the stats), Effects and
  Achievements; the professions overview moved to the Crafting tab.
  Shift-click from a chest, a furnace, the creative inventory or the
  crafting slots fills your inventory, then your bags, then the hotbar,
  also when the rows above the hotbar are full; the creative inventory no
  longer deletes a shift-clicked stack.
- **Mounts:** you see your mount (and your boat) in first person. The
  riding sound stops in the air, when you stand still and when you get
  off. A rider of a ground mount takes fall damage as on foot and is
  thrown off. Water and lava end a ride, and no mount comes in water,
  from a boat or in lava; a ground mount only comes when you stand on
  solid ground.
- **Creatures:** birds and other fliers beat their wings while in the
  air, crabs climb one-block steps, and at dawn night creatures stay while
  a player is within 64 blocks.
- **Your Claim Stone is a waypoint:** once activated, "Your Claim Stone"
  is the last entry of every waystone's list, free like any waystone, and
  the stone's new Waypoints tab takes you to your waystones; the map shows
  the stone.
- **This release has a migration step** (for the server's host): stop the
  server, back the world up, run
  `python3 tools/migrate.py --world <world directory>` from the new
  version's checkout, then start it
  ([updating a hosted world](README.md#play-with-luanti)). The step
  removes alchemy mixtures, empties the old crafting grid into the
  inventory (what does not fit comes at the next login: into the
  inventory, else the output area, else at the character's feet), and
  keeps every unchanged piece of gear at its old item level and
  requirement; old tier-1 weapons keep their damage, and tooltips are
  refreshed when the character next joins.
  From 0.41.0 or 0.43.0 the same run also applies the 0.44.0 step. No map
  reset.

## 0.44.0 — Round 44, "Inventory, map and quickbar" (2026-10-09)

A new inventory window, a map window with the quest log on Z and a
quickbar on E. **Migration** needed: the server's host runs the migration
tool once on the stopped world (last point below). No map reset, no new
world.

- **One window with fixed tabs:** Inventory, Character, Talents & Skills,
  Crafting, Party & PvP, Help and Map. Inventory is the first page; the
  tab you last used stays selected when you reopen it. The Bags, Skills, Quests and PvP tabs are
  gone; what they held moved as below.
- **One inventory:** the Inventory tab shows four bag slots, the potion
  belt, the coin deposit and a Sort button above one scrolling grid of
  everything you carry, every bag included, with the hotbar below. A bag
  can go inside another bag. Swapping a bag for a larger one keeps its
  contents; taking a full bag out or swapping it for a smaller one moves
  the contents into free slots, or is refused when there is no room. Sort
  puts weapons, trinkets, armour, then arrows, food and potions, then the
  rest in order and merges stacks; it never touches the hotbar.
- **New items fill your bags before the hotbar:** pickups, loot, quest
  rewards, dug blocks and purchases go into the rows above the hotbar and
  the bags first, so a slot you keep free for a skill stays free; a stack
  already on the hotbar still grows. A Scout shoots arrows from any bag.
- **The potion belt** holds four potions or elixirs to drink from the
  quickbar.
- **The Character tab** has a box with five views: your character in 3D
  with the cloak picker (the default), Stats with your money and Withdraw,
  Effects, Achievements and Professions. Beside it every equipment slot is
  named for your class, a Scout's quiver sits with them, and Return home is
  there in every view. Shift-click puts gear into its slot (or swaps it)
  and back into your bags, and arrows into the quiver and out.
- **Talents & Skills:** both talent trees side by side with their chain
  names and lines between the talents; click a talent to learn a rank or to
  see why it is locked. Your skills sit in one row below. Skills now live
  only on the hotbar: drag one onto it, drag it back onto its icon to put
  it away. A skill a new talent unlocks goes onto a free hotbar slot, or
  waits in the row when the hotbar is full.
- **Party & PvP** is one tab: the party above, the PvP flag button and your
  PvP record below. Help and the welcome window name the new tabs and
  keys, with notes for players who changed the Aux1 key.
- **The map window** opens with `Z` or the Map tab and fills most of the
  screen, with your quest log beside the map: Quest HUD, Track on HUD and
  Abandon. Pick a quest to see its targets: a red crosshair on a leader or
  a place, rings on the nearest areas where its creatures live, also in
  the other faction's land. The map shows you and your party, your home,
  waystones, your faction's trainers with their profession icons and
  services, and a `?` where you hand in the quests you have; the minimap
  keeps `!` and `?`. The minimap switch moved here. The map no longer
  refreshes every two seconds, only when something changes. `Z` no longer
  zooms the view.
- **A pixel-art map:** settlements, fortresses, camps, mines, dens, kings
  and dragons are drawn into the map as small pixel icons, the other
  faction's places included, and region names in a pixel font; the
  minimap shows small versions of the icons. The zone markers are gone.
  The map's download at normal quality grows by about 0.9 MB.
- **The quickbar on `E`:** your mounts and boats (a button for every tier
  you own; click the one you ride to get off), the potion belt (click to
  drink, with the shared cooldown) and Return home. A click acts and
  closes it. Mounts are no longer items: the riding trainer and the
  Shipwright tell you "Press E to open your mounts."
- **This release has a migration step** (for the server's host): stop the
  server, back the world up, run
  `python3 tools/migrate.py --world <world directory>` from the new
  version's checkout, then start it
  ([updating a hosted world](README.md#play-with-luanti)). The step removes
  the old mount items and every skill outside the hotbar from all
  characters, offline ones included; owned mounts stay and are in the
  quickbar, and a removed skill can be dragged from Talents & Skills again.
  A 0.43 world started without the tool is refused with a message naming
  the command. No map reset: the map image is drawn anew once at the first
  start.

## 0.43.1 — Round 43 hotfix, "Villager routes" (2026-10-09)

Existing worlds play on: no map reset, no new world.

- Villagers no longer crash the server on certain routes: a walk that
  starts and ends on the same standing place (two plots of Nhal Veyr have
  two such places on one spot) is now simply walked.

## 0.43.0 — Round 43, "World migrations" (2026-10-08)

Groundwork so that later versions can change how characters are saved
without asking for a new world. Nothing changes in play. Existing worlds
play on: no map reset, no new world.

- An update can now need a fourth thing besides "plays on", "map reset"
  and "new server": a **migration**. Then the server's host stops the
  server, backs the world up and runs a tool that ships with the game; it
  brings the world, offline characters included, to the new version, and
  the game finishes the rest when the world starts and when each character
  next joins. No version needs it yet.
- Hosts get that tool, `tools/migrate.py`, for worlds on SQLite or
  PostgreSQL; `--check` shows a world's version and what is due without
  changing anything ([hosting a server](README.md#play-with-luanti)).
- A server refuses to start a world saved by a newer version of the game,
  or one that needs the tool first, with a message that says which
  version to use or which command to run. Each world now remembers the
  version that last started it.

## 0.42.0 — Round 42, "Mob navigation" (2026-10-08)

Creatures, guards and townsfolk find their way instead of getting stuck.
Existing worlds play on: no map reset, no new world.

- Creatures in a fight come round a tree, a row of trees, a pillar or a
  wall corner and find the doorway in a wall. Large ones such as bears get
  round a single tree, a pillar or a corner and give up where only a
  narrow way leads on. A fleeing player is no longer chased along an old detour.
- A creature that cannot reach you, for example behind a fence, gives up
  after a few seconds even when it can see you, heals and goes back. It
  leaves you alone until you have moved about eight blocks or 15 seconds
  have passed, so it no longer comes back and heals again every few
  seconds.
- Tall creatures (elites, royal guards and the like) fit through doorways
  two blocks high.
- Guards walk back to their posts and along their patrols round trees and
  walls, and kings and Generals back to their seat. Royal guards and
  bodyguards follow their leader round obstacles and run after him in a
  fight to keep up. A creature pulled to the edge of its area walks home
  round what stands in its way.
- Villagers and patrols in start towns, villages and capitals walk their
  rounds without walking into trunks or walls; capital patrols follow the
  streets, and no villager stands frozen on one spot any more.
- Villagers, town patrols and guards on their rounds open a door, walk
  through and close it behind them. They never open a locked door and
  walk round fence gates.
- Creatures on their way somewhere no longer stop at random, and a wall
  torch or a sign no longer stops them; wild creatures still pause now
  and then while they wander.

## 0.41.0 — Round 41 (2026-10-07)

Fixes from the Round 40 playtest, the end of a crash that kept stopping
the hosted server, and worlds that are kept across updates from now on.
**Map reset** needed: an existing world's map is generated anew;
characters keep everything but their position and home claim.

- Worlds are kept across updates from this version on. Each new version
  says whether an existing world simply plays on, needs a map reset or
  needs a new server. In a map reset the map is generated again from the
  same seed; each existing character waits a moment when joining, then
  arrives at its race's start town and keeps its level, equipment,
  inventory, money, quests, achievements, professions, mounts and
  waypoints. A home claim goes with the old map: the Housing Steward hands
  out a new Claim Stone.
- The server stopped every time a player came near one stretch of
  ungenerated ground: most likely water flowing in a cave nearby had left
  a hidden blocker the world generator refused, and the generator now
  accepts it. If generating a piece of land ever fails again, the server
  keeps running: that piece gets plain terrain without the game's
  finishing touches, and every player sees a red chat message so the
  server owner can report it.
- Creatures that set off walking (guards back to their post, villagers,
  camp creatures) move their legs at once instead of gliding; royal
  guards and bodyguards following their leader do too, also right after
  being hit.
- The kings and both Generals stay at their seat, facing the hall door or
  the keep entrance, and walk back to it after a fight.
- The recipe book's Close returns to the station you opened it from (a
  furnace, a bench) instead of the inventory, and so does Close on the
  station's Repair equipment form. If you walked away or the station is
  gone, Close opens the inventory's crafting page; Esc still closes
  everything.
- A recipe slot that takes one of several ingredients (any wood, any
  stone, Corn or Potato) shows them as small icons: up to four, or three
  and "+N" for more. Click an icon whose recipe you know to open it; every
  icon's tooltip lists all ingredients the slot takes. The waterweed bed
  no longer shows up as sand in the glass recipe.
- Bow: pressing right-click again while an arrow is drawn fires that
  arrow at once, and holding on draws the next one; a very quick tap fires
  only the drawn arrow. This fixes a bow that stayed drawn after a quick
  release and re-press.
- The quiver slot shows the true number of arrows above 100 (for example
  181); taking from it still takes at most 100.
- After a change of the map quality setting, the world-map pictures of
  the old quality are deleted from the world folder, and a server stopped
  while drawing the map draws it again at its next start.

## 0.40.1 — Round 40 fix, "Ore where you dig" (2026-10-07)

Ore, coal and gems now lie everywhere you may dig. **New world** needed:
the change is part of world generation.

- The ground right around towns, villages, camps and points of interest
  used to hold no ore, coal or gems down to about 40 below sea level, and
  the squares round villages, camps and points of interest even to 100
  below their buildings. Now only the protected towns themselves (start
  towns and capitals, which nobody may dig) keep ore out; everywhere else
  it is as common as in the open land.
- The shallow sea floor along the coasts holds ore too.
- Wild gatherable plants (potatoes, corn, carrots, onions, berries and the
  like) grow round villages, camps and points of interest like trees
  already did, and regrow there.

## 0.40.0 — Round 40, "Combat feel" (2026-10-06)

Combat reads better: cooldowns on the hotbar, poses for the characters,
Charge as a real dash and particle effects for skills, bosses and
creatures. No new world is needed.

- A skill on cooldown is shaded on the hotbar; the shade clears clockwise
  like a clock hand, and the time left sits in the middle of the icon (in
  minutes above one minute, then in seconds). Skills no longer show their
  cooldown or charge as a bar under the icon (the bow's draw bar while
  drawing stays); a skill an older character already carries may still
  show a leftover bar.
- Characters strike poses: a hand thrust forward or both arms raised for a
  spell, a diagonal cut for Mighty Blow, the drawn bow, a raised shield
  arm for Hold Ground, shoulder first in a Charge and a short flinch when
  hit. Poses work while walking and blend in smoothly, and heads follow
  where their player looks, up and down.
- Charge is a dash: the warrior runs at the target at high speed, hopping
  over steps, low obstacles and holes up to four nodes wide, and hits, stuns
  and gains rage when he arrives. A dash that ends short of the target (at
  a wall, at the rim of a wider hole, or because the target moved) misses
  but still uses the cooldown.
- Player skills show particle effects: Ice Nova's frost ring, Fireball's
  splash of embers, Smite's holy light falling onto its target, Mighty
  Blow's red slash, trails behind skill arrows, and effects for almost
  every other skill and talent proc. Strike has none.
- Bosses and creatures show what they do: the kings' signature moves, an
  elite's heavy blow, the dragons' breath, lightning, gust, dive and rage,
  the Kraken's drag, webs, poison, pounces, ambushes, auras, blinks and
  projectile hits.
- Server owners can scale the number of particles with the new setting
  *Particle amount scale* (1.0 by default).

## 0.39.0 — Round 39, "Web data for the realm website" (2026-10-06)

Nothing changes in play. The game now keeps each character's level and
current look where a realm's website can read them, so a website hosting
a realm can show its players' characters with a 3D preview in their
current equipment.

## 0.38.0 — Round 38, "Mob names" (2026-10-06)

New names for the creatures of every zone, and kill quests that count
every creature of the name they ask for. **New world:** guards and named
creatures that an older world has already placed may show a wrong name,
so their quests might not count them.

- Creatures carry short names that suit their zone, such as the Barrow
  Piglet of Stillgrave Hollow or the Coconut Crab of Kapok Cradle, instead
  of names with "Small", "Large" or "Braindead": size and the colour of
  the name show how dangerous a creature is. Each starting area's first
  pigs are its Piglets.
- A kill quest counts every creature that bears the name it asks for,
  wherever that creature came from, and nothing else: the name in the
  quest is the name over the creature's head. Before, some creatures of
  the right name did not count because they had spawned in the next field
  over.
- Quests against a war camp name the camp's guards and its captain by
  name, and both count.
- Quest texts use the new names; a few jokes that rested on an old name
  are new.
- The two whelps a dragon calls when it rages are level 60 like their
  island, no longer level 20, and much tougher.
- Underground you meet Pit Rats, Crevice Spiders, Buried Miners, Goblin
  Pelters, Fire Hurlers, Lava Seeps and Bedrock Sentinels;
  the deep ocean's Kraken Guard is now simply the Kraken.
- Twelve loot items have shorter names: Cat Claw, Notched Cat Claw,
  Gleaming Cat Claw, Blighted Bear Claw, Pitted Crab Shell, Silver Mane,
  Glass Silk, Guttering Wisp Mote, Lichen Resin, Drilled Bone, Ivory
  Chitin and Layered Chitin.
- "Group" is now "Party" wherever you read it: the Party tab, the invite
  notice, the help, the Priest's description and the "Party: …" quests.
- New characters are greeted once by a short welcome window, right after
  they arrive in their start town, with links to Discord, bug reports, the
  source, the credits and support.

## 0.37.0 — Round 37, "Audit fixes" (2026-10-06)

Fixes for what an October 2026 review of the code and the documentation
found, and a few wishes from playtests. No new world is needed: a world
made with Round 36 and its last fixes keeps working.

- In a group fight a creature stays on the player who holds its attention
  instead of turning to whoever hit it last; a taunt holds. A creature
  that is not fighting yet still turns on its first attacker.
- Creatures show their whole attack swing. An elite winding up a heavy
  blow no longer turns after you and does not strike during the wind-up,
  so stepping aside dodges it.
- A food or Vigor buff running out no longer throws you off your mount
  (also in flight), interrupts a quest action or empties your shield.
- Only melee between two players flagged for PvP and the attacks of
  creatures push you back; spells, player arrows and an ally's punch do
  not.
- A dragon's breath and a King's volley: only the middle shot follows you,
  the side shots fly straight and can hit whoever stands in their way, and
  the breath leaves frost or embers on the ground again without replacing
  snow, plants or water.
- The Undead King calls at most four raiders, who vanish when the fight
  resets; royal guards killed outside a King fight return after about
  15 minutes.
- Creatures are still there after a server restart, and a named rare
  never stands twice.
- With seeds, a bucket or the fishing rod in hand, right-click opens
  doors, chests and stations and harvests regrowing crops; sneak to use
  the item instead. Tall crops no longer leave floating tops, the furnace
  no longer pops back over the recipe book, and a slab that cannot be
  placed stays in your hand.
- Grass and moss no longer creep over towns, capitals, roads and other
  built places.
- Creatures in the six starting areas fight alone: hitting one no longer
  calls its neighbours. From level 11 on nothing changes.
- The Salt Reef Lurker, an elite, now walks the beaches of the level 51–60
  coasts by day.
- The minimap always shows normal quality and uses less memory on servers
  set to high map quality; the Map tab stays sharp.
- New sounds: a gong when a dragon returns, and the Rift Spawn's hissing
  fuse and explosion.
- Less server work per hit, per player and for the minimap and quest
  markers, which helps on busy servers.
- The New World dialog no longer offers the map generator checkboxes the
  game cannot use (a changed box stopped the world from loading); the
  README explains the settings to leave alone.
- The game has a version, shown on Help → About.
- This changelog, and a README written for players.

## Round 36 — "The main questline" (2026-10-05, new world)

- Each faction's main story from level 41 to 60: three chapters from its
  fortress's Warmaster that follow branded pay through the front's worst
  villains, an errand behind enemy lines and a traitor in its own ranks,
  and a finale for two or three players against Isquarre the Tithe-Eater
  at a burning crack in the ground. Each faction's story and the finale
  give an achievement and a cloak.
- Some quest steps ask you to do something at a place, such as breaking a
  seal or taking a rubbing; their objects appear only to players on that
  quest.
- Corrupted creatures with an ember glow roam the front, and two war camps
  on the front, one of each faction, have a war commander.
- Every village, outpost, camp, mine, battlefield and lair got fitting
  decoration, and every house in the towns and capitals small touches such
  as a torch by the door or flowers under a window. Benches face away from
  the wall behind them.
- Creatures running home can no longer be mistaken for targets; priests
  heal more with Intelligence gear; the dragons have larger hazards and a
  wing gust that pushes players away after a warning.
- Holding the left button across a hotbar switch goes on with the new
  skill; the treeless strip round towns and capitals grows grass and low
  plants; roads no longer follow every small bump of the ground.

## Round 35 — "Fixes and character creation" (2026-10-05)

- Held spells and attacks no longer miss zombies, crocodiles and other
  creatures that have turned away.
- Gear that breaks makes a sound and looks clearly broken; ores, gems and
  sand sound when you dig them; quest lists show each quest's state by
  colour.
- Music plays only in the six capitals, each with its own pieces, in place
  of the town ambience.
- You create your character in a single window, and nothing is kept until
  you confirm it.
- Creatures of the night leave at dawn, a few creatures drop less valuable
  loot, and talents keep their strength at every level, with several
  talents rebalanced.

## Round 34 — "Sound" (2026-10-04)

- The game has sound: clicks and cues when you talk to people, trade,
  craft and level up, hits that sound like the weapon you swing, spells,
  creature voices and roaring dragons.
- A quiet ambience for every region by day and night, the sea and the
  caves, forges, hearths and running water, and calm music that is only
  downloaded while music is on. Help → Sound, `/music` and `/ambience` set
  the volumes.
- Creatures follow you across streams, a Bag of Coins lets you hand money
  to another player, and the Crownbinder and Decor Merchant show on the map.

## Round 33 — "Items, professions and achievements" (2026-10-04, new world)

- Gear drops in white, blue and gold; named creatures and elites drop more,
  and every boss gives two blue or gold pieces. You can wear gear only once
  you reach its level.
- Enchantments grow with the item's level and show their tier; each
  profession can upgrade the items it makes; a Crownbinder in every capital
  crowns one item beyond its tier for a Fallen Crown and a fee.
- Vendors sell only first-tier gear, repairs cost more, potions heal a
  fixed amount per tier, critical hits deal double damage, and a Decor
  Merchant sells blocks and lights for your home.
- Alchemy is learned next to Cooking, and achievements unlock cloaks that
  swing on your character.

## Round 32 — "Fixes, preparation and research" (2026-10-03)

- The minimap zooms in twice as far, and hostile camps get their own red
  mark on the world map.
- Zone names show in green, yellow or red for friendly, contested or enemy
  territory, with a line saying which.
- Holding the left button while mining fights a creature that walks into
  your aim and goes back to mining once it is gone.
- Quest objectives name creatures as you meet them in that zone, and short
  notices such as "You dodge!" appear above your bars instead of in chat.
- The server handles many players at once more evenly.

## Round 31 — "PvP, appearance and clean-up" (2026-10-03, new world)

- Players of the two factions can fight each other only when both are
  flagged: contested lands and enemy territory flag you, and a button flags
  you for a minute anywhere. A PvP tab shows your state and statistics.
- Each faction has a fortress near the Battlegrounds with a General, a
  waystone and quests to raid the enemy's war camps.
- You choose your character's face, hair and features at creation;
  townsfolk and guards look different from each other; enchantments show
  as coloured accents on your gear.
- Both dragons fight in round arenas with ice or ember hazards.
- People of the other faction no longer serve you.

## Round 30 — "Performance and clean-up" (2026-10-02)

- Quest markers, the world map, the minimap, crafting and the crosshair
  cost the server much less, and a second start of a world takes about
  half as long.
- Creatures give up a player they cannot reach and walk home.
- Return home sits on the Character page.
- Each dragon island has a small beach and a wooden pier at its boat
  landings.

## Round 29 — "Economy and travel" (2026-10-02, new world)

- New quests take every people from its starting town to the war front,
  with directions that fit each world and repeatable bounties at the front
  and on the dragon islands.
- Vendors buy loot and materials at prices set by tier; mounts, boats and
  talent resets cost what a player earns in a set time.
- Boats, sold by a Shipwright in every capital, are the way to the dragon
  islands; waystones in every starting town and capital connect your
  faction's homes.
- Gems lie at their own depth, and the Battlegrounds are wider with a road
  across the middle.

## Round 28 — "Questing and leveling" (2026-10-02)

- Every zone's creatures live where the world's own terrain suits them,
  with levels that rise toward the next zone, loot that matches their level
  and named leaders at their camps.
- Leveling follows a gentler curve; the quest log shows each objective's
  level range, and the minimap names the zone or town you are in.
- A message feed above your bars, a class offhand slot (shield, spellbook,
  or the Scout's melee weapon) and the Scout's quiver.

## Round 27 — "Minimap" (2026-09-30)

- A round minimap of our own replaces the built-in one: north up, drawn
  from the world map, with quest givers and their state, trainers,
  innkeepers, the Housing Steward, your home and your party, with arrows on
  the rim for members out of view. It can be switched off on the Map tab.
- The world map shows height more clearly, and a server can choose a
  sharper map.

## Round 26 — "Capitals, housing and clean-up" (2026-09-29)

- A placed Claim Stone starts as a draft that you activate with five lumps
  of coal within five minutes; the Housing Steward hands it out.
- Buffs and debuffs show as icons above the skill bar, combat as an icon
  next to the health bar, with an Effects tab on the Character page and
  class icons in the party display.
- The six capitals get more irregular walls and each its own character: a
  royal river city, an angular mountain hold, a necropolis, a war camp, a
  lakeside city and a jungle city round its cenote.

## Round 25 — "Housing" (2026-09-29)

- From level 20 a Housing Steward in your capital hands out a Claim Stone.
  Placed in your faction's level 11–30 lands and fuelled with coal or
  charcoal, it protects a 101 × 101 home, lets you grant friends access and
  can be your travel home.
- Roads and the cores of villages, camps and points of interest are
  protected for everyone.

## Round 24 — "Mining, underground and creatures" (2026-09-29)

- Stone gets harder with depth: a pick that is too weak cannot dig it,
  loose ground digs by hand or shovel, and better tools need a minimum
  level.
- Shallow tunnels find coal and other ores, and mountains and cliffs show
  rock layers.
- Start zones get a gentle level gradient and more creatures, which roam
  calmly near where they spawned.
- Mining ores and gems and catching fish give XP, up to ten quests can be
  tracked, lava and drowning scale with health, and character creation can
  be paused.

## Round 23 — "World life" (2026-09-28)

- Full-world preparation covers everything players can see from the
  surface, underwater or in flight.
- Wild plants, ground cover and trees regrow around players up to their
  natural density.
- Mountains get a tree line with shrubs, alpine meadows and snow caps, and
  forests alternate with clearings. All six capitals get walls.

## Earlier rounds (up to 2026-09-28)

The rounds before built the game's foundation: the world of two continents
with its zones, towns, capitals, villages, camps and points of interest;
the four classes with their skills and talents; the six peoples;
professions, crafting, smelting and enchanting; the first quests; mounts,
fishing and farming; creatures and their behaviour; and world preparation
before the first entry. Their last steps (Rounds 20 and 21 and the
playtest fixes of 2026-09-28) brought contextual combat and digging
controls, better terrain round points of interest and capitals, furnace
and fuel rules, bronze arrows, lakes and coasts with aquatic plants and
fish, a timed bow draw and the eating animation.
