-- Round 89.2 lane KIT portable test (LuaJIT): the boss kit (round89.2-plan.md
-- §3 "One skill at a time", "The warning line", Flintback's roll; §4 KIT).
-- Loads the REAL code on a small fake engine (a node grid, a clock, players):
-- grug_mobs/boss_kit.lua and telegraph.lua, mobs/grug_obstacle.lua and
-- mobs/grug_nav.lua (the navigation's cell test), grug_mobs/boss_floor.lua (a
-- real floor), grug_core/hud_layout.lua and feed.lua (the warning line),
-- grug_sounds/init.lua, the particle helper and catalogue (through
-- tools/r40_pm/helper_stub.lua), and mobs/api.lua's set_animation cut out.
-- The kit drives test bosses of its own: no game boss uses it yet. Checks:
--   O  order and spacing: one use at a time, the declared first times and
--      intervals counted from a use's start, a due skill waits for the
--      running one and the gap, two health thresholds that fall due together
--      run one after another, at step times 0.05 s and 0.5 s;
--   H  the hold: no AI step (do_custom false) during a wind-up and a held
--      run, the boss's own do_custom still runs, a skill with hold = false
--      fights after its wind-up, the next swing an interval later;
--   E  the ends: a reset, an evade, a death, the object's removal, an empty
--      fight and the target's leaving, in the wind-up and in the run: the
--      undo exactly once with its reason, the clip stopped, the attempt's
--      clear once (not for an empty fight or a target), the clocks anew;
--   W  the elite wind-up under the kit: off never winds up; kept, it starts
--      after 4 s of melee as today, waits while a skill runs or is due, a
--      skill waits while it winds up, its clip plays and stops, the hook gets
--      the point at his reach in front of him, a reset ends it;
--   C  clips: while a kit clip plays no stand, walk, run, punch, shoot or
--      injured write reaches the body, the death clip does; after it, stand;
--   L  the charge's line: flat into a wall, across single steps up and down,
--      a two-node step, a drop of two, lava, the room's edge, the boss floor,
--      a pillar the body's edge would clip and one it clears, a wall right in
--      front (length zero); the whole body's columns stay clear of the stop;
--   T  the travel: along the line only, at its speed, never off the room or
--      the floor, each passed player hit and pushed aside once (none beside
--      it), the same at 0.05 s and 0.5 s steps; a Taunt does not move the
--      line; then dazed (held, no turning) for its time; a zero line dazes at
--      once; the line on the floor during the curl within the budget, none at
--      grug_particle_scale 0;
--   S  the warning line: its own element below the flash line, one per
--      player, the sound once to each player per line even 0.5 s apart, a
--      newer line replaces the older and the older's timer leaves it.
-- Usage (repo root): luajit tools/r892_kit/portable_test.lua [REPO]
-- Prints "R892 KIT PORTABLE PASS checks=<n>" or raises.
local repo = arg and arg[1] or "."
local checks = 0
local function check(ok, label)
	checks = checks + 1
	if not ok then error("FAIL " .. label, 2) end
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
local function cut(text, from, to, label)
	local a = text:find(from, 1, true)
	check(a ~= nil, label .. ": start anchor")
	local b, e = text:find(to, a, true)
	check(b ~= nil, label .. ": end anchor")
	return text:sub(a, e)
end
local function load_in(source, env, label)
	local chunk = assert(loadstring(source, "=" .. label))
	setfenv(chunk, setmetatable(env, {__index = _G}))
	return chunk()
end

-- ---------------------------------------------------------------------------
-- The fake engine: a node grid (unset: air above y 0, stone at and below), a
-- clock with a core.after queue, players.
-- ---------------------------------------------------------------------------
local us = 1000000
local afters = {}
local function advance(seconds)
	us = us + math.floor(seconds * 1e6 + 0.5)
	local now = us / 1e6
	local keep = {}
	for _, a in ipairs(afters) do
		if a.at <= now + 1e-9 then a.fn(unpack(a.args)) else keep[#keep + 1] = a end
	end
	afters = keep
end
local world = {}
local function wkey(x, y, z) return x .. "," .. y .. "," .. z end
local function fill(x1, y1, z1, x2, y2, z2, name)
	for x = math.min(x1, x2), math.max(x1, x2) do
		for y = math.min(y1, y2), math.max(y1, y2) do
			for z = math.min(z1, z2), math.max(z1, z2) do world[wkey(x, y, z)] = name end
		end
	end
end
local function name_at(x, y, z)
	local n = world[wkey(x, y, z)]
	if n then return n end
	return y <= 0 and "stone" or "air"
end
local function round(v) return math.floor(v + 0.5) end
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
local NODES = {
	air = {name = "air", walkable = false},
	stone = {name = "stone", walkable = true},
	brand = {name = "brand", walkable = false}, -- a floor brand: not air, not walkable
	lava = {name = "lava", walkable = false, liquidtype = "source", damage_per_second = 8,
		groups = {lava = 3, liquid = 2}},
}
local players = {}
local callbacks = {join = {}, leave = {}}
local particles_sent = {}
local sounds = {}
core = {
	registered_nodes = NODES,
	registered_entities = {},
	get_us_time = function() return us end,
	is_player = function(obj)
		return type(obj) == "table" and obj.is_player ~= nil and obj:is_player()
	end,
	get_player_by_name = function(name) return players[name] end,
	get_connected_players = function()
		local out = {}
		for _, p in pairs(players) do out[#out + 1] = p end
		return out
	end,
	get_node_or_nil = function(pos)
		return {name = name_at(round(pos.x), round(pos.y), round(pos.z))}
	end,
	line_of_sight = function() return true end,
	yaw_to_dir = function(yaw) return vec(-math.sin(yaw), 0, math.cos(yaw)) end,
	dir_to_yaw = function(dir) return -math.atan2(dir.x, dir.z) end,
	get_player_window_information = function() return nil end,
	load_area = function() end,
	log = function() end,
	after = function(t, fn, ...)
		afters[#afters + 1] = {at = us / 1e6 + t, fn = fn, args = {...}}
	end,
	sound_play = function(name, params) sounds[#sounds + 1] = {name = name, params = params} return 1 end,
	sound_fade = function() end,
	add_particle = function(def) particles_sent[#particles_sent + 1] = def end,
	add_particlespawner = function(def) particles_sent[#particles_sent + 1] = def end,
	register_on_joinplayer = function(fn) callbacks.join[#callbacks.join + 1] = fn end,
	register_on_leaveplayer = function(fn) callbacks.leave[#callbacks.leave + 1] = fn end,
	settings = {get = function() return nil end, get_bool = function() return nil end},
}
setmetatable(core, {__index = function(_, k)
	if type(k) == "string" and k:match("^register_") then return function() end end
	return nil
end})

local function new_player(name, pos)
	local p = {name = name, pos = pos, hp = 20, huds = {}, pushes = {}}
	function p:is_player() return true end
	function p:get_player_name() return self.name end
	function p:get_pos() return self.pos and vec(self.pos.x, self.pos.y, self.pos.z) end
	function p:get_hp() return self.hp end
	function p:get_look_horizontal() return 0 end
	function p:punch() self.punched = (self.punched or 0) + 1 end
	function p:hud_add(def)
		local id = #self.huds + 1
		self.huds[id] = {def = def, text = def.text, offset = def.offset}
		return id
	end
	function p:hud_change(id, field, value) self.huds[id][field] = value end
	players[name] = p
	for _, fn in ipairs(callbacks.join) do fn(p) end
	return p
end

-- ---------------------------------------------------------------------------
-- The real code.
-- ---------------------------------------------------------------------------
local O = dofile(repo .. "/mods/ENTITIES/mobs/grug_obstacle.lua")
local nav = dofile(repo .. "/mods/ENTITIES/mobs/grug_nav.lua")
nav.init({obstacle = O, max_jump = 4, max_drop = 6})
local deactivated = {}
mobs = {grug_nav = nav, mob_class = {on_deactivate = function(self) deactivated[#deactivated + 1] = self end}}

grug_core = {mono_time = function() return us / 1e6 end}
dofile(repo .. "/mods/CORE/grug_sounds/init.lua")
dofile(repo .. "/mods/CORE/grug_core/hud_layout.lua")
dofile(repo .. "/mods/CORE/grug_core/feed.lua")
grug_core.particles = dofile(repo .. "/tools/r40_pm/helper_stub.lua")(repo)
local pushes = {}
grug_core.push_player = function(player, from, speed, lift)
	pushes[#pushes + 1] = {player = player, from = from, speed = speed}
	player.pushes[#player.pushes + 1] = {from = from, speed = speed}
end

local calls = {reset = 0, death = 0, attacked = 0}
grug_mobs = {}
grug_mobs.tier_telegraphs = function(tier) return tier == "elite" end
grug_mobs.root = function(self) self.walk_velocity, self.run_velocity = 0, 0 end
grug_mobs.leash_reset = function(self) calls.reset = calls.reset + 1 end
grug_mobs.settle_mob_death = function(self) calls.death = calls.death + 1 return true end
grug_mobs.knockback_speed = function() return 7.5 end
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_floor.lua")
local F = grug_mobs.boss_floor
-- After boss_floor.lua (it defines its own); the 15 s rule's hook, counted.
grug_mobs.boss_attacked = function() calls.attacked = calls.attacked + 1 end
grug_mobs.boss_floor_of = function() return nil end
dofile(repo .. "/mods/ENTITIES/grug_mobs/telegraph.lua")
dofile(repo .. "/mods/ENTITIES/grug_mobs/boss_kit.lua")

-- mobs_redo's set_animation, cut out of api.lua (the clip patch inside).
local api = read("mods/ENTITIES/mobs/api.lua")
local anim_env = {random = math.random, core = core}
local mob_class = {}
anim_env.mob_class = mob_class
load_in(cut(api, "function mob_class:set_animation(anim, force)", "\nend\n", "set_animation"),
	anim_env, "set_animation")

-- ---------------------------------------------------------------------------
-- A test boss: an entity table with a fake object, stepped like the real
-- do_custom wrapper (telegraph_tick, then the definition's do_custom).
-- ---------------------------------------------------------------------------
local ANIM = {frame_blend = 0, stand_start = 0, stand_end = 10, walk_start = 11, walk_end = 20,
	run_start = 21, run_end = 30, punch_start = 31, punch_end = 40, shoot_start = 41,
	shoot_end = 50, injured_start = 51, injured_end = 55, die_start = 56, die_end = 60,
	speed_normal = 15}
local CBOX = {-0.9, -1, -0.9, 0.9, 1, 0.9}

local function new_boss(name, def, pos)
	local b = {name = name, temp = {}, health = 1000, hp_max = 1000, state = "attack",
		reach = 3, damage = 10, rotate = 0, punch_timer = 0.5, punch_interval = 1,
		_grug_tier = "elite", _grug_cbox = CBOX, animation = ANIM, def = def}
	setmetatable(b, {__index = mob_class})
	local o = {pos = vec(pos.x, pos.y, pos.z), yaw = 0, v = vec(0, 0, 0), anims = {}, moves = {}}
	function o:get_pos() return self.removed == nil and vec(self.pos.x, self.pos.y, self.pos.z) or nil end
	function o:set_pos(p) self.pos = vec(p.x, p.y, p.z) end
	function o:move_to(p) self.pos = vec(p.x, p.y, p.z) self.moves[#self.moves + 1] = vec(p.x, p.y, p.z) end
	function o:get_velocity() return vec(self.v.x, self.v.y, self.v.z) end
	function o:set_velocity(v) self.v = vec(v.x, v.y, v.z) end
	function o:get_yaw() return self.yaw end
	function o:set_yaw(y) self.yaw = y self.turns = (self.turns or 0) + 1 end
	function o:get_properties() return {collisionbox = CBOX} end
	function o:set_animation(range, speed) self.anims[#self.anims + 1] = {x = range.x, y = range.y, speed = speed} end
	b.object = o
	function b:update_tag() self.tags = (self.tags or 0) + 1 end
	return b
end

-- One server step; returns the do_custom result.
local function step(b, dt)
	advance(dt)
	if grug_mobs.tier_telegraphs(b._grug_tier) then grug_mobs.telegraph_tick(b, dt) end
	return b.def.do_custom(b, dt)
end

local fight = {}
local function fight_players() return fight end

-- A recorder skill: start/fire/step/undo times into `log`.
local function recorder(log, id, fields)
	local skill = {id = id}
	for k, v in pairs(fields) do skill[k] = v end
	skill.start = function(self, s)
		log[#log + 1] = {"start", id, us / 1e6}
		if fields.on_start then return fields.on_start(self, s) end
	end
	skill.fire = function(self, s) log[#log + 1] = {"fire", id, us / 1e6} end
	if fields.run then
		skill.step = function(self, s, dt)
			s.ran = (s.ran or 0) + dt
			if s.ran >= fields.run then
				log[#log + 1] = {"done", id, us / 1e6}
				return true
			end
		end
	end
	skill.undo = function(self, s, why) log[#log + 1] = {"undo", id, us / 1e6, why} end
	return skill
end

local function starts(log, id)
	local out = {}
	for _, e in ipairs(log) do
		if e[1] == "start" and (not id or e[2] == id) then out[#out + 1] = e[3] end
	end
	return out
end

-- ---------------------------------------------------------------------------
-- O, H: order, spacing and the hold.
-- ---------------------------------------------------------------------------
local hero = new_player("hero", vec(3, 1, 0))
local mage = new_player("mage", vec(-6, 1, 0))
fight = {hero, mage}

for _, dt in ipairs({0.05, 0.5}) do
	local log = {}
	local own_calls = 0
	local def = {do_custom = function() own_calls = own_calls + 1 return nil end}
	local name = "test:clock" .. dt
	grug_mobs.boss_kit(name, def, {players = fight_players, skills = {
		recorder(log, "c1", {at = 0.5, windup = 1}),
		recorder(log, "c2", {at = 0.5, windup = 1}),
		recorder(log, "a", {first = 6, every = 18, windup = 2}),
		recorder(log, "b", {first = 7, every = 25, windup = 2, run = 3}),
	}})
	local b = new_boss(name, def, vec(0, 1.5, 0))
	b._grug_tier = "normal"
	local t0 = us / 1e6
	local held, steps, swing_reset = 0, 0, true
	local overlap = false
	for _ = 1, math.floor(60 / dt + 0.5) do
		if us / 1e6 - t0 >= 40 and b.health > 500 then b.health = 400 end
		local before = grug_mobs.kit_running(b)
		b.punch_timer, b.timer = 0.7, 2.4
		local r = step(b, dt)
		steps = steps + 1
		if r == false then held = held + 1 end
		local now = grug_mobs.kit_running(b)
		if before and now and before ~= now then overlap = true end
		if before and not now and (b.punch_timer ~= 0 or b.timer ~= 0) then swing_reset = false end
	end
	eq(own_calls, steps, "H" .. dt .. " the boss's own do_custom runs every step, held or not")
	check(held > 0, "H" .. dt .. " the AI step is skipped while a use holds")
	check(swing_reset, "H" .. dt .. " the next swing and the next shot follow an interval after each use")
	check(not overlap, "O" .. dt .. " one use at a time")
	local sa, sb = starts(log, "a"), starts(log, "b")
	local tol = dt + 1e-6
	near(sa[1] - t0, 6, tol, "O" .. dt .. " a's first use after 6 s of fight")
	-- b fell due at 7 while a wound up (6..8): it waits for a's end and the gap.
	near(sb[1] - t0, 10, 2 * tol, "O" .. dt .. " b waits for a and the 2 s gap")
	near(sa[2] - sa[1], 18, 2 * tol, "O" .. dt .. " a's next use 18 s after its start")
	near(sb[2] - sb[1], 25, 2 * tol, "O" .. dt .. " b's next use 25 s after its start")
	-- At 40 s both thresholds fall due: c1 first, then c2 after its end and the gap.
	local c1, c2 = starts(log, "c1"), starts(log, "c2")
	eq(#c1, 1, "O" .. dt .. " c1 once per attempt")
	eq(#c2, 1, "O" .. dt .. " c2 once per attempt")
	check(c1[1] - t0 >= 40 - tol and c2[1] - c1[1] >= 3 - tol and c2[1] - c1[1] <= 3 + 2 * tol,
		"O" .. dt .. " two thresholds due together: c1, then c2 after its 1 s and the gap")
	-- Spacing: every start at least the gap after the previous use's end.
	local last_end, gap_ok = nil, true
	for _, e in ipairs(log) do
		if e[1] == "start" and last_end and e[3] - last_end < 2 - tol then gap_ok = false end
		if e[1] == "done" or (e[1] == "fire" and e[2] ~= "b") then last_end = e[3] end
	end
	check(gap_ok, "O" .. dt .. " each start at least 2 s after the previous end")
end

-- hold = false: he fights after the wind-up while the use runs.
do
	local log = {}
	local def = {}
	grug_mobs.boss_kit("test:nohold", def, {players = fight_players, skills = {
		recorder(log, "x", {first = 1, every = 30, windup = 1, run = 3, hold = false,
			clip = {x = 100, y = 110, speed = 10}}),
	}})
	local b = new_boss("test:nohold", def, vec(0, 1.5, 0))
	local results, running, clip = {}, {}, {}
	for i = 1, 60 do
		results[i] = step(b, 0.1)
		running[i], clip[i] = grug_mobs.kit_running(b), b.temp.grug_kit_clip
	end
	eq(results[15], false, "H x holds in its wind-up")
	check(clip[15] ~= nil, "H ...in its clip")
	check(results[25] ~= false and running[25] == "x",
		"H x with hold = false fights while it runs")
	eq(clip[25], nil, "H ...and its wind-up clip stopped at the wind-up's end")
end

-- ---------------------------------------------------------------------------
-- E: the ends of a use and of an attempt, in every phase.
-- ---------------------------------------------------------------------------
local function ends_scene(phase, how)
	local log, cleared = {}, {}
	local def = {}
	local name = "test:end:" .. phase .. ":" .. how
	grug_mobs.boss_kit(name, def, {players = fight_players,
		clear = function(_, why) cleared[#cleared + 1] = why end,
		skills = {recorder(log, "x", {first = 1, every = 30, windup = 2, run = 3, needs_target = true,
			clip = {x = 100, y = 110, speed = 10},
			on_start = function(_, s) s.target = "mage" end})}})
	local b = new_boss(name, def, vec(0, 1.5, 0))
	fight = {hero, mage}
	-- Into the phase: the wind-up from 1 to 3 s, the run from 3 to 6 s.
	local until_t = phase == "windup" and 2 or 4
	for _ = 1, until_t * 10 do step(b, 0.1) end
	check(grug_mobs.kit_running(b) == "x", "E " .. name .. ": x is running")
	check(b.temp.grug_kit_clip ~= nil, "E " .. name .. ": its clip plays")
	if how == "reset" then
		grug_mobs.leash_reset(b)
	elseif how == "evade" then
		b.temp.grug_evading = {started = 0}
		step(b, 0.1)
	elseif how == "death" then
		b.health, b.state = 0, "die"
		grug_mobs.settle_mob_death(b)
	elseif how == "gone" then
		mobs.mob_class.on_deactivate(b, false)
	elseif how == "idle" then
		fight = {}
		step(b, 0.1)
	elseif how == "target" then
		fight = {hero}
		step(b, 0.1)
	end
	local undos = {}
	for _, e in ipairs(log) do if e[1] == "undo" then undos[#undos + 1] = e[4] end end
	local want_undo = how
	if how == "target" and phase == "run" then want_undo = nil end -- only the wind-up needs it
	if want_undo then
		eq(#undos, 1, "E " .. name .. ": undo exactly once")
		eq(undos[1], how, "E " .. name .. ": undo's reason")
		eq(b.temp.grug_kit_clip, nil, "E " .. name .. ": the clip stopped")
		eq(grug_mobs.kit_running(b), nil, "E " .. name .. ": nothing runs")
	else
		eq(#undos, 0, "E " .. name .. ": a target leaving in the run cuts nothing")
	end
	-- More steps and the other ends never call it again.
	for _ = 1, 5 do step(b, 0.1) end
	grug_mobs.leash_reset(b)
	mobs.mob_class.on_deactivate(b, true)
	local again = 0
	for _, e in ipairs(log) do if e[1] == "undo" then again = again + 1 end end
	-- A target leaving in the run cut nothing: the later reset cuts the run.
	eq(again, (want_undo or how == "target") and 1 or 0, "E " .. name .. ": no second undo")
	local attempt_end = how == "reset" or how == "evade" or how == "death" or how == "gone"
	if attempt_end then
		eq(cleared[1], how, "E " .. name .. ": the attempt's clear with its reason")
	end
	check(#cleared <= 2, "E " .. name .. ": clear at most once per attempt")
	if how == "idle" or how == "target" then
		eq(cleared[1], "reset", "E " .. name .. ": an empty fight or a target clears nothing (the later reset does)")
	end
	fight = {hero, mage}
	return b, log
end
for _, phase in ipairs({"windup", "run"}) do
	for _, how in ipairs({"reset", "evade", "death", "gone", "idle", "target"}) do
		ends_scene(phase, how)
	end
end
-- After a reset the clocks start anew: the first use again 1 s into the fight.
do
	local log = {}
	local def = {}
	grug_mobs.boss_kit("test:anew", def, {players = fight_players, skills = {
		recorder(log, "x", {first = 1, every = 5, windup = 0.5})}})
	local b = new_boss("test:anew", def, vec(0, 1.5, 0))
	for _ = 1, 20 do step(b, 0.1) end
	grug_mobs.leash_reset(b)
	local t0 = us / 1e6
	for _ = 1, 20 do step(b, 0.1) end
	local s = starts(log, "x")
	eq(#s, 2, "E a new attempt uses x again")
	near(s[2] - t0, 1, 0.11, "E ...1 s into the new attempt")
	-- No fight, no clock: 10 s without players count nothing, so the next use
	-- (5 s after the last start, 2 s of fight gone) comes 4 s after they return.
	fight = {}
	for _ = 1, 100 do step(b, 0.1) end
	eq(#starts(log, "x"), 2, "E no use without players")
	fight = {hero, mage}
	local back = us / 1e6
	for _ = 1, 60 do step(b, 0.1) end
	s = starts(log, "x")
	near(s[3] - back, 4, 0.21, "E fight time stood still without players")
end

-- ---------------------------------------------------------------------------
-- W: the elite wind-up under the kit.
-- ---------------------------------------------------------------------------
do
	-- Off: 30 s of melee, never a wind-up.
	local def = {}
	grug_mobs.boss_kit("test:elite_off", def, {players = fight_players, elite = false})
	local b = new_boss("test:elite_off", def, vec(0, 1.5, 0))
	b.attack = hero
	local wound = false
	for _ = 1, 300 do
		step(b, 0.1)
		wound = wound or b.temp.grug_tg_left ~= nil
	end
	eq(wound, false, "W elite off: no wind-up in 30 s of melee")

	-- Kept with a clip and a hook, beside a skill.
	local log, landed = {}, {}
	def = {}
	local clip = {x = 200, y = 220, speed = 20, loop = false}
	grug_mobs.boss_kit("test:elite_kept", def, {players = fight_players,
		elite = {clip = clip, landed = function(_, at, dir) landed[#landed + 1] = {at = at, dir = dir} end},
		skills = {recorder(log, "x", {first = 5, every = 30, windup = 2})}})
	b = new_boss("test:elite_kept", def, vec(0, 1.5, 0))
	b.attack = hero
	b.object.yaw = 0 -- facing +z: core.yaw_to_dir(0) = (0, 0, 1)
	local first_tg, x_start
	local both = false
	for i = 1, 400 do
		step(b, 0.1)
		if b.temp.grug_tg_left and not first_tg then first_tg = i end
		if b.temp.grug_tg_left and b.temp.grug_kit and b.temp.grug_kit.run then both = true end
	end
	near(first_tg * 0.1, 4, 0.11, "W kept: the first wind-up after 4 s of melee, as today")
	check(not both, "W the elite wind-up and a skill never run together")
	x_start = starts(log, "x")[1]
	check(x_start ~= nil, "W x ran")
	-- x fell due at 5 while the wind-up (4..6) ran: it starts after its hit and the gap.
	check(#landed >= 2, "W the hook ran at each hit")
	local at = landed[1].at
	near(at.z, 3, 1e-6, "W the hook's point at his reach in front of him (z)")
	near(at.x, 0, 1e-6, "W ...(x)")
	near(at.y, 0.5, 1e-6, "W ...on his feet's height")
	check(b.object.anims[1] and b.object.anims[1].x == 200, "W its clip played at the wind-up's start")
	-- After the first hit (6 s) x waits for the gap, then runs (8 s); the next
	-- wind-up comes 10 s after the hit, unless something runs or is due then.
	local starts_tg = {}
	do
		-- A fresh boss to time it: record every wind-up start.
		def = {}
		grug_mobs.boss_kit("test:elite_time", def, {players = fight_players, elite = {},
			skills = {recorder({}, "x", {first = 5, every = 30, windup = 2})}})
		local c = new_boss("test:elite_time", def, vec(0, 1.5, 0))
		c.attack = hero
		local was
		for i = 1, 300 do
			step(c, 0.1)
			local now = c.temp.grug_tg_left ~= nil
			if now and not was then starts_tg[#starts_tg + 1] = i * 0.1 end
			was = now
		end
	end
	near(starts_tg[1], 4, 0.11, "W the first wind-up at 4 s")
	near(starts_tg[2], 16, 0.21, "W the next 10 s after the hit at 6 s")
	-- A reset during the elite wind-up ends it.
	local kept_def = {}
	grug_mobs.boss_kit("test:elite_reset", kept_def, {players = fight_players, elite = {clip = clip}})
	b = new_boss("test:elite_reset", kept_def, vec(0, 1.5, 0))
	b.attack = hero
	for _ = 1, 45 do step(b, 0.1) end
	check(b.temp.grug_tg_left ~= nil, "W the wind-up runs at 4.5 s")
	grug_mobs.leash_reset(b)
	eq(b.temp.grug_tg_left, nil, "W a reset ends the elite wind-up")
	eq(b.temp.grug_telegraph, nil, "W ...its nametag mark")
	eq(b.temp.grug_kit_clip, nil, "W ...and its clip")
end

-- ---------------------------------------------------------------------------
-- W2 (fix 1): the cone's sight test over a floor brand below y 0, with the
-- engine's rounding modelled: a half goes away from zero (util/numeric.h
-- floatToInt), and any node not air on the way blocks (environment.cpp
-- line_of_sight). A brand lies in the player's foot cell and in the boss's,
-- whose box starts at his feet. The kit boss's cone (1.1 over both ends)
-- hits; an ordinary elite's (1 over both ends, unchanged) does not.
-- ---------------------------------------------------------------------------
do
	local function engine_int(v)
		local r = v + (v > 0 and 0.5 or -0.5)
		-- C's truncation toward zero; + 0 turns a -0 into 0 for the grid's keys.
		return (r >= 0 and math.floor(r) or math.ceil(r)) + 0
	end
	local plain_sight = core.line_of_sight
	core.line_of_sight = function(a, b)
		local n = math.max(1, math.ceil(vector.distance(a, b) / 0.02))
		for i = 0, n do
			local t = i / n
			if name_at(engine_int(a.x + (b.x - a.x) * t), engine_int(a.y + (b.y - a.y) * t),
					engine_int(a.z + (b.z - a.z) * t)) ~= "air" then
				return false
			end
		end
		return true
	end
	world = {}
	fill(-6, -10, -6, 6, -5, 10, "air") -- a hall below y 0, its floor at y -11
	world[wkey(0, -10, 0)] = "brand" -- under the boss
	world[wkey(0, -10, 2)] = "brand" -- under the player
	check(not core.line_of_sight({x = 0, y = -9.5, z = 0}, {x = 0, y = -9.5, z = 2}),
		"W2 the model: feet + 1 below y 0 meets the brand in the foot cell")
	check(core.line_of_sight({x = 0, y = 1.5, z = 0}, {x = 0, y = 2, z = 3}),
		"W2 the model: open air above y 0 is clear")
	local victim = new_player("brandfoot", vec(0, -10.5, 2))
	fight = {victim}
	local BOX0 = {-0.9, 0, -0.9, 0.9, 2, 0.9}
	local def = {}
	grug_mobs.boss_kit("test:elite_brand", def, {players = fight_players, elite = {}})
	local b = new_boss("test:elite_brand", def, vec(0, -10.5, 0))
	b._grug_cbox, b.attack = BOX0, victim
	local wound
	for _ = 1, 62 do
		step(b, 0.1)
		wound = wound or b.temp.grug_tg_left ~= nil
	end
	check(wound, "W2 the kit boss winds up")
	eq(victim.punched, 1, "W2 the kit boss's cone hits the player standing on a brand")
	-- An ordinary elite (no kit) on the same floor keeps today's test.
	victim.punched = nil
	local plain = new_boss("test:plain_elite", {do_custom = function() end}, vec(0, -10.5, 0))
	plain._grug_cbox, plain.attack = BOX0, victim
	for _ = 1, 62 do grug_mobs.telegraph_tick(plain, 0.1) advance(0.1) end
	eq(victim.punched, nil, "W2 an elite without a kit is unchanged (1 over the feet)")
	players.brandfoot = nil
	fight = {hero, mage}
	core.line_of_sight = plain_sight
	world = {}
end

-- ---------------------------------------------------------------------------
-- C: clips.
-- ---------------------------------------------------------------------------
do
	local def = {}
	grug_mobs.boss_kit("test:clip", def, {players = fight_players})
	local b = new_boss("test:clip", def, vec(0, 1.5, 0))
	b:set_animation("walk")
	local n0 = #b.object.anims
	grug_mobs.kit_clip(b, {x = 300, y = 320, speed = 12, loop = false})
	local n1 = #b.object.anims
	eq(n1, n0 + 1, "C the kit clip is written")
	for _, anim in ipairs({"stand", "walk", "run", "punch", "shoot", "injured"}) do
		b:set_animation(anim)
		b:set_animation(anim, true)
	end
	eq(#b.object.anims, n1, "C no stand, walk, run, punch, shoot or injured write while it plays")
	grug_mobs.kit_clip(b, nil)
	eq(b.object.anims[#b.object.anims].x, ANIM.stand_start, "C after it, stand")
	grug_mobs.kit_clip(b, {x = 300, y = 320, speed = 12})
	b:set_animation("die")
	eq(b.object.anims[#b.object.anims].x, ANIM.die_start, "C the death clip passes")
	check(api:find("GRUG PATCH (Round 89.2 KIT)", 1, true) ~= nil, "C the patch is marked")
end

-- ---------------------------------------------------------------------------
-- L: the charge's line.
-- ---------------------------------------------------------------------------
local cell_body = {wades = false}
local function cell(x, y, z) return nav.cell(cell_body, x, y, z) end
local SPEC = {width = 1.8, height = 2, max = 40}
local function line_from(x, z, tx, tz, spec, room, cells)
	return grug_mobs.kit_find_line({x = x, y = 0.5, z = z}, {x = tx, y = 0.5, z = tz},
		spec or SPEC, cell, room, cells)
end
-- Every column the body covers at distance d along `line` (r = width / 2).
local function covered(line, d, r)
	local cx, cz = line.start.x + line.dir.x * d, line.start.z + line.dir.z * d
	local out = {}
	for x = math.floor(cx - r + 0.5), math.floor(cx + r + 0.5) do
		for z = math.floor(cz - r + 0.5), math.floor(cz + r + 0.5) do
			local ex = math.max(0, math.abs(cx - x) - 0.5)
			local ez = math.max(0, math.abs(cz - z) - 0.5)
			if ex * ex + ez * ez < r * r then out[#out + 1] = {x, z} end
		end
	end
	return out
end
local function clear_of(line, x0, x1, z0, z1, label)
	for d = 0, line.length + 1e-9, 0.05 do
		for _, c in ipairs(covered(line, d, 0.9)) do
			if c[1] >= x0 and c[1] <= x1 and c[2] >= z0 and c[2] <= z1 then
				check(false, label .. " at " .. d)
				return
			end
		end
	end
	check(true, label)
end

-- Flat into a wall at x = 10 (two high): the body stops with its edge before x 9.5.
world = {}
fill(10, 1, -5, 10, 3, 5, "stone")
local line = line_from(0, 0, 20, 0)
eq(line.stop, "wall", "L1 flat into a wall")
check(line.length > 7.5 and line.length <= 8.6, "L1 ...stops right before it (" .. line.length .. ")")
clear_of(line, 10, 10, -5, 5, "L1 no column of the body in the wall")

-- Single steps: up at x = 5 (a block to x 9), down again at x 10, a wall at 16.
world = {}
fill(5, 1, -5, 9, 1, 5, "stone")
fill(16, 1, -5, 16, 4, 5, "stone")
line = line_from(0, 0, 30, 0)
eq(line.stop, "wall", "L2 across a step up and a step down, into the wall")
check(line.length > 13.5, "L2 ...the whole way (" .. line.length .. ")")
local up_seen, down_seen = false, false
for i = 1, line.n do
	if line.levels[i] == 2 then up_seen = true end
	if up_seen and line.levels[i] == 1 then down_seen = true end
end
check(up_seen and down_seen, "L2 the line rides up the step and down again")

-- A two-node step: a wall.
world = {}
fill(5, 1, -5, 9, 2, 5, "stone")
line = line_from(0, 0, 30, 0)
eq(line.stop, "wall", "L3 a two-node step stops him")
clear_of(line, 5, 9, -5, 5, "L3 ...before it")

-- A drop of two: a pit from x 6 to 12, floor at y -2.
world = {}
fill(6, -1, -5, 12, 0, 5, "air")
line = line_from(0, 0, 30, 0)
eq(line.stop, "drop", "L4 a drop of two stops him")
clear_of(line, 6, 12, -5, 5, "L4 ...before its edge")
-- A drop of one is a step down: the pit one deep.
world = {}
fill(6, 0, -5, 30, 0, 5, "air")
line = line_from(0, 0, 14, 0, {width = 1.8, height = 2, max = 14})
eq(line.stop, "max", "L4 a single step down is no stop")

-- Lava: a strip at x 7 in the floor.
world = {}
fill(7, 0, -5, 7, 0, 5, "lava")
line = line_from(0, 0, 30, 0)
eq(line.stop, "hazard", "L5 lava stops him")
clear_of(line, 7, 7, -5, 5, "L5 no column of the body touches the lava")

-- The room's edge: x up to 8.
world = {}
local room = {x0 = -10, x1 = 8, y0 = -5, y1 = 10, z0 = -10, z1 = 10}
line = line_from(0, 0, 30, 0, nil, room)
eq(line.stop, "room", "L6 the room's edge stops him")
clear_of(line, 9, 99, -99, 99, "L6 no column of the body outside the room")

-- The boss floor: a real fill from the seat, a gap in it (a fence the floor
-- fill keeps out: two high stone posts at x 6, but a hole through for the
-- line's test). Here simpler: the floor fill bounded at x 7.
world = {}
local fillst = F.new({x = 0, y = 0.5, z = 0}, nav.body({_grug_cbox = {-0.6, 0, -0.6, 0.6, 1.9, 0.6},
	initial_properties = {stepheight = 1.1}}), {x0 = -8, x1 = 7, z0 = -8, z1 = 8, y0 = -3, y1 = 6})
while not F.step(fillst, 400) do end
line = line_from(0, 0, 30, 0, nil, nil, fillst.cells)
eq(line.stop, "floor", "L7 the end of his floor stops him")
local fx = line.start.x + line.dir.x * line.length
check(fx <= 7.5, "L7 ...his middle stays on it (" .. fx .. ")")

-- A pillar the body's edge would clip (0.8 beside the line) and one it clears (1.6).
world = {}
fill(6, 1, 1, 6, 3, 1, "stone") -- the column z 1 spans 0.5..1.5: 0.5 from the line
line = line_from(0, 0, 30, 0)
eq(line.stop, "wall", "L8 a pillar the body's edge would clip stops him")
clear_of(line, 6, 6, 1, 1, "L8 ...before the pillar")
world = {}
fill(6, 1, 2, 6, 3, 2, "stone") -- z 2 spans 1.5..2.5: clear of a 0.9 half width
line = line_from(0, 0, 12, 0, {width = 1.8, height = 2, max = 12})
eq(line.stop, "max", "L8 a pillar beside the body's width is passed")

-- A wall right in front: length zero.
world = {}
fill(1, 1, -5, 1, 3, 5, "stone")
line = line_from(0, 0, 20, 0)
eq(line.length, 0, "L9 a wall right in front: a line of zero length")

-- ---------------------------------------------------------------------------
-- T: the travel, the hits, the daze, the shown line.
-- ---------------------------------------------------------------------------
local function charge_scene(dt, scale_zero, miss)
	world = {}
	fill(5, 1, -5, 9, 1, 5, "stone") -- a single step up and down again
	fill(18, 1, -6, 18, 4, 6, "stone") -- the wall at x 18
	local room = {x0 = -10, x1 = 30, y0 = -5, y1 = 10, z0 = -10, z1 = 10}
	local far = new_player("far", vec(25, 1, 0))
	local mid = new_player("mid", vec(3, 0.5, miss and 4 or 0)) -- on the line
	local side = new_player("side", vec(12, 1.5, miss and 4 or 1.0)) -- 1.0 beside it: in the body's reach
	local attacked0 = calls.attacked
	local clear = new_player("clear", vec(12, 1.5, 2.2)) -- 2.2 beside it: missed
	fight = {far, mid, side, clear}
	pushes = {}
	particles_sent = {}
	local hits = {}
	local warned = {}
	local def = {}
	local name = "test:charge" .. dt .. (scale_zero and "z" or "")
	local clips = {curl = {x = 400, y = 410, speed = 10, loop = false},
		roll = {x = 411, y = 420, speed = 20}, dazed = {x = 421, y = 430, speed = 10}}
	grug_mobs.boss_kit(name, def, {players = fight_players, skills = {
		grug_mobs.kit_charge({id = "roll", first = 1, every = 60, windup = 2, speed = 10, daze = 1.5,
			width = 1.8, height = 2, room = function() return room end, clips = clips,
			hit = function(_, player) hits[#hits + 1] = player:get_player_name() end,
			start = function(self, s) warned[#warned + 1] = s.target end}),
	}})
	local b = new_boss(name, def, vec(0, 1.5, 0))
	b.attack = mid
	local phase_log, moves_before = {}, 0
	local line_at_start
	local yaw_at_roll
	local t = 0
	local held_all = true
	while t < 12 do
		local r = step(b, dt)
		t = t + dt
		local K = b.temp.grug_kit
		local run = K and K.run
		if run then
			if r ~= false then held_all = false end
			line_at_start = line_at_start or run.s.line
			if run.s.travelled and run.s.travelled > 0 and not run.s.dazed then
				-- A Taunt during the travel: a new target, the line stays.
				b.attack = far
				yaw_at_roll = yaw_at_roll or b.object.yaw
			end
			if run.s.dazed then
				phase_log.dazed = phase_log.dazed or t
				check(b.object.yaw == yaw_at_roll, "T" .. dt .. " no turning while dazed")
			end
		elseif phase_log.dazed and not phase_log.over then
			phase_log.over = t
		end
	end
	check(held_all, "T" .. dt .. " held through curl, travel and daze")
	eq(warned[1], "far", "T" .. dt .. " the curl faces the farthest player of the fight")
	local L = line_at_start
	eq(L.stop, "wall", "T" .. dt .. " the line ends at the wall")
	-- Along the line only, never outside the room, on the line's floor.
	for _, p in ipairs(b.object.moves) do
		local off = math.abs(p.z - 0)
		check(off < 1e-6, "T" .. dt .. " every travel point lies on the line")
		check(p.x >= room.x0 and p.x <= room.x1, "T" .. dt .. " ...inside the room")
		check(p.x <= L.start.x + L.length + 1e-6, "T" .. dt .. " ...never past its end")
	end
	local last = b.object.moves[#b.object.moves]
	near(last.x, L.start.x + L.length, 1e-6, "T" .. dt .. " he ends at the line's end")
	near(last.y + CBOX[2], L.levels[L.n] - 0.5, 1e-6, "T" .. dt .. " ...on its floor")
	-- Speed: the travel takes length / 10 s.
	local travel_steps = #b.object.moves
	near(travel_steps * dt, L.length / 10, dt + 1e-6, "T" .. dt .. " the travel at 10 nodes a second")
	-- The hits: mid and side once, clear and far never.
	table.sort(hits)
	-- Fix 3: each hit, and the travel's end hit or not, is his attack (15 s rule).
	eq(calls.attacked - attacked0, #hits + 1, "T" .. dt .. " the hits and the travel's end are attacks")
	if miss then
		eq(#hits, 0, "T a missed charge hits nobody")
		eq(calls.attacked - attacked0, 1, "T ...and still counts as his attack")
		for _, p in ipairs({far, mid, side, clear}) do players[p.name] = nil end
		return b
	end
	eq(table.concat(hits, ","), "mid,side", "T" .. dt .. " each passed player hit once, none beside")
	eq(#pushes, 2, "T" .. dt .. " each passed player pushed once")
	for _, push in ipairs(pushes) do
		near(push.from.z, 0, 0.11, "T" .. dt .. " the push comes from the line, sideways")
		eq(push.speed, 7.5, "T" .. dt .. " ...with the boss's own push")
	end
	-- The daze: 1.5 s, then the use is over.
	check(phase_log.dazed and phase_log.over and
		math.abs(phase_log.over - phase_log.dazed - 1.5) <= 2 * dt + 1e-6,
		"T" .. dt .. " dazed for 1.5 s")
	-- The shown line: during the curl only, two rails, within the budget.
	if scale_zero then
		eq(#particles_sent, 0, "T the line is not drawn at grug_particle_scale 0")
	else
		check(#particles_sent >= 20 and #particles_sent <= 300,
			"T" .. dt .. " the line on the floor: " .. #particles_sent .. " motes, in the hundreds")
		for _, pt in ipairs(particles_sent) do
			eq(pt.expirationtime, 2, "T" .. dt .. " each mote lives the curl")
		end
	end
	for _, p in ipairs({far, mid, side, clear}) do players[p.name] = nil end
	return b
end
charge_scene(0.05)
charge_scene(0.5)
charge_scene(0.1, false, true)
do
	local helper = grug_core.particles
	grug_core.particles = dofile(repo .. "/tools/r40_pm/helper_stub.lua")(repo, "0")
	charge_scene(0.1, true)
	grug_core.particles = helper
end

-- A zero line: no curl, no travel, dazed at once.
do
	world = {}
	fill(1, 1, -5, 1, 3, 5, "stone")
	local wall_hero = new_player("wall", vec(10, 1, 0))
	fight = {wall_hero}
	local def = {}
	grug_mobs.boss_kit("test:zero", def, {players = fight_players, skills = {
		grug_mobs.kit_charge({id = "roll", first = 1, every = 60, clips = {dazed = {x = 500, y = 510}}})}})
	local b = new_boss("test:zero", def, vec(0, 1.5, 0))
	local dazed_at, over_at
	for i = 1, 60 do
		step(b, 0.1)
		local run = b.temp.grug_kit and b.temp.grug_kit.run
		if run and run.s.dazed and not dazed_at then dazed_at = i * 0.1 end
		if dazed_at and not run and not over_at then over_at = i * 0.1 end
	end
	near(dazed_at, 1, 0.11, "T a zero line dazes at once")
	eq(#b.object.moves, 0, "T ...with no travel")
	near(over_at - dazed_at, 1.5, 0.21, "T ...for 1.5 s")
	eq(b.object.anims[#b.object.anims - 1].x, 500, "T ...in the dazed clip")
	players.wall = nil
end

-- ---------------------------------------------------------------------------
-- S: the warning line.
-- ---------------------------------------------------------------------------
do
	local layout = grug_core.hud_layout
	-- Below the flash line, clear of it, at scalings 1 and 2.
	for _, s in ipairs({{1, 1}, {1, 2}, {2, 1}}) do
		local window = {real_hud_scaling = s[1], real_gui_scaling = s[2]}
		local off = layout.warning_offset(window)
		local flash_half = math.ceil(layout.FEED_LINE * s[2] / s[1]) / 2
		local half = math.ceil(layout.FEED_LINE * layout.WARNING_SIZE * s[2] / s[1]) / 2
		check(off.y - half >= flash_half + layout.WARNING_GAP - 1e-9,
			"S the warning line clears the flash line at hud " .. s[1] .. ", gui " .. s[2])
	end
	eq(layout.anchors.warning.position.y, layout.anchors.flash.position.y,
		"S anchored on the flash line's height, offset below it")
	check(layout.anchors.warning.position.y > layout.anchors.banner.position.y,
		"S below the level-up banner")
	local a, b = new_player("ann", vec(0, 1, 0)), new_player("bob", vec(1, 1, 0))
	sounds = {}
	eq(grug_core.warning_line({a, b, a}, "The dome groans above Flintback."), 2,
		"S two players, each once")
	local function warning_hud(p)
		for _, h in ipairs(p.huds) do
			if h.def.position and h.def.position.y == layout.anchors.warning.position.y
					and h.def.offset and h.def.offset.y == layout.warning_offset(nil).y then
				return h
			end
		end
	end
	local ha = warning_hud(a)
	check(ha ~= nil and ha.text == "The dome groans above Flintback.", "S the line on ann's screen")
	check(ha.def.size.x == layout.WARNING_SIZE and ha.def.style == 1, "S ...large and bold")
	local flash_like = 0
	for _, h in ipairs(a.huds) do if h == ha then flash_like = flash_like + 1 end end
	eq(flash_like, 1, "S its own element")
	eq(#sounds, 2, "S the sound once to each")
	for _, snd in ipairs(sounds) do
		eq(snd.name, "grug_sounds_telegraph", "S the shipped wind-up sound")
		check(snd.params.to_player == "ann" or snd.params.to_player == "bob", "S ...to the player alone")
	end
	advance(0.5)
	grug_core.warning_line({a, b}, "Flintback curls up and turns toward ann.")
	eq(#sounds, 4, "S a second line 0.5 s later sounds again to each")
	eq(warning_hud(a).text, "Flintback curls up and turns toward ann.", "S the newer line replaces the older")
	local count = #a.huds
	advance(2.6) -- the first line's 3 s are over: its timer leaves the second
	eq(warning_hud(a).text, "Flintback curls up and turns toward ann.", "S the older line's timer leaves the newer")
	advance(0.5)
	eq(warning_hud(a).text, "", "S the newer line goes after its 3 s")
	eq(#a.huds, count, "S no element added for the second line")
	eq(grug_core.warning_line({}, "x"), 0, "S nobody: nothing")
end

print("R892 KIT PORTABLE PASS checks=" .. checks)
