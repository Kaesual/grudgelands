-- Round 89.2 lane DUE portable test (LuaJIT): Duewarden, the boss of The Last Mint,
-- in his own file on his own body with his skills (round89.2-plan.md §3 "Duewarden",
-- §4 DUE). Loads the REAL grug_mobs/boss_bodies.lua, telegraph.lua, boss_kit.lua and
-- duewarden.lua, the particle helper and catalogue (tools/r40_pm/helper_stub.lua) and
-- mobs/api.lua's set_animation; the Expedition's calls are recorded stubs over the
-- BUILT template's hall (tools/r892_due/hall.lua: the traps' own sight rule, the
-- press's own test). Checks:
--   R  the registration: the body table's mesh, texture, boxes and clips, 9 x an
--      elite's HP, no tint, the kit (the die strike kept, the press, two dues);
--   D  the die strike: the elite wind-up with the body's clip, a brand where it lands
--      (2.5, 20 s, 15 %); a player and he himself on brands in his room are still hit
--      across a stair's level change; the arena with brands everywhere, the engine's
--      test against his own (the numbers printed);
--   P  the press: first after 20 s of fight, then every 30 s; the warning line to the
--      fight's players, the flare at both eyes, 4 s held with the body's clip, then
--      the heat (the fan with `collide`) and one hit of 50 % on every player of the
--      run in his hall either eye sees, none behind a column, none outside the hall;
--      a reset during the wind-up takes it back;
--   C  the cover: the built template's counts and patches (tools/r892_due/cover.lua);
--   U  the dues: at 70 % the line and two Ember Wisps at the two places; at 40 % only
--      what is free; with two alive no line; both thresholds at once in order;
--   H  the heat: one furnace slit more and 20 % more melee and die strike per living
--      add, back to rest when they go, after a reload and at a reset or death (the
--      Expedition's clear once);
--   N  ruling 1: one skill from full health does not kill an ungeared Priest.
-- Usage (repo root): luajit tools/r892_due/portable_test.lua [REPO]
-- Prints "R892 DUE PORTABLE PASS checks=<n>" or raises.
local repo = arg and arg[1] or "."
local checks = 0
local function check(ok, label)
	checks = checks + 1
	if not ok then error("FAIL " .. label, 2) end
	return ok
end
local function eq(a, b, label)
	check(a == b, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end
local function near(a, b, eps, label)
	check(a ~= nil and math.abs(a - b) <= eps, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end
local function read(path)
	local handle = assert(io.open(repo .. "/" .. path, "rb"))
	local text = handle:read("*a")
	handle:close()
	return text
end

-- The hall first (it loads duewarden.lua on stubs of its own and gives them back).
local H = dofile(repo .. "/tools/r892_due/hall.lua")(repo)
local M0 = H.minp

-- ---------------------------------------------------------------------------
-- The fake engine: a clock, players, the hall's nodes.
-- ---------------------------------------------------------------------------
local us = 1000000
local function vec(x, y, z) return {x = x, y = y, z = z} end
vector = {
	new = function(x, y, z)
		if type(x) == "table" then return vec(x.x, x.y, x.z) end
		return vec(x, y, z)
	end,
	add = function(a, b) return vec(a.x + b.x, a.y + b.y, a.z + b.z) end,
	subtract = function(a, b) return vec(a.x - b.x, a.y - b.y, a.z - b.z) end,
	multiply = function(a, s) return vec(a.x * s, a.y * s, a.z * s) end,
	offset = function(a, x, y, z) return vec(a.x + x, a.y + y, a.z + z) end,
	distance = function(a, b)
		local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
		return math.sqrt(x * x + y * y + z * z)
	end,
}
-- The engine's line_of_sight (environment.cpp line_of_sight: every node on the line
-- that is not air stops it; util/numeric.h floatToInt takes a half away from zero).
local function engine_int(v)
	local r = v + (v > 0 and 0.5 or -0.5)
	return (r >= 0 and math.floor(r) or math.ceil(r)) + 0
end
local function engine_sight(a, b)
	local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
	local n = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy + dz * dz) / 0.02))
	for i = 0, n do
		local t = i / n
		if H.world(engine_int(a.x + dx * t), engine_int(a.y + dy * t), engine_int(a.z + dz * t)) ~= "air" then
			return false
		end
	end
	return true
end

