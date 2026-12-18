-- Round 91.1 lane YOKE-HALL fixture, part 1: Yokehorn's plateau grown from radius 13 to 16
-- (the user's ruling 11; mods/MAPGEN/grug_mapgen/nether layout.lua N.HALL, N.hall_level,
-- N.arena_data, raster.lua writers.arena). On two real layouts (their first attempts, the
-- hall's proofs alone: the seed check runs every proof over 40):
--   1. the three terraces at the new radii (16, 11.5, 6.5) and their cell counts, on the nodes;
--   2. the altar on the rim, the landing, the column, the path and the ledges in place, and a
--      walker from the path's first row reaching every plateau cell, the altar's front and
--      every way out (proofs.lua P.arena with it: the body from the beach to the altar);
--   3. every standing cell of the plateau lit 3 or more by the band's own light (raster.lua
--      R.light: the lake and the glowing rock, the altar's node not counted);
--   4. the lake's edge outside the plateau and its ledges everywhere;
--   5. the arena's data consistent with the level (N.hall_level) and its box;
--   6. the hall's shape holds on the wider plateau (tools/r91_shape/hall_check.lua: no ledge,
--      the headroom, every sight line from the beach's return point to every plateau cell,
--      the far rim's included, past the corridor's widened end, LAVA's grid).
--   (part 2, below: the breach point, the altar's kept columns, the foreclosure under LAVA's cap)
--   luajit tools/r911_yoke_hall/portable_test.lua <repo>
local repo = arg[1] or "."
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local P = dofile(dir .. "/proofs.lua")(R, Wk)
local HC = dofile(repo .. "/tools/r91_shape/hall_check.lua")(N, R, Wk)
local H = N.HALL
local floor, sqrt, min, max, abs = math.floor, math.sqrt, math.min, math.max, math.abs

local failures = 0
local function check(ok, message)
	if ok then print("ok   " .. message) else failures = failures + 1; print("FAIL " .. message) end
end
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})

