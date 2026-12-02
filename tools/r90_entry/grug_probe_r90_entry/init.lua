-- Disposable Round 90 ENTRY probe (never shipped), staged by
-- tools/r90_entry/engine.sh through tools/luanti_headless.sh PROBE=. With
-- r90en_auto = true it takes ONE real client through the Nether's entry on a
-- generated band and logs PASS / FAIL lines: the rift's portal placed by the
-- rift's own pass, the gate's refusals, the trip down to the hall and its
-- portal, a death below and the respawn in the hall, a reconnect below the
-- border (the script restarts the client on "RECONNECT"), the trip up, Return
-- Home from below, the combat refusal. "SHOT <name>" asks the script for a
-- screenshot; it answers with <world>/r90en_ack. The player's actions are the
-- game's own entry points: the gate's on_rightclick, ObjectRef:respawn,
-- grug_home.return_home.
local P = "[r90en] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r90en_auto", false)
local SETTLE = tonumber(core.settings:get("r90en_settle") or "") or 5
local PANE, PANE_HALL = "grug_nether_portal:pane", "grug_nether_portal:pane_hall"

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function check(ok, label)
	log("%s %s", ok and "PASS" or "FAIL", label)
	return ok
end
local function fmt(p) return p and ("%.2f,%.2f,%.2f"):format(p.x, p.y, p.z) or "nil" end

-- Every personal notice the portal gives, in the log.
local feed = grug_core.feed
local last_feed = {}
grug_core.feed = function(player, kind, text, key)
	if key == "nether_portal" then
		last_feed[player:get_player_name()] = text
		log("FEED %s", text)
	end
	return feed(player, kind, text, key)
end

