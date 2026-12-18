-- Round 91 lane HALL fixture: the altar's long hall in the Nether's generator
-- (mods/MAPGEN/grug_mapgen/nether: layout.lua N.HALL, raster.lua writers.arena, proofs.lua
-- P.arena; the boss design r91/boss/yokehorn-encounter.md section 2). On three real layouts
-- (the plan-view page's, tools/r91_hall/page.py): every proof passes with the hall, every way
-- into it arrives at the beach, its measures; the encounter's data (layout.arena, the read
-- interface's `altar`) against the nodes, with LAVA's height scan and session on its box; each
-- of the hall's proofs bites (a broken copy fails it); no glowing node where one stands.
--   luajit tools/r91_hall/portable_test.lua <repo>
local repo = arg[1] or "."
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local P = dofile(dir .. "/proofs.lua")(R, Wk)
local H = N.HALL

local failures = 0
local function check(ok, message)
	if ok then print("ok   " .. message) else failures = failures + 1; print("FAIL " .. message) end
end
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
local function copy(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = copy(x) end
	return o
end
local function has(rep, word)
	for _, f in ipairs(rep.failures) do
		if f:find(word, 1, true) == 1 then return true end
	end
	return false
end

-- ---- 1. three layouts, every proof the accept rule (as main.lua builds them) ------------
local SEEDS = {{"12345", 0}, {"1", 1}, {"987654321", 7}}
local built = {}
for _, sd in ipairs(SEEDS) do
	local last = {}
	local t0 = os.clock()
	local L, why = N.build(p, N.seed_text(sd[1], sd[2], 1), function(LL)
		local c = R.compile(LL, N.shape_box)
		local t1 = os.clock()
		local rep = P.run(LL, c, N.site_index(LL), {gas_reach = N.GAS_REACH})
		last.c, last.rep, last.t = c, rep, os.clock() - t1
		if #rep.failures > 0 then return false, "proofs: " .. rep.failures[1] end
		return true
	end)
	local case = sd[1] .. "/" .. sd[2]
	if not L then
		check(false, ("layout %s: %s"):format(case, tostring(why)))
	else
		local by = N.site_index(L)
		local A, ct = L.arena, last.rep.counts
		local beach = by[A.site]
		-- the ways into the hall: the lava's channel and at most two more, every one at the
		-- beach's back or sides, none toward the corridor
		local ways, toward = 0, 0
		for _, w in ipairs(L.ways) do
			if w.a == A.site or w.b == A.site then
				ways = ways + 1
				local o = by[w.a == A.site and w.b or w.a]
				local along = (o.x - beach.x) * A.axis.x + (o.z - beach.z) * A.axis.z
				local on_axis = (w.axis == "x") == (A.axis.x ~= 0)
				if on_axis and along > 0 then toward = toward + 1 end
			end
		end
		-- the footprint along and across the axis: the beach's outline to the pool's far wall
		local dome
		for _, sh in ipairs(L.shapes) do
			if sh.t == "dome" and sh.owners[1] == A.site then dome = sh end
		end
		local h = {x = A.centre.x, z = A.centre.z, ax = A.axis.x, az = A.axis.z}
		-- (the pool's far wall and its widest point as its natural outline draws it, SHAPE)
		local arena
		for _, sh in ipairs(L.shapes) do if sh.t == "arena" then arena = sh end end
		local u_hi, v_hi = 0, 0
		for v = -H.POOL_HI, H.POOL_HI do
			for u = -H.POOL_HI, H.POOL_HI do
				if R.arena_inside(arena, u, v) then u_hi, v_hi = math.max(u_hi, u), math.max(v_hi, math.abs(v)) end
			end
		end
		local u_lo = 0
		for z = dome.z - dome.reach, dome.z + dome.reach do
			for x = dome.x - dome.reach, dome.x + dome.reach do
				if R.dome_column(dome, x, z) then
					local u, v = N.hall_uv(h, x, z)
					u_lo, v_hi = math.min(u_lo, u), math.max(v_hi, math.abs(v))
				end
			end
		end
		built[#built + 1] = {L = L, c = last.c, by = by, case = case}
		check(#last.rep.failures == 0 and beach.k == #L.floors and ways <= 3 and toward == 0 and
			(ct.arena_bad or 1) == 0, ("%s (attempt %d, %.1f s, proofs %.1f s): the altar's hall on floor %d, " ..
			"%d x %d nodes (the beach's back to the pool's far wall, across), %d ways in, all at the beach " ..
			"(%d toward the corridor); plateau %d cells, path %d, %d shelves; %d lava surface cells, %d " ..
			"ways out; the nearest other walking cell %.1f from the plateau (at least %d); the creatures' " ..
			"margin past their reach %.1f; %d rises, every one a stair"):format(case, L.attempt,
			os.clock() - t0, last.t, beach.k, u_hi - u_lo + 1, 2 * v_hi + 1, ways, toward,
			ct.arena_plateau or -1, ct.arena_path or -1, ct.arena_shelves or -1, ct.arena_lava or -1,
			ct.arena_exits or -1, ct.arena_reach_min or -1, H.REACH, ct.arena_creature_margin or -1,
			ct.arena_rises or -1))
	end
end
local first = built[1]
if not first then error(failures .. " failure(s)", 0) end
local L, c, by = first.L, first.c, first.by
local A = L.arena
local h = {x = A.centre.x, z = A.centre.z, ax = A.axis.x, az = A.axis.z}
local cy = A.centre.y

-- ---- 2. the encounter's data against the nodes ---------------------------------------------
do
	local g = Wk.region(c, {x = math.min(A.box.min.x, A.beach.x) - 2, y = cy - 8,
		z = math.min(A.box.min.z, A.beach.z) - 2}, {x = math.max(A.box.max.x, A.beach.x) + 2, y = cy + 20,
		z = math.max(A.box.max.z, A.beach.z) + 2})
	local nu, nv = N.hall_uv(h, A.node.x, A.node.z)
	local bu, bv = N.hall_uv(h, A.beach.x, A.beach.z)
	local deg = {}
	for _, i in ipairs(A.bailiffs) do deg[#deg + 1] = A.shelves[i].deg end
	local kinds = {}
	for _, s in ipairs(A.shelves) do kinds[s.kind] = (kinds[s.kind] or 0) + 1 end
	local in_box, total = 0, 0
	local function boxed(q)
		total = total + 1
		local b = A.box
		if q.x >= b.min.x and q.x <= b.max.x and q.y >= b.min.y and q.y <= b.max.y and q.z >= b.min.z and
				q.z <= b.max.z then in_box = in_box + 1 end
	end
	for _, list in ipairs({A.plateau, A.path, A.landing, A.column}) do
		for _, q in ipairs(list) do boxed(q) end
	end
	for _, s in ipairs(A.shelves) do
		for _, q in ipairs(s.cells) do boxed(q) end
	end
	local col_air = 0
	for _, q in ipairs(A.column) do
		if g.node(q.x, q.y, q.z) == Wk.IDS.air then col_air = col_air + 1 end
	end
	-- (796 plateau cells: the altar's own holds its node since Round 91 PLACES; the plateau's
	-- radius 16 since Round 91.1, 528 cells at 13)
	check(nu == H.ALTAR_U and nv == 0 and A.node.y == cy and A.facing.x == -A.axis.x and
		A.radius == 16 and A.reach == 34 and #A.plateau == 796 and #A.path == 104 and
		g.node(A.node.x, A.node.y, A.node.z) == Wk.DECOR and
		kinds.path == 6 and kinds.plateau == 6 and #deg == 2 and deg[1] == 90 and deg[2] == 270 and
		#A.landing == 19 and #A.column == 90 and col_air == 90 and bu == H.RETURN_U and bv == 0 and
		in_box == total and Wk.walk_cell(g, A.beach.x, A.beach.y, A.beach.z),
		("the encounter's data (layout.arena, the read interface's `altar`): the altar's cell at u %d " ..
		"on the rim facing the beach, holding its node, %d plateau cells, %d path cells (34 rows three wide and the two " ..
		"beside the plateau's edge cell), %d shelves (%d beside the path, %d round the plateau, the " ..
		"Bailiffs' at %s degrees), %d landing cells, %d column cells (%d of them air), the beach's " ..
		"return point a walking cell at u %d; LAVA's box holds all %d of %d cells"):format(nu, #A.plateau,
		#A.path, #A.shelves, kinds.path or 0, kinds.plateau or 0, table.concat(deg, " and "), #A.landing,
		#A.column, col_air, bu, in_box, total))

	-- LAVA's height scan (grug_nether demonic_lava.lua L.scan_heights) on the hall's own nodes,
	-- and a session over the box: the floors where the hall's cells stand, no floor over the
	-- lake, the path's and the column's cells all taken
	local env = {}
	local nodes = {}
	env.core = {registered_nodes = nodes,
		register_node = function(name, def) def.name = name; nodes[name] = def end,
		register_lbm = function() end, register_globalstep = function() end,
		register_on_mods_loaded = function() end, get_us_time = function() return 0 end,
		log = function() end}
	env.core.register_node("air", {walkable = false, groups = {}})
	env.core.register_node("grug_nether:brimstone", {groups = {}})
	env.core.register_node("grug_nether:brimstone_stair", {groups = {}})
	env.core.register_node("grug_nether:lava", {walkable = false, groups = {lava = 3}})
	env.grug_nether = {}
	env.grug_core = {nether = Z}
	setmetatable(env, {__index = _G})
	local chunk = assert(loadfile(repo .. "/mods/ITEMS/grug_nether/demonic_lava.lua"))
	setfenv(chunk, env)
	chunk()
	local DL = env.grug_nether.demonic_lava
	local NAMES = {[Wk.IDS.air] = "air", [Wk.IDS.lava] = "lava", [Wk.IDS.water] = "lava"}
	local gb = Wk.region(c, A.box.min, A.box.max)
	local heights = DL.scan_heights(A.box.min, A.box.max, function(x, y, z)
		local name = NAMES[gb.node(x, y, z)]
		return name and (name == "lava" and "grug_nether:lava" or name) or "grug_nether:brimstone"
	end)
	-- (the lake as the writer draws it: the walls' natural outline since Round 91 SHAPE)
	local sh_a
	for _, q in ipairs(L.shapes) do if q.t == "arena" then sh_a = q end end
	local floors_ok, floors_bad, lake_ok, lake_bad = 0, 0, 0, 0
	local own = {}
	local function want(q) own[q.x .. "," .. q.z] = q.y - 1 end
	for _, list in ipairs({A.plateau, A.path, A.landing}) do
		for _, q in ipairs(list) do want(q) end
	end
	for _, s in ipairs(A.shelves) do
		for _, q in ipairs(s.cells) do want(q) end
	end
	for x = A.box.min.x, A.box.max.x do
		for z = A.box.min.z, A.box.max.z do
			local u, v = N.hall_uv(h, x, z)
			local f = own[x .. "," .. z]
			-- (the altar's column: its node stands on the rim, Round 91 PLACES)
			if x == A.node.x and z == A.node.z then
				local _ = f
			elseif f then
				if heights[x][z] == f then floors_ok = floors_ok + 1 else floors_bad = floors_bad + 1 end
			elseif R.arena_inside(sh_a, u, v) then
				-- (no feet cell in the box: no floor, or, since Round 91 SHAPE's leaning walls and teeth,
				-- the roof of a column whose air ends under the box's top, read as a floor at its top row
				-- as a rock column's is; none beside a hall's cell: below)
				local hh = heights[x][z]
				if hh == nil or hh + 1 > A.box.max.y then lake_ok = lake_ok + 1 else lake_bad = lake_bad + 1 end
			end
		end
	end
	local s = DL.open({minp = A.box.min, maxp = A.box.max, heights = heights})
	local taken_path = s and DL.fill(s, A.path, 10, math.huge) or 0
	local taken_col = s and DL.fill(s, A.column, 10, 20) or 0
	local n_own = 0
	for _ in pairs(own) do n_own = n_own + 1 end
	-- (beside every cell of the hall the grid as LAVA's flow reads it, as before SHAPE: another
	-- cell's floor or none, the lake it pours into)
	local beside_bad = 0
	for k in pairs(own) do
		local x, z = k:match("^(-?%d+),(-?%d+)$")
		x, z = tonumber(x), tonumber(z)
		for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
			local nx, nz = x + d[1], z + d[2]
			if heights[nx] and not own[nx .. "," .. nz] and not (nx == A.node.x and nz == A.node.z) and
					heights[nx][nz] ~= nil then
				beside_bad = beside_bad + 1
			end
		end
	end
	check(beside_bad == 0, ("beside every cell of the hall LAVA's grid reads another cell's floor or the lake " ..
		"(%d otherwise)"):format(beside_bad))
	check(floors_bad == 0 and lake_bad == 0 and floors_ok == n_own and
		taken_path == #A.path and taken_col == #A.column, ("LAVA's height scan over the box: %d floors " ..
		"where the hall's cells stand (%d wrong), %d lake columns without a feet cell in the box (%d with); its session " ..
		"opens on the box and takes the path's %d cells and the column's %d"):format(floors_ok,
		floors_bad, lake_ok, lake_bad, taken_path, taken_col))
end

-- ---- 3. each of the hall's proofs bites -------------------------------------------------
local function proofs_of(layout, only)
	local cc = R.compile(layout, N.shape_box)
	return P.run(layout, cc, N.site_index(layout), {skip_floors = true, limit = 100000, only = only})
end
local ARENA = {arena = true}
do
	local t0 = os.clock()
	local rep = proofs_of(L, ARENA)
	check(#rep.failures == 0, ("the layout itself passes the hall's proofs alone (%.1f s)"):format(os.clock() - t0))
	local function arena_shape(LL)
		for _, sh in ipairs(LL.shapes) do if sh.t == "arena" then return sh end end
	end
	-- a walking cell 26 nodes from the plateau's edge (radius 16, Round 91.1), beside the corridor (a pocket of air
	-- over rock, owned by the beach): the reach proof
	local B1 = copy(L)
	local x, z = N.hall_xz(h, -40, 14)
	table.insert(B1.shapes, 1, {t = "box", owners = {A.site}, kind = "air", x1 = x, x2 = x + 1, z1 = z,
		z2 = z + 1, y1 = cy, y2 = cy + 2})
	check(has(proofs_of(B1, ARENA), "reach:"), "a walking cell within 34 of the plateau fails the reach proof")
	-- the same pocket 30 rows over the plateau (the floor above), and 36 rows over it
	local B1b = copy(L)
	x, z = N.hall_xz(h, 0, 0)
	table.insert(B1b.shapes, 1, {t = "box", owners = {A.site}, kind = "air", x1 = x, x2 = x + 1, z1 = z,
		z2 = z + 1, y1 = cy + 30, y2 = cy + 32})
	local B1c = copy(B1b)
	B1c.shapes[1].y1, B1c.shapes[1].y2 = cy + 36, cy + 38
	check(has(proofs_of(B1b, ARENA), "reach:") and not has(proofs_of(B1c, ARENA), "reach:"),
		"a walking cell 28 rows over the crown fails the reach proof, one 34 rows over it passes (three dimensions)")
	-- a way into the corridor from its side: walking cells in the hall's footprint
	local B2 = copy(L)
	local x1, z1 = N.hall_xz(h, -30, 8)
	local x2, z2 = N.hall_xz(h, -29, 14)
	table.insert(B2.shapes, {t = "box", owners = {A.site}, kind = "brimstone", x1 = math.min(x1, x2),
		x2 = math.max(x1, x2), z1 = math.min(z1, z2), z2 = math.max(z1, z2), y1 = cy - 3, y2 = cy - 1})
	table.insert(B2.shapes, {t = "box", owners = {A.site}, kind = "air", x1 = math.min(x1, x2),
		x2 = math.max(x1, x2), z1 = math.min(z1, z2), z2 = math.max(z1, z2), y1 = cy, y2 = cy + 3})
	check(has(proofs_of(B2, ARENA), "ways:"), "a ledge into the corridor's side fails the ways proof (ways in only at the beach)")
	-- the hall without its shelves: no way out of the lava
	local B3 = copy(L)
	local sh3 = arena_shape(B3)
	local keep = {}
	for i = 1, #sh3.cells, 3 do
		if sh3.cells[i + 2] >= 0 then
			keep[#keep + 1] = sh3.cells[i]; keep[#keep + 1] = sh3.cells[i + 1]; keep[#keep + 1] = sh3.cells[i + 2]
		end
	end
	sh3.cells = keep
	check(has(proofs_of(B3, ARENA), "exits:"), "the hall without its shelves and its landing's steps fails the exit proof")
	-- a path two wide
	local B4 = copy(L)
	local sh4 = arena_shape(B4)
	local narrow = {}
	for i = 1, #sh4.cells, 3 do
		local u, v = sh4.cells[i], sh4.cells[i + 1]
		if not (v == 1 and u >= H.PATH_FROM and u <= H.PATH_TO + 1) then
			narrow[#narrow + 1] = u; narrow[#narrow + 1] = v; narrow[#narrow + 1] = sh4.cells[i + 2]
		end
	end
	sh4.cells = narrow
	check(has(proofs_of(B4, ARENA), "arena:"), "a path two wide fails the arena proof")
	-- a block beside the altar's cell, a low roof over the crown
	local B5 = copy(L)
	table.insert(B5.shapes, {t = "box", owners = {A.site}, kind = "brimstone", x1 = A.node.x + 1,
		x2 = A.node.x + 1, z1 = A.node.z, z2 = A.node.z, y1 = cy, y2 = cy})
	local B6 = copy(L)
	table.insert(B6.shapes, {t = "box", owners = {A.site}, kind = "brimstone", x1 = A.centre.x - 2,
		x2 = A.centre.x + 2, z1 = A.centre.z - 2, z2 = A.centre.z + 2, y1 = cy + 10, y2 = cy + 12})
	check(has(proofs_of(B5, ARENA), "arena:") and has(proofs_of(B6, ARENA), "arena:"),
		"a block beside the altar's cell, a roof 8 rows over the crown fail the arena proof")
	-- a worm beside the path's beach end, a statue (a Latchstone's perch) near it, a creature
	-- in the hall
	local B7 = copy(L)
	x, z = N.hall_xz(h, H.PATH_FROM - 10, 18)
	B7.placements.lurks[1].pos = {x = x, y = cy, z = z}
	check(has(proofs_of(B7, ARENA), "creatures:"), "a worm 18 nodes off the path's beach end fails the creatures proof")
	local B8 = copy(L)
	local gallery
	for _, s in ipairs(B8.sites) do if s.type == "statue_gallery" and not gallery then gallery = s end end
	-- (on the hall's floor: a Latchstone perches at its gallery's height)
	gallery.y = cy
	x, z = N.hall_xz(h, H.PATH_FROM - 6, 16)
	table.insert(B8.shapes, {t = "box", owners = {gallery.id}, kind = "brimstone", x1 = x, x2 = x + 1,
		z1 = z, z2 = z + 1, y1 = cy - 8, y2 = cy + 5})
	check(has(proofs_of(B8, ARENA), "creatures: a statue"), "a statue 17 nodes off the path fails the creatures proof")
	local B9 = copy(L)
	B9.placements.lurks[1].site = A.site
	check(has(proofs_of(B9, {occupied = true}), "occupied: a creature stands in the altar's hall"),
		"a worm in the altar's hall fails the occupied proof")
end

-- ---- 4. the glow: none under a cell of the hall or its beach where one stands ------------
do
	local GIDS = {}
	for k, v in pairs(Wk.IDS) do GIDS[k] = v end
	GIDS.glow = 9
	local dome
	for _, sh in ipairs(L.shapes) do
		if sh.t == "dome" and sh.owners[1] == A.site then dome = sh end
	end
	local b0 = {x = math.min(A.box.min.x, dome.x - dome.reach) - 1, y = cy - 8,
		z = math.min(A.box.min.z, dome.z - dome.reach) - 1}
	local b1 = {x = math.max(A.box.max.x, dome.x + dome.reach) + 1, y = cy + 20,
		z = math.max(A.box.max.z, dome.z + dome.reach) + 1}
	local data = {}
	R.write(c, GIDS, b0, b1, data, nil, b0, b1)
	local sx, sxy = b1.x - b0.x + 1, (b1.x - b0.x + 1) * (b1.y - b0.y + 1)
	local function at(x, y, z) return data[(z - b0.z) * sxy + (y - b0.y) * sx + (x - b0.x) + 1] end
	-- (the plateau's own glowing floor, Round 91 PLACES: `altar.glow`, the user's word)
	local mine = {}
	for _, q in ipairs(A.glow or {}) do mine[q.x .. "," .. (q.y - 1) .. "," .. q.z] = true end
	local under, cells, wall, plateau_glow = 0, 0, 0, 0
	for z = b0.z + 1, b1.z - 1 do
		for y = b0.y + 1, b1.y - 2 do
			for x = b0.x + 1, b1.x - 1 do
				local v = at(x, y, z)
				if v == GIDS.air and at(x, y + 1, z) == GIDS.air then
					local s = at(x, y - 1, z)
					if s == GIDS.glow then
					if mine[x .. "," .. (y - 1) .. "," .. z] then plateau_glow = plateau_glow + 1 else under = under + 1 end
				end
					if s == GIDS.brimstone or s == GIDS.stair or s == GIDS.slab or s == GIDS.outer then cells = cells + 1 end
				end
				if v == GIDS.glow then wall = wall + 1 end
			end
		end
	end
	-- (17 since Round 91.1: the wider middle ring takes four more, layout.lua N.HALL.FLOOR_GLOW)
	check(under == 0 and cells > 1000 and plateau_glow == #A.glow and #A.glow == 17, ("the plateau's %d glowing " ..
		"floor nodes under its cells, `altar.glow` (Round 91 PLACES); no other glowing node under any of the %d walking cells of the hall and " ..
		"its beach (%d do); %d glowing nodes in the beach's and the hall's walls and roofs (Round 91 PLACES: " ..
		"the hall's own since HALL's review M2; the plateau is lit by its lake and its own glowing floor)"):format(
		plateau_glow, cells, under, wall))
end

if failures > 0 then error(failures .. " failure(s)", 0) end
print("all passed")
