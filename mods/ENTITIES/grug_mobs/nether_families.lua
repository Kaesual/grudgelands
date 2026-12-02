-- The Nether's next three families (Round 91 lane CAST, round91-plan.md §4 CAST; the POI
-- design's §3 to §5, the creature draft's mechanics): the Latchstone, the Bankbreaker and
-- the Stillvoice. Their numbers and rules are nether_cast.lua's (C.LATCHSTONE,
-- C.BANKBREAKER, C.STILLVOICE, pure); where they stand, their return and their coin are
-- nether_places.lua's; the bodies and clips Astra's (tools/r91_model/HANDOVER.md, frames
-- inclusive at 20 a second). Loaded at the end of nether_mobs.lua, whose helpers it uses
-- (grug_mobs.nether_kit). Design: docs/design/biomes_mobs.md "Round 91 the Nether's
-- next three families".
--
-- All three are melee mobs of mobs_redo's (dogfight) between their moves: it chases and
-- strikes, and the chase leash (aggro.lua) and the reach (nether_cast.lua C.may_reach,
-- `reach_dy` rows up or down, never in the arrival hall) bound them as the Wickling. A
-- move owns the mob from its warning to its end (do_custom returns false), and every
-- phase writes its own clip: no clip ends in a held pose (Round 90 ruling 6).
--
-- THE PERCHED LATCHSTONE IS STONE. Like the buried worm's rim (Round 90 LURK) a perched
-- Latchstone is no creature: its place holds STONE, an entity of its mesh in its perch
-- pose and skin, never saved, with no name tag, no health bar and no target frame, so at
-- 3 nodes nothing tells it from the statue node (the same mesh and skin). The stone is
-- pointable and physical as the statue is. It watches (C.LATCHSTONE.watch): a player who
-- came to its plinth and walked on past it wakes it; a hit wakes it too and lands on the
-- woken creature at a quarter (its wake is still stone, C.latch_factor). Once a second
-- it shows its ember skin while a player wielding a torch stands within 4 nodes.
local C = grug_mobs.nether_cast
local K = grug_mobs.nether_kit
local L, D, S = C.LATCHSTONE, C.BANKBREAKER, C.STILLVOICE

local GARGOYLE = "grug_mobs:nether_gargoyle"
local STONE = "grug_mobs:nether_gargoyle_stone"
local DEMON = "grug_mobs:nether_demon"
local SUCCUBUS = "grug_mobs:nether_succubus"
local CARRIER = "grug_mobs:nether_draw_carrier"
local SKIN = "grug_mobs_nether_gargoyle.png"
local EMBER = "grug_mobs_nether_gargoyle_ember.png"
local COIN = C.COIN

local floor, abs, max, min = math.floor, math.abs, math.max, math.min
local function now() return core.get_us_time() / 1e6 end

-- The floor's walk data round a position (grug_mapgen.nether), or nil.
local function walk_at(pos)
	local N = rawget(_G, "grug_mapgen") and grug_mapgen.nether
	return N and N.ready and N.walk_at and N.walk_at(pos) or nil
end
-- A height function over the walk grid holding `pos` (any x, z, rounded to its column).
local function height_fn(pos)
	local f = walk_at(pos)
	if not f then return nil end
	return function(x, z)
		return (C.grid_feet(f, floor(x + 0.5), floor(z + 0.5)))
	end
end
-- A player's feet row (the walk data's convention: a body standing on a floor whose top
-- is at r - 0.5 has its feet in row r).
local function feet(pp)
	return {x = pp.x, y = floor(pp.y + 0.5), z = pp.z}
end

-- Whether the creature at `pos` sees a player at pp (its eye to his chest): the cast's
-- one sight test (grug_mobs.nether_sees, nether_mobs.lua: rock, a slab's or a stair's
-- half and a liquid stop it; a torch, a plant or anything else a body walks through does
-- not). Every sight test of the three families asks it: the stone's watch, the gust, the
-- draw's choice, warning and hold, the drain, the leap's landing.
local function sees(pos, pp, eye)
	return grug_mobs.nether_sees({x = pos.x, y = pos.y + (eye or 1.5), z = pos.z},
		{x = pp.x, y = pp.y + 1.2, z = pp.z})
end

