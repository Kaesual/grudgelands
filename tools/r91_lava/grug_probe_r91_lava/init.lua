-- Disposable Round 91 LAVA probe (never shipped), staged by tools/r91_lava/run.sh
-- through tools/luanti_headless.sh PROBE=. It builds the stand-in arena
-- (stand.lua) in one chunk of the Nether band (x -32..47, z -32..47, y
-- -5552..-5473; the hazard prototype's chunk) over what the generator left,
-- and runs the scenario the setting r91lava_scenario names:
--   a  the first boot: the height grid, the idle step, the path, three flows,
--      the writer at the cap and a full drain (costs and lateness), the
--      restore after an unload, then a shutdown with lava lying (the live set
--      is lost as in a crash)
--   b  the second boot on that world: the sweep at the first load clears it
-- Lines "[r91lava] PASS|FAIL|COST|..." go to the server log.
local modpath = core.get_modpath(core.get_current_modname())
local stand = dofile(modpath .. "/stand.lua")
local L = grug_nether.demonic_lava
local storage = core.get_mod_storage()
local us = core.get_us_time
local P = "[r91lava] "

local function log(fmt, ...)
	core.log("action", P .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end
local function check(ok, label)
	log("%s %s", ok and "PASS" or "FAIL", label)
	return ok
end

local C = {x = 24, y = -5540, z = 8}
local S = stand.new(C)
local CHUNK_MIN = {x = -32, y = -5552, z = -32}
local CHUNK_MAX = {x = 47, y = -5473, z = 47}
local NODE = L.NODE

local function wait(seconds)
	local t0 = us()
	while us() - t0 < seconds * 1e6 do coroutine.yield() end
end
local function wait_for(fn, limit)
	local t0 = us()
	while not fn() do
		if limit and us() - t0 > limit * 1e6 then return nil end
		coroutine.yield()
	end
	return (us() - t0) / 1e6
end

local function stats(values)
	local sorted, sum = {}, 0
	for i = 1, #values do sorted[i] = values[i]; sum = sum + values[i] end
	table.sort(sorted)
	local n = #sorted
	local function q(f) return n > 0 and sorted[math.max(1, math.ceil(n * f))] or 0 end
	return ("n %d p50 %.3f p95 %.3f max %.3f mean %.3f"):format(n, q(0.5), q(0.95),
		sorted[n] or 0, n > 0 and sum / n or 0)
end

-- The blocks of the shell, as node positions.
local function blocks()
	local list = {}
	for bx = math.floor(S.shell_min.x / 16), math.floor(S.shell_max.x / 16) do
		for by = math.floor(S.shell_min.y / 16), math.floor(S.shell_max.y / 16) do
			for bz = math.floor(S.shell_min.z / 16), math.floor(S.shell_max.z / 16) do
				list[#list + 1] = {x = bx * 16, y = by * 16, z = bz * 16}
			end
		end
	end
	return list
end
local function forceload(on)
	for _, b in ipairs(blocks()) do
		-- No limit: the stand spans 30 blocks, more than max_forceloaded_blocks.
		if on then core.forceload_block(b, true, -1) else core.forceload_free_block(b, true) end
	end
end
local function any_loaded()
	for _, b in ipairs(blocks()) do
		if core.compare_block_status(b, "loaded") then return true end
	end
	return false
end

-- A digest of the box's nodes, read by VoxelManip (loads saved blocks).
local function digest()
	local vm = core.get_voxel_manip()
	local e1, e2 = vm:read_from_map(S.shell_min, S.shell_max)
	local area = VoxelArea:new({MinEdge = e1, MaxEdge = e2})
	local data, param2 = vm:get_data(), vm:get_param2_data()
	local lava, h = core.get_content_id(NODE), 0
	local count = 0
	for z = S.shell_min.z, S.shell_max.z do
		for y = S.shell_min.y, S.shell_max.y do
			local i = area:index(S.shell_min.x, y, z)
			for _ = S.shell_min.x, S.shell_max.x do
				h = (h * 31 + data[i] * 7 + param2[i]) % 2147483647
				if data[i] == lava then count = count + 1 end
				i = i + 1
			end
		end
	end
	return tostring(h), count
end

local function lava_in_box()
	return #core.find_nodes_in_area(S.minp, S.maxp, {NODE})
end

local function build()
	local vm = core.get_voxel_manip()
	local e1, e2 = vm:read_from_map(S.shell_min, S.shell_max)
	local area = VoxelArea:new({MinEdge = e1, MaxEdge = e2})
	local data, param2 = vm:get_data(), vm:get_param2_data()
	local ids = {rock = core.get_content_id("grug_nether:brimstone"), air = core.get_content_id("air"),
		lava = core.get_content_id("grug_nether:lava")}
	for _, f in ipairs(S.fills) do
		local cid = ids[f.node]
		for z = f.minp.z, f.maxp.z do
			for y = f.minp.y, f.maxp.y do
				for x = f.minp.x, f.maxp.x do
					local i = area:index(x, y, z)
					data[i], param2[i] = cid, 0
				end
			end
		end
	end
	vm:set_data(data)
	vm:set_param2_data(param2)
	vm:write_to_map(true)
end

-- The writer's step, timed: every step that handled an event is recorded.
local step_costs, step_events, late = {}, 0, {}
local recording = nil
local original_step = L.step
L.step = function(now)
	step_events = 0
	local t0 = us()
	original_step(now)
	local cost = us() - t0
	if step_events > 0 and recording then
		recording[#recording + 1] = {us = cost, events = step_events}
	end
end
L.trace = function(kind, r, due, now)
	step_events = step_events + 1
	late[#late + 1] = (now - due) * 1000
end
local function record(label, fn)
	recording, late = {}, {}
	fn()
	local costs, full, events = {}, {}, 0
	for _, c in ipairs(recording) do
		costs[#costs + 1] = c.us / 1000
		events = events + c.events
		if c.events >= L.MAX_PER_STEP then full[#full + 1] = c.us / 1000 end
	end
	log("COST %s: %d events over %d steps; step ms %s; steps at the cap ms %s", label, events,
		#recording, stats(costs), stats(full))
	log("LATE %s: ms %s", label, stats(late))
	recording = nil
end

local function settled(s)
	local live, pending = L.count(s)
	return live == 0 and pending == 0
end

-- ---- a ---------------------------------------------------------------------------------

local function scenario_a()
	local t = wait_for(function() return grug_core.world_preparation_status().ready end, 600)
	log("world preparation ready after %s s", t and ("%.1f"):format(t) or "never")
	local done = false
	local t0 = us()
	core.emerge_area(vector.subtract(CHUNK_MIN, 80), vector.add(CHUNK_MAX, 80),
		function(_, _, remaining) if remaining == 0 then done = true end end)
	wait_for(function() return done end, 600)
	log("EMERGE 27 chunks round the stand in %.1f s (done %s)", (us() - t0) / 1e6, tostring(done))
	t0 = us()
	build()
	log("STAND built in %.1f ms", (us() - t0) / 1000)
	forceload(true)
	wait(3)
	local before = digest()
	storage:set_string("digest", before)

	-- The height grid read from the map is the stand's.
	t0 = us()
	local grid = L.read_heights(S.minp, S.maxp)
	local read_ms = (us() - t0) / 1000
	local same = true
	for x = S.minp.x, S.maxp.x do
		for z = S.minp.z, S.maxp.z do
			if grid[x][z] ~= S.heights[x][z] then same = false end
		end
	end
	check(same, ("HEIGHTS the grid read from the map is the stand's (%.2f ms, %d x %d x %d)"):format(
		read_ms, S.maxp.x - S.minp.x + 1, S.maxp.y - S.minp.y + 1, S.maxp.z - S.minp.z + 1))

	-- The idle step: no session; then a session with nothing due.
	local function idle(label)
		local n = 20000
		local t1 = us()
		for _ = 1, n do original_step() end
		log("COST idle step %s: %.3f us a call (%d calls)", label, (us() - t1) / n, n)
	end
	idle("without a session")
	local s = assert(L.open({minp = S.minp, maxp = S.maxp, heights = grid}))
	check(L.open({minp = S.minp, maxp = S.maxp, heights = grid}) == nil, "SESSION a second over the arena is refused")
	L.schedule(s, stand.path_cells(S)[1], L.now() + 3600, L.now() + 3601)
	idle("with a session and one cell due in an hour")
	L.drain(s)
	wait(0.2)

	-- The path's closure: 102 cells at once, 4 s.
	record("path 102 cells", function()
		L.fill(s, stand.path_cells(S), L.now() + 0.1, L.now() + 4.1)
		wait_for(function() return settled(s) end, 30)
	end)
	check(lava_in_box() == 0 and digest() == before, "PATH every cell back to air, the box unchanged")

	-- Three flows at once (the fixture's shapes: crown centre 25, middle ring
	-- 36, rim 17 on its own).
	local flows = {}
	record("three flows", function()
		local at = L.now() + 0.1
		flows[1] = L.flow(s, L.feet(s, C.x, C.z), at)
		flows[2] = L.flow(s, L.feet(s, C.x - 8, C.z), at)
		flows[3] = L.flow(s, L.feet(s, C.x + 2, C.z + 11), at)
		wait(6)
		log("FLOW written crown %d, middle %d, rim %d; in the box now %d", flows[1].written,
			flows[2].written, flows[3].written, lava_in_box())
		wait_for(function() return settled(s) end, 60)
	end)
	check(lava_in_box() == 0 and digest() == before, "FLOW drained by its clock, the box unchanged")

	-- The writer at the cap, then a full drain.
	local all = {}
	for _, list in ipairs({stand.plateau_cells(S), stand.path_cells(S), stand.column_cells(S),
			stand.beach_cells(S)}) do
		for _, c in ipairs(list) do all[#all + 1] = c end
	end
	record(("cap: %d cells scheduled at once"):format(#all), function()
		L.fill(s, all, L.now() + 0.1, L.now() + 3600)
		wait_for(function() return select(2, L.count(s)) == 0 end, 30)
	end)
	local live = L.count(s)
	check(live == L.MAX_LIVE and lava_in_box() == L.MAX_LIVE, ("BOUND %d live, %d in the box"):format(
		live, lava_in_box()))
	record("full drain of 900", function()
		L.drain(s)
		wait_for(function() return settled(s) end, 30)
	end)
	check(lava_in_box() == 0 and digest() == before, "DRAIN no cell left, the box unchanged")

	-- The restore after an unload: the path stays live, 40 beach cells vanish
	-- while their blocks are out of memory.
	local path, beach = stand.path_cells(S), {}
	for i = 1, 40 do beach[i] = stand.beach_cells(S)[i] end
	L.fill(s, path, L.now() + 0.1, L.now() + 3600)
	L.fill(s, beach, L.now() + 0.1, L.now() + 3600)
	wait(1)
	check(lava_in_box() == #path + #beach, "UNLOAD " .. lava_in_box() .. " cells lie before the unload")
	forceload(false)
	local old = core.settings:get("server_unload_unused_data_timeout")
	core.settings:set("server_unload_unused_data_timeout", "1")
	t = wait_for(function() return not any_loaded() end, 60)
	check(t ~= nil, ("UNLOAD every block of the stand out of memory (after %s s)"):format(
		t and ("%.1f"):format(t) or "never"))
	local in_beach = {}
	for _, c in ipairs(beach) do in_beach[c.x .. "," .. c.z] = true end
	L.drain(s, nil, function(r) return r.y == S.F + 1 and in_beach[r.x .. "," .. r.z] end)
	wait(0.3)
	check(not L.is_live(beach[1]) and L.is_live(path[1]),
		"UNLOAD a vanish in an unloaded block leaves the live set, the path stays live")
	core.settings:set("server_unload_unused_data_timeout", old or "29")
	local swept0 = L.swept
	local _, saved = digest() -- loads the blocks (VoxelManip), no activation yet
	log("UNLOAD the saved blocks hold %d demonic lava cells", saved)
	forceload(true)
	t = wait_for(function() return L.swept - swept0 >= #beach end, 30)
	wait(1)
	local path_lava = 0
	for _, c in ipairs(path) do if core.get_node(c).name == NODE then path_lava = path_lava + 1 end end
	check(t ~= nil and L.swept - swept0 == #beach,
		("UNLOAD the sweep at the next activation took the %d vanished cells (after %s s)"):format(
			L.swept - swept0, t and ("%.1f"):format(t) or "never"))
	check(path_lava == #path and lava_in_box() == #path, "UNLOAD the live path cells were kept")

	-- The restart: plateau and path lie live, the server shuts down.
	L.drain(s)
	wait_for(function() return settled(s) end, 30)
	check(digest() == before, "RESTART the box is the stand before the last cover")
	local cover = {}
	for _, list in ipairs({stand.plateau_cells(S), stand.path_cells(S)}) do
		for _, c in ipairs(list) do cover[#cover + 1] = c end
	end
	L.fill(s, cover, L.now() + 0.1, L.now() + 3600)
	wait_for(function() return select(2, L.count(s)) == 0 end, 30)
	storage:set_int("expect", lava_in_box())
	log("RESTART %d cells lie live; shutting down without a drain", lava_in_box())
	wait(6) -- past a map save interval
end

-- ---- b ---------------------------------------------------------------------------------

local function scenario_b()
	wait_for(function() return grug_core.world_preparation_status().ready end, 600)
	local expect = storage:get_int("expect")
	check(not any_loaded(), "RESTART the stand's blocks are not in memory at the start")
	check(not L.is_live(stand.path_cells(S)[1]), "RESTART the live set is empty")
	local _, saved = digest() -- loads the blocks without activating them
	check(saved == expect and expect > 0, ("RESTART the map saved the %d cells (%d expected)"):format(saved, expect))
	local t0 = us()
	forceload(true)
	local t = wait_for(function() return lava_in_box() == 0 end, 30)
	log("RESTART swept %d cells at the first activation, %.1f s after the forceload", L.swept, (us() - t0) / 1e6)
	check(t ~= nil and L.swept == expect, "RESTART the sweep cleared every saved cell")
	check(digest() == storage:get_string("digest"), "RESTART the box is the stand before the lava")
end

local scenario = core.settings:get("r91lava_scenario") or ""
local scenarios = {a = scenario_a, b = scenario_b}
if scenarios[scenario] then
	local thread = coroutine.create(function()
		log("scenario %s start", scenario)
		scenarios[scenario]()
		log("scenario %s end", scenario)
		log("shutdown")
		core.request_shutdown("probe done", false, 0)
	end)
	local failed = false
	core.register_globalstep(function()
		if failed or coroutine.status(thread) == "dead" then return end
		local ok, err = coroutine.resume(thread)
		if not ok then
			failed = true
			log("SCENARIO ERROR " .. debug.traceback(thread, tostring(err)))
			log("shutdown")
			core.request_shutdown("probe failed", false, 0)
		end
	end)
end
