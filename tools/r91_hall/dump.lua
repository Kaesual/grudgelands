-- Round 91 lane HALL: the altar's long hall of real layouts as plain data for the plan-view
-- page (tools/r91_hall/page.py). Per layout (built as main.lua builds it, every proof the
-- accept rule): a plan in the hall's own axes (u along it from the beach toward the
-- plateau, v across; one character per column: what a player meets there from above), a
-- side section along the axis (v 0, one character per node), the measures and the light
-- at the plateau's feet cells (raster.lua R.light: the lake's lava and the glowing rock).
--   luajit tools/r91_hall/dump.lua <repo> <out.json> <seed/record> ...
local repo, out_path = arg[1], arg[2]
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local P = dofile(dir .. "/proofs.lua")(R, Wk)
local H = N.HALL
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
local IDS = {}
for k, v in pairs(Wk.IDS) do IDS[k] = v end
IDS.glow = 9
local AIR, LAVA, BRIM, STAIR, SLAB, OUTER, ROCK, GLOW = IDS.air, IDS.lava, IDS.brimstone, IDS.stair,
	IDS.slab, IDS.outer, IDS.rock, 9

local function json(v)
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		return v == math.floor(v) and ("%d"):format(v) or ("%.2f"):format(v)
	elseif t == "string" then return ("%q"):format(v)
	elseif t == "boolean" then return tostring(v)
	elseif t == "nil" then return "null" end
	if #v > 0 or next(v) == nil then
		local parts = {}
		for i = 1, #v do parts[i] = json(v[i]) end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = ("%q:%s"):format(k, json(v[k])) end
	return "{" .. table.concat(parts, ",") .. "}"
end

