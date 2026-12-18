grug_mobs = {}

function grug_mobs.ensure_tag_carrier(self)
	if not self or not self.object or not self.object:is_valid() then return nil end
	self.temp = self.temp or {}
	local carrier = self.temp.grug_tag_carrier
	if carrier and carrier:is_valid() then return carrier end
	carrier = grug_core.create_tag_carrier(self.object)
	self.temp.grug_tag_carrier = carrier
	-- A non-player's empty nametag really is empty. All visible text belongs
	-- to the observer-managed child from this point onward.
	self.object:set_properties({nametag = ""})
	return carrier
end

function grug_mobs.remove_tag_carrier(self)
	local temp = self and self.temp
	if not temp then return end
	grug_core.remove_tag_carrier(temp.grug_tag_carrier)
	temp.grug_tag_carrier = nil
end

local tag_old_on_deactivate = mobs.mob_class.on_deactivate
mobs.mob_class.on_deactivate = function(self, removal)
	grug_mobs.remove_tag_carrier(self)
	-- Removal and unload end every player engagement (grug_core combat state):
	-- a mob that left the active world is fighting nobody.
	grug_core.disengage_mob(self)
	if tag_old_on_deactivate then
		return tag_old_on_deactivate(self, removal)
	end
end

-- A mob that gives up its target (lost, dead, out of range or vetoed) is no
-- longer engaged with THAT player (grug_core.disengage_target); other engaged
-- players stay while the mob reacquires, and grug_core.prune_engagement drops
-- them once the mob stays targetless. Leash reset and evade clear everything
-- through clear_threat. Class-level wrapper like on_deactivate above: every
-- mobs_redo call site is `self:stop_attack()`.
local engage_old_stop_attack = mobs.mob_class.stop_attack
mobs.mob_class.stop_attack = function(self)
	grug_core.disengage_target(self, self.attack)
	return engage_old_stop_attack(self)
end

if not grug_core.zone_authority_installed() then
	error("[grug_mobs] validated R7 zone authority was not installed")
end

-- Mod-wide persistence (AGENTS.md: fetch at load time). Its writers include
-- the named-rare spawner (rares.lua), the liveness records of the rares and
-- dragons (liveness.lua) and the start settlements' one marker per occupied
-- NPC socket (start_npcs.lua).
grug_mobs.storage = core.get_mod_storage()
-- The platform's map reset clears this storage's map-bound records first.
dofile(core.get_modpath("grug_mobs") .. "/map_reset.lua")

-- Builds one texture entry per MATERIAL SLOT of a mesh (wp6_model_notes §0.3).
-- Several imported meshes are assembled from many separate cubes, so the b3d
-- carries one mesh buffer per body part (eagle 18, ape 20, ...) while all of
-- them are UV-mapped into ONE atlas PNG. Luanti wants object_properties
-- .textures to cover every buffer (content_cao.cpp, GenericCAO::addToScene)
-- and otherwise logs "Model X is missing N more texture(s), this is
-- deprecated" once per model, then copies the previous slot's texture into
-- the empty ones. Handing it the atlas `slots` times is that fallback, minus
-- the warning. Meshes whose slots are DIFFERENT materials (boar skin+saddle,
-- ram fleece+body, skeleton armour/bones/item, zombie armour+skin) spell
-- their list out by hand instead.
function grug_mobs.atlas_textures(texture, slots)
	local list = {}
	for i = 1, slots do
		list[i] = texture
	end
	return list
end

