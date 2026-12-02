--
-- Elite/rare wind-up telegraph (docs/design/combat_stats.md §3 readability
-- rules: "elites telegraph: 2 s wind-up (stop, sound, !! nametag, particle
-- burst) then a x3 cone hit — the same mechanic later scales up to bosses").
--
-- Automatic for every mob whose tier is "elite" or "rare" (levels.lua sets
-- self._grug_tier). No def opt-in, no per-mob code: init.lua's do_custom
-- wrapper calls grug_mobs.telegraph_tick once per step, exactly like
-- leash_tick.
--
-- TIMING (all counted in self.temp, i.e. runtime only — a wind-up never
-- survives an unload, which is the point):
--   * grug_tg_engaged  seconds spent in MELEE combat (state "attack" with a
--                      player target inside 2x reach). Reset whenever combat
--                      stops or the target is not a player. The first wind-up needs FIRST_DELAY of this,
--                      so a fight always opens with normal swings.
--   * grug_tg_cd       cooldown counting down after each resolved wind-up;
--                      the next one may start INTERVAL seconds later.
--   * grug_tg_left     remaining wind-up time; non-nil == winding up. While
--                      it is set in a fight, mobs/api.lua freezes the facing
--                      and pauses the ordinary swings and shots
--                      (`grug_winding_up`), so the cone points where the
--                      target stood at the start and stepping aside dodges.
--
-- Deliberately NOT core.after: the mob can die, be unloaded or leash-reset
-- inside the two seconds (levels.lua/aggro.lua carry the same rule). A
-- countdown that ticks in do_custom simply stops existing with the entity.
--
-- A BOSS WITH A KIT (Round 89.2, boss_kit.lua) decides here too: its kit's
-- `elite` off means no wind-up ever starts; kept, a due wind-up starts only
-- when the kit allows it (no skill running or due, the gap over), and the
-- kit hears of its start and its hit. Every other mob takes the same path
-- as before: one table lookup more.
--

local WINDUP = 2 -- s of wind-up before the hit lands
local INTERVAL = 10 -- s between two wind-ups
local FIRST_DELAY = 4 -- s of melee combat before the first wind-up
local DAMAGE_MULT = 3 -- combat_stats §3: the cone hit is x3 damage
local RANGE_BONUS = 1.5 -- m of reach the cone adds on top of self.reach
-- Cone half-angle: cos(45 deg). A 90 deg wide frontal cone — wide enough to
-- read as "in front of it", narrow enough that stepping aside is a real
-- dodge. Compared against the horizontal (x/z) direction only, so height
-- differences never save or doom anyone.
local CONE_COS = 0.7071

-- Facing direction of the mob. mobs_redo stores a model-orientation offset
-- in self.rotate (radians, api.lua mobs:register_mob) and subtracts it when aiming
-- (yaw_to_pos, api.lua) — so the direction the mob actually looks at is
-- object yaw + rotate, the same sum set_velocity uses (api.lua).
local function facing_dir(self)
	local yaw = self.object:get_yaw() or 0
	return core.yaw_to_dir(yaw + (self.rotate or 0))
end

-- Short, loud warning burst at the mob ("elite_windup" in
-- grug_core/particle_effects.lua). ~0.4 s so it is gone well before the hit
-- lands and can never accumulate.
local function windup_particles(self)
	local pos = self.object:get_pos()
	if not pos then
		return
	end
	grug_core.particles.play("elite_windup", {caster = pos})
end

local function start_windup(self)
	-- root() is exactly a self-root with a reload-safe countdown that ticks
	-- in the same do_custom (init.lua): the mob stops dead for the wind-up
	-- and heals itself out of the effect even if it is unloaded meanwhile.
	-- `own`: a boss refuses a player's root, never his own hold (init.lua).
	grug_mobs.root(self, WINDUP, true)
	self.temp.grug_telegraph = true
	if type(self.update_tag) == "function" then
		self:update_tag() -- levels.lua tag_text prefixes "!! "
	end
	windup_particles(self)
	-- The wind-up cue of the mob's voice family (voices.lua, Round 34 S1b);
	-- the user keeps every family but the humanoids silent here (the dragons
	-- growl at their own wind-ups, boss_dragons.lua).
	local cue = self.sounds and self.sounds.telegraph
	if cue then grug_sounds.play(cue, self.object) end
	self.temp.grug_tg_left = WINDUP
end

-- The payoff: everyone still standing in the frontal cone, in range and in
-- LINE OF SIGHT eats 3x damage. Stepping out of the cone, out of range or
-- behind cover during the two seconds is a clean miss — that IS the mechanic,
-- so nothing here re-checks the target.
-- The mob's own target may have died or logged out; bystanders still get
-- hit.
-- The sight test's height over both ends: 1 for every mob as always; a kit
-- boss (Round 89.2 KIT fix 1) tests from 1.1. On a whole floor `feet + 1`
-- lies on the line between the feet's cell and the one above, and the
-- engine's test takes a half away from zero (util/numeric.h floatToInt):
-- above y 0 the cell above, below y 0 the feet's own, where any node not air
-- stops it (environment.cpp line_of_sight) -- a floor brand under the player
-- or under a boss whose box starts at his feet. 1.1 is the cell above on both
-- sides (grug_expeditions/packs.lua can_strike does the same).
local SIGHT_LIFT, KIT_SIGHT_LIFT = 1, 1.1
-- A kit boss may bring its own sight test (`kit.elite.sight`, boss_kit.lua; Round
-- 89.2 DUE): the engine's stops at every node that is not air, so on a floor of
-- stairs a floor brand in the cell over a step stops a line between two levels.

