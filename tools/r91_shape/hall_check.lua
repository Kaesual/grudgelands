-- Round 91 SHAPE: the altar's long hall measured on the generator's nodes (R.write through
-- walk.lua's Wk.region), for the lane's fixture (tools/r91_shape/portable_test.lua) and the
-- seed check over 40 layouts (tools/r90_size/check.lua). Node-based only, so it reads the
-- base's hall as well as SHAPE's:
--   outline   the pool's wall's radius at the lava's surface along rays from the plateau's
--             centre (away from the corridor) and each corridor wall's distance from the
--             axis: their spread (a circle and a box: about 0);
--   teeth     the tips of the teeth: lava columns away from the walls whose roof no
--             neighbour's lies under and one's lies three rows or more over; the lowest roof
--             over the lava (a wall's foot leaning in);
--   ledges    walking cells in the hall's columns and the columns beside them that are not
--             the hall's own (a ledge, a tooth or a wall a player or a creature could stand
--             on): none;
--   headroom  over every own cell (plateau, path, shelves, landing) and the column's
--             footprint the roof never under the design's (today's, whatever its noise:
--             the pool's vault 16 over y at P, 10 at radius POOL; the corridor's 10 over its
--             middle, a row lower every two past 6 across);
--   sight     from the beach's return point (eye 1.5 over the feet) to every plateau cell's
--             eye, and along the path (its first row's three cells to its last's and to the
--             crown): no rock but the hall's own floor on the line;
--   grid      LAVA's height scan over `altar.box` (grug_nether demonic_lava.lua
--             L.scan_heights: the first walkable node down from the box's top is the floor,
--             lava means none; L.feet takes a floor only when its feet cell lies in the box):
--             a feet cell exactly over every own cell, none anywhere else.
--   local HC = dofile("tools/r91_shape/hall_check.lua")(N, R, Wk)
--   local res = HC.check(L, c)   -- res.ok, res.text, and the numbers
return function(N, R, Wk)
	local HC = {}
	local floor, max, min, sqrt, abs = math.floor, math.max, math.min, math.sqrt, math.abs
	local H = N.HALL
	local AIR, LAVA = Wk.IDS.air, Wk.IDS.lava

	-- the design's roof over (u, v), rows over y (the base's arena_top at its noise's highest)
	function HC.design(u, v)
		local t, d2 = -math.huge, u * u + v * v
		local P2 = H.POOL * H.POOL
		if d2 <= P2 then t = H.POOL_TOP - floor((H.POOL_TOP - H.POOL_WALL) * d2 / P2 + 0.5) end
		if u >= H.PATH_FROM and u <= H.CORRIDOR_TO and abs(v) <= H.HALF then
			t = max(t, H.CORRIDOR_TOP + 1 - floor(max(0, abs(v) - 6) / 2))
		end
		return t
	end

	function HC.check(L, c)
		local A = L.arena
		local sh, beach
		for _, q in ipairs(L.shapes) do
			if q.t == "arena" then sh = q end
			if q.t == "dome" and q.owners[1] == A.site then beach = q end
		end
		local h = {x = A.centre.x, z = A.centre.z, ax = A.axis.x, az = A.axis.z}
		local cy = A.centre.y
		-- (the shape's box and the beach's return point, as proofs.lua P.arena's region)
		local g = Wk.region(c, {x = min(sh.x1, A.beach.x - 4) - 3, y = cy - 8, z = min(sh.z1, A.beach.z - 4) - 3},
			{x = max(sh.x2, A.beach.x + 4) + 3, y = cy + 26, z = max(sh.z2, A.beach.z + 4) + 3})
		local function xz(u, v) return N.hall_xz(h, u, v) end
		local function key(x, z) return z * 65536 + x end
		-- the hall's own cells by column (their feet row)
		local own = {}
		local function mark(q) own[key(q.x, q.z)] = q.y end
		for _, list in ipairs({A.plateau, A.path, A.landing}) do
			for _, q in ipairs(list) do mark(q) end
		end
		for _, s in ipairs(A.shelves) do
			for _, q in ipairs(s.cells) do mark(q) end
		end
		own[key(A.node.x, A.node.z)] = A.node.y + 1
		-- a column of the footprint: its lava at y - 3 (on the hall's side of the beach) or an
		-- own cell; its bottom air row
		local function bottom(x, z)
			local f = own[key(x, z)]
			if f then return f end
			local u = N.hall_uv(h, x, z)
			if u >= H.PATH_FROM and g.node(x, cy - 3, z) == LAVA then return cy - 2 end
			return nil
		end
		local function inside(u, v)
			local x, z = xz(u, v)
			return bottom(x, z) ~= nil
		end
		local function roof(x, z)
			local b = bottom(x, z)
			if not b then return nil end
			local y = b
			while g.node(x, y + 1, z) == AIR and y + 1 <= g.max.y do y = y + 1 end
			return y
		end
		local res = {}
		-- outline: the pool's wall along rays (2 degrees apart, away from the corridor)
		local rmin, rmax = math.huge, -math.huge
		for a = 0, 358, 2 do
			local cu, cv = math.cos(a * math.pi / 180), math.sin(a * math.pi / 180)
			if cu > -0.55 then
				local last = 0
				for s = 2 * H.R, 70 do
					local u, v = floor(cu * s * 0.5 + 0.5), floor(cv * s * 0.5 + 0.5)
					if inside(u, v) then last = s * 0.5 end
				end
				rmin, rmax = min(rmin, last), max(rmax, last)
			end
		end
		res.pool_lo, res.pool_hi = rmin, rmax
		-- each corridor wall's distance from the axis, from the beach's end to past the shelves
		local walls = {}
		for i, sg in ipairs({-1, 1}) do
			local lo, hi = math.huge, -math.huge
			-- (to 11 short of the plateau's edge: the pool's outline aside, R 16 since Round 91.1)
			for u = H.PATH_FROM + 1, -H.R - 11 do
				local v = 0
				while inside(u, v + sg) and abs(v) < 30 do v = v + sg end
				lo, hi = min(lo, abs(v)), max(hi, abs(v))
			end
			walls[i] = {lo, hi}
		end
		res.walls = walls
		-- teeth, the lowest roof over the lava
		local teeth, low = 0, math.huge
		local hall_cols = {}
		for z = g.min.z + 2, g.max.z - 2 do
			for x = g.min.x + 2, g.max.x - 2 do
				local r = roof(x, z)
				if r then
					hall_cols[#hall_cols + 1] = {x, z}
					if not own[key(x, z)] then
						low = min(low, r - cy)
						-- (a tooth's tip: away from the walls, no neighbour's roof lower, one's three
						-- rows or more higher)
						local tip, hi = true, -math.huge
						for dz = -1, 1 do
							for dx = -1, 1 do
								if dx ~= 0 or dz ~= 0 then
									local rr = roof(x + dx, z + dz)
									if not rr or rr < r then tip = false elseif rr > hi then hi = rr end
								end
							end
						end
						if tip and hi - r >= 3 then teeth = teeth + 1 end
					end
				end
			end
		end
		res.teeth, res.low, res.columns = teeth, low, #hall_cols
		-- ledges: walking cells in the hall's columns and beside them, not its own (the
		-- beach's own columns aside)
		local seen, ledges, first = {}, 0, nil
		for _, q in ipairs(hall_cols) do
			for dz = -1, 1 do
				for dx = -1, 1 do
					local x, z = q[1] + dx, q[2] + dz
					local k = key(x, z)
					if not seen[k] and not (beach and R.dome_column(beach, x, z)) then
						seen[k] = true
						for y = cy - 3, g.max.y - 2 do
							if Wk.walk_cell(g, x, y, z) and own[k] ~= y then
								ledges = ledges + 1
								first = first or ("%d,%d,%d"):format(x, y, z)
							end
						end
					end
				end
			end
		end
		res.ledges, res.first_ledge = ledges, first
		-- headroom over the own cells and the column's footprint
		local low_room, room_min, worst = 0, math.huge, nil
		local function room(x, z)
			local u, v = N.hall_uv(h, x, z)
			local r = roof(x, z)
			local want = HC.design(u, v)
			local m = (r or -math.huge) - cy - want
			room_min = min(room_min, m)
			if m < 0 then
				low_room = low_room + 1
				worst = worst or ("%d,%d (u %d v %d): roof %s, the design's %d"):format(x, z, u, v,
					tostring(r and r - cy), want)
			end
		end
		local done = {}
		for _, list in ipairs({A.plateau, A.path, A.landing, A.column}) do
			for _, q in ipairs(list) do
				if not done[key(q.x, q.z)] then done[key(q.x, q.z)] = true; room(q.x, q.z) end
			end
		end
		for _, s in ipairs(A.shelves) do
			for _, q in ipairs(s.cells) do
				if not done[key(q.x, q.z)] then done[key(q.x, q.z)] = true; room(q.x, q.z) end
			end
		end
		res.low_room, res.room_min, res.first_low_room = low_room, room_min, worst
		-- sight
		local function clear(a, b)
			local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
			local n = max(1, floor(sqrt(dx * dx + dy * dy + dz * dz) * 5))
			for i = 1, n - 1 do
				local t = i / n
				local x, y, z = floor(a.x + dx * t + 0.5), floor(a.y + dy * t + 0.5), floor(a.z + dz * t + 0.5)
				if g.node(x, y, z) ~= AIR then
					local f = own[key(x, z)]
					if not (f and y < f) then return false end
				end
			end
			return true
		end
		local function eye(q) return {x = q.x, y = q.y + 1.5, z = q.z} end
		local lines, blocked, first_block = 0, 0, nil
		local function line(a, b)
			lines = lines + 1
			if not clear(eye(a), eye(b)) then
				blocked = blocked + 1
				first_block = first_block or ("%d,%d,%d to %d,%d,%d"):format(a.x, a.y, a.z, b.x, b.y, b.z)
			end
		end
		for _, q in ipairs(A.plateau) do line(A.beach, q) end
		for v = -1, 1 do
			local x1, z1 = xz(H.PATH_FROM, v)
			local x2, z2 = xz(H.PATH_TO, v)
			local a = {x = x1, y = cy, z = z1}
			line(a, {x = x2, y = cy, z = z2})
			line(a, {x = A.centre.x, y = cy + 2, z = A.centre.z})
		end
		res.lines, res.blocked, res.first_blocked = lines, blocked, first_block
		-- LAVA's height grid over its box
		local grid_bad, grid_feet, first_bad = 0, 0, nil
		local b0, b1 = A.box.min, A.box.max
		for x = b0.x, b1.x do
			for z = b0.z, b1.z do
				if not (x == A.node.x and z == A.node.z) then
					local fl
					for y = b1.y, b0.y, -1 do
						local id = g.node(x, y, z)
						if id ~= AIR then
							if id ~= LAVA and id ~= Wk.IDS.water then fl = y end
							break
						end
					end
					local feet = fl and fl + 1 <= b1.y and fl + 1 >= b0.y and fl + 1 or nil
					-- (an own cell: its feet; any other column: none)
					if feet ~= own[key(x, z)] then
						grid_bad = grid_bad + 1
						first_bad = first_bad or ("%d,%d"):format(x, z)
					end
					if feet then grid_feet = grid_feet + 1 end
				end
			end
		end
		res.grid_bad, res.grid_feet, res.first_grid_bad = grid_bad, grid_feet, first_bad
		res.natural = (rmax - rmin) >= 3 and (walls[1][2] - walls[1][1]) >= 2 and (walls[2][2] - walls[2][1]) >= 2 and
			teeth >= 3
		res.holds = ledges == 0 and low_room == 0 and blocked == 0 and grid_bad == 0
		res.ok = res.natural and res.holds
		res.text = ("pool wall %.1f .. %.1f from P, corridor walls %d .. %d and %d .. %d from the axis; %d teeth, " ..
			"the lowest roof over the lava %d over y; %d ledges%s; headroom over %d own and column columns at least " ..
			"%d over the design's (%d under%s); %d of %d sight lines blocked%s; LAVA's grid %d feet cells, %d wrong%s"):format(
			rmin, rmax, walls[1][1], walls[1][2], walls[2][1], walls[2][2], teeth, low, ledges,
			first and (" (" .. first .. ")") or "", (function() local k = 0 for _ in pairs(done) do k = k + 1 end return k end)(),
			room_min, low_room, worst and (" (" .. worst .. ")") or "", blocked, lines,
			first_block and (" (" .. first_block .. ")") or "", grid_feet, grid_bad, first_bad and (" (" .. first_bad .. ")") or "")
		return res
	end
	return HC
end
