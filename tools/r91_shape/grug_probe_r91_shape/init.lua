-- Disposable Round 91 SHAPE capture probe (never shipped), staged by tools/r91_shape/capture.sh
-- through tools/luanti_headless.sh PROBE=. With r91shape_auto = true it takes one real client
-- into the altar's long hall of this world's Nether (grug_mapgen.nether.altar) and onto the
-- layout's first Bone Bridge no mini-boss holds, and logs "SHOT <name>" at each view, waiting for
-- <world>/r91shape_ack: the hall from the beach's return point, from the path's middle (toward
-- the plateau, and up at the side wall and the vault), from the plateau's crown back along the
-- path and up at the vault; the bridge along a span toward its islet, over a corner where a
-- span leaves the islet, over the islet. Each view twice: as the player sees it, and
-- brightened ("_lit": the player's static light curve lifted, Luanti 5.18, so the rock's shape
-- shows; not the game's look). The camera floats where a view needs height (no gravity). It
-- logs the light at each camera, and the hall's and the bridge's nodes against the
-- generator's own (the census), and the rails' and ribs' count.
local P = "[r91shape] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91shape_auto", false)
local SETTLE = tonumber(core.settings:get("r91shape_settle") or "") or 6
local nether = grug_mapgen.nether
local A = nether and nether.altar
local floor = math.floor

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
	local file = io.open(core.get_worldpath() .. "/r91shape_ack", "r")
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
-- the brightened light curve (a node at light 0 drawn at 80 of 255)
local LIT = {80, 92, 104, 116, 128, 140, 152, 164, 176, 188, 200, 212, 224, 236, 246, 255}
local function shot(player, name, pos, to)
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false, chat = false})
	for id in pairs(player:hud_get_all() or {}) do player:hud_remove(id) end
	for _, lit in ipairs({false, true}) do
		player:set_lighting({static = {light_curve = lit and LIT or {}}})
		player:set_pos({x = pos.x + 0.5, y = pos.y + 0.05, z = pos.z + 0.5})
		look_at(player, pos, to)
		wait(SETTLE)
		look_at(player, pos, to)
		local n = name .. (lit and "_lit" or "")
		log("SHOT %s at %d,%d,%d (light %s)", n, pos.x, pos.y, pos.z, tostring(core.get_node_light(pos)))
		wait_for(function() return read_ack() == n end, 60)
	end
	player:set_lighting({static = {light_curve = {}}})
end

-- a box's nodes against the generator's (grug_mapgen.nether.expected)
local function census(what, b0, b1)
	local vm = core.get_voxel_manip()
	local e0, e1 = vm:read_from_map(b0, b1)
	local data, p2 = vm:get_data(), vm:get_param2_data()
	local want, wp2 = {}, {}
	nether.expected(e0, e1, want, wp2, b0, b1)
	local area = VoxelArea:new({MinEdge = e0, MaxEdge = e1})
	local differ, n = 0, 0
	local count = {}
	for z = b0.z, b1.z do
		for y = b0.y, b1.y do
			for x = b0.x, b1.x do
				local i = area:index(x, y, z)
				n = n + 1
				if data[i] ~= want[i] or (p2[i] or 0) ~= (wp2[i] or 0) then differ = differ + 1 end
				local name = core.get_name_from_content_id(data[i])
				count[name] = (count[name] or 0) + 1
			end
		end
	end
	log("census %s box %d nodes, %d differ from the generator's; lava %d, rails %d, ribs %d", what, n, differ,
		count["grug_nether:lava"] or 0, count["grug_nether:bone_rail"] or 0, count["grug_nether:bone_rib"] or 0)
end

-- the floor's first walking row over (x, y0, z): the feet row
local function ground(x, y0, z)
	for y = y0 + 6, y0 - 8, -1 do
		local below = core.get_node(p(x, y - 1, z)).name
		local def = core.registered_nodes[below]
		if def and def.walkable and core.get_node(p(x, y, z)).name == "air" then return y end
	end
	return y0
end

local function hall(player)
	local bx, bz = A.beach.x, A.beach.z
	local lo = {x = math.min(A.box.min.x, bx) - 30, y = A.centre.y - 16, z = math.min(A.box.min.z, bz) - 30}
	local hi = {x = math.max(A.box.max.x, bx) + 30, y = A.centre.y + 30, z = math.max(A.box.max.z, bz) + 30}
	local t0 = core.get_us_time()
	emerge(lo, hi)
	log("emerged the hall in %.1f s", (core.get_us_time() - t0) / 1e6)
	census("hall", {x = lo.x + 20, y = A.centre.y - 8, z = lo.z + 20}, {x = hi.x - 20, y = A.centre.y + 24, z = hi.z - 20})
	shot(player, "hall_beach", A.beach, at(0, 0, 4))
	shot(player, "hall_path", at(-30, 0, 0), at(0, 0, 6))
	shot(player, "hall_path_up", at(-30, 0, 0), at(-26, 11, 13))
	shot(player, "hall_plateau_back", at(-2, 0, 2), at(-40, 0, 7))
	shot(player, "hall_plateau_up", at(-2, 0, 2), at(8, 14, 19))
end

local function bridge(player)
	-- (one no mini-boss holds first: the Plumb Collector stands in the view)
	local po
	for _, q in ipairs(nether.placements.pois or {}) do
		if q.kind == "bone_bridge" and not q.boss and not po then po = q end
	end
	for _, q in ipairs(nether.placements.pois or {}) do
		if q.kind == "bone_bridge" and not po then po = q end
	end
	if not po then
		log("no Bone Bridge in the layout")
		return
	end
	local s = nether.site(po.site)
	local isl = po.spots.islet
	local r = s.reach + 4
	local b0 = {x = floor(s.x - r), y = s.y - 10, z = floor(s.z - r)}
	local b1 = {x = floor(s.x + r), y = s.y + 10, z = floor(s.z + r)}
	emerge(b0, b1)
	census("bridge " .. po.form .. " " .. po.id, b0, b1)
	local d = po.spots.deck[1]
	local ux, uz = d.to.x - d.from.x, d.to.z - d.from.z
	local len = math.sqrt(ux * ux + uz * uz)
	ux, uz = ux / len, uz / len
	-- along the first span toward the islet, two thirds out
	local fx, fz = floor(isl.x + ux * (isl.r + 6) + 0.5), floor(isl.z + uz * (isl.r + 6) + 0.5)
	local span = p(fx, ground(fx, isl.y, fz), fz)
	shot(player, "bridge_span", span, p(isl.x, isl.y, isl.z))
	-- over the corner where that span leaves the islet: floating 4 over the deck beside it
	local cx, cz = isl.x + ux * (isl.r + 1) - uz * 4, isl.z + uz * (isl.r + 1) + ux * 4
	local corner = p(floor(cx + 0.5), isl.y + 4, floor(cz + 0.5))
	shot(player, "bridge_corner", corner, p(isl.x + ux * isl.r, isl.y, isl.z + uz * isl.r))
	-- over the islet from its far side, floating 6 over it
	local ix, iz = floor(isl.x - ux * (isl.r + 3) + 0.5), floor(isl.z - uz * (isl.r + 3) + 0.5)
	shot(player, "bridge_islet", p(ix, isl.y + 6, iz), p(isl.x, isl.y, isl.z))
	log("bridge %s %s at %d,%d,%d, islet r %d, %d spans", po.form, po.id, isl.x, isl.y, isl.z, isl.r, #po.spots.deck)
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
	player:set_physics_override({gravity = 0})
	if not A then
		log("no altar's hall in the layout")
	else
		hall(player)
	end
	bridge(player)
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