-- A line of marks along the floor from a to b (feet rows from `height`), node by node on
-- the surface (the Cradleback's groove marks: "nether_groove"), for `time` seconds.
local function mark_line(height, a, b, fy, time)
	local dx, dz = b.x - a.x, b.z - a.z
	local n = max(1, floor(math.sqrt(dx * dx + dz * dz) + 0.5))
	local last
	for i = 0, n do
		local x, z = a.x + dx * i / n, a.z + dz * i / n
		local y = height and height(x, z) or fy
		local sy = K.surface_at(x, y or fy, z)
		local p = {x = x, y = sy + 0.1, z = z}
		if last then
			K.effect("nether_groove", {from = last, to = p, time = time})
		end
		last = p
	end
end

local function living(player)
	return player and core.is_player(player) and player:get_pos() ~= nil and player:get_hp() > 0
end

-- ---- effects ------------------------------------------------------------------------

-- The Stillvoice's pale palm in her warning: a few motes at her draw hand, twice a
-- second (8 a second at most per Stillvoice).
grug_core.particles.register("nether_palm", {{kind = "spawner", n = 4, time = 0.5,
	color = "#e8e4f4", mote = true, blend = "add", glow = 12,
	shape = {"box", {-0.08, -0.08, -0.08}, {0.08, 0.08, 0.08}},
	vel = {{-0.2, 0.1, -0.2}, {0.2, 0.5, 0.2}}, exp = {0.4, 0.7}, size = {1.2, 2}}})

-- ---- the Latchstone -----------------------------------------------------------------

local PERCH = {x = 88, y = 89}

-- The stone (header): the perched Latchstone. `_place` is its place (nether_places.lua
-- lays it and wakes it).
local function stone_look(self)
	local place = self._place
	local pos = self.object:get_pos()
	if not (place and pos) then return end
	self._noted = self._noted or {}
	for _, obj in ipairs(core.get_objects_inside_radius(pos, L.forget + 1)) do
		if core.is_player(obj) and obj:get_hp() > 0 then
			local pp = obj:get_pos()
			local name = obj:get_player_name()
			local dx, dz = pp.x - pos.x, pp.z - pos.z
			local ok = grug_core.nether.place_at(pp) == "nether" and abs(pp.y - pos.y) <= L.reach_dy
				and not mobs.has_priv(name, "peaceful_player")
				and not mobs:is_invisible(core.registered_entities[GARGOYLE], name)
			local sight = ok and sees(pos, pp, 1.2)
			if C.latch_look(self._noted, name, math.sqrt(dx * dx + dz * dz), pp.y - pos.y, sight) then
				grug_mobs.nether.wake_latch(place, obj)
				return
			end
		end
	end
end

-- Its ember while a player wielding a torch stands within L.ember (the torch tell).
local function stone_ember(self)
	local pos = self.object:get_pos()
	if not pos then return end
	local lit = false
	for _, obj in ipairs(core.get_objects_inside_radius(pos, L.ember)) do
		if core.is_player(obj) and core.get_item_group(obj:get_wielded_item():get_name(), "torch") > 0 then
			lit = true
			break
		end
	end
	if lit ~= (self._lit == true) then
		self._lit = lit
		self.object:set_properties({textures = {lit and EMBER or SKIN}})
	end
end

core.register_entity(STONE, {
	initial_properties = {
		visual = "mesh",
		mesh = "grug_mobs_nether_gargoyle.b3d",
		textures = {SKIN},
		visual_size = {x = 1, y = 1},
		-- the statue node's boxes (the handover's, node-local, here from the feet); a body
		-- blocks a player only when it collides with objects (collision.cpp add_object_boxes)
		physical = true, collide_with_objects = true, pointable = true,
		collisionbox = {-0.525, 0, -0.5, 0.525, 1.65, 0.5},
		selectionbox = {-0.93, 0, -0.65, 0.93, 2.1, 0.79, rotate = true},
		makes_footstep_sound = false, static_save = false,
	},
	_grug_latch_stone = true,
	on_activate = function(self)
		self.object:set_armor_groups({immortal = 1})
		self.object:set_animation(PERCH, 20, 0, true)
	end,
	-- A hit wakes it for its attacker and lands on the woken creature at a quarter.
	-- (only for a player it may reach: the Nether proper, within its rows)
	on_punch = function(self, puncher, tflp, caps, dir)
		local pos = self.object:get_pos()
		local pp = puncher and core.is_player(puncher) and puncher:get_pos()
		if self._place and pos and pp and grug_core.nether.place_at(pp) == "nether" and
				abs(pp.y - pos.y) <= L.reach_dy then
			grug_mobs.nether.wake_latch(self._place, puncher, {tflp = tflp, caps = caps, dir = dir})
		end
		return true
	end,
	on_step = function(self, dtime)
		self._watch = (self._watch or 0) + dtime
		if self._watch >= L.watch then
			self._watch = 0
			stone_look(self)
		end
		self._ember = (self._ember or 0) + dtime
		if self._ember >= L.ember_every and self.object:get_pos() then
			self._ember = 0
			stone_ember(self)
		end
	end,
})

-- Where the Latchstone lands for `target`: one body length behind him (C.behind) on a
-- walking cell (the nearest within two nodes of that point), else his own cell. Feet.
local function landing(target, from)
	local pp = target:get_pos()
	local look = target.get_look_horizontal and target:get_look_horizontal() or 0
	local b = C.behind(pp, look)
	local fy = floor(pp.y + 0.5)
	local f = walk_at({x = b.x, y = fy, z = b.z})
	local cell = f and C.landing_cell(f, b, pp, fy)
	if not cell then return nil end
	local to = {x = cell.x, y = cell.y - 0.5, z = cell.z}
	-- (an arc it can see along: never through rock)
	if not grug_mobs.nether_sees({x = from.x, y = from.y + 1, z = from.z}, {x = to.x, y = to.y + 1, z = to.z}) then
		return nil
	end
	return to
end

