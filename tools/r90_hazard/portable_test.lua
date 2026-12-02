-- Round 90 HAZARD fixture (plain Lua 5.1, a fake engine): the Nether's
-- hazards as mods/ITEMS/grug_nether and the changed grug_core and grug_mounts
-- files load them.
--   N  the nodes: Nether lava is lava but no liquid, poison water is boat water
--      with 5 % of the pool a second (the real node_pool_damage)
--   G  the gas chain's bound (gas_chain.lua): once per cloud, the cap, the
--      regrow, the interface, the lookups
--   D  the damage numbers of a burst on players, nothing on creatures (ruling 13 after
--      the first test, lane FIGHT) and nothing on terrain
--   R  the rider rule: hazard damage keeps a boat's rider seated, an attack
--      throws them out, mounts unchanged (the real hp handler of entity.lua)
--   T  the torch rule on ZONE's real protection: anyone places and takes a torch
--      in the band, nothing else; the gas a torch lights
--   P  the particle budget of the look (the real particles.lua)
--   M  the mood: the Nether's presets and the switch (the real atmosphere
--      files), the death lines (the real death_messages.lua)
-- Usage: luajit tools/r90_hazard/portable_test.lua <repo>
local repo = arg[1] or "."

local failures, checks = 0, 0
local function check(ok, label)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL " .. label)
	end
end
local function eq(a, b, label)
	check(a == b, label .. " (" .. tostring(a) .. " vs " .. tostring(b) .. ")")
end
local function read(path)
	local f = assert(io.open(repo .. "/" .. path, "r"))
	local text = f:read("*a")
	f:close()
	return text
end

-- ---- The fake engine ----------------------------------------------------------

local function key(p)
	return math.floor(p.x + 0.5) .. "," .. math.floor(p.y + 0.5) .. "," .. math.floor(p.z + 0.5)
end

local callbacks = {}
local function on(kind)
	return function(fn)
		callbacks[kind] = callbacks[kind] or {}
		table.insert(callbacks[kind], fn)
	end
end
local function fire(kind, ...)
	for _, fn in ipairs(callbacks[kind] or {}) do fn(...) end
end

local nodes, world, metas, objects = {}, {}, {}, {}
local spawners, singles, sky_calls = {}, {}, {}
local dropped = {}
-- The engine's v3s16 rounding: v + 0.5 or v - 0.5, truncated toward zero.
local function engine_round(v)
	local r = v + (v > 0 and 0.5 or -0.5)
	return r >= 0 and math.floor(r) or math.ceil(r)
end
-- ItemStack as far as the drops ask it: "name [count]".
function ItemStack(text)
	local name, count = tostring(text):match("^(%S+)%s*(%d*)$")
	count = tonumber(count) or 1
	return {
		get_name = function() return name end,
		get_count = function() return count end,
		get_stack_max = function() return 99 end,
	}
end
local clock_us = 1000000
vector = {
	new = function(x, y, z)
		if type(x) == "table" then return {x = x.x, y = x.y, z = x.z} end
		return {x = x, y = y, z = z}
	end,
	add = function(a, b) return {x = a.x + b.x, y = a.y + b.y, z = a.z + b.z} end,
	subtract = function(a, b) return {x = a.x - b.x, y = a.y - b.y, z = a.z - b.z} end,
	multiply = function(a, s) return {x = a.x * s, y = a.y * s, z = a.z * s} end,
	offset = function(a, x, y, z) return {x = a.x + x, y = a.y + y, z = a.z + z} end,
	distance = function(a, b)
		local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end,
	length = function(a) return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end,
}
vector.normalize = function(a)
	local l = vector.length(a)
	return l > 0 and vector.multiply(a, 1 / l) or {x = 0, y = 0, z = 0}
end

local function new_meta(k)
	local data, private = {}, {}
	return {
		set_string = function(_, field, value) data[field] = value end,
		get_string = function(_, field) return data[field] or "" end,
		mark_as_private = function(_, field) private[field] = true end,
		_private = private,
	}
end

