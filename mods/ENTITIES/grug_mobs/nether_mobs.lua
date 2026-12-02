-- The Nether's first cast (Round 90 lane MOBS): the Suturemaw, the Wickling and the
-- Cradleback, their spit, and the branded coin they drop. Their numbers, state machines
-- and rules are nether_cast.lua's (pure); where they stand, their leash, their return
-- after a kill and the Cradleback's reward are nether_places.lua's. Design:
-- docs/design/biomes_mobs.md "Round 90 the Nether's cast"; models and clips: Astra's
-- (tools/r90_model/HANDOVER.md, frames inclusive at 20 a second).
--
-- WHO OWNS A POSE. The Suturemaw and the Cradleback are scripted from the first step:
-- their do_custom returns false, so mobs_redo's own states never write an animation,
-- never move them and never pick a target; they take a target themselves (in sight,
-- within their reach, never in the arrival hall). The Wickling is an ordinary melee
-- mob whose fuse owns it while it burns: its do_custom returns false for the fuse and
-- the flash. Every transition of a mechanic writes its own clip.
--
-- NO FROZEN POSE (Round 90 FIGHT, the user's ruling 6 after the first test). A clip is
-- started at a phase's entry and runs to its end; a one-shot clip is never left to hold
-- its last frame: every phase lasts its clip (plus the 0.05 s of a step), and the
-- phase after it starts the next clip, the idle loop included (only the death holds its
-- last pose: THE DEATH below). The first version held
-- the Cradleback's release pose through a three-second roll that wrote no clip, and the
-- worm's shot ended in its stuck window, the snout down for three seconds. Clips blend
-- into each other over FRAME_BLEND (set_animation's transition time).
--
-- NO HOP. The worms never move: no walk, no knockback, and jump_height 0, because
-- mobs_redo's do_jump (on_step, before do_custom) ignores `jump = false` and makes a
-- mob with walk_chance 0 jump whenever it fights on solid ground; the first version
-- left the default height 4 and the worms hopped through every fight.
--
-- THE BURIED WORM (Round 90 LURK, the user's ruling 16 after the second test). A buried
-- Suturemaw is no creature: its place holds only its rim (RIM below, the worm's own mesh
-- with the body moved under the floor and shrunk to nothing, so the seven torn lips round
-- the vent are all a player sees; since Round 91 VENT those too lie W.lips lower, so no more
-- than a few torn tips break the floor), an entity that is not pointable, not a mob, never
-- saved, takes no punch and runs no step. So nothing can see, point at, target or hurt
-- it, and it costs nothing. nether_places.lua wakes it (a player within its `wake`, in
-- sight, through its pass a second per player): the RIM plays the emerge clip while its
-- body rises out of the vent (a bone override with interpolation, no clip of its own),
-- still no creature; when the body is out (W.rise, the clip's frame 80) the worm takes
-- the rim's place in the same pose and plays the clip's rest; only then does it carry a
-- name tag and a health bar and can be pointed at and hurt, and only after the clip does
-- it look and shoot. So it is never hurt where it cannot be seen, and a stun cannot hold
-- its body under the floor (the rim takes none). Without a target (a lost fight, a reset,
-- the give-up) it sinks and the rim takes its place again: the next one is whole.
--
-- Round 91 CAST's three families (the Latchstone, the Bankbreaker, the Stillvoice) are
-- nether_families.lua's, loaded at the end of this file with its helpers; Round 91
-- MINIBOSS's mini-bosses and the Worm Nest's sacs nether_minibosses.lua's, after it.
--
-- Every creature is placed by nether_places.lua (never a spawn row), unsaved (the map
-- never keeps one: a Nether reset or an unload takes it), authored (outside mobs_redo's
-- active-mob limit) and level C.LEVEL.
local modpath = core.get_modpath("grug_mobs")
local C = dofile(modpath .. "/nether_cast.lua")
grug_mobs.nether_cast = C
local W, I, B = C.SUTUREMAW, C.WICKLING, C.CRADLEBACK

local WORM = "grug_mobs:nether_worm"
local IMP = "grug_mobs:nether_imp"
local BROOD = "grug_mobs:nether_worm_boss"
local SPIT = "grug_mobs:nether_spit"
local RIM = "grug_mobs:nether_worm_rim"

local cos, sin, atan2 = math.cos, math.sin, math.atan2

-- Bone positions in object-local nodes at the final size (the handover): the mouth at
-- the strike (nether_cast.lua's tables), the fuse's lit tip.
local CROWN, BROOD_CROWN = W.crown, B.crown
local FUSE = {x = -0.217, y = 0.896, z = -0.032}

-- ---- the buried worm's body and its rim -----------------------------------------------

-- The worm's body above its heel hangs on the Haunch bone (the model: the heel and the
-- torn lips are fixed on Heel, the Haunch's pivot lies under the tread). Moved down
-- W.sunk nodes (ten mesh units a node) it lies under the floor; the rim also shrinks it
-- to a point there, so nothing of it shows wherever the floor is thin.
local BODY = "Haunch"
local SUNK = {x = 0, y = -10 * W.sunk, z = 0}
-- The heel with the torn lips (the Haunch hangs under it), W.lips lower at rest (Round 91
-- VENT): it comes up with the body as it rises and goes down with it as it sinks, so the
-- worm's own lips and the rim's meet wherever one takes the other's place.
local HEEL = "Heel"
local LIPS_DOWN = {x = 0, y = -10 * W.lips, z = 0}
-- Up: the model's own place. (A client drops an override that equals none once its slide
-- is over, content_cao.cpp:728; a later one still slides, from a zero offset,
-- activeobject.h:73, with the interpolation its packet carries, content_cao.cpp:1838.)
local UP = {x = 0, y = 0, z = 0}

local POINT = {x = 0.001, y = 0.001, z = 0.001}
local WHOLE = {x = 1, y = 1, z = 1}

-- The worm's body under the floor and its lips down to the rim's rest, sliding over
-- `seconds` (the client interpolates from the override it shows).
local function body_down(object, seconds)
	object:set_bone_override(BODY, {position = {vec = SUNK, interpolation = seconds or 0}})
	object:set_bone_override(HEEL, {position = {vec = LIPS_DOWN, interpolation = seconds or 0}})
end

-- The rim waking: the emerge clip from its first frame, the body whole and rising out of
-- the vent over W.rise, the lips with it. Or, with `down`, back under as it lay (a wake whose
-- player is gone before the body is out): shrunk to a point and the lips down again over
-- `seconds` (nether_rim_rest then puts the lips back to the rest frame).
local EMERGE = {x = 66, y = 94}
function grug_mobs.nether_rim_rise(object, down, seconds)
	if down then
		object:set_bone_override(BODY, {position = {vec = SUNK, interpolation = seconds},
			scale = {vec = POINT, interpolation = seconds}})
		object:set_bone_override(HEEL, {position = {vec = LIPS_DOWN, interpolation = seconds}})
		return
	end
	object:set_animation(EMERGE, 20, 0, false)
	object:set_bone_override(BODY, {position = {vec = UP, interpolation = W.rise},
		scale = {vec = WHOLE}})
	object:set_bone_override(HEEL, {position = {vec = UP, interpolation = W.rise}})
end

-- The rim at rest: the stand clip's first frame, held (the lips never move).
local REST = {x = 0, y = 0}
function grug_mobs.nether_rim_rest(object)
	object:set_animation(REST, 0, 0, false)
end

-- The worm taking its rising rim's place (nether_places.lua, W.rise after the wake at
-- `start`, microseconds): the emerge clip's rest from the frame the rim shows now, with
-- no blend (the same pose); its step acts after the clip's end (grug_nm_rise).
function grug_mobs.nether_worm_reveal(ent, start)
	local frame = math.min(EMERGE.y, EMERGE.x + math.floor((core.get_us_time() - start) / 1e6 * 20 + 0.5))
	ent.object:set_animation({x = frame, y = EMERGE.y}, 20, 0, false)
	ent.animation_current = "emerge"
	ent.temp.grug_nm_rise = start
end

core.register_entity(RIM, {
	initial_properties = {
		visual = "mesh",
		mesh = "grug_mobs_nether_worm.b3d",
		textures = {"grug_mobs_nether_worm.png"},
		visual_size = {x = 1, y = 1},
		physical = false, collide_with_objects = false, pointable = false,
		collisionbox = {0, 0, 0, 0, 0, 0}, selectionbox = {0, 0, 0, 0, 0, 0},
		makes_footstep_sound = false, static_save = false,
	},
	_grug_rim = true,
	on_activate = function(self)
		local object = self.object
		object:set_armor_groups({immortal = 1})
		grug_mobs.nether_rim_rest(object)
		object:set_bone_override(BODY, {position = {vec = SUNK}, scale = {vec = POINT}})
		object:set_bone_override(HEEL, {position = {vec = LIPS_DOWN}})
	end,
	on_punch = function() return true end,
})

-- ---- the coin ----------------------------------------------------------------------

-- Its use since Round 91: the Tithe Altar's offering (nether_altar.lua A.PRICE), handed
-- between players to pool it (round90-plan.md §2.4).
core.register_craftitem(C.COIN, {
	description = "Branded Coin",
	inventory_image = "grug_mobs_item_branded_coin.png",
})

-- ---- shared pieces -----------------------------------------------------------------

local function temp(self)
	local t = self.temp
	if not t then
		t = {}
		self.temp = t
	end
	return t
end

-- A clip from its first frame (since Luanti 5.17 every set_animation restarts the
-- animation, an unchanged one too: lua_api.md "set_animation"), except a loop that is
-- playing already, which runs on.
local function clip(self, name)
	local anims = self.animation
	if self.animation_current == name and anims and anims[name .. "_loop"] ~= false then
		return
	end
	self:set_animation(name, true)
end

-- The "!! " of the nametag (levels.lua tag_text) for the time of a warning.
local function warning(self, on)
	local t = temp(self)
	if (t.grug_telegraph == true) ~= on then
		t.grug_telegraph = on or nil
		if type(self.update_tag) == "function" then self:update_tag() end
	end
end

local function turn_to(self, pos, at)
	local yaw = atan2(-(at.x - pos.x), at.z - pos.z)
	self.object:set_yaw(yaw)
	return yaw
end

-- An object-local offset at yaw, in the world.
local function at_offset(pos, yaw, o)
	local c, s = cos(yaw), sin(yaw)
	return {x = pos.x + o.x * c - o.z * s, y = pos.y + o.y, z = pos.z + o.x * s + o.z * c}
end

local function effect(id, frame)
	grug_core.particles.play(id, frame)
end

-- Whether this creature gave `player` up (aim_failed below; nether_cast.lua C.given_up:
-- a set per creature). nether_places.lua puts it into the creatures' target veto, so
-- threat, a taunt and a punch ask it too.
local function given_up(self, player)
	local pp = player:get_pos()
	return pp ~= nil and C.given_up(self.temp and self.temp.grug_nm_gave,
		player:get_player_name(), pp, core.get_us_time() / 1e6)
end
grug_mobs.nether_given_up = given_up

-- A player this creature leaves alone: mobs_redo's acquisition skips the same
-- (general_attack), and the veto covers the evade, a give-up and its reach (the
-- creature's own give-ups asked here too, not only through the veto).
local function spared(self, player)
	local name = player:get_player_name()
	return mobs.has_priv(name, "peaceful_player") or mobs:is_invisible(self, name)
		or (self._grug_ignore_player ~= nil and self:_grug_ignore_player(player))
		or given_up(self, player)
end

-- Whether the creature reaches a player at pp (nether_cast.lua C.may_reach, ruling 4):
-- in the Nether proper, for the two worms within their shot's range (`_grug_nm_reach`
-- on the prototype) and for the Wickling within reach_dy rows (`_grug_nm_reach_dy`) of
-- where they stand, whatever cavern or way the player is in. nether_places.lua's veto and punch rule ask it too.
local function reaches(self, pp)
	local pos = self.object and self.object:get_pos()
	return pos ~= nil and C.may_reach(grug_core.nether.place_at(pp), pos, pp, self._grug_nm_reach,
		self._grug_nm_reach_dy)
end
grug_mobs.nether_reaches = reaches

-- A player the creature may fight now: alive, within its reach, not spared.
local function wanted(self, player)
	if not (player and core.is_player(player)) or player:get_hp() <= 0 then return false end
	local pp = player:get_pos()
	return pp ~= nil and reaches(self, pp) and not spared(self, player)
end

-- ---- the floor as it is (the warnings show where the damage is) --------------------

-- The first point on a -> b where a walkable node's box stops a straight shot (the same
-- test as the shot's own flight, verbs.lua straight_step: core.raycast against the
-- nodes' boxes, a stair's and a slab's included; an unloaded node stops it too), or nil.
local function first_solid(a, b)
	for pointed in core.raycast(a, b, false, false) do
		if pointed.type == "node" then
			local node = core.get_node_or_nil(pointed.under)
			local def = node and core.registered_nodes[node.name]
			if not def or def.walkable then return pointed.intersection_point end
		end
	end
	return nil
end

-- THE CAST'S SIGHT (Round 90 follow-up; every sight test of the Nether's cast asks it:
-- the creatures' target taking, the give-up's other player, a buried worm's wake and a
-- field mate's test in nether_places.lua): whether nothing that stops a body stands on
-- a -> b. A walkable node's box stops it (rock, a slab's or a stair's half, the same
-- boxes the shot's lock reads, homing.lua), a real liquid (poison water: a swimmer under
-- the surface stays unseen) and an unregistered node. Nether lava does not stop it: it
-- has no liquidtype and is not pointable, so the ray passes (it lies on the floor, below
-- the chest-high lines; core.line_of_sight stopped at it). A
-- position that is not loaded is skipped (environment.cpp:167-169; both ends lie within
-- 24 nodes of a player, so their blocks are loaded); a torch, a plant or any other node
-- a body walks through does not stop it. (core.line_of_sight
-- stops at every node but air, environment.cpp:63-79: a torch on the line hid a player.)
local function sees(a, b)
	for pointed in core.raycast(a, b, false, true) do
		if pointed.type == "node" then
			local node = core.get_node_or_nil(pointed.under)
			local def = node and core.registered_nodes[node.name]
			if not def or def.walkable or (def.liquidtype or "none") ~= "none" then return false end
		end
	end
	return true
end
grug_mobs.nether_sees = sees

-- The floor's surface under (x, z) for a walking cell whose feet row is `fy` (the walk
-- data's row): the top of the node under the feet there, a slab's or a stair's half
-- included; fy - 0.5 (a full node) when nothing is found.
local function surface_at(x, fy, z)
	local hit = first_solid({x = x, y = fy + 0.4, z = z}, {x = x, y = fy - 1.6, z = z})
	return hit and hit.y or fy - 0.5, hit ~= nil
end

-- The scripted creatures' target, twice a second: the mob's own target while it stays
-- wanted, anywhere within its reach (the threat table's switch and a taunt set it: the
-- tank turns her strike; a player shooting from the edge of its reach is not dropped,
-- so the mob never heals to full under fire from where it can answer), else the one
-- it picked, else the nearest wanted player in sight within `notice`. A new one goes through do_attack (combat, threat and the encounter's seams
-- follow it). Without any, once its cycle is idle, it resets (heal, threat and ledger
-- cleared).
local function look(self, pos, notice, idle)
	local t = temp(self)
	for k = 1, 2 do
		local current = k == 1 and self.attack or t.grug_nm_target
		if current and wanted(self, current) then
			if self.attack ~= current then self:do_attack(current, true) end
			t.grug_nm_target = current
			return current
		end
	end
	local eye = {x = pos.x, y = pos.y + 1.2, z = pos.z}
	local best, best_d
	for _, obj in ipairs(core.get_objects_inside_radius(pos, notice)) do
		if core.is_player(obj) and wanted(self, obj) then
			local pp = obj:get_pos()
			local d = vector.distance(pos, pp)
			if (not best_d or d < best_d) and
					grug_mobs.nether_sees(eye, {x = pp.x, y = pp.y + 1.4, z = pp.z}) then
				best, best_d = obj, d
			end
		end
	end
	if best then
		if self.attack ~= best then self:do_attack(best, true) end
		t.grug_nm_target = best
		return best
	end
	t.grug_nm_target = nil
	-- a target lost: a player coming back gets its three tries again
	t.grug_nm_fails = nil
	if idle and self.attack then
		grug_mobs.reset_home(self)
	end
	return nil
end

-- The shots leave over the mouth (`crown`, `lift` over it: a mouth low over a floor of
-- stairs would graze the next step), aimed at the target's chest, else its head.
local AIM_AT = {1, 1.6}
local function crown_at(self, pos, T, crown)
	local o = at_offset(pos, self.object:get_yaw() or 0, crown)
	return {x = o.x, y = o.y + T.lift, z = o.z}
end

-- The worms' shot (rulings 5 and 12): locked on its target the way the surface mobs' homing shots
-- are (grug_core.actor_projectile_lock, what grug_mobs.stamp_arrow_damage takes): only
-- within its range and when no walkable node stands on the line from its eye (the shot's
-- height over its feet) to the target's chest, else its head. Once locked the shot homes
-- on the target's body and cannot be stepped out of (a dodge roll still can).
-- {from, lock}, or nil when it cannot strike.
local function lock_on(self, pos, target, T, crown)
	local from = crown_at(self, pos, T, crown)
	for _, lift in ipairs(AIM_AT) do
		local lock = grug_core.actor_projectile_lock(self.object, target, from, T.spit_speed,
			T.spit_range, from.y - pos.y, lift)
		if lock then return {from = from, lock = lock} end
	end
	return nil
end

-- The homing shot itself: the fields stamp_arrow_damage writes (verbs.lua), with the lock
-- lock_on took and the worm's own hit.
local function homing_spit(self, shot, T)
	local object = core.add_entity(shot.from, SPIT)
	local ent = object and object:get_luaentity()
	if not ent then return end
	ent._grug_lock = shot.lock
	ent._grug_source = self.object
	ent._grug_damage = (self.damage or 1) * T.spit_mult
	ent._grug_attacker_level = self._grug_level
	ent._grug_poison = T.poison
end

-- A strike that cannot fly (rock between) waits this long before the next try.
local AIM_RETRY = 0.5
-- After this many tries in a row that rock stopped against the same player, the
-- creature gives that player up.
local AIM_TRIES = 3

-- A try at the strike that rock stopped (`strike`, lock_on, gave nil) against
-- `target`. The third in a row against the same player gives that player up (C.give_up:
-- for 15 s, or until they move 8 nodes, they are no target, their punches do nothing,
-- and threat and a taunt by them are refused: the creatures' veto, nether_places.lua),
-- and the creature turns to the nearest other player within its reach it sees and can
-- strike now (the same `strike` test), else it resets home: healed to full, threat and
-- tag gone.
-- THE RULE THAT HOLDS, for any number of players: a player rock shields from every
-- strike gets about a second (three tries) of hits on the creature, then nothing for
-- 15 s; while nobody it can strike is there, every give-up ends in a full heal, so no
-- damage done from shielded spots stays.
local function aim_failed(self, pos, t, target, T, crown, notice, strike)
	t.grug_nm_retry = AIM_RETRY
	local fails = t.grug_nm_fails
	if not (fails and fails.target == target) then
		fails = {target = target, n = 0}
		t.grug_nm_fails = fails
	end
	fails.n = fails.n + 1
	if fails.n < AIM_TRIES then return end
	t.grug_nm_fails = nil
	local tp = core.is_player(target) and target:get_pos()
	if tp then
		t.grug_nm_gave = t.grug_nm_gave or {}
		C.give_up(t.grug_nm_gave, target:get_player_name(), tp, core.get_us_time() / 1e6)
	end
	t.grug_nm_target = nil
	-- the nearest other player it sees and can strike now
	local eye = {x = pos.x, y = pos.y + 1.2, z = pos.z}
	local list = {}
	for _, obj in ipairs(core.get_objects_inside_radius(pos, notice)) do
		if core.is_player(obj) and wanted(self, obj) then
			local pp = obj:get_pos()
			if grug_mobs.nether_sees(eye, {x = pp.x, y = pp.y + 1.4, z = pp.z}) then
				list[#list + 1] = {obj = obj, pos = pp, d = vector.distance(pos, pp)}
			end
		end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	for _, c in ipairs(list) do
		turn_to(self, pos, c.pos)
		if strike(self, pos, c.obj, T, crown) then
			if self.attack ~= c.obj then self:do_attack(c.obj, true) end
			t.grug_nm_target = c.obj
			t.grug_nm_retry = 0
			return
		end
	end
	grug_mobs.reset_home(self)
end

grug_mobs.register_homing_arrow(SPIT, {
	label = "a spit of venom",
	visual = "sprite", visual_size = {x = 0.45, y = 0.45},
	textures = {"grug_core_mote.png^[multiply:#9bdc3a"},
	velocity = W.spit_speed, glow = 10, lifetime = 2,
	impact = "#9bdc3a",
	hit_player = function(self, player)
		-- The arrival hall stays calm: a shot that arrives after its target stepped in
		-- hurts nobody.
		local pp = player:get_pos()
		if not pp or grug_core.nether.place_at(pp) ~= "nether" then return end
		player:punch(self.object, 1.0, {full_punch_interval = 1.0,
			damage_groups = {fleshy = self._grug_damage or 1}}, nil)
		local poison = self._grug_poison
		if poison then
			grug_mobs.poison_player(player, poison.ticks, poison.interval, poison.damage)
		end
	end,
	hit_node = function() end,
})

-- A stun skips the mob's whole step (mobs/api.lua on_step: no do_custom while
-- `_grug_stun_left` runs). True on the first step after one, which takes the expired
-- countdown off (0 and nil mean the same to every reader). With the seconds of steps it
-- missed, measured on the clock against the last step this mob ran.
local function after_stun(self, t, dtime, now)
	local last = t.grug_nm_last
	t.grug_nm_last = now
	if self._grug_stun_left == nil then return false, 0 end
	self._grug_stun_left = nil
	return true, last and math.max(0, (now - last) / 1e6 - dtime) or 0
end

-- A phase the cycle entered: its clock starts (the windows read it, nether_cast.lua).
local function begin(st)
	st.since = core.get_us_time() / 1e6
end

-- ---- the Suturemaw -----------------------------------------------------------------

local function worm_step(self, dtime)
	local pos = self.object:get_pos()
	if not pos then return false end
	local t = temp(self)
	-- Breaking out (it took its rim's place with the body out, the emerge clip's rest
	-- playing, grug_nm_rise the wake on the clock): nothing before the clip's end, by the
	-- clock as the client plays it.
	local rise = t.grug_nm_rise
	if rise then
		if (core.get_us_time() - rise) / 1e6 < W.emerge then return false end
		t.grug_nm_rise, t.grug_nm_look = nil, 0
		clip(self, "stand")
	end
	-- Going back under: when the body is down, the rim takes the worm's place.
	if t.grug_nm_sink then
		t.grug_nm_sink = t.grug_nm_sink - dtime
		if t.grug_nm_sink <= 0 then
			t.grug_nm_sink = nil
			if grug_mobs.nether then grug_mobs.nether.bury(self) end
		end
		return false
	end
	local st = t.grug_nm_cycle
	if not st then
		st = {}
		t.grug_nm_cycle = st
	end
	-- A stun lets its phase run on by the time that passed (there is no warning to cancel).
	local stunned, gap = after_stun(self, t, dtime, core.get_us_time())
	if stunned then C.after_stun(st, gap, C.WORM_PHASES, C.WORM_WARNINGS) end
	t.grug_nm_look = (t.grug_nm_look or 0) - dtime
	local target = t.grug_nm_target
	if t.grug_nm_look <= 0 then
		t.grug_nm_look = 0.5
		target = look(self, pos, W.notice, st.phase == nil)
		if not target and st.phase == nil then
			-- Nobody within its reach, its cycle over: back under (a lost fight, a reset and
			-- a give-up all end here; the reset healed it, the rim forgets it anyway).
			t.grug_nm_sink = W.sink
			body_down(self.object, W.sink)
			return false
		end
	elseif target and not wanted(self, target) then
		target = nil
	end
	t.grug_nm_retry = math.max(0, (t.grug_nm_retry or 0) - dtime)
	local entered = C.cycle_step(st, dtime, C.WORM_PHASES, target ~= nil and t.grug_nm_retry < 1e-6)
	if entered then begin(st) end
	if entered == "spit" then
		-- No warning (ruling 5): turned to its target, it locks on and spits at once.
		turn_to(self, pos, target:get_pos())
		local shot = lock_on(self, pos, target, W, CROWN)
		if shot then
			t.grug_nm_fails = nil
			clip(self, "shoot")
			homing_spit(self, shot, W)
		else
			C.cycle_abort(st)
			aim_failed(self, pos, t, target, W, CROWN, W.notice, lock_on)
		end
	elseif entered then
		-- the rest after the shot's clip, and idle: the stand loop
		clip(self, "stand")
	end
	-- It turns to its target all the time it has one (ruling 5), not only to shoot.
	local face = target and t.grug_nm_target
	local fp = face and face:get_pos()
	if fp then turn_to(self, pos, fp) end
	return false
end

-- ---- the Wickling ------------------------------------------------------------------

-- The clouds a Wickling's fuse burns for, by cloud id: until when (the gas clock).
local fusing = {}

-- The gas module's clock (grug_nether gas.lua `now`).
local function gas_now()
	return core.get_us_time() / 1e6
end

-- The burst's reach on the floor round each cloud (C.ring_points), by cloud id: worked
-- out at its first fuse, kept while every point found its floor (the band's floor never
-- changes: nobody digs there; the layout and the clouds change only with a restart).
local RING_POINTS = 20
local rings = {}
local function burst_ring(cloud)
	local ring = rings[cloud.id]
	if ring then return ring end
	local N = rawget(_G, "grug_mapgen") and grug_mapgen.nether
	local f = N and N.ready and N.walk_at({x = cloud.x, y = cloud.y - 1, z = cloud.z})
	if not f then return {} end
	local complete = true
	ring = C.ring_points(cloud, RING_POINTS, function(x, z)
		local fy = C.grid_feet(f, math.floor(x + 0.5), math.floor(z + 0.5))
		if not fy then return nil end
		local y, found = surface_at(x, fy, z)
		if not found then complete = false end
		return y
	end)
	if complete then rings[cloud.id] = ring end
	return ring
end

local function imp_step(self, dtime)
	local pos = self.object:get_pos()
	if not pos then return end
	local t = temp(self)
	if grug_mobs.nether then grug_mobs.nether.leash_tick(self, pos, dtime) end
	local st = t.grug_nm_fuse
	if not st then
		st = {}
		t.grug_nm_fuse = st
	end
	-- A stun, or a lost fight (a reset home drops the target), puts a burning fuse
	-- out: no burst. A dead target is no lost fight: the fuse burns on for the pack.
	local stunned = after_stun(self, t, dtime, core.get_us_time())
	if (stunned or t.grug_evading or not self.attack) and C.imp_out(st) then
		self.knock_back, self.jump_height = nil, nil
		if st.cloud then fusing[st.cloud] = nil end
		warning(self, false)
		self.animation_current = nil
		clip(self, "stand")
	end
	local target = self.attack
	local fight = self.state == "attack" and target ~= nil
	local cloud
	local gas = rawget(_G, "grug_nether") and grug_nether.gas
	local now = gas_now()
	-- A fuse only for a target it may fight: in the Nether proper, never in the hall.
	if fight and not st.phase and (st.rest or 0) <= 0 and gas and wanted(self, target) then
		cloud = C.ready_gas_at(grug_nether.gas_chain, gas.state, pos, now)
		-- One fuse per cloud at a time: a second Wickling in it scratches on.
		if cloud and (fusing[cloud.id] or 0) > now then cloud = nil end
	end
	local event = C.imp_step(st, dtime, fight, cloud ~= nil)
	if event == "fuse" then
		fusing[cloud.id] = now + I.fuse + I.flash
		st.cloud = cloud.id
		-- From the fuse to the end of the recoil nothing moves it or changes its pose:
		-- no hit's push or walk clip (mobs_redo on_punch's knockback block), no hop
		-- (do_jump runs before do_custom). Instance fields of an unsaved mob, taken
		-- off again so it reads its definition.
		self.knock_back, self.jump_height = false, 0
		-- The burst's reach on the floor as it is, for the fuse's two seconds: where a
		-- body standing there is inside the sphere the burst hurts.
		local ring = burst_ring(cloud)
		for i = 1, RING_POINTS do
			local p = ring[i]
			if p then
				effect("nether_reach_mark", {caster = {x = p.x, y = p.y + 0.15, z = p.z},
					time = I.fuse})
			end
		end
		grug_mobs.root(self, I.fuse + I.flash)
		self:set_velocity(0)
		warning(self, true)
		clip(self, "fuse")
		t.grug_nm_spark = 0
	elseif event == "burst" then
		warning(self, false)
		clip(self, "flash")
		if gas then gas.ignite_at(pos) end
	elseif event == "free" then
		self.knock_back, self.jump_height = nil, nil
		st.cloud = nil
		self.animation_current = nil
		clip(self, "stand")
	end
	if st.phase == "fuse" then
		t.grug_nm_spark = (t.grug_nm_spark or 0) - dtime
		if t.grug_nm_spark <= 0 then
			t.grug_nm_spark = 0.5
			effect("nether_fuse", {caster = at_offset(pos, self.object:get_yaw() or 0, FUSE)})
		end
	end
	if st.phase then return false end
end

-- ---- the Cradleback ----------------------------------------------------------------

-- The grooves' points on the floor as it is: the walk data gives each its feet row
-- (C.lanes), the node under it its surface (a slab's or a stair's half lower than a
-- full node's). Each point also carries its groove's two edges (`edges`, lane_half less
-- 0.15 to either side), surfaced on their own columns, for the marks. At each clutch's
-- warning (the nodes are loaded then; the grooves are laid toward her target each time:
-- about 72 short rays every 15.75 s).
local EDGE = C.CRADLEBACK.lane_half - 0.15
local function surface_grooves(grooves)
	if grooves.surfaced then return end
	local N = rawget(_G, "grug_mapgen") and grug_mapgen.nether
	local rx, rz = grooves.fz, -grooves.fx
	local all = true
	for _, lane in ipairs(grooves.lanes) do
		for _, p in ipairs(lane.points) do
			p.fy = p.fy or p.y
			local y, found = surface_at(p.x, p.fy, p.z)
			p.y = y
			all = all and found
			local f = N and N.ready and N.walk_at and N.walk_at({x = p.x, y = p.fy, z = p.z})
			p.edges = {}
			for side = 1, 2 do
				local s = side == 1 and -EDGE or EDGE
				local ex, ez = p.x + rx * s, p.z + rz * s
				local efy = f and (C.grid_feet(f, math.floor(ex + 0.5), math.floor(ez + 0.5))) or p.fy
				local ey, efound = surface_at(ex, efy, ez)
				p.edges[side] = {x = ex, y = ey, z = ez}
				all = all and efound
			end
		end
	end
	grooves.surfaced = all
end

-- The clutch's warning: each lit groove marked along both its edges, node by node on
-- the surface (so a mark follows the groove's steps), for the time until the eggs leave;
-- the middle one from her collision front on its bearing (`front`, C.near_front), where its
-- sweep begins, never under her body.
local function mark_grooves(lanes, lit, front)
	for index, lane in ipairs(lanes) do
		local points, head = lane.points, lane.head or B.lane_start
		if lit[index] then
			for side = 1, 2 do
				for i = 1, #points - 1 do
					local along = head + i - 1
					if along + 1 > front then
						local a, b = points[i].edges, points[i + 1].edges
						a = a and a[side] or points[i]
						b = b and b[side] or points[i + 1]
						local f = math.max(0, front - along)
						a = {x = a.x + (b.x - a.x) * f, y = a.y + (b.y - a.y) * f, z = a.z + (b.z - a.z) * f}
						effect("nether_groove", {from = {x = a.x, y = a.y + 0.1, z = a.z},
							to = {x = b.x, y = b.y + 0.1, z = b.z}, time = B.clutch_warn + B.release_at})
					end
				end
			end
		end
	end
end

-- The players of her fight: the living players within her reach she may fight (the
-- warning line goes to them).
local function fight_players(self, pos)
	local out = {}
	for _, obj in ipairs(core.get_objects_inside_radius(pos, B.spit_range)) do
		if core.is_player(obj) and wanted(self, obj) then out[#out + 1] = obj end
	end
	return out
end

-- Her hit on a player from the clutch, without the engine's knockback (her body's punch
-- would push the player away from her at every hit and every tick of her poison). A
-- punch reason naming her body, so
-- the central modifier still applies the dodge, the level's pressure fit, armour and
-- absorbs, and a death is hers (as the traps' hit, grug_expeditions/traps.lua). True
-- when it struck.
local function hit_still(self, player, mult)
	local hp = player:get_hp()
	local amount = math.floor((self.damage or 1) * mult)
	if hp <= 0 or amount < 1 then return false end
	player:set_hp(math.max(0, hp - amount), {type = "punch", object = self.object})
	return true
end

-- The groove point nearest `along` nodes in front of her (the groove's first point `head`
-- in front).
local function point_at(points, along, head)
	local i = math.floor(along - head + 0.5) + 1
	return points[math.max(1, math.min(#points, i))]
end

-- The players a sweep or a pool may hurt round `centre`: alive, not spared, in the Nether
-- proper. {obj, pos}.
local function victims(self, centre, radius)
	local out = {}
	for _, obj in ipairs(core.get_objects_inside_radius(centre, radius)) do
		if core.is_player(obj) and obj:get_hp() > 0 and not spared(self, obj) then
			local pp = obj:get_pos()
			if pp and grug_core.nether.place_at(pp) == "nether" then
				out[#out + 1] = {obj = obj, pos = pp}
			end
		end
	end
	return out
end

-- The eggs leave (the release's frame 8): one down each lit groove.
local function launch_eggs(st, grooves)
	local eggs = {t = 0, glow = 0, hit = {}}
	for index, lane in ipairs(grooves.lanes) do
		if st.lit[index] and #lane.points > 0 then
			eggs[#eggs + 1] = {lane = lane}
		end
	end
	st.eggs = eggs
end

-- The rolling eggs, every step until each reached its groove's end: each sweeps its
-- groove across its whole width (C.in_band) over the stretch it covered this step and
-- hits every player there, once a clutch whatever the eggs (a glow across the band every
-- 0.1 s shows it); at the end each cracks into a pool over its groove's far part.
local function roll_eggs(self, st, dtime, home, grooves)
	local eggs = st.eggs
	if not eggs then return end
	local t0 = eggs.t
	eggs.t = t0 + dtime
	eggs.glow = eggs.glow - dtime
	local glow = eggs.glow <= 0
	if glow then eggs.glow = 0.1 end
	local fx, fz = grooves.fx, grooves.fz
	local rx, rz = fz, -fx
	local near = victims(self, home, B.lane_start + B.lane_len + B.lane_gap + 2)
	local done = true
	for _, egg in ipairs(eggs) do
		local points, head = egg.lane.points, egg.lane.head or B.lane_start
		local a0 = C.egg_along(#points, t0, head)
		local a1, at_end = C.egg_along(#points, eggs.t, head)
		done = done and at_end
		if glow then
			local p = point_at(points, a1, head)
			local x, z = home.x + fx * a1 + rx * egg.lane.x, home.z + fz * a1 + rz * egg.lane.x
			effect("nether_egg", {from = {x = x - rx * EDGE, y = p.y + 0.35, z = z - rz * EDGE},
				to = {x = x + rx * EDGE, y = p.y + 0.35, z = z + rz * EDGE}})
		end
		for _, v in ipairs(near) do
			local name = v.obj:get_player_name()
			if not eggs.hit[name] then
				local along, lateral = C.lane_frame(home, fx, fz, v.pos)
				-- (from half a node behind the egg, never nearer her than her collision front:
				-- a player hugging her flank is not swept)
				if C.in_band(egg.lane.x, along, lateral, math.max(grooves.front or B.mid_front, a0 - 0.5),
						a1 + 0.5) then
					local p = point_at(points, along, head)
					if v.pos.y > p.y - 1 and v.pos.y < p.y + 2 then
						eggs.hit[name] = true
						-- (no push: a client brakes a push in the air at 20 nodes/s², so
						-- one carries v²/40 nodes and could throw nobody into the poison;
						-- Round 90 follow-up, Round 91 CAST's measurement)
						if hit_still(self, v.obj, B.egg_mult) then
							grug_mobs.poison_player(v.obj, B.egg_poison.ticks,
								B.egg_poison.interval, B.egg_poison.damage)
						end
					end
				end
			end
		end
	end
	if not done then return end
	-- The eggs crack: poison over the last pool_len nodes of each lit groove, its whole width.
	st.pools = st.pools or {}
	st.pool_tick = 0 -- the new poison ticks at once, then every second
	for _, egg in ipairs(eggs) do
		local points, head = egg.lane.points, egg.lane.head or B.lane_start
		local from, to = C.pool_span(#points, head)
		local lo, hi = math.huge, -math.huge
		for k = 1, #points do
			local a = head + k - 1
			if a >= from and a <= to then
				lo, hi = math.min(lo, points[k].y), math.max(hi, points[k].y)
			end
		end
		local mid = (from + to) / 2
		local half_along = (to - from) / 2
		st.pools[#st.pools + 1] = {lane_x = egg.lane.x, from = from, to = to, lo = lo, hi = hi,
			left = B.pool_time,
			centre = {x = home.x + fx * mid + rx * egg.lane.x, y = lo,
				z = home.z + fz * mid + rz * egg.lane.x},
			half = {x = math.abs(fx) * half_along + math.abs(rx) * B.lane_half,
				z = math.abs(fz) * half_along + math.abs(rz) * B.lane_half},
			reach = math.sqrt(half_along * half_along + B.lane_half * B.lane_half) + 1}
	end
	st.eggs = nil
end

-- The cracked eggs' poison over the grooves' far part, once a second while it lasts: a
-- player in it is hurt once a tick, however many pools overlap there.
local function tick_pools(self, st, dtime, home, grooves)
	local pools = st.pools
	if not pools then return end
	st.pool_tick = (st.pool_tick or 0) - dtime
	if st.pool_tick > 0 then return end
	st.pool_tick = st.pool_tick + 1
	local hurt, keep = {}, {}
	for _, pool in ipairs(pools) do
		pool.left = pool.left - 1
		effect("nether_brood_pool", {caster = pool.centre, half = pool.half})
		for _, v in ipairs(victims(self, pool.centre, pool.reach + 2)) do
			local name = v.obj:get_player_name()
			if not hurt[name] then
				local along, lateral = C.lane_frame(home, grooves.fx, grooves.fz, v.pos)
				if C.in_band(pool.lane_x, along, lateral, pool.from, pool.to) and
						v.pos.y > pool.lo - 1 and v.pos.y < pool.hi + 2 then
					hurt[name] = true
					hit_still(self, v.obj, B.pool_mult)
				end
			end
		end
		if pool.left > 0 then keep[#keep + 1] = pool end
	end
	st.pools = #keep > 0 and keep or nil
end

local function brood_step(self, dtime)
	local pos = self.object:get_pos()
	if not pos then return false end
	local t = temp(self)
	-- The elite's frontal wind-up (telegraph.lua) never starts: her cycle is her fight.
	t.grug_tg_cd = 10
	local grooves = t.grug_nm_grooves
	local phases = grooves and C.BROOD_PHASES or C.BROOD_STRIKE
	local st = t.grug_nm_cycle
	if not st then
		st = {}
		t.grug_nm_cycle = st
	end
	-- She cannot be stunned today (grug_mobs.stun refuses a boss id); if a stun ever
	-- reaches her, the worm's rule holds.
	local stunned, gap = after_stun(self, t, dtime, core.get_us_time())
	if stunned and C.after_stun(st, gap, phases, C.BROOD_WARNINGS) then
		begin(st)
		st.lit = nil
		warning(self, false)
		clip(self, "stand")
	end
	t.grug_nm_look = (t.grug_nm_look or 0) - dtime
	local target = t.grug_nm_target
	if t.grug_nm_look <= 0 then
		t.grug_nm_look = 0.5
		target = look(self, pos, B.notice, st.phase == nil)
	elseif target and not wanted(self, target) then
		target = nil
	end
	-- Her clutch's warning whose target is gone stops (until its eggs left) when she has
	-- nobody else to fight (a lost fight, a reset).
	if C.BROOD_WARNINGS[st.phase] and not st.eggs and not target then
		target = look(self, pos, B.notice, false)
	end
	if C.BROOD_WARNINGS[st.phase] and not st.eggs and not target then
		C.cycle_abort(st)
		st.lit = nil
		warning(self, false)
		clip(self, "stand")
	end
	t.grug_nm_retry = math.max(0, (t.grug_nm_retry or 0) - dtime)
	local entered = C.cycle_step(st, dtime, phases, target ~= nil and t.grug_nm_retry < 1e-6)
	if entered then begin(st) end
	if entered == "spit" then
		-- Her strike is the worm's (ruling 12): turned to her target she locks on and
		-- spits at once, no warning, no window after it.
		turn_to(self, pos, target:get_pos())
		local shot = lock_on(self, pos, target, B, BROOD_CROWN)
		if shot then
			t.grug_nm_fails = nil
			clip(self, "shoot")
			homing_spit(self, shot, B)
		else
			C.cycle_abort(st)
			aim_failed(self, pos, t, target, B, BROOD_CROWN, B.notice, lock_on)
			entered = nil
		end
	elseif entered == "clutch_warn" then
		-- A clutch with nobody to aim at (her target lost in her recovery, nobody else in
		-- sight) stops before its marks show.
		if not target then target = look(self, pos, B.notice, false) end
		local foe = target and target:get_pos()
		if not foe then
			C.cycle_abort(st)
			clip(self, "stand")
		else
			-- The grooves laid toward her target where it stands now (ruling 19: the
			-- named player's groove, whatever side): mouth down them, the needle uphill;
			-- the target's groove and a neighbour marked together, the line to her fight.
			local floor_at = t.grug_nm_floor
			local aim = floor_at and C.aim_grooves(floor_at, pos, foe) or grooves
			aim.front = C.near_front(aim.fx, aim.fz)
			st.aim = aim
			self.object:set_yaw(aim.yaw)
			surface_grooves(aim)
			st.lit = C.pick_lit(select(2, C.lane_frame(pos, aim.fx, aim.fz, foe)), math.random)
			mark_grooves(aim.lanes, st.lit, aim.front)
			warning(self, true)
			grug_core.warning_line(fight_players(self, pos), B.line:format(target:get_player_name()))
			clip(self, "clutch")
		end
	elseif entered == "release" then
		clip(self, "release")
	elseif entered == "shoulder" then
		clip(self, "shoulder")
	elseif entered then
		warning(self, false)
		clip(self, "stand")
	end
	-- The eggs leave at the release's frame 8 and roll on into the shoulder's first frames.
	if st.phase == "release" and st.lit and not st.eggs and st.t >= B.release_at then
		warning(self, false)
		launch_eggs(st, st.aim)
		st.lit = nil
	end
	-- (the eggs and their poison run down the last clutch's grooves)
	if st.aim then
		roll_eggs(self, st, dtime, pos, st.aim)
		tick_pools(self, st, dtime, pos, st.aim)
	end
	-- She turns to her target all the time except through her clutch (mouth down the
	-- grooves, her exposed side where the grooves say).
	local face = target and t.grug_nm_target
	local fp = face and face:get_pos()
	if fp and (st.phase == nil or st.phase == "spit" or st.phase == "recover" or st.phase == "rest") then
		turn_to(self, pos, fp)
	end
	return false
end

-- ---- the death ---------------------------------------------------------------------

-- THE DEATH (Round 91 DEATH, the user's findings 3 and 8 after the joint test). Every
-- creature of the Nether (base() below, Yokehorn and the Bailiff by their own on_die)
-- dies through here instead of mobs_redo's death_anim, which removed the body at its
-- clip's last frame: it plays its death clip (`die`: a range of its model that ends on
-- its dead pose and does not loop; the worms' clips return to their rest pose at their
-- end, so they play only to their held hook) and then lies in that pose for C.DEATH_HOLD
-- seconds before it goes. Nothing replaces the clip: a dead mob runs no step
-- (mobs/api.lua on_step), and every other writer of a clip asks for a living body (the
-- kit's kit_clip, the cast's phases run in their steps). The rest is death_anim's: no
-- longer pointable, collidable or saved, standing still; and the body carries no name tag
-- or health any more (its tag carrier goes at once, not after the hold). A body without a
-- death clip shows only the hold. True (the removal is its own).
local function nether_death(self)
	local object = self.object
	local anims = self.animation
	local length = 0
	if anims and anims.die_start and anims.die_end then
		length = math.max(0, (anims.die_end - anims.die_start) / (anims.die_speed or 15))
	end
	grug_mobs.remove_tag_carrier(self)
	object:set_properties({pointable = false, collide_with_objects = false, static_save = false})
	self:set_velocity(0)
	if length > 0 then self:set_animation("die", true) end
	core.after(length + C.DEATH_HOLD, function()
		if object:get_pos() then object:remove() end
	end)
	return true
end
grug_mobs.nether_death = nether_death

-- ---- the registrations -------------------------------------------------------------

-- What the three share: placed and kept by nether_places.lua, never saved, never
-- expiring, outside the active-mob limit, silent (the round ships no sound); their
-- death is nether_death's (a definition with its own on_die calls it itself).
local function base(def)
	def.type = "monster"
	-- Day and night alike (the spawn clock every registration states; no spawn row).
	def.clock = "any"
	def._grug_voice = false
	def._grug_fixed_level = C.LEVEL
	def._grug_authored = true
	def._grug_unsaved = true
	def.lifetimer = 30000
	def.attack_players, def.attack_npcs = true, false
	def.visual = "mesh"
	def.rotate = 0
	def.water_damage, def.lava_damage, def.light_damage = 0, 1, 0
	def.fear_height = def.fear_height or 3
	def.makes_footstep_sound = false
	def.on_die = def.on_die or nether_death
	return def
end

-- The two worms: they never move and never take mobs_redo's states (header); no hop
-- (jump_height 0: mobs_redo's do_jump reads it, not `jump`).
local function scripted(def)
	def.attack_type = "shoot"
	def.arrow = SPIT
	def.shoot_interval = 100
	def.walk_velocity, def.run_velocity, def.walk_chance = 0, 0, 0
	def.jump, def.jump_height, def.stepheight, def.knock_back = false, 0, 0, false
	def.pathfinding = 1
	def.group_attack = false
	def.view_range = 1
	return def
end

-- Seconds a clip blends from the one before (set_animation's frame_blend): the snout's
-- end pose after a shot eases back into the stand loop.
local FRAME_BLEND = 0.2

grug_mobs.register_disposition(WORM, "aggressive")
grug_mobs.register_mob(WORM, base(scripted({
	description = "Suturemaw",
	_grug_tier = "normal",
	mesh = "grug_mobs_nether_worm.b3d",
	textures = {{"grug_mobs_nether_worm.png"}},
	visual_size = {x = 1, y = 1},
	-- the selection is the rooted body above the tread over its stand and shot clips
	-- (measured from the meshes: x -0.59..0.42, z -0.27..1.35, 1.12 high), so a hit
	-- lands on what the player sees; the collision keeps the first version's footprint
	collisionbox = {-0.55, 0, -0.8, 0.55, 1.2, 0.8},
	selectionbox = {-0.65, 0, -0.35, 0.5, 1.2, 1.4, rotate = true},
	animation = {
		frame_blend = FRAME_BLEND,
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 65, walk_speed = 20, walk_loop = true,
		emerge_start = 66, emerge_end = 94, emerge_speed = 20, emerge_loop = false,
		shoot_start = 126, shoot_end = 138, shoot_speed = 20, shoot_loop = false,
		-- (the model's die is 200-226: the crown twists into a low hook, held 207-217, then
		-- draws back into line, its rest pose: played to 217, the hook held, it stays down;
		-- Round 91 DEATH, the user's finding 8: played whole, a dead worm stood up again)
		die_start = 200, die_end = 217, die_speed = 20, die_loop = false,
	},
	drops = {{name = C.COIN, chance = 1, min = 1, max = 1}},
	do_custom = worm_step,
})))

grug_mobs.register_disposition(IMP, "aggressive")
grug_mobs.register_mob(IMP, base({
	description = "Wickling",
	_grug_tier = "normal",
	_grug_hp_scale = I.hp_scale,
	_grug_leash_range = 20,
	attack_type = "dogfight", reach = 2, pathfinding = 1,
	walk_velocity = 1.2, run_velocity = 4.2, walk_chance = 30,
	jump = true, jump_height = 4, stepheight = 1.1, fear_height = 3,
	view_range = 14, group_attack = true,
	mesh = "grug_mobs_nether_imp.b3d",
	textures = {{"grug_mobs_nether_imp.png"}},
	visual_size = {x = 1, y = 1},
	collisionbox = {-0.34, 0, -0.325, 0.34, 0.78, 0.325},
	selectionbox = {-0.5, 0, -0.45, 0.5, 1, 0.6, rotate = true},
	animation = {
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 57, walk_speed = 20, walk_loop = true,
		run_start = 41, run_end = 57, run_speed = 32, run_loop = true,
		punch_start = 58, punch_end = 78, punch_speed = 20, punch_loop = false,
		fuse_start = 79, fuse_end = 119, fuse_speed = 20, fuse_loop = false,
		flash_start = 120, flash_end = 136, flash_speed = 20, flash_loop = false,
		die_start = 137, die_end = 159, die_speed = 20, die_loop = false,
	},
	drops = {{name = C.COIN, chance = 1, min = 1, max = 1}},
	do_custom = imp_step,
}))

-- The elite path multiplies size and boxes by 1.4 (levels.lua): the definition
-- carries the final size divided by it (the handover).
local ELITE = 1.4
local function shrink(box)
	local out = {}
	for index = 1, 6 do out[index] = box[index] / ELITE end
	out.rotate = box.rotate
	return out
end

grug_mobs.register_disposition(BROOD, "aggressive")
grug_mobs.register_mob(BROOD, base(scripted({
	description = "Cradleback",
	_grug_tier = "elite",
	_grug_hp_scale = B.hp_scale,
	mesh = "grug_mobs_nether_worm_boss.b3d",
	textures = {{"grug_mobs_nether_worm_boss.png"}},
	visual_size = {x = 1 / ELITE, y = 1 / ELITE},
	-- (the rooted body above the tread over her clips, needle and tail aside: x
	-- -1.42..1.56, z -1.55..2.13, 2.11 high)
	collisionbox = shrink({-0.95, 0, -1.275, 0.95, 2.15, 1.275}),
	selectionbox = shrink({-1.45, 0, -1.6, 1.6, 2.2, 2.2, rotate = true}),
	animation = {
		frame_blend = FRAME_BLEND,
		stand_start = 0, stand_end = 40, stand_speed = 20, stand_loop = true,
		walk_start = 41, walk_end = 65, walk_speed = 20, walk_loop = true,
		emerge_start = 66, emerge_end = 94, emerge_speed = 20, emerge_loop = false,
		shoot_start = 126, shoot_end = 138, shoot_speed = 20, shoot_loop = false,
		clutch_start = 200, clutch_end = 224, clutch_speed = 20, clutch_loop = false,
		release_start = 225, release_end = 243, release_speed = 20, release_loop = false,
		shoulder_start = 244, shoulder_end = 300, shoulder_speed = 20, shoulder_loop = false,
		-- (the model's die is 301-327, the worm's: played to its held hook, 318)
		die_start = 301, die_end = 318, die_speed = 20, die_loop = false,
	},
	drops = {},
	do_custom = brood_step,
})))

-- Their reach (nether_cast.lua C.may_reach): the two worms' shot range; the Wickling's
-- is its chase leash.
core.registered_entities[WORM]._grug_nm_reach = W.spit_range
core.registered_entities[BROOD]._grug_nm_reach = B.spit_range
core.registered_entities[IMP]._grug_nm_reach_dy = I.reach_dy

-- Round 91 CAST: the pieces the next three families share with these
-- (nether_families.lua), and the families themselves.
grug_mobs.nether_kit = {
	temp = temp, clip = clip, warning = warning, turn_to = turn_to, at_offset = at_offset,
	effect = effect, wanted = wanted, spared = spared, surface_at = surface_at,
	after_stun = after_stun, hit_still = hit_still, victims = victims, base = base,
	FRAME_BLEND = FRAME_BLEND,
}
dofile(modpath .. "/nether_families.lua")
-- Round 91 MINIBOSS: the Lintel Wardens, the Widow of Echoes, the Plumb Collector and the
-- Worm Nest's brood sacs.
dofile(modpath .. "/nether_minibosses.lua")