local function resolve(self, lift, sight)
	local pos = self.object and self.object:get_pos()
	if not pos then
		return
	end
	local range = (self.reach or 3) + RANGE_BONUS
	local base_damage = self.damage or 1
	-- Zero is an explicitly supported global attack multiplier. Do not revive
	-- it through the historical minimum-one positive-hit rounding rule.
	if base_damage <= 0 then return end
	local dmg = math.max(1, math.floor(base_damage * DAMAGE_MULT + 0.5))
	local dir = facing_dir(self)
	-- The hit itself: an arc sweeps across the cone at the mob's reach,
	-- whether or not anyone is still standing in it (Round 40 PM).
	grug_core.particles.play("elite_cone", {caster = pos, dir = dir, reach = self.reach or 3})
	local players = core.get_connected_players()
	for i = 1, #players do
		local p = players[i]
		local pp = p:get_pos()
		-- Players this mob may not target at all are not collateral either:
		-- the SAME veto general_attack consumes (init.lua's
		-- `_grug_ignore_player` — own-faction/factionless players for a
		-- faction NPC, unprovoked truce players). Without it an
		-- elite GUARD would slam its own faction's players standing next to
		-- it, which no acquisition path would ever have allowed.
		if pp and p:get_hp() > 0
				and not (self._grug_ignore_player and
					self:_grug_ignore_player(p))
				and vector.distance(pos, pp) <= range then
			local dx, dz = pp.x - pos.x, pp.z - pos.z
			local len = math.sqrt(dx * dx + dz * dz)
			-- Standing exactly inside the mob has no direction; count it as
			-- a hit rather than letting it divide by zero.
			local in_cone = len < 0.01 or
				(dx / len) * dir.x + (dz / len) * dir.z >= CONE_COS
			-- TERRAIN DODGE. The cone is a geometric test, so without this a
			-- player who ducked behind a rock, a tree trunk or a wall corner
			-- inside the two seconds still ate the x3 hit — and "step out of
			-- the way during the wind-up" is the advertised mechanic
			-- (combat_stats §3 readability rules), not a suggestion. A blocked
			-- player is a clean miss, exactly like one who left the cone.
			-- Cost is bounded: at most a handful of players are within a
			-- 3.5 m radius, and this only runs on the frame a wind-up
			-- resolves (once per 10 s per elite).
			if in_cone and (sight or core.line_of_sight)(vector.offset(pos, 0, lift, 0),
					vector.offset(pp, 0, lift, 0)) then
				-- Full punch interval 1.4 like grug_core's ability damage:
				-- armor groups, the central dodge roll and absorb shields
				-- all apply (grug_core/combat.lua:442ff).
				p:punch(self.object, 1.4, {
					full_punch_interval = 1.4,
					damage_groups = {fleshy = dmg},
				}, nil)
			end
		end
	end
end

-- Called every step from init.lua's do_custom wrapper (guarded there by the
-- tier, so normal mobs never enter this function).
function grug_mobs.telegraph_tick(self, dtime)
	-- Same predicate as the caller's gate, from the same place: the
	-- `telegraph` flag on levels.lua's TIERS table. This function is public,
	-- so the re-check stays — but it must never become a second, independent
	-- list of tier names (it used to be `tier ~= "elite" and tier ~= "rare"`,
	-- while the gate in init.lua tested `tier ~= "normal"`; two spellings of
	-- one rule are how the critter tier would have slipped through one of
	-- them).
	if not grug_mobs.tier_telegraphs(self._grug_tier) then
		return
	end
	local kits = grug_mobs.boss_kits
	local kit = kits and kits[self.name]
	if kit and not kit.elite then
		return
	end
	self.temp = self.temp or {}
	local t = self.temp

	if t.grug_tg_left then
		t.grug_tg_left = t.grug_tg_left - dtime
		if t.grug_tg_left > 0 then
			return
		end
		t.grug_tg_left = nil
		resolve(self, kit and KIT_SIGHT_LIFT or SIGHT_LIFT, kit and kit.elite.sight)
		-- The cone hit was this attack: the ordinary swings, paused for the
		-- wind-up (mobs/api.lua grug_winding_up), resume one interval later
		-- instead of landing a banked swing right on top of it.
		self.punch_timer = 0
		t.grug_telegraph = nil
		if type(self.update_tag) == "function" then
			self:update_tag() -- drop the "!! " prefix again
		end
		t.grug_tg_cd = INTERVAL
		if kit then
			grug_mobs.kit_elite_resolved(self)
		end
		return
	end

	-- Not winding up: are we in MELEE combat? A dogshoot elite at range or a
	-- mob still closing in must not wind up into empty air. Only against a
	-- PLAYER (Round 81 ruling 7): the cone hits players only (resolve), so a
	-- fight with a mob, an elite guard against a wolf, stays plain swings.
	if self.state ~= "attack" or not self.attack
			or not core.is_player(self.attack) then
		t.grug_tg_engaged = nil
		return
	end
	local pos = self.object and self.object:get_pos()
	local tpos = self.attack:get_pos()
	if not pos or not tpos then
		return
	end
	if vector.distance(pos, tpos) > (self.reach or 3) * 2 then
		return -- in combat but out of melee: hold the engagement clock
	end
	t.grug_tg_engaged = (t.grug_tg_engaged or 0) + dtime
	if t.grug_tg_engaged < FIRST_DELAY then
		return
	end
	t.grug_tg_cd = (t.grug_tg_cd or 0) - dtime
	if t.grug_tg_cd > 0 then
		return
	end
	if kit and not grug_mobs.kit_elite_may_start(self) then
		return
	end
	start_windup(self)
	if kit then
		grug_mobs.kit_elite_started(self)
	end
end
