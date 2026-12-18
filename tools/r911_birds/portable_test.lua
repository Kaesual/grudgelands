-- Round 91.1 lane BIRDS portable test (LuaJIT): air fliers stay out of
-- liquids (round91.1-plan.md §3 "BIRDS", ruling 12).
--
--   luajit tools/r911_birds/portable_test.lua [REPO [UNCHANGED_FLIGHT_LUA]]
--
-- Loads the REAL grug_mobs/flight.lua and aggro.lua and mobs:spawn_abm_check
-- cut out of grug_mobs/init.lua on a fake engine: a node world, birds as
-- stand-ins moved by their velocity in 0.09 s steps, mobs_redo's quarter-
-- second `standing_in`/`standing_on` reads and, per state, what its own code
-- does to the vertical speed. Checks:
--   S  spawn: mobs:can_spawn (the spawn regions, the lake fish, the depth
--      pulse) and mobs:spawn_abm_check (the spawn ABM) refuse an air flier
--      (string and list form) with a body cell in water or lava or right
--      over water; land passes; a ground mob over water passes;
--   D  descent: no body in a liquid while wandering (mobs_redo's 1 Hz
--      correction down), in an attack inside reach and on the run (the kept
--      vertical speed), off a cliff over a lake (the column ahead), for a
--      list-form flier; a stun stops a descent. An attack out of reach is
--      not modelled: there mobs_redo's height tracking sets the vertical
--      speed every step and its own test that the node under the flier is
--      air halts it about a node over the surface;
--   R  the way out: from depths 1, 5 and 20 straight up at about 3 nodes a
--      second, out within depth / 3 + 1 s; under a roof of stone and with no
--      air within 32 nodes removed at once; still under after 10 s removed;
--      the flop hovers (on_flop);
--   T  the diving target: the head under water for 2 s gives the target up
--      for the next of the threat list, or resets the mob (leash reset:
--      healed, threat cleared, no target); a swimmer at the surface and a
--      dip under 2 s are kept; a list-form flier too; a boss and a pack keep
--      their rules;
--   B  a boss is untouched: no rise, no removal, no hover, no give-up;
--   N  node reads per bird and second (flight.lua's own, mobs_redo's reads
--      not counted) in free flight over land and over water, in an attack
--      over water and on the run; with UNCHANGED_FLIGHT_LUA (the file before
--      the lane) the same scenarios on it, printed side by side.
-- Prints "R911 BIRDS PORTABLE PASS checks=<n>" or the failures.
local repo = arg and arg[1] or "."
local before_path = arg and arg[2]
local checks, failures = 0, {}
local function check(ok, label)
	checks = checks + 1
	if not ok then failures[#failures + 1] = label end
	return ok
end
local function eq(actual, expected, label)
	return check(actual == expected, label .. " (got " .. tostring(actual) ..
		", expected " .. tostring(expected) .. ")")
end
local function read(path)
	local handle = assert(io.open(repo .. "/" .. path, "rb"), path)
	local text = handle:read("*a")
	handle:close()
	return text
end
local function noop() end
local floor = math.floor

-- ---------------------------------------------------------------------------
-- the fake engine and the node world
-- ---------------------------------------------------------------------------
local NODES = {
	air = {walkable = false, drawtype = "airlike", groups = {}},
	ignore = {walkable = false, drawtype = "airlike", groups = {}},
	["default:stone"] = {walkable = true, drawtype = "normal", groups = {cracky = 3}},
	["default:water_source"] = {walkable = false, drawtype = "liquid",
		liquidtype = "source", groups = {liquid = 3, water = 1}},
	["default:lava_source"] = {walkable = false, drawtype = "liquid",
		liquidtype = "source", groups = {liquid = 2, lava = 3}},
}
local scene -- function(x, y, z) -> node name
local reads = 0
local function node_name(x, y, z)
	return scene(floor(x + 0.5), floor(y + 0.5), floor(z + 0.5))
end
local log = {}
local mono = 0
rawset(_G, "core", {
	registered_nodes = NODES,
	registered_entities = {},
	get_node_or_nil = function(p)
		reads = reads + 1
		return {name = node_name(p.x, p.y, p.z)}
	end,
	log = function(_, text) log[#log + 1] = text end,
	pos_to_string = function(p) return "(" .. p.x .. "," .. p.y .. "," .. p.z .. ")" end,
	is_player = function(o) return type(o) == "table" and o.is_player_ref == true end,
	get_us_time = function() return mono * 1000000 end,
})
rawset(_G, "vector", {
	new = function(x, y, z) return {x = x, y = y, z = z} end,
	round = function(p) return {x = floor(p.x + 0.5), y = floor(p.y + 0.5), z = floor(p.z + 0.5)} end,
})
local native_can_spawn_calls = 0
rawset(_G, "mobs", {
	grug_obstacle = {mob_cbox = function(self) return self.collisionbox end},
	can_spawn = function(_, pos) native_can_spawn_calls = native_can_spawn_calls + 1; return pos end,
	remove = function(_, self) self.removed = true end,
})

-- Scenes. A lake: stone to y = 4, water y = 5..10 (surface 10.5), air above.
local SURFACE = 10.5
local function lake(_, y)
	if y <= 4 then return "default:stone" end
	if y <= 10 then return "default:water_source" end
	return "air"
end
-- Land: stone to y = 10 (top 10.5), air above.
local function land(_, y)
	return y <= 10 and "default:stone" or "air"
end
-- A cliff (x < 0, stone to y = 14) over the lake (x >= 0).
local function cliff(x, y, z)
	if x < 0 then return y <= 14 and "default:stone" or "air" end
	return lake(x, y, z)
end

-- ---------------------------------------------------------------------------
-- flight.lua (and aggro.lua for the give-up)
-- ---------------------------------------------------------------------------
local switch_log = {}
local core_stub = {
	mono_time = function() return mono end,
	player_body = function(player) return player.body end,
	disengage_target = function(self, player) switch_log[#switch_log + 1] = "disengage " .. player.name end,
	disengage_mob = noop,
	clear_threat = function(self)
		if self.temp then self.temp.grug_threat = nil end
		switch_log[#switch_log + 1] = "clear_threat"
	end,
	-- grug_core's forced switch, reduced to its outcome: the highest threat
	-- entry whose player is valid becomes the target.
	recheck_switch = function(self)
		if not (self.temp and self.temp.grug_switch_pending) then return end
		self.temp.grug_switch_pending = nil
		local best, best_amount
		for name, amount in pairs(self.temp.grug_threat or {}) do
			local p = self._test_players[name]
			if p and (not best_amount or amount > best_amount) then
				best, best_amount = p, amount
			end
		end
		if best then self:do_attack(best, true) end
	end,
}
local function load_flight(path)
	rawset(_G, "grug_mobs", {})
	rawset(_G, "grug_core", core_stub)
	mobs.can_spawn = function(_, pos) native_can_spawn_calls = native_can_spawn_calls + 1; return pos end
	dofile(path)
	return grug_mobs
end

local G = load_flight(repo .. "/mods/ENTITIES/grug_mobs/flight.lua")
G.give_up_stuck = function() return false end
dofile(repo .. "/mods/ENTITIES/grug_mobs/aggro.lua")

-- ---------------------------------------------------------------------------
-- stand-ins
-- ---------------------------------------------------------------------------
local CROW_BOX = {-0.3, 0, -0.3, 0.3, 0.6, 0.3}
local function new_bird(opts)
	local b = {
		name = opts.name or "grug_mobs:carrion_crow",
		fly = true, fly_in = opts.fly_in or "air",
		collisionbox = opts.box or CROW_BOX,
		state = opts.state or "walk", temp = {},
		walk_velocity = 1.5, run_velocity = 4.6,
		health = 5, hp_max = 20,
		_test_players = {},
	}
	local p = {x = opts.x or 0.3, y = opts.y, z = opts.z or 0.2}
	local v = {x = opts.vx or 0, y = opts.vy or 0, z = opts.vz or 0}
	b.object = {
		get_pos = function() return not b.removed and {x = p.x, y = p.y, z = p.z} or nil end,
		get_velocity = function() return not b.removed and {x = v.x, y = v.y, z = v.z} or nil end,
		set_velocity = function(_, nv) v = {x = nv.x, y = nv.y, z = nv.z} end,
	}
	b.p, b.v = function() return p end, function() return v end
	function b:stop_attack() self.attack = nil; self.state = "stand" end
	function b:do_attack(target) self.attack = target; self.state = "attack" end
	for k, val in pairs(opts.fields or {}) do b[k] = val end
	return b
end
local function get_nodes(b)
	local p = b.p()
	b.standing_in = node_name(p.x, p.y + b.collisionbox[2] + 0.25, p.z)
	b.standing_on = node_name(p.x, p.y + b.collisionbox[2] - 0.25, p.z)
end
local function in_liquid(name)
	local def = NODES[name]
	return (def.groups.liquid or 0) > 0
end
-- Runs `seconds` of steps: the tick (unless stunned), then `native(b, t)`
-- unless the tick ended the step, then the move. Returns the lowest feet
-- height over SURFACE and whether a body cell (feet + 0.01, feet + 0.5) was
-- ever in a liquid.
local DT = 0.09
local function run(b, seconds, native, tick, opts)
	opts = opts or {}
	tick = tick or G.flight_nudge_tick
	local node_t, t = 1, 0
	local lowest, wet = math.huge, false
	while t < seconds and not b.removed do
		node_t = node_t + DT
		if node_t >= 0.25 then node_t = 0; get_nodes(b) end
		local ended = false
		if not opts.stunned then
			ended = tick(b, DT) == true
		end
		if not ended and native and not b.removed then native(b, t) end
		if b.removed then break end
		local p, v = b.p(), b.v()
		local ny = p.y + v.y * DT
		-- the engine's collision, reduced: no move into a walkable node
		if NODES[node_name(p.x + v.x * DT, ny + b.collisionbox[2], p.z + v.z * DT)].walkable then
			b.object:set_velocity({x = 0, y = 0, z = 0})
		else
			p.x, p.y, p.z = p.x + v.x * DT, ny, p.z + v.z * DT
		end
		mono = mono + DT
		t = t + DT
		local feet = p.y + b.collisionbox[2]
		if feet - SURFACE < lowest then lowest = feet - SURFACE end
		if in_liquid(node_name(p.x, feet + 0.01, p.z)) or in_liquid(node_name(p.x, feet + 0.5, p.z)) then
			wet = true
		end
		if opts.each then opts.each(b, t) end
	end
	return lowest, wet, t
end

-- ---------------------------------------------------------------------------
-- S  spawn
-- ---------------------------------------------------------------------------
core.registered_entities["t:crow"] = {fly = true, fly_in = "air", base_colbox = CROW_BOX}
core.registered_entities["t:wisp"] = {fly = true, fly_in = {"air"}, base_colbox = {-0.2, 0.2, -0.2, 0.2, 1.9, 0.2}}
core.registered_entities["t:fox"] = {fly = false, base_colbox = {-0.4, 0, -0.4, 0.4, 0.8, 0.4}}
do
	-- land: stone to 10, the stand cell 11
	scene = land
	native_can_spawn_calls = 0
	check(mobs:can_spawn({x = 0, y = 11, z = 0}, "t:crow") ~= nil, "S can_spawn: a crow on land")
	eq(native_can_spawn_calls, 1, "S can_spawn: the native test asked on land")
	scene = lake
	check(mobs:can_spawn({x = 0, y = 11, z = 0}, "t:crow") == nil, "S can_spawn: a crow right over water")
	check(mobs:can_spawn({x = 0, y = 8, z = 0}, "t:crow") == nil, "S can_spawn: a crow in water")
	check(mobs:can_spawn({x = 0, y = 11, z = 0}, "t:wisp") == nil, "S can_spawn: a list-form flier over water")
	check(mobs:can_spawn({x = 0, y = 12, z = 0}, "t:crow") ~= nil, "S can_spawn: a crow a node over the surface")
	native_can_spawn_calls = 0
	check(mobs:can_spawn({x = 0, y = 11, z = 0}, "t:fox") ~= nil and native_can_spawn_calls == 1,
		"S can_spawn: a ground mob over water is the native test's")
	-- a tall list-form flier whose head cell is lava
	scene = function(_, y) if y <= 10 then return "default:stone" end
		if y == 12 then return "default:lava_source" end return "air" end
	check(mobs:can_spawn({x = 0, y = 11, z = 0}, "t:wisp") == nil, "S can_spawn: a body cell in lava")
	check(mobs:can_spawn({x = 0, y = 11, z = 0}, "t:crow") ~= nil, "S can_spawn: a short crow under the lava")

	-- mobs:spawn_abm_check, cut out of init.lua
	local init = read("mods/ENTITIES/grug_mobs/init.lua")
	local a = init:find("function mobs:spawn_abm_check(pos, node, name)", 1, true)
	local _, e = init:find("\nend\n", a or 1, true)
	check(a ~= nil and e ~= nil, "S spawn_abm_check found in init.lua")
	local env = setmetatable({spawn_allowed = function() return true end}, {__index = _G})
	G.claim_refuses_spawn = function() return false end
	G.spawn_room_refused = function() return false end
	local chunk = assert(loadstring(init:sub(a, e), "=spawn_abm_check"))
	setfenv(chunk, env)
	chunk()
	scene = land
	check(not mobs:spawn_abm_check({x = 0, y = 10, z = 0}, {name = "default:stone"}, "t:crow"),
		"S ABM: a crow over stone")
	scene = function(_, y) if y <= 4 then return "default:stone" end
		if y <= 12 then return "default:water_source" end return "air" end
	check(mobs:spawn_abm_check({x = 0, y = 4, z = 0}, {name = "default:stone"}, "t:crow") == true,
		"S ABM: a crow over a stone under water")
	check(not mobs:spawn_abm_check({x = 0, y = 4, z = 0}, {name = "default:stone"}, "t:fox"),
		"S ABM: a ground mob is not the flier test's")
	-- the rares' route points refuse liquid themselves (rares.lua route_pos)
	local rares = read("mods/ENTITIES/grug_mobs/rares.lua")
	check(rares:find('core.get_item_group(below.name, "liquid") ~= 0', 1, true) ~= nil,
		"S rares: a route point over a liquid is refused")
end

-- ---------------------------------------------------------------------------
-- D  no descent into a liquid
-- ---------------------------------------------------------------------------
-- mobs_redo's wander: once a second a correction toward a lower neighbour.
local function wander_native(b, t)
	if floor(t) ~= floor(t - DT) then
		b.object:set_velocity({x = 1.0, y = -0.7, z = 0.3})
	end
end
-- The same correction toward a random neighbour: down, level or up.
local function balanced_native(b, t)
	if floor(t) ~= floor(t - DT) then
		b.object:set_velocity({x = 1.0, y = ({-0.7, 0, 0.7})[floor(t) % 3 + 1], z = 0.3})
	end
end
-- In reach or on the run: set_velocity keeps the vertical speed.
local function keep_native(speed)
	return function(b)
		local v = b.v()
		b.object:set_velocity({x = speed, y = v.y, z = 0})
	end
end
do
	scene = lake
	local b = new_bird({y = SURFACE + 6, vy = -0.7})
	local lowest, wet = run(b, 30, wander_native)
	check(not wet and lowest >= 0, "D wander over the lake: dry (lowest " .. lowest .. ")")

	b = new_bird({y = SURFACE + 6, vy = -1.5, state = "attack"})
	lowest, wet = run(b, 15, keep_native(0))
	check(not wet and lowest >= 0, "D attack in reach: dry (lowest " .. lowest .. ")")
	check(lowest <= 1.2, "D attack in reach: it comes down to the margin (" .. lowest .. ")")

	b = new_bird({y = SURFACE + 6, vy = -2.5, state = "attack"})
	lowest, wet = run(b, 15, keep_native(0))
	check(not wet and lowest >= 0, "D attack at the speed cap 2.5: dry (lowest " .. lowest .. ")")

	b = new_bird({y = SURFACE + 5, vy = -1.5, state = "runaway"})
	lowest, wet = run(b, 15, keep_native(3.4))
	check(not wet and lowest >= 0, "D runaway: dry (lowest " .. lowest .. ")")

	scene = cliff
	b = new_bird({x = -6, y = 15.6, vy = -2, state = "attack"})
	lowest, wet = run(b, 6, keep_native(3.4))
	check(not wet and lowest >= 0, "D off a cliff over the lake: dry (lowest " .. lowest .. ")")

	scene = lake
	b = new_bird({y = SURFACE + 6, vy = -0.7, fly_in = {"air"}})
	lowest, wet = run(b, 30, wander_native)
	check(not wet and lowest >= 0, "D list form, wander: dry (lowest " .. lowest .. ")")
	b = new_bird({y = SURFACE + 6, vy = -1.5, fly_in = {"air"}, state = "attack"})
	lowest, wet = run(b, 15, keep_native(0))
	check(not wet and lowest >= 0, "D list form, attack: dry (lowest " .. lowest .. ")")

	-- the stun: grug_mobs.stun's line, then the stunned steps (no tick)
	b = new_bird({y = SURFACE + 3, vy = -2})
	eq(G.stun_vertical(b, -2), 0, "D a stun stops the descent")
	eq(G.stun_vertical(b, 1.5), 1.5, "D a stun keeps a climb")
	b.object:set_velocity({x = 0, y = G.stun_vertical(b, -2), z = 0})
	lowest, wet = run(b, 4, function(s) local v = s.v(); s.object:set_velocity({x = 0, y = v.y, z = 0}) end,
		nil, {stunned = true})
	check(not wet and math.abs(lowest - 3) < 1e-9, "D stunned: it holds its height")
	local init = read("mods/ENTITIES/grug_mobs/init.lua")
	check(init:find("grug_mobs.stun_vertical(ent, velocity.y)", 1, true) ~= nil,
		"D grug_mobs.stun asks stun_vertical")
end

-- ---------------------------------------------------------------------------
-- R  the way out
-- ---------------------------------------------------------------------------
-- mobs_redo's flop (follow_flop once a second): the sink at 5 nodes a second
-- unless on_flop answers true.
local function flop_native(def)
	return function(b, t)
		if floor(t) ~= floor(t - DT) then
			b.state = "flop"
			if def.on_flop and def.on_flop(b, b) then return end
			b.object:set_velocity({x = 0, y = -5, z = 0})
		end
	end
end
do
	local def = {fly = true, fly_in = "air"}
	G.install_flight_nudge(def)
	check(type(def.on_flop) == "function", "R an air flier gets on_flop")
	local ldef = {fly = true, fly_in = {"air"}}
	G.install_flight_nudge(ldef)
	check(type(ldef.on_flop) == "function", "R a list-form flier gets on_flop")
	local gdef = {fly = false}
	G.install_flight_nudge(gdef)
	check(gdef.on_flop == nil, "R a ground mob gets none")
	-- a deep lake: water y = -40..10
	scene = function(_, y) if y < -40 then return "default:stone" end
		return y <= 10 and "default:water_source" or "air" end
	for _, depth in ipairs({1, 5, 20}) do
		local b = new_bird({y = SURFACE - depth, vx = 1, vy = -1})
		local x0 = b.p().x
		local out_at
		local lowest, _, t = run(b, 15, flop_native(def), nil, {each = function(s, now)
			local feet = s.p().y + s.collisionbox[2]
			if not out_at and feet >= SURFACE then out_at = now end
		end})
		check(not b.removed, "R depth " .. depth .. ": not removed")
		check(out_at and out_at <= depth / 3 + 1, "R depth " .. depth .. ": out in " .. tostring(out_at) .. " s")
		check(math.abs(b.p().x - x0) < 0.5, "R depth " .. depth .. ": straight up")
		check(b.temp.grug_rise == nil and b.p().y - SURFACE >= 0.4, "R depth " .. depth ..
			": it rose clear and stopped")
		check(lowest >= -depth - 0.01, "R depth " .. depth .. ": no sinking (" .. lowest .. ")")
		local _, wet = run(b, 10, wander_native)
		check(not wet and not b.removed, "R depth " .. depth .. ": and stays out")
	end
	-- a roof: water y 0..9 under stone 10..12
	scene = function(_, y)
		if y < 0 then return "default:stone" end
		if y <= 9 then return "default:water_source" end
		if y <= 12 then return "default:stone" end
		return "air"
	end
	local b = new_bird({y = 5})
	get_nodes(b)
	G.flight_nudge_tick(b, DT)
	check(b.removed == true, "R under a roof of stone: removed")
	check(log[#log] and log[#log]:find("removed a flier stuck in liquid", 1, true) ~= nil, "R the removal is logged")
	-- no air within 32 nodes
	scene = function(_, y) return y <= 60 and "default:water_source" or "air" end
	b = new_bird({y = 20})
	get_nodes(b)
	G.flight_nudge_tick(b, DT)
	check(b.removed == true, "R 40 nodes deep: removed at once")
	-- 31 nodes deep: air found, but under for 10 s
	scene = function(_, y) return y <= 30 and "default:water_source" or "air" end
	b = new_bird({y = 0})
	local _, _, t = run(b, 15, flop_native(def))
	check(b.removed == true and t >= 9.9 and t <= 10.2, "R still under after 10 s: removed (" .. t .. ")")
	-- the flop of a guarded flier hovers
	scene = lake
	b = new_bird({y = SURFACE + 3})
	eq(def.on_flop(b, b), true, "R the flop hovers")
end

-- ---------------------------------------------------------------------------
-- T  the diving target
-- ---------------------------------------------------------------------------
local BODY = {eye_height = 1.47, collisionbox = {-0.3, 0, -0.3, 0.3, 1.7, 0.3}}
local function new_player(name, feet)
	local pl = {name = name, is_player_ref = true, body = BODY}
	pl.feet = feet
	function pl:get_pos() return {x = 2, y = self.feet, z = 0} end
	function pl:get_player_name() return self.name end
	return pl
end
local function attacker(opts)
	scene = lake
	local b = new_bird({y = SURFACE + 3, state = "attack", fly_in = opts.fly_in, fields = opts.fields})
	for _, pl in ipairs(opts.players) do b._test_players[pl.name] = pl end
	b.attack = opts.players[1]
	b.temp.grug_threat = opts.threat
	return b
end
do
	-- A dives (head 1 node under), B stands on the bank: B is taken
	local A, B = new_player("A", SURFACE - 2.5), new_player("B", 11)
	scene = lake
	local b = attacker({players = {A, B}, threat = {A = 10, B = 5}})
	switch_log = {}
	run(b, 1.9, keep_native(0))
	check(b.attack == A, "T under for less than 2 s: kept")
	run(b, 1.0, keep_native(0))
	check(b.attack == B, "T under for 2 s: the next of the threat list")
	check(b.temp.grug_threat.A == nil and b.temp.grug_threat.B == 5, "T the diver left the threat list")
	check(b.temp.grug_gave_up and b.temp.grug_gave_up.name == "A", "T the diver is ignored for now")
	check(b.health == 5, "T a switch heals nothing")

	-- A alone: the reset
	A = new_player("A", SURFACE - 2.5)
	b = attacker({players = {A}, threat = {A = 10}})
	switch_log = {}
	run(b, 3, keep_native(0))
	check(b.attack == nil and b.state == "stand", "T no other target: the target is dropped")
	check(b.health == b.hp_max, "T no other target: the leash reset heals")
	local cleared = false
	for _, entry in ipairs(switch_log) do if entry == "clear_threat" then cleared = true end end
	check(cleared, "T no other target: the threat is cleared")

	-- a swimmer at the surface (feet under, head 0.97 over it)
	A = new_player("A", SURFACE - 0.5)
	b = attacker({players = {A}, threat = {A = 10}})
	run(b, 10, keep_native(0))
	check(b.attack == A, "T a swimmer at the surface stays the target")

	-- a dip of 1.5 s, then the surface, then a dip of 1.5 s again
	A = new_player("A", SURFACE - 2.5)
	b = attacker({players = {A}, threat = {A = 10}})
	run(b, 1.5, keep_native(0))
	A.feet = SURFACE - 0.5
	run(b, 1.0, keep_native(0))
	A.feet = SURFACE - 2.5
	run(b, 1.5, keep_native(0))
	check(b.attack == A, "T dips under 2 s are kept")

	-- list form
	A = new_player("A", SURFACE - 2.5)
	b = attacker({players = {A}, threat = {A = 10}, fly_in = {"air"}})
	run(b, 3, keep_native(0))
	check(b.attack == nil, "T a list-form flier gives a diver up")

	-- a pack and a boss keep theirs
	A = new_player("A", SURFACE - 2.5)
	b = attacker({players = {A}, threat = {A = 10}, fields = {_grug_pack = "p1"}})
	run(b, 5, keep_native(0))
	check(b.attack == A, "T an Expedition's pack keeps its target")
	A = new_player("A", SURFACE - 2.5)
	b = attacker({players = {A}, threat = {A = 10}, fields = {_grug_boss_id = "dragon:x"}})
	run(b, 5, keep_native(0))
	check(b.attack == A, "T a boss keeps its target")
end

-- ---------------------------------------------------------------------------
-- B  a boss is untouched
-- ---------------------------------------------------------------------------
do
	scene = lake
	local b = new_bird({y = SURFACE - 3, vy = -1, fly_in = {"air"}, fields = {_grug_boss_id = "boss:x"}})
	get_nodes(b)
	local before = reads
	local ended = G.flight_nudge_tick(b, DT)
	check(not ended and not b.removed and b.v().y == -1 and reads == before,
		"B a list-form boss in water: nothing happens")
	b = new_bird({y = SURFACE - 3, vy = -1, fields = {_grug_no_leash = true}})
	get_nodes(b)
	ended = G.flight_nudge_tick(b, DT)
	check(not ended and not b.removed and b.temp.grug_rise == nil, "B a no-leash actor: no rise")
	local def = {fly = true, fly_in = "air"}
	G.install_flight_nudge(def)
	b = new_bird({y = SURFACE + 3, fields = {_grug_boss_id = "dragon:x"}})
	check(def.on_flop(b, b) == nil, "B a boss's flop stays mobs_redo's")
	eq(G.stun_vertical(b, -2), -2, "B a boss's vertical speed is its own")
end

-- ---------------------------------------------------------------------------
-- N  node reads per bird and second
-- ---------------------------------------------------------------------------
local SECONDS = 60
local function measure(tick)
	local out = {}
	local function one(label, make, native)
		local total = 0
		for i = 0, 15 do
			local b = make(i)
			local r0 = reads
			run(b, SECONDS, native, tick)
			total = total + reads - r0
		end
		out[label] = total / 16 / SECONDS
	end
	scene = land
	one("free over land", function(i) return new_bird({x = i * 1.37, y = 13.6, z = i * 0.71}) end, balanced_native)
	scene = lake
	one("free over water", function(i) return new_bird({x = i * 1.37, y = 13.6, z = i * 0.71}) end, balanced_native)
	local pl = new_player("A", 11)
	one("attack over water", function(i)
		local b = new_bird({x = i * 1.37, y = 13.6, z = i * 0.71, state = "attack"})
		b.attack = pl
		return b
	end, keep_native(1.5))
	one("runaway over water", function(i)
		return new_bird({x = i * 1.37, y = 13.6, z = i * 0.71, state = "runaway"})
	end, keep_native(3.4))
	return out
end
local LABELS = {"free over land", "free over water", "attack over water", "runaway over water"}
local after = measure(G.flight_nudge_tick)
local before
if before_path then
	local saved = rawget(_G, "grug_mobs")
	before = measure(load_flight(before_path).flight_nudge_tick)
	rawset(_G, "grug_mobs", saved)
end
for _, label in ipairs(LABELS) do
	print(("N %-20s reads/bird/s: after %.2f%s"):format(label, after[label],
		before and (" before %.2f"):format(before[label]) or ""))
end
-- Bounds: the probe every 0.75 s reads at most 12 + 4 nodes in free flight
-- and 4 + 4 otherwise, and the dive check one node every 0.5 s.
check(after["free over land"] <= 16 / 0.75, "N free flight within the probe's bound")
check(after["attack over water"] <= 8 / 0.75 + 2, "N an attack within the probe's bound")
check(after["runaway over water"] <= 8 / 0.75, "N the run within the probe's bound")

-- ---------------------------------------------------------------------------
if #failures > 0 then
	for _, label in ipairs(failures) do print("FAIL " .. label) end
	error("R911 BIRDS PORTABLE FAIL " .. #failures .. "/" .. checks)
end
print("R911 BIRDS PORTABLE PASS checks=" .. checks)
