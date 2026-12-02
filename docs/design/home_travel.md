# Innkeeper home travel

Decided 2026-09-22, Round 17. Uses the standard unmodified Luanti client.

- Exactly twelve home locations: six racial starting towns and six capitals.
  Each has one innkeeper in an existing suitable building and an authored safe
  arrival position. A common registry owns stable ID, name, faction and resolved
  positions for NPC interaction, respawn, atlas and return travel.
- A new character is bound to its own racial starting town. Visiting an
  innkeeper permits binding any home of the character's own faction, never an
  enemy home. The UI offers **Set home here** or **This is your home**.
- Persist the location ID per character, not player-selected coordinates.
  Binding is authenticated by the nearby innkeeper interaction.
- The Character page (the gear box, in every mode) offers
  **Return home**: the line "Home: <destination>" and the button with the
  remaining cooldown in whole minutes, rounded up ("Preparing
  arrival" during a return, "Ready" when it may be used); while that page is
  the selected inventory page the button is re-sent when the text changes
  (once a minute; a per-second re-send would close the cloak dropdown),
  and once when it becomes Ready. The quickbar (E, Round 44, `inventory_equipment.md`) carries the
  same line and button with the same gates; it is sent once per opening and
  closes on the click. The chat command `/home` (Round 76.2,
  `home_command.lua`) starts the same return with the same gates and the
  shared cooldown; it refuses character creation and its waiting point (where
  the inventory and both buttons are suspended) and answers in one line where
  `return_home` stays silent (a trip already being prepared, dead). The
  minimap's innkeeper markers (the own faction's six only, Round 31) show the
  locations and the current home; the map window shows only the home
  (Round 44); a claim home has its own marker (below).
- Return is immediate, without a cast time, and allowed only alive and outside
  combat, and inside an Expedition not in lava or falling towards it (Round 72, The
  Last Mint's lake: "Cannot return home from the lava."; `grug_home.register_return_guard`,
  filled by `grug_expeditions/guard.lua`). It dismounts the player before arrival. There is no inventory item or
  skill. Initial range/interaction checks apply to binding, not return travel.
- The personal cooldown is **30 minutes of real time**, including offline time
  and server restarts. It begins only on successful return. Rebinding, death,
  reconnecting and restarting do not reset it.
- Death respawns the player at the home return travel goes to (`grug_home.get`:
  a Claim Stone set as home, below, else the bound innkeeper, else the
  starting-town innkeeper), regardless of the return cooldown and of combat,
  without consuming or changing that cooldown. Other death rules are unchanged.
- **Respawn is one teleport** (Round 28 ruling 16): straight to that home's
  arrival; there is no intermediate stop. The player is held there through the
  `grug_core` movement aggregator (exclusive hold: no movement, no gravity,
  other speed effects untouched) until the destination area is emerged and the
  arrival validated, then released. A Claim Stone's cube is read before the
  teleport (its blocks are loaded, `core.load_area`), so nobody lands in a
  blocked cube.
- **An innkeeper's arrival** (0.75.4) is its authored side of the socket first,
  then the first other free side of the same socket (+x, −x, +z, −z), the rule a
  waystone already follows, since a town's dressing may block one side. A respawn reads the socket's blocks before its
  teleport and waits on the side it will land on; only with all four sides blocked
  does the arrival fail.
- A death inside a running Expedition respawns at its start waystone, held like any
  respawn (`grug_home.register_respawn_home`, filled by `grug_expeditions/guard.lua`).
  A run that ended meanwhile hands the respawn on. In a box whose run is gone the same
  row is the waystone of the player's last way in, else the home.
- **A death in the Nether** (Round 90, below the border chunk's top, the border chunk
  included) respawns in its arrival hall, at the layout's arrival point, held like any
  respawn (`grug_home.register_respawn_home`, filled by `grug_nether_portal`). Not when
  the Nether has no layout (the ordinary home), and never for a character behind a
  Nether reset, which character creation's hold sends home instead (the upgrade
  contract §6.3). Return Home works below under its standing rules. A reconnect below
  the border stands where the character stood.
