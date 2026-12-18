-- Round 90 lane SIZE: the route from the arrival hall to Round 91's altar plateau (the
-- largest lava lake's), measured on the rasterizer's own nodes, and the level's numbers
-- and costs, for one size over several world seeds and Nether records.
--   luajit tools/r90_size/route.lua <repo> <size> <seed/record,...> [proofs|noproofs] [out.json]
-- <size> names an entry of tools/r90_size/sizes.lua. One JSON object per layout goes to
-- out.json (one per line); a summary line per layout to stdout.
--
-- The walker: a feet cell with a support under it and two rows of air (walk.lua
-- walk_cell); moves to the 8 neighbours (a diagonal only where both sides pass), a rise
-- of one with a third row free (stairs and slabs are walked at full speed: the player's
-- step height is 0.6), a drop of up to three; the cost is the horizontal distance
-- (1 or 1.414). Inside a way's box from its anchor in one cavern to its anchor in the
-- other (walk.lua anchor, the points the proofs walk between); inside a cavern's box
-- between its anchors, the hall's arrival and the altar's plateau. The route is the
-- shortest chain of those. Drops (a shaft into a poison lake) are a second variant.
local repo, size_name, case_text = arg[1], arg[2], arg[3]
local do_proofs, out_path = arg[4] == "proofs", arg[5]
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local P = dofile(dir .. "/proofs.lua")(R, Wk)
local SIZES = dofile(repo .. "/tools/r90_size/sizes.lua")
local over = assert(SIZES[size_name], "no size " .. tostring(size_name))
local sqrt, floor, max, min, abs = math.sqrt, math.floor, math.max, math.min, math.abs
local AIR = Wk.IDS.air

local function params()
	local o = {level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)}
	for k, v in pairs(over) do o[k] = v end
	return N.params(o)
end

