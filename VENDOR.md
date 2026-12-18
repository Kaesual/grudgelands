# Vendored Third-Party Code

Round 18 adds three narrowly scoped GRUG PATCH markers to `mobs/api.lua`: first
aggro starts the ambient incoming-damage grace clock; the ambient policy bypasses
chase distance, soft de-aggro speed and LOS patience while retaining target
availability checks; committed HP subtraction reports effective incoming damage
after cancellation and friendly-fire checks. The wrapper owns classification,
the 15-second timeout and home return; owner-bound and bespoke actors retain
their prior pursuit policy.

Policy (decided 2026-08-06): third-party mods are **vendored** (copied into
the repo), NOT git submodules. Rationale: a standalone Luanti game must
bundle everything it ships; we patch vendored code in place where needed
(submodules would force fork repos and non-atomic commits); upstream
coupling is kept through this file plus the read-only checkouts in
`reference_projects/` ([list](docs/reference_projects.md)), pinned as git submodules and never shipped as part of
the game.

Rules:

1. Every vendored tree gets a row below: path, upstream, the upstream
   commit it was taken from, license, and a **complete list of local
   patches**.
2. Every in-place change to vendored code is marked with a
   `-- GRUG PATCH: <why>` comment at the change site.
3. Prefer wrapper mods (e.g. `grug_mobs` wraps `mobs`) over in-place edits —
   keep the patch surface minimal.
4. Updating a vendored tree = copy the new upstream version over, then
   re-apply the patches listed here (find them via the markers /
   `git log -- <path>`), then update the commit hash here.
5. Media files copied from other projects are NOT tracked here — they are
   documented per mod in `LICENSE-media.md` (see AGENTS.md "Licenses").
   Those per-mod tables carry the same provenance data as the rows below:
   upstream project, the **commit the assets were harvested at**, license,
   and any local modification (retint, rescale, rename).

Media in the seven building-material mods vendored on 2026-09-14 (`doors`,
`xpanes`, `beds`, `wool`, `dye`, `vessels`, `walls`) is licensed **per that
mod's own `license.txt`**, which is vendored unchanged and carries the
complete per-file provenance (CC BY-SA 3.0 / CC BY-SA 4.0 / CC BY 3.0 /
CC0 1.0 as listed there). Two upstream files are deliberately NOT vendored:
`doors/models/door.blend` (426 KiB Blender editing source, never loaded at
runtime) and `vessels/textures/vessels_steel_bottle.png` (the node it
belonged to is removed). No vendored media file is modified, so no
`LICENSE-media.md` row is needed for them.

WP38 review note for the `mobs_redo` row below: its historical `(k)` wording
names the former combined `melee_crit` helper. The current patch resolves the
same multiplier through pure `roll_melee_crit`, snapshots the target position,
and emits the one crit burst only at `(r)` after both `do_punch` and CMI accept.
The 2026-08-10 held-soft-target runtime correction adds marker `(s)`: native
swing-item combat packets call the Core acquisition/input seam and return
before mobs_redo damage or side effects; only a server-owned full swing whose
opaque token matches the exact attacker/target and is claimed once continues
through `(p)`/`(q)`. The combat marker inventory was 32; the fresh-server
cleanup below adds seven sites, WP13 playtest round 2 (2026-09-15) adds the
40th (a per-TARGET non-combatant veto in `general_attack()`'s candidate
filter), the mob-pressure round (2026-09-16) adds the 41st to 43rd, the
attack-cadence patch of the section below, round 5 R12 adds the 44th: raw
player hotbar-tool/fist punches return before damage against registered
Grudgelands mobs, while server-owned ability punches continue; Lane P's
lifecycle hooks add the 45th and 46th, and the round-5 combat-AI pass
(2026-09-17) adds 13 sites. Later additions brought the inventory to 66; the
vegetation-support correction below adds the 67th; Round 37 lane CB removed
four WP38 sites with the unreachable proportional tool/fist path (CMB-03).
The total then was **63**; the current count per file is the vendored-mod
row below.

## WP13 playtest round 2 — the non-combatant veto (2026-09-15)

One new marker, in `general_attack()` beside the existing `_grug_ignore_player`
hook: a candidate whose luaentity carries `_grug_noncombatant` is dropped before
any distance or line-of-sight work. `attack_npcs` cannot express this — it is
one boolean over the whole `type = "npc"` family, and that family holds both the
guards a hostile MAY fight (the user's ruling) and the villagers, elders and
vendors it may never touch (they cancel every punch, so such a fight can never
end). The flag is installed at activation by `grug_mobs.noncombatant`
(`grug_mobs/verbs.lua`), because mobs_redo copies only its own def whitelist
onto an entity. Filtering here rather than with a `stop_attack` wrapper is what
lets the mob pick the next-closest viable target instead of re-acquiring the
vetoed one for ever — the same reason the player hook sits at this site.
**40 markers in `mobs/api.lua`.**

Round 10 adds one narrowly bounded `mobs/api.lua` marker to the existing
quarter-second cliff probe: only ambient `stand`/`walk` states use a 1.5-node
probe, which permits a one-node descent and rejects a deeper drop. Combat,
fleeing and scripted movement retain each definition's authored
`fear_height`; no path search is added. A later playtest correction adds one
marker for the shared bounded support probe: Luanti's `line_of_sight` stops at
every non-air node, so harmless non-walkable vegetation is skipped until the
probe finds real walkable support. Dangerous, unknown and unsupported columns
remain unsafe. The cliff guard uses that predicate (so did the close-obstacle
sidestep until Round 42 NV1).

## Mob pressure — the attack cadence (2026-09-16)

Three new markers, all in `do_states()`'s dogfight branch, and together they
are one change: `combat_stats.md` §4's "Catching up must be enough to hit"
(decided 2026-08-13, restated as user ruling 1 on 2026-09-16), which upstream
mobs_redo contradicts in two lines that sit one apart.

- **The cadence advances during the chase.** `punch_timer` now accumulates at
  the top of the branch, above the `dist > reach` test, on every tick with a
  live target — upstream advanced it only inside the in-reach branch. The
  backlog is capped at one `punch_interval`, the same rule the player's own
  swing clock follows, so a ten-second chase lands one hit on arrival rather
  than ten.
- **The in-reach branch no longer freezes the mob.** Upstream's unconditional
  `set_velocity(0)` is replaced by a run down to a contact distance of
  `reach × 0.6`: a target that stands still is reached and the mob stops (its
  punch rate is unchanged, which is the control the decided text demands),
  while a target that recedes keeps the mob moving and therefore in reach.
  Deliberately a fixed distance and not a per-tick distance derivative, which
  would oscillate once per server step against a target only marginally
  slower than the mob.
- **The punch moved out of the branch.** It now sits after both branches and
  carries the in-reach and line-of-sight tests at the site of the punch; a
  cadence that comes due out of reach is not reset, so the hit lands on the
  first tick reach is regained. Everything from the timer reset down is
  upstream's own body, moved verbatim — `custom_attack` still consumes the
  cadence whether or not it continues. At that round's boundary a blocked
  line of sight still cost the swing; the next section supersedes that
  behavior.

In that round `reach` itself was untouched: raising it could not repair the defect (a stopped
mob always leaves its own radius), it would widen the elite/rare telegraph
cone of `reach + 1.5` and it would make `dogshoot` mobs switch to melee
earlier. The 2026-09-17 ruling in the next section later raises ordinary reach
for close-obstacle parity, not as a cadence fix. Measured on a headless server
(`tools/wp11/run_cadence_probe.sh`):
punches per 10 s against a target receding at walk speed 4.0 go from **1 to
10**, and against a standing target stay at **10**.
At that integration point `mobs/api.lua` had **43 markers**; the current
inventory is recorded in the vendored-mod row below.

## Round 5 — raw player-punch veto (2026-09-17)

One new marker in `mob_class:on_punch`, after the native swing-input seam and
before protection or damage: a player hotbar weapon, ordinary tool or fist
cannot damage a mob registered by `grug_mobs`. Player damage against those mobs
comes only from the authoritative swing/skill transaction; its claimed swing
and cast punches carry the existing authoritative markers and pass through.
Vanilla mobs_redo entities, non-player punches, NPC/trader cancellation and the
separate player-vs-player path are unchanged. This supersedes the raw ordinary
tool/fist mob-damage portion of the older WP38 proportional-melee patch while
leaving its PvP path intact; Round 37 (CMB-03) removed the rest of that path,
the PvP part included. At that integration point `mobs/api.lua` had
**44 markers**; the current inventory is recorded below.

## Round 5 — progression lifecycle hooks (2026-09-17)

Two new markers keep progression bookkeeping on mobs_redo's existing lifecycle
without replacing its callbacks. `check_for_death()` calls the idempotent
`grug_mobs.settle_mob_death` hook after the death state and position are fixed
but before choosing `on_die`, `on_death`, a death animation or the ordinary
smoke/removal fallback. The shared `mob_class.on_deactivate` calls
`grug_mobs.cleanup_xp_participants`, covering both mapblock unload and explicit
removal and deleting empty reverse-index name entries without shadowing later
class-level wrappers such as the settlement-NPC tracker. Both hooks are gated by
the existing `registered_cadence` Grudgelands-mob registry; vanilla mobs_redo
entities are unchanged. At that integration point `mobs/api.lua` had
**46 markers**; the current inventory is recorded below.

## Round-5 combat AI — obstacles, knockback and collision (2026-09-17)

Thirteen new markers implement one close-obstacle state machine plus two
combat-physics rulings (the close-obstacle state machine, its sidestep and
`smart_mobs()` were replaced in Round 42; see "Round 42 NV1"; the past tense
below marks what went):

- `do_attack()` and `stop_attack()` cleared the blocked-LOS timer and active
  sidestep at chase boundaries. `smart_mobs()` accepted a close-obstacle
  forced pass after the separate one-second LOS timer; if `find_path`
  returned no usable route it armed a 0.5-second perpendicular sidestep and
  alternated the side on each failed search.
- The attack state invoked that bounded A* pass for a blocked ground-melee
  target even inside reach, retained a live path while LOS was blocked and
  checked the actual sidestep vector for cliffs/dangerous ground (then tried
  the opposite side). It preserves `at_cliff` in the contact run and claims a
  ready punch only when the canonical real-target LOS succeeds. Target and
  waypoint positions are private copies, so a visible waypoint can neither
  authorize a hit through a wall nor be mutated by eye-height adjustment. The
  contact-distance stop applies only to visible targets; exhausting the last
  waypoint while blocked dropped the path, started the sidestep fallback and
  preserved an A* request for after the per-mob backoff.
- `grug_obstacle.lua` is the production state module called by `api.lua` and
  loaded directly by the regression KAT; isolated real-API harnesses with no
  engine modpath resolve it relative to `api.lua`. It owned the 1 s delay,
  0.5 s sidestep, path-retention and punch gates, plus a server-wide
  allowance of 2 `find_path` calls per server step (a time budget since
  Round 30 P2) and 0.25 s exhausted-path backoff. Its FIFO uses one generation-token entry per request; cancellation, death and
  unload invalidate that exact entry and release its strong entity-state
  reference immediately. Ground melee shares one collision-box LOS between
  navigation and the punch gate. Dogshoot melee and flying/swimming dogfight
  retain both their common `+0.5` LOS and their previous collision-box punch
  ray.
- Ordinary punch damage contributes zero implicit knockback. The existing
  `damage_groups.knockback` override was the explicit future-skill seam,
  including its vertical impulse when non-zero. (Round 28: on player hits it
  no longer survives without the pause; see "Round 28 — mob physics".)
- Every registered mob/NPC entity gets `collide_with_objects = false` in the
  common registration path. The matching player property lives outside the
  vendored tree in `grug_core`.

**Historical Round-5 snapshot: 59 markers in `mobs/api.lua`, plus one in
`mobs/grug_obstacle.lua`.** The current count per file is the vendored-mod
row below.

## R8 per-viewer parent-tag isolation (2026-09-18)

The existing `update_tag()` current-staticdata patch now keeps `_nametag` for
infotext and persistence while permanently clearing the mob/NPC parent
nametag. The reset-stick path in `crafts.lua` likewise copies `_nametag` but
keeps the replacement parent's property empty. Visible text belongs only to
the observer-managed `grug_core:tag_carrier`. This reuses the existing
`api.lua` patch marker and adds no spawn-budget patch: carriers have
`static_save = false`, so the engine never includes them in the static-object
count supplied to mobs_redo's `aoc` comparison.

## Round 22 — cast punches bypass the native-input seam (2026-09-28)

No new marker. The existing native swing-input `GRUG PATCH` block at the top of
`mob_class:on_punch` now runs only for player punches that are not cast damage
(`grug_core.in_ability_punch` unset), the same guard order as the
player-vs-player hook. Since the contextual-input change of 2026-09-24 the seam
fed every player punch to `grug_abilities.input.press`; a cast's own damage
punch therefore re-entered the caster's input step and re-cast before cost and
cooldown were armed (unbounded recursion, a C stack overflow on the production
server), and the seam's `return true` discarded the cast damage. The skipped
block also held the authoritative-swing claim and suppression: cast punches
never claim a swing token, and a Mighty Blow cleave's punches on other mobs
during the swing now land as designed. The marker inventory is unchanged.

## Round 28 — mob physics (2026-10-01)

Eight new markers in `mobs/api.lua` (Round 28 rulings 5–8,
`combat_stats.md`). The logic lives in the wrapper mod
(`grug_mobs/env_damage.lua`, `grug_mobs/separation.lua`); the vendored file
only calls it, guarded by the presence of the `grug_mobs` functions. Scope:
only the two environmental-damage helpers are additionally gated by
`grug_mobs.registered_cadence` (any other mob keeps mobs_redo's flat
amounts). The pause removal, the knockback call, the separation step and the
contact-run hold apply to every mobs_redo mob; the game registers its mobs
only through `grug_mobs`, so in practice that is every Grudgelands mob.

- **Environmental damage in percent** (ruling 6, four markers): two local
  helpers before `do_env_damage()` (`grug_env_damage`, `grug_fall_damage`), one
  marker on the water branch covering the same one-line change in the lava,
  fire, light and suffocation branches, and one in `falling()`. Per-mob
  `water_damage`/`lava_damage`/`fire_damage`/`light_damage`/`suffocation`
  values become on/off switches; the amount is a share of `hp_max` per tick
  (sun 5 %, lava 20 %, fire 10 %, water 10 %, suffocation 5 %), fall damage
  `ceil(hp_max × (d − 6) / 20)`; elite/rare half, boss tier and kings
  immune (amount 0: no subtraction, no particles, no death check).
  `node_damage` (other `damage_per_second` nodes) and `air_damage` are
  unchanged.
- **No pause on player hits** (ruling 8, one marker in `on_punch`'s knockback
  block): `pause_timer = 0.25` is now set only when the hitter is not a
  player. The pause made `on_step` return before `do_states`, which froze the
  attack clock. Mob-vs-mob hits keep the pause; the dangerous-node escape
  (`pause_timer = 3`) and the stun tick are unchanged. Consequence: the
  `damage_groups.knockback` velocity override no longer survives a player hit
  (the next AI step overwrites the velocity without the pause), so a future
  player knockback skill displaces through `grug_mobs.displace_mob` instead.
- **Melee knockback** (ruling 7, one marker in the same block): an
  authoritative player swing (`grug_authoritative`, i.e. Strike and the swing
  skills; never casts, Charge or arrows, which carry `in_ability_punch`) calls
  `grug_mobs.melee_knockback(self, hitter, punch_interval)`. `punch_interval`
  is the swing's `full_punch_interval`, which `attempt_swing` sets to the
  weapon's interval after the attack-speed affix. The helper displaces the mob
  by `0.25 × interval` metres with `move_to` when its box fits there.
- **Separation** (ruling 5, two markers in the dogfight branch of
  `do_states()`): `grug_mobs.separation_step` runs for ground melee mobs right
  after the cadence update (acts at most once per second), and the in-reach
  contact run also stops when `grug_mobs.holds_column` reports a visible
  target's column within the hold distance (replaced in Round 78 by the stop
  gap of `grug_obstacle.melee_measure`; see "Round 78 BOSS").

