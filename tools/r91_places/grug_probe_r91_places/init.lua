-- Disposable Round 91 PLACES capture probe (never shipped), staged by
-- tools/r91_places/capture.sh through tools/luanti_headless.sh PROBE=. With r91places_auto =
-- true it takes one real client to the first place of each kind of this world's Nether
-- (grug_mapgen.nether.placements.pois) and to the altar's plateau, and logs "SHOT <name>" at
-- each view, waiting for <world>/r91places_ack: from the place's cavern behind its head
-- toward the head (a bridge: from a span's end toward its islet), the plateau across its
-- crown toward the altar. Before the shots it compares each place's box with the generator's
-- own nodes (grug_mapgen.nether.expected: the census), and it reads the place's interactable
-- by its node (the Ember Waystone's the generator's since fix round 1) and the light at its
-- front cell. Fix round 1 (the user's floor glow): two ordinary caverns too, the first two
-- plains without a place (from the hall outward in the layout's order) whose floor holds two
-- or more glowing nodes a player can stand on, from their edge toward their centre.
local P = "[r91places] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r91places_auto", false)
local SETTLE = tonumber(core.settings:get("r91places_settle") or "") or 6
local nether = grug_mapgen.nether

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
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
	local file = io.open(core.get_worldpath() .. "/r91places_ack", "r")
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
-- the feet row over a walkable node in column (x, z) near y0, or y0
local function ground(x, y0, z)
	for y = y0 + 5, y0 - 6, -1 do
		local here, below = core.get_node({x = x, y = y, z = z}), core.get_node({x = x, y = y - 1, z = z})
		local def = core.registered_nodes[below.name]
		if here.name == "air" and def and def.walkable then return y end
	end
	return y0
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
-- a box's nodes against the generator's
local function census(b0, b1)
	local vm = core.get_voxel_manip()
	local e0, e1 = vm:read_from_map(b0, b1)
	local data, p2 = vm:get_data(), vm:get_param2_data()
	local want, wp2 = {}, {}
	nether.expected(e0, e1, want, wp2, b0, b1)
	local area = VoxelArea:new({MinEdge = e0, MaxEdge = e1})
	local differ, n = 0, 0
	for z = b0.z, b1.z do
		for y = b0.y, b1.y do
			for x = b0.x, b1.x do
				local i = area:index(x, y, z)
				n = n + 1
				if data[i] ~= want[i] or (p2[i] or 0) ~= (wp2[i] or 0) then differ = differ + 1 end
			end
		end
	end
	return n, differ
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
	local done = {}
	local list = {}
	for _, po in ipairs(nether.placements.pois or {}) do
		if not done[po.kind] then done[po.kind] = true; list[#list + 1] = po end
	end
	local total_n, total_differ = 0, 0
	for _, po in ipairs(list) do
		local s = nether.site(po.site)
		local r = s.reach + 3
		local b0 = {x = math.floor(s.x - r), y = s.y - 8, z = math.floor(s.z - r)}
		local b1 = {x = math.floor(s.x + r), y = s.y + 10, z = math.floor(s.z + r)}
		local t0 = core.get_us_time()
		emerge(b0, b1)
		local n, differ = census(b0, b1)
		total_n, total_differ = total_n + n, total_differ + differ
		log("census %s %s %s: %d nodes, %d differ from the generator's (emerged in %.1f s)", po.kind, po.form, po.id,
			n, differ, (core.get_us_time() - t0) / 1e6)
		local head = po.pos
		local from, to
		if po.kind == "bone_bridge" then
			local d = po.spots.deck[1]
			from = {x = math.floor((d.from.x + d.to.x * 2) / 3 + 0.5), y = d.from.y, z = math.floor((d.from.z + d.to.z * 2) / 3 + 0.5)}
			from.y = ground(from.x, from.y, from.z) + 1
			to = {x = po.spots.islet.x, y = po.spots.islet.y, z = po.spots.islet.z}
		else
			local back = math.max(3, (s.rmin or 7) - 3)
			local fx, fz = math.floor(s.x - po.axis.x * back + 0.5), math.floor(s.z - po.axis.z * back + 0.5)
			from = {x = fx, y = ground(fx, s.y, fz) + 1, z = fz}
			to = {x = head.x, y = head.y, z = head.z}
		end
		-- the interactable by its node, the light at its front cell; the place's glowing floor
		for name, sp in pairs(po.spots) do
			if type(sp) == "table" and sp.front then
				log("node %s %s at %d,%d,%d: %s; light at its front cell %s", po.kind, name, sp.x, sp.y, sp.z,
					core.get_node(sp).name, tostring(core.get_node_light(sp.front)))
			end
		end
		local glows = 0
		for _, q in ipairs(po.spots.glow or {}) do
			if core.get_node({x = q.x, y = q.y - 1, z = q.z}).name == "grug_nether:glowing_brimstone" then glows = glows + 1 end
		end
		log("glow %s: %d of %d glowing floor nodes stand; light at its pos %s", po.kind, glows, #(po.spots.glow or {}),
			tostring(core.get_node_light(po.pos)))
		shot(player, "shot_" .. po.kind, from, to)
	end
	log("census places: %d nodes, %d differ", total_n, total_differ)
	-- two ordinary caverns with a glowing floor
	local placed = {}
	for _, po in ipairs(nether.placements.pois or {}) do placed[po.site] = true end
	local taken = 0
	for _, pk in ipairs(nether.placements.packs or {}) do
		local s = nether.site(pk.site)
		if taken < 2 and s and s.type == "plain" and not placed[s.id] and not s.channel and not s.altar then
			placed[s.id] = true
			local r = s.reach + 1
			emerge({x = math.floor(s.x - r), y = s.y - 8, z = math.floor(s.z - r)},
				{x = math.floor(s.x + r), y = s.y + 10, z = math.floor(s.z + r)})
			local found = core.find_nodes_in_area({x = math.floor(s.x - r), y = s.y - 7, z = math.floor(s.z - r)},
				{x = math.floor(s.x + r), y = s.y + 6, z = math.floor(s.z + r)}, {"grug_nether:glowing_brimstone"})
			local floor_n = 0
			for _, q in ipairs(found) do
				if core.get_node({x = q.x, y = q.y + 1, z = q.z}).name == "air" and
						core.get_node({x = q.x, y = q.y + 2, z = q.z}).name == "air" then
					floor_n = floor_n + 1
				end
			end
			if floor_n >= 2 then
				taken = taken + 1
				local back = math.max(3, (s.rmin or 7) - 2)
				local fx, fz = math.floor(s.x - back + 0.5), math.floor(s.z + 0.5)
				local from = {x = fx, y = ground(fx, s.y, fz) + 1, z = fz}
				local cx, cz = math.floor(s.x + 0.5), math.floor(s.z + 0.5)
				local to = {x = cx, y = ground(cx, s.y, cz), z = cz}
				log("cavern %d (floor %d, r %.1f): %d glowing nodes a player can stand on; light at its centre %s",
					s.id, s.k, s.r or 0, floor_n, tostring(core.get_node_light(to)))
				shot(player, "shot_cavern_" .. taken, from, to)
			end
		end
	end
	local A = nether.altar
	if A then
		local function at(u, v, dy)
			return {x = A.centre.x + u * A.axis.x - v * A.axis.z, y = A.centre.y + (dy or 0),
				z = A.centre.z + u * A.axis.z + v * A.axis.x}
		end
		emerge({x = A.box.min.x - 4, y = A.centre.y - 8, z = A.box.min.z - 4},
			{x = A.box.max.x + 4, y = A.centre.y + 18, z = A.box.max.z + 4})
		local n, differ = census({x = A.box.min.x, y = A.centre.y - 4, z = A.box.min.z},
			{x = A.box.max.x, y = A.centre.y + 8, z = A.box.max.z})
		log("census the altar's hall: %d nodes, %d differ; the altar's node %s; plateau light: centre %s, " ..
			"middle ring %s, rim %s", n, differ, core.get_node(A.node).name, tostring(core.get_node_light(at(0, 0, 2))),
			tostring(core.get_node_light(at(7, 0, 1))), tostring(core.get_node_light(at(-11, 3, 0))))
		shot(player, "shot_plateau", at(-12, -3, 0), at(6, 1, 2))
	end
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
			core.request_shutdown("probe done", false, 0)
		end
	end)
end