-- The woken Latchstone (nether_places.lua NP.wake_latch puts it in its stone's place):
-- the warning on its plinth, still stone (C.latch_factor "wake"), its ember lit, turned
-- to the player it woke for.
function grug_mobs.nether_latch_wake(ent, target)
	local t = K.temp(ent)
	t.grug_nf = {phase = "wake", t = 0, target = target}
	grug_mobs.set_base_texture(ent, {EMBER})
	K.warning(ent, true)
	ent:set_animation("wake", true)
	ent.animation_current = "wake"
	local pos, tp = ent.object:get_pos(), target:get_pos()
	if pos and tp then K.turn_to(ent, pos, tp) end
end

local function latch_step(self, dtime)
	local pos = self.object:get_pos()
	if not pos then return false end
	local t = K.temp(self)
	if grug_mobs.nether then grug_mobs.nether.leash_tick(self, pos, dtime) end
	local st = t.grug_nf
	if not st then
		st = {}
		t.grug_nf = st
	end
	local stunned = K.after_stun(self, t, dtime, core.get_us_time())
	local target = st.target
	if st.phase == "wake" then
		st.t = st.t + dtime
		-- A stun, or its player gone, ends the warning: it comes down where it stands and
		-- fights (no leap: no strike without a whole warning).
		if stunned or not (living(target) and K.wanted(self, target)) then
			st.phase = nil
			grug_mobs.set_base_texture(self, {SKIN})
			K.warning(self, false)
			self.animation_current = nil
			if living(target) and K.wanted(self, target) then self:do_attack(target, true) end
			return false
		end
		if st.t >= L.wake_clip and self.animation_current == "wake" then K.clip(self, "stand") end
		K.turn_to(self, pos, target:get_pos())
		if st.t >= L.wake then
			grug_mobs.set_base_texture(self, {SKIN})
			K.warning(self, false)
			local to = landing(target, pos)
			if not to then
				-- no standing cell behind him: no leap, it comes down where it stands
				st.phase = nil
				self.animation_current = nil
				self:do_attack(target, true)
				return false
			end
			st.phase, st.t, st.from, st.to = "leap", 0, {x = pos.x, y = pos.y, z = pos.z}, to
			K.clip(self, "leap")
		end
		return false
	elseif st.phase == "leap" then
		st.t = st.t + dtime
		local p = C.arc(st.from, st.to, st.t / L.leap)
		self.object:set_velocity({x = 0, y = 0, z = 0})
		self.object:set_pos(p)
		if st.t >= L.leap then
			self.object:set_pos(st.to)
			st.phase, st.t = "land", 0
			K.clip(self, "land")
		end
		return false
	elseif st.phase == "land" then
		st.t = st.t + dtime
		if st.t >= L.land then
			st.phase = nil
			self.animation_current = nil
			if living(target) and K.wanted(self, target) then
				self:do_attack(target, true)
			end
			K.clip(self, "stand")
		end
		return false
	elseif st.phase == "petrify" then
		st.t = st.t + dtime
		if st.t >= L.petrify then grug_mobs.nether.perch(self) end
		return false
	end
	-- An ordinary fight; without a target it goes home (the evade run, which ends within
	-- 4 nodes of home: aggro.lua EVADE_ARRIVED), walks the last nodes onto its perch
	-- itself and there, still for L.settle, turns to stone again (also when the last
	-- nodes cannot be walked: it petrifies where it stands after `settle` more and its
	-- stone is laid on its perch).
	local home = self._grug_home
	if not self.attack and not t.grug_evading and home then
		local dx, dz = home.x - pos.x, home.z - pos.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d <= L.home then
			st.walk = (st.walk or 0) + dtime
			if d > L.perched and st.walk < 3 * L.settle then
				local v = self.object:get_velocity() or {y = 0}
				self.object:set_velocity({x = dx / d * self.walk_velocity, y = v.y,
					z = dz / d * self.walk_velocity})
				self.object:set_yaw(C.yaw_of(dx / d, dz / d))
				K.clip(self, "walk")
				return false
			end
			st.idle = (st.idle or 0) + dtime
			if st.idle >= L.settle then
				st.phase, st.t, st.idle, st.walk = "petrify", 0, 0, 0
				self:set_velocity(0)
				K.clip(self, "petrify")
				return false
			end
			self:set_velocity(0)
			return false
		end
		st.idle, st.walk = 0, 0
		grug_mobs.evade_home(self)
	else
		st.idle, st.walk = 0, 0
	end
end

-- ---- the carrier ----------------------------------------------------------------

-- The carrier a player rides when a Stillvoice draws him or a Bankbreaker throws him (the
-- prototype's, round90-plan.md §2 item 3: a sideways pull is reliable only so): an
-- invisible physical body with a player's box, falling, stepping over a half node. It
-- steers itself toward its end (`_to`, laid along the floor by C.floor_end, so it never
-- goes over a hole, lava, a liquid or a chasm, off a deck or through a wall) at its own
-- speed, and goes when its rider is no longer on it. A throw's carrier lets him go at its
-- end, when it stops moving (a wall), or after its time. A draw's (`_owner`, the
-- Stillvoice) stops at its end and leaves the release to her step, but lets him go at
-- once when she can no longer hold him: gone, dead or dying (a companion's killing blow
-- included), stunned, resetting (her evade), or no longer drawing with this carrier; and
-- after the longest draw. The rider is let go where the carrier stands.
local function release(object, rider)
	local cp = object:get_pos()
	if rider and rider:get_attach() == object then
		rider:set_detach()
		if cp then rider:set_pos(cp) end
	end
	object:remove()
end

-- Whether a draw's owner still holds this carrier.
local function holds(owner, carrier)
	local oe = owner and owner:get_pos() and owner:get_luaentity()
	local st = oe and oe.temp and oe.temp.grug_nf
	return st ~= nil and (oe.health or 0) > 0 and oe.state ~= "die" and
		(oe._grug_stun_left or 0) <= 0 and not oe.temp.grug_evading and st.carrier == carrier
end

core.register_entity(CARRIER, {
	initial_properties = {
		physical = true, collide_with_objects = false, pointable = false,
		collisionbox = {-0.3, 0, -0.3, 0.3, 1.7, 0.3}, stepheight = 0.6,
		visual = "sprite", textures = {"blank.png"}, visual_size = {x = 0, y = 0},
		static_save = false,
	},
	on_activate = function(self)
		self.object:set_acceleration({x = 0, y = -9.81, z = 0})
		-- (Round 91 MINIBOSS's capture: a mob's swing at the rider punched the carrier, which
		-- took the default armour's damage and died, dropping the draw; nothing hurts it)
		self.object:set_armor_groups({immortal = 1})
	end,
	on_punch = function() return true end,
	on_step = function(self, dtime)
		self._age = (self._age or 0) + dtime
		local rider = self._rider and core.get_player_by_name(self._rider)
		if not rider or rider:get_attach() ~= self.object then
			self.object:remove()
			return
		end
		local draw = self._owner ~= nil
		if not self._to or self._age > (self._hold or S.hold + 1) or (draw and not holds(self._owner, self.object)) then
			release(self.object, rider)
			return
		end
		local cp = self.object:get_pos()
		local vel = self.object:get_velocity() or {x = 0, y = 0, z = 0}
		local v, d
		if draw then
			v, d = C.pull_velocity(cp, vel.y, self._to)
			self.object:set_velocity(v)
			return
		end
		v, d = C.pull_velocity(cp, vel.y, self._to, D.throw_speed, 0.5, D.throw_arrive)
		-- stopped by a wall: hardly any of the last step's way made
		local last = self._last
		self._last = cp
		local stuck = false
		if last and self._age > 0.15 then
			local mx, mz = cp.x - last.x, cp.z - last.z
			stuck = mx * mx + mz * mz < (0.2 * D.throw_speed * dtime) * (0.2 * D.throw_speed * dtime)
		end
		if d <= D.throw_arrive or stuck then
			release(self.object, rider)
			return
		end
		self.object:set_velocity(v)
	end,
})

-- A carrier for `player` toward `to` (feet), held at most `hold` seconds; `owner` the
-- Stillvoice's object for a draw. The carrier, or nil (a player who rides something
-- already, a boat or another carrier, is not taken: riders are never pushed).
local function carry(player, to, hold, owner)
	local pp = player:get_pos()
	if not pp or player:get_hp() <= 0 or player:get_attach() then return nil end
	local carrier = core.add_entity(pp, CARRIER)
	local ent = carrier and carrier:get_luaentity()
	if not ent then
		if carrier then carrier:remove() end
		return nil
	end
	ent._rider, ent._to, ent._hold, ent._owner = player:get_player_name(), to, hold, owner
	player:set_attach(carrier, "", {x = 0, y = 0, z = 0}, {x = 0, y = 0, z = 0})
	return carrier
end
-- Shared with Yokehorn's carries (Round 91 BOSS, yokehorn.lua: the yoke's and the breach's).
grug_mobs.nether_carry = carry

-- A player thrown `dist` nodes along `dir`, bounded by the floor (C.throw_end): no throw
-- when less than half a node is left. True when he was.
local function throw(player, dir, dist)
	local pp = player:get_pos()
	local height = pp and height_fn(feet(pp))
	local to, hold = height and C.throw_end(height, feet(pp), dir, dist)
	if not to then return false end
	return carry(player, {x = to.x, y = to.y - 0.5, z = to.z}, hold) ~= nil
end

-- ---- the Bankbreaker ----------------------------------------------------------------

-- The charge's lane marked along both edges (its band's), node by node on the surface.
local function lane_marks(lane, rx, rz, time)
	local h = D.charge_half
	for side = -1, 1, 2 do
		for i = 1, #lane - 1 do
			local a, b = lane[i], lane[i + 1]
			local pa = {x = a.x + rx * h * side, z = a.z + rz * h * side}
			local pb = {x = b.x + rx * h * side, z = b.z + rz * h * side}
			local ya = K.surface_at(pa.x, a.y, pa.z) + 0.1
			local yb = K.surface_at(pb.x, b.y, pb.z) + 0.1
			K.effect("nether_groove", {from = {x = pa.x, y = ya, z = pa.z},
				to = {x = pb.x, y = yb, z = pb.z}, time = time})
		end
	end