local players = {}
local particles_sent = {}
core = {
	registered_entities = {},
	registered_nodes = setmetatable({}, {__index = function(_, name) return H.def_of(name) end}),
	get_us_time = function() return us end,
	is_player = function(obj) return type(obj) == "table" and obj.is_player ~= nil and obj:is_player() end,
	get_player_by_name = function(name) return players[name] end,
	get_connected_players = function()
		local out = {}
		for _, p in pairs(players) do out[#out + 1] = p end
		table.sort(out, function(a, b) return a.name < b.name end)
		return out
	end,
	line_of_sight = engine_sight,
	yaw_to_dir = function(yaw) return vec(-math.sin(yaw), 0, math.cos(yaw)) end,
	dir_to_yaw = function(dir) return -math.atan2(dir.x, dir.z) end,
	log = function() end,
	after = function() error("no core.after on the boss") end,
	add_particle = function(def) particles_sent[#particles_sent + 1] = {kind = "single", def = def} end,
	add_particlespawner = function(def) particles_sent[#particles_sent + 1] = {kind = "spawner", def = def} end,
	settings = {get = function() return nil end, get_bool = function() return nil end},
}
if not table.copy then
	local function copy(t)
		if type(t) ~= "table" then return t end
		local out = {}
		for k, v in pairs(t) do out[k] = copy(v) end
		return out
	end
	table.copy = copy
end

local function new_player(name, pos)
	local p = {name = name, pos = pos, hp = 20}
	function p:is_player() return true end
	function p:get_player_name() return self.name end
	function p:get_pos() return self.pos and vec(self.pos.x, self.pos.y, self.pos.z) end
	function p:get_hp() return self.hp end
	function p:punch(_, _, caps) self.punched = (self.punched or 0) + 1 self.last_punch = caps end
	players[name] = p
	return p
end
-- A player standing on a template cell of the hall (feet as the proof's height map).
local function cell_of(x, z)
	for _, c in ipairs(H.cells) do
		if c.x == x and c.z == z then return c end
	end
	error("no floor cell " .. x .. "," .. z)
end
local function feet_at(x, z, low)
	local c = cell_of(x, z)
	return vec(M0.x + x, M0.y + (low and c.feet or c.h - 0.5), M0.z + z)
end

-- ---------------------------------------------------------------------------
-- The real code.
-- ---------------------------------------------------------------------------
grug_core = {mono_time = function() return us / 1e6 end}
grug_core.particles = dofile(repo .. "/tools/r40_pm/helper_stub.lua")(repo)
local warnings = {}
grug_core.warning_line = function(list, text)
	local names = {}
	for _, p in ipairs(list) do names[#names + 1] = p:get_player_name() end
	warnings[#warnings + 1] = {text = text, names = table.concat(names, ","), at = us / 1e6}
	return #list
end

local calls = {reset = 0, death = 0, attacked = 0}
local defs = {}
grug_mobs = {}
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_bodies.lua")
local BODY = grug_mobs.boss_bodies.duewarden
grug_mobs.tier_telegraphs = function(tier) return tier == "elite" end
grug_mobs.root = function() end
grug_mobs.leash_reset = function() calls.reset = calls.reset + 1 end
grug_mobs.settle_mob_death = function() calls.death = calls.death + 1 return true end
grug_mobs.boss_attacked = function() calls.attacked = calls.attacked + 1 end
grug_mobs.register_mob = function(name, def)
	defs[name] = def
	core.registered_entities[name] = {}
end
local BASE_DAMAGE = 100
grug_mobs.stats_for = function() return 8088, BASE_DAMAGE, 0 end
local textures = {}
grug_mobs.set_base_texture = function(self, list)
	textures[#textures + 1] = list[1]
	self.base_texture = list
end
mobs = {mob_class = {on_deactivate = function() end}}
dofile(repo .. "/mods/ENTITIES/grug_mobs/telegraph.lua")
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_kit.lua")

-- The Expedition's calls, recorded (their own rules: tools/r892_room).
local X = {fight = {}, hits = {}, brands = {}, adds = {}, clears = 0, outsiders = {}}
local ROOM = {x0 = M0.x + H.ENVELOPE.x0, x1 = M0.x + H.ENVELOPE.x1, z0 = M0.z + H.ENVELOPE.z0,
	z1 = M0.z + H.ENVELOPE.z1, y0 = M0.y, y1 = M0.y + 63}
grug_mobs.expedition_fight_players = function() return X.fight end
grug_mobs.expedition_boss_room = function() return ROOM end
grug_mobs.expedition_hit = function(self, player, share, use)
	if X.outsiders[player:get_player_name()] or player:get_hp() <= 0 then return false end
	if use then
		if use[player:get_player_name()] then return false end
		use[player:get_player_name()] = true
	end
	X.hits[#X.hits + 1] = {name = player:get_player_name(), share = share, at = us / 1e6}
	grug_mobs.boss_attacked(self)
	return true
end
grug_mobs.expedition_brand = function(self, pos, opts)
	X.brands[#X.brands + 1] = {pos = pos, opts = opts}
	return {}
end
grug_mobs.expedition_add = function(self, mob, place, tier)
	X.adds[#X.adds + 1] = {mob = mob, place = place, tier = tier, alive = true}
	return {}
end
grug_mobs.expedition_add_count = function()
	local n = 0
	for _, a in ipairs(X.adds) do if a.alive then n = n + 1 end end
	return n
end
grug_mobs.expedition_clear = function()
	X.clears = X.clears + 1
	for _, a in ipairs(X.adds) do a.alive = false end
end
grug_mobs.expedition_place = function(self, name)
	local p = H.tpl.places[name]
	return p and vec(M0.x + p.x, M0.y + p.y, M0.z + p.z) or nil
end
grug_mobs.expedition_in_sight = function(a, b) return H.clear_between(a, b) end

dofile(repo .. "/mods/ENTITIES/grug_mobs/duewarden.lua")
local NAME = "grug_mobs:duewarden"
local DEF = defs[NAME]
local KIT = grug_mobs.boss_kits[NAME]
local DUE = grug_mobs.duewarden

-- mobs_redo's set_animation, cut out of api.lua (the kit's clip patch inside).
local mob_class = {}
do
	local api = read("mods/ENTITIES/mobs/api.lua")
	local a = assert(api:find("function mob_class:set_animation(anim, force)", 1, true))
	local _, b = api:find("\nend\n", a, true)
	local chunk = assert(loadstring(api:sub(a, b), "=set_animation"))
	setfenv(chunk, setmetatable({random = math.random, core = core, mob_class = mob_class}, {__index = _G}))
	chunk()
end

-- ---------------------------------------------------------------------------
-- R. The registration.
-- ---------------------------------------------------------------------------
check(DEF ~= nil and KIT ~= nil and DUE ~= nil, "R registered with a kit")
eq(DEF.mesh, BODY.mesh, "R the Walking Die's mesh")
eq(DEF.textures[1][1], BODY.textures[1], "R its atlas")
for i = 1, 6 do
	eq(DEF.collisionbox[i], BODY.collisionbox[i], "R the collision box " .. i)
	eq(DEF.selectionbox[i], BODY.selectionbox[i], "R the selection box " .. i)
end
check(DEF.selectionbox.rotate == true, "R the selection box turns")
eq(DEF.animation.die_start, BODY.animation.die_start, "R the body's ranges")
eq(DEF._grug_hp_scale, 9, "R 9 x an elite's HP")
eq(DEF._grug_tier, "elite", "R an elite")
eq(core.registered_entities[NAME]._grug_no_tint, true, "R no gold tint (the user, 2026-11-29)")
check(DEF.on_die == nil and DEF.on_death == nil, "R no on_die: mobs_redo plays the body's death clip")
eq(#DEF.drops, 0, "R he drops nothing")
eq(DEF.walk_chance, 0, "R he stands until someone comes")
check(type(KIT.elite) == "table" and type(KIT.elite.landed) == "function" and type(KIT.elite.sight) == "function",
	"R the die strike is the elite wind-up kept, with its brand and its sight")
eq(KIT.elite.clip.x, BODY.clips.die_strike.frames.x, "R the die strike's clip")
local ids = {}
for _, s in ipairs(KIT.skills) do ids[#ids + 1] = s.id end
eq(table.concat(ids, ","), "press,dues_70,dues_40", "R his skills")
check(not read("mods/ENTITIES/grug_mobs/land_guard.lua"):find("duewarden", 1, true), "R the Sentinel's file is his own")
local init = read("mods/ENTITIES/grug_mobs/init.lua")
local i_kit, i_body = init:find('"/boss_kit.lua")', 1, true), init:find('"/boss_bodies.lua")', 1, true)
local i_due = init:find('"/duewarden.lua")', 1, true)
check(i_due and i_due > i_kit and i_due > i_body, "R loaded after the kit and the bodies")

-- ---------------------------------------------------------------------------
-- The boss: an entity table on a fake object at a map position.
-- ---------------------------------------------------------------------------
local SCALE = 1.4 -- an elite (levels.lua), the room check keeps it here
local CBOX = {}
for i = 1, 6 do CBOX[i] = BODY.collisionbox[i] * SCALE end
local function new_boss(pos)
	local b = {name = NAME, temp = {}, health = 72792, hp_max = 72792, state = "attack", reach = 3,
		damage = BASE_DAMAGE, rotate = 0, punch_timer = 0, punch_interval = 1, _grug_tier = "elite",
		_grug_level = 60, _grug_cbox = CBOX, animation = table.copy(BODY.animation),
		_grug_home = vec(M0.x + 64, M0.y + 30, M0.z + 23)}
	setmetatable(b, {__index = mob_class})
	local o = {pos = vec(pos.x, pos.y, pos.z), yaw = 0, v = vec(0, 0, 0), anims = {}}
	function o:get_pos() return not self.removed and vec(self.pos.x, self.pos.y, self.pos.z) or nil end
	function o:set_pos(p) self.pos = vec(p.x, p.y, p.z) end
	function o:get_velocity() return vec(self.v.x, self.v.y, self.v.z) end
	function o:set_velocity(v) self.v = vec(v.x, v.y, v.z) end
	function o:get_yaw() return self.yaw end
	function o:set_yaw(y) self.yaw = y end
	function o:get_properties() return {collisionbox = CBOX} end
	function o:set_animation(range, speed) self.anims[#self.anims + 1] = {x = range.x, y = range.y, speed = speed} end
	b.object = o
	function b:update_tag() end
	return b
end
-- One server step as init.lua's wrapper runs it: the wind-up, then the definition's.
local function step(b, dt)
	us = us + math.floor(dt * 1e6 + 0.5)
	grug_mobs.telegraph_tick(b, dt)
	return DEF.do_custom(b, dt)
end
local function face(b, at)
	local p = b.object:get_pos()
	b.object:set_yaw(core.dir_to_yaw(vec(at.x - p.x, 0, at.z - p.z)))
end
local function clear_world()
	H.reset()
	X.fight, X.hits, X.brands, X.adds, X.outsiders = {}, {}, {}, {}, {}
	warnings, particles_sent, textures = {}, {}, {}
	for name in pairs(players) do players[name] = nil end
end

-- ---------------------------------------------------------------------------
-- D. The die strike.
-- ---------------------------------------------------------------------------
-- A line between two levels of his arena that a brand stops for the engine's test
-- and not for the traps' rule: he on the arena's floor, the player up a stair ring,
-- both on brands.
local BRAND = "grug_expeditions:floor_brand"
local function brand_cell(x, z)
	local c = cell_of(x, z)
	H.set(M0.x + x, M0.y + c.h, M0.z + z, BRAND)
end
local pick
do
	local marker = cell_of(64, 23)
	for _, c in ipairs(H.cells) do
		local d = math.sqrt((c.x - 64) ^ 2 + (c.z - 23) ^ 2)
		if not pick and d >= 2 and d <= 3.5 and c.h ~= marker.h then
			H.reset()
			for _, o in ipairs(H.cells) do
				if math.abs(o.x - 64) <= 5 and math.abs(o.z - 23) <= 5 then brand_cell(o.x, o.z) end
			end
			local a = feet_at(64, 23)
			local p = feet_at(c.x, c.z)
			local lift = 1.1
			local from, to = vector.offset(a, 0, lift, 0), vector.offset(p, 0, lift, 0)
			if not engine_sight(from, to) and H.clear_between(from, to) then pick = c end
		end
	end
end
check(pick ~= nil, "D a line his own brands stop for the engine's test exists in his arena")
do
	local b = new_boss(feet_at(64, 23)) -- his box starts at his feet
	local tank = new_player("tank", feet_at(pick.x, pick.z))
	b.attack = tank
	X.fight = {tank}
	face(b, tank:get_pos())
	local wound, clip_seen
	for _ = 1, 80 do
		step(b, 0.1)
		if b.temp.grug_tg_left then
			wound = true
			local last = b.object.anims[#b.object.anims]
			clip_seen = clip_seen or (last and last.x == BODY.clips.die_strike.frames.x)
		end
		face(b, tank:get_pos())
	end
	check(wound, "D the die strike winds up")
	check(clip_seen, "D with the body's die strike clip")
	check((tank.punched or 0) >= 1, ("D the tank on a brand up the stair ring at %d,%d is hit"):format(pick.x, pick.z))
	eq(tank.last_punch.damage_groups.fleshy, 3 * BASE_DAMAGE, "D x3, today's numbers")
	check(#X.brands >= 1, "D a brand where it landed")
	local br = X.brands[1]
	eq(br.opts.radius, 2.5, "D the brand's radius")
	eq(br.opts.time, 20, "D 20 s")
	eq(br.opts.share, 0.15, "D 15 % a second")
	local p = b.object:get_pos()
	near(math.sqrt((br.pos.x - p.x) ^ 2 + (br.pos.z - p.z) ^ 2), 3, 1e-6, "D at his reach in front of him")
	near(br.pos.y, p.y, 1e-6, "D on the floor under his feet")
	clear_world()
end
-- The whole arena with a brand on every cell: each pair 1.5 to 4.5 apart (the cone's
-- range), 1.1 over the feet (the kit's lift), feet on the low half of a stair.
do
	local cells = {}
	for _, c in ipairs(H.cells) do
		if c.x >= 52 and c.x <= 76 and c.z >= 14 and c.z <= 36 then cells[#cells + 1] = c end
	end
	local function count(test)
		local n, clear = 0, 0
		for _, a in ipairs(cells) do
			local pa = vector.offset(feet_at(a.x, a.z), 0, 1.1, 0)
			for _, c in ipairs(cells) do
				local d = math.sqrt((a.x - c.x) ^ 2 + (a.z - c.z) ^ 2)
				if d >= 1.5 and d <= 4.5 then
					n = n + 1
					if test(pa, vector.offset(feet_at(c.x, c.z, true), 0, 1.1, 0)) then clear = clear + 1 end
				end
			end
		end
		return n, clear
	end
	H.reset()
	local n, engine_bare = count(engine_sight)
	local _, own_bare = count(KIT.elite.sight)
	for _, c in ipairs(cells) do brand_cell(c.x, c.z) end
	local _, engine_branded = count(engine_sight)
	local _, own_branded = count(KIT.elite.sight)
	print(("die strike lines in the arena (%d pairs): engine %d clear, %d with brands everywhere; "
		.. "his own test %d and %d"):format(n, engine_bare, engine_branded, own_bare, own_branded))
	eq(own_branded, own_bare, "D no brand stops his own test")
	check(engine_branded < engine_bare, "D the engine's test loses lines to brands")
	check(own_bare >= engine_bare - n * 0.02, "D his test sees about what the engine sees without brands")
	H.reset()
end

-- ---------------------------------------------------------------------------
-- P. The press.
-- ---------------------------------------------------------------------------
eq(DUE.PRESS_FIRST, 20, "P first after 20 s")
eq(DUE.PRESS_EVERY, 30, "P then every 30 s")
eq(DUE.PRESS_WINDUP, 4, "P 4 s of warning")
eq(DUE.PRESS_SHARE, 0.5, "P 50 %")
eq(DUE.PRESS_LINE, "The eyes of the press flare up.", "P the line (plan §3)")
-- The eyes: the template's places, the open cells before the two lamps.
for i, name in ipairs({"press_eye_west", "press_eye_east"}) do
	local p = H.tpl.places[name]
	eq(p.x .. "," .. p.y .. "," .. p.z, (i == 1 and "61" or "66") .. ",34,12", "P " .. name)
	eq(H.map.name(p.x, p.y, p.z), "air", "P " .. name .. " is open")
	eq(H.map.name(p.x, p.y, p.z - 1), "grug_materials:emberglass_lamp", "P before its eye")
end
do
	-- Who stands where: a seen cell, a hidden cell behind a column, one in sight of
	-- only one eye, one of another run, one outside the hall, one dead.
	local seen_cell, hidden_cell, one_eye
	for _, c in ipairs(H.cells) do
		local s = H.seen_by(c)
		if not seen_cell and s[1] and s[2] and c.z > 30 then seen_cell = c end
		if not hidden_cell and not s[1] and not s[2] and c.x <= 52 and c.z >= 19 and c.z <= 21 then hidden_cell = c end
		if not one_eye and (s[1] ~= s[2]) then one_eye = c end
	end
	check(seen_cell and hidden_cell and one_eye, "P the cells exist")
	local b = new_boss(feet_at(64, 23))
	local tank = new_player("a_tank", feet_at(64, 21))
	local hid = new_player("b_hidden", feet_at(hidden_cell.x, hidden_cell.z))
	local open = new_player("c_open", feet_at(seen_cell.x, seen_cell.z))
	local half = new_player("d_one_eye", feet_at(one_eye.x, one_eye.z))
	local stranger = new_player("e_other_run", feet_at(seen_cell.x + 1, seen_cell.z))
	local outside = new_player("f_outside", vec(M0.x + 64, M0.y + 32.5, M0.z + 45))
	local dead = new_player("g_dead", feet_at(seen_cell.x - 1, seen_cell.z))
	dead.hp = 0
	X.outsiders.e_other_run = true
	X.fight = {tank, hid, open, half}
	b.attack = tank
	-- Far enough that the die strike waits: the press alone (the elite needs melee).
	tank.pos = feet_at(64, 30)
	local press_at, held = {}, 0
	local t0 = us / 1e6
	for _ = 1, math.floor(86 / 0.1 + 0.5) do
		local before = #warnings
		if step(b, 0.1) == false then held = held + 1 end
		if #warnings > before then press_at[#press_at + 1] = warnings[#warnings].at end
	end
	eq(#press_at, 3, "P three presses in 86 s of fight")
	near(press_at[1] - t0, 20, 0.11, "P the first after 20 s")
	near(press_at[2] - press_at[1], 30, 0.11, "P the next 30 s after")
	near(press_at[3] - press_at[2], 30, 0.11, "P and again")
	eq(warnings[1].text, DUE.PRESS_LINE, "P the line")
	eq(warnings[1].names, "a_tank,b_hidden,c_open,d_one_eye", "P to the fight's players")
	near(held * 0.1, 3 * 4, 0.35, "P held for the 4 s of each wind-up")
	-- The hits: one per press on each seen player of the run inside the hall.
	local by = {}
	for _, h in ipairs(X.hits) do
		by[h.name] = (by[h.name] or 0) + 1
		eq(h.share, 0.5, "P 50 %")
		local after = h.at
		local nearest = math.huge
		for _, t in ipairs(press_at) do nearest = math.min(nearest, math.abs(after - t - 4)) end
		check(nearest < 0.11, "P the hit 4 s after the line")
	end
	eq(by.c_open, 3, "P the player both eyes see: once a press")
	eq(by.d_one_eye, 3, "P the player one eye sees: once a press")
	eq(by.a_tank, 3, "P the tank in the open")
	eq(by.b_hidden, nil, ("P none behind the column (%d,%d)"):format(hidden_cell.x, hidden_cell.z))
	eq(by.e_other_run, nil, "P none of another run")
	eq(by.f_outside, nil, "P none outside his hall")
	eq(by.g_dead, nil, "P none dead")
	-- The look: the flare at both eyes, the heat's fan from both with `collide`.
	local flares, heats = 0, 0
	for _, s in ipairs(particles_sent) do
		if s.kind == "spawner" then
			if s.def.collisiondetection then
				heats = heats + 1
				check(s.def.collision_removal == true, "P the heat is removed where it meets a node")
				check(s.def.vel.min.z >= 8 and s.def.vel.max.z <= 13, "P the heat flies into the hall (+z)")
				check(s.def.amount <= 96 and s.def.time <= 1, "P within the budget")
			elseif s.def.amount == 24 then
				flares = flares + 1
			end
		end
	end
	eq(flares, 6, "P the flare at both eyes, three presses")
	eq(heats, 6, "P the heat from both eyes, three presses")
	-- The clip of the call.
	local call = false
	for _, a in ipairs(b.object.anims) do
		if a.x == BODY.clips.press_call.frames.x then call = true end
	end
	check(call, "P the body's press call clip")
	-- A reset in the wind-up takes it back.
	X.hits = {}
	local before = #warnings
	for _ = 1, 400 do
		step(b, 0.1)
		if #warnings > before then break end
	end
	check(#warnings > before, "P a fourth press winds up")
	step(b, 1)
	grug_mobs.leash_reset(b)
	for _ = 1, 60 do step(b, 0.1) end
	eq(#X.hits, 0, "P a reset in the wind-up: no heat")
	clear_world()
end

-- ---------------------------------------------------------------------------
-- C. The cover (the built template, the press's own test).
-- ---------------------------------------------------------------------------
do
	local saved = arg
	arg = {repo}
	local cover = dofile(repo .. "/tools/r892_due/cover.lua")
	arg = saved
	local k = cover.counts
	eq(k.all, 730, "C the hall's floor cells")
	eq(k.none, 66, "C hidden from both eyes")
	local behind = 0
	for i = 1, 4 do
		local p = cover.patches[i]
		check(p.n >= 10 and p.d >= 12 and p.d <= 15, "C a patch behind a column: " .. p.n .. " cells")
		behind = behind + p.n
	end
	eq(behind, 55, "C the four columns' cover")
	local rim = 0
	for _, p in ipairs(cover.patches) do
		if p.near <= 6 then rim = rim + p.n end
	end
	eq(rim, 8, "C under the arena's north rim, round his marker")
end

-- ---------------------------------------------------------------------------
-- U. The dues; H. the heat.
-- ---------------------------------------------------------------------------
eq(DUE.DUES_LINE, "Duewarden calls in what he is owed.", "U the line (plan §3)")
for _, name in ipairs(DUE.DUES_PLACES) do
	local p = assert(H.tpl.places[name], name)
	local c = cell_of(p.x, p.z)
	eq(p.y, c.h, "U " .. name .. " on the floor")
	check(p.x > H.ENVELOPE.x0 and p.x < H.ENVELOPE.x1 and p.z > H.ENVELOPE.z0 and p.z < H.ENVELOPE.z1,
		"U " .. name .. " in his hall")
	for dy = 0, 6 do eq(H.map.name(p.x, p.y + dy, p.z), "air", "U " .. name .. " in open air " .. dy) end
end
local function heat_state(b)
	return b.base_texture and b.base_texture[1], b.damage
end
do
	local b = new_boss(feet_at(64, 23))
	local tank = new_player("tank", feet_at(64, 30))
	X.fight = {tank}
	b.attack = tank
	step(b, 0.1)
	local tex, dmg = heat_state(b)
	eq(tex, BODY.heat_textures[1], "H at rest: one slit")
	eq(dmg, BASE_DAMAGE, "H at rest: today's damage")
	-- 70 %.
	b.health = math.floor(0.69 * b.hp_max)
	local adds_before = #X.adds
	for _ = 1, 25 do step(b, 0.1) end
	eq(warnings[#warnings].text, DUE.DUES_LINE, "U at 70 % the line")
	eq(#X.adds - adds_before, 2, "U two Ember Wisps")
	eq(X.adds[1].mob .. " " .. X.adds[1].place .. " " .. X.adds[1].tier, "grug_mobs:ember_wisp dues_west normal",
		"U the first at the west place, normal")
	eq(X.adds[2].place, "dues_east", "U the second at the east place")
	step(b, 0.1)
	tex, dmg = heat_state(b)
	eq(tex, BODY.heat_textures[3], "H two adds: three slits")
	near(dmg, BASE_DAMAGE * 1.4, 1e-9, "H two adds: 40 % more")
	-- The die strike reads that damage (telegraph.lua: self.damage x 3).
	X.adds[1].alive = false
	step(b, 0.1)
	tex, dmg = heat_state(b)
	eq(tex, BODY.heat_textures[2], "H one add: two slits")
	near(dmg, BASE_DAMAGE * 1.2, 1e-9, "H one add: 20 % more")
	-- A reload: the heat's count is gone with the temp, the saved texture heated, the
	-- damage the level's again (levels.lua reassert_max); recounted at once. (The kit's
	-- own state goes too, and its `clear` with the adds: tools/r892_kit.)
	b.temp.grug_due_heat, b.damage = nil, BASE_DAMAGE
	step(b, 0.1)
	tex, dmg = heat_state(b)
	eq(tex, BODY.heat_textures[2], "H after a reload: counted again")
	near(dmg, BASE_DAMAGE * 1.2, 1e-9, "H after a reload: the heat again")
	-- 40 %: one is free.
	b.health = math.floor(0.39 * b.hp_max)
	local w = #warnings
	for _ = 1, 25 do step(b, 0.1) end
	eq(#warnings - w, 1, "U at 40 % the line")
	eq(X.adds[#X.adds].place, "dues_west", "U only what is free: one more, at the west place")
	eq(grug_mobs.expedition_add_count(b), 2, "U two alive")
	-- A reset: the Expedition's clear once, the look and the damage back to rest.
	local clears = X.clears
	textures = {}
	grug_mobs.leash_reset(b)
	eq(X.clears - clears, 1, "H a reset clears the attempt once")
	eq(textures[#textures], BODY.heat_textures[1], "H the look at rest at once")
	step(b, 0.1)
	tex, dmg = heat_state(b)
	eq(tex, BODY.heat_textures[1], "H after the reset: rest")
	eq(dmg, BASE_DAMAGE, "H after the reset: today's damage")
	-- A new attempt from full health; both thresholds at once, two alive: no call.
	b.health = b.hp_max
	step(b, 0.1)
	X.adds = {{alive = true}, {alive = true}}
	b.health = math.floor(0.3 * b.hp_max)
	w = #warnings
	local n = #X.adds
	for _ = 1, 40 do step(b, 0.1) end
	eq(#warnings - w, 0, "U two alive: neither call speaks")
	eq(#X.adds, n, "U two alive: nobody more")
	-- Both at once with none alive: 70 % fills two, 40 % finds nothing free.
	grug_mobs.leash_reset(b)
	b.health = b.hp_max
	step(b, 0.1)
	X.adds = {}
	b.health = math.floor(0.3 * b.hp_max)
	w = #warnings
	for _ = 1, 60 do step(b, 0.1) end
	eq(#warnings - w, 1, "U both at once: the first calls, the second has nothing free")
	eq(#X.adds, 2, "U two")
	-- His death: the attempt's clear (the adds, the brands), the look at rest.
	clears = X.clears
	grug_mobs.settle_mob_death(b)
	eq(X.clears - clears, 1, "H his death clears the attempt once")
	eq(grug_mobs.kit_running(b), nil, "H no skill on the dying body")
	b.state, b.health = "die", 0
	local r = calls.reset
	for _ = 1, 20 do step(b, 0.1) end
	eq(calls.reset, r, "H the dying body starts no reset")
	eq(X.clears - clears, 1, "H and no second clear")
	clear_world()
end

-- ---------------------------------------------------------------------------
-- N. Ruling 1 (plan §2.1, §3 "Damage"): an ungeared Priest (0.8 of the neutral pool,
-- combat_stats.md §2) at full health survives any one skill; the die strike is the
-- elite's x3 hit, heated by two adds (numbers: the report, tools/r72_mint/balance.py).
-- ---------------------------------------------------------------------------
do
	local PRIEST = 0.8
	check(DUE.PRESS_SHARE < PRIEST, "N the press alone")
	check(DUE.BRAND_SHARE < PRIEST, "N a second on a brand")
	check(DUE.PRESS_SHARE + DUE.BRAND_SHARE < PRIEST, "N the press and a brand's tick together")
	-- The elite's hit at 60 and 69 (balance.py's levels.lua curve), x3, x1.4.
	local combat = read("mods/CORE/grug_core/combat.lua")
	local pool_src = combat:match("function grug_core%.base_pool%(level%).-\nend")
	local env = {grug_core = {}, math = math, tonumber = tonumber}
	setfenv(assert(loadstring(pool_src)), env)()
	for level, hit in pairs({[60] = 268, [69] = 328}) do
		local pool = env.grug_core.base_pool(level)
		local strike = 3 * hit * (1 + 2 * DUE.HEAT)
		check(strike < PRIEST * pool, ("N the heated die strike at %d: %d of a Priest's %d"):format(level,
			strike, PRIEST * pool))
		print(("ruling 1 at %d: pool %d, Priest %d; press %d, brand tick %d, die strike %d (heated %d)"):format(
			level, pool, PRIEST * pool, DUE.PRESS_SHARE * pool, DUE.BRAND_SHARE * pool, 3 * hit, strike))
	end
end

print(("R892 DUE PORTABLE PASS checks=%d"):format(checks))
