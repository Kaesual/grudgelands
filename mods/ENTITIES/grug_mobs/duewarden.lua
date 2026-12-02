-- Duewarden (Round 72; his own file, body and skills since Round 89.2 DUE,
-- docs/planning/round89.2-plan.md §3 "Duewarden", docs/design/expeditions.md §15):
-- the boss of The Last Mint, the level 60 Expedition, on the Walking Die
-- (grug_mobs.boss_bodies.duewarden). grug_expeditions places him by his template's
-- boss marker as an elite at the run's level; he stands before the press until
-- someone comes and drops nothing (the reward room pays). His skills, one at a time
-- (grug_mobs/boss_kit.lua):
--
--   die strike  the elite tier's 2 s wind-up and frontal hit (telegraph.lua, today's
--               numbers), its clip the body's; where it lands a floor brand lies for
--               BRAND_TIME seconds (grug_mobs.expedition_brand), so the tank moves him.
--               Its sight test is the traps' rule, which no brand stops.
--   the press   every PRESS_EVERY seconds: the warning line, the press's two eyes
--               flare, PRESS_WINDUP seconds later the heat sweeps his hall and hits
--               every player of the run in it whom either eye sees (from the named
--               point in the open cell before the eye to the player's feet +
--               CHEST), once, for PRESS_SHARE: the four columns are the cover.
--   dues        at DUES_AT of his health: the warning line, then Ember Wisps join his
--               fight from the template's two named places until DUES_MAX are alive
--               (the second call fills only what is free).
--   heat        each living add of his attempt adds HEAT to his melee and die strike
--               and lights one more furnace slit (the body's heat_textures), counted
--               every step, never remembered: right after a reload and a reset too.
--
-- Everything his skills put into the world (brands, adds, the heated look) goes at a
-- wipe, a reset and his death (the kit's `clear`, grug_mobs.expedition_clear).
-- Outside an Expedition the Expedition's calls are absent or answer nothing: he
-- keeps the die strike's hit without its brand and has no press; the dues still
-- show their line when grug_expeditions is loaded, but no add joins.

local BODY = grug_mobs.boss_bodies.duewarden
local NAME = "grug_mobs:duewarden"

-- First values for the user's test (plan §3), one place.
local HP_SCALE = 9 -- an elite's HP times this (14 until Round 89.2)
local BRAND_RADIUS, BRAND_TIME, BRAND_SHARE = 2.5, 20, 0.15 -- the die strike's brand
local PRESS_FIRST, PRESS_EVERY, PRESS_WINDUP = 20, 30, 4 -- s
local PRESS_SHARE = 0.5
local CHEST = 1.2 -- nodes over a player's feet: where the heat's sight line ends
local EYES = {"press_eye_west", "press_eye_east"} -- the template's places
local DUES_AT = {0.7, 0.4}
local DUES_WINDUP = 1.5 -- s
local DUES_MAX = 2
local DUES_PLACES = {"dues_west", "dues_east"}
local DUES_MOB = "grug_mobs:ember_wisp"
local HEAT = 0.2 -- per living add, on his melee and die strike
local PRESS_LINE = "The eyes of the press flare up."
local DUES_LINE = "Duewarden calls in what he is owed."

-- A clip of the body table as the kit takes it.
local function clip(c)
	return {x = c.frames.x, y = c.frames.y, speed = c.speed, loop = c.loop}
end

local function adds_of(self)
	return grug_mobs.expedition_add_count and grug_mobs.expedition_add_count(self) or 0
end

-- The heat: the look and the damage for `n` living adds. The damage is the level's
-- (levels.lua stats_for, as apply_stats sets it) times the heat, written only when it
-- differs, so a reload's or a tier's fresh value is heated again at once.
local function heat(self, n)
	n = math.max(0, math.min(n, #BODY.heat_textures - 1))
	local t = self.temp
	if t.grug_due_heat ~= n then
		t.grug_due_heat = n
		grug_mobs.set_base_texture(self, {BODY.heat_textures[n + 1]})
	end
	if self._grug_level then
		local _, damage = grug_mobs.stats_for(self._grug_level, self._grug_tier)
		local want = damage * (1 + HEAT * n)
		if self.damage ~= want then self.damage = want end
	end
end

-- The press's sight test, the hit's and the cover map's (tools/r892_due): does any
-- of the eye points see a player standing at `feet`? (The traps' sight rule: only a
-- walkable node blocks, so a brand or a trap's mark under the player does not.)
local function press_sees(eyes, feet)
	local chest = {x = feet.x, y = feet.y + CHEST, z = feet.z}
	for _, eye in ipairs(eyes) do
		if grug_mobs.expedition_in_sight(eye, chest) then return true end
	end
	return false
end

local function eye_points(self)
	if not (grug_mobs.expedition_place and grug_mobs.expedition_in_sight and grug_mobs.expedition_hit) then
		return nil
	end
	local out = {}
	for i, name in ipairs(EYES) do
		out[i] = grug_mobs.expedition_place(self, name)
		if not out[i] then return nil end
	end
	return out
end

-- The press's facing for the heat's fan: the axis from the eyes toward his home.
local function press_dir(self, eyes)
	local home = self._grug_home or (self.object and self.object:get_pos())
	local ex, ez = (eyes[1].x + eyes[2].x) / 2, (eyes[1].z + eyes[2].z) / 2
	local dx, dz = home and home.x - ex or 0, home and home.z - ez or 1
	if math.abs(dx) > math.abs(dz) then return {x = dx > 0 and 1 or -1, y = 0, z = 0} end
	return {x = 0, y = 0, z = dz >= 0 and 1 or -1}
end

-- Every living player standing in his hall (the room of grug_mobs/boss_floor.lua);
-- expedition_hit refuses one who is not inside his run.
local function hall_players(self)
	local room = grug_mobs.expedition_boss_room and grug_mobs.expedition_boss_room(self)
	if not room then return {} end
	local out = {}
	for _, player in ipairs(core.get_connected_players()) do
		local p = player:get_hp() > 0 and player:get_pos()
		if p and p.x >= room.x0 - 0.5 and p.x < room.x1 + 0.5 and p.z >= room.z0 - 0.5 and
				p.z < room.z1 + 0.5 and p.y >= room.y0 - 0.5 and p.y < room.y1 + 0.5 then
			out[#out + 1] = player
		end
	end
	return out
end

local function press_fire(self, s)
	local eyes = s.eyes
	local dir = press_dir(self, eyes)
	for _, eye in ipairs(eyes) do
		grug_core.particles.play("boss_press_heat", {caster = eye, dir = dir})
	end
	local use, hit = {}, 0
	for _, player in ipairs(hall_players(self)) do
		if press_sees(eyes, player:get_pos()) and grug_mobs.expedition_hit(self, player, PRESS_SHARE, use) then
			hit = hit + 1
		end
	end
	s.hit = hit
end

local press = {
	id = "press", first = PRESS_FIRST, every = PRESS_EVERY, windup = PRESS_WINDUP,
	clip = clip(BODY.clips.press_call),
	start = function(self, s)
		s.eyes = eye_points(self)
		if not s.eyes then return false end
		grug_mobs.kit_warn(self, PRESS_LINE)
		for _, eye in ipairs(s.eyes) do
			grug_core.particles.play("boss_press_flare", {caster = eye})
		end
	end,
	fire = press_fire,
}

local function dues(at)
	return {
		id = "dues_" .. math.floor(at * 100 + 0.5), at = at, windup = DUES_WINDUP,
		clip = clip(BODY.clips.dues),
		start = function(self)
			if not grug_mobs.expedition_add or adds_of(self) >= DUES_MAX then return false end
			grug_mobs.kit_warn(self, DUES_LINE)
		end,
		fire = function(self)
			local free = DUES_MAX - adds_of(self)
			for _, place in ipairs(DUES_PLACES) do
				if free <= 0 then break end
				if grug_mobs.expedition_add(self, DUES_MOB, place, "normal") then free = free - 1 end
			end
		end,
	}
end

local def = {
	description = "Duewarden", clock = "any", type = "monster",
	_grug_voice = "giant",
	_grug_tier = "elite", _grug_spawn_domains = {"underground"},
	_grug_hp_scale = HP_SCALE,
	attack_type = "dogfight", attack_players = true, group_attack = false,
	reach = 3, pathfinding = 1, walk_velocity = 1.5, run_velocity = 4.6,
	jump = true, jump_height = 4, stepheight = 1.1, fear_height = 8,
	view_range = 14, walk_chance = 0,
	visual = "mesh", mesh = BODY.mesh, glow = 2,
	textures = {table.copy(BODY.textures)},
	visual_size = table.copy(BODY.visual_size),
	collisionbox = table.copy(BODY.collisionbox),
	selectionbox = table.copy(BODY.selectionbox),
	makes_footstep_sound = true,
	animation = table.copy(BODY.animation),
	drops = {},
	water_damage = 0, lava_damage = 6, light_damage = 0,
	-- The heat, counted every step (the kit runs before it, held or not).
	do_custom = function(self)
		if self.state ~= "die" and (self.health or 0) > 0 and self.temp then heat(self, adds_of(self)) end
	end,
}

local skills = {press}
for _, at in ipairs(DUES_AT) do skills[#skills + 1] = dues(at) end

grug_mobs.boss_kit(NAME, def, {
	skills = skills,
	-- The die strike: the elite wind-up with today's numbers, its brand where it lands.
	elite = {
		clip = clip(BODY.clips.die_strike),
		landed = function(self, at)
			if self.set_animation then self:set_animation("punch") end
			if grug_mobs.expedition_brand then
				grug_mobs.expedition_brand(self, at, {radius = BRAND_RADIUS, time = BRAND_TIME,
					share = BRAND_SHARE})
			end
		end,
		-- The traps' sight rule (only a walkable node blocks), so his own brands on the
		-- arena's stairs never shield a player from the next die strike (telegraph.lua).
		sight = function(a, b)
			local clear = grug_mobs.expedition_in_sight or core.line_of_sight
			return clear(a, b)
		end,
	},
	players = function(self)
		local list = grug_mobs.expedition_fight_players and grug_mobs.expedition_fight_players(self)
		if list then return list end
		local target = self.attack
		return core.is_player(target) and {target} or {}
	end,
	clear = function(self)
		if grug_mobs.expedition_clear then grug_mobs.expedition_clear(self) end
		if self.temp and self.object then heat(self, 0) end
	end,
})
grug_mobs.register_mob(NAME, def)
-- The painted body and its slits keep their colours (levels.lua tier_tint, as the kings).
core.registered_entities[NAME]._grug_no_tint = BODY.no_tint

-- For the fixtures and the cover map (tools/r892_due): the numbers and the one sight
-- test the press hits with.
grug_mobs.duewarden = {
	HP_SCALE = HP_SCALE, BRAND_RADIUS = BRAND_RADIUS, BRAND_TIME = BRAND_TIME, BRAND_SHARE = BRAND_SHARE,
	PRESS_FIRST = PRESS_FIRST, PRESS_EVERY = PRESS_EVERY, PRESS_WINDUP = PRESS_WINDUP,
	PRESS_SHARE = PRESS_SHARE, CHEST = CHEST, EYES = EYES, DUES_AT = DUES_AT,
	DUES_WINDUP = DUES_WINDUP, DUES_MAX = DUES_MAX, DUES_PLACES = DUES_PLACES, DUES_MOB = DUES_MOB,
	HEAT = HEAT, PRESS_LINE = PRESS_LINE, DUES_LINE = DUES_LINE,
	press_sees = press_sees,
}
