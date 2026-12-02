-- Disposable Round 90 GEN capture probe (never shipped), staged by
-- tools/r90_gen/capture.sh through tools/luanti_headless.sh PROBE=. With
-- r90gc_auto = true it takes one real client through the generated Nether of this
-- world (grug_mapgen.nether's layout): each spot is emerged, the player put on its
-- floor and turned toward what the shot shows, then "SHOT <name>" is logged and the
-- probe waits for <world>/r90gc_ack. Shots named "*_torches" are the same view with
-- ordinary torches set on the floor round the camera (the cave is dark but for lava:
-- they show the shape). Also the engine checks of the torch rule on the generator's
-- rock (PASS / FAIL lines): a torch on brimstone and on a brimstone stair through the
-- torch's own placement, a cobble refused, brimstone not dug.
local P = "[r90gc] "
local NAME = "grugcap"
local AUTO = core.settings:get_bool("r90gc_auto", false)
local SETTLE = tonumber(core.settings:get("r90gc_settle") or "") or 6
-- r90gc_only: a comma list of shot names to take (all when empty)
local ONLY = {}
for name in (core.settings:get("r90gc_only") or ""):gmatch("[%w_]+") do ONLY[name] = true end
local nether = grug_mapgen.nether
local R = dofile(core.get_modpath("grug_mapgen") .. "/nether/raster.lua")(grug_core.nether)

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function check(ok, label)
	log("%s %s", ok and "PASS" or "FAIL", label)
	return ok
end
local function p(x, y, z) return {x = x, y = y, z = z} end

-- ---- the spots, from the layout ---------------------------------------------------
local L = nether.layout
local function site_of(pred)
	for _, s in ipairs(L.sites) do if pred(s) then return s end end
end
local function on_diag(s, dx, dz, dist)
	local d = dist / 1.4142
	return p(math.floor(s.x + dx * d + 0.5), s.y, math.floor(s.z + dz * d + 0.5))
end
local function seg_point(sh, t, side)
	local off = R.seg_offsets(sh)[t] or 0
	local s = R.seg_surface(sh, t)
	local c = sh.line + off + (side or 1)
	if sh.axis == "x" then return p(t, s, c) end
	return p(c, s, t)
end
local function along(sh, t, k, side)
	return seg_point(sh, math.max(sh.a1, math.min(sh.a2, t + k)), side)
end
local spots = {}
local function spot(name, pos, at, torches)
	if pos and at and (next(ONLY) == nil or ONLY[name]) then
		spots[#spots + 1] = {name = name, pos = pos, at = at, torches = torches}
	end
end
if L then
	-- (gen4: every view at a player's eye, the cavern or way lit by torches over its
	-- whole extent at their floor heights; two walking sequences of three frames)
	local site_by = {}
	for _, s in ipairs(L.sites) do site_by[s.id] = s end
	local function dome_of(s)
		for _, sh in ipairs(L.shapes) do if sh.t == "dome" and sh.owners[1] == s.id then return sh end end
	end
	local function lvl(s, x, z)
		local sh = dome_of(s)
		return s.y + (sh and R.dome_level(sh, x, z) or 0)
	end
	local function eye_at(s, x, z) return p(x, lvl(s, x, z) + 1, z) end
	-- the hall from its arrival toward its centre
	local hall = L.hall
	local hs = site_by[hall.site]
	spot("hall", hall.arrival, eye_at(hs, hall.centre.x, hall.centre.z), hs)
	-- walking through a cavern: a plain cavern with two floor ways on one axis if any
	local walk_site, wax, waz
	for _, s in ipairs(L.sites) do
		if not walk_site and s.kind == "cavern" and (s.type == "plain" or s.type == "worm_field") and
				not s.lake then
			for _, w in ipairs(L.ways) do
				if not walk_site and w.t == "floor" and (w.a == s.id or w.b == s.id) and not w.lava then
					local o = site_by[w.a == s.id and w.b or w.a]
					if w.axis == "x" then wax, waz = (o.x > s.x) and 1 or -1, 0
					else wax, waz = 0, (o.z > s.z) and 1 or -1 end
					walk_site = s
				end
			end
		end
	end
	if walk_site then
		local s = walk_site
		local d = s.rmin - 1
		local ex, ez = s.x + wax * d, s.z + waz * d
		local fx, fz = s.x - wax * (d - 2), s.z - waz * (d - 2)
		spot("cavern_1_enter", p(ex, lvl(s, ex, ez), ez), eye_at(s, s.x - wax * 4, s.z - waz * 4), s)
		spot("cavern_2_cross", p(s.x + waz * 2, lvl(s, s.x + waz * 2, s.z + wax * 2), s.z + wax * 2),
			eye_at(s, fx, fz))
		spot("cavern_3_back", p(fx, lvl(s, fx, fz), fz), eye_at(s, ex, ez))
	end
	-- walking along a way that climbs and dips: three frames along it
	local wsh
	for _, sh in ipairs(L.shapes) do
		if sh.t == "seg" and sh.bump and not sh.trench and sh.calm_hi - sh.calm_lo > 40 and
				(not wsh or sh.calm_hi - sh.calm_lo > wsh.calm_hi - wsh.calm_lo) then
			wsh = sh
		end
	end
	if wsh then
		local t0 = wsh.calm_lo + 1
		for k, dt in ipairs({0, 12, 24}) do
			local a = along(wsh, t0 + dt, 0)
			local b = along(wsh, t0 + dt, 10)
			spot("way_" .. k, a, p(b.x, a.y + 1, b.z), k == 1 and {way = wsh, t = t0, len = 50} or nil)
			if spots[#spots] and spots[#spots].name == "way_" .. k then spots[#spots].at_ground = true end
		end
	end
	-- the bridge: from its deck looking along the span, and from the chasm's rim back
	local span
	for _, sh in ipairs(L.shapes) do if sh.t == "span" and not span then span = sh end end
	if span then
		local sign = span.a2 > span.c0 and 1 or -1
		local function sp(d, c)
			local t = span.c0 + sign * d
			if span.axis == "x" then return p(t, span.y, c) end
			return p(c, span.y, t)
		end
		local ch = site_by[span.owners[2]]
		spot("bridge_deck", sp(3, span.line), p(sp(12, span.line).x, span.y - 3, sp(12, span.line).z), ch)
		-- torches on the chasm's walls a few rows under the span, set by the capture, so
		-- the drop reads (the floor's torches are lost in the fog)
		if spots[#spots] and spots[#spots].name == "bridge_deck" then
			spots[#spots].wall_torches = {span = span, sp = sp}
		end
		spot("bridge_rim", sp(14, span.line), sp(0, span.line))
	end
	-- a lake's bank: across a poison lake from its shore
	local pool
	for _, s in ipairs(L.sites) do if not pool and s.type == "poison_lake" then pool = s end end
	if pool then
		local a = on_diag(pool, -1, 1, pool.lake + 3)
		spot("lake_bank", p(a.x, lvl(pool, a.x, a.z), a.z), p(pool.x, pool.y + 1, pool.z), pool)
	end
	-- a way out of a liquid: a shelf in a poison lake's and a lava lake's top row, seen
	-- from the bank beside it at a player's eye, the cavern torch-lit (found in the
	-- world at the shot: a rock in the liquid's top row with air over it, by the liquid)
	local lava_lake
	for _, s in ipairs(L.sites) do if not lava_lake and s.type == "lava_lake" then lava_lake = s end end
	if pool then spot("poison_exit", p(pool.x, pool.y, pool.z), p(pool.x, pool.y, pool.z), pool) end
	if spots[#spots] and spots[#spots].name == "poison_exit" then
		spots[#spots].shelf = {site = pool, row = pool.y - 2, liquid = "grug_nether:poison_water_source"}
	end
	if lava_lake then spot("lava_exit", p(lava_lake.x, lava_lake.y, lava_lake.z),
		p(lava_lake.x, lava_lake.y, lava_lake.z), lava_lake) end
	if spots[#spots] and spots[#spots].name == "lava_exit" then
		spots[#spots].shelf = {site = lava_lake, row = lava_lake.y - 3, liquid = "grug_nether:lava"}
	end
	local sg
	for _, s in ipairs(L.sites) do if not sg and s.type == "statue_gallery" then sg = s end end
	if sg then
		local a = on_diag(sg, 1, 1, sg.rmin - 1)
		spot("statue_gallery", p(a.x, lvl(sg, a.x, a.z), a.z), eye_at(sg, sg.x - 3, sg.z - 3), sg)
	end
end

-- ---- the scenario ------------------------------------------------------------------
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
	local file = io.open(core.get_worldpath() .. "/r90gc_ack", "r")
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
-- torches on the floor round a cavern (every 4 nodes) or along a way's stretch
local function light(t)
	local cells
	if t.box then
		local b = t.box
		cells = core.find_nodes_in_area_under_air(p(b[1], b[2], b[3]), p(b[4], b[5], b[6]),
			{"grug_nether:brimstone", "grug_nether:brimstone_stair"})
		local n = 0
		for _, c in ipairs(cells) do
			if (c.x + c.z + c.y) % 3 == 0 and core.get_node(c).name == "grug_nether:brimstone" then
				core.set_node(p(c.x, c.y + 1, c.z), {name = "default:torch", param2 = 1})
				n = n + 1
			end
		end
		return n
	elseif t.way then
		local a, b = seg_point(t.way, t.t), seg_point(t.way, math.min(t.way.a2, t.t + (t.len or 24)))
		cells = core.find_nodes_in_area_under_air(vector.subtract(vector.new(math.min(a.x, b.x),
			math.min(a.y, b.y), math.min(a.z, b.z)), 6), vector.add(vector.new(math.max(a.x, b.x),
			math.max(a.y, b.y), math.max(a.z, b.z)), 6), {"grug_nether:brimstone",
			"grug_nether:brimstone_stair", "grug_nether:brimstone_stair_outer", "grug_nether:brimstone_slab"})
		local n = 0
		for _, c in ipairs(cells) do
			if (c.x + c.z) % 3 == 0 then
				core.set_node(p(c.x, c.y + 1, c.z), {name = "default:torch", param2 = 1})
				n = n + 1
			end
		end
		return n
	else
		cells = core.find_nodes_in_area_under_air(p(t.x - t.reach, t.y - 7, t.z - t.reach),
			p(t.x + t.reach, (t.kind == "chasm") and t.top or t.y + 6, t.z + t.reach),
			{"grug_nether:brimstone"})
	end
	local n = 0
	for _, c in ipairs(cells) do
		if c.x % 4 == 0 and c.z % 4 == 0 then
			core.set_node(p(c.x, c.y + 1, c.z), {name = "default:torch", param2 = 1})
			n = n + 1
		end
	end
	return n
end

local function torch_rule(player)
	local hall = L.hall.arrival
	local floor = p(hall.x, hall.y - 1, hall.z)
	local function pointed(under) return {type = "node", under = under, above = p(under.x, under.y + 1, under.z)} end
	local tdef = core.registered_items["default:torch"]
	tdef.on_place(ItemStack("default:torch 4"), player, pointed(floor))
	check(core.get_node(p(floor.x, floor.y + 1, floor.z)).name:find("torch", 1, true) ~= nil,
		"a torch placed on brimstone by its own placement (" ..
		core.get_node(p(floor.x, floor.y + 1, floor.z)).name .. ")")
	local stair = core.find_node_near(p(hall.x, hall.y, hall.z), 40, {"grug_nether:brimstone_stair"})
	if check(stair ~= nil, "a brimstone stair near the hall") then
		emerge(stair, 8)
		local above = p(stair.x, stair.y + 1, stair.z)
		local before = core.get_node(above).name
		tdef.on_place(ItemStack("default:torch 4"), player, pointed(stair))
		check(before == "air" and core.get_node(above).name:find("torch", 1, true) ~= nil,
			"a torch placed on a brimstone stair (" .. core.get_node(above).name .. ")")
	end
	local cell = p(floor.x + 2, floor.y, floor.z + 2)
	core.item_place_node(ItemStack("default:cobble"), player, pointed(cell))
	check(core.get_node(p(cell.x, cell.y + 1, cell.z)).name == "air", "a cobble is refused in the band")
	core.node_dig(cell, core.get_node(cell), player)
	check(core.get_node(cell).name == "grug_nether:brimstone", "brimstone is not dug")
	core.remove_node(p(floor.x, floor.y + 1, floor.z))
	if stair then core.remove_node(p(stair.x, stair.y + 1, stair.z)) end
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
	player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
		breathbar = false, minimap = false, minimap_radar = false})
	log("spots %d", #spots)
	emerge(L.hall.arrival, 24)
	player:set_pos(L.hall.arrival)
	wait(2)
	torch_rule(player)
	-- the floor under a spot: the relief and a way's climbs move it by a few levels
	-- a standing cell at pos (rows 3 up or down), else the nearest one within 4 columns
	-- (a stalagmite or a pillar may stand on the spot)
	local function ground(pos)
		for r = 0, 4 do
			for dz = -r, r do
				for dx = -r, r do
					if math.max(math.abs(dx), math.abs(dz)) == r then
						for _, dy in ipairs({0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7}) do
							local q = p(pos.x + dx, pos.y + dy, pos.z + dz)
							local below = core.registered_nodes[core.get_node(p(q.x, q.y - 1, q.z)).name]
							if core.get_node(q).name == "air" and
									core.get_node(p(q.x, q.y + 1, q.z)).name == "air" and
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
	-- a shelf of a lake's ways out: the rock in its top row with air over it beside the
	-- liquid, the one farthest from the axes through the centre (a clear view); the
	-- camera 2.5 nodes out from it and 2 along the shore, on the bank
	local function shelf_view(sh)
		local s = sh.site
		local r = s.lake + 1
		local best, bd
		for _, c in ipairs(core.find_nodes_in_area(p(s.x - r, sh.row, s.z - r), p(s.x + r, sh.row, s.z + r),
				{"grug_nether:brimstone"})) do
			local dx, dz = c.x - s.x, c.z - s.z
			local wet = false
			for _, dd in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
				if core.get_node(p(c.x + dd[1], c.y, c.z + dd[2])).name == sh.liquid then wet = true end
			end
			if wet and core.get_node(p(c.x, c.y + 1, c.z)).name == "air" and dx * dx + dz * dz > 30 then
				local score = math.min(math.abs(dx), math.abs(dz))
				if not bd or score > bd then best, bd = c, score end
			end
		end
		if not best then return nil end
		local dx, dz = best.x - s.x, best.z - s.z
		local dd = math.sqrt(dx * dx + dz * dz)
		local ux, uz = dx / dd, dz / dd
		local cam = p(math.floor(best.x + ux * 2.5 - uz * 2 + 0.5), s.y, math.floor(best.z + uz * 2.5 + ux * 2 + 0.5))
		log("shelf %s at %d,%d,%d", sh.liquid, best.x, best.y, best.z)
		return cam, p(best.x, best.y + 0.5, best.z)
	end
	local function wall_torches(w)
		local n = 0
		-- torches hung under the deck's edge lanes, so its thin span reads over the drop
		for _, dd in ipairs({4, 6, 8, 10, 12, 14}) do
			for _, side in ipairs({-1, 1}) do
				local a = w.sp(dd, w.span.line + side)
				for y = w.span.y - 2, w.span.y - 8, -1 do
					local q = p(a.x, y, a.z)
					if core.get_node(q).name == "air" then
						core.set_node(q, {name = "default:torch_ceiling", param2 = 0})
						n = n + 1
						break
					end
				end
			end
		end
		for _, dd in ipairs({5, 9, 13}) do
			for _, side in ipairs({1, -1}) do
				for _, below in ipairs({4, 8}) do
					local a = w.sp(dd, w.span.line)
					local y = w.span.y - below
					local last
					for k = 1, 20 do
						local q = w.span.axis == "x" and p(a.x, y, a.z + side * k) or p(a.x + side * k, y, a.z)
						if core.get_node(q).name ~= "air" then
							if last then
								core.set_node(last, {name = "default:torch_wall",
									param2 = core.dir_to_wallmounted(vector.subtract(q, last))})
								n = n + 1
							end
							break
						end
						last = q
					end
				end
			end
		end
		return n
	end
	for _, s in ipairs(spots) do
		emerge(s.pos, 40)
		if s.shelf then
			local cam, at = shelf_view(s.shelf)
			if cam then s.pos, s.at = cam, at end
		end
		if s.wall_torches then log("wall torches %s %d", s.name, wall_torches(s.wall_torches)) end
		s.pos = ground(s.pos)
		if s.at_ground then
			emerge(s.at, 20)
			local g = ground(s.at)
			s.at = p(g.x, g.y + 1, g.z)
		end
		if s.torches then log("torches %s %d", s.name, light(s.torches)) end
		player:set_pos({x = s.pos.x + 0.5, y = s.pos.y + 0.05, z = s.pos.z + 0.5})
		look_at(player, s.pos, s.at)
		wait(SETTLE)
		look_at(player, s.pos, s.at)
		local n = core.get_node(s.pos).name
		log("SHOT %s at %d,%d,%d (feet %s, light %s)", s.name, s.pos.x, s.pos.y, s.pos.z, n,
			tostring(core.get_node_light(s.pos)))
		wait_for(function() return read_ack() == s.name end, 60)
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
