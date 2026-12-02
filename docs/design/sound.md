# Sound

The game's sound as built in Round 34 ([plan](../planning/round34-plan.md),
[completion](../planning/round34-plan.md#completion-2026-10-04)): effects at
the game's events, mob voices by family, quiet ambience beds per region, loops
at hearths and flowing water, music in the six capitals (since
Round 35, [plan](../planning/round35-plan.md) §2.8), and per-player
settings. Sound is part of V1. Two mods own it: `mods/CORE/grug_sounds`
(effects, the play helper, the formspec click) and `mods/CORE/grug_ambience`
(beds, calls, loops, music, settings). Numbers that change with tuning (gains,
intervals, hearing distances, the track list) live in their data tables, not
here: `EVENTS` in `grug_sounds/init.lua`, `grug_ambience/data.lua`,
`VOICES` in `grug_mobs/voices.lua` and `CAST_SOUNDS` in
`grug_abilities/init.lua`. Credits: [CREDITS.md](../../CREDITS.md).

## 1. The approval gate

**No sound enters the game unless the user approved that exact file on a
listening page** (user ruling, 2026-10-04: "sometimes no sound is better than
a bad sound"). Process for any new or changed sound:

1. A lane proposes 2–4 candidates per event on a preview page in the final cut
   (mono Ogg rendered as MP3), numbered, with source and licence.
2. The user picks; the coordinator records the pick (file name, page number,
   source) in the lane's approval list, which ships as
   `tools/r34_<lane>/approved.txt` (or a later round's list, e.g.
   `tools/r35_f/approved.txt`).
3. Only listed files ship. Each lane's fixture fails on an `.ogg` its list
   does not name. A changed cut (shorter, trimmed, re-looped) is a new file and
   needs a new approval.
4. **An event without an approved file stays silent**: it has no spec (its
   call is a no-op) or no call site, never a placeholder file.
5. Gains and pacing are tuned in the user's GUI check; swapping a file goes
   through a page again.

**The inherited set** (user decision 2026-10-05). The sounds that came with
the vendored code and the older cues from before the gate are accepted as
they are, without a listening page and outside the approval lists: the
minetest_game files (`mods/BASE/default/sounds`, 77 files: footsteps,
digging, placing, furnaces, `player_damage`), the doors and xpanes door
sounds (8 and 2 files), mobs_redo's `mobs_punch`, `mobs_swing` and
`mobs_spell`, and the old eat and drink cues (`grug_food_eat.1`–`.3`,
`grug_alchemy_drink`). They are accepted at the kind of event they already
had (Round 35's ore digs reuse `default_dig_cracky` this way). A file used as
the cue of a new game event goes through a page like any other: the three
cues that once repurposed inherited files — the dragon-return warning
(`mobs_spell`) and the Rift Spawn fuse and burst — were picked on lane SN's
pages in Round 37 and now play their approved files (§3.4, §3.5);
`mobs_spell` ships with mobs_redo but the game no longer plays it. Its
licence: the source page (Little Robot Sound Factory, "Spell_01.wav") says CC
BY 4.0 while mobs_redo's `license.txt` says CC0, so
[CREDITS.md](../../CREDITS.md) credits it under CC BY 4.0. Five call sites in
three mods still play inherited or pre-gate files directly with
`core.sound_play` instead of through `grug_sounds.play`, and are accepted as
part of the set: the hoe's till (`default_dig_crumbly`,
`grug_farming/hoes.lua`), planting (`default_place_node`,
`grug_farming/init.lua`), the fishing bite (`default_water_footstep`,
`grug_fishing`) and two in `grug_food`: the looped eating sound
(`grug_food_eat`) and a food placed by a click (its node's own place sound).

## 2. Conventions

- **Format:** Ogg Vorbis. Effects and everything positional are mono
  (`libvorbis -q:a 3`; only mono plays positionally); music is stereo at
  q0–q1. Beds are about 30 s, loop-clean (crossfaded ends); cuts start at the
  event itself (silence trimmed).
- **Loudness reference** (the level the user judged the pages at): effects
  peak-normalised to −3 dBFS, beds and loops −20 LUFS, music −18 LUFS
  integrated. Code gains therefore mean the same across mods.
- **Names:** `grug_sounds_<event>[.<n>]`, `grug_ambience_<mood>_<what>`
  (`.1`, `.2` … are variants the engine picks at random); music
  `grug_music_<slug>.ogg` in `grug_ambience/music/`, outside every `sounds/`
  folder.
- **Licences:** one `LICENSE-media.md` row per file (file, title, author,
  source URL, licence and version, modifications), the licence checked on the
  source page per file. CC0 first, CC BY where clearly better, the p0ss pack
  (CC BY-SA 3.0) only where nothing else fits. Never NC or ND, Pixabay, BBC,
  Sonniss, a Freesound file with a GenAI tag or a TenPlus1 ambience file.
  Freesound sources are the public HQ previews (128 kbit MP3), noted in the
  row.
- **Positional or personal:** UI, dialog, progression and money cues are
  personal (`to_player`); crafting, mounts, fishing, travel, combat, voices
  and boss cues are positional on the object or position, heard by everyone
  near. A personal sound ignores `max_hear_distance` in the engine, so
  `grug_ambience` limits its personal positional loops itself (§5.3).
- **Network:** every one-shot is ephemeral, except the two ride sounds
  (gallop, wing beats), which keep a handle so they can be stopped.
  Frequent events are rate-limited per target (§3.1). Mob hearing stays off.
- **What the picks teach:** no rain, traffic, microphone wind or steady hiss
  under a bed; no animals the game does not have; no monster voices inside a
  bed; effects short and focused.

## 3. Effects (`grug_sounds`)

### 3.1 The play helper

A call site is one line: `grug_sounds.play(event, target)` with a player, any
other object (the sound follows it) or a position. `EVENTS` maps an event to
its spec: sound name, gain, pitch spread, hearing distance (default 16),
`personal`, and `interval` — at most one play per target in that many seconds
(default 0.1 s, which folds the repeats of one server step). A call inside the
interval is dropped before anything is allocated. `HOOKS` lists every event a
call site may name; the S1a and S1b fixtures check call sites, specs, shipped
files and the approval lists against each other.
`grug_sounds.item_sound(event)` gives an item definition's sound table (the
client plays it).

**Formspec clicks:** one `style_type[button,image_button,checkbox,tabheader,dropdown;sound=…]`
extends every player's formspec prepend on join and is carried into the two
formspecs that drop the prepend. The client plays it at the file's own level
(a formspec style has no gain).

### 3.2 Events that sound

- **NPC dialogs, one cue per role** (no voiced lines): quest giver (a book
  opening), vendor (coins), profession trainer, innkeeper, stable (riding
  trainer), Shipwright, Housing Steward, Crownbinder.
- **Quests:** the quest text (a page turning), abandon, complete.
- **Trade and money:** buy and sell (coins); money on a Bag of Coins deposit.
- **Progression:** level-up (a fanfare), profession learned, profession tier.
  A first entry into a zone plays the level-up fanfare too (Round 47 ruling
  22, "Zone discovery" in
  [world_map.md](world_map.md#zone-and-town-names)), once even when its XP
  levels the character up.
- **Crafting:** every finished craft by kind through the one progress hook
  (`grug_jobs.award_progress`): the smiths' hammer for Weaponsmith and
  Armorsmith, cooking, alchemy, the plain craft for everything else; upgrade
  and the crown; repair. **Station sounds** (Round 45 PT8, the user,
  2026-10-09): a station with a sound plays it only when a player starts a
  job there (a recipe, an enchant or an upgrade), at the station the start
  found within 4 nodes: the forge the smiths' hammer, the brewing stand the
  alchemy cue; the other stations have none, burning furnaces keep their
  loop (§4.4).
  A recipe made at such a station has no cue at its end (the station played
  it at the start). While the sound plays at a station, another start there
  queues it once more, never more often (four starts within one sound: it
  plays twice). `grug_jobs/station_sounds.lua`. A dish or potion taken out of a furnace or brewing
  stand plays the cooking or alchemy cue; smelting stays silent.
- **Items:** equip, the cloak choice, drinking (every potion path; the
  VoxeLibre drinking sound), eating (`grug_food`), and gear breaking (Round
  35: once, when equipped gear, a bow, a tool or a hoe wears into broken,
  never on later uses of the broken item; heard on the wearer up to 8 nodes).
- **Mounts and boats:** gallop, wing beats and the boat's splash, repeated at
  their clip length while moving. Gallop and wing beats stop at once (a
  0.1 s fade) when the mount stands still and on every dismount, and the
  gallop pauses while a ground mount has been off the ground for more than
  0.5 s (a jump, a fall deeper than about two nodes) and starts again on
  landing (Round 45 playtest). The mount's own step reads this; there is
  no extra timer.
- **Travel** (waystone, home), **fishing** cast and catch (the splash), and
  the **"Flag me for PvP" button**.
- **Combat:** the swing into the air (the swing skills' item sound, played by
  the client); a player's hit by the equipped melee weapon's kind (swords and
  greataxes blade, daggers a lighter blade, staffs and wands blunt, the bare
  hand mobs_redo's punch), on mobs and on players; an absorb shield taking a
  hit (not a damage-over-time tick); dodge; a player's death.
- **Abilities:** one cue per theme at the caster (`CAST_SOUNDS`): Charge,
  Taunt, Hold Ground; Ice Nova; Smite, Heal and Mend, Shield, Word of Ruin;
  Sidestep. Fiery Spark, Fireball and the Scout's shots sound through their
  projectile at launch and at the hit; the weapon swings sound
  through the hit. Round 53 adds the user's picks for the new skills
  (`tools/r53_sks` assignments, `tools/r53_hooks/approved.txt`): casts of
  their own for Blink, Ice Wave, Rime Mantle, Winter Field, Fire Rain,
  Unbroken, Ruination, Haven, Final Word, Arrowfall, Parry, Flourish and
  Close Dance (Meteor, Bellow, Hearten, Rebuke and Censure keep a shipped
  cue, Broadstroke the swing); Cold Spark and Flame Lance launch with cues
  of their own and hit with the Fireball's; the impacts of Meteor, Fire
  Rain, Winter Field and Censure play once at the area's anchor, Arrowfall's
  once per hitting arrow (at most four, a small pitch spread). Arrowfall's
  four arrows sound through its one cast cue, never four bow shots. The
  retired Glacial Ward's cue `cast_frost_ward` still ships, a hook without
  a call site.
- **Mob voices** (§3.4), **bosses** (§3.5).

### 3.3 Silent by the user's choice

Quest accept and quest progress, talent learned, achievement, enchant (its
hook stays, without a sound, and may get one later), blue, gold, bag and boss
drops, mount summon and dismount, respawn, the zone banner, every automatic
PvP flag change, critical hits, Sprint (Blink until Round 53), and every refusal or
error (no refusal cue). *Why:* fewer layers, so the sounds that remain can be
told apart in play; a refusal already shows its reason as text.

### 3.4 Mob voices

Every mob definition names a voice family in `_grug_voice` (`false` for none,
the fish); registration without one is an error. `grug_mobs.apply_voice`
turns the family into the mobs_redo `sounds` table with the events that have
a file, and a sub-type inherits its base's voice. Families (`VOICES`):
humanoid, goblin, undead, mummy, skeleton, spirit, giant, elemental, canine,
feline, boar, beast, grazer, bird, crow, critter, insect, slime, reptile,
aquatic, dragon, kraken. mobs_redo plays `war_cry` when a mob takes a target,
`damage` on a health loss and `death` once; the vendored `mob_sound` routes a
`grug_sounds` event through the helper (a `GRUG PATCH`), so the spec's
per-mob interval keeps a mob hit several times a second to one grunt and a
chase to one war cry.

- **No random calls** for any family: the layer most likely to become noise.
- **Felines carry no war cry:** they stalk silently (the panther). Boars share
  the pounce but charge loudly.
- **The Carrion Crow** calls when it is hit and takes flight (the crow
  recording picked for ambience, user); it has no roaming call.
- **Wind-ups:** the dragons growl at their own wind-ups; a humanoid elite's
  wind-up, a King's and a General's signature attack play the humanoid
  special-attack cue; **every other elite's or rare's wind-up is silent**
  (user). The wind-up cue is the family's `telegraph` entry.
- **The Rift Spawn** (Round 37): its 2 s fuse plays the lava-cooling hiss
  (one of three variants) once when the fuse starts, heard to 10 nodes, and
  again if a reset fuse starts anew; the burst plays an explosion once where
  it bursts, heard to 32 nodes. Both are `grug_sounds` events (`rift_fuse`
  through mobs_redo's fuse sound, `rift_burst` in the burst itself).

### 3.5 Bosses

Dragons: roar (war cry and enrage), growl on damage, death, fire and frost
breath, the arena lightning, the dragon's wrath (personal, to each player it
hits) and the wind-up growl at most every 10 s; the return warning (Round
37): a gong at the lair once, a minute before a slain dragon returns, heard
as far as its chat line (160 nodes). Wyrmglass thin ice: one
breaking sound per break, at most one a second while a run keeps breaking ice.
Kings and the General: the signature attack. The Kraken has its own voice
family. A boss skill's warning line (Round 89.2, `grug_core.warning_line`)
plays the dragons' wind-up growl (the event `boss_warning`, the same file)
once to each player of the fight with each line, personal and with no
interval, so a party hears one copy each and a second line soon after the
first sounds too.

## 4. Ambience beds (`grug_ambience`)

### 4.1 The per-player pass

Every online player is evaluated once every 2 s in one of eight slots of
0.25 s, so no step handles every player. A pass reads the atmosphere mood the
player already carries (`grug_core.get_atmosphere`), the depth below the
surface and the biome under the player (`grug_core.depth_below_surface`,
from a per-player column memo: a zone query only on a new node column), day
or night from the world clock, the town flag and the capital of the location
sampler (`grug_map.location.in_town`, `capital_of`), one water probe (the
eye in water), the sea share (§4.2b), the cave probe (§4.2a) and, out of
water, one node search for the loops (§4.4).

The Battlegrounds and dragon-island beds (and the dragon islands' thunder
call) come from that mood, not from the zone: with
`grug_atmosphere_enabled` or `grug_atmosphere_zones` off no mood is set, so
those places play their biome group's bed, and an admin's manual
`/atmosphere <mood>` switches that player's bed to the mood's wherever they
stand. The open ocean keeps its bed through the ownerless column
(`grug_ambience/rules.lua` `R.sound_key`; open question CORE-03 in
[BACKLOG](../../BACKLOG.md#audit-2026-10-open-questions)).
A forced `/atmosphere` Battlegrounds, dragon-island or ocean preset
overrides the biome group like the zone would; any other preset leaves the
biome in charge (since Round 52 a forced `underground` no longer drives the
beds). `/ambience debug` toggles a one-line HUD readout for the player who
types it: biome, sound group, depth, cave share and verdict, the sea share
("on" on a sea column), the file the surface layer plays, the four layers' levels ("ambience: off" while the
ambience is off).

### 4.2 Which bed

Round 52 ([plan](../planning/round52-ambience-plan.md)): up to four looped
beds per player, to that player only — the **surface** bed, the **sea**
(the surf, 0.52.1), the **cave** bed and the **wind** — at the bed gain (the
same for every bed) times the player's volume times each layer's level:

- **Under water** (the eye in water, the sea, a lake or a river): only the
  surface layer's underwater bed, at the full bed level at any depth; no
  other layer, call or loop. Two underwater beds (the user's picks, 0.52.1)
  form one pool: each dive starts one at random, so both can be compared
  (`/ambience debug` names the file that plays).
- **The surf at the coast** (0.52.1, §4.2b): the sea layer takes over the
  surface level by the share of sea around the player; the region bed
  plays the rest. Lakes, rivers and swamp pools never play it. River and
  lake water has no bed of its own.
- **The surface bed by sound key:** a zone override by mood (the
  Battlegrounds, the dragon islands, the open ocean), else the sound group
  of the biome under the player (`D.groups`: temperate for meadows, deep
  forest, elf forest and pine hills; savanna; jungle; badlands; swamp;
  crags; snowy crags; blight with the bone forest). The beach biome is
  neutral (0.52.1): it lies mostly far from the sea, so it keeps the bed of
  the land the player comes from (coming from the open ocean or a
  dragon-island channel it has no bed of its own, only the surf by the
  share). Moving between biomes of one group
  changes nothing. A group may have a night bed (night
  insects and owls in the temperate group, night choruses in the jungle,
  frogs and evening in the swamp, crickets in the badlands); the crags are
  silent at night, the snowy crags keep their afternoon bed. The
  Battlegrounds have their own bed ("Abandoned Fields").
- **Start towns sound like they look** (0.52.1): inside a start town the
  key is the group of the biome its ground is (`D.town_looks`, from the
  race palette's ground: the dwarves' pine hills, the humans' meadows, the
  elves' elf forest, the undead's blight, the orcs' savanna, the trolls'
  jungle), not of the biome cell it stands on (a start town may sit on a
  swamp cell). Leaving the town is an ordinary bed change.
- **The levels follow the height relative to the surface** (the terrain, or
  the water surface over water; buildings and towers do not count),
  linearly: the surface bed 100 % from the ground up to +10, 0 % at −15 and
  at +60; the wind 0 % at +30, 50 % from +100; on high ground (within 4
  nodes of the surface or above it) a peak wind of up to 25 % above an
  absolute height (`D.layers.peak`, y 215); the cave bed only in a real cave
  (§4.2a) from 0 % at −4 to 40 % at −16, below y −500 the deep crystal-cave
  bed (in below −502, out above −498). A
  dug tunnel has no bed: the surface fades out.
- **In start towns and capitals** every layer plays at half gain.
- **Either music or the beds, never both** (Round 35): where music plays — in
  a capital with music on — every layer is silent; with music off the
  capital's beds play again. Outside the capitals there is no music and the
  beds play as above. Calls and the loops of §4.4 are not affected.

A new surface bed must be wanted on two passes in a row before it replaces
the playing one (walking a shore, a town edge or a biome border does not swap
beds every pass); diving in or surfacing changes at once, and so does music
starting or ending, and a surface layer that plays nothing (on the water,
where the surf plays alone) takes the new bed at once. A bed change crossfades over 3 s; a level change fades
over one pass (2 s) and is sent only when it moved by 3 % of the bed level. A
layer whose level falls to 0 fades to 1 % and is stopped only after three
passes there, so hovering at a threshold does not restart loops. Which file
plays for which key: `D.beds` and `D.region` in `data.lua`.

### 4.2a Cave or dug tunnel

A real cave is told from a dug tunnel by the open air around the player: a
5 × 3 × 5 grid with a 2-node stride round the feet (75 `get_node_raw`
reads; open air is a node a player walks through that is no liquid, an
unloaded node counts as rock). A share at or above `D.cave.threshold` on two
passes in a row is a cave. The probe runs only deeper than 4 nodes and
again only after a move of 2 nodes or every third pass. A large dug hall
counts as a cave.

### 4.2b The surf (0.52.1)

Sea or land comes from the map, not from the water node (default water is
also the water of lakes and swamp pools): `grug_zones.water_query_at`
classes `bay`, `belt`, `channel` and `open_sea` are the sea; `lake`
(swamp pools too), `river` and dry land are not. The pass samples 49
columns on a 4-node grid within 16 nodes of the player (`D.sea`); on land
the surf takes share / 0.5 of the surface level and the region bed the
rest, so on a straight coast the surf is full at the water line, about half
8 nodes inland and gone 16–20 nodes inland. On a sea column (a boat,
swimming, flying over it) only the surf plays. Both follow the surface
layer's height curve: a cliff top over the sea still hears it, flying high
fades it. The open ocean's key plays the surf alone; the dragon islands
keep their own coast bed and no surf. The answers are kept in memos shared
by every player (the map never changes), so a known spot costs two table
lookups and new ground some 7–10 µs per new column.

### 4.3 Calls

One-shot calls at a point around the player, to that player, at most one
per 90–240 s, by sound key (a group or a zone override) and time of day,
none under water or underground. **Distant thunder on the dragon islands**
(four variants, 40–56 nodes away, day and night). Animal calls (Round 52,
two variants each, 24–40 nodes away, only while the surface bed is at 50 %
or more; since 0.52.1 the region bed's share, so no owl calls over the sea): **crows** by day on the Battlegrounds and in the blight, **hawks**
by day in the crags and badlands, **owls** at night in the temperate group,
**wolves** at night in the crags and the pine hills.

### 4.4 Loops at hearths and flowing water

Positional loops to the player at nodes near them, found by one
`find_nodes_in_area` per pass in a box ±12 × ±5 × ±12 around the player.
Round 45 PT8 (the user, 2026-10-09) removed the hammer loop at the
profession forge and the cottages anvil, and its file: it played with
nobody at work; the forge now sounds when a job starts there (§3.2, the
short hammer cue).

- **fire:** camp fires, heard to 10 nodes;
- **furnace** (Round 47, the user, 2026-10-13): a burning furnace (the
  public town hearths while they burn) and a burning Dual Furnace, the same
  fire loop at 60 % of the fire gain, heard as far. Digging or blowing up a
  burning furnace stops its loop for every listener at once, with a short
  fade (the node's `on_destruct`); one that goes out fades on the next pass
  like every other loop. The Stonewright's Smelting Furnace (Round 70) always
  burns: one of its twelve cells is in the same search, so it plays one loop;
- **flowing water:** only at *flowing* water or river water, never at a
  source, heard to 14 nodes. Flowing water is rare in our worlds (6 of 768
  16 × 16 columns in twelve sampled regions, seed 12345).

At most the nearest two of each kind play; a playing loop stays while it is
among the nearest four, so walking along a river does not restart it. No loops
under water; since Round 52 they play underground too (a burning furnace in
a mine). The engine ignores `max_hear_distance` for a
personal sound, so the choice drops nodes beyond their hearing distance
itself.

## 5. Music

Music is a capital feature (user ruling, Round 35: music every few minutes
broke the immersion).

- **Only in the six capitals**, not in start towns, nowhere else. A player
  counts as in a capital from the first step into its city (its protected
  footprint, where the location line names the city) until about 8 nodes
  beyond it (`grug_map/location_view.lua` `capital_at`), so walking along the
  border does not switch the music on and off. A capital is told from a start
  town by its anchor slot in the settlement registry.
- **One rotation per capital** (`D.rotations`, by settlement key), chosen by
  the capital's people; entering starts it at a random place and plays its
  tracks in turn with a pause of about 5 s between two. Leaving the city
  fades the track out over 3 s while the bed fades back in (a 3 s crossfade);
  switching music off does the same, the bed following on the next pass
  (within 2 s); entering, the bed fades out while the first track fades in
  once its download is there. A short fade, never a hard cut (§4.2).
- **On-demand delivery:** music files stay out of every `sounds/` folder, so
  the first join downloads none of them. A track is pushed to that one player
  with `core.dynamic_add_media` (`client_cache`, not ephemeral) and plays in
  the push callback: the first track after entering waits for its download;
  the next one is pushed 60 s before the playing track ends, so its download
  hides behind it. A push not confirmed within 120 s is given up and the
  rotation moves on; a refused one holds pushes for 30 s. A player with music
  off, or outside the capitals, is never pushed anything. Pushed files do not
  persist across server restarts.
- **Not played by default:** the Round 34 region pools (Land, Front and sea,
  Underground) are gone; tracks no rotation names stay in the game (`D.tracks`)
  for a possible music tab. *Master of the Feast* is in no rotation (too fast
  and high-energy for a town, the user's listening check of Round 35).
- **The main-menu theme** is `menu/theme.ogg` (the client plays it in the main
  menu), the same piece as *Fantasy Orchestral Theme*.
- **Now playing** (0.45.1): while a track really plays, a small box under
  the minimap's location line names its title and artist (`D.tracks`
  `title` and `artist`, as `LICENSE-media.md` credits them); it is hidden in
  the pause, on leaving and with music off or at volume 0; with the minimap
  hidden or unavailable it stands in the top-right corner (Round 48,
  [world_map.md](world_map.md) "Now playing").
- Track list, lengths, titles and artists: `D.tracks`; credits in
  [CREDITS.md](../../CREDITS.md).

## 6. Settings and commands

- Per player, in player meta: **music** and **ambience**, each on or off and a
  volume of 0–100 %. Defaults: both on, music at 35 %, ambience at 100 %. A
  volume of 0 counts as off; switching a channel on at volume 0 restores its
  default.
- **Help → Sound** (a sub-page of the Help tab): a checkbox and a volume
  dropdown in 5 % steps per channel, applied at once (fades of 0.5 s).
- **Chat:** `/music [on|off|<0-100>]` and `/ambience [on|off|<0-100>]`; without
  a word they report the current setting.
- Switching music off stops a playing track and all further pushes (in a
  capital the bed returns); switching ambience off fades the bed and the loops
  out. The client's own volume
  applies on top.
