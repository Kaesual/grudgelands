-- Round 91 LAVA fixture (plain Lua 5.1, a fake engine): the demonic lava of
-- mods/ITEMS/grug_nether/demonic_lava.lua, its writer, flow, bound, drain and
-- sweep, on flat test pads and on the stand-in arena the probe builds too
-- (grug_probe_r91_lava/stand.lua).
--   N  the node: lava damage (the real environment_damage.lua), the creatures'
--      danger test (the real is_node_dangerous cut from mobs/api.lua), the
--      light flags of air, no liquid, no keep
--   W  the writer: only into air, a torch skipped, a vanish never removes what
--      someone put there, more than 64 due cells over steps in due order, a
--      late step shifts nothing, a cell joined keeps the later vanish
--   F  the flow: rings on the clock, a torch blocks, never climbs, only down
--      where it can, the cap of 48, the shapes on the stand
--   B  the bound: MAX_LIVE (1,050) live, the latest due cut
--   D  the drain and the close; sessions: overlap refused, disjoint independent
--   S  the sweep: orphans to air, live kept, an unloaded vanish left to it, a
--      restart's empty live set clears all
--   H  the height grid of the stand, the furrow's line
-- Usage: luajit tools/r91_lava/portable_test.lua <repo>
local repo = arg[1] or "."

local failures, checks = 0, 0
local function check(ok, label)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL " .. label)
	end
end
local function eq(a, b, label)
	check(a == b, label .. " (" .. tostring(a) .. " vs " .. tostring(b) .. ")")
end
local function read(path)
	local f = assert(io.open(repo .. "/" .. path, "r"))
	local text = f:read("*a")
	f:close()
	return text
end
local floor = math.floor

-- ---- The fake engine ---------------------------------------------------------------

