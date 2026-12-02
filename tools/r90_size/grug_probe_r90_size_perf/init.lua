-- Disposable Round 90 SIZE performance probe (never shipped), staged by
-- tools/r90_size/perf.sh through tools/luanti_headless.sh PROBE=. At the start it logs the
-- Lua heap (after every mod's start, after a full collection, at the first step). With
-- r90sz_auto = true it takes one real client through phases, each logged "PHASE <name>
-- start|end" with the server's step times (mean, max, steps over 100 ms) and the wait
-- for the area's emerge: an ordinary deep cave of the overworld (stand, walk), the
-- Nether's largest cavern (stand, walk round it), a spiral ramp walked down, and a chunk
-- column of the Nether generated with the player parked. The client's own frame figures
-- are its profiler's lines in its log (perf.sh sets profiler_print_interval).
local P = "[r90sz] "
local AUTO = core.settings:get_bool("r90sz_auto", false)
local nether = grug_mapgen.nether
local floor = math.floor
local function log(fmt, ...) core.log("action", P .. fmt:format(...)) end

-- ---- the heap at the start ------------------------------------------------------------
core.register_on_mods_loaded(function()
	local kb = collectgarbage("count")
	collectgarbage("collect")
	log("heap after loading %.0f MiB, after a collection %.0f MiB", kb / 1024,
		collectgarbage("count") / 1024)
end)
local first = true
local steps = {n = 0, sum = 0, max = 0, over = 0}
core.register_globalstep(function(dtime)
	if first then
		first = false
		log("heap at the first step %.0f MiB", collectgarbage("count") / 1024)
	end
	steps.n, steps.sum = steps.n + 1, steps.sum + dtime
	if dtime > steps.max then steps.max = dtime end
	if dtime > 0.1 then steps.over = steps.over + 1 end
end)
local function steps_reset() steps.n, steps.sum, steps.max, steps.over = 0, 0, 0, 0 end
local function steps_line()
	return ("steps %d, mean %.1f ms, max %.0f ms, over 100 ms %d"):format(steps.n,
		steps.n > 0 and steps.sum / steps.n * 1000 or 0, steps.max * 1000, steps.over)
end

-- r90sz_quit: a start alone (no client): shut down a few seconds after the first step
if core.settings:get_bool("r90sz_quit", false) then
	core.after(3, function()
		log("shutdown")
		core.request_shutdown("r90sz start measured", false, 1)
	end)
end

if not AUTO then return end

-- ---- walking cells ---------------------------------------------------------------------
local function walkable(name)
	local def = core.registered_nodes[name]
	return def and def.walkable
end
local function free(x, y, z)
	local n = core.get_node({x = x, y = y, z = z}).name
	local def = core.registered_nodes[n]
	return def ~= nil and not def.walkable and (def.liquidtype or "none") == "none" and
		(def.damage_per_second or 0) <= 0
end
local function cell(x, y, z)
	return walkable(core.get_node({x = x, y = y - 1, z = z}).name) and free(x, y, z) and free(x, y + 1, z)
end
-- the farthest cell (by steps) a walker reaches from s inside keep(x, z), and the path
local DIRS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
local function farthest(s, keep, limit)
	local key = function(x, y, z) return x .. "," .. y .. "," .. z end
	local prev, queue, head = {[key(s.x, s.y, s.z)] = false}, {s}, 1
	while queue[head] and #queue < (limit or 20000) do
		local q = queue[head]; head = head + 1
		for _, d in ipairs(DIRS) do
			for dy = -1, 1 do
				local nx, ny, nz = q.x + d[1], q.y + dy, q.z + d[2]
				local k = key(nx, ny, nz)
				if prev[k] == nil and keep(nx, nz) and cell(nx, ny, nz) then
					prev[k] = q
					queue[#queue + 1] = {x = nx, y = ny, z = nz}
					break
				end
			end
		end
	end
	local path, q = {}, queue[head - 1] or s
	while q do
		table.insert(path, 1, q)
		q = prev[key(q.x, q.y, q.z)]
	end
	return path
end
local function near_cell(x, y, z, r)
	for d = 0, r do
		for dz = -d, d do
			for dx = -d, d do
				for dy = -2, 2 do
					if (math.abs(dx) == d or math.abs(dz) == d) and cell(x + dx, y + dy, z + dz) then
						return {x = x + dx, y = y + dy, z = z + dz}
					end
				end
			end
		end
	end
end

-- ---- the phases ------------------------------------------------------------------------
local player_name
local queue = {}
local function after(t, fn) core.after(t, fn) end
local function run_next()
	local f = table.remove(queue, 1)
	if f then f() else
		log("shutdown")
		core.request_shutdown("r90sz done", false, 1)
	end
end
local function player() return player_name and core.get_player_by_name(player_name) end
local function emerge(center, r, done)
	local t0 = core.get_us_time()
	core.emerge_area(vector.subtract(center, r), vector.add(center, r), function(_, _, left)
		if left == 0 then done((core.get_us_time() - t0) / 1e6) end
	end)
end
local function phase(name, fn)
	queue[#queue + 1] = function()
		steps_reset()
		log("PHASE %s start at %s", name, os.date("%H:%M:%S"))
		fn(function(extra)
			log("PHASE %s end at %s: %s%s", name, os.date("%H:%M:%S"), steps_line(),
				extra and (", " .. extra) or "")
			after(1, run_next)
		end)
	end
end
-- stand at pos looking toward `at` for `secs`
local function stand(pos, at, secs, done)
	local pl = player()
	pl:set_pos({x = pos.x, y = pos.y - 0.5, z = pos.z})
	pl:set_look_horizontal(math.atan2(-(at.x - pos.x), at.z - pos.z))
	pl:set_look_vertical(0.1)
	after(secs, done)
end
-- walk the path at 4 nodes a second (a set_pos every 0.1 s)
local function walk(path, done)
	local i, t = 1, 0
	local function step()
		local pl = player()
		if not pl or i >= #path then return done(#path) end
		t = t + 0.4
		while t >= 1 and i < #path do t = t - 1; i = i + 1 end
		local a, b = path[i], path[math.min(i + 1, #path)]
		local x, y, z = a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t
		pl:set_pos({x = x, y = y - 0.5, z = z})
		if b.x ~= a.x or b.z ~= a.z then pl:set_look_horizontal(math.atan2(-(b.x - a.x), b.z - a.z)) end
		after(0.1, step)
	end
	step()
end

local function plan()
	local L = nether.layout
	if not L then
		log("no layout: nothing to measure")
		log("shutdown")
		return core.request_shutdown("r90sz no layout", false, 1)
	end
	-- 1. an ordinary deep cave of the overworld near the origin
	local cave
	-- (several spots in turn until a cave with a walk of 40 cells is found)
	local CAVES = {{x = 40, y = -200, z = 40}, {x = -160, y = -150, z = 120}, {x = 240, y = -260, z = -180},
		{x = -60, y = -110, z = -260}, {x = 320, y = -180, z = 300}, {x = -300, y = -230, z = -40}}
	phase("deep_cave_stand", function(done)
		local waited, tried = 0, 0
		local function try(i)
			local c = CAVES[i]
			if not c then return done(("no cave found in %d spots, emerge %.1f s"):format(tried, waited)) end
			tried = tried + 1
			emerge(c, 48, function(wait)
				waited = waited + wait
				local floors = core.find_nodes_in_area_under_air({x = c.x - 44, y = c.y - 40, z = c.z - 44},
					{x = c.x + 44, y = c.y + 40, z = c.z + 44}, {"group:stone", "group:cracky", "group:crumbly"})
				local best
				for k = 1, #floors, math.max(1, floor(#floors / 40)) do
					local f = floors[k]
					local s = {x = f.x, y = f.y + 1, z = f.z}
					if cell(s.x, s.y, s.z) then
						local path = farthest(s, function() return true end, 4000)
						if not best or #path > #best then best = path end
					end
				end
				if not best or #best < 40 then return try(i + 1) end
				cave = best
				stand(best[1], best[#best], 15, function()
					done(("emerge wait %.1f s (%d spots), cave path %d cells at y %d"):format(waited, tried,
						#best, best[1].y))
				end)
			end)
		end
		try(1)
	end)
	phase("deep_cave_walk", function(done)
		if not cave then return done("skipped") end
		local path = {}
		for i = 1, math.min(#cave, 80) do path[i] = cave[i] end
		walk(path, function(n) done(("%d cells"):format(n)) end)
	end)
	-- 2. the Nether's largest cavern (not the hall): stand on its edge, walk round it
	local big
	for _, s in ipairs(L.sites) do
		if s.kind ~= "hall" and s.kind ~= "gallery" and (not big or s.r > big.r) then big = s end
	end
	local start, round
	phase("nether_large_stand", function(done)
		emerge({x = big.x, y = big.y, z = big.z}, big.reach + 16, function(wait)
			for d = big.rmin - 2, 1, -1 do
				start = start or near_cell(big.x + d, big.y, big.z, 2)
			end
			if not start then return done("no cell found") end
			local r2 = (big.reach + 1) ^ 2
			round = farthest(start, function(x, z) return (x - big.x) ^ 2 + (z - big.z) ^ 2 <= r2 end, 20000)
			stand(start, {x = big.x, z = big.z}, 15, function()
				done(("site %d %s r %d, emerge wait %.1f s, path %d cells"):format(big.id, big.type,
					big.r, wait, #round))
			end)
		end)
	end)
	phase("nether_large_walk", function(done)
		if not round then return done("skipped") end
		local path = {}
		for i = 1, math.min(#round, 100) do path[i] = round[i] end
		walk(path, function(n) done(("%d cells"):format(n)) end)
	end)
	-- 3. down a spiral ramp
	phase("nether_ramp", function(done)
		local link
		for _, l in ipairs(nether.links()) do
			if l.kind == "ramp" and l.path and not link then link = l end
		end
		if not link then return done("no ramp") end
		local top = link.path[1]
		emerge(top, 48, function(wait)
			walk(link.path, function(n) done(("edge %d, emerge wait %.1f s, %d cells"):format(link.edge,
				wait, n)) end)
		end)
	end)
	-- 4. a chunk column of the band generated, the player parked in the hall
	phase("nether_column", function(done)
		local h = L.hall.arrival
		local pl = player()
		pl:set_pos({x = h.x, y = h.y - 0.5, z = h.z})
		local x = L.hall.centre.x + 400
		local z = L.hall.centre.z + 400
		local lo = grug_core.nether.level_bottom(1)
		local t0 = core.get_us_time()
		core.emerge_area({x = x, y = lo, z = z}, {x = x + 79, y = grug_core.nether.BORDER_BOTTOM_Y, z = z + 79},
			function(_, _, left)
				if left == 0 then done(("column %d..%d at %d,%d in %.1f s"):format(lo,
					grug_core.nether.BORDER_BOTTOM_Y, x, z, (core.get_us_time() - t0) / 1e6)) end
			end)
	end)
	-- 5. with r90sz_shots: three views for the page, after the measured phases (torches
	-- every few cells of what the view shows; perf.sh takes the shot and acknowledges it)
	if core.settings:get_bool("r90sz_shots", false) then
		local function ack()
			local f = io.open(core.get_worldpath() .. "/r90sz_ack", "r")
			if not f then return "" end
			local t = f:read("*l") or ""
			f:close()
			return t
		end
		local function look(pl, from, at)
			local dx, dy, dz = at.x - from.x, at.y - from.y, at.z - from.z
			pl:set_look_horizontal(math.atan2(-dx, dz))
			pl:set_look_vertical(-math.atan2(dy, math.sqrt(dx * dx + dz * dz)))
		end
		-- get() gives the cells to light, the camera's cell and the point it looks at
		local function view(name, get)
			phase("shot_" .. name, function(done)
				local cells, from, at = get()
				if not cells or #cells < 2 then return done("no cells") end
				for i = 1, #cells, 5 do
					local c = cells[i]
					if core.get_node(c).name == "air" then
						core.set_node(c, {name = "default:torch", param2 = 1})
					end
				end
				local pl = player()
				pl:set_pos({x = from.x, y = from.y - 0.5, z = from.z})
				look(pl, {x = from.x, y = from.y + 1.5, z = from.z}, at.y and {x = at.x, y = at.y + 0.5, z = at.z} or at)
				after(6, function()
					log("SHOT %s", name)
					local waited = 0
					local function poll()
						if ack() == name or waited > 40 then return done() end
						waited = waited + 0.5
						after(0.5, poll)
					end
					poll()
				end)
			end)
		end
		local function link_of(pred)
			for _, l in ipairs(nether.links()) do
				if l.path and pred(l) then return l.path end
			end
		end
		local function along(path, i0, ahead)
			if not path then return nil end
			return path, path[math.min(i0, #path)], path[math.min(i0 + ahead, #path)]
		end
		view("largest_cavern", function()
			return round, start, {x = big.x, y = big.y, z = big.z}
		end)
		view("ramp", function()
			return along(link_of(function(l) return l.kind == "ramp" end), 12, 8)
		end)
		view("lava_way_down", function()
			return along(link_of(function(l)
				return l.kind == "descent" and L.ways[l.edge] and L.ways[l.edge].lava
			end), 6, 14)
		end)
	end
	run_next()
end

-- the character created through its own form (tools/r90_gen's capture probe does the
-- same), the form closed and the HUD hidden, so the client draws the world
local function submit(pl, fields)
	for _, fn in ipairs(core.registered_on_player_receive_fields) do
		if fn(pl, "", fields) then return end
	end
end
local function ready_then_plan(tries)
	local pl = player()
	local prep = grug_core.world_preparation_status and grug_core.world_preparation_status()
	if pl and (not prep or prep.ready) and pl:get_meta():get_string("grug_classes:arriving") == "" then
		if not grug_classes.get_class(pl) then
			submit(pl, {faction_accord = "Accord"})
			submit(pl, {race_dwarf = "Dwarf"})
			submit(pl, {class_warrior = "Warrior"})
			submit(pl, {create_character = "Create"})
		end
		after(1, function()
			core.close_formspec(player_name, "")
			local p2 = player()
			-- immortal: the cast still attacks it (their load stays in the numbers), but no
			-- death screen covers the client's view
			local groups = p2:get_armor_groups()
			groups.immortal = 1
			p2:set_armor_groups(groups)
			p2:hud_set_flags({hotbar = false, healthbar = false, crosshair = false, wielditem = false,
				breathbar = false, minimap = false, minimap_radar = false})
			log("character %s", tostring(grug_classes.get_class(p2)))
			after(8, plan)
		end)
	elseif tries < 180 then
		after(1, function() ready_then_plan(tries + 1) end)
	else
		log("not ready after 180 s")
		plan()
	end
end
core.register_on_joinplayer(function(pl)
	if player_name then return end
	player_name = pl:get_player_name()
	core.set_player_privs(player_name, {fly = true, noclip = true, interact = true, shout = true})
	log("joined %s", player_name)
	after(2, function() ready_then_plan(0) end)
end)