--
-- Wrapper around mobs:register_mob with our extensions:
--   def._grug_xp_reward   — XP for the killer (player); OVERRIDES the level
--                          formula (levels.lua), normally left unset
--   def._grug_min_level   — level floor (default 1) and the fallback level
--                          where the level field has no value
--   def._grug_max_level   — level cap (default: the source cap, 60/70)
--   def._grug_fixed_level — hand-set level, bypasses the field and the cap
--   def._grug_level_source — "mob" (default, grug_core.mob_level_at) or
--                          "guard" (grug_zones.guard_level_at)
--   def._grug_tier        — "normal" (default) | "elite" | "rare" | "boss"
--   def._grug_faction     — faction id; the mob never attacks its own faction
--                          and is readable via grug_factions.get_object_faction
--   def._grug_spawn_domains — list of direct stable-query domains from
--                          spawn_policy.lua; nil = no additional domain gate
--   def._grug_spawn_check — function(pos) -> true if the mob may spawn there;
--                          for gates the zone vocabulary cannot express (the
--                          Kraken's open sea is a sub-area of zone "ocean").
--                          nil = no extra check. Policy, domains and check
--                          are ANDed.
--   def._grug_leash_range — per-def leash radius in nodes: how far this mob
--                          may be DRAGGED from the point where the current
--                          chase began (default grug_mobs.LEASH_RANGE = 40);
--                          the "territorial" verb of bear/ape uses ~20
--   def._grug_no_leash    — true: never gives up a player chase and never
--                          resets/heals through the generic leash (bespoke
--                          Kraken/royal actors retain their encounter rules)
--   def._grug_soft_deaggro — false: opt out of the 25 m walk-speed rule
--                          (GRUG PATCH in mobs/api.lua do_states)
--   def._grug_authored    — true: an authored actor (the dragons, the rift
--                          boss): never counted against or removed by the
--                          active-mob limit (GRUG PATCH in mobs/api.lua);
--                          NPCs are authored by their type, spawned rares and
--                          leaders by mobs:add_mob's def
--   def._grug_unsaved     — true: never saved with the map (the leader
--                          sub-types, the rift boss): its spawner adds it
--                          through grug_mobs.add_mob_unsaved/add_entity_unsaved
--                          and any other activation removes itself
--                          (unsaved.lua)
--   def.walk_velocity     — the idle roaming pace (mobs_redo stand/walk
--                          states); at most grug_mobs.CALM_WALK_MAX, see
--                          below. Combat movement uses run_velocity.
--

-- Round 24 ruling 20: every mob roams at a calm walk and uses its full speed
-- only in combat. mobs_redo moves an idle mob at walk_velocity and a fighting
-- one at run_velocity (for ground mobs its only combat walk_velocity read is the
-- soft de-aggro, which ranged families switch off; flyers also climb and dive
-- at walk_velocity), so
-- the rule is a bound on walk_velocity, checked at registration. 2.5 is the
-- fastest calm pace in the roster (the wisps' drift) and well below the
-- player's 4.0. Hand-set encounter actors (`_grug_fixed_level`: Kraken,
-- dragons and whelps, royals) keep their bespoke tuning.
grug_mobs.CALM_WALK_MAX = 2.5

-- R7 cutover: ordinary surface habitat is the intersection of the existing
-- node whitelist and spawn_policy.lua's closed named-zone mob palette.
-- Historical ring names in per-family calibration comments describe the
-- retired WP18/WP36 population only; they are not runtime gates.
-- `_grug_spawn_domains` permits direct contested/depth policy only, never a
-- reconstructed surface-level bucket.

local spawn_domains = {} -- mob name -> set of allowed stable domains
local spawn_checks = {} -- mob name -> function(pos) -> allowed?

-- Every mob registered through the wrapper below (entity name -> true).
-- Read per punch by the native-melee GRUG PATCH in mobs/api.lua on_punch:
-- only OUR mobs use the ordinary proportional tool/fist path plus the
-- authoritative full slot-fed swing path, Strength, crit and the accepted-hit
-- seam — a vanilla mobs_redo mob keeps vanilla behavior.
-- A table lookup keyed on `self.name` costs nothing per
-- punch and — unlike the runtime-installed `_grug_*` entity fields — is
-- already complete before the very first punch on a freshly activated mob.
grug_mobs.registered_cadence = {}

-- Runtime XP participation. Each mob owns the authoritative set of player
-- names in self.temp; this reverse weak index exists only so an effective heal
-- can find the live mobs in which its target already participates without a
-- world-radius scan. Nothing persists across entity unload: participation is
-- a property of the current fight, not of the saved mob.
local participant_mobs = {} -- player name -> weak set of mob ObjectRefs

local function participation_set(name)
	local set = participant_mobs[name]
	if not set then
		set = setmetatable({}, {__mode = "k"})
		participant_mobs[name] = set
	end
	return set
end

function grug_mobs.mark_xp_participant(self, player)
	if not self or not self.object or not player or not core.is_player(player) then
		return
	end
	self.temp = self.temp or {}
	self.temp.grug_xp_participants = self.temp.grug_xp_participants or {}
	local name = player:get_player_name()
	self.temp.grug_xp_participants[name] = true
	participation_set(name)[self.object] = true
end

grug_core.register_on_effective_heal(function(healer, target, amount)
	if amount <= 0 or not core.is_player(healer) or not core.is_player(target) then
		return
	end
	local target_name = target:get_player_name()
	local mobs_for_target = participant_mobs[target_name]
	if not mobs_for_target then
		return
	end
	for object in pairs(mobs_for_target) do
		local ent = object:get_luaentity()
		local participants = ent and ent.temp and ent.temp.grug_xp_participants
		if ent and (ent.health or 0) > 0 and participants
				and participants[target_name] then
			grug_mobs.mark_xp_participant(ent, healer)
		else
			mobs_for_target[object] = nil
		end
	end
	if next(mobs_for_target) == nil then
		participant_mobs[target_name] = nil
	end
end)

local function within_xp_range(player, pos)
	local player_pos = player:get_pos()
	if not player_pos or not pos then
		return false
	end
	local dx = player_pos.x - pos.x
	local dy = player_pos.y - pos.y
	local dz = player_pos.z - pos.z
	return dx * dx + dy * dy + dz * dz <= 40 * 40
end

-- Participation belongs to one active entity lifetime. Death, explicit
-- removal and mapblock unload all cross mobs_redo's on_deactivate boundary;
-- remove both the weak object keys and now-empty per-name containers there.
function grug_mobs.cleanup_xp_participants(self)
	local participants = self and self.temp
		and self.temp.grug_xp_participants or {}
	for name in pairs(participants) do
		local set = participant_mobs[name]
		if set then
			set[self.object] = nil
			if next(set) == nil then
				participant_mobs[name] = nil
			end
		end
	end
	if self and self.temp then
		self.temp.grug_xp_participants = nil
	end
end

-- Settle XP once at the universal mob-death boundary. Eligible participants
-- are online and within 40 m at death; each receives their own value (level
-- difference, gray rule) divided by the same eligible head count, which
-- counts every eligible member, a gray one too. Friendly-faction recipients
-- receive nothing from their own guards.
local eligible_kill_callbacks = {}
function grug_mobs.register_on_eligible_kill(callback)
	eligible_kill_callbacks[#eligible_kill_callbacks + 1] = callback
end

function grug_mobs.award_kill_xp(self)
	self.temp = self.temp or {}
	if self.temp.grug_xp_settled then
		return false
	end
	self.temp.grug_xp_settled = true
	local participants = self.temp and self.temp.grug_xp_participants or {}
	local death_pos = self.object and self.object:get_pos()
	local names = {}
	for name in pairs(participants) do
		names[#names + 1] = name
	end
	table.sort(names)
	local eligible = {}
	for i = 1, #names do
		local player = core.get_player_by_name(names[i])
		if player and within_xp_range(player, death_pos) then
			eligible[#eligible + 1] = player
		end
	end
	local count = #eligible
	if count > 0 then
		for i = 1, count do
			local player = eligible[i]
			local player_level = grug_xp.get_level(player)
			-- Round 46 ruling 5: the player's own-level kill equivalent times
			-- the level-difference factor and the tier multiplier, 0 for every
			-- no-XP case (grug_mobs.player_kill_xp, levels.lua, which the
			-- target frame's gray reads too), then the split.
			-- Kill XP carries no race bonus (only source "quest" is scaled).
			local xp = math.floor(grug_mobs.player_kill_xp(self, player, player_level) / count)
			if xp > 0 then
				-- The gain shows in the message feed (grug_xp.add_xp), not chat.
				grug_xp.add_xp(player, xp, "kill")
				if grug_core.trinket_xp_kill then grug_core.trinket_xp_kill(player) end
			end
		end
	end
	-- Quests receive the exact eligible set even when gray suppression makes XP zero.
	for _, player in ipairs(eligible) do
		for _, callback in ipairs(eligible_kill_callbacks) do callback(player, self, death_pos) end
	end
	-- Quest-only drops (Round 28 ruling 41) roll per participant over the same
	-- set (aggro.lua run_participant_drop_hooks).
	grug_mobs.run_participant_drop_hooks(self, eligible, death_pos)
	grug_mobs.cleanup_xp_participants(self)
	return true
end

-- Kill-loot hooks run at the shared death boundary rather than inside
-- mobs_redo's string-only drop rows. This lets per-stack quality metadata
-- survive and also covers bosses whose ordinary drop list is intentionally
-- empty. The player-tag/enemy-kill authority remains aggro.lua's one predicate.
local kill_loot_hooks = {}

function grug_mobs.register_kill_loot_hook(fn)
	table.insert(kill_loot_hooks, fn)
end

-- Called by the shared mobs_redo death boundary before it chooses on_die,
-- on_death, a death animation or the ordinary smoke/removal fallback.
function grug_mobs.settle_mob_death(self)
	-- First: a dead mob engages nobody, so its players leave combat in this
	-- very step unless another live mob still holds them (grug_core).
	grug_core.disengage_mob(self)
	self.temp = self.temp or {}
	-- A named rare's death by any cause (a guard, lava, a fall, another mob)
	-- books its ordinary 2-4 h respawn; the lethal player hit booked it
	-- already. Liveness's "lost" (liveness.lua) is then only for a rare that
	-- vanished without dying (Round 37 MP review).
	if self._grug_rare_id and not self.temp.grug_rare_death_sent then
		self.temp.grug_rare_death_sent = true
		grug_mobs.rare_killed(self._grug_rare_id)
	end
	-- Scenery (`_grug_scenery`: an Expedition's critter, grug_expeditions packs.lua)
	-- settles nothing: no loot hook, no XP, no quest credit, no participant drop.
	if self._grug_scenery then
		grug_mobs.cleanup_xp_participants(self)
		return false
	end
	if not self.temp.grug_kill_loot_settled then
		self.temp.grug_kill_loot_settled = true
		local tagger = grug_mobs.player_drop_tagger
			and grug_mobs.player_drop_tagger(self)
		if tagger then
			for _, fn in ipairs(kill_loot_hooks) do fn(self, tagger) end
		end
	end
	return grug_mobs.award_kill_xp(self)
end

-- Formal accepted-hit hook called by the vendored on_punch path only AFTER
-- both do_punch and CMI decline to cancel, but before health subtraction. All
-- irreversible player-hit work lives here: a cancelled custom mob cannot be
-- provoked/tagged, gain threat, award rage/XP or schedule a rare respawn.
function grug_mobs.accepted_player_punch(self, hitter, damage, crit_pos)
	-- The multiplier was already resolved before the custom/CMI gates; only
	-- its captured visual waits for acceptance.
	grug_core.emit_melee_crit(crit_pos)
	-- Provocation memory (runtime only, self.temp is never persisted): the
	-- undead truce excludes players who attacked this mob.
	self.temp = self.temp or {}
	self.temp.grug_provoked = self.temp.grug_provoked or {}
	self.temp.grug_provoked[hitter:get_player_name()] = true
	-- Loot rights: every accepted player hit renews the 60 s tag.
	grug_mobs.tag_player(self, hitter)
	-- Every hit is whole: the floored damage is what the subtraction removes.
	local dealt = math.floor(damage or 0)
	if dealt >= 1 then
		grug_mobs.mark_xp_participant(self, hitter)
	end
	-- Base threat, combat marking and target lock. Swing rage is deferred to
	-- the proc finish after the same acceptance gates.
	grug_core.run_player_hit_mob(hitter, self, damage or 0)
	-- The health subtraction immediately after this hook removes the same
	-- floored damage.
	local lethal = self.health - dealt <= 0
	if lethal and self._grug_rare_id and
			not self.temp.grug_rare_death_sent then
		self.temp.grug_rare_death_sent = true
		grug_mobs.rare_killed(self._grug_rare_id)
	end
end

-- The complete per-point spawn decision: the closed common policy first; a
-- per-mob domain and check may then narrow it.
local function spawn_allowed(name, pos)
	if not grug_mobs.spawn_policy_allows(name, pos) then
		return false
	end
	local domains = spawn_domains[name]
	if domains and not grug_mobs.spawn_domains_allow(domains, pos) then
		return false
	end
	local check = spawn_checks[name]
	if check and not check(pos) then
		return false
	end
	return true
end
grug_mobs.spawn_allowed = spawn_allowed

-- mobs_redo's global hook for additional spawn checks (an empty stub
-- upstream; returning true BLOCKS the spawn).
function mobs:spawn_abm_check(pos, node, name)
	if not spawn_allowed(name, pos) then
		return true
	end
	-- Round 25 ruling 24 (spawn_policy.lua claim_refuses_spawn): at most one
	-- claim lookup, only for a hostile attempt the policy already allows. It
	-- stays out of spawn_allowed, so the policy's answer at a point is the
	-- same with or without a claim and the refusal is an ordinary failed
	-- attempt. The mob would stand on top of the matched node.
	if grug_mobs.claim_refuses_spawn(name, {x = pos.x, y = pos.y + 1, z = pos.z}) then
		return true
	end
	-- Round 67 ruling 26 (room.lua): a mob wider than one node needs room for
	-- its whole body, not only the one node column mobs_redo tests.
	if grug_mobs.spawn_room_refused(name, pos) then
		return true
	end
	-- Round 91.1 BIRDS (flight.lua): an air flier's body is never in a
	-- liquid nor right over one; mobs:can_spawn asks the same.
	if grug_mobs.flier_spawn_refused(name, {x = pos.x, y = pos.y + 1, z = pos.z}) then
		return true
	end
end

--
-- Root/slow support (Ice Nova, Hamstring): scales walk/run velocity,
-- restored by a countdown that ticks in do_custom. Deliberately NOT a
-- core.after timer: mobs_redo persists all plain entity fields in
-- staticdata, so a lost timer (relog/restart inside the effect window)
-- would save the mob permanently immobile. The countdown fields persist
-- WITH the mob and self-heal on the next active tick — including mobs
-- from old saves that carry effect state without a countdown.
--
-- Model: `_grug_speed_base` holds the original speeds while any effect is
-- active. A root (speed 0) runs first; a pending slow (base × factor)
-- only starts counting once the root has expired ("root, THEN slow").
-- The restore removes a speed equal to the definition's from the instance
-- instead of writing it back (Round 81 MOBRUN, MOB1-03): the mob reads its
-- prototype again, so staticdata does not freeze the speed and a later
-- retune reaches it; a different base (the Kraken's deep-sea run) is written.
--
-- Bosses refuse control (Round 89.2 ruling 10; combat_stats.md "Control and
-- threat expiry"); the refused call does nothing and answers false. The
-- rule lives here, in the three verbs, so no ability carries a copy; the
-- mob's own hold (an elite or a boss winding up, telegraph.lua and rift.lua)
-- passes `own` to root and is never refused.
-- A root, a slow and a stun are refused by the boss himself only
-- (`is_boss`): a king or a General (`_grug_royal_king`, written when
-- start_npcs.lua places him and on every tick of his), or whoever carries an
-- encounter's ledger id that is not a royal group's (an Expedition's boss, a
-- dragon, the rift's boss). A king's and a General's guards share his id
-- ("king:<race>", "general:<faction>") and never carry `_grug_royal_king`,
-- so they are rooted, slowed and stunned like any mob; adds, summons and
-- whelps carry no ledger id.
--

local function save_speed_base(ent)
	if not ent._grug_speed_base then
		ent._grug_speed_base = {walk = ent.walk_velocity, run = ent.run_velocity}
	end
end

local function is_boss(ent)
	if ent == nil then return false end
	if ent._grug_royal_king == true then return true end
	local id = ent._grug_boss_id
	if id == nil then return false end
	return not (type(id) == "string" and (id:find("^king:") or id:find("^general:")))
end
grug_mobs.is_boss = is_boss

-- A root for `duration` seconds; `own` is the mob holding itself (a wind-up).
-- True when it took hold, false when a boss refused it.
function grug_mobs.root(ent, duration, own)
	if not own and is_boss(ent) then return false end
	save_speed_base(ent)
	ent.walk_velocity = 0
	ent.run_velocity = 0
	ent._grug_root_left = math.max(ent._grug_root_left or 0, duration)
	local obj = ent.object
	local v = obj and obj:get_velocity()
	if v then
		obj:set_velocity(vector.new(0, v.y, 0))
	end
	return true
end

-- Stun is independent of root, and blocks the complete custom/native AI pass.
function grug_mobs.stun(ent, duration)
	if not ent or is_boss(ent)
			or ent.state == "die" or (ent.health or 0) <= 0 then return false end
	save_speed_base(ent)
	ent._grug_stun_left = math.max(ent._grug_stun_left or 0, duration)
	ent.walk_velocity, ent.run_velocity = 0, 0
	ent.timer, ent.timer1 = 0, 0
	ent.temp = ent.temp or {}
	ent.temp.grug_tg_left, ent.temp.grug_tg_engaged = nil, nil
	ent.temp.grug_telegraph = nil
	if ent.update_tag then ent:update_tag() end
	local velocity = ent.object:get_velocity()
	-- An air flier stops descending (flight.lua, Round 91.1 BIRDS).
	if velocity then
		ent.object:set_velocity(vector.new(0, grug_mobs.stun_vertical(ent, velocity.y), 0))
	end
	grug_core.emit_stun_particles(ent.object, duration)
	return true
end

-- Slow to `factor` (e.g. 0.5 = half speed) for `duration` seconds. While
-- a root is active the slow is queued and its duration starts afterwards.
-- Overlapping slows: the stronger factor and the longer remaining
-- duration win (a weaker re-application must not lift a stronger snare).
-- True when it took hold, false when a boss refused it.
function grug_mobs.slow(ent, duration, factor)
	if is_boss(ent) then return false end
	save_speed_base(ent)
	ent._grug_slow_factor = math.min(ent._grug_slow_factor or factor, factor)
	factor = ent._grug_slow_factor
	ent._grug_slow_left = math.max(ent._grug_slow_left or 0, duration)
	if (ent._grug_root_left or 0) <= 0 then
		ent.walk_velocity = ent._grug_speed_base.walk * factor
		ent.run_velocity = ent._grug_speed_base.run * factor
	end
	return true
end

function grug_mobs.tick_speed_effects(self, dtime)
	-- EVADE OWNS THE SPEEDS (aggro.lua, combat_stats.md §4). An evading mob
	-- runs home at 1.5x its run speed, and there must stay exactly ONE owner
	-- of walk_velocity/run_velocity (the two-owner bug class crocodile.lua's
	-- header warns about) — so the boost is expressed as the highest-priority
	-- effect of this very engine instead of a second writer in aggro.lua.
	--
	-- Why walk_velocity and not a set_velocity() argument in walk_toward: the
	-- evade steer is a 1 Hz nudge, and mobs_redo's do_states re-issues
	-- `set_velocity(self.walk_velocity)` for a "walk"-state mob once a second
	-- of its own accord (api.lua do_states) — a per-call speed would survive less
	-- than a second and the mob would walk home at walking pace. Raising the
	-- field the walk state reads is what makes the run stick. run_velocity is
	-- raised with it so the numbers cannot disagree if some state does read it.
	--
	-- Combat is over the moment the evade starts, so any root/slow is dropped
	-- here (a webbed mob evades at FULL evade speed). `_grug_speed_base` still
	-- holds the ORIGINAL speeds — save_speed_base is a no-op when an effect had
	-- already saved them — so on arrival (flag cleared by aggro.lua) the next
	-- tick falls through to the restore tail below, which puts the exact
	-- original values back and clears the base. Same self-healing path a mob
	-- unloaded mid-evade takes: `grug_evading` lives in self.temp and does not
	-- survive, the persisted `_grug_speed_base` does, and the first tick after
	-- reactivation restores.
	if self.temp and self.temp.grug_evading then
		save_speed_base(self)
		self._grug_root_left = nil
		self._grug_stun_left = nil
		self._grug_nova_left = nil
		self._grug_slow_left = nil
		self._grug_slow_factor = nil
		local base = self._grug_speed_base
		local run = base.run or base.walk or 0
		self.walk_velocity = run * grug_mobs.EVADE_SPEED_FACTOR
		self.run_velocity = run * grug_mobs.EVADE_SPEED_FACTOR
		return
	end
	if (self._grug_nova_left or 0) > 0 and (self._grug_root_left or 0) > 0
			and self.health > 0 then
		self.temp = self.temp or {}
		self.temp.grug_ice_tick = (self.temp.grug_ice_tick or 0) + dtime
		if self.temp.grug_ice_tick >= 0.3 then
			self.temp.grug_ice_tick = 0
			grug_core.emit_root_crystals(self.object)
		end
	end
	if not self._grug_speed_base then
		return
	end
	local stunned = (self._grug_stun_left or 0) > 0
	if (self._grug_nova_left or 0) > 0 then
		self._grug_nova_left = math.max(0, self._grug_nova_left - dtime)
	end
	if (self._grug_root_left or 0) > 0 then
		self._grug_root_left = self._grug_root_left - dtime
		if self._grug_root_left > 0 then
			return
		end
		self._grug_root_left = nil
	end
	if (self._grug_slow_left or 0) > 0 then
		-- The slow clock advances during stun, but starts only after root.
		local factor = self._grug_slow_factor or 0.5
		self._grug_slow_left = self._grug_slow_left - dtime
		if self._grug_slow_left > 0 and not stunned then
			self.walk_velocity = self._grug_speed_base.walk * factor
			self.run_velocity = self._grug_speed_base.run * factor
			return
		end
	end
	if stunned then
		self.walk_velocity, self.run_velocity = 0, 0
		return
	end
	-- All effects expired (or stale state from an old/broken save): restore.
	local base = self._grug_speed_base
	local prototype = core.registered_entities[self.name]
	self.walk_velocity = base.walk
	self.run_velocity = base.run
	if prototype then
		if base.walk == prototype.walk_velocity then self.walk_velocity = nil end
		if base.run == prototype.run_velocity then self.run_velocity = nil end
	end
	self._grug_speed_base = nil
	self._grug_root_left = nil
	self._grug_slow_left = nil
	self._grug_slow_factor = nil
end

--
-- Put an object down so its FEET land on `pos`, not its origin.
--
-- An entity's position IS its collisionbox origin, and several of our meshes
-- have a box that reaches BELOW it: the Stone/Mesa Golem's floor is -1
-- (golem.lua — the mesh spans -10..+7.24 model units around its origin) and
-- the Giant Spider's is -0.4. Dropped at a ground position as-is, those mobs
-- stand buried up to the waist and mobs_redo's own stuck handling has to dig
-- them out. mobs_redo's ABM spawner does the same correction inline before
-- core.add_entity (spawn_action: `pos.y = pos.y + _y` with
-- `_y = -collisionbox[2]`); mobs:add_mob does not, and neither does a bare
-- set_pos, so every hand placement in this mod goes through here.
--
-- Reads the box off the LIVE OBJECT, never off the def, because only the
-- object reflects the entity's ACTUAL size right now: mob_activate applies
-- base_colbox, a child mob is scaled to half, and a tier promotion
-- (levels.lua set_tier: elite x1.4, rare x2) rescales it again. NB the tier
-- scale is NOT yet applied when grug_mobs.add_mob below runs — set_tier is
-- called by the CALLER afterwards — which is exactly why rares.lua calls this
-- a second time once the rare has been promoted.
--
-- Idempotent and absolute: it computes from the GROUND position it is handed,
-- not from where the object currently is, so calling it twice (or after a
-- rescale) always lands the same way.
--
function grug_mobs.place_on_ground(obj, pos)
	if not obj or not pos then
		return
	end
	local props = obj:get_properties()
	local box = props and props.collisionbox
	local lift = (box and box[2] and box[2] < 0) and -box[2] or 0
	obj:set_pos({x = pos.x, y = pos.y + lift, z = pos.z})
end

--
-- "Evading" (Round 36 §2.14.1): a press at, or a hit on, a mob evading home
-- after a leash reset (aggro.lua) tells the player why nothing happens, in the
-- one-line flash the skill refusals use. At most once per EVADE_NOTICE_US per
-- player, so a held button or a burst of hits cannot repeat it.
--
local EVADE_NOTICE_US = 1500000 -- the flash's own lifetime
local evade_notices = {} -- player name -> core.get_us_time() of the last one

function grug_mobs.evade_notice(player)
	local name = player:get_player_name()
	local now = core.get_us_time()
	local last = evade_notices[name]
	if last and now - last < EVADE_NOTICE_US then
		return false
	end
	evade_notices[name] = now
	grug_core.flash(player, "Evading")
	return true
end

-- A hit the evade cancels (the do_punch wrapper below): only a cast or a
-- projectile already under way (`grug_core.in_ability_punch`) says
-- "Evading". A press answers in grug_abilities/input.lua, on a fresh press
-- only; the native punch packets a held button keeps sending never do, so a
-- held press stays quiet (classes.md §2b).
function grug_mobs.evade_hit_notice(hitter)
	if hitter and core.is_player(hitter) and grug_core.in_ability_punch then
		return grug_mobs.evade_notice(hitter)
	end
	return false
end

core.register_on_leaveplayer(function(player)
	evade_notices[player:get_player_name()] = nil
end)

--
-- Hand placement of a mob (rares.lua, camps.lua): mobs:add_mob plus the
-- ground correction above, which add_mob skips.
--
-- Returns the luaentity, or nil when mobs:add_mob declined (no player in
-- range, active mob limit, unknown entity) — never an error, both callers
-- treat a decline as "try again next tick".
--
function grug_mobs.add_mob(pos, def)
	local ent = mobs:add_mob(pos, def)
	if not ent or not ent.object then
		return nil
	end
	grug_mobs.place_on_ground(ent.object, pos)
	return ent
end

--
-- WP13 character visuals. A definition may carry `_grug_visual` -- a spec table
-- or a function(self) -> spec -- and grug_visuals composes race skin, armor
-- overlays and the visible weapon from it
-- (docs/research/wp13-character-visuals-contract.md §2).
--
-- INERT WITHOUT THE MOD: no dependency, no registration, nothing to configure.
-- A mob without the field never reaches this function at all, and a mob with
-- one keeps its own def textures while grug_visuals is absent.
--
-- mobs_redo copies only a whitelisted set of def fields onto the entity
-- (api.lua register_mob), so `_grug_visual` never arrives on `self`: the
-- registration captures it as an upvalue and hands it in here.
--
-- ensure_init FIRST, so a spec that reads `self._grug_level` (the guards, whose
-- armor bracket follows their level) sees the assigned value rather than nil on
-- the very first activation. It is idempotent and already called from two other
-- places.
--
-- grug_mobs.set_base_texture rather than a plain property write: the composed
-- skin has to become the PRISTINE list the tier tint is layered on
-- (levels.lua).
local function apply_visual(self, cfg)
	if not core.global_exists("grug_visuals") then
		return
	end
	grug_mobs.ensure_init(self)
	grug_visuals.apply_entity(self, cfg, grug_mobs.set_base_texture)
end

-- The definition of every registration as it was handed in (verbs already
-- installed, none of the wrappers below), for sub-types (subtypes.lua, Round
-- 28 ruling 35) that reuse a base's model, animations and behaviour.
local base_defs = {}

-- A fresh deep copy of a registration's original definition, or nil.
function grug_mobs.copy_base_def(name)
	local def = base_defs[name]
	return def and table.copy(def) or nil
end

-- name -> `_grug_visual` of the families with a composed look, so a mob whose
-- level changes after activation (grug_mobs.relevel) can recompose its
-- level-dependent look (a guard's or bandit's armour bracket).
local visual_configs = {}

function grug_mobs.refresh_visual(self)
	local cfg = self and visual_configs[self.name]
	if cfg then
		apply_visual(self, cfg)
		-- A sub-type's zone tint goes back on top of the recomposed skin
		-- (subtypes.lua, loaded after this file).
		if grug_mobs.reapply_zone_variant then
			grug_mobs.reapply_zone_variant(self)
		end
	end
end

function grug_mobs.register_mob(name, def)
	-- Round 38: the registered description is the names file's one name for
	-- the entity where it has one (names.lua), so no second copy shows.
	local only = grug_mobs.names and grug_mobs.names.only(name:match("^grug_mobs:(.+)$") or name)
	if only then def.description = only end
	base_defs[name] = table.copy(def)
	-- The family voice (voices.lua); a sub-type copies `_grug_voice` with its
	-- base definition and gets the same voice here.
	grug_mobs.apply_voice(name, def)
	local hp_bar_presentation = def._grug_hp_bar_presentation
	if not def._grug_fixed_level and
			(def.walk_velocity or 1) > grug_mobs.CALM_WALK_MAX then
		error("[grug_mobs] " .. name .. ": walk_velocity " ..
			tostring(def.walk_velocity) .. " exceeds the calm roaming pace " ..
			grug_mobs.CALM_WALK_MAX .. " (use run_velocity for combat speed)")
	end
	local disposition = grug_mobs.apply_disposition(name, def)
	-- NB no blanket `attack_npcs = false` here any more (user ruling, playtest
	-- round 2, 2026-09-15). Hostiles and guards may fight each other, so a
	-- hostile keeps mobs_redo's own default; what a hostile may never touch is a
	-- NON-COMBATANT settlement NPC, and that veto lives on the target
	-- (`grug_mobs.noncombatant`, verbs.lua, plus the GRUG PATCH it names in
	-- general_attack) rather than in a field of every attacker.
	-- Level/tier config + stat derivation (levels.lua); HP, damage and XP
	-- are engine-owned from here on, the def must not hand-set them.
	grug_mobs.register_level_cfg(name, def)
	grug_mobs.registered_cadence[name] = true
	-- Hostile-role derivation for the start-footprint spawn refusal
	-- (spawn_policy.lua). Must run BEFORE mobs:register_mob copies the def
	-- into the entity prototype, and it reads the def fields the verbs have
	-- already installed (verbs.lua contract: verbs first, register after).
	grug_mobs.register_spawn_role(name, def)
	-- Aggro config: mobs_redo does not copy custom def fields onto the
	-- entity, so it is published on the registered prototype below
	-- (grug_mobs.publish_aggro_fields, aggro.lua).
	local aggro_cfg = {
		damage_pursuit = def.type ~= "npc" and def.passive ~= true
			and def.attack_type ~= nil and not def._grug_no_leash
			and (def._grug_tier == nil or def._grug_tier == "normal"
				or def._grug_tier == "elite"),
		no_leash = def._grug_no_leash,
		soft_deaggro = def._grug_soft_deaggro,
		leash_range = def._grug_leash_range,
		-- "This mob may target NOBODY on sight" — see publish_aggro_fields.
		-- DERIVED, not a def flag: it is exactly the conjunction
		-- general_attack's own candidate filter tests (api.lua: the player
		-- test and the three mob-type tests), so it can never drift out of
		-- sync with the fields it summarises. Both player fields default
		-- to TRUE in api.lua's mob_class defaults, hence the
		-- explicit `== false`; the two mob fields default to false.
		no_acquire = def.attack_players == false and def.attack_npcs == false
			and not def.attack_animals and not def.attack_monsters,
	}
	local faction = def._grug_faction
	-- Race-perk key (world.md §7): players holding this perk are dropped
	-- as targets, day and night, unless they provoked the mob (the undead
	-- passive; the zombie family's base defs carry it, sub-types copy it).
	local truce_perk = def._grug_truce_perk
	if def._grug_spawn_domains then
		spawn_domains[name] = grug_mobs.compile_spawn_domains(
			def._grug_spawn_domains, name)
	end
	if def._grug_spawn_check then
		spawn_checks[name] = def._grug_spawn_check
	end

	-- This wrapper owns the early evade veto, runtime-field installation and
	-- the mob definition's original do_punch. Player-hit side effects and lethal
	-- credit run later through accepted_player_punch, after this callback and
	-- CMI have both accepted. NB any truthy do_punch return cancels.
	local old_do_punch = def.do_punch
	def.do_punch = function(self, hitter, tflp, tool_capabilities, dir, damage)
		-- Close the one-second sampling boundary for grouped encounters. A
		-- punch attempt is conservatively activity even when a later veto makes
		-- it deal no damage; delaying a reset is safe, healing another royal or
		-- dragon actor on the frame combat begins is not.
		grug_mobs.touch_boss_activity(self)
		if hitter and core.is_player(hitter) and grug_core.is_stunned(hitter)
				and not grug_core.in_ability_punch then return true end
		--
		-- EVADE = UNTOUCHABLE (combat_stats.md §4). An evading mob (aggro.lua)
		-- cancels EVERY punch outright. Only the boss-activity touch and the
		-- stunned-hitter cancel above run before it, so nothing below it —
		-- provocation memory, drop tag, threat, rage, kill credit, XP — ever
		-- sees the hit.
		--
		-- The cancel IS mobs_redo's do_punch contract, and this is the one place
		-- where the AGENTS.md gotcha ("any truthy return cancels the punch, the
		-- api.lua comment claims the opposite") is the FEATURE. api.lua on_punch
		-- (the do_punch test) reads `if self.do_punch and not self:do_punch(...) == false then
		-- return true end`, which parses as `(not result) == false` — i.e. it
		-- bails on a TRUTHY result. That `return true` sits BEFORE the weapon
		-- wear, before hit sound and blood particles, before health
		-- subtraction and check_for_death, before knockback and before the
		-- retaliation + group alert that would otherwise hand the evader a
		-- fresh target (all later in api.lua on_punch). So: no
		-- damage, no wear, no feedback, no aggro — exactly the spec.
		--
		-- on_punch previews the damage remainder before this wrapper only so the
		-- later accepted hook sees the right lethal integer. The accepted-commit
		-- patch sits after do_punch/CMI, so this cancel advances neither damage
		-- remainder nor swing-proc progress and cannot leak a Mighty Blow bonus.
		-- Environmental damage (lava, drowning) bypasses on_punch altogether
		-- and is not an "attack"; it still applies.
		--
		-- A player's cast or projectile that still reaches an evader (presses
		-- never aim at one, grug_abilities valid_target) answers with the same
		-- "Evading" notice as a press (Round 36 §2.14.1), never with silence;
		-- a held button's punch packets stay quiet (evade_hit_notice).
		--
		if self.temp and self.temp.grug_evading then
			grug_mobs.evade_hit_notice(hitter)
			return true
		end
		-- A mob can be punched before its first do_custom tick, and the XP
		-- below needs its level: initialize here too (idempotent).
		grug_mobs.ensure_init(self)
		if old_do_punch then
			return old_do_punch(self, hitter, tflp, tool_capabilities, dir, damage)
		end
	end

	-- Does the truce currently protect this player from this mob?
	-- (truce perk race, and the player has not provoked THIS mob; no clock)
	-- An Expedition's mob (`_grug_expedition`, grug_expeditions/packs.lua)
	-- keeps no truce (round72-plan.md §2.9): one test here covers the target
	-- veto and the per-step drop below.
	local function truce_active(self, player)
		return not self._grug_expedition
			and grug_core.get_race_perk(player, truce_perk) ~= nil
			and not (self.temp and self.temp.grug_provoked
				and self.temp.grug_provoked[player:get_player_name()])
	end

	-- Faction-aware target acquisition (combat_stats.md §4, WP6): a faction
	-- mob never targets its OWN faction — and never targets factionless
	-- players either. Those are brand-new characters who have not chosen a
	-- side yet (still on the spawn platform); letting faction guards hunt
	-- them would be pure griefing. Monsters have no faction and are
	-- unaffected -- unless their spawner hands one an instance faction (the
	-- Undead King's Bone Call raiders, bosses.lua; Round 37 MP).
	local function faction_veto(s, player)
		local own = faction or s._grug_faction
		if not own then
			return false
		end
		local pf = grug_core.get_player_faction(player:get_player_name())
		return pf == nil or pf == own
	end

	local visual_cfg = def._grug_visual
	visual_configs[name] = visual_cfg
	if visual_cfg then
		local old_after_activate = def.after_activate
		def.after_activate = function(self, staticdata, mob_def, dtime)
			apply_visual(self, visual_cfg)
			if old_after_activate then
				return old_after_activate(self, staticdata, mob_def, dtime)
			end
		end
	end

	local old_tag_after_activate = def.after_activate
	def.after_activate = function(self, staticdata, mob_def, dtime)
		-- A saved copy of an actor the map never saves removes itself
		-- before anything else runs (unsaved.lua, Round 84 ELITE).
		if not grug_mobs.unsaved_claim(self) then return end
		-- A stale or second copy of a named rare or a dragon removes itself
		-- before anything else runs (liveness.lua).
		if not grug_mobs.live_claim(self) then return end
		-- An older save's copies of definition fields go (aggro.lua).
		grug_mobs.drop_prototype_copies(self)
		if old_tag_after_activate then
			old_tag_after_activate(self, staticdata, mob_def, dtime)
		end
		-- The definition's faction from the first moment (do_custom stores it
		-- again on the first tick): a guard or King never shows a colour
		-- other than friend or foe (user ruling 2026-11-08).
		if faction and not self._grug_faction then
			self._grug_faction = faction
		end
		-- Round 67 ruling 25: no nametag on a critter (levels.lua).
		if grug_mobs.wants_nametag(self) then
			grug_mobs.ensure_tag_carrier(self)
		end
	end

	grug_mobs.install_flight_nudge(def)
	local old_do_custom = def.do_custom
	def.do_custom = function(self, dtime, moveresult)
		-- First-tick level/stat assignment + per-activation nametag hook.
		grug_mobs.ensure_init(self)
		grug_mobs.tick_speed_effects(self, dtime)
		grug_mobs.leash_tick(self, dtime)
		-- A night mob by day leaves (dawn.lua); one field test for the rest.
		if grug_mobs.dawn_tick(self, dtime) then
			return false
		end
		-- A mob flagged stuck after a give-up leaves once nobody watches
		-- (room.lua); one field test for the rest.
		if grug_mobs.stuck_tick(self, dtime) then
			return false
		end

		-- Elite/rare wind-up (telegraph.lua). Guarded here so a mob that does
		-- not telegraph pays one table lookup per step and nothing else.
		--
		-- POSITIVE tier test, and it has to stay one (biomes_mobs.md §3.0):
		-- this used to read `self._grug_tier ~= "normal"`, which was correct
		-- only as long as elite and rare were the only tiers that existed —
		-- the moment the `critter` tier landed, that form would have given a
		-- rabbit a 2 s wind-up and a x3 cone hit. The predicate itself lives
		-- in levels.lua next to the TIERS table (one source of truth;
		-- telegraph_tick's own re-check asks the same function).
		if grug_mobs.tier_telegraphs(self._grug_tier) then
			grug_mobs.telegraph_tick(self, dtime)
		end
		-- Named-rare patrol (rares.lua); the flag only exists on the handful
		-- of mobs the rare spawner placed.
		if self._grug_rare_id then
			grug_mobs.rare_tick(self, dtime)
		end
		-- ONE target-acquisition veto consumed by general_attack (GRUG PATCH in
		-- mobs/api.lua general_attack): the mob skips vetoed players and picks the
		-- next-closest viable target instead. A function field is never
		-- serialized into staticdata; do_custom runs before general_attack on
		-- every step, so it is back after each (re)activation in time.
		--
		-- Installed on EVERY mob since the evade rewrite (combat_stats.md §4):
		-- an evading mob acquires no targets at all, which is not a faction or
		-- truce question. A mob with neither of those carries the evade test
		-- alone. Cost: one function call per candidate player per
		-- general_attack, i.e. per mob once a second (api.lua on_step runs it from
		-- the 1 s timer block) over the players inside view_range — nothing.
		--
		-- What it does NOT reach any more: the five passive-prey mobs
		-- (verbs.lua). Its only reader is the GRUG PATCH inside
		-- general_attack (api.lua), and `no_acquire` shadows that whole
		-- method with a no-op on any mob that may target nobody (aggro.lua),
		-- which is exactly those five. So on a stag this closure is installed
		-- and never called. No behaviour is lost — an evading prey mob could
		-- not acquire anything through general_attack either, that being the
		-- point of the shadow — but the veto is a dead field there, and a
		-- future def that gains a target back gets it working again for free,
		-- because `no_acquire` is derived from the same attack_* fields.
		if not self._grug_ignore_player then
			self._grug_ignore_player = function(s, player)
				-- Checked first and cheapest: while evading, everyone is
				-- vetoed (aggro.lua evade_tick).
				if s.temp and s.temp.grug_evading then
					return true
				end
				-- A player this mob gave up as unreachable, until they moved
				-- 8 nodes or 15 s passed (aggro.lua give_up_target).
				-- A bespoke actor's own veto: a dragon ignores players
				-- outside its arena (boss_dragons.lua).
				return grug_mobs.gave_up_on(s, player)
					or (truce_perk and truce_active(s, player))
					or faction_veto(s, player)
					or (s._grug_target_veto ~= nil and s._grug_target_veto(s, player))
			end
		end
		if truce_perk then
			-- Belt and braces for acquisition paths that bypass
			-- general_attack (group_attack pile-ons, do_attack calls):
			-- drop unprovoked truce players again.
			if self.state == "attack" and self.attack
					and core.is_player(self.attack)
					and truce_active(self, self.attack) then
				self:stop_attack()
			end
		end
		if faction and not self._grug_faction then
			-- Store the faction on the entity (every activation, first tick)
			-- so other systems can read it via get_object_faction.
			self._grug_faction = faction
		end
		if self._grug_faction then
			-- Never attack the own faction (e.g. after provoking/group_attack).
			if self.state == "attack" and self.attack and
					grug_factions.get_object_faction(self.attack) ==
						self._grug_faction then
				self:stop_attack()
			end
		end
		if old_do_custom then
			return old_do_custom(self, dtime, moveresult)
		end
	end

	if def._grug_swimmer then
		grug_mobs.prepare_swimmer_def(name, def)
	end
	-- An amphibian (`_grug_amphibian`, Round 51 FM: tortoise, frog,
	-- crocodile, Shore Crab and Reef Lurker, and their sub-types through the
	-- copied base definition) swims at one height in water (mobs/api.lua
	-- grug_float_hold); water never hurts it. Every other floating mob keeps
	-- mobs_redo's float, which lifts a water-hurt mob out of the water.
	if def._grug_amphibian then
		assert((def.water_damage or 0) == 0,
			name .. ": an _grug_amphibian takes no water damage")
	end
	mobs:register_mob(name, def)
	if def._grug_amphibian then
		core.registered_entities[name]._grug_amphibian = true
	end
	if def._grug_swimmer then
		grug_mobs.install_swimmer_guard(name, def)
	end
	-- An air flier plays its fly clip in the air (flight.lua), a floating
	-- amphibian with a swim clip that clip in water (swimmer.lua).
	grug_mobs.install_flier_animation(name)
	grug_mobs.install_swim_animation(name)
	-- Target acquisition can happen after do_custom in mobs_redo's one-second
	-- general_attack pass, or before the first custom tick through group alert.
	-- Put the boss-group activity seam on the registered prototype so every
	-- accepted do_attack path publishes immediately; this does not touch the
	-- separate pursuit damage/contact clocks.
	local prototype = core.registered_entities[name]
	local native_do_attack = prototype.do_attack or mobs.mob_class.do_attack
	-- Targeting is combat (Round 72, round72-plan.md §2.1): the player a
	-- do_attack call leaves as `self.attack` is engaged with this mob from
	-- that moment (grug_core.engage_mob), not only from the first hit or
	-- threat gain. This wrapper is the one seam: mobs_redo sets `self.attack`
	-- to a player nowhere else, and every way to a target calls it (sight in
	-- general_attack, the group alert and retaliation in on_punch, the camp
	-- and pack-hunter calls in verbs.lua, a threat switch, a taunt, a pack's
	-- pull, kings and guards alike). mobs_redo's do_attack returns early for
	-- a mob already attacking, so the test is the target the call left, not
	-- the call. A target the next do_custom drops again is not engaged: an
	-- evader's (aggro.lua evade_tick), a player under the truce, a player of
	-- the mob's own faction (the sweeps in do_custom above). Leaving combat is
	-- unchanged: stop_attack, prune_engagement, clear_threat, death, unload.
	-- Cost: one comparison per do_attack call, an event, never a tick.
	local function holds_target(self, target)
		if self.attack ~= target or not core.is_player(target)
				or (self.temp and self.temp.grug_evading)
				or (truce_perk and truce_active(self, target)) then
			return false
		end
		local own = faction or self._grug_faction
		return not (own and grug_factions.get_object_faction(target) == own)
	end
	prototype.do_attack = function(self, target, force)
		grug_mobs.touch_boss_activity(self)
		local result = native_do_attack(self, target, force)
		if holds_target(self, target) then grug_core.engage_mob(self, target) end
		-- A mob of an Expedition's pack brings the whole pack (packs.lua).
		if self._grug_pack then grug_mobs.pack_contact(self, target) end
		return result
	end
	-- mobs_redo copies a fixed field set from the source definition. Install
	-- our presentation metadata on the registered Lua-entity prototype so
	-- tag carriers can read it from actual instances after activation.
	if hp_bar_presentation then
		assert(grug_core.register_hp_bar_presentation(name,
			hp_bar_presentation))
	end
	-- mobs_redo copies an explicit field whitelist, so publish the aggro
	-- config on its canonical registered prototype after registration. Live
	-- entities inherit it directly from that prototype; group alert may
	-- acquire before the first custom tick, and the candidate policy is
	-- already there, so first aggro starts the grace clock exactly.
	grug_mobs.publish_aggro_fields(prototype, aggro_cfg)
	if disposition then
		core.registered_entities[name]._grug_disposition = disposition
	end
	-- An authored actor by definition (the dragons, the rift boss): exempt
	-- from mobs_redo's active-mob limit and its count (Round 37 MP, the GRUG
	-- PATCH `grug_authored` in mobs/api.lua).
	if def._grug_authored then
		core.registered_entities[name]._grug_authored = true
	end
	-- Out of reach, reset at once, by definition (Round 72 GUARDNAV; read by
	-- aggro.lua grug_mobs.reach_reset).
	if def._grug_reach_reset then
		core.registered_entities[name]._grug_reach_reset = true
	end
	-- Never saved with the map, by definition (Round 84 ELITE; unsaved.lua).
	if def._grug_unsaved then
		core.registered_entities[name]._grug_unsaved = true
	end
end

local modpath = core.get_modpath(core.get_current_modname())
-- Round 28: the per-zone spawn data (palettes, spawn recipes) first;
-- spawn_policy.lua reads the palettes from it.
dofile(modpath .. "/spawn_regions.lua")
dofile(modpath .. "/spawn_policy.lua")
-- Round 38: every mob's name by slot (data/names.json); levels.lua applies it.
dofile(modpath .. "/names.lua")
dofile(modpath .. "/density.lua")
grug_mobs.install_spawn_clock_wrapper()
-- Round 30: retired and merged spawn ABMs; before any mob file adds a row.
dofile(modpath .. "/spawn_abms.lua")
-- Round 67: room for a body (wide spawns, the tier scale, stuck mobs).
dofile(modpath .. "/room.lua")
dofile(modpath .. "/levels.lua")
dofile(modpath .. "/aggro.lua")
dofile(modpath .. "/dawn.lua")
dofile(modpath .. "/roam_avoid.lua")
dofile(modpath .. "/idle_health.lua")
-- The reset rules of kings, Generals and bosses: the boss floor (Round 72).
dofile(modpath .. "/boss_floor.lua")
dofile(modpath .. "/flight.lua")
dofile(modpath .. "/swimmer.lua")
-- Round 28 rulings 5-7: environmental damage shares, separation, knockback.
dofile(modpath .. "/env_damage.lua")
dofile(modpath .. "/separation.lua")
-- Round 88: how hard each mob's hit pushes a player (its weight class).
dofile(modpath .. "/knockback.lua")
dofile(modpath .. "/verbs.lua")
dofile(modpath .. "/voices.lua")
dofile(modpath .. "/disposition.lua")
dofile(modpath .. "/telegraph.lua")
-- Round 89.2 KIT: the bosses' skill clock, warning line and charge.
dofile(modpath .. "/boss_kit.lua")
-- Round 37 MP: liveness of the named rares and the dragons (MOC-01, MOC-03).
dofile(modpath .. "/liveness.lua")
-- Round 84 ELITE: the actors the map never saves (leaders, the rift boss).
dofile(modpath .. "/unsaved.lua")
-- Round 42 DR: settlement NPCs open, pass and close doors (before the walks).
dofile(modpath .. "/npc_doors.lua")
-- 0.49.1 DOOR: a click on a closed door in front of a dialog NPC opens the door.
dofile(modpath .. "/door_click.lua")
dofile(modpath .. "/patrol.lua")
-- Round 42 NV3: the settlement route cache on the fixed walks.
dofile(modpath .. "/routes.lua")
dofile(modpath .. "/target_frame.lua")
-- Round 89.2 MODELS: the Expedition bosses' bodies (data; before the mob files).
dofile(modpath .. "/boss_bodies.lua")
dofile(modpath .. "/items.lua")
dofile(modpath .. "/boar.lua")
dofile(modpath .. "/zombie.lua")
-- Settled + forest-pair roster (biomes_mobs.md §3.1, WP6/T5).
dofile(modpath .. "/boar_variants.lua")
dofile(modpath .. "/rabbit.lua")
dofile(modpath .. "/wolf.lua")
dofile(modpath .. "/bear.lua")
dofile(modpath .. "/stag.lua")
dofile(modpath .. "/spider.lua")
dofile(modpath .. "/skeleton_archer.lua")
-- Mountain pair, savanna extras and jungle group (biomes_mobs.md §3.1,
-- WP6/T6).
dofile(modpath .. "/eagle.lua")
dofile(modpath .. "/golem.lua")
-- Round 89.2 FLINT: Flintback on his own body (after golem.lua: its rock).
dofile(modpath .. "/flintback.lua")
dofile(modpath .. "/ram.lua")
dofile(modpath .. "/hyena.lua")
dofile(modpath .. "/zebra.lua")
dofile(modpath .. "/jungle_lynx.lua")
dofile(modpath .. "/panther.lua")
dofile(modpath .. "/serpent.lua")
dofile(modpath .. "/jungle_ape.lua")
dofile(modpath .. "/parrot.lua")
dofile(modpath .. "/kraken.lua")
dofile(modpath .. "/reed_angelfish.lua")
-- Round 51: the water families (biomes_mobs.md "Round 51 water families"):
-- the amphibians and the swimmers; their sub-types come with subtypes.lua.
dofile(modpath .. "/tortoise.lua")
dofile(modpath .. "/frog.lua")
dofile(modpath .. "/stingray.lua")
dofile(modpath .. "/shark.lua")
dofile(modpath .. "/goby.lua")
-- Swamp, shore and war coast + the humanoid camp mechanism
-- (biomes_mobs.md §3.1/§4, WP6/T7). skeleton_raider.lua reuses the arrow
-- entity registered by skeleton_archer.lua above, so it must come after it;
-- camps.lua registers the camp TYPES and therefore comes after the two camp
-- families it names.
dofile(modpath .. "/crocodile.lua")
dofile(modpath .. "/bog_ooze.lua")
dofile(modpath .. "/gull.lua")
dofile(modpath .. "/carrion_crow.lua")
dofile(modpath .. "/skeleton_raider.lua")
-- Round 89.2 NEMM: The Second Shift's boss on his own body and kit.
dofile(modpath .. "/auditor_nemm.lua")
dofile(modpath .. "/bandit.lua")
dofile(modpath .. "/bandit_archer.lua")
dofile(modpath .. "/mirefolk.lua")
-- Round 31 PvP garrisons: the pure rules over lane S's catalogue and the
-- Astra names (data/pvp_names.json, a copy of
-- docs/planning/round31/pvp-names.json). guard.lua and bosses.lua register
-- the captains, Generals and bodyguards from them; start_npcs.lua places them.
do
	local handle = assert(io.open(modpath .. "/data/pvp_names.json", "r"))
	local names = core.parse_json(handle:read("*a"))
	handle:close()
	local wp40 = core.get_modpath("grug_mapgen") .. "/wp40"
	grug_mobs.pvp_garrison = dofile(modpath .. "/pvp_garrison.lua").new(
		dofile(wp40 .. "/r31_pvp_catalog.lua"), names,
		-- Round 58: the mining camps and the camps under construction
		dofile(wp40 .. "/r58_camp_catalog.lua"))
end
-- Faction guards + military outposts (world.md §4, WP6/T8): guard.lua must
-- come before camps.lua, which names the two guard mobs in its camp types.
dofile(modpath .. "/guard.lua")
dofile(modpath .. "/boss_dragons.lua")
dofile(modpath .. "/bosses.lua")
dofile(modpath .. "/camps.lua")
-- WP13 start settlements: the flair/quest NPC families first (start_npcs.lua
-- resolves their entity names), then the socket-driven placement engine,
-- which must come after guard.lua because it places the two faction guards.
dofile(modpath .. "/start_villagers.lua")
dofile(modpath .. "/start_npcs.lua")
dofile(modpath .. "/capital_displays.lua")
-- The 2026-08-08 critter round (biomes_mobs.md §3.0, WP36): the two cave
-- critters — the underground had none at all — plus the two surface ones.
-- All four run on the `critter` tier of levels.lua, so they must come after
-- it; bone_weevil.lua shares cave_crawler.lua's mesh but needs no load order
-- (a mesh is a file name, not a registration).
dofile(modpath .. "/cave_bat.lua")
dofile(modpath .. "/cave_crawler.lua")
dofile(modpath .. "/zero_asset_variants.lua")
dofile(modpath .. "/start_zone_families.lua")
dofile(modpath .. "/night_families.lua")
dofile(modpath .. "/goblin_miners.lua")
dofile(modpath .. "/oerkki.lua")
dofile(modpath .. "/glowwing.lua")
dofile(modpath .. "/crystal_shard.lua")
dofile(modpath .. "/dungeon_master.lua")
dofile(modpath .. "/lava_flan.lua")
dofile(modpath .. "/ember_wisp.lua")
dofile(modpath .. "/land_guard.lua")
-- Round 89.2 DUE: The Last Mint's boss on his own body (after boss_kit.lua and boss_bodies.lua).
dofile(modpath .. "/duewarden.lua")
dofile(modpath .. "/rift_spawn.lua")
-- Round 46 lane DP: the depth pulse (its roster names the mobs above).
dofile(modpath .. "/depth_pulse.lua")
-- Round 36: the rift at one clash site, its void crack and the rift boss.
dofile(modpath .. "/rift.lua")
dofile(modpath .. "/war_construct.lua")
dofile(modpath .. "/speargrass_tiger.lua")
dofile(modpath .. "/shore_crab.lua")
dofile(modpath .. "/bog_witch.lua")
dofile(modpath .. "/bone_weevil.lua")
dofile(modpath .. "/bog_fowl.lua")
-- Round 90: the Nether's cast, and where it stands and comes back (the layout's
-- placements, its leash, its respawn and the mini-boss's reward).
dofile(modpath .. "/nether_mobs.lua")
dofile(core.get_modpath("grug_mobs") .. "/nether_places.lua")
-- Round 91 ALTAR: the Tithe Altar's arena (after nether_places.lua: it narrows the cast's
-- reach while the altar is not idle).
dofile(modpath .. "/nether_altar.lua")
-- Round 91 BOSS: Yokehorn and the Bailiffs, the altar's boss (after the arena: it
-- registers his hooks there).
dofile(modpath .. "/yokehorn.lua")
-- After the mob files: a rare spec names an already registered mob.
dofile(modpath .. "/rares.lua")
-- Round 28 rulings 35 and 36: data-driven sub-types copy a registered base,
-- loot items and drop tables by level band.
dofile(modpath .. "/subtypes.lua")
