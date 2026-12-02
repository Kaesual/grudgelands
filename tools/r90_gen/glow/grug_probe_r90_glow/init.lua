-- Disposable Round 90 GEN2 capture probe (never shipped), staged by
-- tools/r90_gen/glow/capture.sh through tools/luanti_headless.sh PROBE=. With
-- r90gl_auto = true it takes one real client to three places of this world's Nether (the
-- same places at every density: the glow changes no other node): a large cavern, a way's
-- mouth seen from its cavern, a stairwell's entrance seen from its upper cavern. At each
-- it logs "SHOT <name>" in the dark (only the layout's light: the lava's and the glowing
-- rock's), then sets one ordinary torch on the floor beside the camera, logs "SHOT
-- <name>_torch" and takes the torch away again; each shot waits for <world>/r90gl_ack.
-- It logs the glowing nodes within 16 nodes of each camera and the light at its feet.
local P = "[r90gl] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r90gl_auto", false)
local SETTLE = tonumber(core.settings:get("r90gl_settle") or "") or 6
local nether = grug_mapgen.nether
local R = dofile(core.get_modpath("grug_mapgen") .. "/nether/raster.lua")(grug_core.nether)
local GLOW = "grug_nether:glowing_brimstone"

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function p(x, y, z) return {x = x, y = y, z = z} end

local L = nether.layout
local spots = {}
if L then
	local by = {}
	for _, s in ipairs(L.sites) do by[s.id] = s end
	local function dome_of(s)
		for _, sh in ipairs(L.shapes) do if sh.t == "dome" and sh.owners[1] == s.id then return sh end end
	end
	local function lvl(s, x, z)
		local sh = dome_of(s)
		return s.y + (sh and R.dome_level(sh, x, z) or 0)
	end
	local function dry(s)
		return s.kind == "cavern" and not s.channel and (s.type == "statue_gallery" or
			s.type == "plain" or s.type == "worm_field")
	end
	-- 1. a large cavern: the widest dry one on the first three floors, seen from its rim
	-- across its centre along the diagonal its statues and worms leave free (+x +z)
	local big
	for _, s in ipairs(L.sites) do
		if dry(s) and s.k <= 3 and (not big or s.reach > big.reach) then big = s end
	end
	if big then
		local d = big.rmin - 3
		local cx, cz = math.floor(big.x + d * 0.7071 + 0.5), math.floor(big.z + d * 0.7071 + 0.5)
		spots[#spots + 1] = {name = "cavern", pos = p(cx, lvl(big, cx, cz), cz),
			at = p(big.x - 6, lvl(big, big.x, big.z) + 3, big.z - 6)}
	end
	-- 2. a way's mouth: a dry floor way between two dry caverns, seen from the first
	-- cavern's centre side, 6 nodes in from the mouth
	for _, w in ipairs(L.ways) do
		if not spots.way and w.t == "floor" and not w.lava and by[w.a] and by[w.b] and dry(by[w.a]) and
				dry(by[w.b]) and by[w.a].k <= 3 then
			local s, o = by[w.a], by[w.b]
			local ux, uz = 0, 0
			if w.axis == "x" then ux = o.x > s.x and 1 or -1 else uz = o.z > s.z and 1 or -1 end
			local gap = (w.axis == "x" and math.abs(o.x - s.x) or math.abs(o.z - s.z)) - s.reach - o.reach
			if gap >= 4 then
				local d = math.max(0, s.rmin - 9)
				local cx, cz = s.x + ux * d, s.z + uz * d
				local mx, mz = s.x + ux * (s.rmin + 2), s.z + uz * (s.rmin + 2)
				spots[#spots + 1] = {name = "way", pos = p(cx, lvl(s, cx, cz), cz),
					at = p(mx, lvl(s, s.x + ux * (s.rmin - 2), s.z + uz * (s.rmin - 2)) + 1, mz)}
				spots.way = true
			end
		end
	end
	-- 3. a stairwell: its entrance seen from its upper cavern
	for _, w in ipairs(L.ways) do
		if not spots.well and w.t == "ramp" then
			local up = by[w.a]
			if by[w.b].k < up.k then up = by[w.b] end
			if up.k <= 3 and dry(up) then
				local e
				for _, sh in ipairs(L.shapes) do
					if sh.t == "capsule" and sh.edge == w.id and (sh.x1 - up.x) ^ 2 + (sh.z1 - up.z) ^ 2 <
							(up.reach) ^ 2 and math.abs(sh.y1 - up.y) <= 1 then e = sh end
				end
				if e then
					local dx, dz = e.x2 - up.x, e.z2 - up.z
					local d = math.sqrt(dx * dx + dz * dz)
					local cx, cz = math.floor(up.x - dx / d * 3 + 0.5), math.floor(up.z - dz / d * 3 + 0.5)
					spots[#spots + 1] = {name = "stairwell", pos = p(cx, lvl(up, cx, cz), cz),
						at = p(e.x2, up.y, e.z2)}
					spots.well = true
				end
			end
		end
	end