At this integration point `mobs/api.lua` has **82 markers**.

## Round 29 — no spawn puff (2026-10-02)

One new marker in `mobs:add_mob()` (spawn playtest finding P1): upstream
plays a 15-particle `mobs_tnt_smoke.png` puff at every mob it places. Since
the Round 28 spawn regions every surface mob, camp member, leader and rare
is placed through `grug_mobs.add_mob` → `mobs:add_mob`, so the puff kept
popping up around a walking player. The `effect()` call is removed; the
upstream `if not ent then return end` stays. Every other mobs_redo effect
(death smoke without a death animation, environmental damage, fall damage,
breeding hearts, booms) is unchanged. At this point `mobs/api.lua` has
**84 markers**.

## Round 30 P2 — pathing, allocation, privileges and spawn ABMs (2026-10-02)

Thirty-two new markers in `mobs/api.lua` (perf review 2026-10,
`docs/research/perf-review-2026-10.md`; Round 30 plan §2 lane P2), and the
shared helper `mobs/grug_obstacle.lua` (our own file, one marker) grows:

- **A\* budget, negative path cache, give-up (#4, #13):** `smart_mobs`
  asked `grug_obstacle.no_path_gate` before a search: after a no-path result
  the same two nodes are not searched again for 1, 2, 4 s; after 3 failed
  searches against a target whose node did not change the mob gave the
  target up (`grug_mobs.give_up_target`, the leash reset; plain
  `stop_attack` without grug_mobs), and `do_states` ended that step's attack
  logic at both `smart_mobs` calls. Since Round 42 `grug_nav.lua` asks the
  gate and counts the failures itself (see "Round 42 NV1"); Round 42 CL
  removed the gate's own give-up. Flying actors (`keep_flying`: the dragons
  and whelps) only wait; a waiting mob drops its queued request. A target in
  a walkable node (slab, stair, snow dust) is aimed at from the node above
  (`grug_walkable_at`, `grug_obstacle.fit_path_ends`); a search with an end
  still walkable is not run (since Round 42 it counts as a failed search).
  The close-obstacle pass searched with searchdistance 8. Each `core.find_path` is timed into a per-step budget of
  about 3 ms (`path_budget_us`) that replaces the count of 2;
  `grug_obstacle.spare_path_budget` served the once-a-second patrol nudge
  (`grug_mobs/patrol.lua`) until Round 42 NV2; Round 42 CL removed it. `do_attack` (target change) and `stop_attack`
  forget the cache (`forget_no_path`). `mobs.grug_obstacle` publishes the
  helper.
