--
-- Leash/reset, drop tagging and the loot pipeline (combat_stats.md §3/§4).
--
-- The threat table itself lives in grug_core/combat.lua (it is shared with
-- the ability kits); everything here is the mob-side half: when does a mob
-- give up a chase, and who is allowed to loot it.
--

--
-- Leash / reset (combat_stats.md §4)
--
-- Round 18: free ambient combat actors use incoming effective damage only.
-- Owner-bound actors and explicit bespoke no-leash actors retain their rules.
-- Home remains permanent; the runtime damage clock never becomes a new home.

--
-- An Expedition's pack (`_grug_pack`, Round 71, grug_expeditions/packs.lua) follows
-- none of this: pulled whole, it never gives up, and its packs.lua tick owns when
-- it leaves combat. No reset of ours fires on such a mob while it fights: no leash
-- (leash_tick), no give-up (give_up_target), and its chase range, patience and speed
-- come with it as fields. Idle it is bound to its marker (roam_check).

function grug_mobs.damage_pursuit(self)
	return self._grug_damage_pursuit_candidate == true
		and not (self._grug_camp_pos or self._grug_rare_id
			or self._grug_boss_id or self._grug_royal_summon
			or self._grug_boss_summon or self._grug_patrol_route
			or self._grug_no_leash or self._grug_pack)
end

function grug_mobs.start_damage_pursuit(self)
	if not grug_mobs.damage_pursuit(self) then return end
	self.temp = self.temp or {}
	if self.temp.grug_evading then return end
	if not self.temp.grug_damage_at then
		self.temp.grug_damage_at = grug_core.mono_time()
	end
end

-- Called after actual HP subtraction, before synchronous lethal removal.
function grug_mobs.received_pursuit_damage(self, hitter, amount)
	if amount <= 0 or not grug_mobs.damage_pursuit(self) then return end
	local ent = hitter and hitter:get_luaentity()
	if not core.is_player(hitter) and not (ent and ent.type == "npc"
			and ent._grug_drop_rule and ent.attack_monsters) then return end
	self.temp = self.temp or {}
	self.temp.grug_damage_at = grug_core.mono_time()
end

--
-- Aggro radius by level gap (Round 56, round56-plan.md ruling 1 and D2,
-- combat_stats.md §3 "Aggro radius by level"). A monster picking a player
-- target by itself (mobs_redo's general_attack) notices a player whose level
-- is more than AGGRO_FULL_GAP above its own only within a shorter radius:
-- 20 % of its view range less per level of gap past 5, never below
-- AGGRO_MIN_RADIUS. A hit still draws retaliation and the group alert as
-- before; guards, kings and every other mob of a faction, animals and NPCs
-- keep their full view range, and so does every mob towards a mob target.
-- An Expedition's mob (`_grug_expedition`, set on every body by
-- grug_expeditions/packs.lua's spawn, the boss's too) keeps it as well: a level
-- 60 player in a 20-29 run is noticed at full view range (round72-plan.md
-- §2.9, the user, 2026-11-08).
--
grug_mobs.AGGRO_FULL_GAP = 5
grug_mobs.AGGRO_STEP = 0.2
grug_mobs.AGGRO_MIN_RADIUS = 1

-- The radius for a level gap (player level - mob level).
function grug_mobs.aggro_radius(view_range, gap)
	local share = 1 - grug_mobs.AGGRO_STEP * (gap - grug_mobs.AGGRO_FULL_GAP)
	share = math.max(0, math.min(1, share))
	return math.max(view_range * share, grug_mobs.AGGRO_MIN_RADIUS)
end

-- The radius within which `self` may pick `player` by itself, or nil for its
-- full view range. Read by the general_attack GRUG PATCH in mobs/api.lua,
-- before the line-of-sight ray, only for a player candidate in view.
function grug_mobs.player_aggro_radius(self, player)
	if self.type ~= "monster" or self._grug_faction or self._grug_expedition
			or not self._grug_level then
		return nil
	end
	local gap = grug_core.get_player_level(player) - self._grug_level
	if gap <= grug_mobs.AGGRO_FULL_GAP then
		return nil
	end
	return grug_mobs.aggro_radius(self.view_range, gap)
end

--
-- Target acquisition for a mob that may target nobody (WP36 review, LOW 2).
--
-- mobs_redo's general_attack short-circuits at its very first line for a
-- `passive` mob (api.lua general_attack). Passive prey is deliberately NOT passive —
-- that is the field that buys it retaliation (verbs.lua) — so it falls
-- through into the acquisition loop and pays, once a second, for a
-- `core.get_objects_inside_radius(pos, view_range)` (api.lua general_attack) plus the
-- ObjectRef table it allocates. Every candidate that scan can return is then
-- discarded by the filter: players by `attack_players = false`,
-- animals/monsters/npcs by the three type tests, and anything else by the
-- `else objs[n] = nil` tail. `min_player` is therefore nil at the end with
-- certainty, not merely usually — the whole call is
-- provably a no-op, and against the 100-player design target it is a no-op
-- per prey mob per second.
--
-- So we replace the METHOD on the registered prototype instead of patching
-- the vendored file (AGENTS.md: prefer a wrapper over an in-place edit). The
-- prototype's own metatable reaches mobs.mob_class, so a prototype field
-- shadows the class method for every instance (publish_aggro_fields below,
-- Round 81 MOBRUN; it used to be an instance field reinstalled every step).
-- ONE shared function, never a per-entity closure.
--
-- Not applied to any mob that can still target something: the guard keeps
-- attack_monsters, so it keeps the real scan.
--
-- The `grug_traders` vendor NPCs do NOT have this defect and need no
-- wrapper (checked 2026-08-08): their def sets `passive = true`
-- (`grug_traders/vendors.lua`), and general_attack's very first test
-- returns on `self.passive` — before its get_objects_inside_radius — so a
-- vendor never runs the scan at all. They also register through plain
-- `mobs:register_mob` (vendors.lua, deliberately not through
-- grug_mobs.register_mob, which IS the level
-- engine), so the `no_acquire` derivation never sees them either. Do not
-- file a WP to wrap a code path that cannot execute.
--
local function no_target_acquisition() end

