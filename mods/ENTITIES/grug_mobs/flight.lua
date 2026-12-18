-- Gentle near-ground drift for free-flying AIR mobs, and the four rules
-- that keep every air flier out of liquids (Round 91.1 BIRDS).
-- Tuning and ownership contract: docs/research/wp40-flight-nudge.md.

local PROBE_INTERVAL = 0.75
local PROBE_DEPTH = 12
local CLEARANCE_LOW = 2
local CLEARANCE_HIGH = 4
local DESCENT_BIAS = -0.65
local ASCENT_BIAS = 0.55
local BIAS_ACCELERATION = 0.8

--
-- OUT OF THE WATER (Round 91.1 BIRDS, round91.1-plan.md §3 "BIRDS", ruling 12).
-- An air flier is a mob with `fly` whose `fly_in` is "air" or a list holding
-- it; a boss (`_grug_boss_id`, a king) and a bespoke `_grug_no_leash` actor
-- keep their own rules. For every other air flier:
--   * it never spawns with its body in a liquid or right over one
--     (flier_spawn_refused: mobs:can_spawn and the spawn ABM's check);
--   * descending with liquid below or ahead it stops descending LIQUID_MARGIN
--     nodes over the surface, in every state, and climbs back to that height
--     when mobs_redo's wander moved it lower for a step or a kept vertical
--     speed (an attack in reach, the run) carried it there. In an attack out
--     of reach mobs_redo's height tracking sets the vertical speed on every
--     step after this tick; there its own test that the node under the
--     flier is air halts it, its feet about a node over the surface. The
--     probe below (at the
--     drift's cadence, also in a fight and on the run) reads the flier's own
--     column and the one it reaches by the next probe, LIQUID_LOOK nodes
--     down, and keeps the higher liquid surface; mobs_redo's own quarter-
--     second read under the feet (`standing_on`) is the last guard. Between
--     two probes a flier at the vertical speed cap (walk_velocity, at most
--     grug_mobs.CALM_WALK_MAX 2.5) falls less than LIQUID_LOOK -
--     LIQUID_MARGIN. A stun stops a flier's descent (stun_vertical);
--   * submerged (mobs_redo's `standing_in` is a liquid) it rises straight
--     at RISE_SPEED to the first air above, searched RISE_SEARCH nodes up
--     once, and is removed when there is none (a roof, the search's end) or
--     it is still under after RISE_LIMIT seconds. While it rises the rest
--     of its step is skipped (no wander, attack or flop sinking);
--   * a player target whose head stays in a liquid for DIVE_LIMIT seconds
--     (checked every DIVE_CHECK s) is out of its reach: the next valid
--     target of its threat list, else its reset (aggro.lua give_up_diver).
--     A swimmer at the surface stays a target; an Expedition's pack keeps
--     its own rule (it never gives up).
-- Runtime state lives in `self.temp` only.
--
local LIQUID_LOOK = 4
local LIQUID_MARGIN = 1
local HOLD_GAIN = 2
local RISE_SPEED = 3
local RISE_SEARCH = 32
local RISE_LIMIT = 10
local RISE_CLEAR = 0.5
local DIVE_CHECK = 0.5
local DIVE_LIMIT = 2

local function approach(value, target, amount)
	if value < target then
		return math.min(value + amount, target)
	end
	return math.max(value - amount, target)
end

local function is_liquid(def)
	return def ~= nil and (((def.groups and def.groups.liquid) or 0) > 0
		or (def.liquidtype or "none") ~= "none")
end

local function air_medium(fly_in)
	if fly_in == "air" then
		return true
	end
	if type(fly_in) == "table" then
		for i = 1, #fly_in do
			if fly_in[i] == "air" then return true end
		end
	end
	return false
end

-- An air flier the liquid rules hold (header above).
local function guarded(self)
	return self.fly == true and air_medium(self.fly_in)
		and self._grug_boss_id == nil and not self._grug_royal_king
		and not self._grug_no_leash
end
grug_mobs.flier_guarded = guarded

local function steering_owned(self)
	return self.state == "attack" or self.state == "runaway" or self.following
		or (self.temp and self.temp.grug_evading)
		or (self._grug_root_left or 0) > 0
end

-- The first node in column x, z from start_y down that is not open air,
-- at most `depth` nodes: "ground" or "liquid" and the top of that node,
-- "open" when every node was known and open, nil when one was unknown.
local function scan_down(x, start_y, z, depth)
	for offset = 0, depth - 1 do
		local node = core.get_node_or_nil({x = x, y = start_y - offset, z = z})
		if not node or node.name == "ignore" then
			return nil
		end
		local def = core.registered_nodes[node.name]
		if not def then
			return nil
		end
		if is_liquid(def) then
			return "liquid", start_y - offset + 0.5
		end
		if def.walkable then
			return "ground", start_y - offset + 0.5
		end
	end
	return "open"
end

local function feet_of(self, pos)
	-- The runtime box field, not a get_properties() table (Round 30 P2).
	local box = mobs.grug_obstacle.mob_cbox(self)
	return pos.y + ((box and box[2]) or 0)
end

-- The drift's clearance and, when the boundary is a liquid, its surface.
local function probe_clearance(self, pos)
	local bottom = feet_of(self, pos)
	local start_y = math.floor(bottom - 0.001)
	local kind, top = scan_down(math.floor(pos.x + 0.5), start_y,
		math.floor(pos.z + 0.5), PROBE_DEPTH)
	if kind == nil then
		return nil
	end
	if kind == "open" then
		-- Every sampled node was known and open. Ground is farther away than
		-- the bounded probe, which is enough information to request gentle
		-- descent.
		return PROBE_DEPTH
	end
	return bottom - top, kind == "liquid" and top or nil
end

-- The liquid probe of a guarded flier: the own column (unless the drift's
-- probe just read it, `own_done`) and, while it descends, the column it
-- reaches by the next probe. Keeps the higher liquid surface in
-- temp.grug_liquid_top (nil: none).
local function probe_liquid(self, temp, pos, velocity, own_done, own_top)
	local start_y = math.floor(feet_of(self, pos) - 0.001)
	local x, z = math.floor(pos.x + 0.5), math.floor(pos.z + 0.5)
	local top = own_top
	if not own_done then
		local kind, y = scan_down(x, start_y, z, LIQUID_LOOK)
		top = kind == "liquid" and y or nil
	end
	local ax = math.floor(pos.x + velocity.x * PROBE_INTERVAL + 0.5)
	local az = math.floor(pos.z + velocity.z * PROBE_INTERVAL + 0.5)
	if velocity.y < 0 and (ax ~= x or az ~= z) then
		local kind, y = scan_down(ax, start_y, az, LIQUID_LOOK)
		if kind == "liquid" and (not top or y > top) then
			top = y
		end
	end
	temp.grug_liquid_top = top
end

local function remove_drowned(self, pos)
	core.log("action", "[grug_mobs] removed a flier stuck in liquid: " ..
		tostring(self.name) .. " at " .. core.pos_to_string(vector.round(pos)))
	mobs:remove(self)
	return true
end

-- The submerged flier's way out. True when the rest of the step is skipped:
-- the flier rises, or it was removed.
local function rise_tick(self, temp, pos, dtime)
	local rise = temp.grug_rise
	if not rise then
		if not is_liquid(core.registered_nodes[self.standing_in]) then
			return false
		end
		-- The search, once: straight up from the node mobs_redo reads as
		-- `standing_in` (feet + 0.25) to the first node that is no liquid.
		local x, z = math.floor(pos.x + 0.5), math.floor(pos.z + 0.5)
		local y0 = math.floor(feet_of(self, pos) + 0.75)
		local surface
		for offset = 0, RISE_SEARCH do
			local node = core.get_node_or_nil({x = x, y = y0 + offset, z = z})
			local def = node and node.name ~= "ignore" and core.registered_nodes[node.name]
			if not def then
				break
			end
			if not is_liquid(def) then
				if offset == 0 then
					-- mobs_redo's quarter-second read is stale: out already.
					return false
				end
				if not def.walkable then
					surface = y0 + offset - 0.5
				end
				break
			end
		end
		if not surface then
			return remove_drowned(self, pos)
		end
		rise = {top = surface, left = RISE_LIMIT}
		temp.grug_rise = rise
		-- The drift starts afresh once the flier is out.
		temp.grug_flight_bias = nil
		temp.grug_flight_applied_y = nil
		temp.grug_flight_clearance = nil
	end
	rise.left = rise.left - dtime
	if rise.left <= 0 then
		temp.grug_rise = nil
		return remove_drowned(self, pos)
	end
	if feet_of(self, pos) >= rise.top + RISE_CLEAR then
		temp.grug_rise = nil
		temp.grug_liquid_top = rise.top
		self.object:set_velocity({x = 0, y = 0, z = 0})
		return false
	end
	self.object:set_velocity({x = 0, y = RISE_SPEED, z = 0})
	return true
end

-- The head point of a player, as the drowning check reads it
-- (grug_core/environment_damage.lua head_node_def).
local function head_in_liquid(player)
	local pos = player:get_pos()
	if not pos then
		return false
	end
	local body = grug_core.player_body(player)
	local box = body.collisionbox
	local node = core.get_node_or_nil({
		x = pos.x,
		y = pos.y + math.min(body.eye_height or 1.47, box and box[5] or math.huge),
		z = pos.z,
	})
	return node ~= nil and is_liquid(core.registered_nodes[node.name])
end

-- A player target under liquid for DIVE_LIMIT seconds is given up.
local function dive_tick(self, temp, dtime)
	local target = self.state == "attack" and self.attack
	if not target or self._grug_pack or not core.is_player(target) then
		temp.grug_dive, temp.grug_dive_acc = nil, nil
		return
	end
	local acc = (temp.grug_dive_acc or 0) + dtime
	if acc < DIVE_CHECK then
		temp.grug_dive_acc = acc
		return
	end
	temp.grug_dive_acc = 0
	if not head_in_liquid(target) then
		temp.grug_dive = nil
		return
	end
	local name = target:get_player_name()
	local dive = temp.grug_dive
	if not dive or dive.name ~= name then
		temp.grug_dive = {name = name, under = 0}
		return
	end
	dive.under = dive.under + acc
	if dive.under >= DIVE_LIMIT then
		temp.grug_dive = nil
		grug_mobs.give_up_diver(self, target)
	end
end

-- The drift (the WP40 contract). Returns the vertical speed it left, and
-- whether its probe ran this step with the liquid surface it found.
local function drift_tick(self, temp, pos, velocity, dtime, guard, owned)
	if owned then
		-- Remove a still-recognizable owned bias. mobs_redo's ordinary
		-- set_velocity preserves Y, including in-reach dogfight movement, so
		-- merely clearing bookkeeping would otherwise leave the bird drifting.
		-- If another branch replaced Y, preserve that new authoritative value.
		local vy = velocity.y
		local previous = temp.grug_flight_bias or 0
		if previous ~= 0 and temp.grug_flight_applied_y ~= nil
				and math.abs(velocity.y - temp.grug_flight_applied_y) <= 0.000001 then
			vy = velocity.y - previous
			self.object:set_velocity({x = velocity.x, y = vy, z = velocity.z})
		end
		temp.grug_flight_bias = nil
		temp.grug_flight_applied_y = nil
		-- Purposeful steering can cross several columns. Never reuse clearance
		-- measured before it began; free flight measures again from the
		-- current position before it applies a ground-relative bias. A
		-- guarded flier keeps the probe's clock running for its liquid probe.
		temp.grug_flight_clearance = nil
		if not guard then
			temp.grug_flight_probe_left = nil
		end
		return vy, false
	end

	local probed, liquid_top = false, nil
	if temp.grug_flight_probe_left == nil then
		local phase = (math.floor(pos.x) + 3 * math.floor(pos.y)
			+ 7 * math.floor(pos.z)) % 16
		temp.grug_flight_probe_left = phase * PROBE_INTERVAL / 16
	end
	temp.grug_flight_probe_left = temp.grug_flight_probe_left - dtime
	if temp.grug_flight_probe_left <= 0 then
		temp.grug_flight_clearance, liquid_top = probe_clearance(self, pos)
		temp.grug_flight_probe_left = PROBE_INTERVAL
		probed = true
	end

	local target = 0
	local clearance = temp.grug_flight_clearance
	if clearance then
		if clearance > CLEARANCE_HIGH then
			target = DESCENT_BIAS
		elseif clearance < CLEARANCE_LOW then
			target = ASCENT_BIAS
		end
	end
	local previous = temp.grug_flight_bias or 0
	if temp.grug_flight_applied_y == nil
			or math.abs(velocity.y - temp.grug_flight_applied_y) > 0.000001 then
		-- Native flight correction replaced the velocity: use its value as the
		-- new baseline instead of subtracting an obsolete additive term.
		previous = 0
	end
	local next_bias = approach(previous, target, BIAS_ACCELERATION * dtime)
	local vy = velocity.y
	if next_bias ~= previous then
		vy = velocity.y - previous + next_bias
		self.object:set_velocity({x = velocity.x, y = vy, z = velocity.z})
	end
	temp.grug_flight_applied_y = vy
	temp.grug_flight_bias = next_bias
	return vy, probed, liquid_top
end

-- True when the flier's step ends here (it rises out of a liquid, or it was
-- removed); install_flight_nudge then returns false to mobs_redo.
function grug_mobs.flight_nudge_tick(self, dtime)
	if not self.fly or not self.object then
		return false
	end
	local guard = guarded(self)
	local drift = self.fly_in == "air"
	if not guard and not drift then
		return false
	end
	self.temp = self.temp or {}
	local temp = self.temp
	local pos = self.object:get_pos()
	if not pos then
		return false
	end
	if guard then
		if rise_tick(self, temp, pos, dtime) then
			return true
		end
		dive_tick(self, temp, dtime)
	end
	local velocity = self.object:get_velocity()
	if not velocity then
		return false
	end

	local owned = steering_owned(self)
	local vy, probed, own_top = velocity.y, false, nil
	if drift then
		vy, probed, own_top = drift_tick(self, temp, pos, velocity, dtime, guard, owned)
	end
	if not guard then
		return false
	end
	-- The liquid probe rides on the drift's probe; without one running (in
	-- a fight, on the run, a flier of the list form) it keeps the same clock.
	if probed then
		probe_liquid(self, temp, pos, velocity, true, own_top)
	elseif owned or not drift then
		if temp.grug_flight_probe_left == nil then
			local phase = (math.floor(pos.x) + 3 * math.floor(pos.y)
				+ 7 * math.floor(pos.z)) % 16
			temp.grug_flight_probe_left = phase * PROBE_INTERVAL / 16
		end
		temp.grug_flight_probe_left = temp.grug_flight_probe_left - dtime
		if temp.grug_flight_probe_left <= 0 then
			temp.grug_flight_probe_left = PROBE_INTERVAL
			probe_liquid(self, temp, pos, velocity, false)
		end
	end
	-- No descent within LIQUID_MARGIN of a liquid surface: inside it the
	-- flier climbs back to it, the faster the deeper it got (mobs_redo's
	-- wander may move it down for a step after this tick; an out-of-reach
	-- attack's height tracking is halted by mobs_redo's own air test).
	local top = temp.grug_liquid_top
	local feet = feet_of(self, pos)
	if is_liquid(core.registered_nodes[self.standing_on]) then
		local on_top = math.floor(feet + 0.25) + 0.5
		if not top or on_top > top then
			top = on_top
		end
	end
	if top and feet - top < LIQUID_MARGIN then
		local hold = (LIQUID_MARGIN - (feet - top)) * HOLD_GAIN
		if vy < hold then
			self.object:set_velocity({x = velocity.x, y = hold, z = velocity.z})
			if drift and temp.grug_flight_bias ~= nil then
				temp.grug_flight_bias = 0
				temp.grug_flight_applied_y = hold
			end
		end
	end
	return false
end

-- A stunned flier keeps its vertical speed for the stun (mobs/api.lua
-- on_step): a guarded air flier's descent stops instead (grug_mobs.stun).
function grug_mobs.stun_vertical(ent, vy)
	if vy < 0 and guarded(ent) then
		return 0
	end
	return vy
end

-- The spawn test: true when the air flier `name` standing in cell `pos`
-- (integer, the cell its feet are in) would have a body cell in a liquid or
-- stand right over one. Its centre column, the body's height as can_spawn
-- counts it. One table lookup for every other mob.
function grug_mobs.flier_spawn_refused(name, pos)
	local proto = core.registered_entities[name]
	if not (proto and proto.fly == true and air_medium(proto.fly_in)) then
		return false
	end
	local box = proto.base_colbox or (proto.initial_properties
		and proto.initial_properties.collisionbox) or {0, 0, 0, 0, 1, 0}
	local height = math.max(0, math.ceil(box[5] - box[2]) - 1)
	for y = -1, height do
		local node = core.get_node_or_nil({x = pos.x, y = pos.y + y, z = pos.z})
		if node and is_liquid(core.registered_nodes[node.name]) then
			return true
		end
	end
	return false
end

-- Every spawn through mobs:can_spawn (the spawn regions, the lake fish, the
-- depth pulse; the spawn ABM asks mobs:spawn_abm_check, init.lua) passes the
-- test first.
local native_can_spawn = mobs.can_spawn
function mobs:can_spawn(pos, name)
	if grug_mobs.flier_spawn_refused(name, pos) then
		return nil
	end
	return native_can_spawn(self, pos, name)
end

function grug_mobs.install_flight_nudge(def)
	local old_do_custom = def.do_custom
	def.do_custom = function(self, dtime, moveresult)
		if grug_mobs.flight_nudge_tick(self, dtime) then
			return false
		end
		if old_do_custom then
			return old_do_custom(self, dtime, moveresult)
		end
	end
	-- mobs_redo sinks a flier out of its element at 5 nodes a second (its
	-- flop, api.lua follow_flop); a guarded air flier hovers instead and
	-- rise_tick owns a liquid.
	if def.fly and air_medium(def.fly_in) then
		local old_on_flop = def.on_flop
		def.on_flop = function(self, ...)
			if guarded(self) then
				return true
			end
			if old_on_flop then
				return old_on_flop(self, ...)
			end
		end
	end
end

--
-- THE WINGS BEAT IN THE AIR (Round 45 playtest). mobs_redo picks the fly clip
-- only in its walk state; its stand state (velocity 0, a fly mob hovers where
-- it is), the follow pause, the runaway, the in-reach stops of a fight and
-- stop_attack ask for "stand", "walk" or "run", so a bird hung in the air in
-- its perched pose. On a flier whose definition has a fly clip, every such
-- request plays the fly clip while the mob is in the air: inside its element
-- (flight_check) and not standing on walkable ground out of water, the rule
-- do_states' walk state and grug_mobs.walk_animation (patrol.lua) already
-- use. On the ground the clip asked for plays. Installed on the registered
-- prototype, so every set_animation of the mob (mobs_redo's and ours) passes
-- here; the dragons switch `fly` at runtime and are covered while it is on.
--
-- The swing lock (mobs/api.lua set_animation, Round 37 MB) holds back
-- "stand", "walk" and "run" but not "fly": while it holds, the request goes
-- through unchanged so the lock still applies.
--
local function in_the_air(self)
	if not self.fly or not self:flight_check() then
		return false
	end
	local on = core.registered_nodes[self.standing_on]
	if not (on and on.walkable) then
		return true
	end
	local within = core.registered_nodes[self.standing_in]
	return (within and within.groups and within.groups.water or 0) ~= 0
end

local MOVE_CLIPS = {stand = true, walk = true, run = true}

function grug_mobs.flier_clip(self, anim, force)
	if not MOVE_CLIPS[anim] or not in_the_air(self) then
		return anim
	end
	local temp = self.temp
	if not force and temp and temp.grug_punch_until
			and core.get_us_time() / 1000000 < temp.grug_punch_until then
		return anim
	end
	return "fly"
end

-- An air flier (fly_in "air", alone or in a list) with a fly clip; `fly` or
-- `keep_flying` on the definition. Called right after mobs:register_mob.
function grug_mobs.install_flier_animation(name)
	local proto = core.registered_entities[name]
	local anims = proto and proto.animation
	local fly_in = proto and proto.fly_in
	local in_air = fly_in == "air"
	if type(fly_in) == "table" then
		for _, medium in ipairs(fly_in) do
			if medium == "air" then in_air = true end
		end
	end
	if not (in_air and (proto.fly or proto.keep_flying)
			and anims and anims.fly_start and anims.fly_end) then
		return false
	end
	local native = proto.set_animation
	proto.set_animation = function(self, anim, force)
		return native(self, grug_mobs.flier_clip(self, anim, force), force)
	end
	return true
end