local world = {}       -- "x,y,z" -> node name (air when absent)
local unloaded = {}    -- block key -> true
local swaps = 0
local function key(x, y, z) return x .. "," .. y .. "," .. z end
local function bkey(x, y, z) return floor(x / 16) .. "," .. floor(y / 16) .. "," .. floor(z / 16) end
local ids, names_by_id = {}, {}
local function id(name)
	if not ids[name] then
		names_by_id[#names_by_id + 1] = name
		ids[name] = #names_by_id
	end
	return ids[name]
end
local nodes, lbms = {}, {}
local function name_at(x, y, z) return world[key(x, y, z)] or "air" end
local function set(x, y, z, name) world[key(x, y, z)] = name ~= "air" and name or nil end

core = {
	registered_nodes = nodes,
	register_node = function(name, def)
		def.name = name
		nodes[name] = def
	end,
	register_lbm = function(def) lbms[#lbms + 1] = def end,
	register_globalstep = function() end,
	register_on_mods_loaded = function() end,
	get_us_time = function() return 0 end,
	get_item_group = function(name, group)
		local def = nodes[name]
		return def and def.groups and def.groups[group] or 0
	end,
	get_content_id = id,
	get_name_from_content_id = function(c) return names_by_id[c] end,
	get_node_raw = function(x, y, z)
		if unloaded[bkey(x, y, z)] then return id("ignore"), 0, 0, false end
		return id(name_at(x, y, z)), 0, 0, true
	end,
	swap_node = function(pos, node)
		assert(not unloaded[bkey(pos.x, pos.y, pos.z)], "swap_node on an unloaded block")
		swaps = swaps + 1
		set(pos.x, pos.y, pos.z, node.name)
	end,
	log = function() end,
}
core.bulk_swap_node = function(list, node)
	for _, pos in ipairs(list) do core.swap_node(pos, node) end
end
core.register_node("air", {walkable = false, groups = {}})
core.register_node("grug_nether:brimstone", {groups = {}})
core.register_node("grug_nether:lava", {walkable = false, groups = {lava = 3}})
core.register_node("default:torch", {walkable = false, groups = {torch = 1}})
default = {LIGHT_MAX = 14}

grug_core = {register_player_pass = function() end}
grug_core.nether = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
dofile(repo .. "/mods/CORE/grug_core/environment_damage.lua")

local NODE = "grug_nether:demonic_lava"
local L
local function load_module()
	grug_nether = {}
	lbms = {}
	dofile(repo .. "/mods/ITEMS/grug_nether/demonic_lava.lua")
	L = grug_nether.demonic_lava
	return L
end
local function fresh()
	world, unloaded = {}, {}
	return load_module()
end

-- Every demonic lava cell of the fake world.
local function lava_cells()
	local result = {}
	for k, name in pairs(world) do
		if name == NODE then
			local x, y, z = k:match("^(-?%d+),(-?%d+),(-?%d+)$")
			result[#result + 1] = {x = tonumber(x), y = tonumber(y), z = tonumber(z)}
		end
	end
	return result
end
local function lava_count() return #lava_cells() end
local function is_lava(x, y, z) return name_at(x, y, z) == NODE end

-- Steps from t0 to t1 every dt (the server's steps), the last one at t1.
local function run(t0, t1, dt)
	local n = floor((t1 - t0) / dt + 1e-6)
	for i = 0, n do L.step(t0 + i * dt) end
	if t0 + n * dt < t1 then L.step(t1) end
end

-- A flat pad of floor y = P, columns [x0, x1] x [z0, z1], and its session spec.
local P = grug_core.nether.TOP_Y - 600
local function pad(x0, x1, z0, z1, level_at)
	local heights = {}
	for x = x0, x1 do
		heights[x] = {}
		for z = z0, z1 do
			local h = P + (level_at and level_at(x, z) or 0)
			heights[x][z] = h
			set(x, h, z, "grug_nether:brimstone")
		end
	end
	return {minp = {x = x0, y = P - 2, z = z0}, maxp = {x = x1, y = P + 6, z = z1}, heights = heights}
end

-- ---- N: the node -------------------------------------------------------------------

do
	fresh()
	local def = nodes[NODE]
	check(def ~= nil, "N the node is registered")
	eq(def.groups.lava, 3, "N it is in the lava group")
	check(def.liquidtype == nil and (def.groups.liquid or 0) == 0, "N it is no liquid: the engine moves nothing")
	check((def.groups.nether_keep or 0) == 0, "N not in nether_keep: a generator rewrite erases it")
	check(def.walkable == false and def.liquid_move_physics == true, "N a body sinks into it and moves like in lava")
	eq(def.move_resistance, 3, "N thinner than the lake (3, the prototype's)")
	check(def.pointable == false and def.diggable == false and def.buildable_to == false and
		def.floodable == false and def.is_ground_content == false, "N not pointable, diggable, buildable or floodable")
	eq(def.drop, "", "N drops nothing")
	-- Air's lighting flags (paramtype light, light propagates, sunlight
	-- propagates, light 0): a swap keeps the cell's light (map.cpp).
	check(def.paramtype == "light" and def.sunlight_propagates == true and def.light_source == 0,
		"N the same lighting flags as air")
	check(def.damage_per_second > 0, "N the engine's node-damage tick is on")
	local reason = {type = "node_damage", from = "engine", node = NODE}
	check(grug_core.is_engine_lava_damage(reason), "N its tick is engine lava damage (combat.lua: 20 % of the pool)")
	check(grug_core.bypasses_absorb(reason), "N no shield soaks it")
	eq(grug_core.lava_damage(2157), 432, "N a level-60 Mage loses 20 % a second")
	eq(grug_core.lava_damage(3235), 647, "N a level-60 Warrior loses 20 % a second")
	check(grug_core.is_hazard_damage(reason), "N hazard damage: a boat's rider stays seated")
	check(not grug_core.should_suffocate(def, false, false), "N a head in it does not suffocate")
	-- The creatures: the real is_node_dangerous of the vendored mobs_redo.
	local api = read("mods/ENTITIES/mobs/api.lua")
	local s = api:find("local function is_node_dangerous(self, nodename)", 1, true)
	local e = s and api:find("\nend\n", s, true)
	check(s ~= nil and e ~= nil, "N is_node_dangerous found in mobs/api.lua")
	if s and e then
		local chunk = assert(loadstring("local core = ...\n" .. api:sub(s, e + 4) .. "return is_node_dangerous"))
		local dangerous = chunk(core)
		check(dangerous({water_damage = 0, lava_damage = 4, fire_damage = 0}, NODE) == true,
			"N a creature with lava damage keeps away from it (and grug_nav paths round it)")
		check(dangerous({water_damage = 0, lava_damage = 0, fire_damage = 0, node_damage = true}, NODE) == true,
			"N even one without lava damage, by its node damage")
	end
	-- The texture the tint script writes.
	local f = io.open(repo .. "/mods/ITEMS/grug_nether/textures/grug_nether_demonic_lava_animated.png", "rb")
	check(f ~= nil and def.tiles[1].name == "grug_nether_demonic_lava_animated.png", "N its tile ships")
	if f then f:close() end
	eq(#lbms, 1, "N one LBM")
	check(lbms[1].run_at_every_load == true and lbms[1].nodenames[1] == NODE, "N the LBM runs at every load, on the node")
end

-- ---- W: the writer -----------------------------------------------------------------

do
	fresh()
	local spec = pad(0, 39, 0, 39)
	local s = assert(L.open(spec))
	local y = P + 1
	-- A torch in one cell, a stone block in another.
	set(5, y, 5, "default:torch")
	set(6, y, 5, "grug_nether:brimstone")
	local cells = {}
	for x = 0, 9 do cells[#cells + 1] = {x = x, y = y, z = 5} end
	local taken, report = L.fill(s, cells, 1, 5)
	eq(taken, 10, "W ten cells taken")
	eq(L.fill(s, {{x = 50, y = y, z = 5}}, 1, 5), 0, "W a cell outside the box is refused")
	check(not L.schedule(s, {x = 1, y = y, z = 1}, 3, 3), "W an empty span is refused")
	check(not L.schedule(s, {x = 1, y = y, z = 1}, math.huge, math.huge) and
		not L.schedule(s, {x = 1, y = y, z = 1}, 0 / 0, 3), "W an appear time that is not finite is refused")
	run(0, 1, 0.05)
	eq(lava_count(), 8, "W eight written: the torch's and the block's cells are skipped")
	eq(report.written, 8, "W the report: eight written")
	check(#report.skipped == 2 and report.skipped[1].why == "blocked" and report.skipped[1].x == 5 and
		report.skipped[2].x == 6, "W the report names the two blocked cells (the torch's first)")
	eq(name_at(5, y, 5), "default:torch", "W the torch stays")
	eq(name_at(6, y, 5), "grug_nether:brimstone", "W the block stays")
	-- Someone puts a torch where the lava is; the vanish leaves it.
	set(2, y, 5, "default:torch")
	run(1.05, 5, 0.05)
	eq(lava_count(), 0, "W every lava cell vanished on time")
	eq(name_at(2, y, 5), "default:torch", "W a vanish never removes a node put there in between")
	eq(select(1, L.count(s)), 0, "W no live cell left")

	-- More than MAX_PER_STEP due cells: spread over steps in due order.
	local cap = L.MAX_PER_STEP
	eq(cap, 128, "W the cap is 128 a step")
	local order = {}
	L.trace = function(kind, r, due, now, result)
		if kind == "appear" then order[#order + 1] = {x = r.x, z = r.z, due = due, now = now, result = result} end
	end
	local many, early = {}, {}
	for x = 0, 39 do for z = 10, 13 do many[#many + 1] = {x = x, y = y, z = z} end end -- 160 at t 10
	for x = 0, 9 do early[#early + 1] = {x = x, y = y, z = 14} end                    -- 10 at t 9.9
	L.fill(s, many, 10, 20)
	L.fill(s, early, 9.9, 20)
	L.step(10)
	eq(#order, cap, "W a step takes MAX_PER_STEP due cells")
	check(order[1].due == 9.9 and order[10].due == 9.9 and order[11].due == 10,
		"W in due order: the earlier ten first")
	check(order[11].x == 0 and order[11].z == 10 and order[12].z == 11,
		"W equal due times in the order scheduled")
	L.step(10.05)
	eq(#order, 170, "W the rest on the next step")
	eq(lava_count(), 170, "W all 170 written")

	-- A late step shifts nothing after it: due 30 and 30.5; the step at 30.4
	-- writes the first late, the second still comes at 30.5, and the first
	-- vanishes at its own absolute time 31, not 30.4 + 1.
	L.drain(s, 10.1)
	run(10.1, 10.2, 0.05)
	eq(lava_count(), 0, "W drained before the clock test")
	order = {}
	L.schedule(s, {x = 1, y = y, z = 20}, 30, 31)
	L.schedule(s, {x = 2, y = y, z = 20}, 30.5, 32)
	L.step(29.9)
	eq(#order, 0, "W nothing before its time")
	L.step(30.4)
	check(#order == 1 and is_lava(1, y, 20), "W the late step writes the first cell")
	L.step(30.45)
	check(not is_lava(2, y, 20), "W the second is not pulled forward")
	L.step(30.5)
	check(is_lava(2, y, 20), "W the second comes at its own time")
	L.step(30.99)
	check(is_lava(1, y, 20), "W the first still lies before its absolute vanish")
	L.step(31)
	check(not is_lava(1, y, 20), "W and goes at 31")
	L.step(32)
	eq(lava_count(), 0, "W both gone")

	-- A cell scheduled again while live joins: it keeps the later vanish.
	L.schedule(s, {x = 3, y = y, z = 22}, 40, 45)
	L.schedule(s, {x = 3, y = y, z = 22}, 41, 48)
	L.schedule(s, {x = 3, y = y, z = 22}, 42, 44)
	run(40, 47.9, 0.1)
	check(is_lava(3, y, 22), "W a joined cell keeps the later vanish (48)")
	eq(select(1, L.count(s)), 1, "W one live cell, not three")
	L.step(48)
	check(not is_lava(3, y, 22), "W and goes then")
	L.trace = nil
	L.close(s)
end

-- ---- F: the flow -------------------------------------------------------------------

do
	fresh()
	local s = assert(L.open(pad(0, 20, 0, 20)))
	local y = P + 1
	local f = L.flow(s, {x = 10, y = y, z = 10}, 0)
	L.step(0)
	eq(lava_count(), 1, "F the source at its time")
	L.step(0.6)
	eq(lava_count(), 13, "F a late step writes every ring due (1 + 4 + 8), the next not yet")
	L.step(0.75)
	eq(lava_count(), 25, "F on flat ground: a diamond of three level steps (25 cells)")
	L.step(1.0)
	eq(lava_count(), 25, "F the budget spent, it stops")
	eq(f.planned, 25, "F 25 planned")
	run(1.0, 11.9, 0.1)
	eq(lava_count(), 25, "F all still lie before the source's 12 s")
	L.step(12)
	check(not is_lava(10, y, 10) and is_lava(11, y, 10), "F the source drains first, at 12 s")
	L.step(12.25)
	eq(lava_count(), 20, "F then ring by ring in the order it came")
	L.step(12.5)
	eq(lava_count(), 12, "F the second ring")
	run(12.3, 12.8, 0.05)
	eq(lava_count(), 0, "F all gone at 12.75 s")

	-- A torch blocks: its cell is skipped and the cells only reachable
	-- through it stay dry.
	set(11, y, 10, "default:torch")
	L.flow(s, {x = 10, y = y, z = 10}, 20)
	run(20, 21, 0.05)
	eq(lava_count(), 22, "F a torch blocks: 25 less the torch's cell and the two behind it")
	eq(name_at(11, y, 10), "default:torch", "F the torch stays")
	check(not is_lava(12, y, 10) and not is_lava(13, y, 10), "F nothing behind the torch")
	-- Live lava blocks a second flow; it does not extend it.
	local g = L.flow(s, {x = 10, y = y, z = 14}, 21)
	run(21, 22, 0.05)
	check(g.written < 25, "F a second flow stops at the first's lava (" .. g.written .. " written)")
	L.close(s)
	run(22, 22.5, 0.05)
	eq(lava_count(), 0, "F the close drains both")

	-- Never climbs; only down where it can. A step: x >= 15 one lower, a
	-- terrace x <= 5 one higher.
	fresh()
	s = assert(L.open(pad(0, 20, 0, 20, function(x)
		if x >= 15 then return -1 elseif x <= 5 then return 1 end
		return 0
	end)))
	-- A source beside the lower step: its next ring is the one cell down only.
	L.flow(s, {x = 14, y = y, z = 10}, 0)
	run(0, 0.3, 0.05)
	eq(lava_count(), 2, "F beside a lower cell it spreads only down")
	check(is_lava(15, y - 1, 10), "F into the lower cell's feet")
	run(0.3, 3, 0.05)
	check(lava_count() > 2, "F and spreads on down there")
	-- A source two from the higher terrace: its level diamond stops at the rise.
	L.flow(s, {x = 7, y = y, z = 10}, 3)
	run(3, 5, 0.05)
	local up, level = 0, 0
	for _, c in ipairs(lava_cells()) do
		if c.x <= 5 then up = up + 1 elseif c.x <= 10 then level = level + 1 end
	end
	eq(up, 0, "F never onto the higher terrace")
	check(level > 0, "F but level beside it (" .. level .. ")")
	L.close(s)
	run(5, 5.5, 0.05)
	eq(lava_count(), 0, "F closed and drained")
end

-- On the stand: the shapes the relief makes (printed), the cap, never climbing.
local stand_mod = dofile(repo .. "/tools/r91_lava/grug_probe_r91_lava/stand.lua")
local function build_stand(c)
	local S = stand_mod.new(c)
	local key_node = {rock = "grug_nether:brimstone", air = "air", lava = "grug_nether:lava"}
	for _, f in ipairs(S.fills) do
		local name = key_node[f.node]
		for x = f.minp.x, f.maxp.x do
			for yy = f.minp.y, f.maxp.y do
				for z = f.minp.z, f.maxp.z do set(x, yy, z, name) end
			end
		end
	end
	return S
end

do
	fresh()
	local S = build_stand({x = 24, y = P, z = 8})
	-- H: the height grid read from the world is the stand's.
	set(24 + 14, P + 1, 8 + 3, "default:torch")
	local grid = L.scan_heights(S.minp, S.maxp, name_at)
	local same, total = true, 0
	for x = S.minp.x, S.maxp.x do
		for z = S.minp.z, S.maxp.z do
			if grid[x][z] ~= S.heights[x][z] then same = false end
			if grid[x][z] then total = total + 1 end
		end
	end
	check(same, "H the scanned grid is the stand's (a torch on the rim looked through)")
	print(("H the stand: %d floor columns, plateau %d"):format(total, #stand_mod.plateau_cells(S)))
	set(24 + 14, P + 1, 8 + 3, "air")

	local s = assert(L.open({minp = S.minp, maxp = S.maxp, heights = grid}))
	local cases = {
		-- (the stand's plateau at radius 16 since Round 91.1: rim 11.5 .. 16, middle ring
		-- 6.5 .. 11.5, crown 6.5)
		{"rim, outer edge", 24 + 16, 8},
		{"rim, one in from the edge", 24 + 15, 8},
		{"rim, middle of the ring", 24 + 14, 8 + 2},
		{"middle ring", 24 + 9, 8},
		{"middle ring, inner edge", 24 + 7, 8 + 1},
		{"crown, edge", 24 + 6, 8},
		{"crown, centre", 24, 8},
		{"path", 24 - 30, 8},
	}
	local t = 0
	for _, case in ipairs(cases) do
		local src = L.feet(s, case[2], case[3])
		local level = src.y - 1
		local f = L.flow(s, src, t)
		run(t, t + 11.9, 0.05)
		local cells = lava_cells()
		local climbed, by_level = 0, {}
		for _, c in ipairs(cells) do
			if c.y - 1 > level then climbed = climbed + 1 end
			local lv = c.y - 1 - P
			by_level[lv] = (by_level[lv] or 0) + 1
		end
		print(("F stand flow from the %s: %d cells (rim %d, middle %d, crown %d)"):format(case[1],
			#cells, by_level[0] or 0, by_level[1] or 0, by_level[2] or 0))
		eq(climbed, 0, "F " .. case[1] .. ": never above the source")
		check(#cells <= L.FLOW_MAX_CELLS and f.written == #cells, "F " .. case[1] .. ": at most 48")
		run(t + 12, t + 16, 0.05)
		eq(lava_count(), 0, "F " .. case[1] .. ": drained by its clock")
		t = t + 20
	end
	-- H: the furrow across the plateau, 3 wide, in order along the line.
	local from, to = {x = 24 - 10, y = P + 1, z = 8}, {x = 24 + 10, y = P + 1, z = 8}
	local line = L.furrow_cells(s, from, to)
	eq(#line, 63, "H the furrow over 20 nodes: 21 columns x 3")
	local ordered = true
	for i = 2, #line do if line[i].d < line[i - 1].d then ordered = false end end
	check(ordered, "H in order along the line")
	check(line[1].x == 14 and line[#line].x == 34, "H from end to end")
	eq(L.furrow(s, from, to, t), 63, "H all scheduled")
	run(t, t + 0.95, 0.05)
	eq(lava_count(), 30, "H after 0.95 s at 10 nodes a second: the first ten columns")
	run(t + 1, t + 2.1, 0.05)
	eq(lava_count(), 63, "H the whole line after 2 s")
	run(t + 2.1, t + 8.95, 0.05)
	check(lava_count() > 0 and lava_count() < 63, "H the first columns gone after 8 s, the last still lying")
	run(t + 9, t + 10.1, 0.05)
	eq(lava_count(), 0, "H all gone 8 s after each arrived")
	local diag = L.furrow_cells(s, {x = 14, y = 0, z = 0}, {x = 34, y = 0, z = 16})
	check(#diag > 0, "H a diagonal line has cells (" .. #diag .. ")")

	-- B: the bound. Plateau, path, beach and column: more than MAX_LIVE cells.
	local all = {}
	for _, list in ipairs({stand_mod.plateau_cells(S), stand_mod.path_cells(S),
			stand_mod.column_cells(S), stand_mod.beach_cells(S)}) do
		for _, c in ipairs(list) do all[#all + 1] = c end
	end
	check(#all > L.MAX_LIVE, "B more cells than the bound (" .. #all .. ")")
	t = t + 20
	local results = {}
	L.trace = function(kind, r, due, now, result)
		if kind == "appear" then results[result] = (results[result] or 0) + 1 end
	end
	local all_taken, all_report = L.fill(s, all, t, t + 30)
	eq(all_taken, #all, "B all scheduled")
	local steps = 0
	while select(2, L.count(s)) > 0 and steps < 100 do
		L.step(t + steps * 0.05)
		steps = steps + 1
	end
	eq(lava_count(), L.MAX_LIVE, "B MAX_LIVE live at once")
	eq(results.cut, #all - L.MAX_LIVE, "B the rest cut")
	check(all_report.written == L.MAX_LIVE and #all_report.skipped == #all - L.MAX_LIVE and
		all_report.skipped[1].why == "cut", "B the report: MAX_LIVE written, the rest skipped as cut")
	eq(steps, math.ceil(#all / L.MAX_PER_STEP), "B at MAX_PER_STEP a step")
	check(is_lava(all[L.MAX_LIVE].x, all[L.MAX_LIVE].y, all[L.MAX_LIVE].z) and
		not is_lava(all[L.MAX_LIVE + 1].x, all[L.MAX_LIVE + 1].y, all[L.MAX_LIVE + 1].z),
		"B the latest in order are the ones cut")
	L.trace = nil

	-- D: the drain with a filter (the plateau first), then the rest 10 s
	-- later; then nothing is left.
	local cx = 24
	local function on_plateau(r) return r.x >= cx - stand_mod.PLATEAU_R end
	local now = t + 5
	L.drain(s, now, on_plateau)
	L.drain(s, now + 10, function(r) return not on_plateau(r) end)
	run(now, now + 1, 0.05)
	local left = lava_cells()
	local plateau_left = 0
	for _, c in ipairs(left) do if c.x >= cx - stand_mod.PLATEAU_R then plateau_left = plateau_left + 1 end end
	eq(plateau_left, 0, "D the plateau's cells drained first")
	check(#left > 0, "D the path's and the beach's still lie (" .. #left .. ")")
	run(now + 1, now + 9.9, 0.05)
	check(lava_count() == #left, "D until their own time")
	run(now + 10, now + 11, 0.05)
	eq(lava_count(), 0, "D the drain leaves no cell")
	local live_n, pending_n = L.count(s)
	check(live_n == 0 and pending_n == 0, "D nothing live or pending")

	-- Sessions: an overlapping box refused, a disjoint one independent, the
	-- box free again after the close; outside the Nether refused.
	local again, why = L.open({minp = S.minp, maxp = S.maxp, heights = grid})
	check(again == nil and why == "busy", "D a second session over the same arena is refused")
	local other = L.open(pad(200, 209, 0, 9))
	check(other ~= nil, "D a disjoint session opens")
	L.fill(s, stand_mod.path_cells(S), now + 20, now + 40)
	L.fill(other, {{x = 200, y = P + 1, z = 0}}, now + 20, now + 25)
	run(now + 20, now + 22, 0.05)
	L.close(s)
	run(now + 22, now + 22.2, 0.05)
	check(is_lava(200, P + 1, 0), "D closing one leaves the other's cells")
	check(lava_count() == 1, "D the closed one's cells all gone")
	local reopened = L.open({minp = S.minp, maxp = S.maxp, heights = grid})
	check(reopened ~= nil, "D the arena opens again once its cells are gone")
	check(not L.flow(reopened, {x = 24 + 18, y = P, z = 8}, now), "D a flow over the lake writes nothing")
	local up, why2 = L.open({minp = {x = 0, y = 10, z = 0}, maxp = {x = 5, y = 12, z = 5}})
	check(up == nil and why2 == "outside the Nether", "D a box above the Nether is refused")
	L.close(reopened)
	L.close(other)
	run(now + 30, now + 30.2, 0.05)
end

-- ---- M: attempts leave nothing behind; close(s, at) ---------------------------------

do
	fresh()
	local y = P + 1
	local spec = pad(0, 29, 0, 29)
	local cells = {}
	for x = 0, 29 do for z = 0, 19 do cells[#cells + 1] = {x = x, y = y, z = z} end end -- 600
	local t = 0
	for attempt = 1, 200 do
		local s = assert(L.open(spec), "M attempt " .. attempt .. " opens")
		-- "Until drained": the path and the foreclosure.
		L.fill(s, cells, t, math.huge)
		run(t, t + 0.25, 0.05)
		if attempt == 1 then eq(lava_count(), 600, "M an attempt's 600 cells lie") end
		L.close(s)
		run(t + 0.3, t + 0.6, 0.05)
		t = t + 1
	end
	eq(lava_count(), 0, "M 200 attempts until drained: no cell left")
	local events, open_sessions, live_cells = L.stats()
	eq(events, 0, "M the heap is empty after the last attempt (no stale far vanish kept)")
	eq(open_sessions, 0, "M no session kept")
	eq(live_cells, 0, "M the live set is empty")
	-- A long attempt with many drains: the stale events never outnumber the
	-- current ones by more than the slack.
	local s = assert(L.open(spec))
	L.fill(s, cells, t, math.huge)
	run(t, t + 0.25, 0.05)
	for i = 1, 50 do L.drain(s, t + 100 + i) end
	events = L.stats()
	check(events <= 2 * 600 + 64, "M fifty drains keep the heap small (" .. events .. " events)")
	-- close(s, at): the plateau's half now, the path's half 10 s later.
	L.drain(s, t + 1, function(r) return r.z < 10 end)
	L.close(s, t + 11)
	run(t + 1, t + 10.9, 0.05)
	eq(lava_count(), 300, "M close(s, at): the half drained before keeps its time, the rest lies")
	check(L.open(spec) == nil, "M the box stays busy while it drains")
	run(t + 11, t + 11.2, 0.05)
	eq(lava_count(), 0, "M and goes at the close's time")
	events, open_sessions = L.stats()
	check(events == 0 and open_sessions == 0, "M nothing left behind")
end

-- ---- S: the sweep and the restart --------------------------------------------------

do
	fresh()
	local s = assert(L.open(pad(0, 31, 0, 31)))
	local y = P + 1
	local list = {}
	for x = 0, 31 do list[#list + 1] = {x = x, y = y, z = 3} end   -- block z 0: lives long
	for x = 0, 31 do list[#list + 1] = {x = x, y = y, z = 20} end  -- block z 1: vanishes early
	L.fill(s, {unpack(list, 1, 32)}, 0, 100)
	L.fill(s, {unpack(list, 33, 64)}, 0, 10)
	run(0, 0.2, 0.05)
	eq(lava_count(), 64, "S 64 written")
	-- An orphan from an earlier run in the same blocks.
	set(7, y, 7, NODE)
	-- The blocks go out of memory; the early cells come due meanwhile.
	for bx = 0, 1 do for bz = 0, 1 do unloaded[bx .. "," .. floor(y / 16) .. "," .. bz] = true end end
	run(9.9, 10.5, 0.05)
	eq(lava_count(), 65, "S an unloaded cell's vanish is left alone (no swap on an unloaded block)")
	check(not L.is_live({x = 0, y = y, z = 20}), "S and it leaves the live set")
	local _, late_report = L.fill(s, {{x = 1, y = y, z = 21}}, 10.5, 20)
	L.step(10.55)
	check(#late_report.skipped == 1 and late_report.skipped[1].why == "unloaded",
		"S a cell due in an unloaded block is reported skipped as unloaded")
	check(L.is_live({x = 0, y = y, z = 3}), "S the long cells stay live")
	-- The blocks load again: the sweep runs over every demonic lava node.
	unloaded = {}
	local found = lava_cells()
	lbms[1].bulk_action(found, 0)
	eq(lava_count(), 32, "S the sweep takes the vanished cells and the orphan")
	check(is_lava(5, y, 3) and not is_lava(5, y, 20) and not is_lava(7, y, 7),
		"S live cells kept, the rest air")
	eq(L.swept, 33, "S 33 swept")
	-- A restart: the module loads again with an empty live set; the next load
	-- of the blocks clears everything the map saved.
	load_module()
	eq(#lbms, 1, "S the new start has its LBM")
	check(not L.is_live({x = 5, y = y, z = 3}), "S after a restart the live set is empty")
	lbms[1].bulk_action(lava_cells(), 0)
	eq(lava_count(), 0, "S and the sweep clears all")
end

print(("r91_lava: %d checks, %d failures"):format(checks, failures))
if failures > 0 then error(("r91_lava: %d failures"):format(failures)) end