--
-- Definition fields on the prototype (Round 81 MOBRUN, MOB1-03). Custom def
-- fields do NOT reach the entity: mobs_redo's register_mob copies an
-- EXPLICIT field list into the registered prototype and mob_activate only
-- layers staticdata on top. grug_mobs.register_mob therefore publishes the
-- aggro config once on `core.registered_entities[name]`, right after
-- registering; every instance reads it through its metatable (the prototype
-- is the entity's metatable), from its first moment, the first group alert
-- before any do_custom included. An instance field still shadows it: a
-- spawner's `_grug_no_leash` on a boss, a pack's `_grug_chase_range`, the
-- dragon's arena range. Being definition values, they are never written onto
-- the instance, so staticdata does not freeze them and a later retune
-- reaches saved mobs (drop_prototype_copies below cleans old saves).
-- `cfg` is the per-registration table built in grug_mobs.register_mob.
--
function grug_mobs.publish_aggro_fields(prototype, cfg)
	prototype._grug_damage_pursuit_candidate = cfg.damage_pursuit == true
	-- The guaranteed-empty acquisition scan above.
	if cfg.no_acquire then
		prototype.general_attack = no_target_acquisition
	end
	-- Gate for the item_drop GRUG PATCH: only mobs registered through us
	-- follow the player-tag rule, vanilla mobs_redo mobs are untouched.
	prototype._grug_drop_rule = true
	if cfg.no_leash then
		prototype._grug_no_leash = true
	end
	-- Read by the soft de-aggro GRUG PATCH in do_states; only the opt-out
	-- value needs to exist (nil means "rule applies").
	if cfg.soft_deaggro == false then
		prototype._grug_soft_deaggro = false
	end
	-- Per-def leash radius (the "territorial" verb of bear/ape, ~20 m —
	-- biomes_mobs.md §3.1 "guards radius, short chase"). nil keeps the
	-- global default, so nothing changes for every other mob.
	if cfg.leash_range then
		prototype._grug_leash_range = cfg.leash_range
	end
	-- Give-up distance for the do_states GRUG PATCH in mobs/api.lua. OURS
	-- only, unconditionally and with no def field: vanilla mobs_redo gives up
	-- at view_range, which for a ground mob is <= 16 m and therefore below the
	-- 25 m soft de-aggro AND below the 40 m leash — i.e. neither of the two
	-- rules combat_stats §3/§4 actually specifies could ever fire. The leash
	-- below is what ends a grug chase; this number only has to stay out of its
	-- way, hence 40 + 5 m of hysteresis margin.
	--
	-- Kraken included on purpose (no special case): its view_range is 20, so
	-- 45 EXTENDS its chase — but it runs its own hand-rolled open-sea leash
	-- (strayed(), kraken.lua) and _grug_no_leash, so that leash still governs
	-- when it turns around, exactly as before.
	-- A pack mob brings its own (packs.lua), an instance field.
	prototype._grug_chase_range = grug_mobs.CHASE_RANGE
end

-- The fields an older save may carry on the instance although the
-- definition owns them: the aggro config above and the speeds a root, slow,
-- stun or evade once wrote back (init.lua tick_speed_effects). Called from
-- the after_activate wrapper (init.lua): a saved value EQUAL to the
-- prototype's is removed, so the mob reads the definition again; a different
-- one is kept (a spawner's override, a speed effect still running). Never
-- `temp`, which is not saved.
local PROTOTYPE_FIELDS = {
	"walk_velocity", "run_velocity", "_grug_damage_pursuit_candidate",
	"_grug_drop_rule", "_grug_no_leash", "_grug_soft_deaggro",
	"_grug_leash_range", "_grug_chase_range",
}

function grug_mobs.drop_prototype_copies(self)
	local prototype = core.registered_entities[self.name]
	if not prototype then return end
	for i = 1, #PROTOTYPE_FIELDS do
		local field = PROTOTYPE_FIELDS[i]
		local value = rawget(self, field)
		if value ~= nil and value == prototype[field] then
			rawset(self, field, nil)
		end
	end
end

-- Default leash radius; a def may override it per mob with
-- _grug_leash_range (published on the prototype by publish_aggro_fields).
grug_mobs.LEASH_RANGE = 40 -- m dragged from where the chase began
grug_mobs.LEASH_TIMEOUT = 15 -- s since the last effective incoming damage
-- Once that damage grace has elapsed, horizontal movement by the current
-- target is evidence that the mob is still being dragged. Sampled in the
-- existing 1 Hz leash tick; squared distance avoids a square root. Vertical
-- movement, mob movement and facing are deliberately irrelevant.
local PURSUIT_TARGET_MOVE_SQ = 0.25 * 0.25
-- Give-up distance handed to the api.lua do_states patch (see
-- publish_aggro_fields): must sit ABOVE LEASH_RANGE so the leash — not the
-- mob's eyesight — is what ends a chase, with a little hysteresis so a mob
-- hovering exactly at the leash edge does not flip between the two rules.
grug_mobs.CHASE_RANGE = 45
-- Floor for NAMED RARES (rares.lua): the maximum distance a rare may be
-- DRAGGED from the spot where the pull happened. A rare is the fight of a
-- region, not a mob you tow home in twenty metres — and its family radius
-- would otherwise decide that for it (Marrowclaw is a Plaguehide Bear,
-- radius 20). The contact timeout above still applies, so this widens the
-- drag allowance without turning rares into world-spanning chasers.
-- (Since the WP6 review the leash measures drag from the chase anchor, not
-- distance from `_grug_home`, so this is no longer load-bearing against the
-- route length — a rare that aggroes at a far waypoint anchors THERE. It
-- stays as the deliberate "a rare may be kited a long way" allowance.)
grug_mobs.RARE_LEASH_RANGE = 300
-- Floor for OUTPOST PATROLLERS (world.md §4, camps.lua/guard.lua): a patroller
-- is 250-850 nodes from its post by design, and its guard def carries a 30 m
-- leash meant for guards standing ON the post. Effectively "no distance
-- leash": a patroller leashes by CONTACT TIMEOUT only, and the 15 s rule above
-- still keeps it from chasing anyone across the continent.
-- A floor applied HERE, not a field on the patroller: it stays a guard of
-- the guard definition, leash value included.
grug_mobs.PATROL_LEASH_RANGE = 2000
local LEASH_INTERVAL = 1 -- s between checks (performance rule: throttled)

-- Full reset: forget everyone, drop the target, heal up.
function grug_mobs.leash_reset(self)
	grug_core.clear_threat(self)
	if self.temp then
		self.temp.grug_last_contact = nil
		self.temp.grug_damage_at = nil
		self.temp.grug_pursuit_target = nil
		self.temp.grug_pursuit_target_pos = nil
		-- The chase is over, so its drag anchor is too: the NEXT pull anchors
		-- wherever the mob stands then (see leash_check).
		self.temp.grug_chase_anchor = nil
		-- And a boss's reset rules start over (boss_floor.lua): its one-way
		-- window, the 15 s rule's clock, the target it watches.
		self.temp.grug_boss_window = nil
		self.temp.grug_boss_attack_at = nil
		self.temp.grug_boss_target = nil
	end
	-- A reset mob is UNTAGGED (combat_stats §3, the documented "no seeding"
	-- rule): it forgot the fight, healed to full and dropped the target, so
	-- the loot rights of whoever poked it before must not survive either —
	-- otherwise a player could tag a mob, walk out of the leash, and let a
	-- guard or a fall kill it for them within the 60 s window.
	self._grug_player_tag = nil
	-- Group encounters clear participation and restore their authored retinue
	-- on the same authoritative reset that forgets ordinary threat.
	if grug_mobs.boss_leash_reset then
		grug_mobs.boss_leash_reset(self)
	end
	if type(self.stop_attack) == "function" then
		self:stop_attack()
	end
	local hp_max = self.hp_max
	if hp_max and hp_max > 0 then
		self.health = hp_max
		-- Keep mobs_redo's damage bookkeeping in sync, otherwise the next
		-- check_for_death (api.lua) reads the jump as a change and can
		-- play a damage sound (same reason levels.lua apply_stats does it).
		self.old_health = self.health
		if type(self.update_tag) == "function" then
			self:update_tag()
		end
	end
	--
	-- EVADE: run back to `_grug_home` (combat_stats.md §4, world.md §4a —
	-- decided 2026-08-07). The walk itself is evade_tick below; all that
	-- happens here is the decision to enter the state.
	--
	-- This is what puts the DISTANCE bound back that the chase-anchor rewrite
	-- took out. The anchor governs how far a mob may be DRAGGED; nothing
	-- governed where it ends up, so a garrison could be walked off its post one
	-- pull at a time:
	--   * a guard is `type = "npc"` — it never despawns and never expires, so a
	--     stray guard is stray FOREVER;
	--   * count_camp_mobs (camps.lua) only counts within radius + 16, so the post
	--     counts the stray as dead and refills behind it — strays accumulate
	--     without bound, one per pull, and the same holds for bandit/mirefolk
	--     camps;
	--   * for a named rare the drift also widens the duplicate window: the
	--     spawner's find_existing scan is SCAN_RADIUS = 100 around the route
	--     points, so a rare parked further out than that reads as gone. A reset
	--     rare returning to its spawn point — which is on its route — closes
	--     that on its own.
	-- It used to TELEPORT the mob home right here. It now runs home instead:
	-- the snap solved the bookkeeping but the player watched the mob it had
	-- been fighting vanish mid-screen. evade_tick's walk is NOT a second
	-- pathfinding state machine (mobs_redo has none usable here: go_to() fakes
	-- an attack target, which our threat/leash/telegraph code all mis-read —
	-- see patrol.lua), it is the fixed walk patrols and posts use (the 1 Hz
	-- nudge and the shared navigation, Round 42); the teleport survives as the
	-- 40 s safety net for a walk that terrain has blocked, so the bookkeeping
	-- guarantees above still hold in the worst case, just a little later.
	--
	-- Threshold is the DEF radius: 25 for a camp mob, 30 for a guard, the 40 m
	-- default otherwise — i.e. "further from your post than your post reaches";
	-- a free mob's is its wander radius (below).
	-- Horizontal only (a mob on a ledge above its home is not stray). A mob
	-- that is already INSIDE its radius does not evade at all: there is nothing
	-- to walk back, exactly as before.
	-- The RARE/PATROL floors of leash_check are deliberately NOT applied here:
	-- they widen how far a mob may be dragged, which is a different question
	-- from where it belongs.
	--
	-- The designated PATROLLER is the one exemption: being far from its post is
	-- its entire job (world.md §4), and sending it home after every timed-out
	-- fight would delete the ambient-patrol feature. Its drift is bounded
	-- instead by PATROL_INTERVAL in camps.lua.
	--
	-- Bespoke Kraken/royal actors carry `_grug_no_leash` and therefore never reach this
	-- function at all — they can never evade, unchanged for them.
	--
	-- A FREE (damage-pursuit) mob's radius is its wander radius (Round 36
	-- §2.14.2): outside a fight it may idle anywhere within WANDER_RADIUS of its
	-- spawn point anyway, so a reset inside that radius only heals and drops the
	-- target (above) and there is nothing to run back to; outside it the mob
	-- runs home and is a normal mob again once it is back inside the radius
	-- (evade_radius below).
	local home = self._grug_home
	local pos = self.object and self.object:get_pos()
	-- A dragon reset at its arena edge (boss_dragons.lua) owns its own way
	-- home, a flight.
	local dragon = type(self._grug_boss_id) == "string" and
		self._grug_boss_id:find("^dragon:") ~= nil
	if home and pos and not self._grug_patrol_route and not dragon then
		local range = grug_mobs.damage_pursuit(self) and grug_mobs.WANDER_RADIUS
			or self._grug_leash_range or grug_mobs.LEASH_RANGE
		local dx, dz = pos.x - home.x, pos.z - home.z
		if dx * dx + dz * dz > range * range then
			-- RUNTIME ONLY (self.temp), like the chase anchor: an evader that
			-- gets unloaded mid-run reactivates as a plain idle mob wherever it
			-- stood, and the machinery that would have brought it home takes
			-- over from there — the roam cap for a camp mob and the wander
			-- leash for a free roamer (roam_check), the next leash reset for
			-- everyone else. The alternative, a persisted
			-- flag, would risk saving a mob permanently untouchable, which is
			-- the same failure mode the countdown rule in init.lua exists for.
			self.temp = self.temp or {}
			self.temp.grug_evading = {started = grug_core.mono_time()}
		end
	end
end

--
-- The evade run (combat_stats.md §4 / world.md §4a, decided 2026-08-07)
--
-- While `temp.grug_evading` is set the mob:
--   * runs at 1.5x run_velocity — the boost is applied by tick_speed_effects
--     in init.lua, NOT here, so walk_velocity/run_velocity keep exactly one
--     owner and a root/slow can never fight the evade (read the comment there
--     before touching either side);
--   * is UNTOUCHABLE — every punch is cancelled in the do_punch wrapper
--     (init.lua), so no damage, no weapon wear, no feedback, no threat;
--   * acquires no targets — `_grug_ignore_player` vetoes every player in
--     general_attack (init.lua), and stop_attack below sweeps up the
--     acquisition paths that bypass it;
--   * becomes a normal mob again the instant it arrives: within EVADE_ARRIVED
--     of `_grug_home`, a free (damage-pursuit) mob already back inside its
--     wander radius (Round 36 §2.14.2, the same radius leash_reset sent it
--     home from);
--   * finds its way round what blocks the run (Round 42 ruling 10): the run
--     is a fixed walk home (patrol.lua `walk_fixed`, the shared navigation),
--     and an evader that moved less than 30 % of its speed over 1 s searches
--     a local way to a point EVADE_SEARCH.rings[1] nodes toward home (within
--     EVADE_SEARCH.band of its height; the point chosen before the search,
--     home's direction first, then 20 and 40 degrees aside) and follows it.
--
local EVADE_ARRIVED = 4 -- m horizontal from `_grug_home` counts as home

-- The horizontal distance from `_grug_home` at which this evader has arrived.
-- A water swimmer has no wander leash (free_roamer below), so it swims all
-- the way back to its spawn point (Round 51, swimmer_reset below).
local function evade_radius(self)
	if self._grug_swim_dy then
		return EVADE_ARRIVED
	end
	return grug_mobs.damage_pursuit(self) and grug_mobs.WANDER_RADIUS
		or EVADE_ARRIVED
end
local EVADE_TIMEOUT = 40 -- s before the old teleport snap takes over
-- The evade's local search (Round 42 ruling 18): home itself within 6 nodes,
-- otherwise a point 6 nodes toward it, within 2 of the evader's height.
local EVADE_SEARCH = {close = 6, rings = {6}, band = 2}
-- Read by init.lua's tick_speed_effects (public because that is where the
-- speed fields are owned); combat_stats §4's "1.5x its run speed".
grug_mobs.EVADE_SPEED_FACTOR = 1.5

--
-- THE EVADE GUIDES (Round 74, round74-plan.md §3.1). The way home is asked, once a
-- second, in this order: the registered guides, the mob's own trail (below), then the
-- walk straight home with its local search; the 40 s teleport stays the net. A guide
-- is `fn(self, pos, home) -> point | nil`: `pos` the evader's object position, `home`
-- its `_grug_home` (a feet position); the answer is the next point to walk to (a feet
-- position {x, y, z}; y nil: given in plan only, its ground looked up), or nil when the
-- guide has no answer for this mob. The point is walked like home (patrol.lua
-- walk_fixed: straight, the local search when stuck), as its own walk per guide. The
-- arrival at home, the evade speed, the untouchable state and the timeout stay
-- evade_tick's. Asked in registration order; the Expedition's guide answers only for a
-- mob with `_grug_expedition` (grug_expeditions).
--
local evade_guides, guide_keys = {}, {}

function grug_mobs.register_evade_guide(fn)
	evade_guides[#evade_guides + 1] = fn
	guide_keys[#guide_keys + 1] = "evade_guide" .. #evade_guides
end

--
-- THE TRAIL (Round 74 TRAIL, round74-plan.md §4; combat_stats.md §4 Evade). A mob
-- that chases drops waypoints where it went, and its evade walks them back, newest
-- first, straight from point to point, then home: the way it came, not a straight line
-- into the wall it went round.
--   * Recorded in the 1 Hz leash slot while the mob chases (attack state with a
--     target) and stands outside its evade's arrival area (evade_radius: four nodes
--     round a post, the wander radius of a free mob): the first sample outside drops
--     the first point, then one every TRAIL_SPACING nodes walked (the sum of the
--     samples' horizontal moves); while the navigation steers a detour round
--     something (mobs/grug_nav.lua, a path to the chase target) and in the sample
--     after it, one every TRAIL_DETOUR_SPACING nodes, and one where the detour began.
--   * On the ground only: standing on a walkable node, not in a liquid, no vertical
--     speed above TRAIL_AIR; a sample that is not puts the drop off to the next one.
--   * The loop cut: a new point within TRAIL_LOOP_NEAR nodes (and TRAIL_LOOP_RISE in
--     height) of an older one that the mob walked at least TRAIL_LOOP_WALK nodes ago
--     drops every point between them (the oldest such point wins), so a mob kited
--     round and back keeps the short thread. TRAIL_LOOP_NEAR is the walk's direct
--     search distance (TRAIL_SEARCH.close covers it), so a cut leg through a thin
--     obstacle is searched round; the walk minimum keeps a detour's close points.
--   * At most TRAIL_CAP points: one more leaves out the inner point whose loss
--     lengthens the trail least (the straightest), so the corners stay.
--   * Runtime only (self.temp, gone with an unload or the death): cleared at the
--     evade's arrival or teleport, back inside the arrival area, and when the mob is
--     idle again without an evade; fleeing and flopping in a fight keep it.
--   * The walk: a point is reached within TRAIL_REACH nodes (checked every step, so
--     the mob turns there and does not overshoot); each leg is a fixed walk of its
--     own (patrol.lua walk_fixed: straight, the local search when stuck, the point
--     itself searched for); a leg with TRAIL_SKIP_AFTER failed searches drops its
--     point (one on a ledge the mob came down and cannot climb) and the walk goes on
--     to the next. The 40 s teleport stays the net.
-- Cost: a chasing mob, once a second, its position and velocity and a few sums; a
-- drop looks at no more than TRAIL_CAP points. No node is read for the trail.
--
local TRAIL_SPACING = 8 -- nodes walked between two points
local TRAIL_DETOUR_SPACING = 3 -- the same during a detour and in the sample after
local TRAIL_CAP = 10
local TRAIL_LOOP_NEAR = 6
local TRAIL_LOOP_RISE = 2
local TRAIL_LOOP_WALK = 18
local TRAIL_AIR = 1 -- nodes/s of vertical speed: jumping or falling
local TRAIL_REACH = 2
local TRAIL_SKIP_AFTER = 1
-- A leg's search: the point itself within 16 nodes (a leg is at most about
-- TRAIL_SPACING plus a second's run), otherwise the evade's local point.
local TRAIL_SEARCH = {close = 16, rings = EVADE_SEARCH.rings, band = EVADE_SEARCH.band}
local trail_keys = {}
for i = 1, TRAIL_CAP do trail_keys[i] = "evade_trail" .. i end

local function feet_y(self, pos)
	return pos.y + mobs.grug_obstacle.mob_cbox(self)[2]
end

local function on_ground(self)
	local on = self.standing_on and core.registered_nodes[self.standing_on]
	if not (on and on.walkable) then return false end
	local within = core.registered_nodes[self.standing_in]
	if within and within.liquidtype and within.liquidtype ~= "none" then
		return false
	end
	local v = self.object:get_velocity()
	return not v or math.abs(v.y) <= TRAIL_AIR
end

local function hdist(a, b)
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

local function trail_drop(tr, x, y, z)
	local near2 = TRAIL_LOOP_NEAR * TRAIL_LOOP_NEAR
	for i = 1, #tr do
		local p = tr[i]
		local dx, dz = x - p.x, z - p.z
		if dx * dx + dz * dz <= near2 and math.abs(y - p.y) <= TRAIL_LOOP_RISE
				and tr.walked - p.s >= TRAIL_LOOP_WALK then
			for k = #tr, i + 1, -1 do tr[k] = nil end
			tr.walked = p.s + math.sqrt(dx * dx + dz * dz)
			break
		end
	end
	tr[#tr + 1] = {x = x, y = y, z = z, s = tr.walked}
	if #tr > TRAIL_CAP then
		local best, cost = 2, math.huge
		for i = 2, #tr - 1 do
			local c = hdist(tr[i - 1], tr[i]) + hdist(tr[i], tr[i + 1])
				- hdist(tr[i - 1], tr[i + 1])
			if c < cost then best, cost = i, c end
		end
		table.remove(tr, best)
	end
end

-- The recording, from the 1 Hz leash slot.
local function trail_tick(self)
	local t = self.temp
	if t.grug_evading or not (self.attack or t.grug_evade_trail) then return end
	if not self.attack or self.state ~= "attack" then
		if self.state ~= "runaway" and self.state ~= "flop" then
			t.grug_evade_trail = nil
		end
		return
	end
	local home = self._grug_home
	local pos = self.object and self.object:get_pos()
	if not home or not pos or self.fly or self._grug_swim_dy
			or self._grug_patrol_route
			or (type(self._grug_boss_id) == "string"
				and self._grug_boss_id:find("^dragon:") ~= nil) then
		t.grug_evade_trail = nil
		return
	end
	local area = evade_radius(self)
	local dx, dz = pos.x - home.x, pos.z - home.z
	if dx * dx + dz * dz <= area * area then
		t.grug_evade_trail = nil
		return
	end
	local tr = t.grug_evade_trail
	if not tr then
		tr = {walked = 0, x = pos.x, z = pos.z}
		t.grug_evade_trail = tr
	else
		tr.walked = tr.walked + hdist(pos, tr)
		tr.x, tr.z = pos.x, pos.z
	end
	local nst = t.grug_nav
	local detour = nst ~= nil and nst.path ~= nil and nst.target == self.attack
	local spacing = TRAIL_SPACING
	if detour and not tr.detour then
		spacing = 1
	elseif detour or tr.detour then
		spacing = TRAIL_DETOUR_SPACING
	end
	tr.detour = detour
	local last = tr[#tr]
	if (last and tr.walked - last.s < spacing) or not on_ground(self) then return end
	trail_drop(tr, pos.x, feet_y(self, pos), pos.z)
end

local function reached(self, p, pos)
	return hdist(p, pos) <= TRAIL_REACH
		and math.abs(p.y - feet_y(self, pos)) <= TRAIL_LOOP_RISE
end

-- The trail's next point for an evader at `pos`, its reached points dropped; nil
-- when the trail is walked.
local function trail_next(self, pos)
	local tr = self.temp.grug_evade_trail
	if not tr then return nil end
	local p = tr[#tr]
	while p and reached(self, p, pos) do
		tr[#tr] = nil
		p = tr[#tr]
	end
	if not p then self.temp.grug_evade_trail = nil end
	return p
end

-- One decision of the walk home (evade_tick, once a second).
local function evade_walk(self, dtime, pos, home)
	local ev = self.temp.grug_evading
	ev.trail = nil
	for i = 1, #evade_guides do
		local p = evade_guides[i](self, pos, home)
		if p then
			-- A guided mob leaves its trail: once it has walked the guide's way the
			-- trail's newest point lies behind it, so a later nil from the guide (off
			-- its grid: in water, after a fall) walks home instead.
			self.temp.grug_evade_trail = nil
			grug_mobs.walk_fixed(self, dtime, pos, p.x, p.y, p.z, guide_keys[i],
				"evade", EVADE_SEARCH)
			return
		end
	end
	local p = trail_next(self, pos)
	if p then
		ev.trail = true
		local tr = self.temp.grug_evade_trail
		local n = #tr
		if grug_mobs.walk_fixed(self, dtime, pos, p.x, p.y, p.z, trail_keys[n], "evade",
				TRAIL_SEARCH) >= TRAIL_SKIP_AFTER then
			tr[n] = nil
		end
		return
	end
	-- One decision of the walk home, once a second. mobs_redo's walk state
	-- re-issues the velocity and may randomly turn the mob (its random stop
	-- is held off by the nudge, ruling 25; patrol.lua's header spells this
	-- out); a detour is steered every step (leash_tick, walk_follow).
	grug_mobs.walk_fixed(self, dtime, pos, home.x, home.y, home.z, "evade",
		"evade", EVADE_SEARCH)
end

local function evade_tick(self, dtime)
	local ev = self.temp.grug_evading
	if not ev then
		return
	end
	local home = self._grug_home
	local pos = self.object and self.object:get_pos()
	if not home or not pos then
		-- Nowhere to run to (should not happen — leash_reset only sets the
		-- flag when both exist): drop the state rather than stay invulnerable.
		self.temp.grug_evading = nil
		return
	end
	-- Belt and braces. The `_grug_ignore_player` veto (init.lua) covers
	-- general_attack, which is the path that matters; other paths reach past
	-- it and are swept here instead, each costing at most one second of chase:
	--   * mobs_redo's group alert calls do_attack DIRECTLY on nearby idle mobs
	--     of the same name (api.lua on_punch), as do our pack-hunter and
	--     camp-swarm verbs (verbs.lua);
	--   * general_attack's NON-player half can still hand an evading guard a
	--     wolf (the veto hook is a player filter).
	-- Player threat and Taunt refuse active evade state at their shared seam;
	-- ability bonus threat also requires an accepted damage settlement.
	-- What CANNOT happen is retaliation against the evader's own attacker: its
	-- punches are cancelled in do_punch, i.e. before api.lua's retaliation
	-- block and before run_player_hit_mob's threat ever runs.
	if self.attack or self.state == "attack" then
		if type(self.stop_attack) == "function" then
			self:stop_attack()
		end
	end
	-- Arrived? Horizontal only, same reading as the leash threshold and the
	-- roam cap. Checked BEFORE the timeout so a mob that makes it home on the
	-- very last tick is not snapped anyway.
	local dx, dz = pos.x - home.x, pos.z - home.z
	local arrived = evade_radius(self)
	if dx * dx + dz * dz <= arrived * arrived then
		-- Instantly a normal mob again: attackable, targeting, and its speeds
		-- restored by the next tick_speed_effects (init.lua).
		self.temp.grug_evading = nil
		self.temp.grug_evade_trail = nil
		grug_mobs.walk_clear(self, "evade")
		-- And it stops where it arrived (Round 72 GUARDNAV): the run's velocity,
		-- 1.5x its run speed, would otherwise carry it on until mobs_redo's walk
		-- state renews it, up to a second later: seven nodes past its post, off a
		-- tower's edge (the lane's engine probe lost a guard so). The out-of-reach
		-- reset makes short evades common.
		if type(self.set_velocity) == "function" then
			self:set_velocity(0)
			self.state = "stand"
			self:set_animation("stand")
		end
		return
	end
	if grug_core.mono_time() - (ev.started or 0) > EVADE_TIMEOUT then
		-- SELF-HEALING SAFETY NET. The local search finds a way round a
		-- trunk, a wall's end or a ditch, but not out of a fenced pen or across
		-- a gorge (water no longer parks an evader: it swims, Round 34,
		-- mobs/api.lua) -- and stuck means untouchable forever, plus every
		-- stray-garrison consequence listed in leash_reset above. After 40 s
		-- the old teleport takes over, also while watched (Round 42 ruling 10):
		-- the same ground correction every hand placement uses (init.lua),
		-- because `_grug_home` is a FEET position (the camp node, the spawn
		-- point) and an entity's position is its collisionbox origin.
		grug_mobs.place_on_ground(self.object, home)
		self.temp.grug_evading = nil
		self.temp.grug_evade_trail = nil
		grug_mobs.walk_clear(self, "evade")
		return
	end
	evade_walk(self, dtime, pos, home)
end

-- Between the decisions: an evader walking its trail that reached its point turns
-- to the next one now (true), else nothing (false).
local function trail_turn(self, dtime)
	local ev = self.temp.grug_evading
	local tr = self.temp.grug_evade_trail
	local p = ev.trail and tr and tr[#tr]
	if not p then return false end
	local pos = self.object and self.object:get_pos()
	if not pos or not reached(self, p, pos) then return false end
	evade_walk(self, dtime, pos, self._grug_home)
	return true
end

--
-- The swimmer reset (Round 51, sea plan ruling S11). A pure swimmer
-- (swimmer.lua) whose target is out of its reach -- neither in water nor on a
-- boat, `grug_mobs.in_swimmer_reach` -- forgets the fight, heals to full and
-- swims off toward deeper water: back to its spawn point, which lies in
-- deeper water away from land (S10; the spawn rules are MOBS step M2's).
-- No second mechanism: the give-up below forgets and heals through the
-- ordinary leash reset and keeps that player out of the next acquisition for
-- 15 s or 8 nodes, and the evade swims it home, untouchable, from any
-- distance beyond EVADE_ARRIVED (a swimmer's evade arrives there, see
-- evade_radius). A swimmer acquires nobody out of its reach in the first
-- place (swimmer.lua's acquisition veto), so this ends the fights that
-- began in the water or by a hit from the bank. Checked in the existing 1 Hz
-- leash slot below: two node reads per fighting swimmer and second. The
-- bespoke no-leash Kraken never gets here (leash_tick).
--
function grug_mobs.swimmer_reset(self)
	grug_mobs.give_up_target(self)
	grug_mobs.evade_home(self)
end

-- The evade run all the way home, from any distance beyond EVADE_ARRIVED, also
-- from inside the radius leash_reset reads: a swimmer's reset, and a pack's wipe.
function grug_mobs.evade_home(self)
	self.temp = self.temp or {}
	local home = self._grug_home
	local pos = self.object and self.object:get_pos()
	if home and pos and not self.temp.grug_evading then
		local dx, dz = pos.x - home.x, pos.z - home.z
		if dx * dx + dz * dz > EVADE_ARRIVED * EVADE_ARRIVED then
			self.temp.grug_evading = {started = grug_core.mono_time()}
		end
	end
end

--
-- THE RESET OF A BOSS (Round 72 BOSSRESET, round72-plan.md §2.3; combat_stats.md §4
-- "Kings and bosses"): one outcome for every reason a king, a General, the rift boss or
-- an Expedition's boss resets (no way to its target, the target out of range, the 15 s
-- rule; boss_floor.lua). It heals, clears threat and loot tag, clears its encounter's
-- ledger and restores its retinue (boss_leash_reset, bosses.lua's royal reset), drops
-- the target, and runs the evade to its seat from any distance beyond EVADE_ARRIVED:
-- untouchable and acquiring nobody until it is there. An Expedition's boss is a pack of
-- one: the pack's wipe (grug_expeditions/packs.lua pack_reset) is this same outcome
-- and empties its list as well. Not bound to bosses: Round 72 GUARDNAV builds §2.5's
-- guard reset on it.
--
function grug_mobs.reset_home(self)
	if self._grug_pack and grug_mobs.pack_reset and grug_mobs.pack_reset(self) then
		return
	end
	grug_mobs.leash_reset(self)
	grug_mobs.evade_home(self)
end

local function leash_check(self)
	local target = self.attack
	if target and self._grug_swim_dy and not self.temp.grug_evading
			and not grug_mobs.in_swimmer_reach(target) then
		grug_mobs.swimmer_reset(self)
		return
	end
	if grug_mobs.damage_pursuit(self) then
		if self.temp.grug_evading then return end
		if self.state == "die" or (self.health or 0) <= 0 then
			self.temp.grug_damage_at = nil
			self.temp.grug_pursuit_target = nil
			self.temp.grug_pursuit_target_pos = nil
			return
		end
		-- A vanished/dead target ends the encounter through the same reset.
		-- No terrain loading, search, or target replacement is introduced.
		local target_pos = target and target:get_pos()
		if self.temp.grug_damage_at and target and (not target_pos
				or target:get_hp() <= 0) then
			grug_mobs.leash_reset(self)
			return
		end
		if self.state == "attack" and target then
			grug_mobs.start_damage_pursuit(self)
		end
		-- Pack flight and flopping may temporarily leave attack state. Their
		-- existing clock still expires; neither pause it nor instantly heal. A
		-- missing live target cannot pin an abandoned fight after that grace.
		local last = self.temp.grug_damage_at
		if last and grug_core.mono_time() - last >= grug_mobs.LEASH_TIMEOUT then
			if not target then
				self.temp.grug_pursuit_target = nil
				self.temp.grug_pursuit_target_pos = nil
				grug_mobs.leash_reset(self)
				return
			end
			local previous = self.temp.grug_pursuit_target_pos
			local moved = self.temp.grug_pursuit_target == target and previous
				and target_pos and ((target_pos.x - previous.x) * (target_pos.x - previous.x)
					+ (target_pos.z - previous.z) * (target_pos.z - previous.z)
					>= PURSUIT_TARGET_MOVE_SQ)
			self.temp.grug_pursuit_target = target
			self.temp.grug_pursuit_target_pos = target_pos and {
				x = target_pos.x, z = target_pos.z,
			} or nil
			if moved then
				grug_mobs.leash_reset(self)
			end
		elseif target and target_pos then
			-- Keep the comparison current during the damage grace so movement
			-- immediately after it expires is measured against the prior tick.
			if self.temp.grug_pursuit_target ~= target then
				self.temp.grug_pursuit_target = target
			end
			self.temp.grug_pursuit_target_pos = {x = target_pos.x, z = target_pos.z}
		else
			self.temp.grug_pursuit_target = nil
			self.temp.grug_pursuit_target_pos = nil
		end
		return
	end
	if self.state ~= "attack" or not target or not core.is_player(target) then
		-- Not chasing a player (idle, or fighting another mob/NPC): nothing
		-- to leash, and the contact clock restarts with the next pull. The
		-- drag anchor goes with it — it describes ONE chase.
		self.temp.grug_last_contact = nil
		self.temp.grug_chase_anchor = nil
		return
	end
	local pos = self.object and self.object:get_pos()
	local now = grug_core.mono_time()
	if not self.temp.grug_last_contact then
		-- Fresh pull (acquired via general_attack/group_attack without a hit
		-- yet): seed the clock so the pull does not reset instantly.
		self.temp.grug_last_contact = now
	end
	-- ... and, in the same breath, WHERE the chase began. That point — not
	-- `_grug_home` — is what the distance rule measures against (see the
	-- header): the spec's anti-kiting rule is about how far a player may drag
	-- a mob, and a mob that merely WANDERED past its own leash radius must not
	-- be resetting (i.e. healing to full) once a second for the rest of its
	-- life. Runtime-only (self.temp): a chase does not survive an unload, and
	-- the mob re-anchors on its next pull.
	if not self.temp.grug_chase_anchor and pos then
		self.temp.grug_chase_anchor = {x = pos.x, y = pos.y, z = pos.z}
	end
	if now - self.temp.grug_last_contact > grug_mobs.LEASH_TIMEOUT then
		grug_mobs.leash_reset(self)
		return
	end
	local anchor = self.temp.grug_chase_anchor
	-- `anchor` is a plain table (no vector metatable) — vector.distance reads
	-- the components, that is fine, but never compare positions with `==`
	-- (luanti-lua.md).
	local range = self._grug_leash_range or grug_mobs.LEASH_RANGE
	if self._grug_rare_id then
		range = math.max(range, grug_mobs.RARE_LEASH_RANGE)
	end
	if self._grug_patrol_route then
		range = math.max(range, grug_mobs.PATROL_LEASH_RANGE)
	end
	if pos and anchor and vector.distance(pos, anchor) > range then
		grug_mobs.leash_reset(self)
	end
end

--
-- Giving up an unreachable target (Round 30 P2, the user's ruling on perf
-- review 2026-10 #4; Round 42 NV1, round42-plan.md ruling 9). The combat
-- navigation (mobs/grug_nav.lua) calls this after three failed path searches
-- in a row in one stuck episode, also against a target the mob can see (a
-- player behind a fence, in a closed house, on a pillar, in a boat). The mob
-- drops the target and goes home through the ordinary leash reset above
-- (heal, forget threat and tags, run home when it stands beyond its radius);
-- guards and rares included, since their own rules end such a chase only
-- after the 15 s contact timeout or never. The bespoke no-leash actors
-- (Kraken, royal guards) keep their encounter rules and only drop the target:
-- no heal. The kings, Generals and an Expedition's boss hand it to their reset
-- rules (Round 72 BOSSRESET, boss_floor.lua boss_no_way; it replaces the Round
-- 30 king give-up): their boss floor decides "no way", the navigation only
-- walks, and without a floor the give-up is the "no way". The dragons and
-- whelps never get here (they only wait, api.lua do_states).
--
-- A player given up on is ignored by target acquisition until they moved
-- GAVE_UP_NODES away from where they stood or GAVE_UP_SECONDS passed
-- (grug_mobs.gave_up_on, the _grug_ignore_player veto in init.lua), so a mob
-- behind a fence cannot loop give-up and heal every few seconds. Being hit or
-- a group alert still starts a new chase as usual.
--
-- OUT OF REACH, RESET AT ONCE (Round 72 GUARDNAV, round72-plan.md §2.5, the
-- user's rule): a mob switched on by its definition (`_grug_reach_reset`: the
-- guard chassis of guard.lua, so guards, captains and war commanders; the rift
-- boss; every leader sub-type, subtypes.lua; every named rare, rares.lua) runs
-- the navigation's strict rule (mobs/grug_nav.lua: a pull searches at once, the
-- target itself, two failures and about a second) and its give-up is
-- reset_home below: healed at once, threat, tag and target cleared, and the
-- evade home, untouchable until it is there; a mob that reset at home is
-- attackable again at full health. The designated patroller keeps leash_reset
-- (healed, no run to the post: its route is its place). Kings, Generals and an
-- Expedition's bosses stay on their boss floor, the bespoke no-leash actors
-- (royal guards, bodyguards) and an Expedition's packs on their own rules, and
-- every other mob (wildlife) on the three failures above. Read in one place:
-- grug_mobs.reach_reset.
--
local GAVE_UP_NODES = 8
local GAVE_UP_SECONDS = 15

-- A king, a General or an Expedition's boss (an elite with a ledger id): the
-- mobs under the boss floor's reset rules (boss_floor.lua).
function grug_mobs.floor_boss(self)
	return self._grug_royal_king == true
		or (self._grug_expedition ~= nil and self._grug_boss_id ~= nil)
end

-- Whether `self` notices an unreachable target fast and resets (above).
function grug_mobs.reach_reset(self)
	return self._grug_reach_reset == true and not self._grug_no_leash
		and not self._grug_pack and not grug_mobs.floor_boss(self)
end
if mobs and mobs.grug_nav then
	mobs.grug_nav.strict = grug_mobs.reach_reset
end

-- Target acquisition ignores `player` for now (the veto below).
function grug_mobs.mark_gave_up(self, player)
	local pos = player:get_pos()
	if not pos then return end
	self.temp = self.temp or {}
	self.temp.grug_gave_up = {name = player:get_player_name(),
		x = pos.x, y = pos.y, z = pos.z,
		until_time = grug_core.mono_time() + GAVE_UP_SECONDS}
end

-- Round 67 ruling 26: a mob whose body is stuck in walkable nodes at this
-- point is flagged and removed once nobody watches (room.lua give_up_stuck,
-- stuck_tick).
function grug_mobs.give_up_target(self)
	if grug_mobs.floor_boss(self) then
		if grug_mobs.boss_no_way then grug_mobs.boss_no_way(self) end
		return
	end
	-- A pack never gives up: a mob that cannot get there jumps (packs.lua).
	if self._grug_pack then return grug_mobs.pack_left_behind(self) end
	grug_mobs.give_up_stuck(self)
	local target = self.attack
	if target and core.is_player(target) then
		grug_mobs.mark_gave_up(self, target)
	end
	if self._grug_no_leash then
		self:stop_attack()
		return
	end
	if grug_mobs.reach_reset(self) and not self._grug_patrol_route then
		grug_mobs.reset_home(self)
		return
	end
	grug_mobs.leash_reset(self)
end

function grug_mobs.gave_up_on(self, player)
	local gave = self.temp and self.temp.grug_gave_up
	if not gave or player:get_player_name() ~= gave.name then
		return false
	end
	local pos = player:get_pos()
	if pos and grug_core.mono_time() < gave.until_time then
		local dx, dy, dz = pos.x - gave.x, pos.y - gave.y, pos.z - gave.z
		if dx * dx + dy * dy + dz * dz < GAVE_UP_NODES * GAVE_UP_NODES then
			return true
		end
	end
	self.temp.grug_gave_up = nil
	return false
end

--
-- THE DIVER (Round 91.1 BIRDS, round91.1-plan.md ruling 12). An air flier
-- never enters a liquid (flight.lua), so a player whose head stays in one for
-- about two seconds is out of its reach; flight.lua's dive check calls this.
-- The diver goes off the threat list and out of the fight with this mob, and
-- acquisition ignores them as after any give-up (mark_gave_up: 8 nodes or
-- 15 s). The mob takes the next valid target of its threat list (grug_core's
-- own switch, forced); with none it gives up as for any unreachable target
-- (give_up_target: the ordinary leash reset, or the reset a reach-reset mob
-- has).
function grug_mobs.give_up_diver(self, player)
	grug_mobs.mark_gave_up(self, player)
	local threat = self.temp and self.temp.grug_threat
	if threat then
		threat[player:get_player_name()] = nil
	end
	grug_core.disengage_target(self, player)
	if threat and next(threat) ~= nil then
		self.temp.grug_switch_pending = true
		grug_core.recheck_switch(self)
		if self.attack ~= nil and self.attack ~= player then
			return
		end
	end
	grug_mobs.give_up_target(self)
end

--
-- Roam cap: the SOFT half of place binding (world.md §4a)
--
-- "Place-bound NPCs are bound to their anchor: after losing aggro they return
-- to it (the evade run-home above), and while idle they roam only a small
-- radius around it (~10-20 nodes)." The evade is the hard reset for a mob
-- that was DRAGGED away; this is the bound on the mob's own drifting.
--
-- Why it is needed at all: mobs_redo's idle walk is an unbounded random walk
-- (do_states picks a random yaw and walks, api.lua) — nothing in it
-- ever pulls a mob back. A bandit camp therefore dissolved into the landscape
-- over an evening, and every member that drifted past radius + 16 was counted
-- as dead by camps.lua and refilled behind (the same failure mode the evade
-- was written for, only slower). With the cap the head count's margin is a
-- real bound in the IDLE case too, not just after a fight.
--
-- Deliberately a gentle steer and not a teleport: an idle mob walking home is
-- invisible in the good way, and the snap is reserved for the moment a mob
-- has just dropped a chase (where it is equally invisible). Reuses the patrol
-- nudge (patrol.lua walk_toward) — never mobs_redo's go_to(), which fakes an
-- attack target and would blind the mob to players; see patrol.lua.
--
-- 20 nodes: world.md §4a's roam radius, and the value has to sit STRICTLY
-- above every camp radius (bandit 12, mirefolk 10, guards 15 — camps.lua) or
-- this rule fights the spawner. At 15 it did exactly that: camps.lua's
-- free_spot_near places a member anywhere out to `radius`, so a guard could
-- be spawned at 15.0 and land on an integer node 15-16 out, which this check
-- read as stray on its very first idle tick — a fresh guard immediately
-- walking back to the banner. 20 clears the widest camp by a full node of
-- rounding slack and still sits comfortably inside every leash radius
-- (bandit/mirefolk 25, guard 30), so the two rules never fight from the
-- other side either.
local ROAM_RADIUS = 20

--
-- Wander leash (Round 24 ruling 19): free-roaming mobs idle-wander within
-- WANDER_RADIUS of their spawn point (`_grug_home`, the first activation
-- position, levels.lua ensure_init). It is the same idle-only nudge as the
-- camp roam cap above, so it never touches a fight: combat pursuit keeps the
-- ambient pursuit policy (combat_stats.md §4, the incoming-damage clock and
-- the evade home) and there is no chase leash. Before Round 24 wildlife had
-- an unbounded random walk, and a Redtusk Hyena (level 10+) could drift north
-- into the Sunscar start zone.
--
-- 32 nodes: wider than a camp's 20 (wildlife ranges more than a camp member),
-- small against a zone (a spawn more than 32 nodes inside a zone border keeps
-- its mob inside the zone) and about one active mapblock pair, so a player
-- still meets animals moving about. Only mobs bound to nothing else take it:
-- camp members keep ROAM_RADIUS; patrollers, named rares, bosses and their
-- summons, royals, bespoke no-leash actors (Kraken), NPCs (guards, villagers)
-- and water-bound swimmers keep their own movement rules.
grug_mobs.WANDER_RADIUS = 32
-- An Expedition pack waits at its markers: packs are placed to be fought one at
-- a time (Round 71), and a pack's mobs spread over about four nodes.
local PACK_ROAM_RADIUS = 8

function grug_mobs.free_roamer(self)
	return self.type ~= "npc" and not (self._grug_camp_pos
		or self._grug_patrol_route or self._grug_rare_id or self._grug_boss_id
		or self._grug_boss_summon or self._grug_royal_summon
		or self._grug_royal_king or self._grug_no_leash or self._grug_swim_dy
		or self.tamed)
end

local function roam_check(self)
	-- Camp members keep the camp radius; free-roaming mobs take the wander
	-- leash; every other mob (see grug_mobs.free_roamer) keeps its own rules.
	local radius, wander
	if self._grug_pack then
		radius = PACK_ROAM_RADIUS
	elseif self._grug_camp_pos then
		-- The designated patroller is §4's one exemption: being far from its
		-- post is its entire job (same exemption as the evade above).
		if self._grug_patrol_route then
			return
		end
		radius = ROAM_RADIUS
	elseif grug_mobs.free_roamer(self) then
		radius, wander = grug_mobs.WANDER_RADIUS, true
	else
		return
	end
	-- An evading mob is already running home, faster and to the same or a
	-- stricter target radius (4 nodes for a camp member, the wander radius for
	-- a free roamer): evade_tick owns the movement in that state and this rule
	-- would only issue the very same nudge a second time.
	if self.temp and self.temp.grug_evading then
		return
	end
	-- Idle only: fighting, fleeing and flopping own the movement. Identical
	-- test to route_tick's, and it is what makes this rule invisible in
	-- combat — a guard chasing an intruder is never steered home. A mob
	-- following something (mobs_redo `following`) is not wandering either.
	if self.attack or self.following
			or (self.state ~= "stand" and self.state ~= "walk") then
		return
	end
	local home = self._grug_home
	local pos = self.object and self.object:get_pos()
	if not home or not pos then
		return
	end
	-- Horizontal only, like the evade: a mob on the ledge above its fire is
	-- not stray.
	local dx, dz = pos.x - home.x, pos.z - home.z
	if dx * dx + dz * dz <= radius * radius then
		-- Inside the wander leash the road and town push may steer (Round 28
		-- ruling 2, roam_avoid.lua); outside it the leash below wins.
		if wander then
			grug_mobs.roam_avoid_tick(self, pos)
		end
		return
	end
	grug_mobs.walk_toward(self, home.x, home.z, pos)
end

--
-- Back to land (Round 34 F1, round34-plan.md §2.3 ruling 1). Every floating
-- non-flier may now swim after its target (mobs/api.lua grug_may_wade), and
-- once it swims, water stays passable for it. A mob that is idle in water
-- when its fight is over — reset close to home, so no evade run; a chase that
-- ended mid-lake; a knockback — swims toward its home, which is land, with the
-- same one-second nudge as the roam cap until it stands on land again. A mob
-- on land never enters this, so roaming still avoids water. Route carriers
-- (patrollers, named rares) and post guards keep their own idle walk, which
-- now crosses water too; an evader is already running home.
--
local function in_liquid(name)
	local def = name and core.registered_nodes[name]
	return def ~= nil and def.liquidtype ~= nil and def.liquidtype ~= "none"
end

local function shore_check(self)
	if self.fly or self.keep_flying or not self.floats
			or self._grug_patrol_route or self._grug_rare_id or self._grug_post_x
			or (self.temp and self.temp.grug_evading) then
		return false
	end
	-- Idle only, the same test as roam_check.
	if self.attack or self.following
			or (self.state ~= "stand" and self.state ~= "walk") then
		return false
	end
	if not (in_liquid(self.standing_on) or in_liquid(self.standing_in)) then
		return false
	end
	local home = self._grug_home
	local pos = self.object and self.object:get_pos()
	if not home or not pos then
		return false
	end
	grug_mobs.walk_toward(self, home.x, home.z, pos)
	return true
end

-- Called on every do_custom tick; does real work once a second. This IS the
-- per-mob 1 Hz slot, so the threat-switch drain rides along in it rather than
-- opening a second accumulator.
function grug_mobs.leash_tick(self, dtime)
	self.temp = self.temp or {}
	local t = self.temp
	-- The reset rules of kings, Generals and bosses, every step (boss_floor.lua:
	-- the floor's fill, the one-way window, once a second the floor test and the
	-- 15 s rule). Every other mob pays these two field tests.
	if (self._grug_boss_id or self._grug_royal_king) and grug_mobs.boss_tick then
		grug_mobs.boss_tick(self, dtime)
	end
	t.grug_leash_acc = (t.grug_leash_acc or 0) + dtime
	if t.grug_leash_acc < LEASH_INTERVAL then
		-- An evader's detour is steered every step (patrol.lua walk_follow); one
		-- walking its trail turns in the step it reaches a point.
		if t.grug_evading and not trail_turn(self, dtime) then
			grug_mobs.walk_follow(self, dtime, "evade")
		end
		return
	end
	t.grug_leash_acc = 0
	-- Trailing edge of grug_core's 0.25 s check_switch throttle: run a target
	-- re-evaluation that the throttle parked, so the last (heaviest) hit of a
	-- burst cannot lose a legitimate switch. Deliberately BEFORE the no-leash
	-- early return — threat targeting has nothing to do with leashing, and the
	-- bespoke actors have threat tables like everyone else.
	grug_core.recheck_switch(self)
	-- Combat-state backstop (grug_core.prune_engagement): drops engagements of
	-- a mob that stayed targetless (or stranded) for two ticks, and of players
	-- who left a fight that goes on without them. Before the no-leash return.
	if t.grug_engaged then
		grug_core.prune_engagement(self)
	end
	-- Idle roam cap (world.md §4a) and wander leash (Round 24). Also BEFORE
	-- the no-leash early return: being bound to an anchor is not the same
	-- question as being leashed to a chase, and a camp family that ever opts
	-- out of the leash must still stay at its camp. Costs a few field tests
	-- and, for an idle free roamer, one squared distance. A mob idle in water
	-- swims toward land first (shore_check above); the roam cap waits.
	if not shore_check(self) then
		roam_check(self)
	end
	-- The evade run (leash_reset above). BEFORE the no-leash early return only
	-- for symmetry with the two rules above — a `_grug_no_leash` mob never
	-- calls leash_reset and therefore can never carry the flag, so this costs
	-- bespoke actors one field test. It must, however, stay BEFORE
	-- leash_check: that is what keeps the arrival/timeout handling ahead of any
	-- fresh chase bookkeeping in the same slot.
	evade_tick(self, dtime)
	-- The trail of a chase (above), for every mob that may evade: also before the
	-- no-leash return (a king's or a boss's reset runs the evade too).
	trail_tick(self)
	-- Any-source idle recovery shares this one-second cadence. It runs for
	-- no-leash actors too (notably royal guards), while its own calm-state and
	-- shared encounter gates prevent a transient target gap from healing them.
	grug_mobs.idle_health_tick(self)
	-- A king, a General or an Expedition's boss leaves no chase leash: the boss
	-- floor and the 15 s rule replace it (boss_floor.lua).
	if self._grug_no_leash or self._grug_pack or grug_mobs.floor_boss(self) then
		return
	end
	leash_check(self)
end

--
-- Player drop tag (combat_stats.md §3)
--
-- Every player hit stamps `_grug_player_tag = {name = ..., until_t = ...}`
-- on the mob. A plain field, so it PERSISTS through unload/reload — which is
-- why the deadline uses core.get_gametime() (world seconds) and not the
-- mono clock: the window has to survive the mob being unloaded with the
-- player still nearby. Gametime pauses while the server is empty; a tag
-- surviving an empty server is harmless (nobody can farm what nobody hits).
--

grug_mobs.TAG_TIME = 60 -- s of player-tag validity

function grug_mobs.tag_player(self, player)
	self._grug_player_tag = {
		name = player:get_player_name(),
		until_t = core.get_gametime() + grug_mobs.TAG_TIME,
	}
end

--
-- Participant drop hooks (Round 28 ruling 41: quest-only drops).
-- fn(self, participants, death_pos) runs once per kill that has at least one
-- participant eligible for kill credit: the names of the players the quest
-- kill credit receives (online, within 40 m, not of the mob's own faction),
-- sorted. The hook gives items to those players itself; nothing here rolls.
--

local participant_drop_hooks = {}

function grug_mobs.register_participant_drop_hook(fn)
	participant_drop_hooks[#participant_drop_hooks + 1] = fn
end

-- Called by award_kill_xp (init.lua) with its eligible player list.
function grug_mobs.run_participant_drop_hooks(self, eligible, death_pos)
	if #participant_drop_hooks == 0 then
		return
	end
	local names = {}
	for _, player in ipairs(eligible) do
		if not grug_factions.same_faction(player, self.object) then
			names[#names + 1] = player:get_player_name()
		end
	end
	if #names == 0 then
		return
	end
	for _, fn in ipairs(participant_drop_hooks) do
		fn(self, names, death_pos)
	end
end

--
-- Loot gate, called from the GRUG PATCH in mobs/api.lua item_drop (only for
-- mobs registered through grug_mobs, i.e. `_grug_drop_rule`), also when the
-- definition has no static drops. Returns the drop list to roll — a COPY, so
-- the roll can never corrupt the def's own table — or nil when this mob must
-- not drop anything at all. The list is the mob's family table for its level
-- band (Round 28 ruling 36, subtypes.lua band_drop_rows) where one exists,
-- else the definition's static drops. A looted kill also rolls its coin bag
-- (below), dropped here directly: a drop row cannot carry the bag's amount.
--
--   (a) faction NPC: loot only from a PvP kill by an ENEMY-faction player;
--       NPC-vs-mob and friendly kills never drop (kills LotT's armor litter)
--   (b) normal mob: loot only with a live player tag (damaged by a player
--       within the last 60 s) — no seeding a wolf and letting guards farm it
--
function grug_mobs.player_drop_tagger(self)
	if self._grug_faction then
		local killer = self.cause_of_death and self.cause_of_death.puncher
		if not killer or not core.is_player(killer) then
			return nil
		end
		local kf = grug_core.get_player_faction(killer:get_player_name())
		if not kf or kf ~= grug_core.opposing_faction(self._grug_faction) then
			return nil
		end
		return killer:get_player_name()
	else
		local tag = self._grug_player_tag
		if not tag or not tag.name or
				(tag.until_t or 0) < core.get_gametime() then
			return nil
		end
		return tag.name
	end
end

--
-- Coin bags (Round 46 ruling 12): the sell-only drops went, and a kill pays
-- their value as money instead. A kill that passes the loot gate above rolls
-- 1 in COIN_BAG.chance for one Bag of Coins (grug_money.make_bag, the same
-- item as a withdrawn bag), holding a whole copper amount from half to one
-- and a half times its level band's mean, so the expected payout per kill is
-- the band's mean / chance. A mean is 4 x the band's price tier factor
-- (grug_traders price_rules TIER_FACTOR 1, 2.6, 6.4, 16, 40, 100), i.e. half
-- a tier factor of copper per kill: the mean sell value the removed rows paid
-- per kill (0.5 / 1.6 / 3.9 / 10.4 / 11.8 / 51.2c by band; the measured
-- loot, tools/r29_e1 and tools/r29_e4/income.py LOOT_PER_KILL). Critters,
-- faction NPCs and a mob flagged `_grug_no_coin_bag = true` roll no bag: the
-- flag marks a mob whose kill must never pay money, on its definition (the
-- Kraken; read at registration, levels.lua) or on the live mob (the depth
-- pulse's arrivals); grug_mobs.no_coin_bag answers both.
--
grug_mobs.COIN_BAG = {
	chance = 8,
	copper = {4, 10, 26, 64, 160, 400}, -- mean bag by level band 1..6
}

-- The copper range of a bag at this level band: {lo, hi}.
function grug_mobs.coin_bag_range(band)
	local mean = grug_mobs.COIN_BAG.copper[band] or grug_mobs.COIN_BAG.copper[1]
	return {math.max(1, math.floor(mean / 2 + 0.5)), math.floor(mean * 3 / 2 + 0.5)}
end

-- Rolls the coin bag of one looted kill and drops it at the mob; returns
-- the copper it dropped, or nil.
function grug_mobs.drop_coin_bag(self)
	if not (grug_money and grug_money.make_bag) or self._grug_faction or
			grug_mobs.no_coin_bag(self) or grug_mobs.disposition(self) == "critter" or
			math.random(grug_mobs.COIN_BAG.chance) ~= 1 then
		return nil
	end
	local pos = self.object and self.object:get_pos()
	if not pos then return nil end
	local range = grug_mobs.coin_bag_range(grug_mobs.level_band(self._grug_level))
	local copper = math.random(range[1], range[2])
	local obj = core.add_item(pos, grug_money.make_bag(copper))
	if obj then
		obj:set_velocity({x = math.random() - 0.5, y = 5, z = math.random() - 0.5})
	end
	return copper
end

function grug_mobs._item_drop_filter(self, drops)
	local tagger = grug_mobs.player_drop_tagger(self)
	if not tagger then return nil end
	grug_mobs.drop_coin_bag(self)
	local copy = grug_mobs.band_drop_rows(self)
	if not copy then
		copy = {}
		for i = 1, #(drops or {}) do
			copy[i] = table.copy(drops[i])
		end
	end
	return copy
end
