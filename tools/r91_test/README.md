# Round 91 test probe (`/r91`)

A test mod for the user's test of Rounds 90 and 91 in his own client; **never part of the
game**. It reads everything from the world's Nether layout (`grug_mapgen.nether`) and the
cast's places (`grug_mobs.nether.places()`), never a creature's entity name.

## Install

Copy the folder `tools/r91_test/grug_probe_r91` into the test game's `mods/` folder (for
example `<game>/mods/grug_probe_r91/`, beside `grug_probe_r90_mobs` from
`tools/r90_mobs/`: the two share no command and no global). Grant yourself the `server`
privilege (`/grant <name> server`; a singleplayer or the server's admin has it).

## Commands

`/r91 <what> [n]` puts you at a safe standing cell a few nodes in front of the n-th
instance (default the first) and turns you toward it; one chat line says where you are and
what to look for. "Safe": a solid floor that is no glowing node and no plinth, two rows of
air over it, no liquid, lava or gas cloud; in the Nether a walking cell of the floor's walk
grid; it prefers a cell from which the thing is in sight. The area is emerged and waited
for; at the move itself a dash, a carrier and a mount are released (the mount the game's way,
as a waystone trip does). When no such cell exists, or you are dead, you are not moved.

**Every move is the game's own travel** (since the fix round after the joint test): the probe
hands its cell to `grug_home.travel`, the path every waystone trip, Return Home and respawn
takes, so its teleport runs what any arrival runs (a dash and a mount ended, missiles' locks
on you dropped, the altar's roster, your name tag, an Expedition's inside set; the travel
sound plays). **Any move into the Nether finds the arrival hall's portal and waystone** as an
arrival through the gate does (`grug_nether_portal.ensure_hall_portal`; `/r91 hall` writes
them before it picks your cell). Before this fix (finding 7) a raw move skipped both: in a
fresh world `/r91 hall` found neither until a death and respawn. Everything else a gate
arrival sets up is read from your position by the game every second or step (the zone's
rules, sky and fog, PvP, mounts refused, the map's place name, a death respawning in the
hall, the creatures filling near you, a waystone's discovery), so a probe move gets it too.
Round 90's `/r90_mobs worm|imp|gas|brood` asks for the hall's portal and waystone after its
move as well, but still moves you raw (no emerge, none of the travel path's callbacks): use
`/r91 worm|imp|cradleback` for the same places.
During the altar's fight the line warns first: a roster player who leaves the arena leaves
the roster (alone, that is a wipe and the coins are spent); anyone else sent into it is
moved to the beach by the altar.
The Nether is dark: bring torches (a Fallen Camp's supply pack has some).

| Command | What it does | What to look for |
|---|---|---|
| `geysers [n]` | in front of the Sulphur Geysers' bloom, in a refuge where one is near | vents burst in turn on a clock, motes rise over a vent 1.5 s before; the bloom gives Sulphur-cured |
| `house [n]`, `office [n]`, `ledger [n]`, `strongroom [n]` | in front of a Counting House's strongbox (any form, or one form) | the strongbox gives 3 coins once and calls an audit of Wicklings; desks, coin heaps, the counter (the strongroom's gap) |
| `cathedral [n]` | in front of the Gargoyle Cathedral's lectern | statues on plinths, some living Latchstones (a torch within 4 nodes makes a living one's slit glow); the lectern gives Stone Ward |
| `voices [n]` | in front of the Hall of Voices' speaking stone | Stillvoices behind the buttresses; the stone gives Voice Ward only once they are dead |
| `bridge [n]` | on a Bone Bridge's deck, facing the islet | railed deck over the chasm, a Bankbreaker and Latchstones on the islet (or the mini-boss that holds it); nothing throws you off |
| `camp [n]` | in front of a Fallen Camp's supply pack | crates, bedrolls, cold fire, spilled cookpot, torn shelter fly, banner; the pack gives torches, a potion, a coin once, with a journal line |
| `nest [n]` | a few nodes from a Worm Nest's centre | worms buried at vents in the plain floor (only a few torn tips show), a pack; brood sacs on the plain floor |
| `ember [n]` | in front of an Ember Waystone (one on every second floor) | standing there discovers it; right-click lists the hall's stone and the other Ember Waystones |
| `latchstone [n]`, `bankbreaker [n]`, `stillvoice [n]` | the n-th nearest place holding one of the family | Latchstone: stone among statues, wakes when you walk past, leaps behind you; Bankbreaker: charge lane and gust strip marked with "!!"; Stillvoice: palm pales, a line names you, she draws you in |
| `worm [n]`, `imp [n]` | Round 90's worms and Wickling packs, nearest first | as Round 90 (`/r90_mobs` has their detailed tests) |
| `wardens [n]`, `widow [n]`, `plumb [n]` | just outside the room of the place the mini-boss holds (cathedral, Hall of Voices, Bone Bridge islet) | the pair and its seam; the draw from a second sight line; the weight on a marked cell. If no creature stands there the line says so |
| `cradleback [n]` | in front of her ordinary mini-boss sites, then a nest she holds | the clutch over two grooves with a warning line, the eggs' sweep and the poison |
| `beach` | the altar's hall's return point, facing the plateau | the lava path to the plateau; a joiner during a fight lands here |
| `plateau` | the plateau's crown beside its centre, facing the altar | the crown's light; its 13 glowing floor nodes hurt |
| `altar` | the cell in front of the Tithe Altar | right-click with 40 coins in one stack to summon; the path burns 6 s later |
| `coins [n]` | gives n branded coins (default 40) in one stack: in your hand when it is free | the altar takes them from the stack in hand |
| `pour a\|b\|c` | the Pour's variant for the next attempt (at once if a fight runs); says the default (c) | a: 3 s mark, all in a shared splash take 80 %; b: 4 s, nobody 80 %; c: 3 s, the carrier 80 % if another stands within 2 |
| `lockout` | clears your 24-hour Yokehorn reward lockout (the game's own key) | a second kill gives the reward again |
| `boons` | lists your boons and their time left | Stone Ward, Voice Ward, Sulphur-cured |
| `glow` | beside the nearest glowing floor node of a cavern, facing it | stepping on it costs 5 % of your health a second; creatures take nothing |
| `floor <1-8>` | the middle of that floor's first ordinary cavern | the floor's ordinary caverns and creatures |
| `hall` | the arrival hall's arrival cell, facing its waystone; the portal and the waystone are written first if they do not stand yet | the Portal to the Rift behind or beside you, the waystone ahead (standing near it discovers it); nothing acts here |
| `gate` | sets you to level 60 and credits you one defeat of Isquarre (as his kill credits a group member; it also earns "The Last Claim Denied"); no quest is touched | the portal at the rift lets you pass |
| `rift` | the ground 12 nodes from Isquarre's spot at the rift | where the portal stands after the rift's next pass |
| `list` | the counts per kind and floor; the Counting Houses by form (strongroom, office, ledger) | since the fix round every layout has a strongroom |
| `sac` | in front of the nearest Worm Nest's sacs (one the Cradleback holds, or whose sacs all wait their respawn, only when no other) | the line names a sac's stages and this sac's times (it ripens 20 to 30 s after your arrival): dormant (a slow breath: nobody within 16 nodes), young (a breath every 3 s), swollen (a breath every 2 s), ripe (the last 6 s: amber, "!!", motes, a fast pulse; also while the nest is full), hatch (1.05 s, it opens, then a buried worm at the nearest free vent); killed it collapses, lies 2 s and comes back after 5 min |
| `sac young\|swollen\|ripe\|hatch` | as `sac`, then the nearest living sac starts that state at once (its own clock moved, the others keep theirs); a second line confirms | each state's look without waiting; `ripe` hatches 6 s later by itself; `hatch` makes a worm at a vent, or, at 9 worms or with no free vent, the line says it waits ripe |
| `death <kind>` | spawns one creature in front of you on a cell it fits and kills it 3 s later (no credit, no drop); kinds `worm`, `wickling`, `cradleback`, `latchstone`, `bankbreaker`, `stillvoice`, `warden` (pale), `warden2` (ember), `widow`, `plumb`, `bailiff`, `yokehorn`, `sac` | it plays its death clip to its dead pose (the worms and the Cradleback to their hook) and lies still 2 s, never standing up again, then vanishes. `yokehorn` only while the altar is idle (his death would end a running attempt) |

## The proof

`XVFB=<Xvfb> tools/r91_test/capture.sh OUT_DIR` (two slots of the shared Lua queue: the
server and one real client, isolated as `tools/r90_mobs/capture.sh`): the probe calls every
command for the client and logs one PASS or FAIL line per command (a teleport passes when the
client still stands on its cell three seconds later, on a safe cell, within 14 nodes of the
thing, facing it, with one `[r91]` chat line, two for `sac <state>`; the game's own lines,
such as an Ember Waystone's discovery, are not counted) and a picture of each teleport. A kind
or form the layout lacks (seed 12345 has no ledger hall) is logged as SKIP with its refusal.
The first teleport is `/r91 hall` in the fresh world: before it no gate node and no stone in
the hall's emerged area; after it the gate's pane, frame and keystone nodes, the stone's node
at its cell, its waystone row placed and discovered. `sac <state>`: the sac shows the state
(a hatch: a worm rose). `death <kind>`, all thirteen from the plateau's crown: the body in
front, its death 3 s after the spawn, its removal its clip plus the 2 s hold after it.