local results = {}
for i = 3, #arg do
	local seed, record = arg[i]:match("^(.-)/(%d+)$")
	local last = {}
	local L = assert(N.build(p, N.seed_text(seed, tonumber(record), 1), function(LL)
		local c = R.compile(LL, N.shape_box)
		local rep = P.run(LL, c, N.site_index(LL), {gas_reach = N.GAS_REACH})
		last.c, last.rep = c, rep
		if #rep.failures > 0 then return false, rep.failures[1] end
		return true
	end))
	local c, by, A = last.c, N.site_index(L), L.arena
	local h = {x = A.centre.x, z = A.centre.z, ax = A.axis.x, az = A.axis.z}
	local cy = A.centre.y
	local beach, arena
	for _, sh in ipairs(L.shapes) do
		if sh.t == "dome" and sh.owners[1] == A.site then beach = sh end
		if sh.t == "arena" then arena = sh end
	end
	-- the hall's own cells by (u, v), and its kinds
	local own = {}
	for u = H.PATH_FROM - 1, H.POOL + 1 do
		for v = -H.POOL - 1, H.POOL + 1 do
			local l, kind = N.hall_level(u, v)
			if kind then own[v * 4096 + u] = {l, kind} end
		end
	end
	local U0, U1, V0, V1 = -96, 26, -44, 44
	-- the region: the plan's columns, the rows round the floor
	local corners = {}
	for _, q in ipairs({{U0, V0}, {U0, V1}, {U1, V0}, {U1, V1}}) do
		local x, z = N.hall_xz(h, q[1], q[2])
		corners[#corners + 1] = {x, z}
	end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, q in ipairs(corners) do
		x0, x1, z0, z1 = math.min(x0, q[1]), math.max(x1, q[1]), math.min(z0, q[2]), math.max(z1, q[2])
	end
	local g0, g1 = {x = x0, y = cy - 10, z = z0}, {x = x1, y = cy + 20, z = z1}
	local data = {}
	R.write(c, IDS, g0, g1, data, nil, g0, g1)
	local sx, sxy = g1.x - g0.x + 1, (g1.x - g0.x + 1) * (g1.y - g0.y + 1)
	local function at(x, y, z)
		if x < g0.x or x > g1.x or y < g0.y or y > g1.y or z < g0.z or z > g1.z then return BRIM end
		return data[(z - g0.z) * sxy + (y - g0.y) * sx + (x - g0.x) + 1]
	end
	local function solid(id) return id == BRIM or id == ROCK or id == STAIR or id == SLAB or id == OUTER or id == GLOW end
	-- the plan: per column from above, rows cy + 8 down to cy - 8: the first walking cell's
	-- kind, lava, or rock
	-- (air: the first node below the first air from cy + 10 down)
	--   2 1 0 plateau by level, p path, s shelf or landing, a the altar's cell, c the column's
	--   spot, L the hall's lava, l other lava (the beach's pool, a channel), b the beach's floor,
	--   o another cavern's or way's floor, # rock
	local plan = {}
	for v = V1, V0, -1 do
		local row = {}
		for u = U0, U1 do
			local x, z = N.hall_xz(h, u, v)
			local ch = "#"
			local o = own[v * 4096 + u]
			if o then
				ch = o[2] == "plateau" and tostring(o[1]) or (o[2] == "path" and "p" or "s")
				if u == H.ALTAR_U and v == 0 then ch = "a" end
			else
				-- (the first node under the column's lowest air run's top: under a low roof too)
				local open = false
				for y = cy + 10, cy - 8, -1 do
					local id = at(x, y, z)
					if id == AIR then
						open = true
					elseif not open then
						-- rock over the floor's rows: not yet in the hall's air
					elseif id == LAVA then
						ch = (R.arena_inside(arena, u, v) and u >= H.PATH_FROM) and "L" or "l"
						if u >= H.COLUMN_U and u <= H.COLUMN_U + 2 and v >= -1 and v <= 1 then ch = "c" end
						break
					elseif solid(id) then
						if at(x, y + 1, z) == AIR and at(x, y + 2, z) == AIR then
							ch = (beach and R.dome_column(beach, x, z)) and "b" or "o"
						end
						break
					end
				end
			end
			row[#row + 1] = ch
		end
		plan[#plan + 1] = table.concat(row)
	end
	-- the side section along the axis (v 0): one character per node, rows cy + 18 to cy - 6
	--   . air, # rock, s a stair or slab, L lava
	local side = {}
	for y = cy + 18, cy - 6, -1 do
		local row = {}
		for u = U0, U1 do
			local x, z = N.hall_xz(h, u, 0)
			local id = at(x, y, z)
			row[#row + 1] = id == AIR and "." or (id == LAVA and "L" or ((id == STAIR or id == SLAB or id == OUTER) and "s" or "#"))
		end
		side[#side + 1] = table.concat(row)
	end
	-- the light at the plateau's and the path's feet cells (the band's own light)
	local e0 = {x = A.box.min.x - 2, y = cy - 4, z = A.box.min.z - 2}
	local e1 = {x = A.box.max.x + 2, y = cy + 6, z = A.box.max.z + 2}
	local light = {}
	R.light(c, 13, e0, e1, light, e0, e1, N.GLOW_LIGHT)
	local function lit(q)
		local v = light[(q.z - e0.z) * (e1.x - e0.x + 1) * (e1.y - e0.y + 1) + (q.y - e0.y) * (e1.x - e0.x + 1) +
			(q.x - e0.x) + 1] or 0
		return v % 16
	end
	local function stats(list)
		local vals = {}
		for _, q in ipairs(list) do vals[#vals + 1] = lit(q) end
		table.sort(vals)
		return {min = vals[1], median = vals[math.floor(#vals / 2) + 1], max = vals[#vals]}
	end
	local crown = {}
	for _, q in ipairs(A.plateau) do if q.y == cy + 2 then crown[#crown + 1] = q end end
	-- the ways in: where each meets the beach (back: the lava's channel; a side)
	local ways = {}
	for _, w in ipairs(L.ways) do
		if w.a == A.site or w.b == A.site then
			local o = by[w.a == A.site and w.b or w.a]
			local du, dv = N.hall_uv(h, o.x, o.z)
			local bu, bv = N.hall_uv(h, beach.x, beach.z)
			ways[#ways + 1] = {lava = w.lava, side = math.abs(dv - bv) > math.abs(du - bu) and
				(dv > bv and "+v" or "-v") or "back", type = o.type}
		end
	end
	local u_lo, v_hi = 0, H.POOL
	for z = beach.z - beach.reach, beach.z + beach.reach do
		for x = beach.x - beach.reach, beach.x + beach.reach do
			if R.dome_column(beach, x, z) then
				local u, v = N.hall_uv(h, x, z)
				u_lo, v_hi = math.min(u_lo, u), math.max(v_hi, math.abs(v))
			end
		end
	end
	local ct = last.rep.counts
	results[#results + 1] = {case = arg[i], attempt = L.attempt, floor = by[A.site].k, centre = A.centre,
		axis = A.axis, U0 = U0, U1 = U1, V0 = V0, V1 = V1, Y0 = cy - 6, Y1 = cy + 18, plan = plan, side = side,
		length = H.POOL - u_lo + 1, width = 2 * v_hi + 1, beach_back = u_lo, beach_width = 2 * v_hi + 1,
		ways = ways, reach_min = ct.arena_reach_min, creature_margin = ct.arena_creature_margin,
		lava = ct.arena_lava, exits = ct.arena_exits, plateau = #A.plateau, path = #A.path,
		shelves = #A.shelves, light = {plateau = stats(A.plateau), crown = stats(crown), path = stats(A.path)},
		node = A.node, beach = A.beach}
	io.stderr:write(("%s: attempt %d, floor %d, %d x %d\n"):format(arg[i], L.attempt, by[A.site].k,
		H.POOL - u_lo + 1, 2 * v_hi + 1))
end
local f = assert(io.open(out_path, "w"))
f:write(json({layouts = results, hall = {R = H.R, MIDDLE = H.MIDDLE, CROWN = H.CROWN, POOL = H.POOL,
	HALF = H.HALF, PATH_FROM = H.PATH_FROM, PATH_TO = H.PATH_TO, REACH = H.REACH, BEACH_U = H.BEACH_U,
	RETURN_U = H.RETURN_U, ALTAR_U = H.ALTAR_U, COLUMN_U = H.COLUMN_U, LANDING_U = H.LANDING_U}}))
f:close()