-- The last form each player was shown (the waystones' list, to answer it).
local last_form = {}
local show_formspec = core.show_formspec
core.show_formspec = function(name, formname, fs)
	last_form[name] = {formname = formname, fs = fs}
	return show_formspec(name, formname, fs)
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
	local file = io.open(core.get_worldpath() .. "/r90en_ack", "r")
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
local function look_at(player, from, at)
	local dx, dy, dz = at.x - from.x, at.y - (from.y + 1.5), at.z - from.z
	player:set_look_horizontal(math.atan2(-dx, dz))
	player:set_look_vertical(-math.atan2(dy, math.sqrt(dx * dx + dz * dz)))
end
local function shot(name, from, at)
	local player = player_ref()
	-- held in place (no gravity) for the picture
	grug_core.hold_movement(player, "r90en_camera")
	player:set_pos(from)
	look_at(player, from, at)
	wait(SETTLE)
	look_at(player, from, at)
	log("SHOT %s from %s", name, fmt(from))
	wait_for(function() return read_ack() == name end, 60)
	grug_core.release_movement(player, "r90en_camera")
end
-- The feet on the first walkable full node down from y0 in column x, z.
local function ground_feet(x, z, y0)
	for y = y0, y0 - 60, -1 do
		local def = core.registered_nodes[core.get_node({x = x, y = y, z = z}).name]
		if def and def.walkable and (def.drawtype or "normal") == "normal" then
			return {x = x, y = y + 0.5, z = z}
		end
	end
	return {x = x, y = y0, z = z}
end
local function click(player, pos)
	core.registered_nodes[core.get_node(pos).name].on_rightclick(pos, core.get_node(pos), player)
end
local function in_combat(player) return grug_core.in_combat(player) end

local function scenario()
	wait_for(function()
		local player = player_ref()
		return player and grug_core.world_preparation_status().ready and
			player:get_meta():get_string("grug_classes:arriving") == ""
	end, 240)
	local player = player_ref()
	if not grug_classes.get_class(player) then
		submit(player, "", {faction_accord = "Accord"})
		submit(player, "", {race_dwarf = "Dwarf"})
		submit(player, "", {class_warrior = "Warrior"})
		submit(player, "", {create_character = "Create"})
		wait(1)
	end
	core.close_formspec(NAME, "")
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false})
	core.set_timeofday(0.5)
	local nether = grug_mapgen.nether
	check(nether.ready == true, "the Nether has a layout (record " .. tostring(nether.record) .. ")")

	-- ---- the rift's portal, placed by the rift's pass while a player is near
	local site = grug_mobs.rift_site()
	if not check(site ~= nil, "the rift's site") then return end
	local a = site.anchor
	log("anchor %s", fmt(a))
	emerge(a, 64)
	player:set_pos(ground_feet(a.x + 12, a.z + 12, a.y + 20))
	local record
	wait_for(function()
		record = grug_nether_portal.rift_record()
		return record ~= nil
	end, 120)
	if not check(record ~= nil, "the rift's portal placed by the rift's pass") then
		-- the ground the search saw, for a look offline: one line per z, x from -48
		local w = grug_nether_portal.rift_world(a)
		for dz = -48, 48 do
			local row = {}
			for dx = -48, 48 do
				local g = w.ground(a.x + dx, a.z + dz)
				row[#row + 1] = g == nil and "?" or (g == false and "x" or tostring(g - a.y))
			end
			log("GROUND %d %s", dz, table.concat(row, " "))
		end
		return
	end
	local b = record.base
	local dist = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
	log("rift portal base %s axis %s side %d, %.1f nodes from Isquarre's spot", fmt(b),
		record.axis, record.side, dist)
	check(dist >= 29.5 and dist <= 44.5, "the portal lies 30 to 44 nodes from his spot (rings on whole nodes)")
	local R = grug_nether_portal.rules
	local function front(d, l, h)
		return R.offset(b, record.axis, record.side, d, l or 0, h or 0)
	end
	check(core.get_node(b).name == PANE and core.get_node(front(0, 0, 3)).name ==
		"grug_nether_portal:keystone", "its pane and keystone stand in the world")
	local fr = front(R.FRONT)
	local front_feet = {x = fr.x, y = fr.y - 0.49, z = fr.z}

	-- the shots (nobody here may call him up yet: no quest)
	-- in front, level with the gate's foot (held in place, so in the air over a
	-- slope), and from Isquarre's spot over the crack
	local cam = front(8, 0, 0)
	local cg = ground_feet(cam.x, cam.z, cam.y + 12)
	shot("rift_portal", {x = cam.x, y = math.max(cg.y, b.y - 0.5) + 0.5, z = cam.z},
		{x = b.x, y = b.y + 1.2, z = b.z})
	local af = ground_feet(a.x, a.z, a.y + 6)
	shot("rift_portal_site", {x = a.x, y = af.y + 3, z = a.z}, {x = b.x, y = b.y + 1, z = b.z})

	-- ---- the gate
	player:set_pos(front_feet)
	wait(1)
	last_feed[NAME] = nil
	click(player, b)
	wait(1)
	check(last_feed[NAME] and last_feed[NAME]:find("level 60", 1, true) and
		last_feed[NAME]:find("Isquarre", 1, true), "level 1 without the quest: both named")
	check(vector.distance(player:get_pos(), front_feet) < 0.6 and not grug_home.is_pending(player),
		"refused: not moved, no trip")
	grug_xp.set_xp(player, grug_xp.xp_for_level(60))
	last_feed[NAME] = nil
	click(player, b)
	wait(1)
	check(last_feed[NAME] and last_feed[NAME]:find("Isquarre", 1, true) and
		not last_feed[NAME]:find("level"), "level 60 without the quest: the quest named")
	player:get_meta():set_string("grug_quests:state", core.serialize({active = {},
		completed = {accord_main_collector = true}, tracked = {}, hud = true}))
	check(grug_quests.quest_held(player, "accord_main_collector") == "completed", "the quest granted")
	grug_core.mark_in_combat(player, 5)
	last_feed[NAME] = nil
	click(player, b)
	wait(1)
	check(last_feed[NAME] == "Cannot travel in combat." and not grug_home.is_pending(player),
		"in combat: refused")
	wait(6)

	-- ---- the way up cannot be closed (fix round 1): a node placed in front,
	-- its floor dug, water flowing at it from beside, sand dropped from above
	local function pointed(under) return {type = "node", under = under,
		above = {x = under.x, y = under.y + 1, z = under.z}} end
	local f2 = front(2)
	local floor2 = {x = f2.x, y = f2.y - 1, z = f2.z}
	core.item_place_node(ItemStack("default:dirt"), player, pointed(floor2))
	check(core.get_node(f2).name == "air", "a node placed in front of the gate is refused (" ..
		core.get_node(f2).name .. ")")
	local floor_before = core.get_node(floor2).name
	core.node_dig(floor2, core.get_node(floor2), player)
	check(core.get_node(floor2).name == floor_before, "its floor is not dug (" ..
		core.get_node(floor2).name .. ")")
	check(core.is_protected(f2, NAME) and not core.is_protected(front(2, 4, 0), NAME),
		"the guard ends beside the approach")
	local beside = front(2, 3, 0)
	local beside_before = core.get_node(beside).name
	core.set_node(beside, {name = "default:water_source"})
	local sand_at = front(2, 0, 6)
	core.set_node(sand_at, {name = "default:sand"})
	core.check_for_falling(sand_at)
	wait(6)
	local wet, filled = 0, 0
	for d = 0, 3 do
		for l = -2, 2 do
			for h = -1, 2 do
				local n = core.get_node(front(d, l, h)).name
				if n:find("water", 1, true) then wet = wet + 1 end
				if n == "default:sand" then filled = filled + 1 end
			end
		end
	end
	check(wet == 0, "water beside it does not flow in (" .. wet .. " cells)")
	check(filled == 0 and core.get_node(sand_at).name ~= "default:sand",
		"sand dropped from above does not land in it (" .. filled .. " cells)")
	core.set_node(beside, {name = beside_before})
	for _, pos in ipairs(core.find_nodes_in_area(vector.subtract(beside, 4), vector.add(beside, 4),
			{"default:water_flowing", "default:water_source"})) do
		core.set_node(pos, {name = "air"})
	end
	wait(2)
	-- Isquarre may rise now (an eligible player within the rift's range); the
	-- portal lies beyond his sight from home
	player:set_pos(front_feet)
	wait(8)
	check(not in_combat(player), "at the portal, nobody engages (Isquarre stays home)")

	-- ---- the hall's waypoint is in nobody's list before its discovery
	local start = grug_home.known_waypoints(player)[1]
	if start then emerge(start.pos, 12) end
	local start_arrival = start and grug_home.waystone_arrival(start.id)
	if check(start_arrival ~= nil, "the character's own start stone") then
		player:set_pos(start_arrival)
		wait(2)
		grug_home.use_waystone(player, start.pos)
		local form = last_form[NAME] and last_form[NAME].fs or ""
		check(form:find("Waystone", 1, true) and not form:find("Arrival Hall", 1, true) and
			not form:find("nether_hall", 1, true), "before the trip down the waystones' list has no hall")
		core.close_formspec(NAME, "")
		player:set_pos(front_feet)
		wait(2)
	end

	-- ---- down
	local hall = nether.hall
	local hall_feet = {x = hall.arrival.x, y = hall.arrival.y - 0.49, z = hall.arrival.z}
	last_feed[NAME] = nil
	click(player, b)
	check(grug_home.is_pending(player) and grug_core.is_movement_held(player, R.HOLD),
		"the trip down is prepared, the player held")
	wait_for(function()
		return grug_core.nether.place_at(player:get_pos()) == "hall"
	end, 90)
	local at = player:get_pos()
	check(vector.distance(at, hall_feet) < 0.1, "arrived at the hall's arrival point " .. fmt(at))
	check(not grug_core.is_movement_held(player, R.HOLD), "the hold released")
	wait(2)
	local below = core.get_node({x = hall.arrival.x, y = hall.arrival.y - 1, z = hall.arrival.z}).name
	check(below == "grug_nether:brimstone" and math.abs(player:get_pos().y - hall_feet.y) < 0.6,
		"standing on the hall's floor (" .. below .. ")")
	local hv = core.find_node_near(hall.arrival, 4, {PANE_HALL})
	if not check(hv ~= nil, "the hall's portal stands by the arrival") then return end
	log("hall portal pane node %s", fmt(hv))
	-- the hall's portal, from inside the hall
	local dx, dz = hall.arrival.x - hv.x, hall.arrival.z - hv.z
	local n = math.sqrt(dx * dx + dz * dz)
	local cam_h = {x = math.floor(hv.x + dx / n * 7 + 0.5), y = hall.arrival.y - 0.45,
		z = math.floor(hv.z + dz / n * 7 + 0.5)}
	shot("hall_portal", cam_h, {x = hv.x, y = hall.arrival.y + 1, z = hv.z})
	shot("hall_portal_wide", ground_feet(hall.centre.x - 3, hall.centre.z + 6, hall.arrival.y + 2),
		{x = hv.x, y = hall.arrival.y + 1.5, z = hv.z})

	-- ---- a death in a cavern respawns in the hall
	local cave
	for _, s in ipairs(nether.layout.sites) do
		local plain = {plain = true, worm_field = true, statue_gallery = true}
		if plain[s.type] and not s.channel and s.kind ~= "gallery" then
			cave = s
			break
		end
	end
	if check(cave ~= nil, "a cavern below") then
		local cp = {x = cave.x, y = cave.y, z = cave.z}
		emerge(cp, 20)
		local feetc = ground_feet(cave.x + 5, cave.z + 5, cave.y + 2)
		player:set_pos(feetc)
		wait(2)
		check(grug_core.nether.place_at(player:get_pos()) == "nether", "standing in a cavern " .. fmt(feetc))
		player:set_hp(0)
		wait(1)
		player:respawn()
		wait_for(function()
			return grug_core.nether.place_at(player:get_pos()) == "hall" and
				not grug_core.is_movement_held(player, "grug_home:respawn")
		end, 60)
		check(vector.distance(player:get_pos(), hall_feet) < 0.1 and player:get_hp() > 0,
			"a death in a cavern respawns in the hall " .. fmt(player:get_pos()))

		-- ---- a reconnect in the cavern
		player:set_pos(feetc)
		wait(3)
		local before = player:get_pos()
		log("RECONNECT at %s", fmt(before))
		core.disconnect_player(NAME, "probe reconnect")
		wait_for(function() return player_ref() == nil end, 30)
		local rejoined = wait_for(function() return player_ref() ~= nil end, 120)
		check(rejoined, "the client joined again")
		player = player_ref()
		if not player then return end
		local node = core.get_node_or_nil(vector.round(player:get_pos()))
		check(vector.distance(player:get_pos(), before) < 1 and node ~= nil and node.name ~= "ignore",
			"the reconnect keeps the place below, generated (" .. (node and node.name or "nil") ..
			" at " .. fmt(player:get_pos()) .. ")")
		wait(3)
		check(vector.distance(player:get_pos(), before) < 1.5, "and nothing moved the character")
		player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
			breathbar = false, minimap = false, minimap_radar = false})
	end

	-- ---- up
	player:set_pos(hall_feet)
	wait(2)
	last_feed[NAME] = nil
	click(player, hv)
	wait_for(function() return grug_core.nether.place_at(player:get_pos()) == nil end, 90)
	check(vector.distance(player:get_pos(), front_feet) < 0.1, "the hall's portal leads to the rift's " ..
		fmt(player:get_pos()))
	check(not grug_core.is_movement_held(player, R.HOLD), "the hold released")
	wait(8)
	check(not in_combat(player), "back at the rift, nobody engages")

	-- ---- the hall's waypoint: discovered on the trip down, back in by it from the start
	-- stone, out by it again
	local stone_id = grug_nether_portal.HALL_STONE
	check((player:get_meta():get_string("grug_home:waypoints")):find(stone_id, 1, true) ~= nil,
		"the hall's stone was discovered on the trip down (" ..
		player:get_meta():get_string("grug_home:waypoints") .. ")")
	if start_arrival then
		player:set_pos(start_arrival)
		wait(2)
		grug_home.use_waystone(player, start.pos)
		local form = last_form[NAME] and last_form[NAME].fs or ""
		check(form:find("go_" .. stone_id, 1, true) and form:find("Arrival Hall", 1, true),
			"now the start stone lists the Arrival Hall")
		submit(player, last_form[NAME].formname, {["go_" .. stone_id] = "Travel"})
		wait_for(function() return grug_core.nether.place_at(player:get_pos()) == "hall" end, 90)
		local spot = grug_nether_portal.stone_spot(nether)
		local at = player:get_pos()
		check(grug_core.nether.place_at(at) == "hall" and math.abs(at.x - spot.x) + math.abs(at.z - spot.z) <= 1.01 and
			core.get_node(spot).name == grug_nether_portal.STONE and
			not grug_core.is_movement_held(player, R.HOLD), "travelled in by the waystone, beside the hall's stone " ..
			fmt(at))
		-- the stone, for the user
		local sdx, sdz = spot.x - hall.centre.x, spot.z - hall.centre.z
		local sn = math.sqrt(sdx * sdx + sdz * sdz)
		-- from the wall side, the hall's lava behind it
		shot("hall_waystone", {x = math.floor(spot.x + sdx / sn * 4 + 0.5), y = spot.y - 0.45,
			z = math.floor(spot.z + sdz / sn * 4 + 0.5)}, {x = spot.x, y = spot.y + 0.4, z = spot.z})
		player:set_pos(grug_home.waystone_arrival(stone_id))
		wait(2)
		grug_home.use_waystone(player, spot)
		form = last_form[NAME] and last_form[NAME].fs or ""
		check(form:find("Arrival Hall Waystone", 1, true) and form:find("go_" .. start.id, 1, true),
			"the hall's stone lists the network")
		submit(player, last_form[NAME].formname, {["go_" .. start.id] = "Travel"})
		wait_for(function() return grug_core.nether.place_at(player:get_pos()) == nil end, 90)
		check(vector.distance(player:get_pos(), start.pos) < 3, "travelled out by the hall's stone to the start " ..
			fmt(player:get_pos()))
	end

	-- ---- Return Home from below, from a way's tunnel no creature's place reaches (every
	-- cavern holds creatures since SIZE, and one beside the player puts it in combat, where
	-- Return Home is refused as the rules say): the walking cell of the floor's walk grid
	-- nearest the middle of a floor way between two caverns, at least 8 nodes outside
	-- every placement's place disc and the hall's box
	local quiet
	do
		local by, discs = {}, {}
		for _, s in ipairs(nether.layout.sites) do by[s.id] = s end
		local pl = nether.placements
		for _, list in ipairs({pl.packs, pl.lurks, pl.bosses}) do
			for _, q in ipairs(list) do
				local s = by[q.site]
				discs[#discs + 1] = {x = q.place and q.place.x or s.x, z = q.place and q.place.z or s.z,
					r = q.place and q.place.r or s.reach, y = s.y}
			end
		end
		local hb = nether.hall.box
		local function clear_of_all(x, y, z)
			if x >= hb.min.x - 8 and x <= hb.max.x + 8 and z >= hb.min.z - 8 and z <= hb.max.z + 8 and
					y >= hb.min.y - 8 and y <= hb.max.y + 8 then
				return false
			end
			for _, d in ipairs(discs) do
				if math.abs(d.y - y) < 20 and (x - d.x) ^ 2 + (z - d.z) ^ 2 < (d.r + 8) ^ 2 then return false end
			end
			return true
		end
		for _, w in ipairs(nether.layout.ways) do
			local sa, sb = by[w.a], by[w.b]
			if not quiet and w.t == "floor" and sa.k == sb.k and sa.kind ~= "hall" and sb.kind ~= "hall" then
				local f = nether.floor(sa.k)
				local mx, mz = math.floor((sa.x + sb.x) / 2 + 0.5), math.floor((sa.z + sb.z) / 2 + 0.5)
				local best, best_d
				for dz = -6, 6 do
					for dx = -6, 6 do
						local gx, gz = mx + dx - f.x0, mz + dz - f.z0
						if gx >= 0 and gz >= 0 and gx < f.sx and gz < f.sz then
							local h = f.grid:byte(gz * f.sx + gx + 1)
							local d = dx * dx + dz * dz
							if h and h ~= 255 and (not best_d or d < best_d) and
									clear_of_all(mx + dx, f.base_y + h, mz + dz) then
								best, best_d = {x = mx + dx, y = f.base_y + h - 0.49, z = mz + dz}, d
							end
						end
					end
				end
				if best then quiet = {pos = best, way = w.id} end
			end
		end
	end
	if check(quiet ~= nil, "a way's tunnel below that no creature's place reaches") then
		log("Return Home from way %d at %s", quiet.way, fmt(quiet.pos))
		emerge(quiet.pos, 20)
		player:set_pos(quiet.pos)
		wait(2)
		check(grug_core.nether.place_at(player:get_pos()) == "nether" and not in_combat(player),
			"standing in the way below, out of combat " .. fmt(player:get_pos()))
		local ok = grug_home.return_home(player)
		check(ok == true, "Return Home starts below")
		wait_for(function() return grug_core.nether.place_at(player:get_pos()) == nil end, 60)
		check(grug_core.nether.place_at(player:get_pos()) == nil, "Return Home leaves the Nether " ..
			fmt(player:get_pos()))
	end
end

if AUTO then
	core.register_globalstep(function(dtime)
		if not thread then
			if not player_ref() then return end
			thread = coroutine.create(function()
				scenario()
				log("shutdown")
				core.request_shutdown("probe done", false, 0)
			end)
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