-- the ruling's radii and the lattice's cells within them (the altar's own cell holds its node)
local RIM, MIDDLE, CROWN = 16, 11.5, 6.5
local function lattice(r)
	local n = 0
	for u = -20, 20 do
		for v = -20, 20 do if u * u + v * v <= r * r then n = n + 1 end end
	end
	return n
end
local WANT = {[2] = lattice(CROWN), [1] = lattice(MIDDLE) - lattice(CROWN), [0] = lattice(RIM) - lattice(MIDDLE) - 1}
check(H.R == RIM and H.MIDDLE == MIDDLE and H.CROWN == CROWN and WANT[2] == 137 and WANT[1] == 284 and
	WANT[0] == 375, ("N.HALL: the rim to %s, the middle ring to %s, the crown to %s: %d, %d and %d walking cells " ..
	"(528 at radius 13)"):format(H.R, H.MIDDLE, H.CROWN, WANT[0], WANT[1], WANT[2]))

for _, sd in ipairs({{"12345", 0}, {"987654321", 7}}) do
	local case = sd[1] .. "/" .. sd[2]
	local t0 = os.clock()
	local L = N.build(p, N.seed_text(sd[1], sd[2], 1), function() return true end)
	local c = R.compile(L, N.shape_box)
	local A = L.arena
	local cy = A.centre.y
	local h = {x = A.centre.x, z = A.centre.z, ax = A.axis.x, az = A.axis.z}
	local function uv(q) return N.hall_uv(h, q.x, q.z) end
	local sh
	for _, q in ipairs(L.shapes) do if q.t == "arena" then sh = q end end

	-- ---- the hall's proofs alone (P.arena: the cells, the reach, the ways in, the creatures,
	-- the exits, the body from the beach to the altar)
	local rep = P.run(L, c, N.site_index(L), {skip_floors = true, limit = 100000, only = {arena = true}})
	local ct = rep.counts
	check(#rep.failures == 0, ("%s: the hall's proofs pass (%s); plateau %d cells, path %d, %d shelves, %d lava " ..
		"surface cells, %d ways out, the creatures' margin %.1f"):format(case, rep.failures[1] or "none",
		ct.arena_plateau or -1, ct.arena_path or -1, ct.arena_shelves or -1, ct.arena_lava or -1,
		ct.arena_exits or -1, ct.arena_creature_margin or -1))

	-- ---- 1. the terraces on the nodes
	local g = Wk.region(c, {x = sh.x1 - 2, y = cy - 8, z = sh.z1 - 2}, {x = sh.x2 + 2, y = cy + 16, z = sh.z2 + 2})
	local by_level, wrong = {[0] = 0, [1] = 0, [2] = 0}, 0
	for _, q in ipairs(A.plateau) do
		local u, v = uv(q)
		local d2 = u * u + v * v
		local want = d2 <= CROWN * CROWN and 2 or (d2 <= MIDDLE * MIDDLE and 1 or 0)
		if d2 > RIM * RIM or q.y ~= cy + want or not Wk.walk_cell(g, q.x, q.y, q.z) then
			wrong = wrong + 1
		else
			by_level[want] = by_level[want] + 1
		end
	end
	check(wrong == 0 and by_level[0] == WANT[0] and by_level[1] == WANT[1] and by_level[2] == WANT[2] and
		A.radius == RIM and A.middle == MIDDLE and A.crown == CROWN, ("%s: the plateau's %d cells walking cells " ..
		"at their terrace's level (%d wrong): rim %d, middle ring %d, crown %d"):format(case, #A.plateau, wrong,
		by_level[0], by_level[1], by_level[2]))

	-- ---- 2. the altar, the landing, the column, the path, the ledges; walked from the path
	local nu, nv = uv(A.node)
	local nd = sqrt(nu * nu + nv * nv)
	local landing_ok = #A.landing == 19
	for _, q in ipairs(A.landing) do
		local u, v = uv(q)
		if u < H.R or u > H.R + 3 or abs(v) > 2 then landing_ok = false end
	end
	local col_ok = #A.column == 90
	for _, q in ipairs(A.column) do
		local u = uv(q)
		if u <= H.R + 3 + 1 or g.node(q.x, q.y, q.z) ~= Wk.IDS.air then col_ok = false end
	end
	local outs_ok, plateau_shelves = true, 0
	for _, s in ipairs(A.shelves) do
		if s.kind == "plateau" then
			plateau_shelves = plateau_shelves + 1
			local u, v = uv(s.out)
			local e = sqrt(u * u + v * v) - H.R
			if s.out.y ~= cy - 2 or e <= H.LEDGE[2] or e > H.LEDGE[3] then outs_ok = false end
		end
	end
	check(nd > MIDDLE and nd <= RIM - 1.5 and nv == 0 and A.node.y == cy and landing_ok and col_ok and
		#A.path == 104 and #A.shelves == 12 and plateau_shelves == 6 and outs_ok,
		("%s: the altar at u %d on the rim (%.1f from P, its neighbours on the rim), the landing's 19 cells " ..
		"from the rim's edge out, the column's 90 cells air past the landing, the path's %d cells, %d ways " ..
		"out round the plateau each with its way out in the lava's row %.1f .. %.1f past the edge"):format(case,
		nu, nd, #A.path, plateau_shelves, H.LEDGE[2], H.LEDGE[3]))
	-- (the strict walker from the path's first row: every plateau cell, the altar's front cell,
	-- every way out's cells)
	local starts = {}
	for _, q in ipairs(A.path) do
		local u = uv(q)
		if u == H.PATH_FROM then starts[#starts + 1] = q end
	end
	local set = P.walk_set(g, starts)
	local reached, missed, first_miss = 0, 0, nil
	local function reach(q)
		if set[g.idx(q.x, q.y, q.z)] then reached = reached + 1 else
			missed = missed + 1
			first_miss = first_miss or ("%d,%d,%d"):format(q.x, q.y, q.z)
		end
	end
	for _, q in ipairs(A.plateau) do reach(q) end
	local fx, fz = N.hall_xz(h, H.ALTAR_U - 1, 0)
	reach({x = fx, y = cy, z = fz})
	for _, s in ipairs(A.shelves) do
		for _, q in ipairs(s.cells) do reach(q) end
	end
	for _, q in ipairs(A.landing) do reach(q) end
	check(#starts == 3 and missed == 0, ("%s: from the path's first row a walker reaches all %d plateau cells, " ..
		"the altar's front, every shelf's and the landing's cells (%d missed%s)"):format(case, #A.plateau, missed,
		first_miss and (", first " .. first_miss) or ""))

	-- ---- 3. the light at every standing cell (the band's own: the lake and the glowing rock)
	local e0 = {x = A.box.min.x - 2, y = cy - 4, z = A.box.min.z - 2}
	local e1 = {x = A.box.max.x + 2, y = cy + 6, z = A.box.max.z + 2}
	local light = {}
	R.light(c, 13, e0, e1, light, e0, e1, N.GLOW_LIGHT)
	local sx, sxy = e1.x - e0.x + 1, (e1.x - e0.x + 1) * (e1.y - e0.y + 1)
	local function lit(q) return (light[(q.z - e0.z) * sxy + (q.y - e0.y) * sx + (q.x - e0.x) + 1] or 0) % 16 end
	local function stats(list, pick)
		local lo, hi, sum, n, dark = 99, -1, 0, 0, 0
		for _, q in ipairs(list) do
			if not pick or pick(q) then
				local l = lit(q)
				lo, hi, sum, n = min(lo, l), max(hi, l), sum + l, n + 1
				if l < 3 then dark = dark + 1 end
			end
		end
		return {lo = lo, hi = hi, mean = sum / max(n, 1), dark = dark}
	end
	local function ring(level) return function(q) return q.y == cy + level end end
	local rim, mid, crown = stats(A.plateau, ring(0)), stats(A.plateau, ring(1)), stats(A.plateau, ring(2))
	local path = stats(A.path)
	check(rim.dark + mid.dark + crown.dark == 0 and #A.glow == 17, ("%s: every plateau cell lit 3 or more by the " ..
		"lake and its %d glowing floor nodes: rim %d .. %d (%.1f), middle ring %d .. %d (%.1f), crown %d .. %d " ..
		"(%.1f); %d under 3; the path %d .. %d"):format(case, #A.glow, rim.lo, rim.hi, rim.mean, mid.lo, mid.hi,
		mid.mean, crown.lo, crown.hi, crown.mean, rim.dark + mid.dark + crown.dark, path.lo, path.hi))

	-- ---- 4. the lake's edge outside the plateau and its ledges (the writer's footprint): every
	-- ray from P, away from the corridor, leaves the footprint past pool_lo
	local edge_lo, edge_hi = math.huge, -math.huge
	for a = 0, 358, 2 do
		local cu, cv = math.cos(a * math.pi / 180), math.sin(a * math.pi / 180)
		if cu > -0.55 then
			local last = 0
			for s2 = 0, 2 * (H.POOL_HI + 3) do
				local u, v = floor(cu * s2 * 0.5 + 0.5), floor(cv * s2 * 0.5 + 0.5)
				if R.arena_inside(sh, u, v) then last = s2 * 0.5 else break end
			end
			edge_lo, edge_hi = min(edge_lo, last), max(edge_hi, last)
		end
	end
	-- (and on the nodes: lava two below the rim's feet beside every rim cell not on a ledge)
	local own = {}
	for _, list in ipairs({A.plateau, A.path, A.landing}) do
		for _, q in ipairs(list) do own[q.x .. "," .. q.z] = true end
	end
	for _, s in ipairs(A.shelves) do
		for _, q in ipairs(s.cells) do own[q.x .. "," .. q.z] = true end
	end
	own[A.node.x .. "," .. A.node.z] = true
	local shore, no_lava = 0, 0
	for _, q in ipairs(A.plateau) do
		for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
			local x, z = q.x + d[1], q.z + d[2]
			if not own[x .. "," .. z] then
				shore = shore + 1
				if g.node(x, cy - 3, z) ~= Wk.IDS.lava or g.node(x, cy - 2, z) ~= Wk.IDS.air then no_lava = no_lava + 1 end
			end
		end
	end
	check(edge_lo >= H.ROUGH.pool_lo - 0.5 and edge_lo > H.R + H.LEDGE[3] + 2 and edge_hi <= H.POOL_HI + 0.5 and
		shore > 0 and no_lava == 0, ("%s: the lake's edge %.1f .. %.1f from P (the ledges end %.1f), the lava beside " ..
		"all %d of the plateau's open sides (%d not)"):format(case, edge_lo, edge_hi, H.R + H.LEDGE[3], shore, no_lava))

	-- ---- 5. the data against the level: every cell's level N.hall_level's, the box holding all
	local bad, total, in_box = 0, 0, 0
	local function same(q, kinds)
		local u, v = uv(q)
		local l, kind = N.hall_level(u, v)
		total = total + 1
		if not l or not kinds[kind] or q.y ~= cy + l then bad = bad + 1 end
		local b = A.box
		if q.x >= b.min.x and q.x <= b.max.x and q.y >= b.min.y and q.y <= b.max.y and q.z >= b.min.z and
				q.z <= b.max.z then in_box = in_box + 1 end
	end
	for _, q in ipairs(A.plateau) do same(q, {plateau = true}) end
	for _, q in ipairs(A.path) do same(q, {path = true}) end
	for _, q in ipairs(A.landing) do same(q, {landing = true}) end
	for _, s in ipairs(A.shelves) do
		for _, q in ipairs(s.cells) do same(q, {shelf = true}) end
	end
	local bu, bv = uv(A.beach)
	check(bad == 0 and in_box == total and A.pool == H.POOL and A.pool_hi == H.POOL_HI and A.reach == H.REACH and
		bu == H.RETURN_U and bv == 0 and nu == H.ALTAR_U and sh.radius == H.R,
		("%s: the arena's data as the level draws it (%d of %d cells at another level or kind), all in LAVA's " ..
		"box; pool %d, pool_hi %d, reach %d, the beach's return point at u %d (%.1f s)"):format(case, bad, total,
		A.pool, A.pool_hi, A.reach, bu, os.clock() - t0))

	-- ---- 6. the hall's shape
	local hc = HC.check(L, c)
	check(hc.ok, ("%s: the hall's shape: %s"):format(case, hc.text))
end

-- ---- part 2: the fight on the wider plateau (yokehorn_rules.lua, demonic_lava.lua's cap) ----
-- On the level's own data for a hall of its own (N.arena_data, axis +x, as r91_boss builds it):
--   7. the breach point on the plateau's rim from every direction, clear of the altar;
--   8. the altar's kept columns (Y.altar_keep, YOKE-TUNE) all rim cells of the plateau: a
--      player stands and pays there, no kept column lies over the lake;
--   9. the foreclosure complete under LAVA's cap: every column the fight can hold lava in at
--      once (the stand: plateau, its shelves, the landing, the altar's top; the path and its
--      shelves, closed) within L.MAX_LIVE.
do
	local Y = dofile(repo .. "/mods/ENTITIES/grug_mobs/yokehorn_rules.lua")
	local d = N.arena_data({x = 0, y = 0, z = 0, ax = 1, az = 0}, {id = 1})
	local rim = {}
	for _, c in ipairs(d.plateau) do
		if c.y == d.centre.y then rim[c.x .. "," .. c.z] = true end
	end
	local off, near, n = 0, 0, 0
	for deg = 0, 359, 3 do
		local a = math.rad(deg)
		local q = Y.breach_point(d, {x = 10 * math.cos(a), y = 0, z = 10 * math.sin(a)})
		n = n + 1
		if not rim[floor(q.x + 0.5) .. "," .. floor(q.z + 0.5)] then off = off + 1 end
		local ex, ez = q.x - d.node.x, q.z - d.node.z
		if ex * ex + ez * ez <= Y.BREACH_ALTAR * Y.BREACH_ALTAR then near = near + 1 end
	end
	check(off == 0 and near == 0, ("the breach point from %d directions: %d off the rim, %d within %.1f of the " ..
		"altar (%.1f from the centre)"):format(n, off, near, Y.BREACH_ALTAR, d.radius - Y.BREACH_IN))
	local keep = Y.altar_keep(d)
	local kept, kept_rim = 0, 0
	for x = d.node.x - 3, d.node.x + 3 do
		for z = d.node.z - 3, d.node.z + 3 do
			if keep(x, z) then
				kept = kept + 1
				if rim[x .. "," .. z] or (x == d.node.x and z == d.node.z) then kept_rim = kept_rim + 1 end
			end
		end
	end
	check(kept == 13 and kept_rim == kept, ("the altar's %d kept columns: %d of them the rim's (the altar's own " ..
		"among them), none over the lake"):format(kept, kept_rim))
	-- LAVA's cap through a stand-in core (demonic_lava.lua registers its node and LBM)
	local env = {}
	env.core = {registered_nodes = {}, register_node = function() end, register_lbm = function() end,
		register_globalstep = function() end, register_on_mods_loaded = function() end,
		get_us_time = function() return 0 end, log = function() end}
	env.grug_nether, env.grug_core = {}, {nether = Z}
	setmetatable(env, {__index = _G})
	local chunk = assert(loadfile(repo .. "/mods/ITEMS/grug_nether/demonic_lava.lua"))
	setfenv(chunk, env)
	chunk()
	local L = env.grug_nether.demonic_lava
	local stand, path = {}, {}
	local function count(set) local k = 0 for _ in pairs(set) do k = k + 1 end return k end
	for _, c in ipairs(d.plateau) do stand[c.x .. "," .. c.z] = true end
	for _, c in ipairs(d.landing) do stand[c.x .. "," .. c.z] = true end
	stand[d.node.x .. "," .. d.node.z] = true
	for _, c in ipairs(d.path) do path[c.x .. "," .. c.z] = true end
	for _, sh in ipairs(d.shelves) do
		for _, c in ipairs(sh.cells) do (sh.kind == "path" and path or stand)[c.x .. "," .. c.z] = true end
	end
	local most = count(stand) + count(path)
	check(count(stand) == 886 and count(path) == 140 and most <= L.MAX_LIVE, ("the most lava live at once: the " ..
		"foreclosure's %d stand columns and the closed path's %d, %d within MAX_LIVE %d (%d spare)"):format(
		count(stand), count(path), most, L.MAX_LIVE, L.MAX_LIVE - most))
end

if failures > 0 then error(failures .. " failure(s)", 0) end
print("all passed")
