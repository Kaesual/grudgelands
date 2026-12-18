-- The Nether's rasterizer (Round 90 lane GEN): the layout's shapes (layout.lua) as node
-- writers. Pure Lua 5.1, no engine call: the mapgen environment writes the band chunk by
-- chunk with it (mapgen.lua), the main environment and the fixtures read the same nodes
-- back for the walk data and the proofs (walk.lua, proofs.lua).
--
--   local R = dofile(dir .. "/raster.lua")(Z)            -- Z: grug_core/nether.lua
--   local c = R.compile(layout, N.shape_box)               -- writers, boxes, chunk index
--   R.write(c, ids, emin, emax, data, param2, wmin, wmax)  -- every node of wmin..wmax
--   R.touched(c, emin, emax)                               -- does any shape meet the box
--
-- Every node is a function of its position and the layout alone: the base rock by depth
-- (the border chunk's rock in the border chunk, brimstone below it, down to the map's
-- floor), then the shapes in their fixed order, later ones winning. So a chunk, its shell
-- and a fixture's box all get the same node whichever is written first. Nothing above
-- the border chunk's top is ever written.
--
-- ids: kind -> content id for "rock", "brimstone", "air", "lava", "stair", "water", and the
-- places' kinds (R.PLACE_KINDS, R.place_ids).
return function(Z)
	local R = {}

	-- ---- the places' nodes (Round 91 PLACES; grug_nether places.lua registers them) ------
	-- kind -> its node and how a walker and the light take it: `walk` "brimstone" (a full
	-- node one stands on), "plinth" (a full node one stands on but never steps up onto: a
	-- statue's or a Latchstone's, MODEL's node placed in the first air cell over it), "decor"
	-- (in the way: nobody stands in it or on it), "air" (passed through: walkable = false);
	-- every one but the full nodes passes light. The altar's node is ALTAR's (the review's L2): air where it is not
	-- registered (R.place_ids).
	R.PLACE_KINDS = {
		-- (a Sulphur Geysers' vent; a Worm Nest's vents are its plain floor, Round 91 VENT)
		vent = {node = "grug_nether:vent_stone", walk = "brimstone"},
		bone = {node = "grug_nether:bone_deck", walk = "brimstone"},
		plinth = {node = "grug_nether:plinth", walk = "plinth"},
		statue = {node = "grug_nether:statue", walk = "decor"},
		statue_broken = {node = "grug_nether:statue_broken", walk = "decor"},
		desk = {node = "grug_nether:ledger_desk", walk = "decor"},
		counter = {node = "grug_nether:counter", walk = "decor"},
		strongbox = {node = "grug_nether:strongbox", walk = "decor"},
		lectern = {node = "grug_nether:lectern", walk = "decor"},
		bloom = {node = "grug_nether:sulphur_bloom", walk = "decor"},
		speaking_stone = {node = "grug_nether:speaking_stone", walk = "decor"},
		crate = {node = "grug_nether:crate", walk = "decor"},
		supply_pack = {node = "grug_nether:supply_pack", walk = "decor"},
		standing_stone = {node = "grug_nether:standing_stone", walk = "decor"},
		-- (the Bone Bridge's rail pieces, Round 91 WIRE: R.rail_piece picks one per cell)
		rail = {node = "grug_nether:bone_rail", walk = "decor"},
		rail_outer = {node = "grug_nether:bone_rail_outer", walk = "decor"},
		rail_inner = {node = "grug_nether:bone_rail_inner", walk = "decor"},
		rail_end = {node = "grug_nether:bone_rail_end", walk = "decor"},
		rail_tee = {node = "grug_nether:bone_rail_tee", walk = "decor"},
		rail_cross = {node = "grug_nether:bone_rail_cross", walk = "decor"},
		rail_post = {node = "grug_nether:bone_rail_post", walk = "decor"},
		rib = {node = "grug_nether:bone_rib", walk = "decor"},
		rib_tip = {node = "grug_nether:bone_rib_tip", walk = "decor"},
		altar = {node = "grug_nether:tithe_altar", walk = "decor"},
		ember_stone = {node = "grug_nether:ember_waystone", walk = "decor"},
		bedroll = {node = "grug_nether:bedroll", walk = "air"},
		banner = {node = "grug_nether:banner", walk = "air"},
		coin_heap = {node = "grug_nether:coin_heap", walk = "air"},
		fire_ring = {node = "grug_nether:fire_ring", walk = "air"},
		-- (the Fallen Camp's two new pieces, Round 91 WIRE: walked through)
		fallen_fly = {node = "grug_nether:fallen_fly", walk = "air"},
		spilled_pot = {node = "grug_nether:spilled_pot", walk = "air"},
	}
	-- The places' kinds as content ids (an unregistered node is air), and the light levels of
	-- those that give light (R.light's point sources).
	function R.place_ids(registered, cid, air)
		local out, levels = {}, {}
		for kind, k in pairs(R.PLACE_KINDS) do
			local def = registered[k.node]
			out[kind] = def and cid(k.node) or air
			local l = def and math.min(14, def.light_source or 0) or 0
			if l > 1 then levels[kind] = l end
		end
		return out, levels
	end

	R.CHUNK = 80
	-- the border chunk's top and bottom node (grug_core.nether owns the numbers)
	R.BORDER_TOP, R.BORDER_BOTTOM = Z.TOP_Y, Z.BORDER_BOTTOM_Y
	R.HEAD = 4
	-- facedir -> the direction a stair rises toward (the vendored stairs mod's shape).
	R.RISE = {[0] = {0, 1}, [1] = {1, 0}, [2] = {0, -1}, [3] = {-1, 0}}
	local FACEDIR = {["1,0"] = 1, ["-1,0"] = 3, ["0,1"] = 0, ["0,-1"] = 2}
	-- (a zero without its sign: "-0" would miss the table, layout.lua nz)
	local function nz(a) if a == 0 then return 0 end return a end
	function R.facedir(dx, dz) return FACEDIR[nz(dx) .. "," .. nz(dz)] end

	local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

	-- ---- value noise (exact in doubles, so both environments agree) ----------------
	local M31 = 2147483647
	local function hash(s, i, j)
		local h = (i * 73856093 + j * 19349663 + s * 83492791) % M31
		h = (h * 48271) % M31
		h = (h * 48271) % M31
		return h / M31
	end
	-- Smooth value noise in [0, 1) over the plane, one lattice cell per unit.
	function R.noise(s, x, z)
		local x0, z0 = floor(x), floor(z)
		local fx, fz = x - x0, z - z0
		local ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
		local a, b = hash(s, x0, z0), hash(s, x0 + 1, z0)
		local c, d = hash(s, x0, z0 + 1), hash(s, x0 + 1, z0 + 1)
		local top = a + (b - a) * ux
		return top + (c + (d - c) * ux - top) * uz
	end
	local noise = R.noise

	-- A cavern's column (x, z) (layout.lua "dome"): its outline, wall and vault vary by
	-- the direction from the centre (noise on a circle: the cavern stays star-shaped from
	-- its centre, so a pack there sees every cell), the vault also by position (the wall
	-- between wall * wall_lo and that + wall_span rows). The outline: lobes of up to `amp`
	-- of the radius (three quarters broad, a quarter of twice as many narrow ones), times
	-- the stretch 1 + el * cos(2 (angle - its direction)) (`ec`, `es`: the cos and sin of
	-- twice the direction; a long cavern). Returns the outline's radius in that direction,
	-- the wall's height and the vault's, or nil outside the outline.
	local RING = 3.2
	function R.dome_column(sh, x, z)
		local dx, dz = x - sh.x, z - sh.z
		-- (the altar's beach stops at its clip, a disc round the plateau: Round 91 HALL)
		local cl = sh.clip
		if cl then
			local cx, cz = x - cl.x, z - cl.z
			if cx * cx + cz * cz < cl.r * cl.r then return nil end
		end
		local d = sqrt(dx * dx + dz * dz)
		local ux, uz = 0, 0
		if d > 0 then ux, uz = dx / d * RING, dz / d * RING end
		local seed = sh.seed
		local rr
		if sh.el then
			local n = 0.75 * (2 * noise(seed, ux + 20, uz + 20) - 1) +
				0.25 * (2 * noise(seed + 7, ux * 2 + 60, uz * 2 + 60) - 1)
			rr = sh.r * (1 + sh.amp * n)
			if sh.el > 0 and d > 0 then
				rr = rr * (1 + sh.el * ((dx * dx - dz * dz) * sh.ec + 2 * dx * dz * sh.es) / (d * d))
			end
		else
			rr = sh.r * (1 + sh.amp * (2 * noise(seed, ux + 20, uz + 20) - 1))
		end
		if d > rr then return nil end
		local wall = floor(sh.wall * sh.wall_lo + sh.wall_span * noise(seed + 11, ux + 27, uz + 27) + 0.5)
		if wall < R.HEAD + 1 then wall = R.HEAD + 1 end
		local vault = sh.cap * (0.6 + 0.8 * noise(seed + 23, ux * 0.7 + 40, uz * 0.7 + 40)) +
			1.5 * noise(seed + 37, x / 5, z / 5)
		return rr, wall, vault, d
	end

	-- The walking surface's lateral offset of a seg (a way that bends), per along t:
	-- smooth noise, calm (0) near both ends and inside the caverns it joins, never more
	-- than one node from one t to the next.
	local function seg_offsets(sh)
		local off = {}
		if (sh.amp or 0) == 0 then return off end
		local prev = 0
		for t = sh.a1, sh.a2 do
			local w = min(t - sh.calm_lo, sh.calm_hi - t) / 6
			if w < 0 then w = 0 elseif w > 1 then w = 1 end
			local target = floor(sh.amp * (2 * noise(sh.seed, t / 16, 0.5) - 1) * w + 0.5)
			if target > prev + 1 then target = prev + 1 elseif target < prev - 1 then target = prev - 1 end
			off[t], prev = target, target
		end
		prev = 0
		for t = sh.a2, sh.a1, -1 do
			local v = off[t]
			if v > prev + 1 then v = prev + 1 elseif v < prev - 1 then v = prev - 1 end
			off[t], prev = v, v
		end
		return off
	end
	R.seg_offsets = seg_offsets

	-- A seg's walking surface at along coordinate t, and the facedir of its stair or nil.
	local function seg_surface(sh, t)
		local c, n = sh.run, sh.n
		if n > 0 then
			if t < c then return sh.s1 end
			if t < c + n then return sh.s1 + t - c + 1, sh.axis == "x" and 1 or 0 end
			return sh.s1 + n
		elseif n < 0 then
			local m = -n
			if t < c then return sh.s1 end
			if t < c + m then return sh.s1 + c - t, sh.axis == "x" and 3 or 2 end
			return sh.s1 - m
		end
		return sh.s1
	end
	R.seg_surface = seg_surface

	-- ---- the support under a raised cell (relief, benches) ------------
	-- A cell at level h whose four neighbours' levels are lxp, lxm, lzp, lzm (+x, -x, +z,
	-- -z; nil where no walking surface is beside it, never lower): the node under its feet
	-- has every side toward a lower neighbour fully low, so a walker steps up onto it from
	-- there (proofs.lua step): nil (plain rock: no lower side), a stair rising away from one
	-- low side, an outer stair (its one high quarter opposite two adjacent low sides) or a
	-- slab (opposite or more low sides). Returns kind, param2.
	R.OUTER_HIGH = {[0] = {-1, 1}, [1] = {1, 1}, [2] = {1, -1}, [3] = {-1, -1}}
	function R.shape_for(h, lxp, lxm, lzp, lzm)
		local ex = (lxp and lxp < h) and 1 or 0
		local wx = (lxm and lxm < h) and 1 or 0
		local nz = (lzp and lzp < h) and 1 or 0
		local sz = (lzm and lzm < h) and 1 or 0
		local n = ex + wx + nz + sz
		if n == 0 then return nil end
		if n == 1 then
			if ex == 1 then return "stair", 3 end
			if wx == 1 then return "stair", 1 end
			if nz == 1 then return "stair", 2 end
			return "stair", 0
		end
		if n == 2 and ex + wx == 1 then
			local hx, hz = ex == 1 and -1 or 1, nz == 1 and -1 or 1
			for p = 0, 3 do
				local q = R.OUTER_HIGH[p]
				if q[1] == hx and q[2] == hz then return "outer", p end
			end
		end
		return "slab", 0
	end

	-- A cavern's floor (layout.lua add_relief, "relief"): a height field of levels over the
	-- site's height, with no base plane. Per column: the layout's base (a mound or a bowl
	-- round the centre and a tilt, R.relief_base = layout.lua N.relief_base) plus noise of
	-- amplitude `amp` and scale `scale`, rounded, within lo .. hi, and within each zone's
	-- bounds: a fixed zone holds its value `v`, a `min` zone at least `v`, each loosening by
	-- one level per RELIEF_RING nodes away from it. Then the field is made to change by one
	-- level at most between any two neighbours, diagonals included (the largest such field
	-- under it: a two-pass Chebyshev distance transform; it keeps every zone's bound, since
	-- the bounds change no faster), so every rise is a stair (shape_for). Computed once per
	-- cavern for its whole square and kept.
	R.RELIEF_RING = 1.5
	local function zone_dist(k, x, z)
		if k.r then
			local dx, dz = x - k.x, z - k.z
			return sqrt(dx * dx + dz * dz) - k.r
		end
		local vx, vz = k.x2 - k.x1, k.z2 - k.z1
		local len2 = vx * vx + vz * vz
		local u = len2 > 0 and ((x - k.x1) * vx + (z - k.z1) * vz) / len2 or 0
		if u < 0 then u = 0 elseif u > 1 then u = 1 end
		local ex, ez = x - (k.x1 + u * vx), z - (k.z1 + u * vz)
		return sqrt(ex * ex + ez * ez) - k.w
	end
	local function keep_dist(rel, x, z)
		local best = math.huge
		for _, k in ipairs(rel.keep) do
			local d = zone_dist(k, x, z)
			if d < best then best = d end
		end
		return best
	end
	R.keep_dist = keep_dist
	function R.relief_base(rel, x, z)
		local dx, dz = x - rel.x, z - rel.z
		local r0 = sqrt(dx * dx + dz * dz)
		local f = rel.flat or 0
		if r0 <= f then return rel.a0 end
		local w = (r0 - f) / r0
		return rel.a0 - rel.k0 * (r0 - f) + (rel.gx * dx + rel.gz * dz) * w
	end
	local grids = setmetatable({}, {__mode = "k"})
	local function level_grid(sh)
		local gr = grids[sh]
		if gr then return gr end
		local rel = sh.relief
		local x0, z0 = floor(sh.x - sh.reach) - 2, floor(sh.z - sh.reach) - 2
		local x1, z1 = floor(sh.x + sh.reach) + 2, floor(sh.z + sh.reach) + 2
		local sx = x1 - x0 + 1
		local v = {}
		for z = z0, z1 do
			for x = x0, x1 do
				local f = R.relief_base(rel, x, z)
				if rel.amp > 0 then
					f = f + rel.amp * (2 * noise(rel.seed, x / rel.scale, z / rel.scale) - 1)
				end
				local l = floor(f + 0.5)
				if l < rel.lo then l = rel.lo elseif l > rel.hi then l = rel.hi end
				-- the soft zones' bounds, then the hard zones' (they win where both bind)
				for pass = 1, 2 do
					local lo, hi = -math.huge, math.huge
					for _, k in ipairs(rel.keep) do
						if (pass == 2) == (k.hard == true) then
							local d = zone_dist(k, x, z)
							local cap = d > 0 and floor(d / R.RELIEF_RING) or 0
							if k.v - cap > lo then lo = k.v - cap end
							if not k.min and k.v + cap < hi then hi = k.v + cap end
						end
					end
					if l < lo then l = lo end
					if l > hi then l = hi end
				end
				v[(z - z0) * sx + (x - x0) + 1] = l
			end
		end
		-- one level per node at most, diagonals included: forward, then backward
		local nz = z1 - z0 + 1
		for k = 0, nz - 1 do
			for i = 0, sx - 1 do
				local j = k * sx + i + 1
				local m = v[j]
				if i > 0 and v[j - 1] + 1 < m then m = v[j - 1] + 1 end
				if k > 0 then
					local u = j - sx
					if v[u] + 1 < m then m = v[u] + 1 end
					if i > 0 and v[u - 1] + 1 < m then m = v[u - 1] + 1 end
					if i < sx - 1 and v[u + 1] + 1 < m then m = v[u + 1] + 1 end
				end
				v[j] = m
			end
		end
		for k = nz - 1, 0, -1 do
			for i = sx - 1, 0, -1 do
				local j = k * sx + i + 1
				local m = v[j]
				if i < sx - 1 and v[j + 1] + 1 < m then m = v[j + 1] + 1 end
				if k < nz - 1 then
					local u = j + sx
					if v[u] + 1 < m then m = v[u] + 1 end
					if i < sx - 1 and v[u + 1] + 1 < m then m = v[u + 1] + 1 end
					if i > 0 and v[u - 1] + 1 < m then m = v[u - 1] + 1 end
				end
				v[j] = m
			end
		end
		gr = {x0 = x0, z0 = z0, x1 = x1, z1 = z1, sx = sx, v = v}
		grids[sh] = gr
		return gr
	end
	function R.dome_level(sh, x, z)
		if not sh.relief then return 0 end
		local gr = level_grid(sh)
		if x < gr.x0 or x > gr.x1 or z < gr.z0 or z > gr.z1 then return 0 end
		return gr.v[(z - gr.z0) * gr.sx + (x - gr.x0) + 1]
	end

	-- ---- the shapes' writers: write(put, w0, w1) for the cells inside w0..w1 ------------
	local writers = {}

	-- The direction of (x, z) from a dome's centre on the noise circle.
	local function dx_unit(sh, x, z, d)
		return (x - sh.x) / d * RING, (z - sh.z) / d * RING
	end

	-- Whether the cavern's outline holds row yy of column (x, z) inside its walls (the
	-- dome writer's own test, its lean included; relief, stalagmites and stalactites
	-- aside): the open space a bridge over a chasm crosses.
	function R.dome_open(sh, x, yy, z)
		local rr, wall, vault, d = R.dome_column(sh, x, z)
		if not rr then return false end
		local ux, uz = 0, 0
		if d > 0 then ux, uz = dx_unit(sh, x, z, d) end
		local base_y = sh.y
		if not sh.tall then base_y = sh.y + R.dome_level(sh, x, z) end
		local lean = 0
		for t = 1, yy - base_y do
			if t < wall then
				local raw = 0.25 * noise(sh.seed + 61, ux * 1.3 + 5, uz * 1.3 + t * 0.35)
				if t < 3 then raw = 0 elseif t < 6 then raw = raw * (t - 2) / 4 end
				if raw > lean and not sh.tall then lean = raw end
			end
		end
		local t = yy - base_y
		if t < wall then return d <= rr * (1 - lean) end
		local rl = rr * (1 - lean)
		local u = (t - wall + 1) / vault
		return (d / rl) * (d / rl) + u * u <= 1
	end

	-- The highest air row of a cavern's column (its outline's rr, wall, vault and d from
	-- dome_column, its direction ux, uz on the noise circle, its floor fy): the wall leans in
	-- with height, never out again, then the vault (writers.dome; the glow's ceiling).
	local function column_top(sh, rr, wall, vault, d, ux, uz, fy)
		local base_y = sh.tall and sh.y or fy
		local lean, top = 0, fy - 1
		for yy = fy, sh.top do
			local t = yy - base_y
			local inside
			if t < wall then
				local raw = 0
				if t > 0 then
					raw = 0.25 * noise(sh.seed + 61, ux * 1.3 + 5, uz * 1.3 + t * 0.35)
					if t < 3 then raw = 0 elseif t < 6 then raw = raw * (t - 2) / 4 end
				end
				if raw > lean and not sh.tall then lean = raw end
				inside = d <= rr * (1 - lean)
			else
				local rl = rr * (1 - lean)
				local u = (t - wall + 1) / vault
				inside = (d / rl) * (d / rl) + u * u <= 1
			end
			if not inside then break end
			top = yy
		end
		return top
	end
	-- Whether (x, z) of a cavern is a stalagmite's column or a stalactite's (writers.dome).
	local function mite_column(sh, x, z) return sh.mites and x % 5 == 0 and z % 5 == 0 end
	local function tite_column(x, z) return (x + 2) % 4 == 0 and (z + 2) % 4 == 0 end
	-- The height of the stalagmite standing in a cavern's column (d its distance from the
	-- centre), or nil where none stands (writers.dome: a column of their grid holds one only
	-- where its noise passes, near the middle, away from the relief's zones).
	local function mite_height(sh, x, z, d)
		if not mite_column(sh, x, z) then return nil end
		local hsh = noise(sh.seed + 81, x * 0.5 + 0.25, z * 0.5 + 0.25)
		if hsh > 0.5 and d <= sh.r * 0.6 and R.keep_dist(sh.relief, x, z) >= 3 then
			return 3 + floor((hsh - 0.5) * 6)
		end
	end

	-- A cavern: per column of its outline the floor at its relief level (the node under the
	-- feet shaped by shape_for), a stalagmite on a sparse grid where the layout allows them,
	-- air up through the wall (leaning in with height, never out again: a column's air is
	-- one run from the floor up) into the vault, a stalactite on another grid hanging from
	-- it, never lower than five rows over the floor.
	function writers.dome(sh)
		local y = sh.y
		return function(put, w0, w1)
			local z0, z1 = max(sh.z - sh.reach, w0.z), min(sh.z + sh.reach, w1.z)
			local x0, x1 = max(sh.x - sh.reach, w0.x), min(sh.x + sh.reach, w1.x)
			if z0 > z1 or x0 > x1 then return end
			-- the levels of the window's columns and their neighbours, once
			local sx = x1 - x0 + 3
			local lv = {}
			for z = z0 - 1, z1 + 1 do
				for x = x0 - 1, x1 + 1 do
					local l = false
					if R.dome_column(sh, x, z) then l = R.dome_level(sh, x, z) end
					lv[(z - z0 + 1) * sx + (x - x0 + 1) + 1] = l
				end
			end
			local function level_at(x, z)
				return lv[(z - z0 + 1) * sx + (x - x0 + 1) + 1] or nil
			end
			for z = z0, z1 do
				for x = x0, x1 do
					local rr, wall, vault, d = R.dome_column(sh, x, z)
					if rr then
						local ux, uz = 0, 0
						if d > 0 then ux, uz = dx_unit(sh, x, z, d) end
						local l = level_at(x, z)
						local fy = y + l
						-- the node under the feet
						local kind, p2 = R.shape_for(l, level_at(x + 1, z), level_at(x - 1, z),
							level_at(x, z + 1), level_at(x, z - 1))
						if kind and fy - 1 >= w0.y and fy - 1 <= w1.y then put(x, fy - 1, z, kind, p2) end
						-- the column's air: find its top, then write
						-- the walls and the roof follow the floor (a chasm's stand on its site's
						-- height: its gallery's bridges cross it at a fixed height)
						local top = column_top(sh, rr, wall, vault, d, ux, uz, fy)
						local bottom = fy + (mite_height(sh, x, z, d) or 0)
						if tite_column(x, z) then
							local hk = noise(sh.seed + 91, x * 0.5 + 0.25, z * 0.5 + 0.25)
							if hk > 0.4 then top = max(min(top, fy + 6), top - 1 - floor((hk - 0.4) * 5)) end
						end
						for yy = max(bottom, w0.y), min(top, w1.y) do put(x, yy, z, "air", 0) end
					end
				end
			end
		end
	end

	-- A seg: its lanes follow the bend (seg_offsets); each side widens by up to `ext` lanes
	-- by noise, the lanes beyond the core with lower roofs the farther out (an arched
	-- section, low niches at the sides); between its calm stretches and away from its stair
	-- run the floor climbs and dips by up to `bump` levels (a smooth noise along the way,
	-- held within one level per three nodes of the stretch's ends), and a side's outer lanes
	-- rise by one more as a bench for stretches where the floor does not change; the roof
	-- rises by up to `roof` rows by noise along and across. Every cell's level is known,
	-- so the node under its feet takes its shape from its neighbours (shape_for).
	R.NICHE = 9
	local seg_geo = setmetatable({}, {__mode = "k"})
	function writers.seg(sh)
		local H = R.HEAD
		local x_axis = sh.axis == "x"
		local off = seg_offsets(sh)
		local ext, roof, seed = sh.ext or 0, sh.roof or 0, sh.seed or 0
		local width_hi = sh.trench and 4 or 2
		local m = sh.n > 0 and sh.n or -sh.n
		local bump = {}
		if (sh.bump or 0) > 0 and sh.calm_lo then
			local zones = {{sh.calm_lo, sh.calm_hi}}
			if m > 0 then zones = {{sh.calm_lo, sh.run - 3}, {sh.run + m + 2, sh.calm_hi}} end
			-- a wave along the way (a triangle of period P, 28 to 44 nodes, its phase and
			-- period the way's own and its phase wandering by noise), rounded to levels:
			-- a walker meets a rise or a dip every 3 to 6 nodes
			local P = 28 + seed % 17
			local phase = (seed % 101) / 101
			for _, zn in ipairs(zones) do
				local lo, hi = max(zn[1], sh.a1), min(zn[2], sh.a2)
				for t = lo, hi do
					local cap = min(floor(min(t - zn[1], zn[2] - t) / 3), sh.bump)
					local u = t / P + phase + 0.2 * noise(seed + 9, t / 12, 0.5)
					local tri = 1 - 4 * math.abs(u - floor(u) - 0.5)
					local raw = floor(sh.bump * tri + 0.5)
					if raw > cap then raw = cap elseif raw < -cap then raw = -cap end
					bump[t] = raw
				end
				-- one level per node at most, both ways
				for t = lo + 1, hi do
					local p = bump[t - 1]
					if bump[t] > p + 1 then bump[t] = p + 1 elseif bump[t] < p - 1 then bump[t] = p - 1 end
				end
				for t = hi - 1, lo, -1 do
					local p = bump[t + 1]
					if bump[t] > p + 1 then bump[t] = p + 1 elseif bump[t] < p - 1 then bump[t] = p - 1 end
				end
			end
		end
		local function base(t)
			return seg_surface(sh, t) - sh.s1 + (bump[t] or 0)
		end
		-- (in the calm stretch near a cavern the lanes stay the core: the cavern's relief
		-- begins beside them)
		local function lanes(t)
			if t < sh.a1 or t > sh.a2 then return nil end
			local line = sh.line + (off[t] or 0)
			local e = ext
			if sh.calm_lo and (t <= sh.calm_lo or t >= sh.calm_hi) then e = 0 end
			local lo = line - 1 - floor(e * 0.999 * noise(seed + 1, t / 6, 3.5))
			local hi = line + width_hi + floor(e * 0.999 * noise(seed + 2, t / 6, 7.5))
			return line, lo, hi
		end
		local function bench_ok(t)
			if not sh.calm_lo or t <= sh.calm_lo + 2 or t >= sh.calm_hi - 2 then return false end
			if m > 0 and t >= sh.run - 3 and t <= sh.run + m + 2 then return false end
			local b = bump[t] or 0
			return (bump[t - 1] or 0) == b and (bump[t + 1] or 0) == b
		end
		-- per along t, once per write: the lanes, the floor's level, the benches
		local LN, LO, HI, BASE, BHI, BLO = {}, {}, {}, {}, {}, {}
		local function prepare(t)
			if LN[t] ~= nil then return end
			local line, lo, hi = lanes(t)
			if not line then LN[t] = false; return end
			LN[t], LO[t], HI[t], BASE[t] = line, lo, hi, base(t)
			local ok = bench_ok(t)
			BHI[t] = ok and noise(seed + 5, t / 7, 0.5) > 0.55
			BLO[t] = ok and not sh.trench and noise(seed + 6, t / 7, 0.5) > 0.55
		end
		-- the level of lane c at t over the way's first surface, nil outside the way and in
		-- a channel's trench
		local function level(t, c)
			prepare(t)
			local line = LN[t]
			if not line or c < LO[t] or c > HI[t] then return nil end
			if sh.trench and c >= line - 1 and c <= line then return nil end
			local l = BASE[t]
			-- a channel's way out (proofs.lua exits): every NICHE nodes the bank's lane by
			-- the trench lies one level lower for two nodes, its support in the lava's row,
			-- never within two nodes of a crossing (layout.lua no_niche)
			if sh.trench and c == line + 1 and t % R.NICHE <= 1 then
				local free = true
				for _, q in ipairs(sh.no_niche or {}) do
					if t >= q[1] and t <= q[2] then free = false end
				end
				if free then return l - 1 end
			end
			if c > line + width_hi and BHI[t] then return l + 1 end
			if c < line - 1 and BLO[t] then return l + 1 end
			return l
		end
		-- (the glow reads the same lanes, levels and roof: R.glow_cells)
		seg_geo[sh] = {prepare = prepare, level = level, LN = LN, LO = LO, HI = HI, BASE = BASE,
			width_hi = width_hi, roof = roof, seed = seed}
		return function(put, w0, w1)
			local a_lo = max(sh.trim_lo or sh.a1, x_axis and w0.x or w0.z)
			local a_hi = min(sh.trim_hi or sh.a2, x_axis and w1.x or w1.z)
			local cw0, cw1 = x_axis and w0.z or w0.x, x_axis and w1.z or w1.x
			for t = a_lo, a_hi do
				prepare(t)
				local s = sh.s1 + BASE[t]
				local line, lo_c, hi_c = LN[t], LO[t], HI[t]
				for c = max(lo_c, cw0), min(hi_c, cw1) do
					local x, z = t, c
					if not x_axis then x, z = c, t end
					local trench = sh.trench and c >= line - 1 and c <= line
					local beyond = 0
					if c < line - 1 then beyond = line - 1 - c elseif c > line + width_hi then beyond = c - line - width_hi end
					local top = s + H - 1 + floor((roof + 0.999) * noise(seed + 3, t / 5, c / 5)) - beyond
					if trench then
						for y = max(s - 2, w0.y), min(top, w1.y) do
							put(x, y, z, y == s - 2 and "lava" or "air", 0)
						end
					else
						local l = level(t, c)
						local feet = sh.s1 + l
						local kind, kp2
						if x_axis then
							kind, kp2 = R.shape_for(l, level(t + 1, c), level(t - 1, c), level(t, c + 1), level(t, c - 1))
						else
							kind, kp2 = R.shape_for(l, level(t, c + 1), level(t, c - 1), level(t + 1, c), level(t - 1, c))
						end
						if kind and feet - 1 >= w0.y and feet - 1 <= w1.y then put(x, feet - 1, z, kind, kp2) end
						for y = max(feet, w0.y), min(top, w1.y) do put(x, y, z, "air", 0) end
					end
				end
			end
		end
	end

	-- ---- the glowing rock (Round 90 GEN2, the user's ruling 18) --------------------------
	-- A few nodes of the rock round a cavern or a way glow (grug_nether:glowing_brimstone):
	-- in its walls, its roof and, in a cavern, its floor, so that a room's shape shows from
	-- a few points of light. Each is a node of rock beside the host's own air, found from
	-- the host's geometry alone (the same functions its writer uses) and its seed; the
	-- `glow` shape (layout.lua, after every other shape) writes each where the node is
	-- still brimstone when it comes (a later shape that cut air or set rock there wins), so
	-- every node stays a function of its position. `spec` (layout.lua N.glow_spec): for a
	-- cavern `wall`, `ceil` and `floor` counts and `mouths` (a direction per way out, `side`
	-- nodes either side of it, `per` a side); for a way `every` (one node every so many
	-- along it). A floor node lies only on level ground (a full node, no stair), away from
	-- every zone of the cavern's relief (a way's mouth band, a ramp's connector, a
	-- creature's or a place's spot, a lake's shore: R.keep_dist), never under a stalagmite.
	local GLOW_KEEP = 2.5
	-- whether a player can step round a cell: its eight neighbours in turn round it, `w[i]`
	-- whether the i-th is a walking cell on its level; every walking neighbour of its four
	-- sides on one unbroken run of them round it (layout.lua N.way_round, the same rule)
	R.RING8 = {{1, 0}, {1, 1}, {0, 1}, {-1, 1}, {-1, 0}, {-1, -1}, {0, -1}, {1, -1}}
	function R.way_round(w)
		local start
		for i = 1, 8 do if not w[i] then start = i end end
		if not start then return true end
		local arc, run = {}, 0
		for k = 1, 8 do
			local i = (start + k - 1) % 8 + 1
			if w[i] then
				if k == 1 or not w[(i + 6) % 8 + 1] then run = run + 1 end
				arc[i] = run
			end
		end
		local seen
		for _, i in ipairs({1, 3, 5, 7}) do
			if w[i] then
				if seen and seen ~= arc[i] then return false end
				seen = arc[i]
			end
		end
		return true
	end
	-- how far (x, z) lies from the cavern's relief zones, a spot's disc taken at least a node
	-- wide (a disc soft_value shrank to nothing still marks a creature's or a place's spot)
	local function glow_keep(rel, x, z)
		local best = math.huge
		for _, k in ipairs(rel.keep) do
			local d = zone_dist(k, x, z)
			if k.r and k.r < 1 then d = d - (1 - k.r) end
			if d < best then best = d end
		end
		return best
	end
	-- whether no way, stairwell, connector or bridge (their prims, `c`'s index) lies within
	-- two nodes of a floor node at (x, y, z): a floor node stays off another way's end that
	-- opens into the cavern (a stairwell's landing beside it, GEN2 pick round)
	local AWAY = {seg = true, capsule = true, span = true, blob = true}
	local function away(c, x, y, z)
		if not c then return true end
		for _, k in ipairs(R.prims_in(c, {x = x - 2, y = y - 3, z = z - 2}, {x = x + 2, y = y + 3, z = z + 2})) do
			if AWAY[c.prims[k].t] then return false end
		end
		return true
	end
	local function dome_glow(sh, spec, out, c)
		local seed = sh.seed + 7001
		local function inside(x, z) return R.dome_column(sh, x, z) ~= nil end
		local function floor_y(x, z) return sh.y + R.dome_level(sh, x, z) end
		-- from (ox, oz) along (ux, uz): the last column inside the outline and the face
		-- neighbour outside it toward the ray
		local function rim(ox, oz, ux, uz)
			local lx, lz
			for step = 0, 2 * (sh.reach + 3) do
				local x, z = floor(ox + ux * step * 0.5 + 0.5), floor(oz + uz * step * 0.5 + 0.5)
				if inside(x, z) then
					lx, lz = x, z
				elseif lx then
					local sx, sz = ux >= 0 and 1 or -1, uz >= 0 and 1 or -1
					local first, second = {sx, 0}, {0, sz}
					if math.abs(uz) > math.abs(ux) then first, second = second, first end
					for _, dd in ipairs({first, second}) do
						if not inside(lx + dd[1], lz + dd[2]) then return lx, lz, lx + dd[1], lz + dd[2] end
					end
					return nil
				end
			end
		end
		-- a wall node beside the column (lx, lz) at row t over its floor, where that row of
		-- the column is the cavern's air (its lean, no stalagmite, below any stalactite)
		local function wall(ox, oz, ux, uz, t)
			local lx, lz, wx, wz = rim(ox, oz, ux, uz)
			if not lx or mite_column(sh, lx, lz) then return end
			local yy = floor_y(lx, lz) + t
			if t > 5 and tite_column(lx, lz) then return end
			if R.dome_open(sh, lx, yy, lz) then out[#out + 1] = {wx, yy, wz} end
		end
		local function dir(i, n, k)
			local a = 2 * math.pi * (i + hash(seed + k, i, 1)) / n
			return math.cos(a), math.sin(a)
		end
		for i = 0, (spec.wall or 0) - 1 do
			local ux, uz = dir(i, spec.wall, 0)
			local tmax = sh.tall and min(sh.wall - 1, 24) or min(sh.wall - 1, 5)
			wall(sh.x, sh.z, ux, uz, 1 + floor(hash(seed + 3, i, 2) * tmax))
		end
		for i = 0, (spec.ceil or 0) - 1 do
			local ux, uz = dir(i, spec.ceil, 11)
			local f = 0.75 * sqrt(hash(seed + 13, i, 3))
			local x, z = floor(sh.x + ux * f * sh.r + 0.5), floor(sh.z + uz * f * sh.r + 0.5)
			local rr, w, vault, d = R.dome_column(sh, x, z)
			if rr and not tite_column(x, z) then
				local vx, vz = 0, 0
				if d > 0 then vx, vz = (x - sh.x) / d * RING, (z - sh.z) / d * RING end
				local fy = floor_y(x, z)
				local top = column_top(sh, rr, w, vault, d, vx, vz, fy)
				if top >= fy + R.HEAD then out[#out + 1] = {x, top + 1, z} end
			end
		end
		-- (the floor's nodes, the user's word of 2026-12-01, Round 91 PLACES' fix round: up to
		-- `floor_max` of `floor` tries, each a full floor node (no stair: R.shape_for) with no
		-- stalagmite, `floor_keep` off its relief's zones (a way's mouth band, a ramp's
		-- connector, a creature's spot, a lake's shore), never beside another, and a player
		-- always able to step round it: N.way_round (layout.lua) over its eight neighbours, each
		-- a column of the cavern on its level, open two rows, no stalagmite, no box (a statue,
		-- a jetty) on it)
		local placed = {}
		for i = 0, (spec.floor or 0) - 1 do
			if #placed >= (spec.floor_max or math.huge) then break end
			local ux, uz = dir(i, spec.floor, 21)
			local f = 0.25 + 0.6 * hash(seed + 23, i, 4)
			local x, z = floor(sh.x + ux * f * sh.r + 0.5), floor(sh.z + uz * f * sh.r + 0.5)
			local ok = inside(x, z) and not mite_column(sh, x, z) and sh.relief ~= nil and
				glow_keep(sh.relief, x, z) >= (spec.floor_keep or GLOW_KEEP)
			for _, q in ipairs(placed) do
				if ok and math.abs(q[1] - x) <= 1 and math.abs(q[2] - z) <= 1 then ok = false end
			end
			local l = ok and R.dome_level(sh, x, z)
			local function lv(qx, qz) return inside(qx, qz) and R.dome_level(sh, qx, qz) or nil end
			if ok and R.shape_for(l, lv(x + 1, z), lv(x - 1, z), lv(x, z + 1), lv(x, z - 1)) then ok = false end
			local boxes
			if ok and c then
				boxes = {}
				local fy = sh.y + l
				for _, k in ipairs(R.prims_in(c, {x = x - 1, y = fy, z = z - 1}, {x = x + 1, y = fy + 1, z = z + 1})) do
					local q = c.prims[k]
					if q.t == "box" then boxes[#boxes + 1] = q end
				end
			end
			if ok then
				local w = {}
				for j, d in ipairs(R.RING8) do
					local qx, qz = x + d[1], z + d[2]
					-- (a stalagmite where one stands: a column of their grid without one is a
					-- walking cell like any; SHAPE: counted blocked, it let a glow pass whose
					-- two walking sides it parted, on layout 16838/4)
					local qd = sqrt((qx - sh.x) * (qx - sh.x) + (qz - sh.z) * (qz - sh.z))
					local good = lv(qx, qz) == l and not mite_height(sh, qx, qz, qd) and
						R.dome_open(sh, qx, sh.y + l, qz) and R.dome_open(sh, qx, sh.y + l + 1, qz)
					for _, q in ipairs(boxes or {}) do
						if good and qx >= q.x1 and qx <= q.x2 and qz >= q.z1 and qz <= q.z2 then good = false end
					end
					w[j] = good
				end
				ok = R.way_round(w)
			end
			if ok and away(c, x, sh.y + l - 1, z) then
				out[#out + 1] = {x, sh.y + l - 1, z, floor = true}
				placed[#placed + 1] = {x, z}
			end
		end
		-- beside each way out, `side` nodes off its line, at rows 2 and 3
		for m, u in ipairs(spec.mouths or {}) do
			local vx, vz = -u[2], u[1]
			for k = 1, spec.per or 1 do
				for _, sgn in ipairs(spec.sides or {1, -1}) do
					local w = spec.side * sgn
					wall(sh.x + vx * w, sh.z + vz * w, u[1], u[2], 1 + (k + m + (sgn > 0 and 1 or 0)) % 2 + 1)
				end
			end
		end
	end
	local function seg_glow(sh, spec, out)
		if not seg_geo[sh] then writers.seg(sh) end
		local geo = seg_geo[sh]
		local x_axis = sh.axis == "x"
		local every = spec.every
		local phase = sh.seed % every
		local function cell(t, c, y)
			if x_axis then out[#out + 1] = {t, y, c} else out[#out + 1] = {c, y, t} end
		end
		local function roof_top(t, c, beyond)
			return sh.s1 + geo.BASE[t] + R.HEAD - 1 +
				floor((geo.roof + 0.999) * noise(geo.seed + 3, t / 5, c / 5)) - beyond
		end
		for t = sh.trim_lo or sh.a1, sh.trim_hi or sh.a2 do
			if (t + phase) % every == 0 then
				geo.prepare(t)
				local line = geo.LN[t]
				if line then
					local pick = hash(geo.seed + 77, t, 5)
					if pick < 0.4 then
						local c = line + 1
						cell(t, c, roof_top(t, c, 0) + 1)
					else
						local c = pick < 0.7 and geo.LO[t] or geo.HI[t]
						local l = geo.level(t, c)
						if l then
							local beyond = 0
							if c < line - 1 then beyond = line - 1 - c
							elseif c > line + geo.width_hi then beyond = c - line - geo.width_hi end
							local feet, top = sh.s1 + l, roof_top(t, c, beyond)
							local y = min(feet + 1, top)
							if y >= feet then cell(t, c < line and c - 1 or c + 1, y) end
						end
					end
				end
			end
		end
	end
	-- The altar's long hall (Round 91 PLACES, HALL's review M2: its walls and vault glow
	-- like other caverns', never its floor, path, plateau or shelves): `wall` nodes in the rock
	-- beside its air, two thirds round the pool's wall (along a ray from the plateau's centre,
	-- the face neighbour outside the last column of its footprint, as dome_glow's rim) and a
	-- third along the corridor's sides (the first column outside it across the axis), at rows
	-- 1 to 5 over the rim's feet row (every wall's top lies higher: arena_geo); `ceil` nodes
	-- over a column's roof (a tooth's tip where one hangs).
	local function arena_glow(sh, spec, out)
		local seed = sh.seed + 7001
		local function inside(u, v) return R.arena_inside(sh, u, v) end
		local function xz(u, v) return sh.x + u * sh.ax - v * sh.az, sh.z + u * sh.az + v * sh.ax end
		local n = spec.wall or 0
		for i = 0, n - 1 do
			local t = 1 + floor(hash(seed + 3, i, 2) * 5)
			if i % 3 ~= 2 then
				local a = 2 * math.pi * (i + hash(seed, i, 1)) / n
				local cu, cv = math.cos(a), math.sin(a)
				local lu, lv
				-- (from the plateau's edge out, half a node a step)
				for step = 2 * sh.radius, 2 * (sh.pool_hi + 2) do
					local u, v = floor(cu * step * 0.5 + 0.5), floor(cv * step * 0.5 + 0.5)
					if inside(u, v) then
						lu, lv = u, v
					elseif lu then
						local su, sv = cu >= 0 and 1 or -1, cv >= 0 and 1 or -1
						local first, second = {su, 0}, {0, sv}
						if math.abs(cv) > math.abs(cu) then first, second = second, first end
						for _, dd in ipairs({first, second}) do
							if not inside(lu + dd[1], lv + dd[2]) then
								local x, z = xz(lu + dd[1], lv + dd[2])
								out[#out + 1] = {x, sh.y + t, z}
								break
							end
						end
						break
					end
				end
			else
				local u = sh.from + floor(hash(seed + 5, i, 3) * (sh.to - sh.from + 1))
				local sg = hash(seed + 7, i, 4) < 0.5 and -1 or 1
				local v = 0
				while inside(u, v) and v * sg < sh.pool_hi + 1 do v = v + sg end
				local x, z = xz(u, v)
				out[#out + 1] = {x, sh.y + t, z}
			end
		end
		-- the plateau's floor nodes (layout.lua N.HALL.FLOOR_GLOW: level cells of its
		-- terraces, so each floor node is the arena's full brimstone)
		for _, q in ipairs(spec.floor or {}) do
			local u, v = q[1], q[2]
			local d2 = u * u + v * v
			local l = d2 <= sh.crown * sh.crown and 2 or (d2 <= sh.middle * sh.middle and 1 or 0)
			local x, z = xz(u, v)
			out[#out + 1] = {x, sh.y - 1 + l, z, floor = true}
		end
		for i = 0, (spec.ceil or 0) - 1 do
			local a = 2 * math.pi * (i + hash(seed + 11, i, 5)) / max(1, spec.ceil)
			local f = 0.85 * sqrt(hash(seed + 13, i, 6))
			local u, v = floor(sh.pool * f * math.cos(a) + 0.5), floor(sh.pool * f * math.sin(a) + 0.5)
			if i % 3 == 2 then
				u = sh.from + floor(hash(seed + 17, i, 7) * (sh.to - sh.from + 1))
				v = floor((2 * hash(seed + 19, i, 8) - 1) * (sh.half - 1) + 0.5)
			end
			local t = R.arena_top(sh, u, v)
			if t > -math.huge then
				local x, z = xz(u, v)
				out[#out + 1] = {x, t + 1, z}
			end
		end
	end
	-- The glow's nodes of a host shape, once.
	-- (`c`: the compiled layout, whose index the floor nodes consult; R.compile's)
	function R.glow_cells(host, spec, c)
		local out = {}
		if host.t == "dome" then dome_glow(host, spec, out, c)
		elseif host.t == "arena" then arena_glow(host, spec, out)
		elseif host.t == "seg" then seg_glow(host, spec, out) end
		return out
	end
	-- a glow shape's nodes, once (its writer and R.light share them)
	local glow_cache = setmetatable({}, {__mode = "k"})
	local function cells_of(sh, shapes, c)
		local cells = glow_cache[sh]
		if not cells then
			cells = R.glow_cells(shapes[sh.of], sh.spec, c)
			glow_cache[sh] = cells
		end
		return cells
	end
	function writers.glow(sh, shapes, c)
		return function(put, w0, w1, brim_at)
			if not brim_at then return end
			for _, q in ipairs(cells_of(sh, shapes, c)) do
				local x, y, z = q[1], q[2], q[3]
				if x >= w0.x and x <= w1.x and y >= w0.y and y <= w1.y and z >= w0.z and z <= w1.z and
						brim_at(x, y, z) then
					put(x, y, z, "glow", 0)
				end
			end
		end
	end

	-- A bridge's span (layout.lua "span"): a rock arm from a gallery's platform (radius pr
	-- to pr + 2) out over its chasm to the rim, where the way's tunnel takes it on. The rim
	-- is where the chasm's outline (R.dome_open, the chasm's dome among `shapes`) no longer
	-- holds the deck's walking row on the span's line. Between the platform and the rim
	-- the deck sags toward the middle by stairs, one level per node from either end, down
	-- to SAG levels where the span is long enough. The deck is narrow: a core of
	-- three lanes always there, and at most one more lane on one side that comes and goes
	-- along the span; over the chasm the core wanders by one lane where the deck is level
	-- (two lanes of the core always continue, enough for the 2-wide body). Under the top
	-- 2 to 4 nodes of rock. Every cell's level is known, so the node under its feet takes
	-- its shape from its neighbours (shape_for).
	R.SAG = 2
	function writers.span(sh, shapes)
		local x_axis = sh.axis == "x"
		local sign = sh.a2 > sh.c0 and 1 or -1
		local dome
		for _, q in ipairs(shapes or {}) do
			if q.t == "dome" and q.owners and q.owners[1] == sh.owners[2] then dome = q end
		end
		-- past the platform's largest radius (pr + 2: writers.blob)
		local inner = sh.pr + 3
		-- the rim: the first node out from the platform whose walking row is not open
		local outer = inner - 1
		if dome then
			local d = inner
			while d <= sh.a2 - sh.a1 do
				local t = sh.c0 + sign * d
				local open = true
				for c = sh.line - 3, sh.line + 3 do
					local x, z = t, c
					if not x_axis then x, z = c, t end
					if not R.dome_open(dome, x, sh.y - 1 - R.SAG, z) or not R.dome_open(dome, x, sh.y, z) then
						open = false
					end
				end
				if not open then break end
				outer, d = d, d + 1
			end
		end
		local LV, LN, LO, HI = {}, {}, {}, {}
		local prev_w, since = 0, 99
		for d = 0, sh.a2 - sh.a1 do
			local t = sh.c0 + sign * d
			local l = 0
			if d >= inner and d <= outer then
				l = -min(R.SAG, min(d - inner, outer - d))
			end
			LV[t] = l
		end
		for d = 0, sh.a2 - sh.a1 do
			local t = sh.c0 + sign * d
			-- the wander: only over the chasm, away from both ends, where the deck is level
			-- from one node before to one after, by one lane from the last
			local w = prev_w
			if d >= inner + 2 and d <= outer - 2 and LV[t] == (LV[t - sign] or LV[t]) and
					LV[t] == (LV[t + sign] or LV[t]) then
				local target = floor(1.999 * noise(sh.seed + 4, d / 5, 0.5)) * 2 - 1
				if noise(sh.seed + 5, d / 7, 0.5) < 0.45 then target = 0 end
				if target > prev_w then w = prev_w + 1 elseif target < prev_w then w = prev_w - 1 end
			elseif d < inner + 2 or d > outer - 2 then
				w = 0
			end
			-- the wander changes by one lane at a time, never where the deck steps, and
			-- holds at least four nodes (the edge it leaves ends, it never leaves a hole)
			if w ~= prev_w and (LV[t] ~= (LV[t - sign] or LV[t]) or since < 4) and
					d >= inner + 2 and d <= outer - 2 then
				w = prev_w
			end
			if w ~= prev_w then since = 0 else since = since + 1 end
			prev_w = w
			local line = sh.line + w
			local lo, hi = line - 1, line + 1
			local a = noise(sh.seed + 1, d / 4, 1.5)
			local b = noise(sh.seed + 2, d / 4, 4.5)
			if a > 0.6 and a >= b then lo = lo - 1 elseif b > 0.6 then hi = hi + 1 end
			LN[t], LO[t], HI[t] = line, lo, hi
		end
		local function level(t, c)
			if t < sh.a1 or t > sh.a2 or c < LO[t] or c > HI[t] then return nil end
			return LV[t]
		end
		return function(put, w0, w1)
			for t = max(sh.a1, x_axis and w0.x or w0.z), min(sh.a2, x_axis and w1.x or w1.z) do
				local l = LV[t]
				for c = LO[t], HI[t] do
					local x, z = t, c
					if not x_axis then x, z = c, t end
					if (x_axis and z >= w0.z and z <= w1.z) or (not x_axis and x >= w0.x and x <= w1.x) then
						local thick = 2 + floor(2.99 * noise(sh.seed + 3, t / 3, c / 3))
						local top = sh.y - 1 + l
						local kind, p2
						if x_axis then
							kind, p2 = R.shape_for(l, level(t + 1, c), level(t - 1, c), level(t, c + 1), level(t, c - 1))
						else
							kind, p2 = R.shape_for(l, level(t, c + 1), level(t, c - 1), level(t + 1, c), level(t - 1, c))
						end
						for y = max(top - thick, w0.y), min(top, w1.y) do
							if y == top and kind then put(x, y, z, kind, p2) else put(x, y, z, "brimstone", 0) end
						end
					end
				end
			end
		end
	end

	-- A ragged rock disc (a bridge's platform): radius r to r + 2 by direction.
	function writers.blob(sh)
		return function(put, w0, w1)
			local reach = sh.r + 2
			for z = max(sh.z - reach, w0.z), min(sh.z + reach, w1.z) do
				for x = max(sh.x - reach, w0.x), min(sh.x + reach, w1.x) do
					local dx, dz = x - sh.x, z - sh.z
					local d = sqrt(dx * dx + dz * dz)
					local ux, uz = 0, 0
					if d > 0 then ux, uz = dx / d * RING, dz / d * RING end
					if d <= sh.r + 2 * noise(sh.seed, ux + 3, uz + 3) then
						local thick = 2 + floor(2.99 * noise(sh.seed + 3, x / 3, z / 3))
						for y = max(sh.y - thick, w0.y), min(sh.y - 1, w1.y) do put(x, y, z, "brimstone", 0) end
					end
				end
			end
		end
	end

	local function inside_box(b, x, z)
		if not b then return false end
		if b.r then
			local dx, dz = x - b.x, z - b.z
			return dx * dx + dz * dz <= b.r * b.r
		end
		return x >= b.x1 and x <= b.x2 and z >= b.z1 and z <= b.z2
	end

	function writers.capsule(sh)
		local ax, az, bx, bz = sh.x1, sh.z1, sh.x2, sh.z2
		local vx, vz = bx - ax, bz - az
		local len2 = vx * vx + vz * vz
		local hw2 = sh.hw * sh.hw
		local kind = sh.kind
		return function(put, w0, w1)
			for z = max(floor(min(az, bz) - sh.hw), w0.z), min(floor(max(az, bz) + sh.hw + 1), w1.z) do
				for x = max(floor(min(ax, bx) - sh.hw), w0.x), min(floor(max(ax, bx) + sh.hw + 1), w1.x) do
					local u = len2 > 0 and ((x - ax) * vx + (z - az) * vz) / len2 or 0
					if u < 0 then u = 0 elseif u > 1 then u = 1 end
					local ex, ez = x - (ax + u * vx), z - (az + u * vz)
					if ex * ex + ez * ez <= hw2 and
							(not inside_box(sh.skip, x, z) or inside_box(sh.allow, x, z)) then
						local top = sh.y2 + floor(((sh.roof or 0) + 0.999) * noise(sh.seed or 0, x / 4, z / 4))
						for y = max(sh.y1, w0.y), min(top, w1.y) do put(x, y, z, kind, 0) end
					end
				end
			end
		end
	end

	-- Discs: the kind decides the rows (y1 is the lowest, y2 the highest row).
	--   air, brimstone   every row
	--   pool             lava at y1, air above (a channel's pool, sunk one node)
	--   lava_lake        lava at y1, air above (sunk two nodes)
	--   poison_lake      poison water y1 .. y2 - 1, air at y2 (sunk one node)
	function writers.disc(sh)
		local r2 = sh.r * sh.r
		local kind = sh.kind
		return function(put, w0, w1)
			for z = max(sh.z - sh.r, w0.z), min(sh.z + sh.r, w1.z) do
				local dz = z - sh.z
				for x = max(sh.x - sh.r, w0.x), min(sh.x + sh.r, w1.x) do
					local dx = x - sh.x
					local q = dx * dx + dz * dz
					local inside = q <= r2
					if inside and (sh.amp_in or 0) > 0 and q > 0 then
						-- a lake's shore varies by direction, only ever inward
						local d = sqrt(q)
						local rr = sh.r * (1 - sh.amp_in * noise(sh.seed, dx / d * RING + 9, dz / d * RING + 9))
						inside = d <= rr
					end
					if inside then
						for y = max(sh.y1, w0.y), min(sh.y2, w1.y) do
							local k = kind
							if kind == "pool" or kind == "lava_lake" then
								k = y == sh.y1 and "lava" or "air"
							elseif kind == "poison_lake" then
								k = y < sh.y2 and "water" or "air"
							end
							put(x, y, z, k, 0)
						end
					end
				end
			end
		end
	end

	-- The ways out of a lake or a pool (layout.lua "exit"; proofs.lua exits), one shape per
	-- liquid disc with one level map, so ways out that meet agree: a swimmer steps only
	-- onto a node of the liquid's top row `w`, and the bank's support lies `k` rows higher
	-- (1: poison water, a pool; 2: a lava lake). Per entry of `dirs` a four-connected walk
	-- along (ux, uz) from the disc's centre (or a start of its own) finds the shore as the
	-- liquid stands: the last liquid
	-- cell I before the first dry one (outside writers.disc's outline, or a lava lake's
	-- causeway, so an exit may lean on the causeway's side). k = 1: a shelf of rock in row
	-- w at I and at the liquid cells beside it across the walk's last step; k = 2: the
	-- shelf at the cell before I (and beside it, and at every liquid cell by I), and at I a
	-- step (rock in w, over it the support of row w + 1). Every cell one level over its exit neighbours gets the
	-- support shape_for gives it against them (a stair rising away from them), the bank's
	-- dry cells in row w + k: so a walker steps up shelf, step and bank by stairs. Nothing
	-- is written when a bank cell would lie on a channel's lanes (`strips`) or a cell on
	-- or by a lava lake's plateau.
	R.EXIT_COVER = 10
	function writers.exit(sh)
		local function inside(x, z)
			local dx, dz = x - sh.x, z - sh.z
			local q = dx * dx + dz * dz
			if q > sh.r * sh.r then return false end
			if (sh.amp_in or 0) > 0 and q > 0 then
				local d = sqrt(q)
				return d <= sh.r * (1 - sh.amp_in * noise(sh.seed, dx / d * RING + 9, dz / d * RING + 9))
			end
			return true
		end
		local cw = sh.causeway
		local function causeway(x, z)
			if not cw then return false end
			local vx, vz = cw.x2 - cw.x1, cw.z2 - cw.z1
			local u = ((x - cw.x1) * vx + (z - cw.z1) * vz) / (vx * vx + vz * vz)
			if u < 0 then u = 0 elseif u > 1 then u = 1 end
			local ex, ez = x - (cw.x1 + u * vx), z - (cw.z1 + u * vz)
			return ex * ex + ez * ez <= cw.hw * cw.hw
		end
		local function plateau(x, z, grow)
			if not sh.plateau then return false end
			local dx, dz = x - sh.x, z - sh.z
			local r = sh.plateau + (grow or 0)
			return dx * dx + dz * dz <= r * r
		end
		local function liquid(x, z)
			return inside(x, z) and not causeway(x, z) and not plateau(x, z)
		end
		local level, cells = {}, {}
		local function key(cx, cz) return cz * 65536 + cx end
		local function lower(l, cx, cz)
			local m = level[key(cx, cz)]
			if m and m == l - 1 then return m end
			return nil
		end
		local function on_strip(cx, cz)
			for _, st in ipairs(sh.strips or {}) do
				local along, lat = cx - st.at, cz - st.line
				if st.axis == "z" then along, lat = cz - st.at, cx - st.line end
				if along * st.sign >= 0 and lat >= -1 and lat <= 4 then return true end
			end
			return false
		end
		local D4 = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
		-- places a way out keeps off (the hall's waystone)
		local function kept(cx, cz)
			for _, q in ipairs(sh.keep or {}) do
				if (cx - q.x) * (cx - q.x) + (cz - q.z) * (cz - q.z) <= q.r * q.r then return true end
			end
			return false
		end
		-- each candidate way out: the walk from its start (the centre, or a point beside a
		-- causeway) through the centre's rock (a plateau, a causeway) into the liquid and on
		-- to its first dry cell; dropped when a bank cell of its would lie on a channel's
		-- lanes or a cell of it on or by a plateau
		local cands = {}
		for _, dv in ipairs(sh.dirs) do
			local ux, uz, ox, oz = dv[1], dv[2], dv[3] or sh.x, dv[4] or sh.z
			local path, last = {}, nil
			local x, z = ox, oz
			local sxn, szn = ux >= 0 and 1 or -1, uz >= 0 and 1 or -1
			for _ = 1, 64 do
				path[#path + 1] = {x, z}
				if liquid(x, z) then
					last = #path
				elseif last or not inside(x, z) then
					break
				end
				local da = math.abs((x + sxn - ox) * uz - (z - oz) * ux)
				local db = math.abs((x - ox) * uz - (z + szn - oz) * ux)
				if da <= db then x = x + sxn else z = z + szn end
			end
			local mine, mlevel = {}, {}
			local function add(cx, cz, l)
				if mlevel[key(cx, cz)] == nil then
					mlevel[key(cx, cz)] = l
					mine[#mine + 1] = {cx, cz, l}
				end
			end
			local function shelf_at(i, l)
				local a, b = path[i], path[i + 1]
				add(a[1], a[2], l)
				local px, pz = b[2] - a[2], b[1] - a[1]
				for _, sg in ipairs({1, -1}) do
					local cx, cz = a[1] + sg * px, a[2] + sg * pz
					if liquid(cx, cz) then add(cx, cz, l) end
				end
			end
			if last and last < #path then
				if sh.k == 1 then
					shelf_at(last, -1)
				elseif last >= 2 and liquid(path[last - 1][1], path[last - 1][2]) then
					local st = path[last]
					add(st[1], st[2], -1)
					shelf_at(last - 1, -2)
					-- the step is reached from every side the liquid lies on
					for _, d in ipairs(D4) do
						if liquid(st[1] + d[1], st[2] + d[2]) then add(st[1] + d[1], st[2] + d[2], -2) end
					end
				end
			end
			local ok = #mine > 0
			for _, cl in ipairs(mine) do
				if plateau(cl[1], cl[2], 1.5) or kept(cl[1], cl[2]) then ok = false end
				if cl[3] == -1 then
					for _, d in ipairs(D4) do
						local bx, bz = cl[1] + d[1], cl[2] + d[2]
						if not liquid(bx, bz) and (on_strip(bx, bz) or plateau(bx, bz, 1.5) or kept(bx, bz)) then
							ok = false
						end
					end
				end
			end
			if ok then cands[#cands + 1] = mine end
		end
		-- the cells to bring within reach: the liquid's, and the trenches' lanes near it
		-- (a swimmer moves between them)
		local swim, targets = {}, {}
		local reach = sh.r + 1
		for tz = floor(sh.z - reach), math.ceil(sh.z + reach) do
			for tx = floor(sh.x - reach), math.ceil(sh.x + reach) do
				if liquid(tx, tz) then
					swim[key(tx, tz)] = true
					targets[#targets + 1] = key(tx, tz)
				end
			end
		end
		for _, st in ipairs(sh.strips or {}) do
			for d = 0, sh.r + 4 do
				for lat = -1, 0 do
					local tx, tz = st.at + st.sign * d, st.line + lat
					if st.axis == "z" then tx, tz = st.line + lat, st.at + st.sign * d end
					if not inside(tx, tz) and not swim[key(tx, tz)] then
						swim[key(tx, tz)] = true
						targets[#targets + 1] = key(tx, tz)
					end
				end
			end
		end
		-- per candidate the cells a swimmer reaches it from within EXIT_COVER (orthogonal
		-- steps 1, diagonal 1.5 between open sides; its own stones in the way)
		local function reached(mine)
			local own = {}
			for _, cl in ipairs(mine) do own[key(cl[1], cl[2])] = cl[3] end
			local function open(k) return swim[k] and not own[k] end
			local dist, buckets = {}, {[0] = {}}
			for _, cl in ipairs(mine) do
				if cl[3] == -sh.k then
					for _, d in ipairs(D4) do
						local k = key(cl[1] + d[1], cl[2] + d[2])
						if open(k) and not dist[k] then dist[k] = 0; buckets[0][#buckets[0] + 1] = k end
					end
				end
			end
			local top = 2 * R.EXIT_COVER
			for d = 0, top do
				for _, k in ipairs(buckets[d] or {}) do
					if dist[k] == d then
						local cx, cz = k % 65536, floor(k / 65536)
						if cx >= 32768 then cx = cx - 65536; cz = cz + 1 end
						local function go(j, cost)
							if open(j) and d + cost <= top and (not dist[j] or dist[j] > d + cost) then
								dist[j] = d + cost
								buckets[d + cost] = buckets[d + cost] or {}
								buckets[d + cost][#buckets[d + cost] + 1] = j
							end
						end
						for _, dd in ipairs(D4) do go(key(cx + dd[1], cz + dd[2]), 2) end
						for _, dd in ipairs({{1, 1}, {1, -1}, {-1, 1}, {-1, -1}}) do
							if open(key(cx + dd[1], cz)) and open(key(cx, cz + dd[2])) then
								go(key(cx + dd[1], cz + dd[2]), 3)
							end
						end
					end
				end
			end
			return dist
		end
		local reach_of = {}
		for i, mine in ipairs(cands) do reach_of[i] = reached(mine) end
		-- the fewest ways out, greedily: each time the candidate that brings the most
		-- cells not yet within reach of a chosen one within it
		local covered, chosen = {}, {}
		while true do
			local best, gain = nil, 0
			for i in ipairs(cands) do
				if not chosen[i] then
					local n = 0
					for _, t in ipairs(targets) do
						if not covered[t] and reach_of[i][t] then n = n + 1 end
					end
					if n > gain then best, gain = i, n end
				end
			end
			if not best then break end
			chosen[best] = true
			for _, t in ipairs(targets) do
				if reach_of[best][t] then covered[t] = true end
			end
			for _, cl in ipairs(cands[best]) do
				if level[key(cl[1], cl[2])] == nil then
					level[key(cl[1], cl[2])] = cl[3]
					cells[#cells + 1] = cl
				end
			end
		end
		-- rock in row w under every exit cell; then every cell one level over an exit
		-- neighbour (a bank's dry cell, a step) the shape against the neighbours one level
		-- lower
		local out, banks = {}, {}
		for _, cl in ipairs(cells) do
			out[#out + 1] = {cl[1], sh.w, cl[2], "brimstone", 0}
			if cl[3] == -1 then
				for _, d in ipairs(D4) do
					local bx, bz = cl[1] + d[1], cl[2] + d[2]
					if not liquid(bx, bz) and level[key(bx, bz)] == nil and not banks[key(bx, bz)] then
						banks[key(bx, bz)] = true
						local kind, p2 = R.shape_for(0, lower(0, bx + 1, bz), lower(0, bx - 1, bz),
							lower(0, bx, bz + 1), lower(0, bx, bz - 1))
						out[#out + 1] = {bx, sh.w + sh.k, bz, kind or "brimstone", p2 or 0}
					end
				end
			end
		end
		for _, cl in ipairs(cells) do
			if cl[3] > -sh.k then
				local l = cl[3]
				local kind, p2 = R.shape_for(l, lower(l, cl[1] + 1, cl[2]), lower(l, cl[1] - 1, cl[2]),
					lower(l, cl[1], cl[2] + 1), lower(l, cl[1], cl[2] - 1))
				out[#out + 1] = {cl[1], sh.w + sh.k + l, cl[2], kind or "brimstone", p2 or 0}
			end
		end
		return function(put, w0, w1)
			for _, o in ipairs(out) do
				if o[1] >= w0.x and o[1] <= w1.x and o[2] >= w0.y and o[2] <= w1.y and
						o[3] >= w0.z and o[3] <= w1.z then
					put(o[1], o[2], o[3], o[4], o[5])
				end
			end
		end
	end

	-- The altar's long hall (layout.lua N.HALL and "arena", Round 91 HALL): per column of its
	-- footprint (in the hall's own u along its axis and v across it: the corridor from `from`
	-- to `to` and the pool round P, their outlines natural since SHAPE, arena_geo) one of its
	-- own floor cells (the plateau, the path, a shelf, the landing: `cells`, u, v and level
	-- triples) gets rock from ARENA_LOW under y up to its support, the node under its feet
	-- shaped by shape_for against its neighbours' levels (every rise a stair, a shelf in
	-- the lava's row), and air above; every other column is the lake: rock up to the lava's
	-- row (y - 3), lava in it, air above. The air reaches the column's top (arena_geo: the
	-- walls, the vault, its ledges and teeth; never under the column's top row, which LAVA's
	-- height scan starts from); a column's air is one run from its floor up (no ledge). Nothing
	-- outside the footprint is written.
	R.ARENA_LOW = 7
	-- The hall's shape (Round 91 SHAPE, the user's ruling of 2026-12-01: walls and vault like
	-- the caverns'; layout.lua N.HALL.ROUGH says the numbers), once per shape: per column
	-- (u, v) its top row over y, false outside the footprint. The pool's outline at the lava's
	-- surface varies by direction as a cavern's (R.dome_column's two noises on a circle round
	-- P), the corridor's walls each by noise along it; the roof falls from the vault's crown to
	-- the wall's top at the outline (the walls steep, the vault high over the plateau), with a
	-- bump by position and ledges of a step noise; the union of both where they meet. Over the
	-- hall's own cells and the column (and the column's rows) the roof is never under the
	-- design's (POOL_TOP, POOL_WALL, CORRIDOR_TOP + 1: today's, whatever its noise); teeth hang
	-- only over the lava, tooth_keep from those cells, never under tooth_low. `protected`:
	-- the columns whose roof the design's holds, `clamped` how many the rule had to raise.
	local arena_geos = setmetatable({}, {__mode = "k"})
	local function arena_geo(sh)
		local G = arena_geos[sh]
		if G then return G end
		local rg, seed = sh.rough, sh.seed
		local u0, u1, w = sh.from, sh.pool_hi, sh.pool_hi
		local sx = u1 - u0 + 1
		local function idx(u, v) return (v + w) * sx + (u - u0) + 1 end
		local top, prot = {}, {}
		for i = 1, #sh.cells, 3 do prot[idx(sh.cells[i], sh.cells[i + 1])] = true end
		for u = sh.column.u, sh.column.u + 2 do
			for v = -1, 1 do prot[idx(u, v)] = true end
		end
		local P2 = sh.pool * sh.pool
		-- the design's roof (today's at most) over (u, v), rows over y
		local function design(u, v)
			local t, d2 = -math.huge, u * u + v * v
			if d2 <= P2 then t = sh.pool_top - floor((sh.pool_top - sh.pool_wall) * d2 / P2 + 0.5) end
			if u >= sh.from and u <= sh.to and v >= -sh.half and v <= sh.half then
				local av = v < 0 and -v or v
				t = max(t, sh.corridor_top + 1 - floor(max(0, av - 6) / 2))
			end
			return t
		end
		local clamped = 0
		for v = -w, w do
			for u = u0, u1 do
				local t, cap = -math.huge, rg.cap_corridor
				local d = sqrt(u * u + v * v)
				local ux, uz = 0, 0
				if d > 0 then ux, uz = u / d * RING, v / d * RING end
				local n = 0.75 * (2 * noise(seed, ux + 20, uz + 20) - 1) +
					0.25 * (2 * noise(seed + 7, ux * 2 + 60, uz * 2 + 60) - 1)
				local rp = min(max(rg.pool + rg.pool_amp * n, rg.pool_lo), sh.pool_hi)
				-- (toward the landing, by a weight that grows over the tenth of the cosine
				-- before keep_cos: no step in the roof)
				local kw = d > 0 and min(max((u / d - rg.keep_cos + 0.1) / 0.1, 0), 1) or 0
				local inner = rg.inner + (rg.inner_keep - rg.inner) * kw
				rp = max(rp, rg.pool_lo + (rg.pool_keep - rg.pool_lo) * kw)
				if d <= rp then
					local pw = rg.pool_wall + rg.pool_wall_amp * noise(seed + 11, ux + 27, uz + 27)
					local pm = rg.pool_mid + rg.pool_mid_amp * noise(seed + 17, ux * 1.5 + 33, uz * 1.5 + 33)
					local pt = rg.pool_top + rg.pool_top_amp * noise(seed + 23, u / 9 + 40, v / 9 + 40)
					if d <= inner then
						local s = d / inner
						t = pt - (pt - pm) * s * s
					else
						t = pm - (pm - pw) * (d - inner) / (rp - inner)
					end
					cap = rg.cap_pool
				end
				if u >= sh.from and u <= sh.to then
					local side = v < 0 and 1 or 2
					local av = v < 0 and -v or v
					local hw = rg.half + rg.half_amp * (0.75 * (2 * noise(seed + 3 + side, u / 6, 3) - 1) +
						0.25 * (2 * noise(seed + 13 + side, u / 2.5, 7) - 1))
					-- (its least half rising toward the pool, Round 91.1: the plateau's far
					-- cells stay in sight from the beach past the corridor's end)
					local lo = rg.half_lo + max(0, u - (sh.to - rg.flare_from)) * rg.flare_slope
					hw = min(max(hw, lo), sh.half_hi)
					if av <= hw then
						local s = av / hw
						local cw = rg.cor_wall + rg.cor_wall_amp * noise(seed + 5 + side, u / 6, 1)
						local ct = rg.cor_top + rg.cor_top_amp * noise(seed + 9, u / 9, 0)
						t = max(t, ct - (ct - cw) * s * s)
					end
				end
				local i = idx(u, v)
				if t > -math.huge or prot[i] then
					t = t + rg.bump * noise(seed + 37, u / 5, v / 5) +
						rg.ledge * floor(1.999 * noise(seed + 41, u / 9 + 0.5, v / 9 + 0.5))
					local tt = min(floor(t + 0.5), cap)
					if prot[i] then
						local dt = design(u, v)
						if dt > tt then tt, clamped = dt, clamped + 1 end
					end
					top[i] = tt
				else
					top[i] = false
				end
			end
		end
		-- the teeth: on the grid, over the lava only, tooth_keep from every protected column
		local near = {}
		local k = rg.tooth_keep
		for i in pairs(prot) do
			local u, v = (i - 1) % sx + u0, floor((i - 1) / sx) - w
			for dv = -k, k do
				for du = -k, k do
					if u + du >= u0 and u + du <= u1 and v + dv >= -w and v + dv <= w then
						near[idx(u + du, v + dv)] = true
					end
				end
			end
		end
		local hang = {}
		local g = rg.tooth_grid
		for cv = floor(-w / g), floor(w / g) do
			for cu = floor(u0 / g), floor(u1 / g) do
				-- (one a grid cell at most, at a place of its own in it)
				local u = cu * g + floor(hash(seed + 93, cu, cv) * g)
				local v = cv * g + floor(hash(seed + 95, cu, cv) * g)
				local hk = hash(seed + 91, cu, cv)
				if u >= u0 and u <= u1 and v >= -w and v <= w and top[idx(u, v)] and not near[idx(u, v)] then
					if hk > rg.tooth_at then
						local len = rg.tooth_len + floor((hk - rg.tooth_at) / (1 - rg.tooth_at) * (rg.tooth_span + 1))
						for dv = -1, 1 do
							for du = -1, 1 do
								local q = idx(u + du, v + dv)
								local hl = len - 2 * ((du < 0 and -du or du) + (dv < 0 and -dv or dv))
								if u + du >= u0 and u + du <= u1 and v + dv >= -w and v + dv <= w and
										hl > 0 and top[q] and not near[q] and hl > (hang[q] or 0) then
									hang[q] = hl
								end
							end
						end
					end
				end
			end
		end
		local teeth = 0
		for q, hl in pairs(hang) do
			local t = top[q]
			local nt = max(t - hl, rg.tooth_low - 1)
			if nt < t then top[q], teeth = nt, teeth + 1 end
		end
		G = {top = top, idx = idx, u0 = u0, u1 = u1, w = w, protected = prot, clamped = clamped,
			teeth = teeth, design = design}
		arena_geos[sh] = G
		return G
	end
	R.arena_geo = arena_geo
	-- The hall's roof over (u, v), the top air row's y; -inf outside its footprint.
	local function arena_top(sh, u, v)
		local G = arena_geo(sh)
		if u < G.u0 or u > G.u1 or v < -G.w or v > G.w then return -math.huge end
		local t = G.top[G.idx(u, v)]
		return t and sh.y + t or -math.huge
	end
	R.arena_top = arena_top
	-- Whether (u, v) lies in the hall's footprint (its lava or its own cells).
	function R.arena_inside(sh, u, v) return arena_top(sh, u, v) > -math.huge end
	-- The corridor's mouth into the beach (SHAPE): the beach's roof over its last `mouth.n`
	-- columns before the corridor (inside the corridor's width at `from`) rises toward the
	-- corridor's, `mouth.fall` rows lower a node back, so the beach opens into the hall instead
	-- of a low slot at its outline's edge: air from the beach's floor up, where the beach has
	-- its own air (one run; its floor and its walking cells as they are).
	function writers.arena(sh, shapes)
		local lv = {}
		local cells = sh.cells
		for i = 1, #cells, 3 do lv[cells[i + 1] * 4096 + cells[i]] = cells[i + 2] end
		local beach
		for _, q in ipairs(shapes or {}) do
			if q.t == "dome" and q.owners and sh.owners and q.owners[1] == sh.owners[1] then beach = q end
		end
		local ax, az = sh.ax, sh.az
		local function level_xz(x, z)
			local dx, dz = x - sh.x, z - sh.z
			return lv[(dz * ax - dx * az) * 4096 + dx * ax + dz * az]
		end
		local function top(u, v) return arena_top(sh, u, v) end
		-- (the altar's node in its cell on the rim, Round 91 PLACES: its front toward the beach)
		local al = sh.altar
		local alx, alz, alp2
		if al then
			alx, alz = sh.x + al.u * ax - al.v * az, sh.z + al.u * az + al.v * ax
			alp2 = ({["0,-1"] = 0, ["-1,0"] = 1, ["0,1"] = 2, ["1,0"] = 3})[nz(-ax) .. "," .. nz(-az)] or 0
		end
		return function(put, w0, w1)
			local y = sh.y
			for z = max(sh.z1, w0.z), min(sh.z2, w1.z) do
				for x = max(sh.x1, w0.x), min(sh.x2, w1.x) do
					local dx, dz = x - sh.x, z - sh.z
					local u, v = dx * ax + dz * az, dz * ax - dx * az
					local l = lv[v * 4096 + u]
					local t = top(u, v)
					if l or t > -math.huge then
						local y0 = max(y - R.ARENA_LOW, w0.y)
						if l then
							local kind, kp2 = R.shape_for(l, level_xz(x + 1, z), level_xz(x - 1, z),
								level_xz(x, z + 1), level_xz(x, z - 1))
							for yy = y0, min(y - 2 + l, w1.y) do put(x, yy, z, "brimstone", 0) end
							local s = y - 1 + l
							if s >= w0.y and s <= w1.y then put(x, s, z, kind or "brimstone", kp2 or 0) end
							for yy = max(y + l, w0.y), min(t, w1.y) do put(x, yy, z, "air", 0) end
						else
							for yy = y0, min(y - 4, w1.y) do put(x, yy, z, "brimstone", 0) end
							if y - 3 >= w0.y and y - 3 <= w1.y then put(x, y - 3, z, "lava", 0) end
							for yy = max(y - 2, w0.y), min(t, w1.y) do put(x, yy, z, "air", 0) end
						end
					elseif beach and sh.mouth and u >= sh.from - sh.mouth.n and u < sh.from then
						local ct = top(sh.from, v)
						if ct > -math.huge and R.dome_column(beach, x, z) then
							local nt = floor(ct - sh.mouth.fall * (sh.from - u) + 0.5)
							for yy = max(beach.y + R.dome_level(beach, x, z), w0.y), min(nt, w1.y) do
								put(x, yy, z, "air", 0)
							end
						end
					end
				end
			end
			if al and alx >= w0.x and alx <= w1.x and alz >= w0.z and alz <= w1.z and y >= w0.y and y <= w1.y then
				put(alx, y, alz, "altar", alp2)
			end
		end
	end

	-- A place of interest's nodes (layout.lua build_shapes "poi", Round 91 PLACES): its cells
	-- (x, y, z, kind, param2, five numbers each, every level known to the layout) and its
	-- fills (a row of cells from wall to wall, each on its cavern's floor there, only where
	-- the cavern's outline holds the column).
	function writers.poi(sh, shapes)
		local dome
		for _, q in ipairs(shapes or {}) do
			if q.t == "dome" and q.owners and q.owners[1] == sh.site then dome = q end
		end
		local fill
		local function fills()
			if fill then return fill end
			fill = {}
			for _, f in ipairs(sh.fills or {}) do
				for i = 1, #f.cells, 2 do
					local x, z = f.cells[i], f.cells[i + 1]
					if dome and R.dome_column(dome, x, z) then
						fill[#fill + 1] = {x, dome.y + R.dome_level(dome, x, z), z, f.kind, f.p2}
					end
				end
			end
			return fill
		end
		local cells = sh.cells
		return function(put, w0, w1)
			for i = 1, #cells, 5 do
				local x, y, z = cells[i], cells[i + 1], cells[i + 2]
				if x >= w0.x and x <= w1.x and y >= w0.y and y <= w1.y and z >= w0.z and z <= w1.z then
					put(x, y, z, cells[i + 3], cells[i + 4])
				end
			end
			for _, c in ipairs(fills()) do
				if c[1] >= w0.x and c[1] <= w1.x and c[2] >= w0.y and c[2] <= w1.y and c[3] >= w0.z and c[3] <= w1.z then
					put(c[1], c[2], c[3], c[4], c[5])
				end
			end
		end
	end

	-- A Bone Bridge (layout.lua build_shapes "bone", Round 91 PLACES): its gallery's deck (the
	-- top node of every column its spans and islet write, as their writers leave it) in bone
	-- where it is level, and beside every deck cell whose neighbour column (its eight: the outer
	-- corners too, SHAPE) lies open over the chasm (the chasm's outline at the deck's row,
	-- R.dome_open) a rail two rows high, a rib every fourth: nobody falls from the deck
	-- (proofs.lua places "bridge"). Every node a function of the layout.
	R.RIB_EVERY = 4
	-- THE RAIL'S PIECES (Round 91 WIRE, the art's handover tools/r91_art/HANDOVER.md, "Selecting
	-- the mesh and facedir"): a rail cell's mask is the rail or rib cells beside it in its own row
	-- (north +z 1, east +x 2, south -z 4, west -x 8); the table gives its piece and facedir, so
	-- each of the piece's arms points at a neighbour and every neighbour gets an arm (R.RAIL_ARMS:
	-- the arms of each piece by facedir). A corner is the outer turn where the column between
	-- its two arms (the cell's diagonal) is deck, else the inner. A rib column (every RIB_EVERY-th
	-- on the x + z diagonal) whose top row is a straight (mask 5 or 10) takes the blade on that
	-- row and the bowed rib on every straight row under it, turned to face away from the deck.
	R.RAIL_BITS = {{0, 1, 1}, {1, 0, 2}, {0, -1, 4}, {-1, 0, 8}}
	R.RAIL_TABLE = {[0] = {"rail_post", 0}, {"rail_end", 3}, {"rail_end", 0}, {"corner", 0}, {"rail_end", 1},
		{"rail", 1}, {"corner", 1}, {"rail_tee", 1}, {"rail_end", 2}, {"corner", 3}, {"rail", 0}, {"rail_tee", 0},
		{"corner", 2}, {"rail_tee", 3}, {"rail_tee", 2}, {"rail_cross", 0}}
	R.RIB_MASK = {[5] = true, [10] = true}
	-- the arms (the masks' bits) of each piece at facedir 0 .. 3 (the handover's second table)
	local ARMS_STRAIGHT = {[0] = 10, 5, 10, 5}
	local ARMS_CORNER = {[0] = 3, 6, 12, 9}
	R.RAIL_ARMS = {rail = ARMS_STRAIGHT, rib = ARMS_STRAIGHT, rib_tip = ARMS_STRAIGHT,
		rail_outer = ARMS_CORNER, rail_inner = ARMS_CORNER, rail_end = {[0] = 2, 4, 8, 1},
		rail_tee = {[0] = 11, 7, 14, 13}, rail_cross = {[0] = 15, 15, 15, 15}, rail_post = {[0] = 0, 0, 0, 0}}
	function R.rail_mask(has, x, y, z)
		local m = 0
		for _, b in ipairs(R.RAIL_BITS) do
			if has(x + b[1], y, z + b[2]) then m = m + b[3] end
		end
		return m
	end
	-- The piece (a kind of R.PLACE_KINDS) and facedir of the rail cell x, y, z: `has(x, y, z)`
	-- whether a rail cell stands there, `deck(x, z)` whether the column is the bridge's deck (its
	-- spans' and islet's footprint, steps included), `rib` nil or the rib's kind it may take.
	function R.rail_piece(has, deck, x, y, z, rib)
		local m = R.rail_mask(has, x, y, z)
		local t = R.RAIL_TABLE[m]
		local kind, p2 = t[1], t[2]
		if kind == "corner" then
			local dx, dz = 0, 0
			for _, b in ipairs(R.RAIL_BITS) do
				if m % (2 * b[3]) >= b[3] then dx, dz = dx + b[1], dz + b[2] end
			end
			kind = deck(x + dx, z + dz) and "rail_outer" or "rail_inner"
		elseif rib and R.RIB_MASK[m] then
			kind = rib
			-- the blade away from the deck: open is off the deck's footprint
			if m == 5 and deck(x + 1, z) and not deck(x - 1, z) then p2 = 3 end
			if m == 10 and deck(x, z + 1) and not deck(x, z - 1) then p2 = 2 end
		end
		return kind, p2
	end
	function writers.bone(sh, shapes, c)
		local out
		local function compute()
			out = {}
			local chasm
			for _, q in ipairs(shapes) do
				if q.t == "dome" and q.owners and q.owners[1] == sh.chasm then chasm = q end
			end
			local tops, keys = {}, {}
			local w0 = {x = sh.x1, y = sh.y - 12, z = sh.z1}
			local w1 = {x = sh.x2, y = sh.y + 2, z = sh.z2}
			for i, q in ipairs(shapes) do
				if (q.t == "span" or q.t == "blob") and q.owners and q.owners[1] == sh.gallery and c.prims[i] then
					c.prims[i].write(function(x, y, z, kind, p2)
						if kind ~= "air" then
							local k = z * 65536 + x
							local t = tops[k]
							if not t then keys[#keys + 1] = k end
							if not t or y > t[2] then tops[k] = {x, y, z, kind, p2} end
						end
					end, w0, w1)
				end
			end
			table.sort(keys)
			local rails, rkeys = {}, {}
			for _, k in ipairs(keys) do
				local t = tops[k]
				local x, y, z = t[1], t[2], t[3]
				if t[4] == "brimstone" then out[#out + 1] = {x, y, z, "bone", 0} end
				-- (its eight neighbours: a deck's outer corner keeps its rail, the user's finding
				-- 5 of 2026-12-01; the rail's connected node box joins it to both sides)
				for _, d in ipairs(R.RING8) do
					local nx, nz = x + d[1], z + d[2]
					local nk = nz * 65536 + nx
					if not tops[nk] and chasm and R.dome_open(chasm, nx, y, nz) then
						local q = rails[nk]
						if not q then
							q = {nx, y + 1, nz, y + 1}
							rails[nk] = q
							rkeys[#rkeys + 1] = nk
						end
						q[2], q[4] = min(q[2], y + 1), max(q[4], y + 1)
					end
				end
			end
			table.sort(rkeys)
			-- each rail cell's piece and facing from the rail cells beside it in its row
			-- (R.rail_piece; Round 91 WIRE), every row of a column on its own (a sag's extra rows)
			local cells = {}
			for _, k in ipairs(rkeys) do
				local q = rails[k]
				for yy = q[2], q[4] + 1 do cells[q[1] .. "," .. yy .. "," .. q[3]] = true end
			end
			local function has(x, y, z) return cells[x .. "," .. y .. "," .. z] == true end
			local function deck(x, z) return tops[z * 65536 + x] ~= nil end
			for _, k in ipairs(rkeys) do
				local q = rails[k]
				local x, z, top = q[1], q[3], q[4] + 1
				local rib = (x + z) % R.RIB_EVERY == 0 and R.RIB_MASK[R.rail_mask(has, x, top, z)]
				for yy = q[2], top do
					local kind, p2 = R.rail_piece(has, deck, x, yy, z, rib and (yy == top and "rib_tip" or "rib"))
					out[#out + 1] = {x, yy, z, kind, p2}
				end
			end
		end
		return function(put, w0, w1)
			if not out then compute() end
			for _, o in ipairs(out) do
				if o[1] >= w0.x and o[1] <= w1.x and o[2] >= w0.y and o[2] <= w1.y and o[3] >= w0.z and o[3] <= w1.z then
					put(o[1], o[2], o[3], o[4], o[5])
				end
			end
		end
	end

	function writers.box(sh)
		local kind = sh.kind
		return function(put, w0, w1)
			for z = max(sh.z1, w0.z), min(sh.z2, w1.z) do
				for y = max(sh.y1, w0.y), min(sh.y2, w1.y) do
					for x = max(sh.x1, w0.x), min(sh.x2, w1.x) do put(x, y, z, kind, 0) end
				end
			end
		end
	end

	-- ---- compile --------------------------------------------------------------------------
	local function chunk_of(v) return floor((v + 32) / R.CHUNK) end

	function R.compile(layout, box_of)
		local c = {layout = layout, prims = {}, index = {}}
		for i, sh in ipairs(layout.shapes) do
			local b = box_of(sh)
			c.prims[i] = {t = sh.t, x1 = b.x1, x2 = b.x2, y1 = b.y1, y2 = b.y2, z1 = b.z1, z2 = b.z2,
				write = writers[sh.t](sh, layout.shapes, c), shape = sh}
		end
		-- the shapes by map chunk (a list of prim indices in write order)
		local index = c.index
		for i, q in ipairs(c.prims) do
			for cz = chunk_of(q.z1), chunk_of(q.z2) do
				for cy = chunk_of(q.y1), chunk_of(q.y2) do
					for cx = chunk_of(q.x1), chunk_of(q.x2) do
						local k = (cz * 1024 + cy) * 1024 + cx
						local list = index[k]
						if not list then list = {}; index[k] = list end
						list[#list + 1] = i
					end
				end
			end
		end
		return c
	end

	local function meets(q, w0, w1)
		return q.x1 <= w1.x and q.x2 >= w0.x and q.y1 <= w1.y and q.y2 >= w0.y and
			q.z1 <= w1.z and q.z2 >= w0.z
	end

	-- The indices of the prims that meet w0..w1, in write order.
	function R.prims_in(c, w0, w1)
		local seen, out = {}, {}
		for cz = chunk_of(w0.z), chunk_of(w1.z) do
			for cy = chunk_of(w0.y), chunk_of(w1.y) do
				for cx = chunk_of(w0.x), chunk_of(w1.x) do
					local list = c.index[(cz * 1024 + cy) * 1024 + cx]
					if list then
						for _, i in ipairs(list) do
							if not seen[i] and meets(c.prims[i], w0, w1) then
								seen[i] = true
								out[#out + 1] = i
							end
						end
					end
				end
			end
		end
		table.sort(out)
		return out
	end

	function R.touched(c, w0, w1)
		return #R.prims_in(c, w0, w1) > 0
	end

	-- The band's light, exactly: every light source below the border is the layout's own
	-- lava and its glowing rock (the border chunk is solid rock between it and the world
	-- above), so a node's light is a function of the layout alone, the engine's rule
	-- (src/mapgen/mapgen.cpp spreadLight): `level` at a lava node, one less per step
	-- through light-passing nodes. The glowing rock (GEN2) is the second source, `glow`
	-- (its light_source; 0 or nil: none): it passes no light itself, its neighbours that do
	-- get glow - 1 and so on, as the engine spreads an opaque source's light at runtime
	-- (src/voxelalgorithms.cpp: "an opaque node still can emit light"; its own param1 is
	-- no light and stays 0). Written as day | night << 4 into `light` (over emin..emax)
	-- for every node of wmin..wmax; every source within its reach of the window is
	-- rasterized and spread, so the result is the same whichever chunk asks (no seam, no
	-- light left over from the engine's own pass). Returns the number of lit nodes.
	-- `known` (optional, mapgen.lua): {data, class} the nodes the caller has just written
	-- over emin..emax (content ids, `class` maps each to L_IDS; any other id is a node that
	-- stays, standing where the layout has air): those are read instead of rasterized
	-- again, only the region's rim outside emin..emax is (the same light, GEN2: the glow
	-- makes nearly every chunk's region the whole area).
	local PASSES = {air = true, lava = true, stair = true, slab = true, outer = true, water = true}
	local L_IDS = {rock = 1, brimstone = 2, air = 3, lava = 4, stair = 5, water = 6, slab = 7, outer = 8,
		glow = 9}
	-- (the places' nodes: a full node passes no light, a slab does, every other passes it like
	-- air: Round 91 PLACES)
	for kind, k in pairs(R.PLACE_KINDS) do
		L_IDS[kind] = (k.walk == "brimstone" or k.walk == "plinth") and 2 or 3
	end
	R.L_IDS = L_IDS
	local L_PASS = {[3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true}
	local lbuf, lval, lqueue = {}, {}, {}
	local function lava_shape(sh)
		return (sh.t == "seg" and sh.trench) or (sh.t == "disc" and (sh.kind == "pool" or
			sh.kind == "lava_lake")) or sh.t == "arena"
	end
	local tbuf = {}
	-- lbuf over r0..r1 from the known nodes inside emin..emax and the rasterizer outside
	local function region_nodes(c, r0, r1, emin, emax, known, out)
		local lbuf = out or lbuf
		local sx, sxy = r1.x - r0.x + 1, (r1.x - r0.x + 1) * (r1.y - r0.y + 1)
		local i0 = {x = max(r0.x, emin.x), y = max(r0.y, emin.y), z = max(r0.z, emin.z)}
		local i1 = {x = min(r1.x, emax.x), y = min(r1.y, emax.y), z = min(r1.z, emax.z)}
		if not known or i0.x > i1.x or i0.y > i1.y or i0.z > i1.z then
			R.write(c, L_IDS, r0, r1, lbuf, nil, r0, r1)
			return
		end
		local data, class = known.data, known.class
		local ys, zs = emax.x - emin.x + 1, (emax.x - emin.x + 1) * (emax.y - emin.y + 1)
		for z = i0.z, i1.z do
			for y = i0.y, i1.y do
				local j = (z - r0.z) * sxy + (y - r0.y) * sx + (i0.x - r0.x) + 1
				local i = (z - emin.z) * zs + (y - emin.y) * ys + (i0.x - emin.x) + 1
				for _ = i0.x, i1.x do
					lbuf[j] = class[data[i]] or 3
					i, j = i + 1, j + 1
				end
			end
		end
		-- the rim: the region less the known box, as up to six slabs
		local slabs = {
			{r0.x, r0.y, r0.z, r1.x, r1.y, i0.z - 1}, {r0.x, r0.y, i1.z + 1, r1.x, r1.y, r1.z},
			{r0.x, r0.y, i0.z, r1.x, i0.y - 1, i1.z}, {r0.x, i1.y + 1, i0.z, r1.x, r1.y, i1.z},
			{r0.x, i0.y, i0.z, i0.x - 1, i1.y, i1.z}, {i1.x + 1, i0.y, i0.z, r1.x, i1.y, i1.z}}
		for _, b in ipairs(slabs) do
			if b[1] <= b[4] and b[2] <= b[5] and b[3] <= b[6] then
				local s0, s1 = {x = b[1], y = b[2], z = b[3]}, {x = b[4], y = b[5], z = b[6]}
				R.write(c, L_IDS, s0, s1, tbuf, nil, s0, s1)
				local tx, txy = b[4] - b[1] + 1, (b[4] - b[1] + 1) * (b[5] - b[2] + 1)
				for z = b[3], b[6] do
					for y = b[2], b[5] do
						local j = (z - r0.z) * sxy + (y - r0.y) * sx + (b[1] - r0.x) + 1
						local i = (z - b[3]) * txy + (y - b[2]) * tx + 1
						for _ = b[1], b[4] do
							lbuf[j] = tbuf[i]
							i, j = i + 1, j + 1
						end
					end
				end
			end
		end
	end
	-- the glowing rock's light (GEN2): the nodes of the window grown by the glow's reach,
	-- read once (`known` inside emin..emax, the rest rasterized: no path of that length
	-- from a source to the window leaves it), then per glowing node within its reach of the
	-- window a spread in the box of its reach round it, cut to that region (a path of its
	-- length stays inside); the window takes the larger value (one source's spread and
	-- another's agree with a common spread: each node's light is the largest of level less
	-- path length)
	local gbig, gval, gq = {}, {}, {}
	-- (and the places' light sources, Round 91 PLACES: a shape's `lights` {x, y, z, kind}, of
	-- the level `levels[kind]`; such a node passes light, so it takes its own level too, as
	-- the engine keeps a light-passing source's)
	local function glow_light(c, glow, emin, emax, light, wmin, wmax, known, levels)
		local top = glow
		for _, lv in pairs(levels or {}) do if lv > top then top = lv end end
		if top <= 1 then return 0 end
		local gr = top - 1
		local ys, zs = emax.x - emin.x + 1, (emax.x - emin.x + 1) * (emax.y - emin.y + 1)
		local h0 = {x = wmin.x - gr, y = wmin.y - gr, z = wmin.z - gr}
		local h1 = {x = wmax.x + gr, y = min(wmax.y + gr, R.BORDER_TOP), z = wmax.z + gr}
		local shapes = c.layout.shapes
		local lit, read = 0, false
		local hx, hxy = h1.x - h0.x + 1, (h1.x - h0.x + 1) * (h1.y - h0.y + 1)
		local function inside_h(x, y, z)
			return x >= h0.x and x <= h1.x and y >= h0.y and y <= h1.y and z >= h0.z and z <= h1.z
		end
		local function spread(x, y, z, lvl, self)
			local r0 = lvl - 1
			local b0 = {x = max(x - r0, h0.x), y = max(y - r0, h0.y), z = max(z - r0, h0.z)}
			local b1 = {x = min(x + r0, h1.x), y = min(y + r0, h1.y), z = min(z + r0, h1.z)}
			local bx, by = b1.x - b0.x + 1, b1.y - b0.y + 1
			local bz = b1.z - b0.z + 1
			local bxy = bx * by
			for i = 1, bxy * bz do gval[i] = 0 end
			-- the box's index of a node, and its region's
			local function big(i)
				local m = i - 1
				return (b0.z + floor(m / bxy) - h0.z) * hxy +
					(b0.y + floor(m / bx) % by - h0.y) * hx + (b0.x + m % bx - h0.x) + 1
			end
			local centre = (z - b0.z) * bxy + (y - b0.y) * bx + (x - b0.x) + 1
			gval[centre] = lvl
			local head, tail = 1, 1
			gq[1] = centre
			while head <= tail do
				local i = gq[head]; head = head + 1
				local v = gval[i] - 1
				if v > 0 then
					local m = i - 1
					local px, py, pz = m % bx, floor(m / bx) % by, floor(m / bxy)
					local g = big(i)
					if px > 0 and gval[i - 1] < v and L_PASS[gbig[g - 1]] then gval[i - 1] = v; tail = tail + 1; gq[tail] = i - 1 end
					if px < bx - 1 and gval[i + 1] < v and L_PASS[gbig[g + 1]] then gval[i + 1] = v; tail = tail + 1; gq[tail] = i + 1 end
					if py > 0 and gval[i - bx] < v and L_PASS[gbig[g - hx]] then gval[i - bx] = v; tail = tail + 1; gq[tail] = i - bx end
					if py < by - 1 and gval[i + bx] < v and L_PASS[gbig[g + hx]] then gval[i + bx] = v; tail = tail + 1; gq[tail] = i + bx end
					if pz > 0 and gval[i - bxy] < v and L_PASS[gbig[g - hxy]] then gval[i - bxy] = v; tail = tail + 1; gq[tail] = i - bxy end
					if pz < bz - 1 and gval[i + bxy] < v and L_PASS[gbig[g + hxy]] then gval[i + bxy] = v; tail = tail + 1; gq[tail] = i + bxy end
				end
			end
			for t = self and 1 or 2, tail do
				local i = gq[t]
				local m = i - 1
				local wx, wy, wz = b0.x + m % bx, b0.y + floor(m / bx) % by, b0.z + floor(m / bxy)
				if wx >= wmin.x and wx <= wmax.x and wy >= wmin.y and wy <= wmax.y and
						wz >= wmin.z and wz <= wmax.z then
					local li = (wz - emin.z) * zs + (wy - emin.y) * ys + (wx - emin.x) + 1
					local v = gval[i] * 17
					if light[li] < v then
						if light[li] == 0 then lit = lit + 1 end
						light[li] = v
					end
				end
			end
		end
		local function read_region()
			if not read then
				region_nodes(c, h0, h1, emin, emax, known, gbig)
				read = true
			end
		end
		for _, k in ipairs(R.prims_in(c, h0, h1)) do
			local q = c.prims[k]
			if q.t == "glow" and glow > 1 then
				for _, cl in ipairs(cells_of(q.shape, shapes, c)) do
					local x, y, z = cl[1], cl[2], cl[3]
					if inside_h(x, y, z) then
						read_region()
						if gbig[(z - h0.z) * hxy + (y - h0.y) * hx + (x - h0.x) + 1] == 9 then
							spread(x, y, z, glow, false)
						end
					end
				end
			end
			for _, L in ipairs(q.shape.lights or {}) do
				-- (a place's glowing floor node is the glowing rock: of the glow's level, passing
				-- no light itself; any other a place's light source of its node's level)
				local is_glow = L.kind == "glow"
				local lv = is_glow and glow or (levels and levels[L.kind])
				if lv and lv > 1 and inside_h(L.x, L.y, L.z) then
					read_region()
					if not is_glow or gbig[(L.z - h0.z) * hxy + (L.y - h0.y) * hx + (L.x - h0.x) + 1] == 9 then
						spread(L.x, L.y, L.z, lv, not is_glow)
					end
				end
			end
		end
		return lit
	end
	function R.light(c, level, emin, emax, light, wmin, wmax, glow, known, levels)
		glow = glow or 0
		local ys = emax.x - emin.x + 1
		local zs = ys * (emax.y - emin.y + 1)
		for z = wmin.z, wmax.z do
			for y = wmin.y, wmax.y do
				local i = (z - emin.z) * zs + (y - emin.y) * ys + (wmin.x - emin.x) + 1
				for _ = wmin.x, wmax.x do light[i] = 0; i = i + 1 end
			end
		end
		local lit = 0
		local reach = level - 1
		local g0 = {x = wmin.x - reach, y = wmin.y - reach, z = wmin.z - reach}
		local g1 = {x = wmax.x + reach, y = wmax.y + reach, z = wmax.z + reach}
		-- the lava's region: the window grown by the light's reach, cut to the lava's boxes
		-- grown
		local b0 = {x = math.huge, y = math.huge, z = math.huge}
		local b1 = {x = -math.huge, y = -math.huge, z = -math.huge}
		for _, k in ipairs(R.prims_in(c, g0, g1)) do
			local q = c.prims[k]
			if lava_shape(q.shape) then
				b0.x, b0.y, b0.z = min(b0.x, q.x1 - reach), min(b0.y, q.y1 - reach), min(b0.z, q.z1 - reach)
				b1.x, b1.y, b1.z = max(b1.x, q.x2 + reach), max(b1.y, q.y2 + reach), max(b1.z, q.z2 + reach)
			end
		end
		local r0 = {x = max(g0.x, b0.x), y = max(g0.y, b0.y), z = max(g0.z, b0.z)}
		local r1 = {x = min(g1.x, b1.x), y = min(g1.y, b1.y, R.BORDER_TOP), z = min(g1.z, b1.z)}
		if r0.x <= r1.x and r0.y <= r1.y and r0.z <= r1.z then
			local sx, sy = r1.x - r0.x + 1, r1.y - r0.y + 1
			local n = sx * sy * (r1.z - r0.z + 1)
			region_nodes(c, r0, r1, emin, emax, known)
			local tail = 0
			for i = 1, n do
				if lbuf[i] == 4 then
					lval[i] = level
					tail = tail + 1; lqueue[tail] = i
				else
					lval[i] = 0
				end
			end
			local head, sxy = 1, sx * sy
			while head <= tail do
				local i = lqueue[head]; head = head + 1
				local v = lval[i] - 1
				if v > 0 then
					local k = i - 1
					local x, y, z = k % sx, floor(k / sx) % sy, floor(k / sxy)
					if x > 0 and L_PASS[lbuf[i - 1]] and lval[i - 1] < v then lval[i - 1] = v; tail = tail + 1; lqueue[tail] = i - 1 end
					if x < sx - 1 and L_PASS[lbuf[i + 1]] and lval[i + 1] < v then lval[i + 1] = v; tail = tail + 1; lqueue[tail] = i + 1 end
					if y > 0 and L_PASS[lbuf[i - sx]] and lval[i - sx] < v then lval[i - sx] = v; tail = tail + 1; lqueue[tail] = i - sx end
					if y < sy - 1 and L_PASS[lbuf[i + sx]] and lval[i + sx] < v then lval[i + sx] = v; tail = tail + 1; lqueue[tail] = i + sx end
					if z > 0 and L_PASS[lbuf[i - sxy]] and lval[i - sxy] < v then lval[i - sxy] = v; tail = tail + 1; lqueue[tail] = i - sxy end
					if i + sxy <= n and L_PASS[lbuf[i + sxy]] and lval[i + sxy] < v then lval[i + sxy] = v; tail = tail + 1; lqueue[tail] = i + sxy end
				end
			end
			for z = max(wmin.z, r0.z), min(wmax.z, r1.z) do
				for y = max(wmin.y, r0.y), min(wmax.y, r1.y) do
					for x = max(wmin.x, r0.x), min(wmax.x, r1.x) do
						local v = lval[(z - r0.z) * sxy + (y - r0.y) * sx + (x - r0.x) + 1]
						if v > 0 then
							light[(z - emin.z) * zs + (y - emin.y) * ys + (x - emin.x) + 1] = v * 17
							lit = lit + 1
						end
					end
				end
			end
		end
		if glow > 1 or levels then lit = lit + glow_light(c, glow, emin, emax, light, wmin, wmax, known, levels) end
		return lit
	end
	R.PASSES = PASSES

	-- Write every node of wmin..wmax (clipped to the area and to y <= the border's top)
	-- into flat arrays over emin..emax (VoxelArea order: x fastest, then y, then z).
	-- Returns the number of nodes written.
	function R.write(c, ids, emin, emax, data, param2, wmin, wmax)
		local w0 = {x = max(wmin.x, emin.x), y = max(wmin.y, emin.y), z = max(wmin.z, emin.z)}
		local w1 = {x = min(wmax.x, emax.x), y = min(wmax.y, emax.y, R.BORDER_TOP),
			z = min(wmax.z, emax.z)}
		if w0.x > w1.x or w0.y > w1.y or w0.z > w1.z then return 0 end
		local ys = emax.x - emin.x + 1
		local zs = ys * (emax.y - emin.y + 1)
		local ex, ey, ez = emin.x, emin.y, emin.z
		local rock, brim = ids.rock, ids.brimstone
		for z = w0.z, w1.z do
			for y = w0.y, w1.y do
				local id = y >= R.BORDER_BOTTOM and rock or brim
				local i = (z - ez) * zs + (y - ey) * ys + (w0.x - ex) + 1
				if param2 then
					for _ = w0.x, w1.x do
						data[i] = id
						param2[i] = 0
						i = i + 1
					end
				else
					for _ = w0.x, w1.x do
						data[i] = id
						i = i + 1
					end
				end
			end
		end
		local function put(x, y, z, kind, p2)
			local i = (z - ez) * zs + (y - ey) * ys + (x - ex) + 1
			data[i] = ids[kind]
			if param2 then param2[i] = p2 end
		end
		-- (the glow's writer asks whether a node is still the base's brimstone)
		local function brim_at(x, y, z)
			return data[(z - ez) * zs + (y - ey) * ys + (x - ex) + 1] == brim
		end
		local prims = c.prims
		for _, k in ipairs(R.prims_in(c, w0, w1)) do prims[k].write(put, w0, w1, brim_at) end
		return (w1.x - w0.x + 1) * (w1.y - w0.y + 1) * (w1.z - w0.z + 1)
	end

	-- What stands in the band at runtime and the generator must leave where it is: the
	-- names of the registered nodes in group `torch` (a player's light, the only node a
	-- player places in the band) or `nether_keep` (any other node a player or a lane
	-- places at runtime in the band that a later neighbour chunk must not erase, ENTRY's
	-- portal among them). The layout never writes one of them, and each stands only in a
	-- cell the layout leaves open. Sorted, for the same list in both environments.
	function R.kept_names(registered)
		local out = {}
		for name, def in pairs(registered) do
			local g = def.groups or {}
			if (g.torch or 0) > 0 or (g.nether_keep or 0) > 0 then
				out[#out + 1] = name
			end
		end
		table.sort(out)
		return out
	end

	-- The cells of an area of `count` nodes whose content id is in the set `keep`: their
	-- indices into `out`; returns how many.
	function R.find_kept(data, count, keep, out)
		local n = 0
		for i = 1, count do
			if keep[data[i]] then
				n = n + 1
				out[n] = i
			end
		end
		return n
	end

	-- R.write over the whole area emin..emax, except that the n cells listed in `kept`
	-- (R.find_kept) keep their node and param2. A chunk's emerged area holds the shell
	-- blocks of its neighbours, some generated long before, and the engine writes the
	-- whole area back into them: without this a torch or ENTRY's portal standing there
	-- would come back as the layout's air. What the layout owns is written the same in any
	-- order of chunks, since a kept node stands only where the layout writes air.
	local save_id, save_p2 = {}, {}
	function R.write_keeping(c, ids, emin, emax, data, param2, kept, n)
		for k = 1, n do
			local i = kept[k]
			save_id[k], save_p2[k] = data[i], param2[i]
		end
		R.write(c, ids, emin, emax, data, param2, emin, emax)
		for k = 1, n do
			local i = kept[k]
			data[i], param2[i] = save_id[k], save_p2[k]
		end
	end

	return R
end
