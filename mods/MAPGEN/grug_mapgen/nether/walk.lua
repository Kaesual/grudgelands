-- The Nether's walk data (Round 90 lane GEN, plan section 3.3): one grid per floor in the
-- Expeditions' format (docs/technical/expedition-template-format.md, the `grid` section;
-- grug_expeditions/walkgrid.lua reads it as it is) plus links where floors meet (the
-- stairwells and the descents). Read from the rasterizer's own nodes (raster.lua), never
-- from the shapes, so the data is what the world holds. Pure Lua 5.1.
--
--   local Wk = dofile(dir .. "/walk.lua")(R)        -- R: raster.lua
--   local g = Wk.region(c, min, max)                 -- the nodes of a box
--   local f = Wk.floor(c, layout, k)                 -- floor k's grid
--     f = {k, base_y, x0, z0, sx, sz, grid, cells, conflicts, name, size}
--     W.new(f) of grug_expeditions/walkgrid.lua takes it: box-relative x = x - x0,
--     z = z - z0, feet row = base_y + height
--   local links = Wk.links(c, layout, N)             -- {edge, kind, from, to, path}
--
-- A floor's grid holds every walking cell whose feet lie within VARY + 3 of the floor's
-- height (a cavern's floor lies within VARY of it): one
-- per column, the lowest; the floor's `conflicts` counts columns with a second one (the
-- proofs require none). A link is a walker's way from a cavern of one floor to one of the
-- next, cell by cell: a ramp's shaft is only in its link.
return function(R)
	local Wk = {}
	-- (the glowing rock is rock to a walker and to the proofs: brimstone's id, Round 90 GEN2)
	Wk.IDS = {rock = 1, brimstone = 2, air = 3, lava = 4, stair = 5, water = 6, slab = 7, outer = 8,
		glow = 2}
	local ROCK, BRIM, AIR, LAVA, STAIR, WATER, SLAB, OUTER = 1, 2, 3, 4, 5, 6, 7, 8
	-- (the places' nodes, Round 91 PLACES, raster.lua R.PLACE_KINDS: a full node is rock to a
	-- walker, a node passed through air, a plinth a support nobody steps up onto (its top a
	-- walking cell, a statue's or a Latchstone's), and every other decor in the way: nobody
	-- stands in it or on it)
	Wk.DECOR, Wk.PLINTH = 10, 11
	local PLINTH = Wk.PLINTH
	for kind, k in pairs(R.PLACE_KINDS) do
		Wk.IDS[kind] = (k.walk == "brimstone" and BRIM) or (k.walk == "plinth" and PLINTH) or
			(k.walk == "air" and AIR) or Wk.DECOR
	end
	Wk.NONE, Wk.CLEAR_CAP = 255, 6
	-- a cavern's floor lies REL_LO .. REL_HI levels off its site's height (layout.lua
	-- N.REL_LO, N.REL_HI)
	Wk.REL_LO, Wk.REL_HI = -5, 5
	local MOVES = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
	local QUADS = {{1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
	local QUAD_BIT = {2, 4, 8, 16}
	local floor, max, min, abs = math.floor, math.max, math.min, math.abs

	-- The nodes of the box min..max; outside it every node reads brimstone. `buf` ({data,
	-- p2}, optional) lends its two tables, so a caller that reads many boxes in turn
	-- reuses them.
	function Wk.region(c, mn, mx, buf)
		local g = {min = {x = mn.x, y = mn.y, z = mn.z}, max = {x = mx.x, y = mx.y, z = mx.z},
			data = buf and buf.data or {}, p2 = buf and buf.p2 or {}}
		g.sx, g.sy, g.sz = mx.x - mn.x + 1, mx.y - mn.y + 1, mx.z - mn.z + 1
		R.write(c, Wk.IDS, g.min, g.max, g.data, g.p2, g.min, g.max)
		local sx, sxy = g.sx, g.sx * g.sy
		local x0, y0, z0, x1, y1, z1 = mn.x, mn.y, mn.z, mx.x, mx.y, mx.z
		local data, p2 = g.data, g.p2
		function g.idx(x, y, z)
			if x < x0 or x > x1 or y < y0 or y > y1 or z < z0 or z > z1 then return nil end
			return (z - z0) * sxy + (y - y0) * sx + (x - x0) + 1
		end
		function g.node(x, y, z)
			if x < x0 or x > x1 or y < y0 or y > y1 or z < z0 or z > z1 then return BRIM end
			return data[(z - z0) * sxy + (y - y0) * sx + (x - x0) + 1]
		end
		function g.param2(x, y, z)
			if x < x0 or x > x1 or y < y0 or y > y1 or z < z0 or z > z1 then return 0 end
			return p2[(z - z0) * sxy + (y - y0) * sx + (x - x0) + 1]
		end
		return g
	end

	local function supports(id)
		return id == ROCK or id == BRIM or id == STAIR or id == SLAB or id == OUTER or id == PLINTH
	end
	Wk.supports = supports

	-- A player's walking cell: a support below, two rows of air.
	function Wk.walk_cell(g, x, y, z)
		return supports(g.node(x, y - 1, z)) and g.node(x, y, z) == AIR and
			g.node(x, y + 1, z) == AIR
	end

	-- Can a walker step up onto the node at (x, y, z) moving in direction (dx, dz)? The
	-- side it comes from must be fully low (both of that side's quarters at half height):
	-- a stair rising toward (dx, dz), an outer stair whose high quarter is not on that
	-- side, a slab. (raster.lua shape_for builds exactly that.)
	function Wk.step_ok(g, x, y, z, dx, dz)
		local id = g.node(x, y, z)
		if id == SLAB then return true end
		local p2 = g.param2(x, y, z)
		local ex, ez = -dx, -dz
		if id == STAIR then
			local r = R.RISE[p2]
			return r ~= nil and r[1] == dx and r[2] == dz
		elseif id == OUTER then
			local q = R.OUTER_HIGH[p2]
			if not q then return false end
			if ex ~= 0 then return q[1] ~= ex end
			return q[2] ~= ez
		end
		return false
	end
	Wk.stair_rising = Wk.step_ok

	-- A player's moves from a walking cell: {x, y, z, dy, dx, dz}; a step up needs the
	-- third row free at the start, a step down at the end (the head passes the step).
	function Wk.player_moves(g, x, y, z)
		local out = {}
		for k = 1, 4 do
			local d = MOVES[k]
			local nx, nz = x + d[1], z + d[2]
			for dy = -1, 1 do
				local ny = y + dy
				if Wk.walk_cell(g, nx, ny, nz) and
						(dy ~= 1 or (g.node(x, y + 2, z) == AIR and g.node(nx, ny - 1, nz) ~= PLINTH)) and
						(dy ~= -1 or g.node(nx, y + 1, nz) == AIR) then
					out[#out + 1] = {nx, ny, nz, dy, d[1], d[2]}
				end
			end
		end
		return out
	end

	local function bytes(t, n)
		local parts = {}
		for i = 1, n, 4096 do
			parts[#parts + 1] = string.char(unpack(t, i, min(i + 4095, n)))
		end
		return table.concat(parts)
	end

	-- The floor's feet rows and its box over x and z (every shape that meets the band).
	function Wk.floor_band(c, layout, k)
		local p = layout.params
		local y = layout.floors[k]
		local fy1, fy2 = y - p.vary - 3 + Wk.REL_LO, y + p.vary + 3 + Wk.REL_HI
		local b = {x1 = math.huge, x2 = -math.huge, z1 = math.huge, z2 = -math.huge}
		for _, q in ipairs(c.prims) do
			if q.y1 <= fy2 + 2 and q.y2 >= fy1 - 2 then
				b.x1, b.x2 = min(b.x1, q.x1), max(b.x2, q.x2)
				b.z1, b.z2 = min(b.z1, q.z1), max(b.z2, q.z2)
			end
		end
		return fy1, fy2, b
	end

	-- Floor k's grid (walkgrid.py's rules on the floor's cells), read tile by tile: each
	-- tile's nodes with a margin of TILE_MARGIN columns (a cell's clearance looks
	-- CLEAR_CAP - 1 columns out), a tile that no shape meets (all rock) skipped. The same
	-- bytes as one box over the whole floor, at a fraction of its memory (Round 90 SIZE:
	-- one box over a floor of the 9 x 9 level allocated some 600 MB).
	local TILE, TILE_MARGIN = 80, Wk.CLEAR_CAP
	function Wk.floor(c, layout, k)
		local fy1, fy2, b = Wk.floor_band(c, layout, k)
		local x0, z0 = b.x1 - 1, b.z1 - 1
		local sx, sz = b.x2 - b.x1 + 3, b.z2 - b.z1 + 3
		local base = fy1 - 1
		local gy1, gy2 = fy1 - 2, fy2 + 3
		local cells, conflicts = 0, 0
		local buf = {data = {}, p2 = {}}
		local NONE = Wk.NONE
		local planes = {{}, {}, {}, {}}
		for tz = 0, sz - 1, TILE do
			local tz2 = min(tz + TILE - 1, sz - 1)
			local rows = {{}, {}, {}, {}}
			for tx = 0, sx - 1, TILE do
				local tx2 = min(tx + TILE - 1, sx - 1)
				local w0 = {x = x0 + tx - TILE_MARGIN, y = gy1, z = z0 + tz - TILE_MARGIN}
				local w1 = {x = x0 + tx2 + TILE_MARGIN, y = gy2, z = z0 + tz2 + TILE_MARGIN}
				if #R.prims_in(c, w0, w1) > 0 then
					local n1, n2 = Wk.floor_tile(c, buf, w0, w1, x0, z0, sx, sz, tx, tx2, tz, tz2,
						fy1, fy2, base, rows)
					cells, conflicts = cells + n1, conflicts + n2
				else
					for z = tz, tz2 do
						local o = (z - tz) * sx
						for x = tx, tx2 do
							rows[1][o + x + 1] = NONE
							rows[2][o + x + 1], rows[3][o + x + 1], rows[4][o + x + 1] = 0, 0, 0
						end
					end
				end
			end
			for p = 1, 4 do planes[p][#planes[p] + 1] = bytes(rows[p], (tz2 - tz + 1) * sx) end
		end
		local grid = table.concat(planes[1]) .. table.concat(planes[2]) .. table.concat(planes[3]) ..
			table.concat(planes[4])
		return {k = k, name = "nether_floor_" .. k, base_y = base, x0 = x0, z0 = z0, sx = sx,
			sz = sz, size = {x = sx, z = sz}, grid = grid, cells = cells, conflicts = conflicts}
	end

	-- One tile tx..tx2, tz..tz2 (floor-relative columns) of Wk.floor: its nodes over
	-- w0..w1 (the tile and its margin), every column's walking cell there, then the tile's
	-- columns' mask, clearance and flags into `rows` (the strip's four planes, row-major
	-- from the strip's first row tz). Returns the tile's walking cells and conflicts.
	function Wk.floor_tile(c, buf, w0, w1, x0, z0, sx, sz, tx, tx2, tz, tz2, fy1, fy2,
			base, rows)
		local g = Wk.region(c, w0, w1, buf)
		-- the walking cell of every column of the tile and its margin inside the floor's box
		local lx1, lx2 = max(0, tx - TILE_MARGIN), min(sx - 1, tx2 + TILE_MARGIN)
		local lz1, lz2 = max(0, tz - TILE_MARGIN), min(sz - 1, tz2 + TILE_MARGIN)
		local lw = lx2 - lx1 + 1
		local H = {}
		local cells, conflicts = 0, 0
		for z = lz1, lz2 do
			local inside_z = z >= tz and z <= tz2
			for x = lx1, lx2 do
				local found
				local mine = inside_z and x >= tx and x <= tx2
				for y = fy1, fy2 do
					if Wk.walk_cell(g, x0 + x, y, z0 + z) then
						if found then
							if mine then conflicts = conflicts + 1 end
							break
						end
						found = y
					end
				end
				H[(z - lz1) * lw + (x - lx1) + 1] = found and (found - base) or Wk.NONE
				if found and mine then cells = cells + 1 end
			end
		end
		local function h(x, z)
			if x < 0 or z < 0 or x >= sx or z >= sz then return nil end
			local v = H[(z - lz1) * lw + (x - lx1) + 1]
			if v == Wk.NONE then return nil end
			return v
		end
		local function passes(x, y, z) return g.node(x0 + x, base + y, z0 + z) == AIR end
		local function straight(x, z, nx, nz)
			local a, bb = h(x, z), h(nx, nz)
			if not a or not bb or abs(a - bb) > 1 then return false end
			local top = max(a, bb)
			return passes(x, top, z) and passes(x, top + 1, z) and passes(nx, top, nz) and
				passes(nx, top + 1, nz)
		end
		local function blocked(x, z, hh, nx, nz)
			local nh = h(nx, nz)
			if nh then return nh >= hh + 2 end
			if nx < 0 or nz < 0 or nx >= sx or nz >= sz then return true end
			return not (passes(nx, hh, nz) and passes(nx, hh + 1, nz))
		end
		local HR, M, C, F = rows[1], rows[2], rows[3], rows[4]
		for z = tz, tz2 do
			for x = tx, tx2 do
				local i = (z - tz) * sx + x + 1
				local hh = h(x, z)
				HR[i] = hh or Wk.NONE
				local mask, clear, flags = 0, 0, 0
				if hh then
					local bit = 1
					for k2 = 1, 4 do
						local d = MOVES[k2]
						if straight(x, z, x + d[1], z + d[2]) then mask = mask + bit end
						bit = bit * 2
					end
					for k2 = 5, 8 do
						local d = MOVES[k2]
						local dx, dz = d[1], d[2]
						local hd = h(x + dx, z + dz)
						if straight(x, z, x + dx, z) and straight(x, z, x, z + dz) and
								straight(x + dx, z, x + dx, z + dz) and
								straight(x, z + dz, x + dx, z + dz) and hd and abs(hh - hd) <= 1 then
							mask = mask + bit
						end
						bit = bit * 2
					end
					clear = Wk.CLEAR_CAP
					for d = 1, Wk.CLEAR_CAP - 1 do
						local hit = false
						for dz = -d, d do
							for dx = -d, d do
								if (abs(dx) == d or abs(dz) == d) and blocked(x, z, hh, x + dx, z + dz) then
									hit = true
								end
							end
						end
						if hit then clear = d; break end
					end
					for q = 1, 4 do
						local qx, qz = QUADS[q][1], QUADS[q][2]
						if not (blocked(x, z, hh, x + qx, z) or blocked(x, z, hh, x, z + qz) or
								blocked(x, z, hh, x + qx, z + qz)) then
							flags = flags + QUAD_BIT[q]
						end
					end
				end
				M[i], C[i], F[i] = mask, clear, flags
			end
		end
		return cells, conflicts
	end

	-- A walker's breadth-first way from s to t inside g ({x, y, z} feet cells); allow
	-- limits the cells. The path, or nil.
	local function key(x, y, z) return (z * 4096 + y) * 4096 + x end
	function Wk.player_path(g, s, t, allow)
		local function k3(x, y, z)
			return ((z - g.min.z) * g.sy + (y - g.min.y)) * g.sx + (x - g.min.x)
		end
		local tk = k3(t.x, t.y, t.z)
		local prev = {[k3(s.x, s.y, s.z)] = false}
		local queue, head = {{s.x, s.y, s.z}}, 1
		local found = false
		while queue[head] do
			local q = queue[head]; head = head + 1
			if k3(q[1], q[2], q[3]) == tk then found = true; break end
			for _, mv in ipairs(Wk.player_moves(g, q[1], q[2], q[3])) do
				local nk = k3(mv[1], mv[2], mv[3])
				if prev[nk] == nil and g.idx(mv[1], mv[2], mv[3]) and
						(not allow or allow(mv[1], mv[2], mv[3])) then
					prev[nk] = q
					queue[#queue + 1] = {mv[1], mv[2], mv[3]}
				end
			end
		end
		if not found then return nil end
		local path, q = {}, queue[head - 1]
		while q do
			table.insert(path, 1, {x = q[1], y = q[2], z = q[3]})
			q = prev[k3(q[1], q[2], q[3])]
		end
		return path
	end
	Wk.key = key

	-- The walking cell nearest (x, z) at feet y (within a few nodes), or nil.
	function Wk.near_cell(g, x, y, z, reach)
		reach = reach or 3
		local best, bd
		for dz = -reach, reach do
			for dx = -reach, reach do
				for dy = -1, 1 do
					if Wk.walk_cell(g, x + dx, y + dy, z + dz) then
						local d = dx * dx + dz * dz + dy * dy
						if not bd or d < bd then best, bd = {x = x + dx, y = y + dy, z = z + dz}, d end
					end
				end
			end
		end
		return best
	end

	-- A way's anchor in one of its caverns: a point on its walking lanes `depth` nodes in
	-- from the cavern's centre toward the other end (a gallery: its platform).
	function Wk.anchor(layout, by, way, id, depth)
		local s = by[id]
		if s.kind == "gallery" then return {x = s.x, y = s.y, z = s.z} end
		if way.t == "ramp" then
			local q = way.ramp
			local dx, dz = q.x - s.x, q.z - s.z
			local d = math.sqrt(dx * dx + dz * dz)
			local inner = s.rmin - 4
			return {x = floor(s.x + dx / d * inner + 0.5), y = s.y, z = floor(s.z + dz / d * inner + 0.5)}
		end
		local o = by[way.a == id and way.b or way.a]
		local dd = depth or (s.reach - 3)
		-- the way's mouth in this cavern lies at its own level (layout.lua plan_relief)
		local y = s.y + ((way.a == id and way.mouth_a or way.mouth_b) or 0)
		if way.axis == "x" then
			local sign = o.x > s.x and 1 or -1
			return {x = floor(s.x + sign * dd), y = y, z = s.z + 1}
		end
		local sign = o.z > s.z and 1 or -1
		return {x = s.x + 1, y = y, z = floor(s.z + sign * dd)}
	end

	-- The box of a site's space (its cavern, or its chasm for a gallery).
	function Wk.site_box(by, s)
		local top = s.top + 1
		if s.kind == "gallery" then top = s.y + 8 end
		return {x1 = floor(s.x - s.reach) - 2, x2 = floor(s.x + s.reach) + 3,
			z1 = floor(s.z - s.reach) - 2, z2 = floor(s.z + s.reach) + 3, y1 = s.y - 5 + Wk.REL_LO,
			y2 = top}
	end

	-- The box around a way: both caverns and every shape of the way.
	function Wk.way_box(c, by, way)
		local a, b = Wk.site_box(by, by[way.a]), Wk.site_box(by, by[way.b])
		local u = {x1 = min(a.x1, b.x1), x2 = max(a.x2, b.x2), z1 = min(a.z1, b.z1),
			z2 = max(a.z2, b.z2), y1 = min(a.y1, b.y1), y2 = max(a.y2, b.y2)}
		for _, q in ipairs(c.prims) do
			if q.shape.edge == way.id then
				u.x1, u.x2 = min(u.x1, q.x1 - 2), max(u.x2, q.x2 + 2)
				u.z1, u.z2 = min(u.z1, q.z1 - 2), max(u.z2, q.z2 + 2)
				u.y1, u.y2 = min(u.y1, q.y1 - 2), max(u.y2, q.y2 + 2)
			end
		end
		return u
	end

	function Wk.way_region(c, by, way)
		local u = Wk.way_box(c, by, way)
		return Wk.region(c, {x = u.x1, y = u.y1, z = u.z1}, {x = u.x2, y = u.y2, z = u.z2})
	end

	-- The links where floors meet: every ramp and descent as a walker's cells from its
	-- upper cavern to its lower one.
	function Wk.links(c, layout, by)
		local out = {}
		for _, way in ipairs(layout.ways) do
			if way.t == "ramp" or way.t == "descent" then
				local a, b = by[way.a], by[way.b]
				if a.k > b.k then a, b = b, a end
				local g = Wk.way_region(c, by, way)
				local pa = Wk.anchor(layout, by, way, a.id)
				local pb = Wk.anchor(layout, by, way, b.id)
				local sa = Wk.near_cell(g, pa.x, pa.y, pa.z)
				local sb = Wk.near_cell(g, pb.x, pb.y, pb.z)
				local path = sa and sb and Wk.player_path(g, sa, sb)
				out[#out + 1] = {edge = way.id, kind = way.t, from = {floor = a.k, site = a.id, pos = sa},
					to = {floor = b.k, site = b.id, pos = sb}, path = path}
			end
		end
		return out
	end

	return Wk
end