- **Collision box field (#6):** `mob_activate`, `mobs:scale_mob` and the
  child growth write `self._grug_cbox` beside every collisionbox they set;
  `collision`, `is_at_cliff`, `is_inside`, `do_env_damage`, the breed hearts,
  the shot origin, the fall damage and `get_nodes` read it (so did
  `smart_mobs` and the sidestep check until Round 42 NV1) (`mob_cbox`) instead of a `get_properties()` table
  (2.8 KB of garbage per call). `clean_staticdata` never saves it.
  `grug_obstacle.object_cbox` reads a mob's field or a player's box once per
  server step (the target LOS, `grug_mobs/separation.lua`).
- **Privilege cache (#17):** `mobs.has_priv(name, priv)` caches
  `check_player_privs` per player and privilege; the grant and revoke
  callbacks (behind `/grant`, `/revoke` and `core.set_player_privs`) and
  leaving drop a player's answers. `mobs.is_creative` and
  `is_peaceful_player` use it; `on_punch` asks `is_creative` only for a
  player hitter. Since Round 81 the cache is grug_core's (see "Round 81
  HOT").
- **`general_attack` eye height:** the mob's eye is a copy at its position
  + 1; upstream aliased the position (`sp = s`) and raised it once per
  candidate.
- **Spawn rows (#11):** `spawn_specific` hands each row's ABM spec to
  `mobs.register_spawn_abm(spec, name)` (default: `core.register_abm`);
  `grug_mobs/spawn_abms.lua` replaces it to retire surface rows no zone
  keeps and merge the rest into one ABM per node set.
- `mobs:boom` uses `core.is_protected` (the last `minetest.*` call, sweep 5).

At this point `mobs/api.lua` has **116 markers**.

## Round 34 F1 — mobs in water (2026-10-04)

Four new markers in `mobs/api.lua` (round34-plan.md §2.3 ruling 1: every mob
that does not fly can swim; mobs do not roam into water, but in combat they
follow their target into water and cross it). The shared support probe
(`has_safe_support`, used by the quarter-second cliff probe `is_at_cliff` and
the close-obstacle sidestep) treated every liquid as unsafe, so a mob whose
target stood across a stream stopped at the edge for good.

- A new local `grug_may_wade(self)` before the probe: a mob that floats and
  is neither a flier (`fly`, the swimmers included) nor a self-flying dragon
  or whelp (`keep_flying`) may wade in the attack state, in `runaway` and
  during grug_mobs' evade run home (`temp.grug_evading`), and whenever its
  feet or body are already in a liquid, so a mob in a lake can always move
  on to land.
- The liquid branch of `has_safe_support` (the vegetation correction's
  former "water is unsafe" lines) now answers support only when that rule
  allows it and the liquid hurts nobody: lava and any liquid with
  `damage_per_second` stay a boundary even for an immune mob; a liquid that
  hurts this mob is refused earlier by `is_node_dangerous` as before. The
  rule is asked only when the probe meets a liquid, so dry ground costs
  nothing extra.
- `falling()`'s float branch (two markers: the helper `grug_bank_ahead` with
  `GRUG_CLIMB_RISE` before it, and the call): a floating mob bobs with its
  feet about a quarter node under the surface, too low for a stepheight of
  1-1.1 to carry it onto a bank one node above the water, so it swam in and
  never out. Facing such a bank (walkable at the next level, free above it)
  it rises at 3 instead of 0.45 nodes/s; the hop lifts its feet over the
  surface and the next push forward steps it up. A flush bank needs no hop,
  a two-node wall stays a wall. Two node reads per step, only while the mob
  floats in a liquid.

Ambient stand/walk on land is unchanged. The way back to land lives in the
wrapper (`grug_mobs/aggro.lua` `shore_check`, in the 1 Hz leash tick): an
idle floating mob in water swims toward its home. `floats` is `true` in every
definition (the Shore Crab's `0` and the Lava Flan's `1`, which Lua already
read as true, are written as booleans). Fixture `tools/r34_f1/portable_test.lua`,
engine probe `tools/r34_f1/engine.sh`. At this point `mobs/api.lua` has
**120 markers**.

## Round 34 S1b — combat and creature sounds (2026-10-04)

Two new markers in `mobs/api.lua` (round34-plan.md §4.3), both one call-out
into grug code:

- `mob_class:mob_sound()`: a sound name that is a `grug_sounds` event (the
  family voices `grug_mobs/voices.lua` installs as the `sounds` table) plays
  through `grug_sounds.play` on the mob, so its spec carries gain, pitch
  spread, distance and a per-mob interval. Every other sound (vanilla file
  names, the rift spawn's fuse) keeps the vanilla path. The vanilla path also
  wrote the random pitch into a shared spec table on every call; event names
  are strings, so that drift never applies to them.
- `on_punch()` hit feedback: a player's hit on a grug_mobs mob plays the
  event of the equipped melee weapon's kind (`grug_core.melee_hit_sound`:
  blade, blunt, the fist's `mobs_punch`); an ability punch
  (`grug_core.in_ability_punch`) plays no hit sound here, because the ability
  plays its own cue at the cast or its projectile. Other hitters keep the
  wielded tool's `sound.use` or `mobs_punch`.

Fixture `tools/r34_s1b/portable_test.lua`. At this point `mobs/api.lua` has
**122 markers**.

## Round 37 MB — mob behaviour (2026-10-05)

Ten new markers in `mobs/api.lua` (round37-plan.md §2.1.1, §2.1.4, §4.2;
audit findings MOB-01, -02, -04, -05, -07, -16):

- `on_punch()` retaliation tail (MOB-01): a player's hit on a grug_mobs mob
  that already fights (`self.attack` set, state `"attack"`) no longer resets
  the state and calls `do_attack(hitter)`; the target changes only through
  grug_core's `check_switch`, which the accepted-hit hook ran just before
  (120 % hysteresis, taunt lock). A targetless mob still takes its first
  attacker, a mob or NPC hitter still draws retaliation, and the group alert
  is unchanged.
- `set_animation()` (MOB-04, two markers): a punch clip records when it
  ends (`temp.grug_punch_until`, from its frames and speed), and an unforced
  `"stand"`, `"walk"` or `"run"` waits until then. The 2026-09-16 contact run
  wrote one of them every step and cut the swing after one server step.
- A local `grug_winding_up(self)` (MOB-07): an elite or rare in the attack
  state while grug_mobs' telegraph counts `temp.grug_tg_left`. `set_yaw()`
  makes no turn then (the cone points where the target stood when the
  wind-up began), and `do_states()`' dogfight swing and shoot branch skip
  their attack (two markers). `grug_mobs/telegraph.lua` resets
  `punch_timer` when the cone resolves.
- `follow_flop()` (MOB-02): a nil or empty `follow` no longer opens the
  once-a-second player scan; only a follow item or an owner's `"follow"`
  order does. No definition sets `follow`.
- `mob_staticdata()` (MOB-05): `attack = nil`, `following = nil` and
  `state = "stand"` go into the saved copy instead of the live mob; the
  engine also asks for staticdata right after `add_entity` and when an
  active mob moved three mapblocks, which dropped a chase. `remove_ok` stays
  the one write to `self`.
- `pathfinding_enable` (MOB-16): `get_bool("mob_pathfinding_enable", true)`
  instead of `get_bool(...) or true`, which ignored `false`.

Fixture `tools/r37_mb/portable_test.lua`. At this point `mobs/api.lua` has
**132 markers**.

## Round 37 MP — mob persistence (2026-10-05)

Seven new markers in `mobs/api.lua` (round37-plan.md §2.1.6, §4.3; audit
findings MOB-03, MOB-06, and one review fix):

- A local `grug_authored(self, tmp)` (MOB-03): every NPC and every mob
  marked `_grug_authored` (by its definition, published on the prototype by
  `grug_mobs.register_mob`, or in the staticdata being activated).
  `mob_activate()` (one marker) no longer removes such an actor at
  `mob_active_limit` and does not count it; upstream removed any untamed
  reactivating mob with its static data, so a dragon lost that way never
  returned and settlement sockets churned. `mobs:add_mob()` (two markers)
  places a def with `_grug_authored` at the limit too, hands the mark in as
  `add_entity` staticdata, and no longer indexes the nil `add_entity`
  returns for an object its activation removed.
- `grug_shutting_down` (MOB-06, two markers: the flag with its
  `core.register_on_shutdown`, and its test in `mob_staticdata()`): the
  unload despawn decision is skipped during a shutdown. The engine runs the
  shutdown callbacks, kicks the players and only then saves every object
  (`server.cpp` `~Server`), so the decision found no player and culled every
  eligible mob activated after the player joined.

- `general_attack()`'s mob branch (review fix, one marker): a mob with a
  `_grug_faction` never acquires a mob of the same faction. grug_mobs'
  do_custom drops such a target again, so a Throng guard and the Undead
  King's raiders (which carry his faction) re-acquired each other every pass.
- `mobs:add_mob()` also hands `def._grug_staticdata` (a named rare's id, key
  and generation) into the first staticdata, under the add_mob marker above.

Fixture `tools/r37_mp/portable_test.lua`, restart test `tools/r37_mp/engine.sh`.
At this point `mobs/api.lua` has **139 markers**.

## Round 41 MOB — leaders hold their seat (2026-10-07)

One new marker in `mobs/api.lua` (round41-plan.md §2 ruling 2, §4.1):

- `do_states()` stand branch: a mob with `_grug_no_wander` never starts a
  random walk. `grug_mobs/bosses.lua` publishes the field on the kings' and
  the Generals' registered prototypes (mobs_redo copies a field whitelist);
  their own tick walks them back to their seat (`start_post_tick`).
  `walk_chance = 0` would not do: `do_jump()` reads it as "a jumping mob"
  and would hop the leader through every fight.

Fixture `tools/r41_mob/portable_test.lua`. `mobs/api.lua` now has
**136 markers**.

## Round 42 NV1 — navigation (2026-10-08)

Combat navigation moves into our own file `mobs/grug_nav.lua` (one marker,
round42-plan.md rulings 1–9 and 17–20, `combat_stats.md` §4 "Navigation"):
the stuck detector, the candidate fan, the bounded local search, the head
room and width checks, smoothing, the walkable-line test and the follower,
plus `nav.fixed_step` for the fixed walks of the later lanes. It replaces,
in place (ruling 17):

- in `api.lua`: `smart_mobs()` with mobs_redo's stuck timer, `apply_path()`
  with its dig-and-build branch, `path_height_blocked()`, `can_dig_drop()`,
  `grug_walkable_at()` and the `self.path` table (about 350 lines); the
  blocked-LOS trigger, the path following and abandon exits, the sidestep and
  the walk-speed crawl of a wedged mob in `do_states()`'s attack branch; the
  reads of `mob_pathfinding_stuck_timeout`, `_stuck_path_timeout` and
  `_searchdistance` (the settings stay in `minetest.conf` until the round's
  cleanup lane);
- in `grug_obstacle.lua`: the 1 s blocked-LOS delay, the 0.5 s sidestep, the
  0.25 s exhausted-path backoff, `keep_path` and `close_searchdistance`.

New or changed markers in `api.lua`: the loader and the globalstep start
`grug_nav` beside `grug_obstacle`; `do_attack()` and `stop_attack()` forget
the navigation state; `set_velocity()` shares its liquid slowdown
(`grug_liquid_speed`) with the detector; `is_node_dangerous` is handed to the
navigation's cell test; the dogfight branch of `do_states()` steps
`grug_nav.combat_step` (give-up through `grug_mobs.give_up_target`), decides
the chase speed before the cliff guard and reports the commanded speed;
`mobs:scale_mob()`, `mob_activate()` and the child growth set a mob taller
than two nodes a 1.95 physics box (`grug_obstacle.physics_box`, ruling 20;
the saved `base_colbox` and the selection box keep the full size; fliers
keep theirs). `mobs.grug_nav` publishes the module.

Fixture `tools/r42_nv1/portable_test.lua`. `mobs/api.lua` now has
**125 markers**, `grug_obstacle.lua` 2, `grug_nav.lua` 1.

## Round 42 NV2 — fixed walks (2026-10-08)

`mobs/grug_nav.lua` (no new marker): `nav.fixed_step` takes optional search
options (`close`, the candidate `rings` and height `band`; `nav.stand_y` a
band) for the evade's local point (round42-plan.md ruling 10). Its callers
are ours: `grug_mobs/patrol.lua` `walk_fixed` (patrols, named rares, posts,
seats, the evade, the rift boss) and the royal follow (`bosses.lua`, also
`combat_step` for a fighting leader). Fixture `tools/r42_nv2/portable_test.lua`.

## Round 42 NV3 — settlement routes (2026-10-08)

`mobs/grug_nav.lua` (no new marker): `nav.claim_search(temp)` hands a caller
outside the follower one search slot — the global count cap, then the
per-step budget queue keyed by `temp`, as the follower's own attempt takes
them. Its one caller is ours: the settlement route cache
(`grug_mobs/routes.lua`), which builds each leg one `nav.search` at a time.
Fixture `tools/r42_nv3/portable_test.lua`.

## Round 42 ST — no random stops on routes, the fence stop for blocking nodes (2026-10-08)

Two new markers in `mobs/api.lua` (round42-plan.md §2 ruling 25):

- `do_states()` walk state: the random stop (`stand_chance`) does not apply
  while `grug_nav.steered(self)` holds, i.e. within `STEER_HOLD` (1.5 s) of
  one of our nudges (`grug_mobs.walk_toward`, which marks the mob with
  `grug_nav.steer`; every walk of ours goes through it: routes, fixed walks,
  the villagers' amble, posts, the evade, the roam cap and wander leash).
  Free wandering keeps the stop; the stops at a fence and at a cliff stay.
- `get_nodes()`: `facing_fence` is the name match on "fence", "gate" or
  "wall" **and** a walkable node in front (upstream: the name alone), so a
  wall torch or a wall sign no longer stops a walker, turns it in
  `do_jump()` or keeps the stand state from walking; real fences, walls and
  fence gates (open or closed, both walkable) still do. It is a boolean now.

`mobs/grug_nav.lua` (no new marker): `nav.steer`, `nav.steered` and
`STEER_HOLD` on its server-step clock. Fixture
`tools/r42_st/portable_test.lua`. `mobs/api.lua` now has **127 markers**.

## Round 42 CL — cleanup after the navigation lanes (2026-10-08)

What the navigation left unread goes (round42-plan.md §4.6; no behaviour
change):

- `settingtypes.txt` and `api.txt` no longer list
  `mob_pathfinding_stuck_timeout`, `_stuck_path_timeout` and
  `_searchdistance` (unread since NV1; the game's `minetest.conf` no longer
  sets them); `api.txt`'s `pathfinding` level 2 (build/break) went with
  `apply_path()`.
- `api.lua`: the unused local `table_remove` (its one reader was
  `smart_mobs()`), one new marker.
- `grug_obstacle.lua` (no new marker): `spare_path_budget()` (no caller since
  NV2), and `no_path_gate()`'s own give-up with `give_up_after` and the
  `no_give_up` argument (its one caller, `grug_nav.lua`, always passed it;
  the gate answers "search" or "wait", its waits are unchanged).

`mobs/api.lua` now has **128 markers**.

## Round 49 NAV2 — path repair, padding steps, ranged ground mobs (2026-10-15)

The user's decisions on the Round 49 NAV diagnosis (round49-gameplay-draft.md
ruling 7; they change round42-plan.md ruling 19's "no extra mechanism" and
ruling 18's padding 6):

- `mobs/grug_nav.lua` (our file, no new marker): `nav.check_path` repairs a
  waypoint that lacks the head room or the width: one of the 8 cells round
  it, on its level or one up or down, where the body fits on ground, one
  step from the previous waypoint and near the next (a step, or two nodes a
  straight walk covers), or the waypoint is left out when its neighbours are
  one step apart (the shortest way wins; a diagonal step needs a free
  corner); none of these rejects the path as before. No extra search; it returns the repaired count as a second value
  (event `repaired`). A stuck episode's searches pad 6, 12, then 16
  (`PADDING_STEPS`; `nst.searches`, reset with the episode's progress);
  `nav.PADDING` (6) stays the route cache's.
- `mobs/api.lua`, three new markers in `do_states()`'s attack state: a
  ground `dogshoot` mob in its ranged phase (`dogshoot_switch` 1) that cannot
  see its target takes the dogfight branch (walk, stuck detector, search)
  instead of the shoot branch, so it never shoots without sight; `can_nav`
  admits ground `dogshoot` mobs with a `dogshoot_switch` and `pathfinding`
  (one without a switch, the ranged kings, keeps upstream's branches); the
  shoot branch calls `grug_nav.combat_step` with
  `striking` true (seeing and shooting ends the stuck episode like a
  strike) and commands 0. Fliers keep upstream's switch. This reverses the
  WP6-T10 patch (d) rule kept by Round 42 NV1 (no search for a `dogshoot`
  mob).

Fixture `tools/r42_nv1/portable_test.lua` sections R, E and S.
`mobs/api.lua` now has **131 markers**.

## Round 51 FM — one height in water (2026-10-19)

The user's GUI feedback on Round 51 (round51-followup-plan.md §1 item 3,
§2 "FM"): tortoises and frogs at the surface kept rising out of the water
and diving back. Cause: `falling()`'s float branch pushed a floating mob up
at 0.45 nodes/s while `standing_in` (the node at feet + 0.25, refreshed by
the quarter-second `get_nodes`) was a liquid, and handed it to full gravity
once that point left the water, so it overshot and fell back about twice a
second; measured in the engine, idle in a 6-deep pool, the feet swung 0.37 to
0.51 nodes with 35 to 37 breaches of the surface in 30 s (tortoise, frog,
crocodile, Shore Crab).

Only amphibians hold (the user, 2026-10-19: a mob that water hurts may
still jump to survive): `_grug_amphibian` on the grug_mobs definition, which
`grug_mobs.register_mob` puts on the registered prototype (sub-types inherit
it through the copied base definition) and which requires `water_damage` 0;
set for the tortoise, the frog, the crocodile, the Shore Crab and the Reef
Lurker. Every other floating mob runs the old float unchanged.

Two new markers in `mobs/api.lua`, both in the float branch's block:

- the helper `grug_float_hold` (with `grug_water_at` and its four
  constants) before `falling()`: in WATER (a node of group `water`), the
  vertical speed that holds the feet `GRUG_FLOAT_DEPTH` (0.5) under the
  surface, proportional to the distance (gain 4, at most 0.6 up and 1.2
  down), 0.6 up when the mob is more than a node deep, nil when the point is
  in no water (lava and other liquids, or a mob above the surface until
  `get_nodes` catches up);
- the call in `falling()`: facing a one-node bank the Round 34 climb hop
  still wins; otherwise, for an amphibian, the hold sets the vertical speed with no gravity
  (acceleration 0); without a hold the old float runs unchanged.

At the held height `standing_in` stays water, so the bob is gone (the same
probe: a range of 0.07 to 0.09 nodes, no breach); the mob still swims at
half its land speed (the liquid slowdown, now steady instead of flickering).
Cost: two node reads per step while an amphibian floats in water, besides
the bank test's two. Fixtures `tools/r51_mobs/portable_test.lua` part H and
`tools/r34_f1/portable_test.lua` part D; engine probe
`tools/r51_mobs/probe.sh`. `mobs/api.lua` now has **133 markers**.

## Round 56 MOBAI — shot range, aggro by level, the hit alert (2026-10-22)

The user's rulings 1–3 and D1, D2 of round56-plan.md. Seven new markers in
`mobs/api.lua`:

- `general_attack()`: a player candidate farther than
  `grug_mobs.player_aggro_radius(self, player)` (a monster far below the
  player's level; nil keeps the full view range) is skipped before the sight
  ray. Mob candidates are untouched.
- before `stop_attack()`: `grug_shot_range` (`_grug_shot_range` or
  `view_range + 4`, published as `mobs.grug_shot_range`) and
  `grug_ranged_closing`: a `shoot` mob, or a `dogshoot` mob outside its melee
  phase, whose target is beyond its shot range walks until it is 3 m inside
  it, then stands (a shot's or cast's clip keeps playing); inside its shot
  range it also stands as soon as its navigation is stuck or a search failed
  (`temp.grug_nav`'s `want`/`fails`), so a blocked archer shoots instead of
  giving the target up; state in `temp.grug_closing`, cleared by the melee
  phase and by `stop_attack()` (the sixth marker).
- `do_states()` attack state: the closing decision runs before the branches,
  and a closing mob takes the dogfight branch (walk, and the navigation for
  the ground `dogshoot` mobs that have it). The seventh marker (the user's
  answer of 2026-10-22): the Round 49 no-sight rule now covers fliers too,
  so a flier in its ranged phase that cannot see its target flies at it
  (no search) instead of shooting arrows the lock refuses.
- `on_punch()` group alert: the scan is centred on the hit mob instead of the
  hitter, and every mob it alerts is handed to `grug_mobs.mark_alerted`, so
  it does not call its own camp in turn.
- `register_mob()`: the definition's `_grug_shot_range` is copied onto the
  entity.

Outside the vendored mod: `grug_core.actor_projectile_lock` measures range
and sight from the shooter's position with the sight check's lifts,
`grug_mobs.stamp_arrow_damage` passes the shot range. Fixture
`tools/r56_mobai/portable_test.lua` (and `tools/r42_nv1` S2). `mobs/api.lua` now has **140 markers**.

## Server-side node formspecs (2026-09-28)

A formspec stored in node metadata (key `formspec`) is opened by the client
itself the moment RMB is pressed (luanti `src/client/game.cpp`,
`Game::nodePlacement`, "formspec in meta"), before the server can decide. Held
RMB with food must eat even when pointing at an interactive node, so no
vendored node stores its UI in metadata any more; each opens the same UI from
`on_rightclick` through `core.show_formspec`. Reapply after an upstream update:

- `default/node_formspec.lua` (new file, loaded from `default/init.lua` right
  after `functions.lua`; one marker each): `default.node_formspec` keeps one
  session per player (node position, accepted node names, builder), validates
  every submission of the shared form `default:node_formspec` (player within
  10 nodes, node unchanged) and routes it to the node's own
  `on_receive_fields`; `refresh(pos)` re-shows a changed formspec to open
  viewers and closes stale ones; sessions end on quit, on any other form's
  fields and on leave. `core.show_formspec` is wrapped transparently: showing
  any other form ends the session (a later refresh must not pop a node form
  over someone else's); a close (builtin `close_formspec` shows `""`) ends it
  only for `""` or this form, as the engine does. List locations are `nodemeta:<x>,<y>,<z>`.
- `default/nodes.lua`: the bookshelf builds its formspec (lists, listring,
  empty-slot overlay) per position, opens it from `on_rightclick` and
  refreshes open viewers from `update_bookshelf`; bookshelf, signs, both
  furnace nodes and the vessels shelf call `refresh` from `after_destruct`, so
  digging or replacing the node closes open forms; wall signs open
  `field[text;;<escaped stored text>]` from `on_rightclick` instead of the
  meta-only `${text}` substitution (the `grug_materials` Iron Sign copy
  inherits both). `on_receive_fields` is unchanged.
- `default/furnace.lua`: `default.get_furnace_active_formspec` and
  `get_furnace_inactive_formspec` take an optional trailing `pos` (nodemeta
  lists; `context` without it); the timer records `fuel_percent` /
  `item_percent` meta ints instead of a meta formspec and refreshes open
  viewers every tick; both furnace nodes gain `on_rightclick`. At runtime
  `grug_jobs/workspaces.lua` still overrides the furnace's construct,
  rightclick and timer with its own workspace UI, so this path matters only
  without that override.
- `vessels/init.lua`: the same conversion as the bookshelf (one marker).
- `mobs/spawner.lua` (two markers): its own session table and form
  `mobs:spawner_settings`, opened from `on_rightclick` (the upstream
  `on_right_click` was a misspelled no-op and is gone) with the stored command
  filled in explicitly instead of `${command}`; submissions are validated
  (within 10 nodes, still a spawner) before the unchanged
  `on_receive_fields`, which keeps its protection check.

No migration: fresh worlds never carry a stored meta formspec.

## Round 37 IX — authored ground and the open form (2026-10-05)

- `default/functions.lua` (three markers, X-02): the "Grass spread" ABM (after
  its light check) and the "Moss growth" ABM return without a change where
  `grug_core.ground_growth_allowed(pos)` is false: the territory rule
  (`natural_ground_alterable`: towns, capitals, landmarks, the open sea) or a
  road, bridge, village, camp, fortress, war camp or POI core
  (`grug_core.world_feature_at`). Authored dirt patches, furrows and cobble
  roads keep their look; outside, both ABMs run as upstream. "Grass covered"
  is unchanged. Reapply after an upstream update.
- `default/node_formspec.lua` (its whole-file marker): the `core.show_formspec`
  wrapper also records the form the server last showed each player, cleared
  by a close of that form (or of any form) and by that form's "quit" fields;
  `default.node_formspec.shown_form(name)` returns it. A re-show on a timer
  (`grug_jobs/workspaces.lua`, PLY-03) asks it first, so a station form never
  pops back over the recipe book or any other form.

## Round 48 FARM — plants and light (2026-10-14)

[plant-growth-plan.md](docs/planning/plant-growth-plan.md) §3.1–§3.7.
Reapply after an upstream update:

- `default/functions.lua` (one marker over the papyrus and cactus block):
  `default.PLANT_LIGHT` (8) and `default.plant_lit(pos)` (`get_node_light`
  as at noon, the larger of daylight and artificial light; the farm crops in
  `grug_farming` use it too); `default.cactus_ground(name)` (`group:sand` or
  `grug_nodes:mesa_clay`); `grow_papyrus` accepts any `group:soil` or
  `group:sand` ground (upstream: six dirt nodes) and both growers test plant
  light 8 instead of light 13 and, last, the terrain guard
  `grug_core.world_alterable` at the new piece; the ABMs' `neighbors` follow
  (cactus: sand and mesa clay; papyrus: soil and sand). The `param2 >= 4`
  guard, the height cap 4, the water radius 3 and the ABM rates are upstream.
- `default/trees.lua` (one marker): `default.can_grow` tests natural light 13
  as at noon (`get_natural_light(pos, 0.5)`) instead of any light 13 now:
  torches never grow a sapling, glass lets the sun through, and a sapling no
  longer waits for the morning.
- `default/nodes.lua` (two markers): `default:cactus` digs up like papyrus
  (`after_dig_node` → `default.dig_up`); the large cactus seedling's timer
  takes the cactus ground and plant light.

## Round 67 CRAFT — bush stems drop a plank (2026-10-30)

Round 67 ruling 12: the stem-to-plank recipes are gone, so a dug bush stem
gives the plank itself.

- `default/nodes.lua` (three markers): `default:bush_stem`,
  `default:acacia_bush_stem` and `default:pine_bush_stem` get `drop` one
  plank of their wood (`default:wood`, `default:acacia_wood`,
  `default:pine_wood`). The nodes stay registered (mapgen, town hedges and
  held stems keep working); their fuel rows are unchanged.

## Round 45 PT5 — the shift-click inbox (2026-10-09)

A listring sends a shift-click into exactly one list, and a full `main`
refuses it before any Lua callback runs. `grug_inventory/inbox.lua` adds a
one-slot player list `grug_inbox` that no page draws; its allow callback
accepts what fits in the give order (main[9..], the bags, the hotbar) and its
on callback hands the items out through `grug_inventory.give`. Each vendored
page with another inventory rings that inventory's lists to it, one marker
per builder. Reapply after an upstream update:

- `default/chests.lua` (`default.chest.get_chest_formspec`),
  `default/furnace.lua` (both builders; `dst`, `src` and `fuel` each),
  `default/nodes.lua` (the bookshelf), `vessels/init.lua` (the shelf):
  `listring[current_player;grug_inbox]` between each node list's listring and
  the `listring[current_player;main]` after it, so the ring reads
  [node list, inbox, main] and `main` still shift-clicks into the node list.
- `creative/inventory.lua` (`creative.register_tab`'s page):
  `listring[current_player;grug_inbox]` after the creative list's listring;
  the infinite source keeps its stack (the engine resets it after the move).
  A second marker removes the empty `listring[]` after the trash list: it
  rings the last two lists drawn, which in this game's frame (the inventory
  view comes first) are the hotbar and the trash, so shift-click from `main`
  deleted the stack. `main` now rings to the creative list, which refuses a
  put; the trash works by drag.

## 0.49.1 VIEW — the combined bag in every station form (2026-10-16)

The node forms show the player's whole combined bag through
`grug_inventory.station_formspec` (`grug_inventory/ui.lua`, the "station"
view: `main[9..]` and the bags in one scroll area three rows high, the hotbar
below it; the form header `formspec_version[6]` and its size; the bag
rings), built per viewer. One marker per builder; reapply after an upstream
update:

- `default/furnace.lua` (both builders, through one shared local builder),
  `default/chests.lua` (`default.chest.get_chest_formspec(pos, player)`, its
  three callers pass the clicker), `default/nodes.lua` (the bookshelf),
  `vessels/init.lua` (the shelf): the node's lists in a labelled box at the
  top (`grug_inventory.station_box`) in real coordinates on the view's
  columns, no `main` lists and no `default.get_hotbar_bg`; the inbox rings
  of Round 45 PT5 stay. The furnace builders take `player` and the session
  `context` after `pos`; the shelves' empty-slot pictures follow the slot
  positions. Round 66 (lane UI): the four `station_box` calls pass
  `grug_core.ui.text_growth(player)`, so the box label grows with the form
  text on a grown viewport ceiling (one more marker at each call).
- `default/node_formspec.lua` (its whole-file marker): each session has a
  `context` table, passed to the builder as `build(pos, player, context)`;
  a submission's bag-view scroll value is kept in it through
  `grug_inventory.keep_scroll`, and a pure scrollbar event ends there, so a
  `refresh` re-show keeps the scroll position.

### Atlas polish follow-up (2026-10-26)

The same builders keep their list IDs and ghost images, but use an unframed
station heading and aligned eight-column grids. The optional fifth
`station_formspec` argument limits visible player rows: four for chests, six
for bookshelves/vessels shelves and five for furnaces; remaining bag rows scroll.
The plain furnace places input in column 1, fuel in 4, its animated arrow
across 5–6 and the existing four outputs in columns 7–8. Animation timing,
refresh suppression and inventory callbacks are unchanged.

`default/craftitems.lua` uses a wider book frame and the shared slate backing
for title/content inputs; read/write/save/page fields and item metadata stay
unchanged. The existing `GRUG PATCH` book presentation block owns this change.
Sign, mob-spawner and mob-texture editor inputs use the same backing helper;
their existing presentation seams pass the player for large-screen fitting.
Field IDs, save gates and runtime theme lookup are retained.

## 0.49.1 ANIM — the furnace's fire and arrow animated (2026-10-16)

The furnace form draws its fire and arrow through
`grug_inventory.furnace_progress` (`grug_inventory/furnace_progress.lua`):
`animated_image[]` elements over the fuel's burn time and the item's cooking
time, frame strips generated by `tools/r491_anim/gen_furnace_strips.py`.
Three markers in `default/furnace.lua`, one note in `node_formspec.lua`'s
whole-file marker; reapply after an upstream update:

- `default/furnace.lua`: the shared local builder takes a `view` (the fuel's
  seconds left and in all, burning, the item's seconds done and needed,
  cooking) instead of two texture strings; the two public builders keep
  their signatures and draw a still picture at their percentages. The
  node's own builder reads the timer's meta floats (`fuel_totaltime`,
  `fuel_time`, `src_time`) and the cooking time of `src`, holds both
  pictures still while a finished item waits for room in `dst` (the timer
  burns nothing then), and returns as a second result whether only the
  animation moved since the viewer's last build. The node timer is
  unchanged; it still writes `fuel_percent` and `item_percent`, which no
  form reads any more.
- `default/node_formspec.lua`: `refresh` re-shows a viewer only when the
  builder's second result is not true and the formspec differs.

## Round 50 HOTBAR — the hotbar switch in the node forms (2026-10-16)

The station view draws the A/B buttons of the two hotbar layouts
(`grug_inventory/ui.lua` `hotbar_switch`, `grug_inventory/hotbars.lua`); a
switch re-shows the form it was made in at its scroll position. Four
markers in `default/chests.lua`, one note in `node_formspec.lua`'s
whole-file marker; reapply after an upstream update:

- `default/chests.lua`: `default.chest.get_chest_formspec(pos, player,
  context)` passes an optional view context on; both `on_rightclick`s
  (the chest and the locked chest) keep one per open chest in
  `default.chest.open_chests[name].context`; the `default:chest` field
  handler keeps every event's scroll value there and, after a switch
  (`grug_inventory.hotbar_switch_fields`), shows the chest form again. The
  quit path is unchanged.
- `default/node_formspec.lua`: after `keep_scroll`, a switch re-shows the
  session's form (`build(pos, player, context)`).

## Round 67 CONTAINERS — tiers, labels, sort and upgrade (2026-10-30)

Chests, locked chests, bookshelves and vessels shelves come in three tiers
on the same models (round67-plan.md rulings 27-33): Wooden (32 slots),
Steel-Reinforced (64) and Abyssal (96). Reapply after an upstream update:

- `default/containers.lua` (new file, loaded from `default/init.lua` right
  after `node_formspec.lua`; one whole-file marker, one in `init.lua`):
  `default.containers` holds the tiers (`TIERS`: suffix, slots, the bar an
  upgrade costs), the node registry (`register`, `info`, `tier_name`), the
  rights (Sort: whoever may use the chest, `grug_core.interaction_guarded`;
  label and Upgrade: `core.is_protected`; a locked chest: its owner only),
  the label (node meta `grug_label`, at most 40 characters, the first line
  of the hover text, `update_infotext`), the upgrade (8 bars from the
  carried lists, `swap_node` to the next tier, an open chest to its
  `_open`, the list grown with `set_size`), `ensure_size` (a list grows to
  its tier's size, never shrinks: the 16-slot shelves of before become 32
  when opened) and the form (`form`: the box, its label growing with the
  form text as since Round 66, the list through
  `grug_inventory.station_list`, four rows with a scrollbar beyond, the
  rings, the action row; `receive`: its fields).
- `default/chests.lua` (five markers): `get_chest_formspec` builds through
  `default.containers.form`; the `default:chest` field handler passes the
  action row's fields to `default.containers.receive` after the scroll and
  hotbar handling; `default.chest.retarget(pos, name)` rewrites every
  viewer's remembered node (`open_chests[*].swap`) after an upgrade and
  re-shows their forms; `register_chest` registers the chest and its
  `_open` variant as a tier (`d._grug_container = {base, tier}`), sizes the
  list by the tier and writes the hover text through `update_infotext`; the
  chest and the locked chest are registered once per tier with the tier's
  textures (`default_chest_<tier>_*.png`).
- `default/nodes.lua` (one marker, the bookshelf) and `vessels/init.lua`
  (one marker, the shelf): one registration per tier (`default:bookshelf`,
  `_steel`, `_abyssal`; `vessels:shelf` likewise) with the tier's slots,
  front and side textures, the form through `default.containers.form`,
  `on_receive_fields` to `default.containers.receive` (Upgrade only),
  `ensure_size` on right-click, the slot counts over the whole list and the
  hover text with the tier's name. Each tier blasts into its own item.
- `default/node_formspec.lua` (its whole-file marker): `retarget(pos, name)`
  keeps the open sessions at `pos` valid for the upgraded node.
- Textures: `default_chest_{steel,abyssal}_{top,side,front,lock,inside}.png`,
  `default_bookshelf_{steel,abyssal}.png`, `default_shelf_{steel,abyssal}_side.png`
  and `vessels/textures/vessels_shelf_{steel,abyssal}.png` are the art
  lane's picked originals (`tools/r67_art`, CC0-1.0), recorded in each
  mod's new `LICENSE-media.md` (the vendored media keep `README.txt` and
  `license.txt`).

## Round 68 TEXT — chest labels on the front (2026-10-31)

The label of a chest shows on its front (round68-plan.md ruling 5) through
the new `grug_text` mod, which also writes the wall signs' text on their
boards (it overrides the two signs' form handler and registers both as
written surfaces; `nodes.lua` changed only for the follow-up below). Reapply after an upstream
update:

- `default/containers.lua` (one marker): `update_infotext` ends with
  `grug_text.refresh(pos)` when that global exists (looked up with
  `rawget` at run time, as `grug_core` is). Every path that changes a
  chest's label or tier passes there: the label save and clear
  (`receive`) and the upgrade (`refresh` of the entry). The open/close
  swap needs no call: the label sits on the part of the front that the
  lid does not move. Digging is handled by `grug_text` (it wraps the
  registered chests' `after_destruct`).
- No hover text (the user, 2026-10-31, after the round): `nodes.lua`
  `register_sign`'s field handler writes only the meta `text`, no
  `infotext` (one marker; the Iron Sign clone inherits it), and
  `containers.lua` `update_infotext` no longer puts the label above the
  chest's name (one marker). Old signs and labels lose their stored hover
  text through `grug_text`'s one-time LBM `grug_text:drop_hover_text`
  (`surfaces.lua`).
- Textures: `default_sign_wall_wood.png` and `default_sign_wall_steel.png`
  are replaced by lane ART's picked boards with a calm writing field
  (`tools/r68_art`, CC0-1.0, recorded in `default/LICENSE-media.md`; the
  wooden one from pass 3's wood set B, the user's pick); an
  upstream update must not bring the old ones back.

## Round 91.1 CHEST — one ownership question for locked chests (2026-12-17)

Locked chests in claims (round91.1-plan.md rulings 8-10; housing.md §6.3):
an account claim's members share them, a personal claim's owner takes
over a chest whose owner holds no permission there. Reapply after an
upstream update:

- `default/containers.lua` (two markers): `default.containers.locked_access(pos,
  player)` is the one ownership question of a locked chest. It asks
  `grug_housing.locked_chest_rule(pos, owner, name)` first (looked up with
  `rawget` at run time, as `grug_text` is; nil where no claim decides), on
  a takeover rewrites the meta `owner`, calls `update_infotext` and logs
  one action line, lets `protection_bypass` pass, and otherwise answers
  `default.can_interact_with_node` as before. `owner_only` (Sort, the label,
  the upgrade) asks it instead of comparing the owner field.
- `default/chests.lua` (one marker): the locked chest's `can_dig`, its three
  `allow_metadata_inventory_*` and `on_rightclick` (the `_open` variant
  copies them) ask `locked_access` instead of `can_interact_with_node`.
  `on_skeleton_key_use` is unchanged (no key item is reachable).
  `default.can_interact_with_node` itself is unchanged (the doors use it).

## Round 70 PLANTS — brown and orange coral drop themselves (2026-11-07)

Round 70 plan §2.3: these two no longer break down to Coral Skeleton, like
Cyan, Green and Pink Coral.

- `default/nodes.lua` (two markers): the `drop` of `default:coral_brown` and
  `default:coral_orange` is the node itself (upstream `default:coral_skeleton`).

## Round 72 RANGED — the ranged kings have a ranged phase (2026-11-08)

No code change in `mobs/api.lua`: the Elf, Undead and Troll kings now set
`dogshoot_switch` (`grug_mobs/bosses.lua`), so the Round 49 and Round 56
markers' paths for ground `dogshoot` mobs with a switch serve them too. The
comments of three existing markers (`grug_ranged_closing`, the dogfight
branch's condition, `can_nav`) no longer name the kings as the mobs without
one; no registered mob is left without one.

## Round 72 BOSSRESET — the boss floor reads the cell test (2026-11-08)

`mobs/grug_nav.lua` (no new marker): `nav.cell` publishes the navigation's cell
test, so the boss floor (`grug_mobs/boss_floor.lua`) holds a king's body to the
rules his walk uses. Its one caller is ours. The navigation's give-up
(`combat_step`, `grug_mobs.give_up_target`) is unchanged; for kings, Generals
and Expedition bosses it now drops nothing when their floor is ready.
Fixture `tools/r72_bossreset/portable_test.lua`.

## Round 72 GUARDNAV — the strict rule of a mob out of reach (2026-11-08)

`mobs/grug_nav.lua` (markers `GRUG PATCH (Round 72 GUARDNAV)`): round72-plan.md
§2.5. `nav.strict(self)`, installed by `grug_mobs` (`aggro.lua`
`grug_mobs.reach_reset`: guards, captains, the rift boss, rares, leaders), puts
`combat_step` under a stricter search rule while the target is within `MAX_LEG`:
a pull with no walkable straight line searches at once, the target itself at
`STRICT_PADDING` (16); a found path whose end is out of the mob's reach of the
target is a failed search (`ends_in_reach`); a path's end and a free walk no
longer clear the failures (`progress`'s `keep_fails`), only a strike does; and
`STRICT_GIVE_UP` (2) failures give the target up. With `nav.strict` unset, or
false for a mob, every rule is as before. Fixtures
`tools/r72_guardnav/portable_test.lua` and `tools/r42_nv1/portable_test.lua`.

## Round 73 HPCAP — mobs keep health above 65,535 (2026-11-10)

Five markers in `mobs/api.lua` (`GRUG PATCH (Round 73 HPCAP)`): the engine keeps
the `hp_max` property as u16, so `grug_mobs/levels.lua` writes it as at most
65535 and keeps the game's max in `self.hp_max`. `check_for_death`'s clamp, the
infotext, the spawn roll in `mob_activate` and feeding read `self.hp_max or
prop.hp_max`; `mob_activate`'s staticdata loop also keeps a saved `hp_max` on
`self`, besides writing it to the property, so a reloaded mob has its max before
its first tick. A mob that never sets `self.hp_max` reads the property as before.
Fixture `tools/r73_hpcap/portable_test.lua`.

## Round 74 NAV — the Expedition's walk grid behind the navigation (2026-11-10)

`mobs/grug_nav.lua` (markers `GRUG PATCH (Round 74 NAV)`): round74-plan.md §3.2.
`nav.grid`, installed by `grug_expeditions` (`navigation.lua`), is the Expedition
backend: `nav.body` carries the walk grid of an Expedition mob's run as
`body.grid`; `nav.line_walkable` answers from the grid for such a body, reading no
node; `nav.search` takes an optional `body` and for one on a grid searches the grid
(A*, any distance) instead of `core.find_path`, counted in `nav.counters` (plus
`grid`); `attempt` gives such a body the goal itself at any distance and skips the
engine's gates (padding, negative cache, cap, budget queue, path check), the lockout
kept; and `combat_step` tests such a mob's line to its target on its first step at a
target and every `LINE_EVERY.combat`, searching as soon as it is blocked (a mob off
every grid is marked once per target and never tested). Fix round: `fixed_step` tests a
grid body's line to its goal at each decision and searches at once when blocked, and a
grid search's lockout is `LOCKOUT.combat` (1 s) in both modes. With `nav.grid` unset, or a
mob outside an Expedition, every rule is as before. Fixtures
`tools/r74_nav/portable_test.lua` and `tools/r42_nv1/portable_test.lua`.

## Round 78 BOSS — stand-off and ranged or melee by distance (2026-11-12)

round78-plan.md ruling 6 and §3.1. `mobs/grug_obstacle.lua` (one marker
`GRUG PATCH (Round 78 BOSS)`): `edge_distance`, `edge_reach`, `melee_measure` and
the changed `should_close_contact(gap, stop, visible)` measure a ground mob's melee
edge to edge (collision radii subtracted, a height difference up to 1.1 free and
a larger one counted whole), its reach as
`reach` minus its registered radius and a player's 0.3, and the contact run's stop
at a 1 node gap (at most 60 % of that reach); a flier keeps the origin distance and
60 % of `reach`. `mobs/api.lua` (eight markers `GRUG PATCH (Round 78 BOSS)`):
`do_states` takes `melee_measure` once per attack step and its chase, contact run,
strike and navigation `striking` tests read it; `grug_dogshoot_mode` replaces the
call to upstream's `dogswitch` (left in place, no longer called): a `dogshoot` mob
with a switch melees below 4 nodes, shoots above 6 and keeps its mode between,
approaches a hidden target in melee and re-checks once a second, and shoots a
visible target whose way failed a search until it is in reach or, checked once a
second, can be walked to straight again (`mobs/grug_nav.lua` `nav.line_to_target`,
one marker); the dogfight
branch's condition keeps upstream's "in reach forces melee" only for a mob without
a switch; `separation_step` runs for every ground mob in that branch; `stop_attack`
clears the mode's runtime state. `grug_mobs/separation.lua`'s column push now goes
out to a 0.5 gap and its contact-run hold (`holds_column`) is gone. Fixtures
`tools/r78_boss`, `tools/r72_ranged`, `tools/r56_mobai`, `tools/r42_nv1` and
`tools/r28_a2_mobphys`.

## Round 81 HOT — one privilege cache, the cached player body (2026-11-17)

round81-plan.md §4 HOT (audit X4-01, C1-05). `mobs/api.lua` (one marker
`GRUG PATCH (Round 81 HOT; ...)`, replacing Round 30 P2's cache block):
`mobs.has_priv(name, priv)` returns `grug_core.has_priv(name, priv)`, the one
privilege cache (`grug_core/privs.lua`, the same grant, revoke and leave
invalidation); `is_creative` and `is_peaceful_player` keep calling it.
`player_api/api.lua` (one marker `GRUG PATCH (Round 81 HOT)` with the helper
`grug_body_changed`, called at its two writes of `eye_height` and
`collisionbox`: `set_animation` on a new animation class and `set_model`'s
fallback model): grug_core's cached eye height and collision box of the
player (`grug_core.player_body`, `combat_ray.lua`) are dropped there and
read again on the next use; looked up at call time, since player_api does
not depend on grug_core. Fixtures `tools/r81_hot` and `tools/r30_p2` (C).

## Round 81 MOBRUN — the attack state's sight ray (2026-11-17)

round81-plan.md §4 "MOBRUN", audit finding X4-04. `mobs/api.lua` (one marker
`GRUG PATCH (Round 81 MOBRUN, X4-04)`): `do_states`' attack state takes its
sight answer from `grug_obstacle.attack_sight` instead of casting
`target_visible` itself. `mobs/grug_obstacle.lua` (one marker): a server-step
counter in `begin_server_step`; `attack_sight` casts the ray at most once every
`SIGHT_STEPS` (3) server steps per mob and target and answers the steps between
from `temp.grug_sight` (a new target casts at once; a mob that explodes casts
every step, its fuse); `strike_target_visible` casts again for a ground melee
strike unless that step cast, so a strike never takes a reused answer (a
flier's strike keeps its own collision-box ray). The chase, the contact run,
the navigation, the ranged mode and the patience clock may see a new wall or
an opened gap up to two steps late. The `_grug_chase_range` comment of the
give-up patch names `publish_aggro_fields` (grug_mobs publishes the aggro
config on the prototype since this lane, MOB1-03). Fixture
`tools/r81_mobrun/portable_test.lua`. `mobs/api.lua` now has **155 markers**,
`grug_obstacle.lua` 4.

## Round 81 SPAWN — the spawn action's cheap tests first (2026-11-17)

round81-plan.md §4 "SPAWN", audit finding MOB2-01. `mobs/api.lua` (one marker
`GRUG PATCH (Round 81 SPAWN, MOB2-01)` in `spawn_specific`'s `spawn_action`):
the day toggle and the height and light of the cell above the matched node run
before `mobs:spawn_abm_check` (grug_mobs' spawn policy) and `count_mobs`, and
the 33x33x33 `mobs:mob_repellent` scan runs only while that node or an alias
of it is registered (grug_materials removes the repellent; the engine walks
the whole box even for an unknown name). Every test is a pure predicate on the
attempt, so each attempt ends as before; a refused attempt is cheaper.
Fixture `tools/r81_spawn/portable_test.lua`. `mobs/api.lua` now has
**156 markers**, `grug_obstacle.lua` 4.

## Round 81 DEAD — the fork's settingtypes.txt removed (2026-11-17)

`mods/ENTITIES/mobs/settingtypes.txt` is gone: the main menu reads a
game's `settingtypes.txt` from the game root and from global mods only
(engine `builtin/common/settings/settingtypes.lua`), so the file inside the
game was never shown, and its defaults contradicted the game's
`minetest.conf` (for example `mob_nospawn_range` 12 against 24). The game's
own `settingtypes.txt` header names the fork's keys grug_mobs reads.

## Round 84 WATER — land mobs swim at full speed (2026-11-21)

round84-plan.md §4 "WATER", rulings 3 and 4. `mobs/api.lua`, two markers
`GRUG PATCH (Round 84 WATER)`: `grug_liquid_speed` (Round 42 NV1's shared
liquid slowdown of `set_velocity` and the stuck detector) returns a mob's
speed unchanged in a node of the `water` group, times the definition's
optional `_grug_water_speed_factor`, and keeps dividing by viscosity + 1 in
every other viscous liquid (lava: 1/8); upstream slowed every mob not in its
`fly_in` medium, which halved a land mob in water. `register_mob()` copies
`_grug_water_speed_factor` onto the entity. Fixture
`tools/r84_water/portable_test.lua` (and `tools/r42_nv1` D8, rewritten).
`mobs/api.lua` now has **158 markers**, `grug_obstacle.lua` 4.

## Round 89.2 KIT — a boss skill's clip (2026-11-29)

round89.2-plan.md §3 "One skill at a time", §4 "KIT". `mobs/api.lua`, one
marker `GRUG PATCH (Round 89.2 KIT)` in `set_animation()`: while a boss's
skill plays its clip (`temp.grug_kit_clip`, set and cleared only by
`grug_mobs/boss_kit.lua` `kit_clip`, which writes the clip to the object
itself), every other call returns at once except the death clip, so neither
a hit's `"walk"`/`"injured"` nor the AI's stand, walk, run, punch or shot
writes replace it. A mob without a kit never sets the field. The kit's hold
(no swing, shot, turn or movement during a skill) needs no patch: its
wrapped `do_custom` returns false, which upstream's `on_step` already reads
as "skip the rest of the step". Fixture `tools/r892_kit/portable_test.lua`
part C. `mobs/api.lua` now has **159 markers**, `grug_obstacle.lua` 4.

## Round 89.2 FLINT — a stop gap of the body's own (2026-11-29)

round89.2-plan.md §4 "FLINT" (the review's look note). `mobs/grug_obstacle.lua`,
one marker `GRUG PATCH (Round 89.2 FLINT)` in `melee_measure()`: the contact
run's stop gap is the prototype's `_grug_stop_gap` when it has one, else the
rule as before (`STOP_GAP`, a node, at most 60 % of the edge reach). Flintback
sets 1.5 (`grug_mobs/flintback.lua`): his snout reaches about 1.1 nodes past
his square collision box, so at a node (and the run's overshoot of up to 0.4
nodes a server step) it poked into the player before him; his edge reach of
2.0 still lands every swing. Every other mob has no such field and stops as
before. Fixture `tools/r78_boss/portable_test.lua` part C (the snout short of
the player, a target walking backwards, a step). `grug_obstacle.lua` now has
**5 markers**.

## Fresh-server cleanup — 2026-09-13

The standing development mode in `AGENTS.md` removes support for earlier world
and entity formats. Reapply these local patches after an upstream update:

- **default:** delete `aliases.lua` and `legacy.lua` and their `init.lua`
  loaders; remove the old book empty-key metadata reader in `craftitems.lua`,
  chest-format upgrade LBMs in `chests.lua`, sapling ABM-to-timer LBM in
  `trees.lua`, and torch conversion LBM in `torch.lua`. Remove engine legacy
  mineral/facedir/wallmounted conversion flags in `nodes.lua`, `chests.lua`
  and `furnace.lua`. Keep current mapgen aliases, sapling growth timers and
  the normal opened-chest close-on-load behavior.
- **stairs:** remove old pine-name aliases, the upside-down placeholder
  registrations, the replacement setting and its conversion ABM.
- **player_api:** remove the obsolete wrappers around the four initialized-player
  APIs. Current join initialization and animation/appearance APIs remain.
- **creative:** remove the unused `creative.is_enabled_for` API shim.
- **mobs_redo:** delete `compatibility.lua`, its loader and registration-time
  check; remove legacy `drawtype`, old `nametag` adoption, flat texture-list
  adaptation, plural `attacks_monsters` spelling, and `alias_mob` entity conversion
  in `api.lua`. Remove the old magic-lasso alias in `crafts.lua`; its current
  admin reset tool preserves `_nametag` across reset and normal save/reload.
  Remove the corresponding `alias_mob` entry from `api.txt`. `mount.lua` retains `do_mount_action` and
  drops the obsolete arrow path and its two arguments to `mobs.fly` (no
  shipped callers). Current mob definitions use nested texture lists and
  boolean `floats`; Crocodile, Kraken and vendors are normalized accordingly.
  Same-version staticdata serialization, activation and spawning remain.

### Building-material mods — 2026-09-14

The seven mods vendored for the settlement builders (`doors`, `xpanes`,
`beds`, `wool`, `dye`, `vessels`, `walls`) came from the same pinned
`b5243f3` checkout and were cleaned to the same standing rule:

- **doors:** remove the `doors_owner` node-meta reader
  (`replace_old_owner_information`) and its four call sites, the per-door
  `:doors:replace_<name>` LBM that converted the old `<name>_b_1`/`_b_2`
  two-node door format, and the deprecated `doors.register_door()` API shim
  (including its `only_placer_can_open` translation and fallback tiledef).
  Keep open/close, the `doors.register`/`doors.register_trapdoor` API, the
  `core.is_protected` / `default.can_interact_with_node` checks, the locked
  door key hooks (kept for the same reason `default/chests.lua` keeps them)
  and the five wooden fence gates.
- **xpanes:** remove the 15 numbered old-name aliases registered per pane
  (`xpanes:<name>_1` … `_15`) and the one-shot `xpanes:gen2` LBM that
  re-derived their connection state. Keep `xpanes.register_pane`, the
  `register_on_placenode`/`register_on_dignode` updaters and pane
  connection.
- **beds:** delete `functions.lua` and `spawns.lua` and their `init.lua`
  loaders; remove `beds.on_rightclick`, `beds.can_dig`, the spawn/kick
  bookkeeping in `destruct_bed`, the `on_rotate` screwdriver hook, the two
  PilzAdam old-name aliases and the `<name>` → `<name>_bottom` alias (the
  recipe names the real node instead). Keep placement of both facedir
  halves, paired destruction, digging and the recipes.
- **wool:** remove the two jordach 16-colour aliases (`wool:dark_blue`,
  `wool:gold`).
- **walls:** remove the single-texture-string fallback in `walls.register`
  for callers written against the pre-table API.

Removed files (`beds/functions.lua`, `beds/spawns.lua`) are listed here
because they cannot retain in-file markers. Every other removal carries a
`-- GRUG PATCH` marker at its site.

Beyond the fresh-server rule these mods also drop code for dependencies
Grudgelands does not ship (`screwdriver`, `flowers`, `dungeon_loot`,
`spawn`, `player_monoids`, `pova`) and recipes whose inputs
`grug_materials/content_curation.lua` retires (`default:steel_ingot`); see
the per-mod rows below.

These deletions do not change upstream pins or licenses. Markers at the
remaining load/call/registration sites document removed code; removed files
are listed here because they cannot retain in-file markers.

The mobs_redo row's WP6-review patch **(g)** is superseded by Lane S's
distance-aware unload rule: ordinary mobs keep `static_save = true`, so
`mob_staticdata()` can protect the nearest-player radius instead of letting the
engine discard the entity before Lua runs. Its two replacement `GRUG PATCH`
sites apply a 48-node no-despawn radius, a 128-node hard radius and a linear
chance between them, then consume a terminal unload marker on activation.
Active-mob accounting now follows an idempotent per-entity lifecycle flag:
every accepted non-terminal `mob_activate` counts once after the limit check,
regardless of `dtime_s`, and shared `on_deactivate` is the sole debit boundary.
`mob_staticdata` is counter-neutral for initial stores, active resaves and
unloads. The total then was **49 markers**. The older `(g)` wording inside the compact
table row below records the replaced implementation, not the current rule.

| Path | Upstream | Vendored commit | License | Local patches |
|------|----------|-----------------|---------|---------------|
| `mods/ENTITIES/mobs` | [mobs_redo](https://codeberg.org/tenplus1/mobs_redo) | `646ba60` | MIT | `api.lua` `general_attack()`: `_grug_ignore_player` per-entity player-target veto hook (WP19 undead night truce, WP6 same-faction/factionless players — filtering during acquisition lets the mob pick the next-closest player). `api.lua` `do_states()` attack branch: soft de-aggro — walk speed instead of run speed beyond 25 m from the target (WP6, combat_stats §3; opt-out `_grug_soft_deaggro = false`; since Round 18 bound actors only — the ambient pursuit policy bypasses it, see the header). `api.lua` `item_drop()`: player-tag drop rule + profession drop hooks — one call-out to `grug_mobs._item_drop_filter` for mobs carrying `_grug_drop_rule`, all logic lives in `grug_mobs/aggro.lua` (WP6, combat_stats §3); since Round 28 Lane B2 the call-out runs before the empty-list return, so a family drop table by level band can give drops to a mob without static drops. `api.lua` `on_punch()` group alert (Round 28 Lane B2): besides the same entity name and `group_helper`, a mob of the same family answers when `grug_mobs.alert_kin` agrees (both `group_attack`). **WP6-T10 pathfinding quality pass** (four patches, all in `api.lua`): (a) `path_height_blocked()` — nil guard on `core.registered_nodes[node]`, unknown/`ignore` (unloaded blocks) now counts as blocked instead of crashing the mob's step; (b) `apply_path()`/`smart_mobs()`/`do_states()` — `self.path.stuck` is now SET, not only read and reset (upstream dead code, same in the mcl_mobs fork): true only while the mob is wedged with NO usable path, cleared when a path is found, when line of sight returns and on both path-abandon exits; (c) `smart_mobs()` — `mob_pathfinding_stuck_path_timeout` was used (upstream read the setting and never referenced it; removed in Round 42 CL): a mob already following a path gets that longer no-progress patience before the path is thrown away and re-planned, matching VoxeLibre `mcl_mobs/combat.lua:90-106`; (d) `do_states()` attack branch — `core.find_path` is no longer run for `attack_type == "dogshoot"` mobs, whose paths the consumption block right above already discards. Settings for all of this live in the game's `minetest.conf`. **WP6 review fixes** (four more `api.lua` sites): (e) `stop_attack()` + `do_attack()` + `do_states()` — `self.path.stuck` / `.following` / `.stuck_timer` are now reset on de-aggro, on a target CHANGE, and whenever the attack branch's already-computed `line_of_sight` comes back true. T10's patch (b) set the flag but every clear site it added is unreachable for a mob that is MOVING (`smart_mobs` zeroes `stuck_timer` above 0.5 m/s, so its timeout gate never opens), so one wedged moment became a permanent walk-speed crawl that also leaked across chases and target switches; (f) `do_states()` attack branch — the give-up distance is `self._grug_chase_range or self.view_range` instead of `view_range` outright (`_grug_chase_range = 45` is installed on every grug mob by `grug_mobs/aggro.lua`; vanilla mobs are untouched). Without it `dist` could never exceed the ≤ 16 m `view_range` of a ground mob, which made patch (b)'s own 25 m soft de-aggro dead code and made combat_stats §3/§4's chase model — chase persists, slows past 25 m, the 40 m/15 s leash resets — impossible (historical WP6 wording: since Round 18 that model holds for bound actors only — camps, guards, rares, bosses; free-roaming mobs follow the ambient pursuit policy and bypass the give-up distance, see the header); (g) `mob_activate()` — the `static_save = false` clear for untamed monsters now also requires `lifetimer < 20000`, the same predicate `mob_staticdata()` already used. `get_staticdata` is never called for an object with `static_save = false`, so the documented lifetimer exemption (named rares, `lifetimer = 30000`) could never be read and every rare was deleted on the first mapblock unload; (h) `path_height_blocked()` — `"ignore"` now counts as blocked too. It IS a registered node with `walkable = false` (builtin `register.lua`), so patch (a)'s nil guard let unloaded volume read as verified clearance; the comment there is corrected accordingly (unknown OR unloaded ⇒ blocked; only a removed mod's node ever caused the crash it claimed). **Historical player melee damage in `on_punch`** (first landed 2026-08-07 as weapon-cadence auto-attacks; revised 2026-08-09 by WP38, combat_stats §2 "Melee timing" — the cadence gate of 2026-08-07 and the shared per-player swing clock of 2026-08-08 are deleted, no punch is discarded and damage is proportional; the gate's old (i) is removed, and `grug_mobs.registered_cadence` is kept as the mob registry the melee flag checks): (i) ~~cadence gate at the top of `on_punch` discarding early punches via `grug_core.accept_melee_swing`~~ — removed with WP38, `accept_melee_swing` deleted from `grug_core`; (j) the player-melee path adds the attacker's Strength bonus (`grug_core.get_melee_bonus`) to the `fleshy` group before the armor scaling — vanilla's `tflp / full_punch_interval` factor (`tmp`) is kept; since Round 37 every player punch that reaches it is the authoritative full swing (`tflp == full_punch_interval`); (k) a melee crit roll after the `immune_to` loop (`grug_core.melee_crit`, ×2 since Round 33 (×1.5 before) + the ability crit particles, unfloored since WP38 — placed after that loop and not after the damage loop because `immune_to` OVERWRITES damage, so an earlier roll was discarded while its particle burst had already fired on a 0-damage hit); (l) the knockback test knocks back on the melee path when the swing actually LANDS (`subtract >= 1`); non-melee punches keep vanilla's `tflp >= punch_interval` (ability punches carry `tflp == full_punch_interval == 1.4` from `grug_core.deal_ability_damage`, so they knock back exactly as before). Ability punches (`grug_core.in_ability_punch`), mob-vs-mob, arrows and vanilla mobs_redo mobs are untouched. **Auto-attack as a skill** (2026-08-08, WP35 T3, one more site in `on_punch`, weapon-slot design E): (m) the `hitter:set_wielded_item(weapon)` write-back at the end of the wear block runs only `if wear > 0 or use_tr`. On a player that call is not a field assignment but a full inventory serialization plus packet (`SendInventory`, `src/script/lua_api/l_object.cpp:362-369`), and `weapon` is a copy whose `add_wear(0)` changed nothing — upstream re-sent the whole inventory to tell the client the item is what it already has. Ability punches carry `punch_attack_uses = 0`, so a swing ability never writes its wear through this path. Normal tool/weapon punches are unaffected (wear > 0), and the `use_tr` half keeps the write unconditional wherever toolranks is installed, because `new_afteruse` can rewrite the stack's description meta at wear 0. **The WP38 proportional tool/fist path** (the fractional remainder accumulator with its feedback/subtraction split, and WP38 review's wear per swing, `grug_fraction` and `grug_core.melee_wear_due`) was removed in Round 37 (CMB-03): native tool and fist packets return at the input seam, so it was unreachable; the feedback/subtraction pair stays as vanilla's one gate (`damage >= 1`, `floor(damage)`) for the knockback test. **WP38 native-input correction (2026-08-10, two further `on_punch` sites):** (p) an exact authoritative token lets `grug_core.prepare_native_melee` attach a full ability swing's selected replacement delta before the one crit roll; (q) after both `do_punch` and CMI accept, `finish_native_melee` settles the authoritative proc's cost, charge and post-effect (Round 37 removed the ordinary preview and commit that once shared these sites). A cancelled Mighty Blow therefore cannot consume rage/charge or apply its effect, and no recursive second punch is used. (r) the accepted-player-hit call-out runs provocation, loot tagging, threat/rage and lethal rare/XP work only after both cancellation gates, before health subtraction; a cancelled custom or CMI punch has no irreversible hit side effects. **198 `GRUG PATCH` markers** (counted 2026-11-29, Round 89.2 FLINT: 159 in `api.lua`, 20 in `grug_nav.lua`, 6 in `crafts.lua`, 5 in `grug_obstacle.lua`, 3 in `spawner.lua`, 3 in `mount.lua`, 2 in `lucky_block.lua`; update it in every round that adds or removes one. Earlier totals: 197 after Round 89.2 KIT, 2026-11-29: 159 in `api.lua`, 4 in `grug_obstacle.lua`; 196 after Round 84, 2026-11-21: 158 in `api.lua`; 194 after Round 81, 2026-11-17: 156 in `api.lua`; 155 after Round 56 MOBAI added seven in `api.lua`, 2026-10-22: 140 in `api.lua`; 148 after Round 51 FM added two in `api.lua`, 2026-10-19: 133 in `api.lua`; 146 after Round 49 NAV2 added three in `api.lua`, 2026-10-15: 131 in `api.lua`; 143 after Round 42 CL added one in `api.lua`, 2026-10-08: 128 in `api.lua`; 142 after Round 42 ST added two in `api.lua`, 2026-10-08: 127 in `api.lua`; 140 after Round 42 NV1 replaced the old stuck logic, 2026-10-08: 125 in `api.lua`, 2 in `grug_obstacle.lua`, 1 in the new `grug_nav.lua`; 149 after Round 41 MOB added one, 2026-10-07; counted 148 on 2026-10-06 after Round 37 CB removed four WP38 sites; 152 after Round 37 MP: 136 in `api.lua` now, 139 then, 3 in `mount.lua`, 5 in `crafts.lua`, 2 in `lucky_block.lua`, 2 in `spawner.lua` for the server-side settings form — see "Server-side node formspecs" — and 1 in `grug_obstacle.lua`), including Round 11 REPAIR's non-destructive exhaustion patch alongside the two authored-boss `_grug_no_far_despawn` sites (the activation/removal guard and registered-definition field), seven fresh-server cleanup sites listed above, WP13 playtest round 2's per-target non-combatant veto in `general_attack()`, the mob-pressure round's three-site attack-cadence patch (2026-09-16), round 5 R12's raw player-punch veto, Lane P's shared death/deactivation progression hooks and Lane C's 13-site close-obstacle, zero-knockback and object-collision patch (2026-09-17) and Round 28 Lane A2's eight mob-physics sites (percent environmental damage, no pause on player hits, melee knockback displacement, separation; 2026-10-01; see the sections above) and Lane B2's family group-alert site, Round 29 Lane P's removed spawn puff in `mobs:add_mob()` (see "Round 29 — no spawn puff") and Round 30 P2's 32 pathing, collision-box, privilege, eye-height and spawn-row sites (see "Round 30 P2") and Round 34 F1's four water sites (see "Round 34 F1") and Round 34 S1b's two sound sites (see "Round 34 S1b") and Round 37 MB's ten mob-behaviour sites (see "Round 37 MB") and Round 37 MP's seven persistence sites (see "Round 37 MP") and Round 41 MOB's seat site (see "Round 41 MOB") and Round 51 FM's two float sites (see "Round 51 FM") and Round 56 MOBAI's seven shot-range, aggro and alert sites (see "Round 56 MOBAI") and Round 81 MOBRUN's attack-sight site (see "Round 81 MOBRUN") and Round 81 SPAWN's spawn-action site (see "Round 81 SPAWN") and Round 84 WATER's two water-speed sites (see "Round 84 WATER") and Round 89.2 KIT's skill-clip site (see "Round 89.2 KIT"); Round 42 NV1 replaced the WP6-T10 path patches (a)–(c) and (e) (patch (d)'s rule, no search for a dogshoot mob, stayed in the new call until Round 49 NAV2 let ground dogshoot mobs search), the Round-5 close-obstacle state machine and the Round 30 P2 `smart_mobs` sites with `grug_nav.lua` (see "Round 42 NV1"). Also wrapped by `grug_mobs`, including the class-level `mob_class.on_deactivate` (tag carrier, combat-state `disengage_mob`) and `mob_class.stop_attack` (combat-state `disengage_target`, combat_stats §5) wrappers in `grug_mobs/init.lua`; `mobs:spawn_abm_check` is overridden there — a documented upstream extension hook, not a patch |
| `mods/BASE/default` | [minetest_game](https://github.com/luanti-org/minetest_game) `mods/default` | `b5243f3` | LGPL-2.1+ / media CC BY-SA | `mapgen.lua` tail: upstream biome/ore/decoration registration for biome-based mapgens is disabled. WP40 R7 owns the named-zone world through one VoxelManip transaction, registers zero Lua biomes and retains only its closed native allowlist (`wp40/r7_native.lua`: strata, nests, scatter ores and, since Round 49, two biome-less cave decorations). **WP43 wrapper contract** (additional fresh-server removals are listed above): `grug_materials/overrides.lua` copies live `groups` before marking the explicit generated-ground inventory natural, assigning the five upstream ores their harvest groups/descriptions and their `level` with its `grug_pick_level` mirror (Round 47 scale: Gold 2, Iron 1 for the Bronze pick, Coal/Copper/Tin none), making `default:stone` the T1 tier rock (no `level`, "Requires a T1 pick" tooltip) and giving every generated loose-ground node except stone `grug_loose` equal to its `crumbly` rating (Round 24 engine-native mining tiers, `items_crafting.md` §3.0.4); it strips `level` from obsidian/storage nodes. Round 26 (ruling 14): `grug_materials/tools.lua` clones the Wood/Stone/Bronze/Steel pick, axe and shovel into `grug_materials:<family>_<grade>` before these edits, unregisters the twelve `default:` tools, clears their recipes and wooden fuel rows (re-registered under the new names with the same shapes and burn times) and keeps the old names only as engine aliases (`grug_materials.TOOL_ALIASES`). The cloned Wood/Stone/Bronze/Steel picks receive T1/T1/T1/T3 tier groups and rebuilt `cracky`/`grug_resource`/`grug_pick_level` capabilities with `maxlevel` 0/0/1/3 (Round 47; dig times kept); their explicit WP25 ordinary values, `max_drop_level` and upstream `punch_attack_uses` are preserved. The four shovels and four axes receive `grug_shovel_tier`/`grug_axe_tier` (T1/T1/T1/T3); shovels dig through `grug_loose` instead of `crumbly`. `derivatives.lua` copies the vendored Steel Sign/Ladder definitions into canonical Iron nodes and, when `stairs` is present, copies four shapes for each of Iron/Tin/Copper/Bronze/Gold into 20 canonical nodes; it removes natural/level groups, rewrites descriptions/drops and adds no recipes. `content_curation.lua` clears eight retired Mese/Diamond tool recipes, every legacy processed furnace/pack output, both rough-Diamond conversions and all legacy Mese storage/light/post outputs before unregistering the retired vendored registrations, and (Round 26 ruling 13) every recipe that makes a silver-sandstone node or shape (`default:silver_sand`, silver sandstone, its brick and block, and their twelve `stairs:` shapes; the nodes stay registered for authored builds); no saved-world aliases are installed for removed items. Current content uses canonical bars/blocks and the `grug_materials:` tool names directly. On an upstream update, re-check the disabled registration tail, every named registration and the ordinary pick/punch-use baselines. See the fresh-server cleanup list for additional in-place removals. Node UIs (bookshelf, wall signs, furnace) open server-side through the new `node_formspec.lua`; see "Server-side node formspecs". The node forms with lists show the combined bag (see "0.49.1 VIEW") and the hotbar switch (see "Round 50 HOTBAR"); the furnace form's fire and arrow are animated and re-sent only at a change of state (see "0.49.1 ANIM"). 67 `GRUG PATCH` markers (counted 2026-11-07, after Round 70 PLANTS: 19 `nodes.lua`, 11 `furnace.lua`, 4 `functions.lua`, 13 `chests.lua`, 5 `craftitems.lua`, 3 `init.lua`, 4 `item_entity.lua`, 2 `trees.lua`, 3 `containers.lua`, 1 each in `node_formspec.lua`, `mapgen.lua`, `torch.lua`). Round 67: the container tiers, labels, Sort and Upgrade (see "Round 67 CONTAINERS"); Round 68: the label on the chest's front (see "Round 68 TEXT"). 0.49.1 DROP: `item_entity.lua`'s `on_step` sends a dropped item's position again (`set_pos`) 0.5 s and 2 s after it comes to rest, because the engine sends the stop once and unreliably and a client that loses it draws the item sliding on ([upstream-workarounds.md](docs/technical/upstream-workarounds.md) §7). Round 56 FLOAT: `item_entity.lua`'s `on_step` lifts an item that is inside water (any liquid by `liquidtype` except the `lava` group; the engine has no liquid physics for entities, so the builtin item sinks): it stops drifting, rises at 2 nodes/s, rests at the water's drawn level (a flowing node's level as `content_mapblock.cpp` draws it) and starts the 0.49.1 resync when it settles; it falls as usual again when the water goes. One node lookup per step while an item flies, on its landing step and while it floats; none while it lies on land. Round 48: one light rule for plants, papyrus and cactus ground, cactus `dig_up` (see "Round 48 FARM"). 0.45.1: a written book's read view gives its ">" button the focus (`set_focus[book_next;true]`, `craftitems.lua`); the engine would focus the read-only textarea, which eats the inventory key. Round 44: a written book split off a stack enters the inventory through `grug_inventory.give` (main[9..], the bags, the hotbar last) instead of `main` (`craftitems.lua`). Round 37: grass spread and moss growth stop on authored ground (see "Round 37 IX"). |
| `mods/BASE/creative` | minetest_game `mods/creative` | `b5243f3` | LGPL-2.1+ | Unused API compatibility wrapper removed; see fresh-server cleanup above. 3 `GRUG PATCH` markers (1 in `init.lua`, 2 in `inventory.lua`). |
| `mods/BASE/sfinv` | minetest_game `mods/sfinv` | `b5243f3` | LGPL-2.1+ | Round 24 ruling 32: `api.lua` adds an overridable `sfinv.inventory_suspended(player)` predicate (default false). While it is true, `set_player_inventory_formspec` writes nothing and the `""` receive-fields handler returns false, so `grug_classes` can keep the current character-creation step as the inventory formspec and restore sfinv afterwards. Round 44: an overridable `sfinv.handle_scroll(player, context, fields)` hook (default false) sees every `""` event before the tab and page handlers; `grug_inventory` keeps its inventory views' scroll positions there and a pure scrollbar event (true) ends there without a resend. 5 `GRUG PATCH` markers. |
| `mods/BASE/stairs` | minetest_game `mods/stairs` | `b5243f3` | LGPL-2.1+ | Old-name aliases and upside-down conversion removed (see above). WP43's external `grug_materials/derivatives.lua` copies the four generated Steel/Tin/Copper/Bronze/Gold shapes into 20 canonical Iron/Tin/Copper/Bronze/Gold nodes with canonical drops and no recipes. `overrides.lua` separately removes inherited non-zero `level` from the four Obsidian/Obsidian Brick/Obsidian Block shapes (12 registrations), so crafted stairs cannot carry a pick-tier gate (since Round 24 only tier rock and natural resources carry `level`). Round 37 (ITM-10, one marker): a slab placed on a slab takes the item only when `item_place_node` placed it, as current upstream does. 6 `GRUG PATCH` markers, all in `init.lua`. |
| `mods/BASE/player_api` | minetest_game `mods/player_api` | `b5243f3` | LGPL-2.1+ | Obsolete offline-player API wrappers removed; see fresh-server cleanup above. `api.lua` exposes one `register_control_animation_override` hook inside its existing globalstep, allowing server-owned held actions to select their animation (the Scout's drawn bow, grug_visuals' pose clips) instead of the generic LMB `mine` pose without a second connected-player scan. Round 40 (lane AN1): an override may also answer `loop` (false plays a one-shot once) and `restart` (replays it although it runs, from its start or from a frame offset), which `set_animation` takes as new trailing arguments; every switch blends over 0.12 s (upstream 0, its "broken in Irrlicht" note predates Luanti 5.17's bone blending); animations sharing a `_grug_phase` field (set by grug_visuals on its own copy of the table) continue each other's frame offset through `play_animation`'s `start_frame` instead of restarting, so the walk cycle survives a pose switch on the move. Round 81 HOT: the two writes of `eye_height` and `collisionbox` report the change to grug_core's cached player body (see "Round 81 HOT"). 8 `GRUG PATCH` markers. |
| `mods/BASE/doors` | minetest_game `mods/doors` | `b5243f3` | MIT / media per `license.txt` (CC BY-SA 3.0, CC BY-SA 4.0, CC BY 3.0, CC0 1.0) | Fresh-server removals (old `doors_owner` meta reader + 4 call sites, per-door `:doors:replace_<name>` conversion LBM, deprecated `doors.register_door()` shim) — see cleanup above. `on_rotate` removed with the upstream `optional_depends = screwdriver` (mod not shipped). Steel Door and Steel Trapdoor **recipes** removed: they consumed `default:steel_ingot`, which `grug_materials/content_curation.lua` retires and unregisters; both nodes stay registered and placeable. `level = 2` dropped from the Steel Door and Steel Trapdoor node groups — `grug_materials/audit.lua` hard-fails startup on a non-zero `level` outside the tier-rock/resource contract. A door placement refused on protected ground now calls `record_protection_violation` (upstream returned silently), so the protection hint shows (Round 24 playtest fix). Round 72 PLACE: a door placement asks `grug_core.placement_refused` for both cells after the protection check (nothing that blocks in combat, never into a live body's cell; `combat_stats.md` "Placement in combat and around bodies"). `models/door.blend` not vendored. 15 `GRUG PATCH` markers (4 of them the removed `doors_owner` call sites) |
| `mods/BASE/xpanes` | minetest_game `mods/xpanes` | `b5243f3` | MIT / media per `license.txt` (CC BY-SA 3.0, CC0 1.0) | Fresh-server removals (15 numbered old-name aliases per pane, one-shot `xpanes:gen2` upgrade LBM) — see cleanup above. `doors` promoted from `optional_depends` to `depends` and its `core.get_modpath("doors")` guard removed (we ship `doors`). Steel Bars **recipe** removed (`default:steel_ingot`, retired); the pane stays registered. `level = 2` dropped from the Steel Bar Door and Steel Bar Trapdoor node groups (see the `doors` row). `xpanes.register_pane`'s `def.recipe` is now optional, because `core.register_craft` refuses a nil recipe outright. 7 `GRUG PATCH` markers Consequence: the retained Steel Bar Door/Trapdoor recipes consume `xpanes:bar_flat`; since Round 57 a Basic recipe makes it again (6 Steel Bars → 16 Steel Bars, `tools/r45_rg/edits.lua`), so they are reachable (review 2026-09-14; Round 57 lane ALLOY). |
| `mods/BASE/beds` | minetest_game `mods/beds` | `b5243f3` | MIT / media per `license.txt` (CC BY-SA 3.0) | **Decoration only.** `functions.lua` and `spawns.lua` deleted with their loaders (sleeping, physics override, night skip, the in-bed formspec, respawn/die/leave callbacks and the `beds_spawns` world-file reader/writer incl. its old-format branch). Player spawn stays owned by `grug_core`. `beds.on_rightclick`, `beds.can_dig`, the spawn/kick bookkeeping in `destruct_bed` and the `on_rotate` screwdriver hook removed; the `<name>` → `<name>_bottom` alias and the two PilzAdam aliases removed (the recipe names the real node). `mod.conf` drops `spawn`, `player_monoids` and `pova`. A Grudgelands note is appended to `README.txt`, whose upstream text still describes the removed mechanic. Both halves still place (facedir), render and dig. Round 72 PLACE: a bed placement asks `grug_core.placement_refused` for both cells after the protection checks (nothing that blocks in combat, never into a live body's cell). 6 `GRUG PATCH` markers in code (1 in `init.lua`, 4 in `api.lua`, 1 in `beds.lua`) and a seventh, the local note in `README.txt` |
| `mods/BASE/wool` | minetest_game `mods/wool` | `b5243f3` | MIT / media per `license.txt` (CC BY-SA 3.0) | The two jordach 16-colour old-name aliases removed — see cleanup above. 1 `GRUG PATCH` marker |
| `mods/BASE/dye` | minetest_game `mods/dye` | `b5243f3` | MIT / media per `license.txt` (CC BY-SA 3.0) | The per-colour `group:flower,color_X` recipe removed: Grudgelands ships no `flowers` mod, so no node ever carries the `flower` group. Coal → black, blueberries → violet and the 19 mix recipes are unchanged. 1 `GRUG PATCH` marker |
| `mods/BASE/vessels` | minetest_game `mods/vessels` | `b5243f3` | LGPL-2.1+ / media per `license.txt` (CC BY-SA 3.0) | The `dungeon_loot` registration and its `optional_depends` removed (mod not shipped). The Heavy Steel Bottle node, its craft recipe, its cooking return and `textures/vessels_steel_bottle.png` removed: both recipes referenced `default:steel_ingot`, retired and unregistered by `grug_materials/content_curation.lua`. Shelf, glass bottle, drinking glass, glass fragments and the fragments → `default:glass` cooking recipe are unchanged. The shelf UI opens server-side (see "Server-side node formspecs") and shows the combined bag (see "0.49.1 VIEW"); since Round 67 the shelf comes in three tiers of 32, 64 and 96 slots (see "Round 67 CONTAINERS"). 6 `GRUG PATCH` markers (counted 2026-10-30) |
| `mods/BASE/walls` | minetest_game `mods/walls` | `b5243f3` | LGPL-2.1+ (no media; uses `default` textures) | The single-texture-string fallback in `walls.register` for callers written against the pre-table API removed — see cleanup above. `walls.register` and the three cobblestone/mossy/desert walls are otherwise unchanged. 1 `GRUG PATCH` marker |
| `mods/ITEMS/grug_decor` (castle) | [castle_masonry](https://github.com/minetest-mods/castle_masonry) | `900d633` | MIT / textures CC-BY-SA 3.0 | **Curated copy, not a vendored tree** (see the note below the table). Harvested definitions: the `register_pillar` set (8 shapes), the `register_arrowslit` set (4) and the `register_murderhole` set (2) instantiated for 9 materials -- `castle` (upstream's castle-stone texture set) plus `default` stonebrick / stone_block / desert_stonebrick / desert_stone_block / sandstonebrick / silver_sandstone_brick / obsidianbrick / mossycobble -- 126 nodes; the six single nodes `stonewall`, `stonewall_corner`, `rubble`, `dungeon_stone`, `pavement_brick`, `roofslate`; and 4 stair/slab/inner/outer sets for stonewall / rubble / dungeon_stone / pavement_brick (16). **148 nodes.** Dropped: every `register_craft` (including the fuel recipes), the arrowslit param2-flip LBM, all `register_alias` calls, the `castle_masonry_*` settings, the `_mcl_*` fields and the `pickaxey`/`stonecuttable` MCL groups. Patched: the material table is spelled out instead of derived from `core.registered_nodes` at load time (load-order independence from `grug_materials`); `stone`/`level` groups are not copied; rubble loses `falling_node = 1` Every harvested node additionally sets `is_ground_content = false` (upstream leaves the engine default `true`), so mapgen cave carving cannot remove placed settlement nodes; applies to all four sources below (review 2026-09-14). |
| `mods/ITEMS/grug_decor` (cottages) | [cottages](https://github.com/Sokomine/cottages) | `ab7f7e1` | GPL-3.0-only / media per its README | **Curated copy.** Harvested definitions: `register_roof` (roof / roof_connector / roof_flat) for straw, reed, wood, slate, wood shingle and terracotta shingle (18); `slate_vertical`, `reet`, `straw`, `straw_mat`, `straw_bale`, `straw_ground`, `loam`, `glass_pane`, `glass_pane_side`, `wood_flat`, `wool_tent`, `wagon_wheel`, `wagon_wheel_road`, `wagon_load`, both window shutters, the four barrel meshes, `tub`, `bench`, `table`, `shelf`, `washing`, `anvil` (26); loam and clay stair/slab/inner/outer sets (8). **52 nodes.** Dropped: everything using `cottages_rope.png` (unverified licence, asset audit finding 8), the `feldweg` road mesh set, threshing floor, hand mill, chests, beds, sleeping mats, pitchfork, fences, the `wool` fallback node, every `register_craft`, the shutter day/night ABM and every `on_rightclick`/`on_punch` state machine. Patched: shutters and all four barrel states are STATIC and each separately placeable; `sleeping_mat`/`animates_player`/`hay` groups removed; `legacy_wallmounted` removed (fresh-server mode); per-roof `sounds` added (upstream sets none). The 2 `default_*` textures cottages expects but does not ship (`default_wood.png`, `default_tree.png`) are referenced from `mods/BASE/default/textures` Further group deviations: `dig_immediate = 2` became `oddly_breakable_by_hand = 2` on the two wagon wheels, and the barrel groups drop `tree`/`snappy` (review 2026-09-14). |
| `mods/ITEMS/grug_decor` (darkage) | [darkage](https://github.com/adrido/darkage) | `494f81c` | MIT / graphics CC0 | **Curated copy.** Harvested definitions: 22 blocks -- adobe, basalt (+rubble/brick/block), chalk, chalked_bricks, marble (+tile), ors (+rubble/brick/block), serpentine, slate (+rubble/brick/block/tile), stone_brick, mud, straw_bale; the `register_reinforce("Wood")` set (reinforced_wood + slope/arrow/bars, 4); the glass family -- glass, glass_round, glass_square, wood_frame, iron_bars, iron_grille, wood_bars, wood_grille (8); 4 connected walls (basalt_rubble, ors_rubble, stone_brick, slate_rubble); and the 16 stair/slab/inner/outer sets `stairs.lua` registers for the harvested materials (64). **102 nodes.** Dropped: `mapgen.lua` in full (no ores, no strata -- WP40 R7 owns the world), the four craftitems and every `register_craft`, `furniture.lua`'s box/shelves (formspecs) plus lamp/chain, the glow-glass family, the `unifieddyes`-gated milk glasses (unifieddyes is GPL-2.0-only), the tuff / rhyolitic tuff / gneiss / schist / shale / silt / darkdirt / dry_leaves nodes, the plaster-conversion LBM and the tuff weathering ABM. Patched: every `drop` removed with the crafts (they named removed craftitems and `farming:straw`); `not_cuttable`, `legacy_mineral` and `stone` groups removed. Upstream declares no `darkwood` or `mud_brick` node at this commit Sound deviation: mud uses plain dirt sounds instead of upstream's silent footstep (review 2026-09-14). |
| `mods/ITEMS/grug_decor` (xdecor) | [xdecor-libre](https://codeberg.org/Wuzzy/xdecor-libre) | `43a7753` | BSD-3-Clause / textures CC0 | **Curated copy.** Harvested definitions: barrel, chair, table, cushion, cushion_block, curtain + curtain_open, lantern, lantern_hanging, candle, 8 potted plants, 4 paintings, stonepath, woodframed_glass, ivy, cobweb, itemframe, rope, workbench, cauldron, empty_shelf. **31 nodes.** Dropped: chess, enchanting, cooking, mailbox, hive, mechanisms, enderchest, trampoline, tatami, the lightboxes, the hard-node tile family, the `xpanes` panes and the doors (neither `xpanes` nor `doors` is vendored), radio and speaker (their textures are the LICENSE.txt CC BY 4.0 exception), every `register_craft`, both LBMs, the `xdecor:f_item` entity and every behaviour hook (sitting, curtain toggling, lantern floor/ceiling placement, painting randomisation, item-frame handling, rope unrolling). Patched: `xdecor.register`'s derived `drawtype`/`paramtype`/`paramtype2`/`sunlight_propagates` are spelled out per node; the `sittable`/`plant`/`flower`/`potted_flower`/`cauldron`/`fall_damage_add_percent` groups and the cobweb's `move_resistance` are removed; every hidden state node (open curtain, hanging lantern, paintings 2-4) loses its `not_in_creative_inventory`/`drop` pair; the curtain's base texture is xdecor's own CC0 `xdecor_cushion` cloth instead of `wool_red.png` (the `wool` mod is not vendored) Sound deviations: potted plants use plain leaves sounds (upstream overrides place/dug with stone), rope uses leaves sounds instead of upstream's rope set (review 2026-09-14). |
| `mods/ITEMS/grug_smelting` | [Lord-of-the-Test](https://github.com/minetest-LOTR/Lord-of-the-Test) `mods/lottblocks/crafting.lua` | `f164140` | LGPL-2.1 (code only; **no media taken**) | **Curated code port, not a vendored tree** (see the note below the table). Ported: the dual-furnace STATION -- the node pair (`crafting.lua:201`), its two-material / two-output / one-fuel inventory (`:222-230`), the node-timer drive (`:84,220`), the either-order two-input matcher (`:55-73`), the `add_craft` registrar (`:31-34`) and the fuel-slot filter (`:239-268`). Dropped: `lottblocks`' own four `dualfurn` recipes (LotT materials), its `func` recipe hook (no WP26 recipe uses one), its steel-tier furnace craft recipe (`:271-277`, which would deadlock our ladder -- Steel is T3 here and needs the station), and every `lottblocks` texture (CC BY-SA 3.0; the two front faces are re-skinned from the vendored minetest_game fronts instead, `mods/ITEMS/grug_smelting/LICENSE-media.md`). Patched: recipes are a LIST keyed by the unordered input pair instead of upstream's output-keyed table (which silently overwrites a second recipe for the same output and forces a full walk per timer tick); the timer consumes the engine's `elapsed` instead of adding exactly 1 per call; `allow_metadata_inventory_*` ask `core.is_protected`; `can_dig`/`on_blast` cover all three lists and a leftover output is dropped rather than lost |

Round 26 (ruling 13) removes the mobs_redo utility items in place: `crafts.lua`
no longer registers `mobs:nametag`, `mobs:lasso`, `mobs:net`, `mobs:shears`,
`mobs:protector`, `mobs:protector2`, `mobs:mob_repellent` or `mobs:saddle`,
their recipes or fuel rows (three markers), `lucky_block.lua` drops them from its
lucky-block list and rune recipe (two markers; the file loads only with the
absent `lucky_block` mod), and their eight textures are deleted. `api.lua`
still compares wielded names against them; those branches are never reached.
`grug_materials/audit.lua` fails the boot if any of them is registered.

## Curated code port -- `mods/ITEMS/grug_smelting` (WP26)

The `grug_smelting` row above is **not** a vendored tree either. No upstream
file is copied, no `lottblocks` global exists and no `lottblocks` media is
shipped; what is taken is one station's mechanism, re-implemented against the
`mods/BASE/default/furnace.lua` patterns this game already uses, with the
divergences listed in the row. Rule 4's update procedure applies per
mechanism: diff `lottblocks/crafting.lua` at the new commit against the ported
list above, re-apply the listed drops and patches, and update the commit hash
here. The `-- GRUG PATCH:`-equivalent markers are the numbered departures in
the header comment of `mods/ITEMS/grug_smelting/node.lua`, each citing the
upstream line it came from.

The recipe surface itself is enforced at every server start by
`grug_smelting`'s own audit (`recipes.lua`). The headless
`tools/wp26/smelting_kat.lua` was retired in Round 22 (git history keeps it).

## Curated copies -- `mods/ITEMS/grug_decor` (WP13)

Round 75 adds original static furnishings and paintings alongside this harvested
kit; their provenance is recorded separately in the mod's media ledger. Existing
xdecor painting IDs now have named motifs and actual inventory previews. The
separate `grug_displays` wrapper supplies new item-frame behavior; no upstream
entity or storage implementation was imported.


The four `grug_decor` rows above are **not** whole vendored trees. `grug_decor`
harvests individual **node definitions and media** from four upstream mods and
ships nothing else: no upstream file is copied verbatim, no upstream global
exists, and the mod registers no craft recipe, ABM, LBM, node timer, formspec
or inventory, and never writes a node at runtime. Media provenance for all 109
shipped files is in `mods/ITEMS/grug_decor/LICENSE-media.md`; because cottages
is GPL-3.0-only, the combined work is distributed under GPL-3.0.

Rule 4's update procedure applies **per definition**, not per file: to follow an
upstream change, diff the named upstream source file at the new commit against
the harvest list in the row, re-apply the listed drops and patches to the
affected definition only, and update the commit hash here and in
`LICENSE-media.md`. The `-- GRUG PATCH:` markers in
`mods/ITEMS/grug_decor/*.lua` name every deliberate divergence and cite the
upstream file it came from. `shapes.lua` is the one structural copy: the four
shape registrations of `mods/BASE/stairs/init.lua` re-namespaced to
`grug_decor:` and stripped of their recipes, because
`stairs.register_stair_and_slab` can only ever produce `stairs:stair_<subname>`
and every grug_decor node name must start with `grug_decor:`.

The registration contract was enforced by `tools/wp13/decor_registry_kat.lua`
(retired in Round 22; git history keeps it),
an engine-free smoke test that loads the mod against a stub `core` and asserts
the namespace, that every texture and mesh resolves, and that nothing
mechanical was registered.

### Round 10 public Cooking hearth exception (retired in Round 81)

`mods/BASE/default/furnace.lua` adds the marked `inventory_protected` hook,
used by the furnace's three allow callbacks. Since Round 81 it is a plain
protection test: its public-hearth branch (and `grug_jobs`'
`can_access_public_furnace` and `activate_public_hearths` LBM behind it) went,
because `grug_jobs/workspaces.lua` replaces those callbacks and the
construct, timer and right-click on both furnace nodes at mods-loaded and
activates every furnace with its own LBM. No media or upstream pin changed.

## Round 16 mount teardown

`mods/ENTITIES/mobs/mount.lua` adds one `GRUG PATCH` block: leave/shutdown
force-detach skips animation and appearance restoration, clearing attachment
bookkeeping without accessing player_api records already deleted by its leave
callback. Death and ordinary detach keep their existing presentation behavior.
The Grudgelands controller/child cleanup remains owned by `grug_mounts`.

Round 16 combat patch: `mods/ENTITIES/mobs/api.lua` ticks the current stun
countdown before native jumping/knockback pause; gravity and environmental
damage continue, while custom/native attacks and jumping are blocked.

Round 16 review correction: mobs `scale_mob` preserves the selectionbox `rotate`
flag through temporary/permanent scaling for the oriented Ibex targeting box.

## UI modernization — 2026-10-24, merged in 0.60.1

These patches change presentation only; their owning sessions and inventory
rules remain. Receipts are in the [UI plan](docs/planning/ui-modernization-plan.md).

- `mods/BASE/creative/inventory.lua`: real-coordinate catalog/search/pager/trash
  layout in the shared frame; remove its local old list colors. All five
  registered categories retain the same 32-item pages, native lists and inbox
  rings. Mechanical `minetest` to `core` spelling cleanup.
- `mods/BASE/default/nodes.lua`: runtime theme lookup for the sign editor,
  real-coordinate field and explicit Save (`button_exit`); protection, session,
  quit gating and 512-byte limit unchanged. Mechanical `minetest` to `core`
  spelling cleanup in the file. Shelves use the existing station seam.
- `mods/BASE/default/craftitems.lua`: runtime theme lookup for book frames,
  real-coordinate read/write layouts; read text is the readonly textarea's
  content, not its label. Existing fields, tab/paging/save handlers and focus
  retained. Mechanical `minetest` to `core` spelling cleanup.
- `mods/ENTITIES/mobs/spawner.lua` and `crafts.lua`: runtime theme lookup for
  the reachable native spawner/texture editors and real-coordinate layouts;
  escape the existing texture value in its field. Existing field callbacks
  and protection remain.

Each change has a `GRUG PATCH` marker. No reverse dependency on grug_core is
added to a vendored mod; these builders resolve the theme at runtime. Existing
sfinv hooks support the new navigation without another vendored API patch.


## Full-HD UI ceiling — 2026-10-26

The existing book/sign and mob-editor presentation patches now pass their player
to the shared frame so it can cap the available viewport on rebuild. The legacy
mob-nametag form also uses the runtime padding helper after `size[]`, retaining
its original coordinates and action handler. No dependency or interaction rule
changes; the new nametag seam has its own `GRUG PATCH` marker. Details and limits
are in [the presentation contract](docs/technical/ui-presentation.md).
