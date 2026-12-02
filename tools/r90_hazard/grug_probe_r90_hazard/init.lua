-- Disposable Round 90 HAZARD probe (never shipped). Staged by
-- tools/r90_hazard/capture.sh through tools/luanti_headless.sh PROBE=, or
-- copied by hand into a throwaway game copy for a person's look ("/hz").
--
-- One sealed room in one chunk of the Nether band (x, z -32..47, y
-- -5552..-5473; the hazard prototype's chunk), written over what the native
-- generator left there: a Nether lava pool with a lava fall, a dark chamber, a
-- poison lake, a row of gas clouds with a caged mob, one cloud beside the lava,
-- a corner set as the arrival hall. With r90hz_auto = true the scenario below
-- runs the engine checks (PASS / FAIL lines) and announces the screenshots
-- ("SHOT <name>", acknowledged through <world>/r90hz_ack), then shuts down.
--
-- The Nether's dig and place rule is lane ZONE's (grug_core protection.lua,
-- placement.lua): the probe checks the torch rule through it.
local P = "[r90hz] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r90hz_auto", false)
local SETTLE = tonumber(core.settings:get("r90hz_settle") or "") or 2
local G = grug_nether.gas
local nether = grug_core.nether

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function check(ok, label)
	log("%s %s", ok and "PASS" or "FAIL", label)
	return ok
end

-- ---- The room -------------------------------------------------------------------

local F = -5540
local function p(x, y, z) return {x = x, y = y, z = z} end
local CHUNK_MIN, CHUNK_MAX = p(-32, -5552, -32), p(47, -5473, 47)
local SHELL_MIN, SHELL_MAX = p(-31, F - 4, -31), p(46, F + 14, 46)
-- Inclusive node bounds, min.y the first air row (grug_core.nether.place_at
-- rounds a raw position half up: feet on the floor stand in row F + 1).
local HALL_BOX = {min = p(20, F + 1, -28), max = p(43, F + 12, 0)}