-- main.lua's serializer (sorted keys, exact numbers): the payload's size
local function ser(v, out)
	local t = type(v)
	if t == "number" then
		out[#out + 1] = v == 0 and "0" or (v == floor(v) and tostring(v) or ("%.17g"):format(v)) -- (no "-0", Round 91.1)
	elseif t == "string" then
		out[#out + 1] = ("%q"):format(v)
	elseif t == "boolean" then
		out[#out + 1] = tostring(v)
	elseif t == "table" then
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b)
			if type(a) ~= type(b) then return type(a) < type(b) end
			return a < b
		end)
		out[#out + 1] = "{"
		for _, k in ipairs(keys) do
			out[#out + 1] = tostring(k) .. "="
			ser(v[k], out)
			out[#out + 1] = ","
		end
		out[#out + 1] = "}"
	end
	return out
end

-- a plain JSON writer for the report's data
local function json(v)
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		return v == floor(v) and ("%d"):format(v) or ("%.2f"):format(v)
	elseif t == "string" then return ("%q"):format(v)
	elseif t == "boolean" then return tostring(v)
	elseif t == "nil" then return "null"
	end
	if #v > 0 or next(v) == nil then
		local parts = {}
		for i = 1, #v do parts[i] = json(v[i]) end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = ("%q:%s"):format(k, json(v[k])) end
	return "{" .. table.concat(parts, ",") .. "}"
end

-- ---- a binary heap ----------------------------------------------------------------
local function heap()
	local h, n = {}, 0
	local H = {}
	function H.push(cost, item)
		n = n + 1
		local i = n
		h[i] = {cost, item}
		while i > 1 do
			local pi = floor(i / 2)
			if h[pi][1] <= h[i][1] then break end
			h[pi], h[i] = h[i], h[pi]
			i = pi
		end
	end
	function H.pop()
		if n == 0 then return nil end
		local top = h[1]
		h[1] = h[n]; h[n] = nil; n = n - 1
		local i = 1
		while true do
			local l, r, s = 2 * i, 2 * i + 1, i
			if l <= n and h[l][1] < h[s][1] then s = l end
			if r <= n and h[r][1] < h[s][1] then s = r end
			if s == i then break end
			h[s], h[i] = h[i], h[s]
			i = s
		end
		return top[1], top[2]
	end
	return H
end

-- ---- the walker's Dijkstra inside a region ------------------------------------------
local DIRS8 = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
local function moves(g, x, y, z, out)
	local n = 0
	local free3 = g.node(x, y + 2, z) == AIR
	local okdir = {}
	for k = 1, 8 do
		local d = DIRS8[k]
		local dx, dz = d[1], d[2]
		local nx, nz = x + dx, z + dz
		if k > 4 and not (okdir[dx .. ",0"] and okdir["0," .. dz]) then
			-- a diagonal only where both of its sides pass
		else
			for dy = 1, -3, -1 do
				local ny = y + dy
				if Wk.walk_cell(g, nx, ny, nz) then
					local ok
					if dy == 1 then ok = free3
					elseif dy == 0 then ok = true
					else
						ok = true
						for yy = ny + 2, y + 1 do
							if g.node(nx, yy, nz) ~= AIR then ok = false; break end
						end
					end
					if ok then
						if k <= 4 then okdir[dx .. "," .. dz] = true end
						n = n + 1
						out[n] = {nx, ny, nz, k > 4 and 1.41421356 or 1, dy}
						break
					end
				end
			end
		end
	end
	return n
end

-- from start s ({x,y,z}) inside g: the cost to each of `targets` (a list of {x,y,z}), and
-- the path to each (cell lists) when `paths` is set
local function dijkstra(g, s, targets, paths)
	local function k3(x, y, z)
		return ((z - g.min.z) * g.sy + (y - g.min.y)) * g.sx + (x - g.min.x)
	end
	local want, left = {}, 0
	for i, t in ipairs(targets) do
		local k = k3(t.x, t.y, t.z)
		if not want[k] then left = left + 1 end
		want[k] = want[k] or {}
		table.insert(want[k], i)
	end
	local dist, prev, up = {}, {}, {}
	local sk = k3(s.x, s.y, s.z)
	dist[sk] = 0
	local H = heap()
	H.push(0, {s.x, s.y, s.z})
	local buf = {}
	local result = {}
	while left > 0 do
		local c, q = H.pop()
		if not c then break end
		local qk = k3(q[1], q[2], q[3])
		if c <= dist[qk] then
			if want[qk] then
				for _, i in ipairs(want[qk]) do result[i] = {cost = c, key = qk} end
				want[qk] = nil
				left = left - 1
			end
			local n = moves(g, q[1], q[2], q[3], buf)
			for m = 1, n do
				local mv = buf[m]
				if g.idx(mv[1], mv[2], mv[3]) then
					local nk = k3(mv[1], mv[2], mv[3])
					local nc = c + mv[4]
					if not dist[nk] or nc < dist[nk] - 1e-9 then
						dist[nk] = nc
						prev[nk] = q
						up[nk] = mv[5]
						H.push(nc, {mv[1], mv[2], mv[3]})
					end
				end
			end
		end
	end
	if paths then
		for i, r in pairs(result) do
			local cells, ascent, descent = {}, 0, 0
			local key = r.key
			local cur
			-- walk back
			local x0, y0, z0 = targets[i].x, targets[i].y, targets[i].z
			cur = {x0, y0, z0}
			while cur do
				cells[#cells + 1] = {cur[1], cur[2], cur[3]}
				local ck = k3(cur[1], cur[2], cur[3])
				local dy = up[ck]
				if dy then
					if dy > 0 then ascent = ascent + dy else descent = descent - dy end
				end
				cur = prev[ck]
			end
			r.cells, r.ascent, r.descent = cells, ascent, descent
		end
	end
	return result
end

local function region_of(c, b, pad)
	pad = pad or 0
	return Wk.region(c, {x = b.x1 - pad, y = b.y1 - pad, z = b.z1 - pad},
		{x = b.x2 + pad, y = b.y2 + pad, z = b.z2 + pad})
end

-- ---- one layout ---------------------------------------------------------------------
local function measure(seed, record)
	local p = params()
	local t0 = os.clock()
	local L, why = N.build(p, N.seed_text(seed, record, 1))
	local t_build = os.clock() - t0
	if not L then return {case = seed .. "/" .. record, failed = why} end
	t0 = os.clock()
	local c = R.compile(L, N.shape_box)
	local t_compile = os.clock() - t0
	local by = N.site_index(L)
	local payload = #table.concat(ser(L, {}))
	local res = {case = seed .. "/" .. record, attempt = L.attempt, sites = #L.sites,
		ways = #L.ways, t_build = t_build, t_compile = t_compile, payload = payload}
	-- the node box and the chunks
	local b = {x1 = math.huge, x2 = -math.huge, y1 = math.huge, y2 = -math.huge, z1 = math.huge,
		z2 = -math.huge}
	for _, q in ipairs(c.prims) do
		b.x1, b.x2 = min(b.x1, q.x1), max(b.x2, q.x2)
		b.y1, b.y2 = min(b.y1, q.y1), max(b.y2, q.y2)
		b.z1, b.z2 = min(b.z1, q.z1), max(b.z2, q.z2)
	end
	local chunks = 0
	for _ in pairs(c.index) do chunks = chunks + 1 end
	res.box = {b.x2 - b.x1 + 1, b.z2 - b.z1 + 1, b.y2 - b.y1 + 1}
	res.y = {b.y1, b.y2}
	res.band_share = (b.y2 - b.y1 + 1) / (p.level_top - p.level_bottom + 1)
	res.chunks = chunks
	-- the level's counts per floor
	local per = {}
	for k = 1, p.floors do per[k] = {caverns = 0, packs = 0, lurks = 0, gas = 0, lava_lakes = 0,
		poison_lakes = 0, bosses = 0, chasms = 0} end
	local types = {}
	for _, s in ipairs(L.sites) do
		if s.kind ~= "gallery" then per[s.k].caverns = per[s.k].caverns + 1 end
		if s.type == "lava_lake" then per[s.k].lava_lakes = per[s.k].lava_lakes + 1 end
		if s.type == "poison_lake" then per[s.k].poison_lakes = per[s.k].poison_lakes + 1 end
		if s.kind == "chasm" then per[s.k].chasms = per[s.k].chasms + 1 end
		types[s.type or s.kind] = (types[s.type or s.kind] or 0) + 1
	end
	local PL = L.placements
	for _, pk in ipairs(PL.packs) do local k = by[pk.site].k; per[k].packs = per[k].packs + 1 end
	for _, lk in ipairs(PL.lurks) do local k = by[lk.site].k; per[k].lurks = per[k].lurks + 1 end
	for _, gs in ipairs(PL.gas) do local k = by[gs.site].k; per[k].gas = per[k].gas + 1 end
	for _, bs in ipairs(PL.bosses) do local k = by[bs.site].k; per[k].bosses = per[k].bosses + 1 end
	res.per_floor, res.types = per, types
	res.packs, res.lurks, res.gas, res.bosses = #PL.packs, #PL.lurks, #PL.gas, #PL.bosses
	local turns, kinds = {}, {}
	for _, w in ipairs(L.ways) do
		kinds[w.t] = (kinds[w.t] or 0) + 1
	end
	for _, sh in ipairs(L.shapes) do
		if sh.t == "ramp" then turns[#turns + 1] = sh.loops end
	end
	res.way_kinds, res.ramp_turns = kinds, turns

	-- the anchors: per way and end, the walking cell the proofs start from
	t0 = os.clock()
	local nodes, node_list = {}, {}
	local site_nodes = {}
	local function add_node(key, site, pos)
		nodes[key] = {key = key, site = site, pos = pos, edges = {}}
		node_list[#node_list + 1] = nodes[key]
		site_nodes[site] = site_nodes[site] or {}
		table.insert(site_nodes[site], nodes[key])
		return nodes[key]
	end
	local way_len = {}
	local cells_of_edge = {}
	local function link(a, b, cost, info)
		a.edges[#a.edges + 1] = {to = b, cost = cost, info = info}
		b.edges[#b.edges + 1] = {to = a, cost = cost, info = info}
	end
	local missing = 0
	for _, way in ipairs(L.ways) do
		local g = Wk.way_region(c, by, way)
		local pa = Wk.anchor(L, by, way, way.a)
		local pb = Wk.anchor(L, by, way, way.b)
		local sa = Wk.near_cell(g, pa.x, pa.y, pa.z)
		local sb = Wk.near_cell(g, pb.x, pb.y, pb.z)
		if sa and sb then
			local r = dijkstra(g, sa, {sb}, true)[1]
			if r then
				local na = add_node("w" .. way.id .. "a", way.a, sa)
				local nb = add_node("w" .. way.id .. "b", way.b, sb)
				local info = {way = way.id, t = way.t, len = r.cost, ascent = r.ascent,
					descent = r.descent, cells = r.cells}
				link(na, nb, r.cost, info)
				way_len[way.id] = r.cost
			else
				missing = missing + 1
			end
		else
			missing = missing + 1
		end
	end
	-- the hall's arrival, the altar's plateau
	local hall = L.hall
	local start = add_node("start", hall.site, {x = hall.arrival.x, y = hall.arrival.y,
		z = hall.arrival.z})
	local altar = by[L.altar]
	local goal
	-- drops: the hole in the upper cavern, the lake below
	local drop_nodes = {}
	-- inside each cavern: its anchors to each other
	for _, s in ipairs(L.sites) do
		local list = site_nodes[s.id] or {}
		local box = Wk.site_box(by, s)
		local g = region_of(c, box, 1)
		if s.id == L.altar then
			local pl = s.plateau or {x = s.x, y = s.y, z = s.z}
			local cell = Wk.near_cell(g, pl.x, pl.y, pl.z, 3)
			if cell then goal = add_node("goal", s.id, cell); list = site_nodes[s.id] end
		end
		for _, d in ipairs(L.drops or {}) do
			if d.from == s.id then
				local cell = Wk.near_cell(g, d.x, d.top, d.z, 4)
				if cell then
					local nd = add_node("drop" .. d.from, s.id, cell)
					drop_nodes[#drop_nodes + 1] = {node = nd, drop = d}
					list = site_nodes[s.id]
				end
			end
		end
		if s.kind ~= "gallery" then
			for i = 1, #list do
				local targets = {}
				for j = i + 1, #list do targets[#targets + 1] = list[j].pos end
				if #targets > 0 then
					local rs = dijkstra(g, list[i].pos, targets, true)
					for j = i + 1, #list do
						local r = rs[j - i]
						if r then
							link(list[i], list[j], r.cost, {site = s.id, len = r.cost, ascent = r.ascent,
								descent = r.descent, cells = r.cells})
						end
					end
				end
			end
		else
			for i = 1, #list do
				for j = i + 1, #list do link(list[i], list[j], 0, {site = s.id, len = 0, ascent = 0,
					descent = 0, cells = {}}) end
			end
		end
	end
	res.t_anchors = os.clock() - t0
	res.missing_ways = missing
	-- the drops as one-way edges: the fall (about 2.5 s, counted as 10 nodes of walking)
	-- and the swim to the lake's anchors (straight, swimming at walking speed)
	local drop_edges = {}
	for _, dn in ipairs(drop_nodes) do
		local d = dn.drop
		for _, nb in ipairs(site_nodes[d.to] or {}) do
			if nb.key:sub(1, 1) == "w" then
				local dx, dz = nb.pos.x - d.x, nb.pos.z - d.z
				drop_edges[#drop_edges + 1] = {from = dn.node, to = nb, cost = 10 + sqrt(dx * dx + dz * dz),
					info = {drop = d.from, len = 10 + sqrt(dx * dx + dz * dz), ascent = 0,
						descent = d.top - d.bottom, cells = {}}}
			end
		end
	end
	-- `keep` (optional): the set of sites the route may pass (the lava's way)
	local function route(use_drops, keep)
		if not goal then return nil end
		local dist, prev = {[start.key] = 0}, {}
		local H = heap()
		H.push(0, start)
		while true do
			local cst, nd = H.pop()
			if not cst then break end
			if cst <= dist[nd.key] then
				if nd == goal then break end
				local function relax(e)
					if keep and not keep[e.to.site] then return end
					local nc = cst + e.cost
					if not dist[e.to.key] or nc < dist[e.to.key] - 1e-9 then
						dist[e.to.key] = nc
						prev[e.to.key] = {from = nd, info = e.info}
						H.push(nc, e.to)
					end
				end
				for _, e in ipairs(nd.edges) do relax(e) end
				if use_drops then
					for _, e in ipairs(drop_edges) do if e.from == nd then relax(e) end end
				end
			end
		end
		if not dist[goal.key] then return nil end
		local steps, cur = {}, goal
		while prev[cur.key] do
			table.insert(steps, 1, prev[cur.key].info)
			cur = prev[cur.key].from
		end
		local out = {len = dist[goal.key], ascent = 0, descent = 0, sites = {}, ways = {}, drops = 0,
			cells = {}}
		local seen = {}
		local function site_on(id)
			if not seen[id] then seen[id] = true; out.sites[#out.sites + 1] = id end
		end
		site_on(hall.site)
		for _, st in ipairs(steps) do
			out.ascent, out.descent = out.ascent + st.ascent, out.descent + st.descent
			if st.way then
				out.ways[#out.ways + 1] = {id = st.way, t = st.t, len = st.len}
				out.ways_len = (out.ways_len or 0) + st.len
				local w = L.ways[st.way]
				site_on(w.a); site_on(w.b)
			elseif st.drop then
				out.drops = out.drops + 1
			elseif st.site then
				site_on(st.site)
			end
			for _, cl in ipairs(st.cells) do out.cells[#out.cells + 1] = cl end
		end
		site_on(L.altar)
		return out
	end
	local rt = route(false)
	local rd = route(true)
	-- the lava's way: from the hall down the channels to the altar (proofs.lua "lava"),
	-- walked through those caverns and ways only
	local lava_keep, inflow = {}, {}
	for _, w in ipairs(L.ways) do if w.lava then inflow[w.down] = w end end
	do
		local id, n = L.altar, 0
		lava_keep[id] = true
		while inflow[id] and n <= #L.ways do id = inflow[id].up; lava_keep[id] = true; n = n + 1 end
	end
	local rl = route(false, lava_keep)
	if rl then res.lava_route = {len = rl.len, caverns = #rl.sites} end
	if not rt then
		res.route = false
	else
		-- the creatures it passes: a pack in a cavern on the route is a fight (the pack rule
		-- is a path cut); a worm or the mini-boss whose spot lies within its notice of a
		-- route cell (sight not tested: an upper bound)
		local on = {}
		for _, id in ipairs(rt.sites) do on[id] = true end
		local function near_route(pos, radius)
			local r2, best = radius * radius, math.huge
			for _, cl in ipairs(rt.cells) do
				local dx, dy, dz = cl[1] - pos.x, cl[2] - pos.y, cl[3] - pos.z
				local d2 = dx * dx + dy * dy + dz * dz
				if d2 < best then best = d2 end
			end
			return best <= r2, sqrt(best)
		end
		local packs, lurks, bosses = 0, 0, 0
		local pack_sizes, side_sizes = {}, {}
		for _, pk in ipairs(PL.packs) do
			if on[pk.site] then packs = packs + 1; pack_sizes[#pack_sizes + 1] = pk.size or 3 end
		end
		for _, lk in ipairs(PL.lurks) do if near_route(lk.pos, 14) then lurks = lurks + 1 end end
		local cradle = false
		for i, bs in ipairs(PL.bosses) do
			if near_route(bs.pos, 16) then
				bosses = bosses + 1
				if i == 1 then cradle = true end
			end
		end
		-- may pass: one way off the route
		local adj = {}
		for _, w in ipairs(L.ways) do
			adj[w.a] = adj[w.a] or {}; adj[w.b] = adj[w.b] or {}
			table.insert(adj[w.a], w.b); table.insert(adj[w.b], w.a)
		end
		local side = {}
		for id in pairs(on) do
			for _, o in ipairs(adj[id] or {}) do if not on[o] then side[o] = true end end
		end
		local sp, sl, sb = 0, 0, 0
		for _, pk in ipairs(PL.packs) do
			if side[pk.site] then sp = sp + 1; side_sizes[#side_sizes + 1] = pk.size or 3 end
		end
		for _, lk in ipairs(PL.lurks) do if side[lk.site] then sl = sl + 1 end end
		for _, bs in ipairs(PL.bosses) do if side[bs.site] then sb = sb + 1 end end
		-- a peek into each side cavern: its shortest way from the route there and back, and
		-- its crossing (1.2 r) there and back
		local peek = {}
		for _, w in ipairs(L.ways) do
			local o
			if on[w.a] and not on[w.b] then o = w.b elseif on[w.b] and not on[w.a] then o = w.a end
			if o and way_len[w.id] then
				local c2 = 2 * way_len[w.id] + (by[o].kind == "gallery" and 0 or 2.4 * by[o].r)
				if not peek[o] or c2 < peek[o] then peek[o] = c2 end
			end
		end
		local side_len, side_n = 0, 0
		for _, c2 in pairs(peek) do side_len, side_n = side_len + c2, side_n + 1 end
		local caverns = 0
		for _, id in ipairs(rt.sites) do if by[id].kind ~= "gallery" then caverns = caverns + 1 end end
		local wk = {}
		for _, w in ipairs(rt.ways) do wk[w.t] = (wk[w.t] or 0) + 1 end
		-- the lurks and packs inside the route's caverns (cleared as it goes)
		local in_lurks = 0
		for _, lk in ipairs(PL.lurks) do if on[lk.site] then in_lurks = in_lurks + 1 end end
		res.route = {len = rt.len, ways_len = rt.ways_len or 0, ascent = rt.ascent, descent = rt.descent, caverns = caverns,
			sites = rt.sites, way_kinds = wk, packs = packs, lurks_noticed = lurks,
			lurks_in = in_lurks, bosses = bosses, cradleback = cradle, side_packs = sp,
			pack_sizes = pack_sizes, side_pack_sizes = side_sizes,
			side_lurks = sl, side_bosses = sb, side_len = side_len, side_caverns = side_n,
			altar_floor = altar.k, straight =
			sqrt((altar.x - hall.centre.x) ^ 2 + (altar.z - hall.centre.z) ^ 2)}
		if rd and rd.len < rt.len - 0.5 then
			res.route_drops = {len = rd.len, drops = rd.drops, sites = rd.sites}
		end
		-- the "no map" model: from each cavern on the route a wrong branch is walked to its
		-- ends and back with probability one half (a random choice at each fork); the
		-- branches are the shortest-way tree's subtrees off the route (site level, a way's
		-- length plus the cavern's crossing)
		local sdist, sprev = {[hall.site] = 0}, {}
		local H = heap()
		H.push(0, hall.site)
		local cross = function(id) return by[id].kind == "gallery" and 0 or 1.2 * by[id].r end
		while true do
			local cst, id = H.pop()
			if not cst then break end
			if cst <= sdist[id] then
				for _, w in ipairs(L.ways) do
					if (w.a == id or w.b == id) and way_len[w.id] then
						local o = w.a == id and w.b or w.a
						local nc = cst + way_len[w.id] + cross(o)
						if not sdist[o] or nc < sdist[o] then
							sdist[o], sprev[o] = nc, {id, way_len[w.id] + cross(o)}
							H.push(nc, o)
						end
					end
				end
			end
		end
		local children = {}
		for id, pv in pairs(sprev) do
			children[pv[1]] = children[pv[1]] or {}
			table.insert(children[pv[1]], {id, pv[2]})
		end
		local function subtree(id)
			local wsum, packs_n, lurks_n, boss_n = 0, 0, 0, 0
			for _, pk in ipairs(PL.packs) do if pk.site == id then packs_n = packs_n + (pk.size or 3) / 3 end end
			for _, lk in ipairs(PL.lurks) do if lk.site == id then lurks_n = lurks_n + 1 end end
			for _, bs in ipairs(PL.bosses) do if bs.site == id then boss_n = boss_n + 1 end end
			for _, ch in ipairs(children[id] or {}) do
				local w2, p2, l2, b2 = subtree(ch[1])
				wsum, packs_n, lurks_n, boss_n = wsum + w2 + ch[2], packs_n + p2, lurks_n + l2, boss_n + b2
			end
			return wsum, packs_n, lurks_n, boss_n
		end
		local ex_len, ex_packs, ex_lurks, ex_boss = 0, 0, 0, 0
		for id in pairs(on) do
			for _, ch in ipairs(children[id] or {}) do
				if not on[ch[1]] then
					local w2, p2, l2, b2 = subtree(ch[1])
					-- walked there and back, with probability one half
					ex_len = ex_len + (w2 + ch[2])
					ex_packs, ex_lurks, ex_boss = ex_packs + p2 / 2, ex_lurks + l2 / 2, ex_boss + b2 / 2
				end
			end
		end
		local total = 0
		for _, l in pairs(way_len) do total = total + l end
		res.explore = {len = ex_len, packs = ex_packs, lurks = ex_lurks, bosses = ex_boss}
		res.ways_total = total
		-- the drawing: sites, ways and the route's sites
		local draw = {sites = {}, ways = {}, route = rt.sites, altar = L.altar, hall = hall.site,
			box = {b.x1, b.z1, b.x2, b.z2}, packs = {}, lurks = {}, bosses = {}}
		for _, s in ipairs(L.sites) do
			draw.sites[#draw.sites + 1] = {s.id, s.k, s.x, s.z, s.r, s.type or s.kind, s.y}
		end
		for _, w in ipairs(L.ways) do
			draw.ways[#draw.ways + 1] = {w.a, w.b, w.t, w.lava and 1 or 0}
		end
		for _, pk in ipairs(PL.packs) do draw.packs[#draw.packs + 1] = {pk.pos.x, pk.pos.z} end
		for _, lk in ipairs(PL.lurks) do draw.lurks[#draw.lurks + 1] = {lk.pos.x, lk.pos.z} end
		for _, bs in ipairs(PL.bosses) do draw.bosses[#draw.bosses + 1] = {bs.pos.x, bs.pos.z} end
		local rc = {}
		for i = 1, #rt.cells, 3 do rc[#rc + 1] = {rt.cells[i][1], rt.cells[i][3], rt.cells[i][2]} end
		draw.route_cells = rc
		res.draw = draw
	end
	if do_proofs then
		collectgarbage("collect")
		local m0 = collectgarbage("count")
		t0 = os.clock()
		local rep = P.run(L, c, by)
		res.t_proofs = os.clock() - t0
		res.proof_failures = #rep.failures
		res.proof_first = rep.failures[1]
		res.heap_after_proofs_kb = collectgarbage("count") - m0
		-- the walk grids' size (floors' grids as the main environment builds them)
		local grid_bytes, peak = 0, 0
		t0 = os.clock()
		for k = 1, p.floors do
			collectgarbage("collect")
			local m1 = collectgarbage("count")
			collectgarbage("stop")
			local f = Wk.floor(c, L, k)
			peak = max(peak, collectgarbage("count") - m1)
			collectgarbage("restart")
			grid_bytes = grid_bytes + #f.grid
		end
		res.floor_alloc_kb = peak
		res.t_floors = os.clock() - t0
		res.grid_bytes = grid_bytes
		-- the rasterizer per chunk: a sample of the touched chunks (every fifth)
		local keys = {}
		for k in pairs(c.index) do keys[#keys + 1] = k end
		table.sort(keys)
		local data, p2, light = {}, {}, {}
		local sum, worst, nch = 0, 0, 0
		for i = 1, #keys, 5 do
			local k = keys[i]
			local cx = (k + 512) % 1024 - 512
			local rest = (k - cx) / 1024
			local cy = (rest + 512) % 1024 - 512
			local cz = (rest - cy) / 1024
			local e0 = {x = cx * 80 - 48, y = cy * 80 - 48, z = cz * 80 - 48}
			local e1 = {x = e0.x + 111, y = e0.y + 111, z = e0.z + 111}
			if e1.y <= Z.BORDER_BOTTOM_Y then
				local t = os.clock()
				R.write(c, Wk.IDS, e0, e1, data, p2, e0, e1)
				R.light(c, 13, e0, e1, light, e0, e1)
				local dt = os.clock() - t
				sum, worst, nch = sum + dt, max(worst, dt), nch + 1
			end
		end
		res.chunk_ms = {mean = nch > 0 and sum / nch * 1000 or 0, worst = worst * 1000, n = nch}
	end
	return res
end

local out = out_path and io.open(out_path, "a")
for case in case_text:gmatch("[^,]+") do
	local seed, record = case:match("([^/]+)/(%d+)")
	local ok, res = pcall(measure, seed, tonumber(record))
	if not ok then res = {case = case, error = tostring(res)} end
	res.size = size_name
	if out then out:write(json(res), "\n"); out:flush() end
	if res.route then
		local r = res.route
		print(("%s %s att %d: %d caverns, box %dx%dx%d, route %.0f nodes (drops %s), up %d down %d, " ..
			"%d caverns, packs %d, worms %d, boss %d (cradle %s), side %d/%d/%d; explore +%.0f; " ..
			"proofs %s (%s fail) build %.2fs payload %d"):format(size_name, res.case, res.attempt,
			res.sites, res.box[1], res.box[2], res.box[3], r.len,
			res.route_drops and ("%.0f"):format(res.route_drops.len) or "-", r.ascent, r.descent,
			r.caverns, r.packs, r.lurks_noticed, r.bosses, tostring(r.cradleback), r.side_packs,
			r.side_lurks, r.side_bosses, res.explore.len, res.t_proofs and ("%.1fs"):format(res.t_proofs)
			or "-", tostring(res.proof_failures), res.t_build, res.payload))
		if res.proof_first then print("  first failure: " .. res.proof_first) end
	else
		print(size_name, res.case, "NO ROUTE", res.failed or res.error or "")
	end
end
if out then out:close() end
