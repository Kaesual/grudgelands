-- Round 90 lane GEN measuring probe (disposable, never shipped; staged by run.sh with
-- PROBE=). The same probe runs on the unchanged base and on the lane's branch, on the
-- same seed, so its numbers are a before/after pair. Once the world's preparation is
-- done (the single emerge thread is idle then) it:
--   1. generates two columns at the border in opposite orders: column P the overworld
--      chunk above the border first, then the border chunk; column Q the border chunk
--      first; and logs a digest of each overworld chunk (nodes with param2, light);
--   2. generates twelve band chunks one at a time, request to completion timed;
--   3. generates a 3 x 3 x 3 block of band chunks in ONE emerge_area (the queue's rate);
--   4. on the branch only (grug_mapgen.nether present): the census of every generated
--      chunk at and below the border against the generator's own rasterizer (every
--      node and param2), the light against a breadth-first spread from the chunk's
--      actual light sources, and the light at the walking cells;
--   5. shuts the server down.
-- Without run.sh's config (copied into a game's mods for a look) it measures nothing and
-- offers /r90_nether [hall | <cavern type> | <site id>]: a teleport into the Nether
-- (the portal is lane ENTRY's).
local PREFIX = "[r90gen] "
local us = core.get_us_time
local function log(message) core.log("action", PREFIX .. message) end
local function ptxt(p) return ("%d,%d,%d"):format(p.x, p.y, p.z) end
local function maxp_of(m) return {x = m.x + 79, y = m.y + 79, z = m.z + 79} end

local nether = rawget(_G, "grug_mapgen") and grug_mapgen.nether or nil
local config = {}
do
	local chunk = loadfile(core.get_modpath(core.get_current_modname()) .. "/config.lua")
	if chunk then config = chunk() end
end
-- The start stub's Nether lava has no paramtype "light", so the engine's mapgen light
-- (src/mapgen/mapgen.cpp spreadLight) ignores its light_source; with lava_light the
-- probe gives it the paramtype lane HAZARD's node will need, to test the light path.
if config.lava_light and core.registered_nodes["grug_nether:lava"] then
	core.override_item("grug_nether:lava", {paramtype = "light"})
end

core.register_chatcommand("r90_nether", {
	params = "[hall | <cavern type> | <site id>]",
	description = "R90 probe: go into the Nether (the hall, a cavern of a type, a site)",
	privs = {teleport = true},
	func = function(name, param)
		local player = core.get_player_by_name(name)
		if not player or not nether or not nether.ready then return false, "no Nether here" end
		local target = nether.hall.arrival
		local word = param ~= "" and param or "hall"
		if word ~= "hall" then
			local id = tonumber(word)
			target = nil
			for _, s in ipairs(nether.layout.sites) do
				if not target and (s.id == id or s.type == word) then
					-- a gallery's platform; elsewhere a free diagonal off the centre
					local a = s.kind == "gallery" and 0 or math.floor(s.rmin / 2)
					target = {x = s.x + a, y = s.y, z = s.z - a}
				end
			end
			if not target then return false, "no such cavern" end
		end
		player:set_pos({x = target.x + 0.5, y = target.y + 0.5, z = target.z + 0.5})
		return true, ("at %d,%d,%d"):format(target.x, target.y, target.z)
	end,
})

if not config.measure and not config.torch then return end

-- (GEN2) the Lua heap once every mod has started (after a full collection) and at the
-- first step, as tools/r90_size's perf probe logs it
core.register_on_mods_loaded(function()
	local kb = collectgarbage("count")
	collectgarbage("collect")
	log(("heap after loading %.0f MiB, after a collection %.0f MiB"):format(kb / 1024,
		collectgarbage("count") / 1024))
	core.after(0, function() log(("heap at the first step %.0f MiB"):format(collectgarbage("count") / 1024)) end)
end)

local COLUMN_P = {{x = -32, y = -4992, z = -32}, {x = -32, y = -5072, z = -32}}
local COLUMN_Q = {{x = 208, y = -5072, z = -32}, {x = 208, y = -4992, z = -32}}
local UPPER = {COLUMN_P[1], COLUMN_Q[2]}
local BAND = {}
for _, y in ipairs({-5152, -5232}) do
	for _, z in ipairs({-32, 48}) do
		for _, x in ipairs({-112, -32, 48}) do BAND[#BAND + 1] = {x = x, y = y, z = z} end
	end
end
local BLOCK = {min = {x = 128, y = -5392, z = 128}, max = {x = 367, y = -5153, z = 367}}

local generated = {}

local function run_list(label, list, done)
	local i = 0
	local function nxt()
		i = i + 1
		local m = list[i]
		if not m then return done() end
		local t0, fresh = us(), false
		core.emerge_area(m, maxp_of(m), function(_, action, remaining)
			if action == core.EMERGE_GENERATED then fresh = true end
			if remaining == 0 then
				log(("chunk set=%s i=%d minp=%s wall_us=%d fresh=%d"):format(label, i, ptxt(m),
					us() - t0, fresh and 1 or 0))
				generated[#generated + 1] = m
				core.after(0, nxt)
			end
		end)
	end
	nxt()
end

local function run_block(done)
	local t0 = us()
	local left_of, order, total = {}, {}, 0
	core.emerge_area(BLOCK.min, BLOCK.max, function(bp, _, remaining)
		local m = {x = math.floor((bp.x * 16 + 32) / 80) * 80 - 32,
			y = math.floor((bp.y * 16 + 32) / 80) * 80 - 32,
			z = math.floor((bp.z * 16 + 32) / 80) * 80 - 32}
		local key = ptxt(m)
		local left = (left_of[key] or 125) - 1
		left_of[key] = left
		if left == 0 then
			total = total + 1
			order[#order + 1] = m
			log(("block chunk=%s n=%d t_us=%d"):format(key, total, us() - t0))
		end
		if remaining == 0 then
			log(("block done chunks=%d wall_us=%d chunks_per_s=%.1f"):format(total, us() - t0,
				total / ((us() - t0) / 1e6)))
			for _, mm in ipairs(order) do generated[#generated + 1] = mm end
			core.after(0, done)
		end
	end)
end

-- Digest of one chunk: names with param2, and light.
local function digest(m)
	local maxp = maxp_of(m)
	local vm = core.get_voxel_manip()
	local emin, emax = vm:read_from_map(m, maxp)
	local data, p2, light = vm:get_data(), vm:get_param2_data(), vm:get_light_data()
	local area = VoxelArea(emin, emax)
	local nodes, lights, names = {}, {}, {}
	for z = m.z, maxp.z do
		for y = m.y, maxp.y do
			for x = m.x, maxp.x do
				local i = area:index(x, y, z)
				local name = core.get_name_from_content_id(data[i])
				nodes[#nodes + 1] = name .. "/" .. p2[i]
				lights[#lights + 1] = light[i]
				names[name] = (names[name] or 0) + 1
			end
		end
	end
	local list = {}
	for name, n in pairs(names) do list[#list + 1] = name .. "=" .. n end
	table.sort(list)
	log(("upper minp=%s nodes_sha=%s light_sha=%s names=%s"):format(ptxt(m),
		core.sha256(table.concat(nodes, ",")):sub(1, 16),
		core.sha256(table.concat(lights, ",")):sub(1, 16), table.concat(list, " ")))
end

-- ---- the branch only: census and light --------------------------------------------
local light_source, propagates = {}, {}
core.register_on_mods_loaded(function()
	for name, def in pairs(core.registered_nodes) do
		local id = core.get_content_id(name)
		if (def.light_source or 0) > 0 then light_source[id] = def.light_source end
		if def.paramtype == "light" then propagates[id] = true end
	end
	propagates[core.CONTENT_AIR] = true
end)

local totals = {chunks = 0, differ = 0, light_checked = 0, light_wrong = 0, names = {},
	walk = 0, walk_dark = 0, walk_lit = 0}
local function census(m)
	local maxp = maxp_of(m)
	local vm = core.get_voxel_manip()
	local emin, emax = vm:read_from_map(vector.subtract(m, 13), vector.add(maxp, 13))
	local data, p2, light = vm:get_data(), vm:get_param2_data(), vm:get_light_data()
	local want, want_p2 = {}, {}
	nether.expected(emin, emax, want, want_p2, m, maxp)
	local sx = emax.x - emin.x + 1
	local sxy = sx * (emax.y - emin.y + 1)
	local n = sxy * (emax.z - emin.z + 1)
	-- the light the engine's rule gives the area's actual content
	local value, queue, tail = {}, {}, 0
	for i = 1, n do
		local v = light_source[data[i]] or 0
		value[i] = v
		if v > 1 then tail = tail + 1; queue[tail] = i end
	end
	local head = 1
	local sy = emax.y - emin.y + 1
	while head <= tail do
		local i = queue[head]; head = head + 1
		local v = value[i] - 1
		if v > 0 then
			local k = i - 1
			local x, y, z = k % sx, math.floor(k / sx) % sy, math.floor(k / sxy)
			local function try(j)
				if propagates[data[j]] and value[j] < v then
					value[j] = v; tail = tail + 1; queue[tail] = j
				end
			end
			if x > 0 then try(i - 1) end
			if x < sx - 1 then try(i + 1) end
			if y > 0 then try(i - sx) end
			if y < sy - 1 then try(i + sx) end
			if z > 0 then try(i - sxy) end
			if z < emax.z - emin.z then try(i + sxy) end
		end
	end
	local air = core.CONTENT_AIR
	local differ, checked, wrong, firsts, counts = 0, 0, 0, {}, {}
	local walk, dark, lit = 0, 0, 0
	for z = m.z, maxp.z do
		for y = m.y, maxp.y do
			local i = (z - emin.z) * sxy + (y - emin.y) * sx + (m.x - emin.x) + 1
			for x = m.x, maxp.x do
				local id = data[i]
				counts[id] = (counts[id] or 0) + 1
				if want[i] and (id ~= want[i] or p2[i] ~= want_p2[i]) then
					differ = differ + 1
					if #firsts < 20 then
						firsts[#firsts + 1] = ("%d,%d,%d:%s/%d"):format(x, y, z,
							core.get_name_from_content_id(id), p2[i])
					end
				end
				if propagates[id] then
					checked = checked + 1
					if light[i] ~= value[i] * 17 then wrong = wrong + 1 end
					if id == air and data[i + sx] == air and data[i - sx] ~= air and
							not propagates[data[i - sx]] then
						walk = walk + 1
						local v = light[i] % 16
						if v == 0 then dark = dark + 1 elseif v >= 8 then lit = lit + 1 end
					end
				end
				i = i + 1
			end
		end
	end
	totals.chunks = totals.chunks + 1
	totals.differ = totals.differ + differ
	totals.light_checked = totals.light_checked + checked
	totals.light_wrong = totals.light_wrong + wrong
	totals.walk, totals.walk_dark, totals.walk_lit = totals.walk + walk, totals.walk_dark + dark,
		totals.walk_lit + lit
	local names = {}
	for id, c in pairs(counts) do
		local name = core.get_name_from_content_id(id)
		names[#names + 1] = name .. "=" .. c
		totals.names[name] = (totals.names[name] or 0) + c
	end
	table.sort(names)
	log(("census minp=%s differ=%d light_checked=%d light_wrong=%d walk=%d dark=%d lit=%d first=%s names=%s"):format(
		ptxt(m), differ, checked, wrong, walk, dark, lit, table.concat(firsts, ";"),
		table.concat(names, " ")))
end

local function finish()
	for _, m in ipairs(UPPER) do digest(m) end
	if nether then
		local t0 = us()
		local seen = {}
		for _, m in ipairs(generated) do
			local k = ptxt(m)
			if not seen[k] and m.y <= -5072 then
				seen[k] = true
				census(m)
			end
		end
		local parts = {}
		for name, c in pairs(totals.names) do parts[#parts + 1] = name .. "=" .. c end
		table.sort(parts)
		log(("census total chunks=%d differ=%d light_checked=%d light_wrong=%d walk=%d walk_dark=%d walk_lit=%d wall_us=%d names=%s"):format(
			totals.chunks, totals.differ, totals.light_checked, totals.light_wrong, totals.walk,
			totals.walk_dark, totals.walk_lit, us() - t0, table.concat(parts, " ")))
	end
	log("done")
	core.request_shutdown("r90 gen probe done", false, 0)
end

-- ---- the torch scenario (TORCH=1; the delta review of ce0d5e48, finding 1) -----------
-- Pair 1: chunk A generated, torches set on the rock in three planes (x = 30: outside
-- the emerged area of its neighbour B, so only its light reaches B's shell; x = 42 and
-- 46: inside B's shell), A's light read, then B generated. Pair 2 the other order: B2
-- first, torches at x = 49 and 53 (inside A2's shell) and 65 (outside it), then A2.
-- Logged: the torches still standing with their param2, the cells of the first chunk
-- whose light went down, the light along a line from one torch of the outer plane, then
-- the census of all four chunks (its light against a spread from the actual light
-- sources, the torches included) and the relight's counts.
local TORCH = "default:torch"
local function set_torches(m, planes, list)
	local vm = core.get_voxel_manip()
	local emin, emax = vm:read_from_map(m, maxp_of(m))
	local data = vm:get_data()
	local area = VoxelArea(emin, emax)
	local air, brim = core.CONTENT_AIR, core.get_content_id("grug_nether:brimstone")
	for _, x in ipairs(planes) do
		for z = m.z, m.z + 79 do
			for y = m.y + 1, m.y + 78 do
				if data[area:index(x, y, z)] == air and data[area:index(x, y - 1, z)] == brim then
					local pos = {x = x, y = y, z = z}
					core.set_node(pos, {name = TORCH, param2 = 1})
					list[#list + 1] = pos
				end
			end
		end
	end
end
local function light_of(m)
	local vm = core.get_voxel_manip()
	vm:read_from_map(m, maxp_of(m))
	return vm:get_light_data()
end
local function line_of(from, dx)
	local out = {}
	for k = 0, 17 do
		local n = core.get_node_light({x = from.x + k * dx, y = from.y, z = from.z}, 0.5)
		out[#out + 1] = tostring(n)
	end
	return table.concat(out, " ")
end
local function report(label, m, list, before, from, dx, line_before)
	local kept, p2 = 0, 0
	for _, pos in ipairs(list) do
		local n = core.get_node(pos)
		if n.name == TORCH then
			kept = kept + 1
			if n.param2 ~= 1 then p2 = p2 + 1 end
		end
	end
	local after = light_of(m)
	local down = 0
	for i = 1, #before do
		if after[i] % 16 < before[i] % 16 then down = down + 1 end
	end
	log(("torch %s chunk=%s torches=%d kept=%d param2_changed=%d light_down=%d line_from=%s " ..
		"before=[%s] after=[%s]"):format(label, ptxt(m), #list, kept, p2, down,
		from and ptxt(from) or "-", line_before or "", from and line_of(from, dx) or ""))
end
local function torch_scenario(done)
	local A, B = {x = -32, y = -5152, z = -32}, {x = 48, y = -5152, z = -32}
	local A2, B2 = {x = -32, y = -5152, z = 128}, {x = 48, y = -5152, z = 128}
	run_list("A", {A}, function()
		local t1 = {}
		set_torches(A, {30, 42, 46}, t1)
		local before = light_of(A)
		local from = t1[1]
		local line = from and line_of(from, 1)
		run_list("B", {B}, function()
			report("pair1", A, t1, before, from, 1, line)
			run_list("B2", {B2}, function()
				local t2 = {}
				set_torches(B2, {65, 49, 53}, t2)
				local before2 = light_of(B2)
				local from2 = t2[1]
				local line2 = from2 and line_of(from2, -1)
				run_list("A2", {A2}, function()
					report("pair2", B2, t2, before2, from2, -1, line2)
					for _, m in ipairs({A, B, A2, B2}) do census(m) end
					local r = nether.relit
					log(("relit chunks=%d blocks=%d nodes=%d us=%d us_per_chunk=%.0f"):format(r.chunks,
						r.blocks, r.nodes, r.us, r.us / math.max(1, r.chunks)))
					log("done")
					core.request_shutdown("r90 gen probe done", false, 0)
				end)
			end)
		end)
	end)
end

local started = false
local function start()
	if started then return end
	started = true
	log(("start nether=%s lava_light=%s torch=%s"):format(nether and "yes" or "no",
		tostring(config.lava_light == true), tostring(config.torch == true)))
	if config.torch then return torch_scenario() end
	run_list("P", COLUMN_P, function()
		run_list("Q", COLUMN_Q, function()
			run_list("band", BAND, function()
				run_block(finish)
			end)
		end)
	end)
end
grug_core.register_on_preparation_progress(function(status)
	if status.ready then
		log("preparation ready")
		core.after(2, start)
	end
end)
