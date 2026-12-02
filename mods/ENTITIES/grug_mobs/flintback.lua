--
-- Flintback (Round 71; Round 89.2 FLINT, round89.2-plan.md §3 "The fights"): the boss
-- of The Stilled Seam, the level 20-69 Expedition for three
-- (docs/planning/round71-l20-description.md, docs/design/expeditions.md). The living
-- rock the miners took for the seam's back wall, on a body of his own, the Seam Mantle
-- (grug_mobs.boss_bodies.flintback, boss_bodies.lua). grug_expeditions places him by
-- his template's boss marker, as an elite at the run's level; he stands on the working
-- face until someone comes and drops nothing: the reward room pays.
--
-- Between his skills he fights as the Stone Golem does (golem.lua): rocks at range,
-- melee when close, and its rock (grug_mobs:rock_entity, registered there). Two
-- skills, one at a time (the boss kit, boss_kit.lua), teach a first boss two steps:
--   ROCKFALL  every ROCKFALL_EVERY s: the warning line, he stamps for ROCKFALL_WINDUP,
--             then a ring under each player of his fight and one more on a random cell
--             of his floor, a rock into each ROCKFALL_DELAY later (grug_expeditions
--             expedition_strikes: a player in two rings is hit once). He holds until
--             the rocks have fallen.
--   THE ROLL  first after ROLL_FIRST s, then every ROLL_EVERY s: the warning line names
--             the living player of his fight farthest from him; he curls up for
--             ROLL_CURL s facing that player, the line shown on the floor, then rolls
--             the straight line at ROLL_SPEED nodes a second until a wall, a drop, lava
--             or his room's edge stops him (the kit's charge, kit_charge). Every player
--             the rolled body passes is hit once for ROLL_SHARE and thrown aside; then
--             he is dazed for ROLL_DAZE s: no attack, no turning, damage taken as
--             always. A line of no length dazes him at once (no line, no warning).
-- The automatic elite wind-up is off for him (the kit's `elite = false`).
--
-- A hit is a share of the run level's neutral pool on the traps' damage path
-- (expedition_hit, expedition_strikes): the rock 45 %, the roll 60 %; an ungeared
-- Priest (0.8 of the pool) survives either from full health (ruling 1; the numbers in
-- tools/r892_flint). A wipe, a reset and his death take back every pending rock
-- (kit.clear -> expedition_clear); a skill that had a player in its area, and the
-- roll's end hit or not, is his attack for the 15 s rule (boss_floor.lua).
--
-- Outside an Expedition (an admin's spawn) the fight has no players for the kit
-- (expedition_fight_players answers nil): he fights as a golem without skills.
--

local body = grug_mobs.boss_bodies.flintback

-- First values for the user's test (round89.2-plan.md §3).
local HP_SCALE = 6 -- times an elite's health (8 before Round 89.2)
local ROCKFALL_EVERY = 18 -- s; the first use after as long
local ROCKFALL_WINDUP = 1 -- s of the stamp before the rings
local ROCKFALL_DELAY = 1.5 -- s from the rings to the rocks (the traps' WARNING)
local ROCKFALL_RADIUS = 2 -- a ring's radius (the traps' RADIUS)
local ROCKFALL_SHARE = 0.45 -- of the run level's neutral pool
local ROCKFALL_FALL = 0.4 -- s a rock is seen falling before it lands
local ROCKFALL_HEIGHT = 5 -- nodes over the floor it falls from
local ROLL_FIRST, ROLL_EVERY = 12, 25 -- s
local ROLL_CURL = 2 -- s curled up, the line on the floor
local ROLL_SPEED = 10 -- nodes a second
local ROLL_MAX = 40 -- nodes: longer than his room's diagonal
local ROLL_DAZE = 1.5 -- s
local ROLL_SHARE = 0.60 -- of the run level's neutral pool
-- Nodes edge to edge where his contact run stops (grug_obstacle.melee_measure):
-- his snout reaches about 1.1 nodes past his square collision box at the elite size,
-- so the ordinary stop of a node pokes it into the player before him. The run moves
-- him up to 0.4 nodes past the stop in a server step; his edge reach is 2.0, so his
-- swings still land (tools/r78_boss part C).
local STOP_GAP = 1.5

local LINE_ROCKFALL = "The dome groans above Flintback."
local LINE_ROLL = "Flintback curls up and turns toward %s."

-- A body table clip as the kit's {x, y, speed, loop}.
local function clip(name)
	local c = body.clips[name]
	return {x = c.frames.x, y = c.frames.y, speed = c.speed, loop = c.loop}
end
-- The stamp's release after its held rear-up: the attack's swing, once.
local STAMP_DOWN = {x = body.animation.punch_start, y = body.animation.punch_end,
	speed = body.animation.punch_speed, loop = false}

local function fight_players(self)
	return grug_mobs.expedition_fight_players and grug_mobs.expedition_fight_players(self) or nil
end

--
-- Rockfall.
--

-- His floor's cells as a list, made once per floor (boss_floor.lua's set).
local floor_lists = setmetatable({}, {__mode = "k"})
local function floor_cells(cells)
	local list = floor_lists[cells]
	if not list then
		list = {}
		for k in pairs(cells) do list[#list + 1] = k end
		table.sort(list) -- the same order every time, so a seed gives the same spot
		floor_lists[cells] = list
	end
	return list
end

-- A random cell of his floor as a floor position (feet), or nil.
local function random_spot(self)
	local cells = grug_mobs.boss_floor_of(self)
	if not cells then return nil end
	local list = floor_cells(cells)
	if #list == 0 then return nil end
	-- boss_floor.lua's key: (x + 32768) * 2^32 + (y + 32768) * 2^16 + (z + 32768)
	local k = list[math.random(#list)]
	local x = math.floor(k / 4294967296)
	local rest = k - x * 4294967296
	local y = math.floor(rest / 65536)
	local z = rest - y * 65536
	return {x = x - 32768, y = y - 32768 - 0.5, z = z - 32768}
end

local rockfall = {
	id = "rockfall",
	every = ROCKFALL_EVERY,
	windup = ROCKFALL_WINDUP,
	clip = clip("stamp"),
	start = function(self, s)
		if not grug_mobs.expedition_strikes then return false end
		grug_mobs.kit_warn(self, LINE_ROCKFALL)
	end,
	-- The stamp: the rings under the players of his fight as they stand now.
	fire = function(self, s)
		grug_mobs.kit_clip(self, STAMP_DOWN)
		local spots = {}
		for _, player in ipairs(grug_mobs.kit_players(self)) do spots[#spots + 1] = player:get_pos() end
		local extra = random_spot(self)
		if extra then spots[#spots + 1] = extra end
		s.spots = spots
		s.left = ROCKFALL_DELAY
		s.strikes = grug_mobs.expedition_strikes(self, spots, {share = ROCKFALL_SHARE,
			radius = ROCKFALL_RADIUS, delay = ROCKFALL_DELAY})
	end,
	step = function(self, s, dtime)
		s.left = s.left - dtime
		if not s.fell and s.left <= ROCKFALL_FALL and s.strikes then
			s.fell = true
			for _, at in ipairs(s.spots) do
				grug_core.particles.play("flintback_rockfall", {target = at,
					time = math.max(0.1, s.left), height = ROCKFALL_HEIGHT})
			end
		end
		return s.left <= 0
	end,
	undo = function(self, s)
		if s.strikes and grug_mobs.expedition_cancel then grug_mobs.expedition_cancel(s.strikes) end
		s.strikes = nil
	end,
}

--
-- The roll.
--
local roll_spec = {
	id = "roll",
	first = ROLL_FIRST,
	every = ROLL_EVERY,
	windup = ROLL_CURL,
	speed = ROLL_SPEED,
	max = ROLL_MAX,
	daze = ROLL_DAZE,
	clips = {curl = clip("curl"), roll = clip("roll"), dazed = clip("dazed")},
	room = function(self)
		return grug_mobs.expedition_boss_room and grug_mobs.expedition_boss_room(self) or nil
	end,
	hit = function(self, player)
		if grug_mobs.expedition_hit then grug_mobs.expedition_hit(self, player, ROLL_SHARE) end
	end,
	start = function(self, s)
		if s.line.length > 0 and s.target then grug_mobs.kit_warn(self, LINE_ROLL:format(s.target)) end
	end,
}

-- The rolled body at his live size: the table's lengths are the normal tier's, his
-- body is scaled by `_grug_visual_scale` (1.4 as an elite, unless his room kept it
-- smaller, room.lua). The spec is the charge's (one per entity name), so it is set
-- for this body before each call of the charge, which reads it only inside the call.
local function sized(self)
	local scale = self._grug_visual_scale or 1
	roll_spec.width = body.rolled.width * scale
	roll_spec.height = body.rolled.height * scale
end
local roll = grug_mobs.kit_charge(roll_spec)
for _, k in ipairs({"start", "fire", "step"}) do
	local inner = roll[k]
	roll[k] = function(self, s, ...)
		sized(self)
		return inner(self, s, ...)
	end
end

--
-- The definition: the Stone Golem's attacks (golem.lua golem_def, see there for each
-- value's reason) on the Seam Mantle.
--
local animation = table.copy(body.animation)
-- No throw clip on this body: the attack's swing doubles as it (golem.lua).
animation.shoot_start, animation.shoot_end = animation.punch_start, animation.punch_end
animation.shoot_speed = animation.punch_speed

local flintback = {
	description = "Flintback",
	_grug_voice = "elemental",
	clock = "any",
	type = "monster",
	_grug_tier = "elite",
	_grug_hp_scale = HP_SCALE,
	reach = 3,
	attack_type = "dogshoot",
	attack_players = true,
	group_attack = false,
	pathfinding = 1,
	arrow = "grug_mobs:rock_entity",
	arrow_override = grug_mobs.stamp_arrow_damage,
	shoot_interval = 3,
	-- Aim lift (golem.lua): mobs_redo aims from his origin + 0.5 at the target's feet
	-- - 0.5 and throws from his collision box's middle. Here the origin is at his feet,
	-- so the aim points a node down on level ground: +1 sends the rock flat.
	shoot_offset = 1,
	dogshoot_switch = 1,
	walk_velocity = 1,
	run_velocity = 4.6,
	jump = false,
	stepheight = 1.1,
	fear_height = 4,
	view_range = 16,
	walk_chance = 0,

	visual = "mesh",
	mesh = body.mesh,
	textures = {table.copy(body.textures)},
	visual_size = table.copy(body.visual_size),
	collisionbox = table.copy(body.collisionbox),
	selectionbox = table.copy(body.selectionbox),
	makes_footstep_sound = true,
	animation = animation,

	drops = {},
	water_damage = 0,
	lava_damage = 4,
	light_damage = 0,
}

grug_mobs.boss_kit("grug_mobs:flintback", flintback, {
	skills = {rockfall, roll},
	elite = false,
	players = fight_players,
	clear = function(self)
		if grug_mobs.expedition_clear then grug_mobs.expedition_clear(self) end
	end,
})
grug_mobs.register_mob("grug_mobs:flintback", flintback)

-- Custom fields mobs_redo does not copy from a definition, on the prototype.
local proto = core.registered_entities["grug_mobs:flintback"]
proto._grug_no_tint = body.no_tint
proto._grug_stop_gap = STOP_GAP