end

local function look_at(player, from, at)
	local dx, dy, dz = at.x - from.x, at.y - (from.y + 1.5), at.z - from.z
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
	local file = io.open(core.get_worldpath() .. "/r90gl_ack", "r")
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
local function emerge(pos, r)
	local done = false
	core.emerge_area(vector.subtract(pos, r), vector.add(pos, r), function(_, _, remaining)
		if remaining == 0 then done = true end
	end)
	wait_for(function() return done end, 120)
end
-- a standing cell at or near pos (the relief moves the floor by a few levels)
local function ground(pos)
	for r = 0, 4 do
		for dz = -r, r do
			for dx = -r, r do
				if math.max(math.abs(dx), math.abs(dz)) == r then
					for _, dy in ipairs({0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5}) do
						local q = p(pos.x + dx, pos.y + dy, pos.z + dz)
						local below = core.registered_nodes[core.get_node(p(q.x, q.y - 1, q.z)).name]
						if core.get_node(q).name == "air" and core.get_node(p(q.x, q.y + 1, q.z)).name == "air" and
								below and below.walkable then
							return q
						end
					end
				end
			end
		end
	end
	return pos
end
local function shot(player, s, name)
	-- (the game's own HUD off: only the cave in the picture)
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false, chat = false})
	for id in pairs(player:hud_get_all() or {}) do player:hud_remove(id) end
	player:set_pos({x = s.pos.x + 0.5, y = s.pos.y + 0.05, z = s.pos.z + 0.5})
	look_at(player, s.pos, s.at)
	wait(SETTLE)
	look_at(player, s.pos, s.at)
	local near = core.find_nodes_in_area(vector.subtract(s.pos, 16), vector.add(s.pos, 16), {GLOW})
	log("SHOT %s at %d,%d,%d (light %s, %d glowing nodes within 16)", name, s.pos.x, s.pos.y, s.pos.z,
		tostring(core.get_node_light(s.pos)), #near)
	wait_for(function() return read_ack() == name end, 60)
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
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false})
	log("spots %d", #spots)
	for _, s in ipairs(spots) do
		emerge(s.pos, 40)
		s.pos = ground(s.pos)
		shot(player, s, s.name)
		-- one torch on the floor a node in front of the camera and to its side
		local dx, dz = s.at.x - s.pos.x, s.at.z - s.pos.z
		local d = math.sqrt(dx * dx + dz * dz)
		local t = ground(p(math.floor(s.pos.x + dx / d * 2 - dz / d + 0.5), s.pos.y,
			math.floor(s.pos.z + dz / d * 2 + dx / d + 0.5)))
		core.set_node(t, {name = "default:torch", param2 = 1})
		shot(player, s, s.name .. "_torch")
		core.remove_node(t)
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
			core.request_shutdown("probe failed", false, 0)
		end
	end)
end