local ROCK = core.registered_nodes["grug_nether:brimstone"] and "grug_nether:brimstone" or "default:stone"
local function fills()
	local f = {}
	local function add(node, a, b) f[#f + 1] = {node = node, minp = a, maxp = b} end
	add(ROCK, SHELL_MIN, SHELL_MAX)
	add("air", p(-28, F + 1, -28), p(43, F + 12, 43))
	-- The lava: a pool level with the floor, a wall behind it and a fall
	-- from the ceiling in front of the wall.
	add("grug_nether:lava", p(-22, F - 1, -24), p(-14, F, -16))
	add(ROCK, p(-22, F + 1, -28), p(-14, F + 12, -26))
	add("grug_nether:lava", p(-18, F + 1, -25), p(-18, F + 12, -25))
	-- The dark chamber, its door at z = 36.
	add(ROCK, p(-17, F + 1, 29), p(-17, F + 12, 43))
	add(ROCK, p(-28, F + 1, 29), p(-17, F + 12, 29))
	add("air", p(-17, F + 1, 36), p(-17, F + 2, 36))
	-- The poison lake, 3 deep, walls east and north.
	add("grug_nether:poison_water_source", p(2, F - 2, 26), p(15, F, 37))
	add(ROCK, p(16, F + 1, 25), p(16, F + 2, 38))
	add(ROCK, p(2, F + 1, 38), p(16, F + 2, 38))
	-- The mob's glass cage in the third gas cloud.
	add("default:glass", p(9, F + 1, 9), p(11, F + 3, 11))
	add("air", p(10, F + 1, 10), p(10, F + 2, 10))
	return f
end

-- Torches the room is written with (no placer, so no faction record): the
-- gas row's light, the lake's, the hall's.
local ROOM_TORCHES = {p(2, F + 1, 17), p(10, F + 1, 17), p(18, F + 1, 17), p(16, F + 3, 30),
	p(9, F + 3, 38), p(28, F + 1, -12), p(36, F + 1, -22), p(40, F + 1, -4)}

local SPOTS = {
	lava = {pos = p(-6, F + 1, -8), at = p(-18, F + 4, -22)},
	dark = {pos = p(-26, F + 1, 31), at = p(-20, F + 2, 40)},
	gas = {pos = p(20, F + 1, 3), at = p(8, F + 2, 10)},
	lake = {pos = p(8, F, 31), at = p(15, F + 1, 36)},
	hall = {pos = p(24, F + 1, -2), at = p(36, F + 2, -20)},
	top = {pos = p(0, 40, 0), at = p(10, 40, 10)},
}
local DARK_CENTRE = p(-23, F + 3, 36)
local DARK_TORCH = p(-20, F + 1, 40)
local CAGE = p(10, F + 1, 10)
local LAVA_SWIM = p(-18, F, -20)
local POISON_SWIM = p(5, F - 1, 29)

local function gas_row()
	for i = 0, 5 do G.add("row" .. i, {x = 2 + 4 * i, y = F + 2, z = 10, r = 2.5}) end
	G.add("lone", {x = 40, y = F + 2, z = 10, r = 2.5})
	-- Beside the lava pool (within reach of its east edge).
	G.add("lavafed", {x = -12, y = F + 2, z = -20, r = 2})
end

local built = false
local function build_room()
	local vm = core.get_voxel_manip()
	local e1, e2 = vm:read_from_map(SHELL_MIN, SHELL_MAX)
	local area = VoxelArea:new({MinEdge = e1, MaxEdge = e2})
	local data, param2 = vm:get_data(), vm:get_param2_data()
	for _, f in ipairs(fills()) do
		local cid = core.get_content_id(f.node)
		for z = f.minp.z, f.maxp.z do
			for y = f.minp.y, f.maxp.y do
				for x = f.minp.x, f.maxp.x do
					local i = area:index(x, y, z)
					data[i], param2[i] = cid, 0
				end
			end
		end
	end
	local torch = core.get_content_id("default:torch")
	for _, t in ipairs(ROOM_TORCHES) do
		local i = area:index(t.x, t.y, t.z)
		data[i], param2[i] = torch, 1
	end
	vm:set_data(data)
	vm:set_param2_data(param2)
	vm:write_to_map(true)
	gas_row()
	built = true
end

local function look_at(player, from, at)
	local dx, dy, dz = at.x - from.x, at.y - (from.y + 1.5), at.z - from.z
	player:set_look_horizontal(math.atan2(-dx, dz))
	player:set_look_vertical(-math.atan2(dy, math.sqrt(dx * dx + dz * dz)))
end

local function go(player, key)
	local spot = SPOTS[key] or SPOTS.lava
	player:set_pos({x = spot.pos.x, y = spot.pos.y + 0.05, z = spot.pos.z})
	look_at(player, spot.pos, spot.at)
end

-- ---- The scenario -------------------------------------------------------------------

local thread
local function wait(seconds)
	local t = 0
	while t < seconds do t = t + coroutine.yield() end
end
local function wait_for(fn, seconds)
	local t = 0
	while not fn() do
		if t >= seconds then return false end
		t = t + coroutine.yield()
	end
	return true
end
local function read_ack()
	local file = io.open(core.get_worldpath() .. "/r90hz_ack", "r")
	if not file then return "" end
	local text = file:read("*l") or ""
	file:close()
	return text
end
local function shot(name, before_ack)
	wait(SETTLE)
	log("SHOT %s", name)
	if before_ack then before_ack() end
	wait_for(function() return read_ack() == name end, 60)
end
local function player_ref() return core.get_player_by_name(NAME) end

local bursts = {}
G.on_burst = function(cloud, chain, hits)
	bursts[#bursts + 1] = {id = cloud.id, t = core.get_us_time() / 1e6, hits = hits}
	log("GAS burst %s chain %d hits [%s]", tostring(cloud.id), chain.bursts, table.concat(hits, ","))
end
local function bursts_of(id)
	local list = {}
	for _, b in ipairs(bursts) do if b.id == id then list[#list + 1] = b end end
	return list
end

local function submit(player, formname, fields)
	for _, fn in ipairs(core.registered_on_player_receive_fields) do
		if fn(player, formname, fields) then return end
	end
end

local function heal(player)
	player:set_hp(player:get_properties().hp_max, {type = "set_hp", from = "mod"})
end

local function scenario()
	-- The character.
	wait_for(function()
		local player = player_ref()
		return player and grug_core.world_preparation_status().ready and
			player:get_meta():get_string("grug_classes:arriving") == ""
	end, 120)
	local player = player_ref()
	if not grug_classes.get_class(player) then
		submit(player, "", {faction_accord = "Accord"})
		submit(player, "", {race_dwarf = "Dwarf"})
		submit(player, "", {class_warrior = "Warrior"})
		submit(player, "", {create_character = "Create"})
		wait(1)
	end
	core.close_formspec(NAME, "")
	grug_xp.set_xp(player, grug_xp.xp_for_level(60))
	wait(1)
	player = player_ref()
	local hp_max = player:get_properties().hp_max
	log("READY level %d hp_max %d faction %s", grug_xp.get_level(player), hp_max,
		tostring(grug_core.get_player_faction(NAME)))

	-- The room.
	local done = false
	core.emerge_area(vector.subtract(CHUNK_MIN, 16), vector.add(CHUNK_MAX, 16),
		function(_, _, remaining) if remaining == 0 then done = true end end)
	check(wait_for(function() return done end, 150), "the room's chunk emerged")
	local t0 = core.get_us_time()
	build_room()
	log("room written in %d ms", (core.get_us_time() - t0) / 1000)
	player:set_physics_override({speed = 0, jump = 0})
	go(player, "lava")
	wait(3)

	-- Light and mood.
	check(nether.place_at(player:get_pos()) == "nether", "the room is the Nether")
	check(wait_for(function() return grug_core.get_atmosphere(NAME) == "nether" end, 4),
		"the Nether's mood applies (" .. tostring(grug_core.get_atmosphere(NAME)) .. ")")
	for _, tod in ipairs({0.5, 0}) do
		local light = core.get_node_light(DARK_CENTRE, tod)
		check(light == 0, ("the sealed chamber is dark at time %.1f (light %s)"):format(tod, tostring(light)))
	end
	local beside = core.get_node_light(p(-13, F + 1, -20), 0.5)
	check(beside and beside >= 11, "beside the lava the light is " .. tostring(beside))
	shot("lava")

	-- The lava-fed cloud bursts again each time it has grown back.
	check(wait_for(function() return #bursts_of("lavafed") >= 2 end, 75),
		"the cloud beside the lava burst twice")
	local fed = bursts_of("lavafed")
	if #fed >= 2 then log("lavafed rhythm %.1f s", fed[2].t - fed[1].t) end

	-- Darkness, then a torch by the player's hand.
	go(player, "dark")
	shot("dark")
	local placed = core.place_node(DARK_TORCH, {name = "default:torch"}, player)
	local node = core.get_node(DARK_TORCH)
	check(placed and node.name == "default:torch", "the player placed a torch (" .. node.name .. ")")
	check(not core.is_protected(DARK_TORCH, NAME), "the player may dig the torch (anyone may)")
	check(core.is_protected(p(-20, F, 40), NAME), "the rock under it stays refused (ZONE's rule)")
	log("the rock's hint: %s", tostring(grug_core.protection_hint(p(-20, F, 40), NAME)))
	check(core.is_protected(p(-21, F + 1, 40), NAME), "an air cell outside the torch seam stays refused")
	wait(1)
	local lit = core.get_node_light(p(-20, F + 2, 40), 0.5)
	check(lit and lit >= 11, "the torch lights its cell's neighbour: " .. tostring(lit))
	shot("torch")
	-- core.node_dig, not core.dig_node: grug_abilities' on_dig wrapper asks the
	-- client's held dig button and aim, which a script has not got.
	local inv = player_ref():get_inventory()
	local torches = inv:contains_item("main", "default:torch 11")
	local dug = core.node_dig(DARK_TORCH, core.get_node(DARK_TORCH), player_ref())
	check(dug and core.get_node(DARK_TORCH).name == "air", "the player digs the torch away")
	check(not torches and inv:contains_item("main", "default:torch 11"),
		"and gets it as an ordinary dig gives it")

	-- Gas: the idle row, then a torch in the first cloud.
	go(player, "gas")
	local zombie = core.add_entity(CAGE, "grug_mobs:zombie")
	local ent = zombie and zombie:get_luaentity()
	wait(1)
	local zombie_before = ent and ent.health
	log("zombie health %s", tostring(zombie_before))
	shot("gas_idle")
	local before = #bursts
	shot("gas_burst", function()
		core.after(0.9, function()
			local p0 = p(2, F + 1, 12)
			local ok = core.place_node(p0, {name = "default:torch"}, player_ref())
			log("torch into the first cloud: %s, %d lit", tostring(ok), 0)
		end)
	end)
	wait_for(function() return not G.state.pending[1] end, 10)
	local row_bursts = 0
	for index = before + 1, #bursts do
		if bursts[index].id:find("^row") then row_bursts = row_bursts + 1 end
	end
	check(row_bursts == 6, "the chain burst the six row clouds once each (" .. row_bursts .. ")")
	check(#bursts_of("lone") == 0, "the lone cloud never caught")
	if ent and zombie_before then
		-- (Round 90 FIGHT, the user's ruling 13: gas hurts players only)
		check(ent.health == zombie_before, ("the caged mob is untouched: %s -> %s"):format(
			tostring(zombie_before), tostring(ent.health)))
	end
	check(core.get_node(CAGE).name == "air" and core.get_node(p(9, F + 1, 9)).name == "default:glass",
		"the burst left the terrain as it was")
	if zombie then zombie:remove() end

	-- Lava and poison on a swimmer (the player, healed between).
	player:set_physics_override({speed = 1, jump = 1})
	heal(player)
	player:set_pos(LAVA_SWIM)
	local hp0 = player:get_hp()
	wait(1.6)
	local lost = hp0 - player:get_hp()
	player:set_pos(SPOTS.lava.pos)
	check(lost == math.ceil(hp_max * 0.2) or lost == 2 * math.ceil(hp_max * 0.2),
		("Nether lava costs 20 %% a tick: %d of %d"):format(lost, hp_max))
	heal(player)
	player:set_pos(POISON_SWIM)
	hp0 = player:get_hp()
	wait(3.2)
	lost = hp0 - player:get_hp()
	local share = math.ceil(hp_max * 0.05)
	check(lost >= 3 * share and lost <= 4 * share, ("poison water costs 5 %% a second: %d in 3.2 s (%d a tick)"):format(lost, share))
	heal(player)

	-- The boat: gas keeps the rider seated, an attack throws them out.
	player:get_meta():set_int("grug_mounts:water_tier", 5)
	go(player, "lake")
	wait(1.5)
	local ok, msg = grug_mounts.mount(player_ref(), 5)
	check(ok, "the boat floats on poison water: " .. tostring(msg))
	wait(1)
	player = player_ref()
	check(grug_mounts.is_mounted(player), "the rider is seated")
	hp0 = player:get_hp()
	wait(2)
	check(player:get_hp() == hp0, "the seated rider takes nothing from the poison")
	G.add("boat", {x = 8, y = F + 1, z = 31, r = 2.5})
	G.ignite_at(p(8, F + 1, 31))
	wait(1)
	check(grug_mounts.is_mounted(player), "a gas burst keeps the boat's rider seated")
	check(hp0 - player:get_hp() == math.ceil(hp_max * 0.25),
		("the burst cost 25 %%: %d"):format(hp0 - player:get_hp()))
	G.remove("boat")
	shot("boat")
	local attacker = core.add_entity(p(8, F + 2, 33), "grug_mobs:zombie")
	if attacker then
		player:punch(attacker, 1, {full_punch_interval = 1, damage_groups = {fleshy = 5}})
		wait(0.5)
		check(not grug_mounts.is_mounted(player), "an attack throws the rider out")
		attacker:remove()
	end
	heal(player)

	-- The arrival hall's mood, then back above the band.
	nether.set_hall(HALL_BOX)
	go(player, "hall")
	check(wait_for(function() return grug_core.get_atmosphere(NAME) == "nether_hall" end, 4),
		"the hall's mood applies (" .. tostring(grug_core.get_atmosphere(NAME)) .. ")")
	shot("hall")
	go(player, "top")
	check(wait_for(function() return grug_core.get_atmosphere(NAME) ~= "nether" and
		grug_core.get_atmosphere(NAME) ~= "nether_hall" end, 4),
		"above the band the Nether's mood ends (" .. tostring(grug_core.get_atmosphere(NAME)) .. ")")

	-- Costs (comparison figures; one call each, many times).
	local n = 200
	local t = core.get_us_time()
	for _ = 1, n do G.burst({x = 40, y = F + 2, z = 10, r = 2.5}) end
	log("COST burst %.1f us", (core.get_us_time() - t) / n)
	t = core.get_us_time()
	for _ = 1, n do grug_nether.gas_chain.near(G.state, p(10, F + 1, 4), G.LOOK_RADIUS, G.LOOK_LIMIT) end
	log("COST near %.1f us (%d clouds)", (core.get_us_time() - t) / n, G.count())
	t = core.get_us_time()
	for _ = 1, n do core.find_node_near(p(10, F + 2, 10), 4, {"group:igniter", "group:torch"}, true) end
	log("COST fire check %.1f us", (core.get_us_time() - t) / n)
	log("shutdown")
	core.request_shutdown("probe done", false, 0)
end

if AUTO then
	core.register_globalstep(function(dtime)
		if not thread then
			if not player_ref() then return end
			thread = coroutine.create(scenario)
		end
		if coroutine.status(thread) == "dead" then return end
		local ok, err = coroutine.resume(thread, dtime)
		if not ok then
			log("SCENARIO ERROR %s", debug.traceback(thread, tostring(err)))
			log("shutdown")
			core.request_shutdown("probe failed", false, 0)
		end
	end)
end

-- ---- For a person in the room --------------------------------------------------------

core.register_chatcommand("hz", {
	params = "go <lava|dark|gas|lake|hall> | gas | torch | boat",
	description = "Round 90 hazard probe: the Nether test room and its hazards",
	privs = {server = true},
	func = function(name, param)
		local player = core.get_player_by_name(name)
		if not player then return false, "in game only" end
		local args = param:split(" ")
		local cmd = args[1] or "go"
		if cmd == "go" then
			if not built then
				core.chat_send_player(name, "Building the room (emerging the chunk)...")
				core.emerge_area(vector.subtract(CHUNK_MIN, 16), vector.add(CHUNK_MAX, 16),
					function(_, _, remaining)
						if remaining == 0 then
							build_room()
							local pl = core.get_player_by_name(name)
							if pl then go(pl, args[2]) end
						end
					end)
				return true, "Emerging"
			end
			if args[2] == "hall" then nether.set_hall(HALL_BOX) end
			go(player, args[2])
			return true, "Going to " .. (args[2] or "lava")
		elseif cmd == "gas" then
			gas_row()
			return true, "Gas clouds back; a torch in the westmost cloud (x 2) lights the row"
		elseif cmd == "torch" then
			player:get_inventory():add_item("main", "default:torch 20")
			return true, "20 torches"
		elseif cmd == "boat" then
			player:get_meta():set_int("grug_mounts:water_tier", 5)
			go(player, "lake")
			core.after(1, function()
				local pl = core.get_player_by_name(name)
				if pl then core.chat_send_player(name, "boat: " .. tostring(grug_mounts.mount(pl, 5))) end
			end)
			return true, "To the lake"
		end
		return false, "unknown sub-command"
	end,
})