- **The Nether's portals** (Round 90, [world.md](world.md) §4b): an upright gate at the
  rift and its twin in the Nether's arrival hall, used by a right-click on the gate. The
  rift's leads down only for a level 60 character who has defeated Isquarre the
  Tithe-Eater at least once (every member of the group his kill credits, from the moment he
  falls; no quest needed; a character who turned in a faction's quest against him passes
  too; anyone else is told what is missing and stays); the hall's
  leads up for anyone. Never in combat; a rider is dismounted first; nothing travels as
  a party. The trip is the waystones' (`grug_home.travel`: the destination emerged, the
  arrival judged, a refusal leaving the player where they were), with the player held
  in place meanwhile, and never touches the home cooldown. The way up lands in front of
  the rift's portal, or on the next free cell beside it. The hall also holds a waystone
  of the network, hidden until discovered ([world.md](world.md) §6): a third way out
  beside the portal and Return Home, and once discovered a way back in without the
  portal, under the waystones' rules (out of combat: the ordinary check, in combat
  while a creature fights you, 5 s after any other hit, 10 s after PvP contact, as at the portal and for Return Home; no
  PvP-flag rule, the user's ruling of 2026-11-29) and
  with the portal trip's
  safety (the hall emerged, the player held, refused without a layout or behind a
  Nether reset). Since Round 91 the hall's stone also opens the **Ember Waystones**, a
  circle of their own one on every second floor: each discovered one is reached from the
  hall's stone and the other Ember Waystones only, and from one only those and the hall's
  stone ([world.md](world.md) §6).
- **Logging in inside an Expedition (Round 71):** out of combat a logout costs nothing
  and the player stands where they stood. Logged out on a pack's list, they die at the
  login, with the death penalty once, and respawn as above. Whoever logs in after their
  Expedition ended stands at the waystone of their last way in (the Registrar's capital,
  the waystone whose Expeditions tab they used, or from the Claim Stone their innkeeper
  home's; [expeditions](expeditions.md) §4), falling back to the respawn path. It is one
  saved value, that waystone's id (`grug_expeditions:origin`), because a restart ends
  every run and forgets its memory.
- **A respawn always ends somewhere, held until then** (Round 69). A blocked or
  unprepared Claim Stone goes on to the innkeeper, a failed or timed-out
  innkeeper to the starting town's saved start pocket, with a message. A claim
  lost on the way hands over to the home that replaced it. Only when the start
  pocket fails too is the player released where they stand, with a message.
- No teleport (respawn, return travel, mount dismount, character creation)
  adds a velocity derived from the server-side `get_velocity()`. After a
  lethal fall the server still holds the pre-impact speed (it ignores a dead
  client's position packets) while the client is already at rest, so
  subtracting it launched the player upward by about the fall speed and the
  second fall killed them again.
- Load/prepare the destination before final placement. A failed preparation
  charges nothing. Revalidate character session, alive/combat state and binding
  before a delayed return completion; stale or duplicate requests cannot move a
  reconnected, dead or differently bound character.
- This is the current V1 return/respawn mechanism. The waypoint network
  (WP17, Round 29, [world.md](world.md) §6) is a separate travel feature and
  adds no home points. It shares the one travel path of
  `grug_home/travel.lua` (a running Charge dash ended, dismount, emerge,
  deferred re-validation, safe arrival) through `grug_home.travel`, but never starts or reads the home
  cooldown, and only one trip per player is prepared at a time. The Miner's
  Guild lifts (Round 58, [miners_guild.md](miners_guild.md) §3) travel the
  same way, between a camp's surface and its rooms, with the waystones'
  rules.

## Claim Stone as home (Round 25)

Full rules: [housing.md](housing.md) §8.

- The owner (each member of an account claim for itself, Round 86) makes
  the own Claim Stone the travel-home target with the stone form's "Set as
  home" button (`grug_home.set_home_claim`). Binding an
  innkeeper later replaces the claim home.
- Return uses the Character page's **Return home** and the same 30-minute
  cooldown. Arrival is the stone's arrival cube. If the cube is blocked, that
  one trip goes to the bound innkeeper instead, with a message, and the
  cooldown is charged. An expired (unfuelled) claim still works as a target.
- When the stone is picked up, destroyed or removed by an admin, or a member
  leaves its account claim, the target falls back to the
  player's bound innkeeper (the starting-town innkeeper when none is bound),
  with a message; an offline player gets the message at the next login.
- The map marks a claim home with the home icon at the stone
  (`grug_map/providers.lua`; the map window and the minimap, without a label
  since Round 44).
- Death respawns at the Claim Stone too, fuelled or not (Round 69, retiring
  Round 25 ruling 25); the fallbacks are the ones above.
- Independently, the activated stone is a waypoint in every waystone's list,
  under the home's own name (Round 89 ruling 6; the default
  "<owner>'s Home", [housing.md](housing.md)), and an origin for travel to the
  discovered waystones (Round 45 PT9, [world.md](world.md) §6). A player
  without an activated stone sees the greyed entry "Your Claim Stone" with
  "No claim stone". The map's markers of the stone (the home marker, or the
  waypoint marker when it is not the travel home) carry the same name.