core = {
	settings = {
		get_bool = function(_, _, default) return default end,
		get = function() return nil end,
		set = function() end,
	},
	registered_nodes = nodes,
	register_node = function(name, def)
		def.name = name
		def.type = "node"
		nodes[name] = def
	end,
	registered_entities = {},
	nodedef_default = {},
	get_item_group = function(name, group)
		local def = nodes[name]
		return def and def.groups and def.groups[group] or 0
	end,
	get_modpath = function(mod)
		if mod == "grug_nether" then return repo .. "/mods/ITEMS/grug_nether" end
		return repo
	end,
	get_current_modname = function() return "grug_nether" end,
	get_us_time = function() return clock_us end,
	register_globalstep = on("step"),
	register_on_placenode = on("place"),
	register_on_joinplayer = on("join"),
	register_on_leaveplayer = on("leave"),
	register_on_shutdown = on("shutdown"),
	register_on_dieplayer = on("die"),
	register_on_mods_loaded = on("loaded"),
	register_on_player_hpchange = function(fn, modifier)
		on(modifier and "hp_mod" or "hp")(fn)
	end,
	register_chatcommand = function() end,
	log = function() end,
	chat_send_all = function() end,
	get_timeofday = function() return 0.5 end,
	time_to_day_night_ratio = function() return 1 end,
	check_player_privs = function() return false end,
	get_node_or_nil = function(p)
		return {name = world[key(p)] or "air"}
	end,
	remove_node = function(p)
		world[key(p)] = nil
		metas[key(p)] = nil
	end,
	get_meta = function(p)
		local k = key(p)
		metas[k] = metas[k] or new_meta(k)
		return metas[k]
	end,
	-- The cube of radius r round pos's node, rounded as the engine rounds it
	-- (read_v3s16 -> util/numeric.h doubleToInt: half away from zero);
	-- "group:x" or full names.
	find_node_near = function(pos, r, names)
		local cx, cy, cz = engine_round(pos.x), engine_round(pos.y), engine_round(pos.z)
		for k, name in pairs(world) do
			local x, y, z = k:match("^(-?%d+),(-?%d+),(-?%d+)$")
			x, y, z = tonumber(x), tonumber(y), tonumber(z)
			if math.abs(x - cx) <= r and math.abs(y - cy) <= r and math.abs(z - cz) <= r then
				for _, wanted in ipairs(names) do
					local group = wanted:match("^group:(.+)$")
					if (group and core.get_item_group(name, group) > 0) or wanted == name then
						return {x = x, y = y, z = z}
					end
				end
			end
		end
		return nil
	end,
	get_node = function(p) return {name = world[key(p)] or "air"} end,
	-- Every node of the box matching a "group:x" or a full name.
	find_nodes_in_area = function(minp, maxp, names)
		local result = {}
		for k, name in pairs(world) do
			local x, y, z = k:match("^(-?%d+),(-?%d+),(-?%d+)$")
			x, y, z = tonumber(x), tonumber(y), tonumber(z)
			if x >= minp.x and x <= maxp.x and y >= minp.y and y <= maxp.y and
					z >= minp.z and z <= maxp.z then
				for _, wanted in ipairs(names) do
					local group = wanted:match("^group:(.+)$")
					if (group and core.get_item_group(name, group) > 0) or wanted == name then
						result[#result + 1] = {x = x, y = y, z = z}
						break
					end
				end
			end
		end
		return result
	end,
	get_node_drops = function(node)
		local def = nodes[node.name]
		return {def and def.drop or node.name}
	end,
	add_item = function(pos, stack)
		dropped[#dropped + 1] = {pos = pos, name = stack:get_name(), count = stack:get_count()}
		return {}
	end,
	get_objects_inside_radius = function(pos, r)
		local result = {}
		for _, obj in ipairs(objects) do
			local p = obj:get_pos()
			if vector.distance(p, pos) <= r then result[#result + 1] = obj end
		end
		return result
	end,
	add_particlespawner = function(def) spawners[#spawners + 1] = def end,
	add_particle = function(def) singles[#singles + 1] = def end,
	after = function(_, fn, ...) fn(...) end,
}
default = {LIGHT_MAX = 14}

local players = {}
core.get_player_by_name = function(name) return players[name] end
local function player(name, faction, pos, hp_max)
	local p = {name = name, faction = faction, pos = pos, hp = hp_max, hp_max = hp_max, reasons = {}}
	players[name] = p
	function p:is_player() return true end
	function p:get_player_name() return self.name end
	function p:get_pos() return self.pos end
	function p:get_hp() return self.hp end
	function p:get_properties() return {hp_max = self.hp_max} end
	function p:set_hp(hp, reason)
		self.reasons[#self.reasons + 1] = reason
		local change = hp - self.hp
		fire("hp", self, change, reason)
		self.hp = hp
	end
	function p:set_lighting() sky_calls[#sky_calls + 1] = {self.name, "lighting"} end
	function p:set_sky(t) sky_calls[#sky_calls + 1] = {self.name, "sky", t} end
	function p:set_clouds(t) sky_calls[#sky_calls + 1] = {self.name, "clouds", t} end
	function p:set_sun(t) sky_calls[#sky_calls + 1] = {self.name, "sun", t} end
	function p:set_moon(t) sky_calls[#sky_calls + 1] = {self.name, "moon", t} end
	function p:set_stars(t) sky_calls[#sky_calls + 1] = {self.name, "stars", t} end
	return p
end
local function mob(name, tier, pos, hp_max)
	local entity = {name = name, _grug_tier = tier, _cmi_is_mob = true, health = hp_max,
		hp_max = hp_max, deaths = {}}
	function entity:check_for_death(reason)
		self.deaths[#self.deaths + 1] = reason
		return self.health <= 0
	end
	local obj = {entity = entity, pos = pos}
	function obj:is_player() return false end
	function obj:get_pos() return self.pos end
	function obj:get_luaentity() return self.entity end
	return obj
end

local factions = {}
local authority = false
grug_core = {
	register_player_pass = function(period, fn)
		callbacks.pass = callbacks.pass or {}
		table.insert(callbacks.pass, {period = period, fn = fn})
	end,
	get_player_faction = function(name) return factions[name] end,
	zone_authority_installed = function() return authority end,
	-- Above the band: contested ground, open to both factions.
	world_protected_for_faction = function() return false end,
	world_feature_at = function() return nil end,
	in_combat = function() return false end,
	feed = function() end,
}
grug_core.nether = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
-- ZONE's real protection and placement code (Round 90): the band refuses
-- everyone; a torch passes while placed through the seam; the world exceptions
-- decide who takes a placed torch.
core.register_node("air", {buildable_to = true, walkable = false, groups = {}})
core.is_protected = function() return false end
-- builtin's item_place_node, as far as the rules ask it (builtin/game/item.lua):
-- the cell, the protection check, the write, the placenode callbacks.
core.item_place_node = function(itemstack, placer, pointed)
	local def = itemstack:get_definition()
	local under = nodes[(core.get_node_or_nil(pointed.under) or {}).name]
	local to = (under and under.buildable_to) and pointed.under or pointed.above
	local name = placer and placer:get_player_name() or ""
	if core.is_protected(to, name) then return itemstack, nil end
	world[key(to)] = def.name
	fire("place", to, {name = def.name}, placer)
	return itemstack, to
end
dofile(repo .. "/mods/CORE/grug_core/protection.lua")
dofile(repo .. "/mods/CORE/grug_core/placement.lua")
dofile(repo .. "/mods/CORE/grug_core/particles.lua")
dofile(repo .. "/mods/CORE/grug_core/environment_damage.lua")
grug_sounds = {play = function() end}
dofile(repo .. "/mods/CORE/grug_core/death_messages.lua")
grug_mobs = {}
dofile(repo .. "/mods/ENTITIES/grug_mobs/env_damage.lua")

grug_nether = {}
dofile(repo .. "/mods/ITEMS/grug_nether/hazards.lua")
dofile(repo .. "/mods/ITEMS/grug_nether/gas.lua")
dofile(repo .. "/mods/ITEMS/grug_nether/torch.lua")
local G, C, T = grug_nether.gas, grug_nether.gas_chain, grug_nether.torch

-- default's torches as the fake world knows them.
for _, name in ipairs({"default:torch", "default:torch_wall", "default:torch_ceiling"}) do
	core.register_node(name, {groups = {torch = 1, attached_node = 1}, drop = "default:torch"})
end

-- A point of the Nether band (the first level), one above it, the hall.
local N = grug_core.nether
local NY = N.TOP_Y - 600
local function np(x, y, z) return {x = x, y = NY + y, z = z} end
N.set_hall({min = np(-200, 0, -200), max = np(-180, 10, -180)})

-- ---- N: the nodes ---------------------------------------------------------------

do
	local lava = nodes["grug_nether:lava"]
	local poison = nodes["grug_nether:poison_water_source"]
	local flowing = nodes["grug_nether:poison_water_flowing"]
	check(lava ~= nil and poison ~= nil and flowing ~= nil, "N the three nodes are registered")
	check(lava.liquidtype == nil and lava.walkable == false and lava.liquid_move_physics == true,
		"N Nether lava is no liquid, not walkable, and moves like one")
	eq(lava.move_resistance, 7, "N Nether lava is as thick as lava")
	eq(lava.groups.lava, 3, "N Nether lava is in the lava group (the lava damage paths)")
	eq(lava.light_source, 13, "N Nether lava lights like lava")
	check(lava.groups.liquid == nil, "N Nether lava is no liquid for mobs either")
	check(lava.damage_per_second > poison.damage_per_second,
		"N a body in lava and poison at once burns as lava (the engine takes the strongest)")
	check(grug_core.is_engine_lava_damage({type = "node_damage", from = "engine",
		node = "grug_nether:lava"}), "N the engine's tick in Nether lava is lava damage (20 %)")
	eq(grug_core.lava_damage(2157), 432, "N a level-60 Mage loses 20 % a second in it")
	for _, def in ipairs({poison, flowing}) do
		eq(def.groups.water, 3, "N " .. def.name .. " is boat water")
		eq(def.liquid_range, 0, "N " .. def.name .. " never flows")
		eq(def.buildable_to, false, "N " .. def.name .. " takes no block")
		eq(def.liquid_renewable, false, "N " .. def.name .. " is never renewed")
	end
	eq(poison.liquid_alternative_flowing, flowing.name, "N the source names its flowing partner")
	-- Ruling 4: 5 % of the maximum health a second, through node_pool_damage.
	local reason = {type = "node_damage", from = "engine", node = poison.name}
	eq(grug_core.node_pool_damage(reason, 31), 2, "N a level-1 Warrior (31) loses 2 a second")
	eq(grug_core.node_pool_damage(reason, 2157), 108, "N a level-60 Mage (2157) loses 108 a second")
	eq(grug_core.node_pool_damage(reason, 3235), 162, "N a level-60 Warrior (3235) loses 162 a second")
	check(not grug_core.bypasses_absorb(reason), "N the shield soaks poison, as the rift's void")
end

-- ---- G: the gas chain -------------------------------------------------------------

do
	local s = C.new()
	-- A row of 40 linked clouds (spheres 2.5, 4.5 apart: 0.5 gaps), a branch,
	-- and one cloud out of reach.
	for i = 1, 40 do check(C.add(s, i, {x = 4.5 * i, y = 0, z = 0, r = 2.5}), "G add " .. i) end
	C.add(s, "branch", {x = 4.5 * 3, y = 0, z = 5, r = 2.5})
	C.add(s, "far", {x = 4.5 * 3, y = 0, z = 40, r = 2.5})
	eq(s.count, 42, "G 42 clouds")
	check(s.clouds[1].links[2] and s.clouds[2].links[1], "G neighbours link both ways")
	check(not s.clouds[1].links[3], "G clouds two apart do not link")
	check(s.clouds["branch"].links[3], "G the branch links to its cloud")
	check(next(s.clouds["far"].links) == nil, "G the far cloud links to nothing")

	local t0 = 100
	local c = C.ignite(s, 1, t0)
	check(c ~= nil, "G fire starts a chain")
	check(C.ignite(s, 1, t0) == nil, "G a burning cloud is not lit twice")
	local seen, bursts, last_t = {}, 0, t0
	local t = t0
	while C.busy(s) do
		t = t + 0.1
		for _, b in ipairs(C.step(s, t)) do
			check(not seen[b.cloud.id], "G each cloud bursts once a chain (" .. tostring(b.cloud.id) .. ")")
			seen[b.cloud.id] = true
			bursts = bursts + 1
			last_t = b.t
		end
		check(t < t0 + 60, "G the chain ends")
		if t > t0 + 60 then break end
	end
	eq(bursts, C.MAX_CHAIN, "G the chain is capped at MAX_CHAIN bursts")
	eq(c.bursts, C.MAX_CHAIN, "G the chain counts its bursts")
	check(not seen["far"], "G the cloud out of reach never caught")
	check(seen["branch"], "G the branch caught")
	check(last_t - t0 <= (C.MAX_CHAIN - 1) * C.HOP + 1e-9, "G a chain lasts at most (cap - 1) hops")
	check(C.REGROW > (C.MAX_CHAIN - 1) * C.HOP, "G regrow outlasts any chain")
	-- Spent clouds: no new chain until they regrew.
	check(C.ignite(s, 1, t) == nil, "G a spent cloud is not lit")
	check(C.ignite(s, 1, t0 + C.REGROW - 0.01) == nil, "G nor just before it regrew")
	check(C.ignite(s, 1, t0 + C.REGROW) ~= nil, "G it is lit again once regrown")
	C.step(s, t0 + C.REGROW)
	-- Clouds the first chain never reached (beyond the cap) are still ready.
	local unreached = 0
	for i = 1, 40 do if not seen[i] then unreached = unreached + 1 end end
	eq(unreached, 41 - C.MAX_CHAIN, "G the clouds beyond the cap stayed unburnt")

	-- The interface: replace, remove, invalid input, a removed pending burst.
	local s2 = C.new()
	check(not C.add(s2, "x", {x = 0, y = 0, z = 0, r = 0}), "G radius 0 is refused")
	check(not C.add(s2, "x", {x = 0, y = 0, z = 0, r = C.MAX_RADIUS + 1}), "G radius above the max is refused")
	check(not C.add(s2, "x", {x = 0 / 0, y = 0, z = 0, r = 2}), "G a NaN centre is refused")
	check(not C.add(s2, nil, {x = 0, y = 0, z = 0, r = 2}), "G a cloud needs an id")
	eq(s2.count, 0, "G nothing was added")
	C.add(s2, "a", {x = 0, y = 0, z = 0, r = 2})
	C.add(s2, "b", {x = 4.5, y = 0, z = 0, r = 2})
	check(s2.clouds.a.links.b, "G a and b link")
	C.add(s2, "b", {x = 40, y = 0, z = 0, r = 2})
	eq(s2.count, 2, "G replacing keeps the count")
	check(not s2.clouds.a.links.b, "G the replaced cloud's old link is gone")
	C.add(s2, "c", {x = 4, y = 0, z = 0, r = 2})
	C.ignite(s2, "a", 0)
	C.step(s2, 0)
	check(C.busy(s2), "G c is pending")
	C.remove(s2, "c")
	check(not C.busy(s2), "G a removed cloud's pending burst is gone")
	eq(s2.count, 2, "G remove counts down")
	C.clear(s2)
	eq(s2.count, 0, "G clear empties the set")
	check(not C.busy(s2), "G clear drops pending bursts")

	-- Lookups across cell borders (CELL 16): at, near, in id order.
	local s3 = C.new()
	C.add(s3, "p", {x = 15.5, y = 0, z = 0, r = 3})
	C.add(s3, "q", {x = 17, y = 0, z = 0, r = 3})
	C.add(s3, "r", {x = 60, y = 0, z = 0, r = 3})
	local at = C.clouds_at(s3, {x = 16.2, y = 0, z = 0})
	eq(#at, 2, "G a point over a cell border lies in both clouds")
	eq(at[1].id, "p", "G clouds_at in id order")
	eq(#C.clouds_at(s3, {x = 19.5, y = 0, z = 0}), 1, "G one cloud near its edge")
	eq(#C.clouds_at(s3, {x = 19.5, y = 0, z = 0}, 1), 2, "G a margin widens the reach")
	local near = C.near(s3, {x = 59, y = 0, z = 0}, 50, 2)
	eq(#near, 2, "G near keeps the limit")
	eq(near[1].id, "r", "G near is nearest first")
end

-- ---- D: a burst's damage ------------------------------------------------------------

do
	G.clear()
	objects = {}
	local centre = np(0, 1, 0)
	check(G.add("d1", {x = centre.x, y = centre.y, z = centre.z, r = 3}), "D the cloud is added")
	eq(G.count(), 1, "D count")
	local ada = player("ada", "accord", np(1, 0, 0), 31)
	local mia = player("mia", "throng", np(0, 0, 2), 2157)
	local out = player("out", "accord", np(10, 0, 0), 2157)
	local worm = mob("grug_mobs:nether_worm", "normal", np(-1, 0, 0), 4000)
	local cradle = mob("grug_mobs:cradleback", "elite", np(0, 0, -1), 40000)
	local dragon = mob("grug_mobs:dragon", "boss", np(0, 1, 1), 100000)
	objects = {ada, mia, out, worm, cradle, dragon}
	world = {}
	world[key(centre)] = "air"
	local before = {}
	for k, v in pairs(world) do before[k] = v end
	eq(G.ignite_at(np(0, 1, 3.5)), 1, "D fire within reach lights the cloud")
	eq(G.ignite_at(np(0, 1, 3.5)), 0, "D a burning cloud is not lit twice")
	clock_us = clock_us + 200000
	fire("step", 0.2)
	eq(ada.hp, 31 - 8, "D a level-1 Warrior loses ceil(25 % of 31) = 8")
	eq(mia.hp, 2157 - 540, "D a level-60 Mage loses ceil(25 % of 2157) = 540")
	eq(out.hp, 2157, "D a player outside the sphere is untouched")
	eq(ada.reasons[1].custom_type, G.GAS_TYPE, "D the gas names itself")
	check(ada.reasons[1].object == nil, "D the gas names nobody (the kill stays an enemy's)")
	eq(ada.reasons[1].type, "set_hp", "D a set_hp")
	-- (Round 90 FIGHT, the user's ruling 13: gas hurts players only; it was 25 % on a mob,
	-- half that on an elite)
	eq(worm.entity.health, 4000, "D a mob in the cloud is untouched")
	eq(cradle.entity.health, 40000, "D an elite too")
	eq(dragon.entity.health, 100000, "D and a boss")
	eq(#(worm.entity.deaths or {}), 0, "D no creature dies of gas")
	local same = true
	for k, v in pairs(before) do if world[k] ~= v then same = false end end
	for k, v in pairs(world) do if before[k] ~= v then same = false end end
	check(same, "D a burst writes nothing to the world")
	check(grug_core.is_hazard_damage(ada.reasons[1]), "D gas is hazard damage")
	local category = grug_core.death_message("ada", ada.reasons[1])
	eq(category, "gas", "D a gas death has its own line")
	eq(grug_core.death_message("ada", {type = "node_damage", from = "engine",
		node = "grug_nether:poison_water_source"}), "poison", "D a poison death has its own line")
	eq(grug_core.death_message("ada", {type = "node_damage", from = "engine",
		node = "grug_nether:lava"}), "node_damage", "D a Nether lava death is the fire line")
	eq(grug_core.death_message("ada", {type = "punch"}), "fallback", "D other deaths keep theirs")
	objects = {}
end

-- ---- R: the rider rule -----------------------------------------------------------------

do
	callbacks.hp = {}
	active = {}
	local dismounts = {}
	grug_mounts = {dismount = function(p, _, water)
		dismounts[#dismounts + 1] = {p:get_player_name(), water}
		active[p:get_player_name()] = nil
	end}
	local block = read("mods/PLAYER/grug_mounts/entity.lua"):match(
		"\n(%-%- Any damage dismounts.-\nend, false%))\n")
	check(block ~= nil, "R the hp handler is found in entity.lua")
	assert(loadstring(block, "=mount hp handler"))()
	local rider = player("rider", "accord", np(0, 0, 0), 1000)
	local function hit(mode, reason)
		dismounts = {}
		active.rider = {mode = mode, tier = mode == "water" and 5 or 1}
		rider.hp = 1000
		rider:set_hp(900, reason)
		return #dismounts
	end
	local hazards = {
		{type = "node_damage", from = "engine", node = "grug_nether:poison_water_source"},
		{type = "node_damage", from = "engine", node = "grug_nether:lava"},
		{type = "node_damage", from = "engine", node = "default:lava_source"},
		{type = "drown", custom_type = grug_core.DROWNING_CUSTOM_TYPE},
		{type = "set_hp", from = "mod", custom_type = "grug_core:suffocation"},
		{type = "set_hp", from = "mod", custom_type = G.GAS_TYPE},
	}
	local attacks = {
		{type = "punch", object = player("bob", "throng", np(0, 0, 0), 10)},
		{type = "set_hp", from = "mod"},
		{type = "node_damage", from = "mod", node = "grug_mobs:scorch"},
		{type = "set_hp", from = "mod", custom_type = "grug_mobs:dragon_wrath"},
	}
	for _, reason in ipairs(hazards) do
		local label = reason.custom_type or reason.node or reason.type
		check(grug_core.is_hazard_damage(reason), "R hazard: " .. label)
		eq(hit("water", reason), 0, "R a boat's rider stays seated through " .. label)
		eq(hit("ground", reason), 1, "R a mount's rider is still thrown off by " .. label)
	end
	for _, reason in ipairs(attacks) do
		local label = (reason.custom_type or reason.node or reason.type) .. "/" .. tostring(reason.from)
		check(not grug_core.is_hazard_damage(reason), "R attack: " .. label)
		eq(hit("water", reason), 1, "R an attack throws a boat's rider out: " .. label)
		eq(dismounts[1][2], true, "R the boat's rider stays in the water")
	end
	eq(hit("water", {type = "fall", from = "engine"}), 0, "R a fall keeps the rider, as before")
	eq(hit("water", nil), 1, "R damage without a reason still ejects")
	check(not grug_core.is_hazard_damage(nil), "R no reason is no hazard")
	callbacks.hp = {}
end

-- ---- T: the torch rule --------------------------------------------------------------

do
	local rule = grug_nether.torch_rule
	-- The rule alone (the user's ruling of 2026-11-29: everyone places and
	-- removes any torch in the band, the hall included).
	world, metas = {}, {}
	factions.ada, factions.bob, factions.cid = "accord", "throng", "accord"
	local ada = player("ada", "accord", np(0, 0, 0), 100)
	local spot = np(5, 0, 5)
	world[key(spot)] = "default:torch"
	fire("place", spot, {name = "default:torch"}, ada)
	eq(next(metas), nil, "T nothing is recorded at a placement")
	eq(rule(spot, "bob"), true, "T a torch in the band is the rule's: anyone may take it")
	eq(rule(np(6, 0, 5), "bob"), nil, "T a cell without a torch is not the rule's")
	local above = {x = 5, y = N.TOP_Y + 10, z = 5}
	world[key(above)] = "default:torch"
	eq(rule(above, "bob"), nil, "T above the band the rule says nothing")
	local wall = np(7, 0, 5)
	world[key(wall)] = "default:torch_wall"
	eq(rule(wall, "bob"), true, "T a wall torch is a torch")
	eq(rule(np(-190, 1, -190), "bob"), nil, "T the hall's air is not the rule's")
	-- A mob's script.
	check(grug_nether.remove_torch(spot), "T a mob's script removes a torch in the band")
	check(world[key(spot)] == nil, "T it is gone")
	local hall = np(-190, 1, -190)
	world[key(hall)] = "default:torch"
	check(grug_nether.remove_torch(hall), "T also in the hall")
	check(not grug_nether.remove_torch(above), "T not above the band")
	check(not grug_nether.remove_torch(np(9, 0, 9)), "T not where no torch is")
	-- With ZONE's real protection (protection.lua, placement.lua): a player
	-- places a torch, any player takes it, nothing else is dug or placed, and
	-- the one hint left is ZONE's.
	authority = true
	world, metas = {}, {}
	core.register_node("fake:rock", {walkable = true, groups = {}})
	local function stack(name)
		return {get_definition = function() return nodes[name] end}
	end
	local function place(who, name, at)
		local below = {x = at.x, y = at.y - 1, z = at.z}
		world[key(below)] = world[key(below)] or "fake:rock"
		local _, pos = core.item_place_node(stack(name), who, {type = "node", under = below, above = at})
		return pos
	end
	local bob = player("bob", "throng", np(0, 0, 0), 100)
	player("cid", "accord", np(0, 0, 0), 100)
	player("nof", nil, np(0, 0, 0), 100)
	local cell = np(30, 0, 30)
	check(place(ada, "default:torch", cell) ~= nil, "Z a player places a torch in the band")
	eq(world[key(cell)], "default:torch", "Z it stands there")
	check(grug_core.placement.torch_placer == nil, "Z the seam's placer is cleared after the placement")
	eq(place(ada, "fake:rock", np(32, 0, 30)), nil, "Z a block is refused in the band")
	check(world[key(np(32, 0, 30))] == nil, "Z and nothing was written")
	check(core.is_protected(np(34, 0, 30), "ada"), "Z an air cell outside the torch seam stays refused")
	check(core.is_protected(np(30, -1, 30), "bob"), "Z the rock under the torch cannot be dug")
	for _, name in ipairs({"ada", "bob", "cid", "nof"}) do
		check(not core.is_protected(cell, name), "Z " .. name .. " may take the torch")
		eq(grug_core.protection_hint(cell, name), nil, "Z " .. name .. " sees no hint at the torch")
	end
	check(core.is_protected(cell, ""), "Z an actor without a name may not")
	local zone_hint = grug_core.protection_hint(np(30, -1, 30), "bob")
	check(zone_hint ~= nil and zone_hint:find("torch") ~= nil,
		"Z the rock shows ZONE's Nether hint (" .. tostring(zone_hint) .. ")")
	local hall_cell = np(-190, 1, -190)
	check(place(bob, "default:torch", hall_cell) ~= nil, "Z a torch is placed in the hall")
	check(not core.is_protected(hall_cell, "cid"), "Z and anyone takes it there")
	check(core.is_protected(np(-190, 0, -190), "cid"), "Z the hall's floor stays refused")
	local border = {x = 30, y = N.TOP_Y - 10, z = 30}
	check(core.is_protected(border, "bob"), "Z the border chunk stays refused")
	local top = {x = 30, y = N.TOP_Y + 10, z = 30}
	check(place(ada, "fake:rock", top) ~= nil, "Z above the band a block is placed as before")
	check(not core.is_protected(top, "bob"), "Z and dug as before")
	authority = false

	-- A placed torch lights the gas it stands in, at once.
	G.clear()
	G.add("t1", {x = 20, y = NY + 1, z = 0, r = 2})
	local lit_spot = {x = 20, y = NY + 3, z = 0}
	world[key(lit_spot)] = "default:torch"
	fire("place", lit_spot, {name = "default:torch"}, ada)
	check(C.busy(G.state), "T a torch placed within reach lights the cloud")
	G.clear()
end

-- ---- B: a burst throws torches down (the user's proposal) -------------------------

do
	G.clear()
	world, metas, objects, dropped = {}, {}, {}, {}
	local c = {x = 0, y = NY + 2, z = 0, r = 2.5}
	eq(G.fire_reach(c), 4, "B the fire reach of a 2.5 cloud is 4")
	G.add("b1", c)
	local inside = {np(0, 2, 3), np(4, 2, 0), np(0, -2, 0), np(-4, 6, -4)}
	for _, p in ipairs(inside) do world[key(p)] = "default:torch" end
	world[key(np(2, 2, 2))] = "default:torch_wall"
	world[key(np(-2, 3, 1))] = "default:torch_ceiling"
	local outside = np(5, 2, 0)
	world[key(outside)] = "default:torch"
	local lava = np(1, -1, 0)
	world[key(lava)] = "grug_nether:lava"
	local rock = np(0, 1, 0)
	world[key(rock)] = "fake:rock"
	check(G.ignite_at(np(0, 2, 0)) == 1, "B the cloud is lit")
	clock_us = clock_us + 200000
	fire("step", 0.2)
	for _, p in ipairs(inside) do
		check(world[key(p)] == nil, "B a torch within the reach comes off (" .. key(p) .. ")")
	end
	check(world[key(np(2, 2, 2))] == nil and world[key(np(-2, 3, 1))] == nil,
		"B wall and ceiling torches come off too")
	eq(world[key(outside)], "default:torch", "B a torch beyond the reach stays")
	eq(world[key(lava)], "grug_nether:lava", "B lava stays")
	eq(world[key(rock)], "fake:rock", "B the rock stays (no terrain change)")
	local total = 0
	for _, d in ipairs(dropped) do
		eq(d.name, "default:torch", "B each drops the item a dig gives")
		total = total + d.count
	end
	eq(total, 6, "B one item per torch")
	check(#dropped <= G.DROP_SINGLES + 1, "B one kind: at most DROP_SINGLES + 1 entities (" .. #dropped .. ")")
	check(core.find_node_near(c, G.fire_reach(c), {"group:torch"}) == nil,
		"B no torch is left that would light the cloud again")
	-- A torch wall: 200 torches in the reach of a radius-8 cloud.
	G.clear()
	world, dropped = {}, {}
	local big = {x = 100, y = NY + 2, z = 100, r = 8}
	G.add("b2", big)
	local n = 0
	for dx = -9, 9 do
		for dy = -9, 9 do
			if n < 200 then
				world[key({x = 100 + dx, y = NY + 2 + dy, z = 109})] = "default:torch"
				n = n + 1
			end
		end
	end
	world[key({x = 100, y = NY + 2, z = 110})] = "default:torch"
	eq(G.drop_torches(G.state.clouds.b2), 200, "B all 200 torches of a wall within the reach come off")
	total = 0
	for _, d in ipairs(dropped) do total = total + d.count end
	eq(total, 200, "B and drop 200 items")
	check(#dropped <= G.DROP_SINGLES + 2, "B in at most 5 entities (" .. #dropped .. ": 3 single, 2 full-stack splits)")
	eq(world[key({x = 100, y = NY + 2, z = 110})], "default:torch", "B the one beyond stays")
	-- Two kinds of torch item: one stack per kind beyond the singles.
	G.clear()
	world, dropped = {}, {}
	core.register_node("fake:anthracite_torch", {groups = {torch = 1}, drop = "fake:anthracite_torch"})
	local mixed = {x = 300, y = NY + 2, z = 300, r = 8}
	G.add("b5", mixed)
	for i = 0, 9 do
		world[key({x = 300 + i, y = NY + 2, z = 300})] = i % 2 == 0 and "default:torch" or "fake:anthracite_torch"
	end
	eq(G.drop_torches(G.state.clouds.b5), 10, "B a mixed burst takes all 10 torches")
	local kinds, singles_left = {}, 0
	total = 0
	for _, dd in ipairs(dropped) do
		kinds[dd.name] = true
		total = total + dd.count
	end
	eq(total, 10, "B 10 items")
	check(kinds["default:torch"] and kinds["fake:anthracite_torch"], "B both kinds drop")
	check(#dropped <= G.DROP_SINGLES + 2, "B at most DROP_SINGLES + one per kind (" .. #dropped .. ")")
	eq(#dropped, 5, "B 3 singles and 2 stacks")
	local stacked = dropped[#dropped].pos
	check(dropped[#dropped - 1].pos == stacked, "B both stacks lie at the last torch's place")
	-- A centre on a negative exact half (review: the drop and the fire check
	-- rounded it apart): both use one integer centre, so no torch the fire
	-- check would find survives the burst.
	G.clear()
	world, dropped = {}, {}
	local half = {x = 0.5, y = NY + 2.5, z = -0.5, r = 3}
	check(half.y < 0 and half.y % 1 == 0.5, "B the centre's y is a negative exact half")
	G.add("b6", half)
	local h, cell = G.fire_reach(half), G.fire_cell(half)
	for dy = -h - 1, h + 1 do
		for _, dx in ipairs({-h - 1, -h, h, h + 1}) do
			world[key({x = cell.x + dx, y = cell.y + dy, z = cell.z})] = "default:torch"
			world[key({x = cell.x, y = cell.y + dy, z = cell.z + dx})] = "default:torch"
		end
	end
	for _, y in ipairs({NY - 2, NY + 7, NY - 1, NY + 6}) do
		world[key({x = 0, y = y, z = 0})] = "default:torch"
		world[key({x = 1, y = y, z = -1})] = "default:torch"
	end
	G.ignite_at({x = 0.5, y = NY + 2.5, z = -0.5})
	clock_us = clock_us + 200000
	fire("step", 0.2)
	check(core.find_node_near(G.fire_cell(half), h, {"group:torch"}) == nil,
		"B nothing the fire check finds survives a negative-half centre")
	local watcher = player("watch", "accord", {x = 0, y = NY + 1, z = 0}, 100)
	clock_us = clock_us + (C.REGROW + G.FIRE_CHECK + 1) * 1000000
	callbacks.pass[#callbacks.pass].fn(watcher)
	check(not C.busy(G.state), "B and nothing relights it after the regrow")
	G.clear()
	world, dropped = {}, {}
	-- At the band's top: the reach may cross into the border chunk and above;
	-- nothing above the band is touched.
	G.clear()
	world, dropped = {}, {}
	local top = {x = 0, y = N.TOP_Y - 3, z = 0, r = 4}
	G.add("b3", top)
	local above = {x = 0, y = N.TOP_Y + 1, z = 0}
	world[key(above)] = "default:torch"
	eq(G.drop_torches(G.state.clouds.b3), 0, "B a torch above the band is not taken")
	eq(world[key(above)], "default:torch", "B and stands")
	-- A placed torch lights its cloud once: after the regrow nothing relights it.
	G.clear()
	world, dropped = {}, {}
	local d = {x = 0, y = NY + 2, z = 0, r = 2}
	G.add("b4", d)
	local by = player("by", "accord", np(3, 0, 3), 100)
	local spot = np(1, 1, 0)
	world[key(spot)] = "default:torch"
	fire("place", spot, {name = "default:torch"}, by)
	clock_us = clock_us + 200000
	fire("step", 0.2)
	check(world[key(spot)] == nil, "B the placed torch came off in its own burst")
	clock_us = clock_us + (C.REGROW + G.FIRE_CHECK + 1) * 1000000
	callbacks.pass[#callbacks.pass].fn(by)
	check(not C.busy(G.state), "B after the regrow nothing relights the cloud")
	-- Lava beside it keeps the rhythm.
	world[key(np(0, -1, 0))] = "grug_nether:lava"
	clock_us = clock_us + (G.FIRE_CHECK + 1) * 1000000
	callbacks.pass[#callbacks.pass].fn(by)
	check(C.busy(G.state), "B lava beside it lights it again")
	clock_us = clock_us + 200000
	fire("step", 0.2)
	eq(world[key(np(0, -1, 0))], "grug_nether:lava", "B and the lava stays after the burst")
	G.clear()
	world, dropped = {}, {}
end

-- ---- P: the look's particle budget, fire beside a cloud -----------------------------

do
	G.clear()
	spawners, singles = {}, {}
	world = {}
	objects = {}
	local pass = callbacks.pass[#callbacks.pass]
	check(pass and pass.period == G.LOOK_PERIOD, "P the look is a player pass")
	-- 60 ready clouds round two players.
	for i = 1, 60 do
		G.add("p" .. i, {x = (i % 10) * 6, y = NY + 2, z = math.floor(i / 10) * 6, r = 2.5})
	end
	local p1 = player("p1", "accord", np(10, 0, 10), 100)
	local p2 = player("p2", "accord", np(12, 0, 12), 100)
	local p3 = player("p3", "accord", {x = 10, y = N.TOP_Y + 100, z = 10}, 100)
	clock_us = clock_us + 5 * 1000000
	local function for_viewer(name)
		local n = 0
		for _, sp in ipairs(spawners) do if sp.playername == name then n = n + 1 end end
		return n
	end
	pass.fn(p1)
	eq(#spawners, G.LOOK_LIMIT, "P one player sees the LOOK_LIMIT nearest clouds")
	eq(for_viewer("p1"), G.LOOK_LIMIT, "P shown to that player alone")
	pass.fn(p2)
	eq(for_viewer("p2"), G.LOOK_LIMIT, "P a second player near the same clouds sees them too, at once")
	pass.fn(p3)
	eq(for_viewer("p3"), 0, "P above the band nothing is shown")
	for _, sp in ipairs(spawners) do
		check(sp.time <= 1, "P a spawner lives at most 1 s")
		check(sp.playername ~= nil, "P every idle spawner has its one viewer")
	end
	eq(spawners[1].amount, G.IDLE_COUNT, "P a cloud's spawner has IDLE_COUNT motes")
	check(spawners[1].exptime.max <= 3, "P a mote lives at most 3 s")
	eq(3 * G.IDLE_COUNT * G.LOOK_LIMIT, 72, "P a client holds at most 72 idle motes")
	-- Review note 1: many players near many clouds in one period. Each one is
	-- shown its own nearest clouds, the last visited as well as the first,
	-- and none more than LOOK_LIMIT.
	spawners = {}
	clock_us = clock_us + 1000000
	local many = {}
	for i = 1, 60 do
		G.add("m" .. i, {x = 200 + (i % 10) * 6, y = NY + 2, z = math.floor(i / 10) * 40, r = 2.5})
	end
	for i = 1, 40 do
		many[i] = player("m" .. i, "accord", np(200 + (i % 10) * 6, 0, math.floor(i / 10) * 40), 100)
		pass.fn(many[i])
	end
	local least, most = math.huge, 0
	for i = 1, 40 do
		local n = for_viewer("m" .. i)
		if n < least then least = n end
		if n > most then most = n end
	end
	check(least >= 1, "P every one of 40 players near clouds is shown its clouds (fewest " .. least .. ")")
	check(most <= G.LOOK_LIMIT, "P none is shown more than LOOK_LIMIT (" .. most .. ")")
	check(for_viewer("m40") >= 1 and for_viewer("m1") >= 1,
		"P the last player visited is served like the first")
	for i = 1, 60 do G.remove("m" .. i) end
	spawners = {}
	-- Fire beside: lava within reach of a ready cloud near a player lights it.
	G.clear()
	spawners = {}
	G.add("lavafed", {x = 0, y = NY + 2, z = 0, r = 2})
	world[key({x = 0, y = NY - 1, z = 0})] = "grug_nether:lava"
	clock_us = clock_us + 1000000
	pass.fn(p1)
	check(C.busy(G.state), "P lava beside a cloud lights it")
	clock_us = clock_us + 100000
	fire("step", 0.2)
	check(not C.busy(G.state), "P it burst")
	eq(#singles >= 10, true, "P the burst flashes 10 particles")
	-- Spent: not shown, not lit; regrown: lit again (the rhythm).
	spawners = {}
	clock_us = clock_us + 10 * 1000000
	pass.fn(p1)
	eq(#spawners, 0, "P a spent cloud shows nothing")
	check(not C.busy(G.state), "P a spent cloud is not lit")
	clock_us = clock_us + (C.REGROW + 1) * 1000000
	pass.fn(p1)
	check(C.busy(G.state), "P regrown beside lava, it bursts again")
	G.clear()
end

-- ---- M: the mood ------------------------------------------------------------------------

do
	dofile(repo .. "/mods/CORE/grug_core/atmosphere.lua")
	dofile(repo .. "/mods/CORE/grug_core/atmosphere_zones.lua")
	local presets = grug_core.atmosphere_presets
	for _, name in ipairs({"nether", "nether_hall"}) do
		local p = presets[name]
		check(p ~= nil, "M the preset " .. name)
		eq(p.sun.visible, false, "M " .. name .. " hides the sun")
		eq(p.sun.sunrise_visible, false, "M " .. name .. " hides the sunrise")
		eq(p.moon.visible, false, "M " .. name .. " hides the moon")
		eq(p.stars.visible, false, "M " .. name .. " hides the stars")
		eq(p.sky.clouds, false, "M " .. name .. " shows no clouds")
		eq(p.sky.fog.fog_distance, -1, "M " .. name .. " keeps the client's view distance")
	end
	check(presets.underground.sun == nil, "M the other moods stay without sun tables")
	-- The switch at a join: the band, the hall, above it.
	local deep = player("deep", "accord", np(0, 0, 0), 100)
	local hall = player("hall", "accord", np(-190, 2, -190), 100)
	local top = player("top", "accord", {x = 0, y = 5, z = 0}, 100)
	sky_calls = {}
	fire("join", deep)
	fire("join", hall)
	fire("join", top)
	eq(grug_core.get_atmosphere("deep"), "nether", "M in the band: the Nether's mood")
	eq(grug_core.get_atmosphere("hall"), "nether_hall", "M in the hall: the hall's mood")
	check(grug_core.get_atmosphere("top") ~= "nether", "M above the band: not the Nether's")
	local suns = {}
	for _, c in ipairs(sky_calls) do
		if c[2] == "sun" then suns[c[1]] = c[3] or "reset" end
	end
	eq(type(suns.deep), "table", "M entering the Nether sends the hidden sun")
	eq(suns.top, nil, "M an ordinary preset sends no sun")
	-- Leaving: the default preset resets sun, moon and stars.
	sky_calls = {}
	grug_core.set_atmosphere(deep, grug_core.ATMOSPHERE_DEFAULT)
	local reset = {}
	for _, c in ipairs(sky_calls) do
		if c[2] == "sun" or c[2] == "moon" or c[2] == "stars" then reset[c[2]] = c[3] == nil end
	end
	check(reset.sun and reset.moon and reset.stars, "M leaving resets sun, moon and stars")
	sky_calls = {}
	grug_core.set_atmosphere(deep, "underground")
	local any = false
	for _, c in ipairs(sky_calls) do if c[2] == "sun" then any = true end end
	check(not any, "M between two ordinary moods no sun packet")
end

print(("r90_hazard: %d checks, %d failures"):format(checks, failures))
if failures > 0 then error(("r90_hazard: %d failures"):format(failures)) end
