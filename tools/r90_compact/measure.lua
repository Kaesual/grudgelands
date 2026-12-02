-- Round 90 lane COMPACT: the Nether level's density, measured on its layout data and a few
-- rasterized boxes, for the same world seeds and records before and after the lane (the
-- repository path names which code builds them).
--   luajit tools/r90_compact/measure.lua <repo> <seed/record,...> [out.json]
-- Per layout (one JSON line to out.json, a summary line to stdout):
--   ways    every floor way's and descent's length rim to rim (along its line from the
--           first node outside one cavern's outline to the first outside the other's, a
--           dogleg's cross leg added), every ramp's walked length (the walkway at its middle
--           radius over its turns, and its two connectors from the caverns' rims);
--   sizes   every cavern's radius, reach and outline's narrowest and widest radius;
--   holds   what each cavern holds: worms only, a pack only, a pack and worms, the
--           mini-boss, by cavern type;
--   dense   the creatures (pack members, worms, mini-bosses) within ACTIVE nodes of each
--           cavern's centre: the most and the median;
--   open    the air nodes within OPEN nodes of the five largest caverns' centres (the most
--           open space a player looks into);
--   calm    the nearest placement to the arrival hall's box grown by its doorways, by kind;
--   draw    the floors' sites, ways and placements for the page.
local repo, case_text, out_path = arg[1], arg[2], arg[3]
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local sqrt, floor, max, min, abs = math.sqrt, math.floor, math.max, math.min, math.abs
local ACTIVE, OPEN, DOOR = 48, 32, 6

local function json(v)
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		return v == floor(v) and ("%d"):format(v) or ("%.3f"):format(v)
	elseif t == "string" then return ("%q"):format(v)
	elseif t == "boolean" then return tostring(v)
	elseif t == "table" then
		if #v > 0 or next(v) == nil then
			local o = {}
			for i = 1, #v do o[i] = json(v[i]) end
			return "[" .. table.concat(o, ",") .. "]"
		end
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = tostring(k) end
		table.sort(keys)
		local o = {}
		for _, k in ipairs(keys) do o[#o + 1] = ("%q:%s"):format(k, json(v[k] == nil and v[tonumber(k)] or v[k])) end
		return "{" .. table.concat(o, ",") .. "}"
	end
	return "null"
end

-- the outline's radius of a dome toward (ux, uz) from its centre: the last node inside
local function rim(dome, ux, uz)
	local d = 0
	while d < 80 do
		local x, z = floor(dome.x + ux * (d + 1) + 0.5), floor(dome.z + uz * (d + 1) + 0.5)
		if not R.dome_column(dome, x, z) then return d end
		d = d + 1
	end
	return d
end

local function measure(seed, record)
	local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
	local t0 = os.clock()
	local L, why = N.build(p, N.seed_text(seed, record, 1))
	local res = {case = seed .. "/" .. record, t_build = os.clock() - t0}
	if not L then res.failed = why; return res end
	res.attempt = L.attempt
	local by = N.site_index(L)
	local dome = {}
	for _, sh in ipairs(L.shapes) do if sh.t == "dome" then dome[sh.owners[1]] = sh end end
	local ramp_of = {}
	for _, sh in ipairs(L.shapes) do if sh.t == "ramp" then ramp_of[sh.edge] = sh end end
	-- ways
	local floor_len, descent_len, ramp_len, between = {}, {}, {}, {}
	local function fight(w, len)
		if w.a ~= L.hall.site and w.b ~= L.hall.site then between[#between + 1] = len end
	end
	for _, w in ipairs(L.ways) do
		local a, b = by[w.a], by[w.b]
		if w.t == "floor" or w.t == "descent" then
			local ax = w.axis == "x"
			local da = ax and (b.x - a.x) or (b.z - a.z)
			local sg = da > 0 and 1 or -1
			local ra = a.kind == "gallery" and a.r or rim(dome[a.id], ax and sg or 0, ax and 0 or sg)
			local rb = b.kind == "gallery" and b.r or rim(dome[b.id], ax and -sg or 0, ax and 0 or -sg)
			local cross = ax and abs(b.z - a.z) or abs(b.x - a.x)
			local len = max(0, abs(da) - ra - rb) + cross
			if w.t == "floor" then floor_len[#floor_len + 1] = len else descent_len[#descent_len + 1] = len end
			fight(w, len)
		elseif w.t == "ramp" then
			-- a spiral (before COMPACT step 2): its walkway at the middle radius over its
			-- turns; a stairwell: each leg from its entrance to the far landing and back, the
			-- landings across; and both connectors from the caverns' rims
			local sh = ramp_of[w.id]
			local walk
			if sh then
				walk = 2 * math.pi * sh.loops * (sh.r_in + sh.r_out) / 2
			else
				local up, lo = a, b
				if up.k > lo.k then up, lo = lo, up end
				walk = N.WELL_LEGS * N.well_u(up.y - lo.y) + (N.WELL_LEGS - 1) * 5
			end
			local con = 0
			for _, s in ipairs({a, b}) do
				local dx, dz = w.ramp.x - s.x, w.ramp.z - s.z
				local d = sqrt(dx * dx + dz * dz)
				con = con + max(0, d - rim(dome[s.id], dx / d, dz / d))
			end
			ramp_len[#ramp_len + 1] = walk + con
			fight(w, walk + con)
		end
	end
	res.ways = {floor = floor_len, descent = descent_len, ramp = ramp_len}
	-- between two fights: every way of two occupied caverns (not the hall, not a gallery
	-- over its chasm), rim to rim or walked
	res.ways.between = between
	-- sizes
	local sizes = {}
	for _, s in ipairs(L.sites) do
		if s.kind ~= "gallery" then
			local lo, hi = 99, 0
			for k = 0, 35 do
				local a = k * math.pi / 18
				local d = rim(dome[s.id], math.cos(a), math.sin(a))
				lo, hi = min(lo, d), max(hi, d)
			end
			sizes[#sizes + 1] = {s.type, s.r, s.reach, lo, hi}
		end
	end
	res.sizes = sizes
	-- holds
	local pl = L.placements
	local packs, worms, boss = {}, {}, {}
	for _, pk in ipairs(pl.packs) do packs[pk.site] = (packs[pk.site] or 0) + (pk.size or 3) end
	for _, lk in ipairs(pl.lurks) do worms[lk.site] = (worms[lk.site] or 0) + 1 end
	for _, b in ipairs(pl.bosses) do boss[b.site] = true end
	local holds = {}
	for _, s in ipairs(L.sites) do
		if s.kind ~= "gallery" and s.kind ~= "hall" then
			local t = s.altar and "altar" or s.type
			holds[t] = holds[t] or {worms = 0, pack = 0, both = 0, boss = 0, none = 0}
			local h = holds[t]
			if boss[s.id] then h.boss = h.boss + 1
			elseif packs[s.id] and worms[s.id] then h.both = h.both + 1
			elseif packs[s.id] then h.pack = h.pack + 1
			elseif worms[s.id] then h.worms = h.worms + 1
			else h.none = h.none + 1 end
		end
	end
	res.holds = holds
	-- dense
	local crea = {}
	for _, pk in ipairs(pl.packs) do crea[#crea + 1] = {pk.pos, pk.size or 3} end
	for _, lk in ipairs(pl.lurks) do crea[#crea + 1] = {lk.pos, 1} end
	for _, b in ipairs(pl.bosses) do crea[#crea + 1] = {b.pos, 1} end
	local counts = {}
	for _, s in ipairs(L.sites) do
		if s.kind ~= "gallery" then
			local n = 0
			for _, cr in ipairs(crea) do
				local dx, dy, dz = cr[1].x - s.x, cr[1].y - s.y, cr[1].z - s.z
				if dx * dx + dy * dy + dz * dz <= ACTIVE * ACTIVE then n = n + cr[2] end
			end
			counts[#counts + 1] = n
		end
	end
	table.sort(counts)
	res.dense = {max = counts[#counts], median = counts[floor(#counts / 2) + 1], creatures = 0}
	for _, cr in ipairs(crea) do res.dense.creatures = res.dense.creatures + cr[2] end
	-- open: air within OPEN of the largest caverns' centres
	local c = R.compile(L, N.shape_box)
	local big = {}
	for _, s in ipairs(L.sites) do if s.kind ~= "gallery" then big[#big + 1] = s end end
	table.sort(big, function(u, v) if u.r ~= v.r then return u.r > v.r end return u.id < v.id end)
	local best = 0
	for i = 1, min(5, #big) do
		local s = big[i]
		local g = Wk.region(c, {x = s.x - OPEN, y = s.y - 8, z = s.z - OPEN},
			{x = s.x + OPEN, y = s.y + 30, z = s.z + OPEN})
		local n = 0
		for z = s.z - OPEN, s.z + OPEN do
			for x = s.x - OPEN, s.x + OPEN do
				if (x - s.x) ^ 2 + (z - s.z) ^ 2 <= OPEN * OPEN then
					for y = s.y - 8, s.y + 30 do if g.node(x, y, z) == Wk.IDS.air then n = n + 1 end end
				end
			end
		end
		best = max(best, n)
	end
	res.open = best
	-- calm: the nearest creature to the hall's box grown by DOOR in x and z
	local hb = L.hall.box
	local function dist_box(q)
		local dx = max(hb.min.x - DOOR - q.x, 0, q.x - hb.max.x - DOOR)
		local dz = max(hb.min.z - DOOR - q.z, 0, q.z - hb.max.z - DOOR)
		local ey = q.y + 1.5
		local dy = max(hb.min.y - ey, 0, ey - hb.max.y)
		return sqrt(dx * dx + dy * dy + dz * dz)
	end
	local calm = {pack = 1e9, worm = 1e9, boss = 1e9}
	for _, pk in ipairs(pl.packs) do calm.pack = min(calm.pack, dist_box(pk.pos)) end
	for _, lk in ipairs(pl.lurks) do calm.worm = min(calm.worm, dist_box(lk.pos)) end
	for _, b in ipairs(pl.bosses) do calm.boss = min(calm.boss, dist_box(b.pos)) end
	res.calm = calm
	-- draw
	local d = {sites = {}, ways = {}, packs = {}, lurks = {}, bosses = {}, hall = L.hall.site,
		altar = L.altar, floors = L.floors}
	for _, s in ipairs(L.sites) do
		local outline = {}
		if s.kind ~= "gallery" then
			for k = 0, 23 do
				local a = k * math.pi / 12
				outline[#outline + 1] = rim(dome[s.id], math.cos(a), math.sin(a))
			end
		end
		d.sites[#d.sites + 1] = {s.id, s.k, s.x, s.z, s.r, s.type or s.kind, s.y, outline}
	end
	for _, w in ipairs(L.ways) do
		local q = w.ramp and {w.ramp.x, w.ramp.z} or false
		d.ways[#d.ways + 1] = {w.a, w.b, w.t, w.lava and 1 or 0, q}
	end
	for _, pk in ipairs(pl.packs) do d.packs[#d.packs + 1] = {pk.pos.x, pk.pos.z, pk.pos.y, pk.size or 3} end
	for _, lk in ipairs(pl.lurks) do d.lurks[#d.lurks + 1] = {lk.pos.x, lk.pos.z, lk.pos.y} end
	for _, b in ipairs(pl.bosses) do d.bosses[#d.bosses + 1] = {b.pos.x, b.pos.z, b.pos.y} end
	local ramps = {}
	for _, sh in ipairs(L.shapes) do
		if sh.t == "ramp" then ramps[#ramps + 1] = {sh.cx, sh.cz, sh.r_out, sh.y0, sh.y0 + sh.delta} end
	end
	d.ramps = ramps
	res.draw = d
	res.sites = #L.sites
	return res
end

local function stats(t)
	if #t == 0 then return "-" end
	local s = {}
	for i, v in ipairs(t) do s[i] = v end
	table.sort(s)
	local sum = 0
	for _, v in ipairs(s) do sum = sum + v end
	return ("%.0f/%.0f/%.0f/%.0f mean %.1f n %d"):format(s[1], s[floor(#s / 4) + 1], s[floor(#s / 2) + 1],
		s[#s], sum / #s, #s)
end

local out = out_path and io.open(out_path, "a")
for case in case_text:gmatch("[^,]+") do
	local seed, record = case:match("([^/]+)/(%d+)")
	local ok, res = pcall(measure, seed, tonumber(record))
	if not ok then res = {case = case, error = tostring(res)} end
	if out then out:write(json(res), "\n"); out:flush() end
	if res.ways then
		print(("%s att %d: %d sites; floor ways %s; descents %s; ramps %s; between fights %s; dense max %d median %d of %d; " ..
			"open %d; calm pack %.1f worm %.1f boss %.1f; build %.2fs"):format(res.case, res.attempt, res.sites,
			stats(res.ways.floor), stats(res.ways.descent), stats(res.ways.ramp), stats(res.ways.between), res.dense.max,
			res.dense.median, res.dense.creatures, res.open, res.calm.pack, res.calm.worm, res.calm.boss,
			res.t_build))
	else
		print(res.case, "FAILED", res.failed or res.error)
	end
end
if out then out:close() end
