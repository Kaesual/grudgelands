-- Disposable Round 91 HALL capture probe (never shipped), staged by tools/r91_hall/capture.sh
-- through tools/luanti_headless.sh PROBE=. With r91hall_auto = true it takes one real client
-- into the altar's long hall of this world's Nether (grug_mapgen.nether.altar) and logs
-- "SHOT <name>" at three views, each waiting for <world>/r91hall_ack: from the beach's return
-- point along the path to the plateau ("beach"), from the plateau's crown back along the path
-- ("plateau"), from the crown toward the altar and the landing ("altar"). It logs the light at
-- each camera's feet, and the hall's nodes against the generator's own (every node of the
-- hall's box: the census the measuring probe makes elsewhere).
local P = "[r91hall] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91hall_auto", false)
local SETTLE = tonumber(core.settings:get("r91hall_settle") or "") or 6
local nether = grug_mapgen.nether
local A = nether and nether.altar

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function p(x, y, z) return {x = x, y = y, z = z} end
-- world position of hall coordinates (u along the axis from the beach, v across)
local function at(u, v, dy)
	return p(A.centre.x + u * A.axis.x - v * A.axis.z, A.centre.y + (dy or 0),
		A.centre.z + u * A.axis.z + v * A.axis.x)
end

local function look_at(player, from, to)
	local dx, dy, dz = to.x - from.x, to.y - (from.y + 1.5), to.z - from.z
	player:set_look_horizontal(math.atan2(-dx, dz))
	player:set_look_vertical(-math.atan2(dy, math.sqrt(dx * dx + dz * dz)))
end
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
	local file = io.open(core.get_worldpath() .. "/r91hall_ack", "r")
	if not file then return "" end
	local text = file:read("*l") or ""
	file:close()
	return text
end
local function player_ref() return core.get_player_by_name(NAME) end
local function submit(player, formname, fields)
	for _, fn in ipairs(core.registered_on_player_receive_fields) do
		if fn(player, formname, fields) then return end
	end
end
local function emerge(p0, p1)
	local done = false
	core.emerge_area(p0, p1, function(_, _, remaining)
		if remaining == 0 then done = true end
	end)
	wait_for(function() return done end, 240)
end
local function shot(player, name, pos, to)
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false, chat = false})
	for id in pairs(player:hud_get_all() or {}) do player:hud_remove(id) end
	player:set_pos({x = pos.x + 0.5, y = pos.y + 0.05, z = pos.z + 0.5})
	look_at(player, pos, to)
	wait(SETTLE)
	look_at(player, pos, to)
	log("SHOT %s at %d,%d,%d (light %s)", name, pos.x, pos.y, pos.z, tostring(core.get_node_light(pos)))
	wait_for(function() return read_ack() == name end, 60)
end

-- the hall's nodes against the generator's (grug_mapgen.nether.expected over its box)
local function census()
	local b0 = {x = A.box.min.x - 4, y = A.centre.y - 8, z = A.box.min.z - 4}
	local b1 = {x = A.box.max.x + 4, y = A.centre.y + 18, z = A.box.max.z + 4}
	local vm = core.get_voxel_manip()
	local e0, e1 = vm:read_from_map(b0, b1)
	local data, p2 = vm:get_data(), vm:get_param2_data()
	local want, wp2 = {}, {}
	nether.expected(e0, e1, want, wp2, b0, b1)
	local area = VoxelArea:new({MinEdge = e0, MaxEdge = e1})
	local differ, n, lava = 0, 0, 0
	local c_lava = core.get_content_id("grug_nether:lava")
	for z = b0.z, b1.z do
		for y = b0.y, b1.y do
			for x = b0.x, b1.x do
				local i = area:index(x, y, z)
				n = n + 1
				if data[i] ~= want[i] or (p2[i] or 0) ~= (wp2[i] or 0) then differ = differ + 1 end
				if data[i] == c_lava then lava = lava + 1 end
			end
		end
	end
	log("census box %d nodes, %d differ from the generator's, %d lava", n, differ, lava)
end

local function scenario()
	wait_for(function()
		local player = player_ref()
		return player and grug_core.world_preparation_status().ready and
			player:get_meta():get_string("grug_classes:arriving") == ""
	end, 180)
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
	player:set_armor_groups({immortal = 1})
	if not A then
		log("no altar's hall in the layout")
		log("shutdown")
		core.request_shutdown("probe done", false, 0)
		return
	end
	local bx, bz = A.beach.x, A.beach.z
	local lo = {x = math.min(A.box.min.x, bx) - 24, y = A.centre.y - 16, z = math.min(A.box.min.z, bz) - 24}
	local hi = {x = math.max(A.box.max.x, bx) + 24, y = A.centre.y + 30, z = math.max(A.box.max.z, bz) + 24}
	local t0 = core.get_us_time()
	emerge(lo, hi)
	log("emerged the hall in %.1f s", (core.get_us_time() - t0) / 1e6)
	census()
	local crown = at(-2, 0, 2)
	shot(player, "beach", A.beach, at(0, 0, 4))
	shot(player, "plateau", crown, at(-40, 0, 1))
	shot(player, "altar", at(-3, 2, 2), at(16, 0, 1))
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