end

-- The gust's strip in front of him (C.in_strip), its outline on the floor and a line
-- across its middle toward his left, where it throws.
local function strip_marks(pos, fx, fz, time)
	local rx, rz = fz, -fx
	local height = height_fn({x = pos.x, y = floor(pos.y + 0.5), z = pos.z})
	local fy = floor(pos.y + 0.5)
	local function at(along, lateral)
		return {x = pos.x + fx * along + rx * lateral, z = pos.z + fz * along + rz * lateral}
	end
	local a0, a1, h = D.strip_from, D.strip_to, D.strip_half
	mark_line(height, at(a0, -h), at(a1, -h), fy, time)
	mark_line(height, at(a0, h), at(a1, h), fy, time)
	mark_line(height, at(a0, -h), at(a0, h), fy, time)
	mark_line(height, at(a1, -h), at(a1, h), fy, time)
end

local function brute_step(self, dtime)
	local pos = self.object:get_pos()
	if not pos then return false end
	local t = K.temp(self)
	if grug_mobs.nether then grug_mobs.nether.leash_tick(self, pos, dtime) end
	local st = t.grug_nf
	if not st then
		st = {}
		t.grug_nf = st
	end
	local stunned, gap = K.after_stun(self, t, dtime, core.get_us_time())
	if stunned and C.after_stun(st, gap, C.BRUTE_PHASES, C.BRUTE_WARNINGS) then
		K.warning(self, false)
		self.animation_current = nil
	end
	local target = self.attack
	local engaged = target ~= nil and self.state == "attack" and K.wanted(self, target)
	local entered = C.cycle_step(st, dtime, C.BRUTE_PHASES, engaged)
	if entered then st.since = now() end
	if entered == "charge_warn" or entered == "gust_warn" then
		local tp = engaged and target:get_pos()
		local height = tp and height_fn({x = pos.x, y = floor(pos.y + 0.5), z = pos.z})
		if not (tp and height) then
			C.cycle_abort(st)
			return nil
		end
		local dx, dz = tp.x - pos.x, tp.z - pos.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.5 then dx, dz, d = 0, 1, 1 end
		st.fx, st.fz = dx / d, dz / d
		st.yaw = C.yaw_of(st.fx, st.fz)
		st.home = {x = pos.x, y = pos.y, z = pos.z}
		self.object:set_yaw(st.yaw)
		self:set_velocity(0)
		if entered == "charge_warn" then
			-- (he runs through his target and stops D.charge_past beyond him, at most
			-- charge_len: a charge does not carry him far from his fight)
			st.lane = C.lane(height, {x = floor(pos.x + 0.5), z = floor(pos.z + 0.5)}, st.fx, st.fz,
				D.charge_from, C.charge_len(d))
			if #st.lane < 2 then
				-- no room to run: the gust instead, at once
				st.i, st.phase, st.left, st.t = 6, "gust_warn", D.gust_warn, 0
				entered = "gust_warn"
			else
				lane_marks(st.lane, st.fz, -st.fx, D.charge_warn + 0.4)
			end
		end
		if entered == "gust_warn" then strip_marks(pos, st.fx, st.fz, D.gust_warn) end
		K.warning(self, true)
		self.animation_current = nil
		K.clip(self, "stand")
	elseif entered == "charge" then
		st.left = (#st.lane - 1 + D.charge_from) / D.charge_speed + 0.05
		st.hit = {}
		st.along = 0
		K.warning(self, false)
		K.clip(self, "charge")
	elseif entered == "recover" then
		K.warning(self, false)
		self:set_velocity(0)
		K.clip(self, "land")
	elseif entered == "gust" then
		st.pushed = false
		K.clip(self, "gust")
	elseif entered == "fight" or entered == "idle" then
		K.warning(self, false)
		self.animation_current = nil
	end
	local phase = st.phase
	if phase == "charge_warn" and st.t >= D.charge_warn - D.charge_start and
			self.animation_current ~= "charge_wind" then
		K.clip(self, "charge_wind")
	elseif phase == "charge" then
		-- down the lane at charge_speed, every player in its band hit once and thrown on
		local lane = st.lane
		local was = st.along
		local reach = min(#lane - 1 + D.charge_from, D.charge_from + st.t * D.charge_speed)
		st.along = reach
		local k = reach - D.charge_from
		local i = min(#lane - 1, floor(k)) + 1
		local a, b = lane[i], lane[min(#lane, i + 1)]
		local s = k - (i - 1)
		local p = {x = a.x + (b.x - a.x) * s, y = a.y - 0.5 + (b.y - a.y) * s, z = a.z + (b.z - a.z) * s}
		self.object:set_velocity({x = 0, y = 0, z = 0})
		if self.object.move_to then self.object:move_to(p, true) else self.object:set_pos(p) end
		for _, v in ipairs(K.victims(self, st.home, D.charge_from + D.charge_len + 3)) do
			local name = v.obj:get_player_name()
			if not st.hit[name] then
				local along, lateral = C.lane_frame(st.home, st.fx, st.fz, v.pos)
				if abs(lateral) <= D.charge_half and along >= was - 0.5 and along <= reach + 0.8 and
						v.pos.y > p.y - 1.5 and v.pos.y < p.y + 2.5 then
					st.hit[name] = true
					if K.hit_still(self, v.obj, D.charge_mult) then
						local warded = grug_core.get_status and grug_core.get_status(v.obj, C.STONE_WARD) ~= nil
						throw(v.obj, {x = st.fx, z = st.fz}, warded and D.charge_ward or D.charge_throw)
					end
				end
			end
		end
		if reach >= #lane - 1 + D.charge_from then st.left = math.min(st.left, 0.01) end
	elseif phase == "gust" and not st.pushed and st.t >= D.gust_at then
		st.pushed = true
		for _, v in ipairs(K.victims(self, pos, D.strip_to + D.strip_half + 1)) do
			local along, lateral = C.lane_frame(pos, st.fx, st.fz, v.pos)
			-- (rock or a rib between them breaks it: his chest to the player's)
			if C.in_strip(along, lateral) and v.pos.y > pos.y - 1.5 and v.pos.y < pos.y + 2.5 and
					sees(pos, v.pos, 1.5) then
				local warded = grug_core.get_status and grug_core.get_status(v.obj, C.STONE_WARD) ~= nil
				local dir, dist = C.gust_throw(st.fx, st.fz, warded)
				K.hit_still(self, v.obj, D.gust_mult)
				throw(v.obj, dir, dist)
			end
		end
	end
	if phase and phase ~= "fight" then
		if phase ~= "charge" then self.object:set_yaw(st.yaw or self.object:get_yaw()) end
		return false
	end
end

-- ---- the Stillvoice -----------------------------------------------------------------

-- The draw ends: the player let go where the carrier stands.
local function let_go(st)
	local carrier = st.carrier
	st.carrier = nil
	if not carrier then return end
	local cp = carrier:get_pos()
	local player = st.target
	if player and player:get_pos() and player:get_attach() == carrier then
		player:set_detach()
		if cp then player:set_pos(cp) end
	end
	carrier:remove()
end

-- Her answer to a move's end: the release clip, then the drain (C.drains) or her rest.
local function finish(self, st, reason)
	let_go(st)
	K.warning(self, false)
	st.phase, st.t, st.reason = "release", 0, reason
	st.drain = C.drains(reason)
	K.clip(self, "release")
end

-- Called for every hit on her (nether_places.lua punches): a companion's hit (a player
-- other than the one she reaches for) breaks her warning and her draw.
function grug_mobs.nether_voice_hit(self, hitter)
	local st = self.temp and self.temp.grug_nf
	if st and (st.phase == "warn" or st.phase == "draw") and hitter and core.is_player(hitter) and
			hitter ~= st.target then
		st.broken = true
	end
end

-- Her draw hand at the draw_hold clip's beat (the handover's socket), object-local.
local PALM = {x = -0.523, y = 1.641, z = 0.093}

local function voice_step(self, dtime)
	local pos = self.object:get_pos()
	if not pos then return false end
	local t = K.temp(self)
	if grug_mobs.nether then grug_mobs.nether.leash_tick(self, pos, dtime) end
	local st = t.grug_nf
	if not st then
		st = {rest = S.rest, drawn = {}}
		t.grug_nf = st
	end
	local stunned = K.after_stun(self, t, dtime, core.get_us_time())
	st.rest = max(0, (st.rest or 0) - dtime)
	local target = st.target
	if stunned and (st.phase == "warn" or st.phase == "draw") then
		finish(self, st, "stun")
	end
	if not st.phase then
		target = self.attack
		if not target then
			-- (a new fight begins with her blows)
			st.rest = S.rest
			return nil
		end
		if not (self.state == "attack" and st.rest <= 0 and K.wanted(self, target)) then
			return nil
		end
		-- Whom she reaches for: a player of her fight who keeps off (S.reach_min to S.range
		-- nodes), in her sight, riding nothing: her target if he does, else the farthest
		-- such player (the one who keeps back); a player at her side gets her blows.
		local pick, best
		for _, obj in ipairs(core.get_objects_inside_radius(pos, S.range)) do
			local op = core.is_player(obj) and obj:get_pos()
			if op and not obj:get_attach() and K.wanted(self, obj) then
				local dx, dz = op.x - pos.x, op.z - pos.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d >= S.reach_min and d <= S.range and sees(pos, op, 1.6) then
					local score = obj == target and math.huge or d
					if not best or score > best then pick, best = obj, score end
				end
			end
		end
		if not pick then return nil end
		target = pick
		local tp = target:get_pos()
		st.phase, st.t, st.target, st.broken, st.spark = "warn", 0, target, nil, 0
		self:set_velocity(0)
		K.turn_to(self, pos, tp)
		K.warning(self, true)
		self.animation_current = nil
		K.clip(self, "stand")
		local others = {}
		for _, obj in ipairs(core.get_objects_inside_radius(pos, S.range + 8)) do
			if core.is_player(obj) and K.wanted(self, obj) then others[#others + 1] = obj end
		end
		grug_core.warning_line(others, ("The Stillvoice reaches for %s."):format(target:get_player_name()))
		return false
	end
	st.t = st.t + dtime
	local valid = living(target) and K.wanted(self, target)
	if st.phase == "warn" then
		if not valid or st.broken then
			finish(self, st, "broken")
			return false
		end
		local tp = target:get_pos()
		K.turn_to(self, pos, tp)
		st.spark = st.spark - dtime
		if st.spark <= 0 then
			st.spark = 0.5
			K.effect("nether_palm", {caster = K.at_offset(pos, self.object:get_yaw() or 0, PALM)})
		end
		if st.t < S.warn then return false end
		local name = target:get_player_name()
		if not sees(pos, tp, 1.6) or target:get_attach() then
			finish(self, st, "sight")
			return false
		end
		-- the Hall of Voices' boon: her first draw on him breaks at once
		local ward = grug_core.get_status and grug_core.get_status(target, C.VOICE_WARD) ~= nil
		if ward and not st.drawn[name] then
			st.drawn[name] = true
			grug_core.flash(target, "Her draw breaks on you")
			finish(self, st, "ward")
			return false
		end
		st.drawn[name] = true
		local height = height_fn(feet(tp))
		local to = height and C.draw_end(height, feet(tp), pos)
		local goal = to and {x = to.x, y = to.y - 0.5, z = to.z}
		-- (the carrier steers itself to the draw's end and lets him go at once when she can
		-- no longer hold him: holds() above)
		st.phase, st.t, st.to = "draw", 0, goal
		local carrier = goal and carry(target, goal, S.hold + 0.5, self.object)
		if not carrier then
			finish(self, st, "floor")
			return false
		end
		st.carrier = carrier
		K.clip(self, "draw")
		return false
	elseif st.phase == "draw" then
		local carrier = st.carrier
		local cp = carrier and carrier:get_pos()
		if st.t >= S.draw_clip and self.animation_current == "draw" then K.clip(self, "draw_hold") end
		local reason
		if not (valid and cp and target:get_attach() == carrier) then
			reason = "broken"
		else
			local dx, dz = st.to.x - cp.x, st.to.z - cp.z
			reason = C.draw_released(st.t, math.sqrt(dx * dx + dz * dz), sees(pos, cp, 1.6), st.broken)
			K.turn_to(self, pos, cp)
		end
		if reason then finish(self, st, reason) end
		return false
	elseif st.phase == "release" then
		if st.t >= S.release then
			if st.drain and valid then
				st.phase, st.t, st.pulsed = "drain", 0, false
				K.clip(self, "drain")
			else
				st.phase, st.rest, st.target = nil, S.rest, nil
				self.animation_current = nil
			end
		end
		return false
	elseif st.phase == "drain" then
		if not st.pulsed and st.t >= S.drain_at then
			st.pulsed = true
			-- only while he is in her range and sight; she heals by what it took from him
			-- (nothing on a dodge or a whole soak), at most drain_mult of her hit
			local tp = valid and target:get_pos()
			local dx, dz = tp and tp.x - pos.x or 0, tp and tp.z - pos.z or 0
			if tp and dx * dx + dz * dz <= S.range * S.range and sees(pos, tp, 1.6) then
				local before = target:get_hp()
				if K.hit_still(self, target, S.drain_mult) then
					local took = before - target:get_hp()
					local amount = floor((self.damage or 1) * S.drain_mult)
					if took > 0 then
						self.health = min(self.hp_max or self.health, (self.health or 0) + min(amount, took))
						if type(self.update_tag) == "function" then self:update_tag() end
					end
				end
			end
		end
		if st.t >= S.drain then
			st.phase, st.rest, st.target = nil, S.rest, nil
			self.animation_current = nil
		end
		return false
	end
end

-- A drawn player who dies or leaves is let go at once.
local function let_go_player(player)
	local parent = player:get_attach()
	local ent = parent and parent:get_luaentity()
	if ent and ent.name == CARRIER then
		player:set_detach()
		parent:remove()
	end
end
core.register_on_dieplayer(let_go_player)
core.register_on_leaveplayer(let_go_player)
-- A teleport or a blink lets him go first (an attached player ignores set_pos): the
-- Charge dash's cancel seam (grug_core.cancel_dash, which travel, Return Home, the
-- Nether's portal and blink call before their set_pos) ends a ride on a carrier too.
core.register_on_mods_loaded(function()
	local cancel = grug_core.cancel_dash
	grug_core.cancel_dash = function(player)
		if cancel then cancel(player) end
		let_go_player(player)
	end
end)

-- ---- the registrations --------------------------------------------------------------

-- What the three share beyond nether_mobs.lua's base(): melee mobs of mobs_redo's that
-- chase by the ordinary leash, one branded coin each.
local function melee(def)
	def = K.base(def)
	def._grug_tier = "normal"
	def._grug_leash_range = def._grug_leash_range or 20
	def.attack_type = "dogfight"
	def.pathfinding = 1
	def.jump, def.jump_height, def.stepheight = true, 4, 1.1
	def.view_range = 14
	def.group_attack = true
	def.visual_size = {x = 1, y = 1}
	def.drops = {{name = COIN, chance = 1, min = 1, max = 1}}
	return def
end

grug_mobs.register_disposition(GARGOYLE, "aggressive")
grug_mobs.register_mob(GARGOYLE, melee({
	description = "Latchstone",
	_grug_hp_scale = L.hp_scale,
	reach = 2, walk_velocity = 1.5, run_velocity = 4.5, walk_chance = 0,
	mesh = "grug_mobs_nether_gargoyle.b3d",
	textures = {{SKIN}},
	collisionbox = {-0.525, 0, -0.5, 0.525, 1.65, 0.5},
	selectionbox = {-0.83, 0, -0.58, 0.83, 2.1, 0.85, rotate = true},
	animation = {
		frame_blend = K.FRAME_BLEND,
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 57, walk_speed = 20, walk_loop = true,
		run_start = 41, run_end = 57, run_speed = 30, run_loop = true,
		punch_start = 58, punch_end = 69, punch_speed = 20, punch_loop = false,
		die_start = 70, die_end = 87, die_speed = 20, die_loop = false,
		wake_start = 90, wake_end = 96, wake_speed = 20, wake_loop = false,
		leap_start = 97, leap_end = 105, leap_speed = 20, leap_loop = false,
		land_start = 106, land_end = 119, land_speed = 20, land_loop = false,
		petrify_start = 120, petrify_end = 132, petrify_speed = 20, petrify_loop = false,
	},
	do_custom = latch_step,
}))

grug_mobs.register_disposition(DEMON, "aggressive")
grug_mobs.register_mob(DEMON, melee({
	description = "Bankbreaker",
	_grug_hp_scale = D.hp_scale,
	-- (no hit moves him: his moves place him themselves)
	reach = 2.5, walk_velocity = 1.2, run_velocity = 3.8, walk_chance = 20, knock_back = false,
	-- (his charge carries him 10 nodes: the chase leash's 20 nodes past it)
	_grug_leash_range = 30,
	mesh = "grug_mobs_nether_demon.b3d",
	textures = {{"grug_mobs_nether_demon.png"}},
	collisionbox = {-0.825, 0, -0.725, 0.825, 2.75, 0.725},
	selectionbox = {-1.22, 0, -0.55, 1.22, 2.9, 0.65, rotate = true},
	animation = {
		frame_blend = K.FRAME_BLEND,
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 65, walk_speed = 20, walk_loop = true,
		run_start = 41, run_end = 65, run_speed = 30, run_loop = true,
		punch_start = 66, punch_end = 78, punch_speed = 20, punch_loop = false,
		die_start = 79, die_end = 98, die_speed = 20, die_loop = false,
		-- (the handover's charge_start, named apart from the charge's own keys)
		charge_wind_start = 99, charge_wind_end = 105, charge_wind_speed = 20,
		charge_wind_loop = false,
		charge_start = 106, charge_end = 122, charge_speed = 20, charge_loop = true,
		gust_start = 123, gust_end = 138, gust_speed = 20, gust_loop = false,
		land_start = 139, land_end = 154, land_speed = 20, land_loop = false,
	},
	do_custom = brute_step,
}))

grug_mobs.register_disposition(SUCCUBUS, "aggressive")
grug_mobs.register_mob(SUCCUBUS, melee({
	description = "Stillvoice",
	_grug_hp_scale = S.hp_scale,
	-- (slower than a running player, 4 nodes a second: she does not run him down, she
	-- draws him back; the user sets the final value)
	reach = 2, walk_velocity = 1.2, run_velocity = 2.5, walk_chance = 20,
	mesh = "grug_mobs_nether_succubus.b3d",
	textures = {{"grug_mobs_nether_succubus.png"}},
	collisionbox = {-0.38, 0, -0.325, 0.38, 2.1, 0.325},
	selectionbox = {-0.64, 0, -0.37, 0.64, 2.35, 0.52, rotate = true},
	animation = {
		frame_blend = K.FRAME_BLEND,
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 73, walk_speed = 20, walk_loop = true,
		run_start = 41, run_end = 73, run_speed = 30, run_loop = true,
		punch_start = 74, punch_end = 83, punch_speed = 20, punch_loop = false,
		die_start = 84, die_end = 104, die_speed = 20, die_loop = false,
		draw_start = 105, draw_end = 110, draw_speed = 20, draw_loop = false,
		draw_hold_start = 111, draw_hold_end = 135, draw_hold_speed = 20, draw_hold_loop = true,
		release_start = 136, release_end = 147, release_speed = 20, release_loop = false,
		drain_start = 148, drain_end = 161, drain_speed = 20, drain_loop = false,
	},
	do_custom = voice_step,
}))

-- Round 91 MINIBOSS: what the mini-bosses share with the three (nether_minibosses.lua).
grug_mobs.nether_family_kit = {throw = throw, strip_marks = strip_marks, mark_line = mark_line,
	sees = sees, height_fn = height_fn, feet = feet, living = living}

-- Their reach (C.may_reach): rows up or down, the chase leash bounds the rest.
for name, dy in pairs({[GARGOYLE] = L.reach_dy, [DEMON] = D.reach_dy, [SUCCUBUS] = S.reach_dy}) do
	core.registered_entities[name]._grug_nm_reach_dy = dy
end
