-- The proofs of a generated Nether level (Round 90 lane GEN, round90-plan.md section 4
-- GEN), on the rasterizer's own nodes (raster.lua through walk.lua's regions), never on
-- the shapes. Pure Lua 5.1: the fixture runs them over many seeds and records
-- (tools/r90_gen/portable_test.lua), the main environment once per Nether record before
-- the layout may reach the world (grug_mapgen/nether.lua).
--
--   local P = dofile(dir .. "/proofs.lua")(R, Wk)
--   local report = P.run(layout, c, by)   -- {failures = {...}, counts = {...}}
--
-- What is proved (each failure names its place):
--   stairs   every one-node rise a walker takes on a way is a stair rising toward it;
--   body     the working body (2 wide, 3 high, step height one node over a stair) walks
--            every way from one cavern to the other;
--   bank     beside every lava channel a walker goes upstream, never farther than BANK
--            nodes from the lava, from each lake past every fork to the hall;
--   pack     no pack can be walked round inside its own cavern: the walking cells the
--            pack notices (within its notice radius and in sight over the relief) cut
--            the cavern so that no unnoticed part joins two of its targets (where a way's
--            tunnel meets the cavern, a drop's hole, a place of interest); not a poison
--            lake's guards on its shore (spot "shore": the user's ruling 8 put Wicklings
--            there instead of worms, and a shore never keeps the rule), nor a large statue
--            gallery's guard beside its worms (spot "guard", layout.lua gallery_guards);
--   calm     no pack, worm or mini-boss stands where it could notice or reach a player in
--            the arrival hall or its doorways (layout.calm: layout.lua N.calm_zone, N.CALM; the user's
--            ruling 4: creatures act into neighbouring caverns, the hall stays calm);
--   leash    every walking cell of a creature's cavern inside its place (layout.lua
--            build_placements: the whole cavern, or in a large one the disc round a worm)
--            lies inside its leash box;
--   lava     the lava runs from the hall down to Round 91's altar along channel ways, each
--            walked by the bank proof (a player who follows it down reaches the altar);
--   occupied every cavern but the arrival hall holds a creature (a pack, a worm, the
--            mini-boss) whose pos is a walking cell on the nodes, every creature's and
--            place of interest's pos is one, no pack, worm or mini-boss stands in the
--            hall, and every mini-boss's nest is level dry ground of 9 x 9 with four free
--            rows (run first; when it fails, nothing else runs);
--   poison   every cell of a poison lake lies within 12 nodes of a walking cell, and no
--            poison water can flow (its sides and floor are water or rock);
--   hall     the hall has at least three exits to distinct caverns in distinct
--            directions, each walked by the body;
--   floors   one walking cell per column of a floor (the walk grids' rule);
--   links    every ramp and descent has a walker's way (the links);
--   gas      no gas cloud's reach (a burst has no line of sight: the cube of half-size
--            ceil(r + GAS_REACH) its torch drop covers) holds air of a way or cavern
--            that is not its grotto's own.
return function(R, Wk)
	local P = {}
	local AIR, LAVA, STAIR, WATER = Wk.IDS.air, Wk.IDS.lava, Wk.IDS.stair, Wk.IDS.water
	local ROCK, BRIM, SLAB, OUTER = Wk.IDS.rock, Wk.IDS.brimstone, Wk.IDS.slab, Wk.IDS.outer
	P.BANK = 5
	P.POISON_REACH = 12
	local DIRS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
	local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt
	local supports = Wk.supports

	-- ---- the body (the prototype's model, PROTOJUNCTION walk.lua) ---------------------
	-- A body of `width` columns and `height` rows resting at (x, z, h) (its minimum
	-- corner) stands on the highest support under each column: h - 1, or h - 2 for one
	-- that hangs half over a step; at least one column rests at h - 1, none over lava.
	local function column_support(g, x, z, h)
		local below = g.node(x, h - 1, z)
		if supports(below) then return h - 1 end
		if below == AIR and supports(g.node(x, h - 2, z)) then return h - 2 end
		return nil
	end
	local function clear(g, x, z, y0, n)
		for y = y0, y0 + n - 1 do
			if g.node(x, y, z) ~= AIR then return false end
		end
		return true
	end
	local function body_state(g, x, z, h, width, height)
		local sup, rest = {}, false
		for dz = 0, width - 1 do
			for dx = 0, width - 1 do
				local cx, cz = x + dx, z + dz
				if not clear(g, cx, cz, h, height) then return nil end
				local s = column_support(g, cx, cz, h)
				if not s then return nil end
				if s == h - 1 then rest = true end
				sup[dz * width + dx + 1] = s
			end
		end
		if not rest then return nil end
		return sup
	end
	local function crossing_ok(g, x, z, sup, dx, dz, sup2, width)
		for k = 0, width - 1 do
			local ax, az, bx, bz
			if dx ~= 0 then
				local lead = dx > 0 and width - 1 or 0
				ax, az = x + lead, z + k
				bx, bz = ax + dx, az
			else
				local lead = dz > 0 and width - 1 or 0
				ax, az = x + k, z + lead
				bx, bz = ax, az + dz
			end
			local sa = sup[(az - z) * width + (ax - x) + 1]
			local sb = sup2[(bz - (z + dz)) * width + (bx - (x + dx)) + 1]
			if sa ~= sb then
				if sb == sa + 1 then
					if not Wk.step_ok(g, bx, sb, bz, dx, dz) then return false end
				elseif sa == sb + 1 then
					if not Wk.step_ok(g, ax, sa, az, -dx, -dz) then return false end
				else
					return false
				end
			end
		end
		return true
	end
	-- A body state near (x, y, z): its minimum corner within `reach`, or nil.
	local function body_near(g, x, y, z, width, height, reach)
		for d = 0, reach do
			for dz = -d, d do
				for dx = -d, d do
					if math.abs(dx) == d or math.abs(dz) == d then
						for dh = 0, 1 do
							for _, hh in ipairs({y + dh, y - dh}) do
								if body_state(g, x + dx, z + dz, hh, width, height) then
									return {x = x + dx, y = hh, z = z + dz}
								end
							end
						end
					end
				end
			end
		end
		return nil
	end
	function P.body_path(g, s, t, width, height)
		local function k3(x, y, z)
			return ((z - g.min.z) * g.sy + (y - g.min.y)) * g.sx + (x - g.min.x)
		end
		local start = body_state(g, s.x, s.z, s.y, width, height)
		if not start or not body_state(g, t.x, t.z, t.y, width, height) then return false end
		local sk, tk = k3(s.x, s.y, s.z), k3(t.x, t.y, t.z)
		local seen, sups = {[sk] = true}, {[sk] = start}
		local queue, head = {{s.x, s.y, s.z}}, 1
		while queue[head] do
			local q = queue[head]; head = head + 1
			local qk = k3(q[1], q[2], q[3])
			if qk == tk then return true, #queue end
			local sup = sups[qk]
			for _, d in ipairs(DIRS) do
				for dh = -1, 1 do
					local nx, nh, nz = q[1] + d[1], q[2] + dh, q[3] + d[2]
					if g.idx(nx, nh, nz) then
						local nk = k3(nx, nh, nz)
						if not seen[nk] then
							local sup2 = body_state(g, nx, nz, nh, width, height)
							if sup2 and crossing_ok(g, q[1], q[3], sup, d[1], d[2], sup2, width) then
								seen[nk], sups[nk] = true, sup2
								queue[#queue + 1] = {nx, nh, nz}
							end
						end
					end
				end
			end
			sups[qk] = nil
		end
		return false, #queue
	end

	-- ---- the hall's portal ---------------------------------------------------------------
	-- ENTRY's gate (grug_nether_portal rules.lua: M.cells, M.judge with the floor row fixed,
	-- M.FRONT) at layout.hall.portal {x, y, z, axis, side}: the foot cell (x, y, z) is the
	-- veil's bottom-centre in the feet row; the gate is 5 wide along `axis` (lateral
	-- -2 .. 2), 4 high (the feet row and 3 above), 1 deep, a frame round a 3 x 3 veil. Proved:
	-- every cell of the gate is air and inside the hall's box, the floor under its five
	-- columns is a full node (rock, no stair, slab or stalagmite), the PORTAL_FRONT cells
	-- straight before it and the two beside each of them are level floor with three rows
	-- of air over it, the arrival is the second of them, ENTRY's waystone spot is level free
	-- floor clear of all that, and with the gate and the stone standing (as rock) the body
	-- still walks from the arrival to every way out of the hall.
	P.PORTAL_FRONT = 2
	P.WAYSTONE_NEAR = 6
	function P.portal(layout, c, by, fail, counts, width, height)
		local pt, hb, a = layout.hall.portal, layout.hall.box, layout.hall.arrival
		if not pt then fail("portal: the hall has no portal spot"); return end
		local function at(d, l, h)
			if pt.axis == "x" then return pt.x + l, pt.y + h, pt.z + pt.side * d end
			return pt.x + pt.side * d, pt.y + h, pt.z + l
		end
		local hall = by[layout.hall.site]
		local sb = Wk.site_box(by, hall)
		local g = Wk.region(c, {x = sb.x1, y = sb.y1, z = sb.z1}, {x = sb.x2, y = sb.y2, z = sb.z2})
		local function full(x, y, z)
			local id = g.node(x, y, z)
			return id == ROCK or id == BRIM
		end
		local bad = 0
		for l = -2, 2 do
			local x, y, z = at(0, l, -1)
			if not full(x, y, z) then
				bad = bad + 1
				fail(("portal: no full floor node under the gate at %d,%d,%d"):format(x, y, z))
			end
			for h = 0, 3 do
				x, y, z = at(0, l, h)
				if g.node(x, y, z) ~= AIR then
					bad = bad + 1
					fail(("portal: the gate's cell %d,%d,%d is not air"):format(x, y, z))
				end
				if x < hb.min.x or x > hb.max.x or y < hb.min.y or y > hb.max.y or
						z < hb.min.z or z > hb.max.z then
					bad = bad + 1
					fail(("portal: the gate's cell %d,%d,%d is outside the hall's box"):format(x, y, z))
				end
			end
		end
		for d = 1, P.PORTAL_FRONT do
			for l = -1, 1 do
				local x, y, z = at(d, l, -1)
				if not full(x, y, z) then
					bad = bad + 1
					fail(("portal: the cell before the gate at %d,%d,%d is not level floor"):format(
						x, y + 1, z))
				end
				for h = 0, 2 do
					x, y, z = at(d, l, h)
					if g.node(x, y, z) ~= AIR then
						bad = bad + 1
						fail(("portal: the cell before the gate at %d,%d,%d is not air"):format(x, y, z))
					end
				end
			end
		end
		local ax, ay, az = at(P.PORTAL_FRONT, 0, 0)
		if ax ~= a.x or ay ~= a.y or az ~= a.z then
			bad = bad + 1
			fail("portal: the arrival is not the second cell before the gate")
		end
		-- ENTRY's waystone (layout.hall.waystone): its feet cell and the four beside it lie
		-- on level full floor inside the hall's box with three rows of air (the stone, up
		-- to two high, and the walkers beside it), none of them the arrival, the gate's or
		-- its front cells' or beside the gate, the stone in front of the gate or beside it,
		-- within WAYSTONE_NEAR of the arrival
		local ws = layout.hall.waystone
		if not ws then
			bad = bad + 1
			fail("portal: the hall has no waystone spot")
		else
			local mine = {}
			for d = 0, P.PORTAL_FRONT do
				for l = -2, 2 do
					if d > 0 and (l < -1 or l > 1) then break end
					local x, _, z = at(d, l, 0)
					mine[z * 65536 + x] = true
				end
			end
			for _, q in ipairs({{0, 0}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
				local x, y, z = ws.x + q[1], ws.y, ws.z + q[2]
				local near_gate = false
				for l = -2, 2 do
					local gx2, _, gz2 = at(0, l, 0)
					if math.abs(gx2 - x) + math.abs(gz2 - z) <= 1 then near_gate = true end
				end
				if not full(x, y - 1, z) or g.node(x, y, z) ~= AIR or g.node(x, y + 1, z) ~= AIR or
						g.node(x, y + 2, z) ~= AIR or mine[z * 65536 + x] or near_gate or
						x < hb.min.x or x > hb.max.x or z < hb.min.z or z > hb.max.z then
					bad = bad + 1
					fail(("portal: the waystone's cell %d,%d,%d is no level free floor clear of the gate"):format(x, y, z))
				end
			end
			local ahead = (pt.axis == "z" and (ws.x - pt.x) * pt.side or (ws.z - pt.z) * pt.side) > 0
			if not ahead or math.max(math.abs(ws.x - a.x), math.abs(ws.z - a.z)) > P.WAYSTONE_NEAR or
					(ws.x == a.x and ws.z == a.z) then
				bad = bad + 1
				fail("portal: the waystone is not in sight before the gate near the arrival")
			end
		end
		-- the gate and the stone standing: the body walks from the arrival to every way out
		-- of the hall
		for l = -2, 2 do
			for h = 0, 3 do
				local x, y, z = at(0, l, h)
				local i = g.idx(x, y, z)
				if i then g.data[i] = BRIM end
			end
		end
		if ws then
			for h = 0, 1 do
				local i = g.idx(ws.x, ws.y + h, ws.z)
				if i then g.data[i] = BRIM end
			end
		end
		local from = body_near(g, a.x, a.y, a.z, width, height, 2)
		local exits = 0
		if not from then
			bad = bad + 1
			fail("portal: no body stands at the arrival")
		else
			for _, way in ipairs(layout.ways) do
				if way.a == hall.id or way.b == hall.id then
					local q = Wk.anchor(layout, by, way, hall.id)
					local to = body_near(g, q.x, q.y, q.z, width, height, 3)
					if not to or not P.body_path(g, from, to, width, height) then
						bad = bad + 1
						fail(("portal: with the gate standing no body walks from the arrival to way %d"):format(
							way.id))
					else
						exits = exits + 1
					end
				end
			end
		end
		counts.portal_exits = exits
		counts.portal_bad = bad
	end

	-- ---- a way out of every liquid --------------------------------------------------------
	-- The engine's rule (client/localplayer.cpp, LocalPlayer::move and applyControl): a
	-- player counts as in a liquid while the node at feet + 0.1 has liquid_move_physics
	-- (poison water as a liquid, the Nether's lava by its own field); holding jump there
	-- swims up at walking speed, and once the feet pass 0.4 over the top liquid row's
	-- centre that ends and gravity takes over; a jump needs ground under the feet, and in
	-- the air the step height is 0.2. So the feet never rise past about 0.5 over the top
	-- row's middle: a swimmer steps onto a node of the liquid's top row itself (its top at
	-- the surface) and onto nothing higher. An exit is therefore a walking cell beside a
	-- surface cell whose support lies in the liquid's top row, and it counts when the
	-- strict walker (a rise only onto a stair rising toward it, walk.lua step_ok) reaches
	-- it from the ways of its cavern (the stairs proof of the same run makes that walk
	-- hold in the other direction too): no islet, no dead ledge.
	P.EXIT_LAKE, P.EXIT_CHANNEL = 12, 10
	local function solid(id) return supports(id) end
	-- The walking cells the strict walker reaches inside g from `starts` (feet cells), as
	-- a set of g's indices.
	function P.walk_set(g, starts)
		local seen, queue, head = {}, {}, 1
		for _, s in ipairs(starts) do
			local i = g.idx(s.x, s.y, s.z)
			if i and not seen[i] and Wk.walk_cell(g, s.x, s.y, s.z) then
				seen[i] = true
				queue[#queue + 1] = {s.x, s.y, s.z}
			end
		end
		while queue[head] do
			local q = queue[head]; head = head + 1
			for _, mv in ipairs(Wk.player_moves(g, q[1], q[2], q[3])) do
				local i = g.idx(mv[1], mv[2], mv[3])
				if i and not seen[i] and (mv[4] ~= 1 or Wk.step_ok(g, mv[1], q[2], mv[3], mv[5], mv[6])) then
					seen[i] = true
					queue[#queue + 1] = {mv[1], mv[2], mv[3]}
				end
			end
		end
		return seen
	end
	-- Over region g: the liquid's surface cells (a node of `liquid` with no liquid over it
	-- and two open rows over that; a covered cell, under a crossing, is no surface: nobody
	-- falls in there), the distance a swimmer covers from each to an exit through the
	-- surface (orthogonal steps 1, diagonal 1.5 where both sides are open surface; into a
	-- neighbouring column whose liquid lies one row higher over rock in this row, or lower
	-- under open rows), and the cells `assess(x, y, z)` gives a reach for that lie farther.
	-- `main` is the strict walker's set (P.walk_set) an exit's cell must belong to.
	-- Returns far, assessed, exits (the surface cells beside an exit).
	local DIAG = {{1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
	function P.exits(g, liquid, main, assess, limit)
		local sx, sxy = g.sx, g.sx * g.sy
		local surf = {}
		local list = {}
		for z = g.min.z + 1, g.max.z - 1 do
			for y = g.min.y + 1, g.max.y - 3 do
				for x = g.min.x + 1, g.max.x - 1 do
					if g.node(x, y, z) == liquid then
						local up = g.node(x, y + 1, z)
						if up ~= liquid and not solid(up) and not solid(g.node(x, y + 2, z)) then
							local i = g.idx(x, y, z)
							surf[i] = true
							list[#list + 1] = i
						end
					end
				end
			end
		end
		local function xyz(i)
			local k = i - 1
			return g.min.x + k % sx, g.min.y + floor(k / sx) % g.sy, g.min.z + floor(k / sxy)
		end
		-- the surface cell of the column beside (x, z) a swimmer at row y moves to
		local function beside(x, y, z)
			local i = g.idx(x, y + 1, z)
			if i and surf[i] and solid(g.node(x, y, z)) then return i end
			i = g.idx(x, y, z)
			if i and surf[i] then return i end
			if solid(g.node(x, y, z)) or solid(g.node(x, y + 1, z)) then return nil end
			for d = 1, 3 do
				i = g.idx(x, y - d, z)
				if i and surf[i] then return i end
				if solid(g.node(x, y - d, z)) then return nil end
			end
			return nil
		end
		local dist, buckets, nexits = {}, {[0] = {}}, 0
		for _, i in ipairs(list) do
			local x, y, z = xyz(i)
			for _, d in ipairs(DIRS) do
				local nx, nz = x + d[1], z + d[2]
				local j = g.idx(nx, y + 1, nz)
				if j and main[j] and Wk.walk_cell(g, nx, y + 1, nz) then
					if not dist[i] then
						dist[i] = 0
						nexits = nexits + 1
						buckets[0][#buckets[0] + 1] = i
					end
				end
			end
		end
		local top = 2 * limit
		for d = 0, top do
			local b = buckets[d]
			if b then
				for _, i in ipairs(b) do
					if dist[i] == d then
						local x, y, z = xyz(i)
						for _, dd in ipairs(DIRS) do
							local j = beside(x + dd[1], y, z + dd[2])
							if j and (dist[j] == nil or dist[j] > d + 2) and d + 2 <= top then
								dist[j] = d + 2
								buckets[d + 2] = buckets[d + 2] or {}
								buckets[d + 2][#buckets[d + 2] + 1] = j
							end
						end
						for _, dd in ipairs(DIAG) do
							local a, b2 = g.idx(x + dd[1], y, z), g.idx(x, y, z + dd[2])
							local j = g.idx(x + dd[1], y, z + dd[2])
							if a and b2 and j and surf[a] and surf[b2] and surf[j] and
									(dist[j] == nil or dist[j] > d + 3) and d + 3 <= top then
								dist[j] = d + 3
								buckets[d + 3] = buckets[d + 3] or {}
								buckets[d + 3][#buckets[d + 3] + 1] = j
							end
						end
					end
				end
			end
		end
		local far, assessed, worst = 0, 0, nil
		for _, i in ipairs(list) do
			local x, y, z = xyz(i)
			local reach = assess(x, y, z)
			if reach then
				assessed = assessed + 1
				if not dist[i] or dist[i] > 2 * reach then
					far = far + 1
					worst = worst or {x, y, z}
				end
			end
		end
		return far, assessed, nexits, worst, dist
	end

	-- ---- the proofs ---------------------------------------------------------------------
	-- opts: width, height (the body), gas_reach, skip_floors, limit (the failures kept, 50),
	-- and `only` (a set of section
	-- names: ways, lava, packs, leash, occupied, poison, gas, calm, hall, floors, links) to run a
	-- part.
	function P.run(layout, c, by, opts)
		opts = opts or {}
		local function on(name) return not opts.only or opts.only[name] end
		local fails, counts = {}, {ways = 0, steps = 0, body_states = 0, bank_ways = 0,
			packs = 0, pack_cells = 0, poison_cells = 0, floors = 0, floor_cells = 0, links = 0}
		local function fail(msg)
			if #fails < (opts.limit or 50) then fails[#fails + 1] = msg end
		end
		local width, height = opts.width or 2, opts.height or 3
		-- the creatures: packs, mini-bosses, the worms' lurking spots
		local creatures = {}
		for _, pk in ipairs(layout.placements.packs) do creatures[#creatures + 1] = pk end
		for _, b in ipairs(layout.placements.bosses) do creatures[#creatures + 1] = b end
		for i, lk in ipairs(layout.placements.lurks or {}) do
			creatures[#creatures + 1] = {id = "lurk_" .. i, site = lk.site, leash = lk.leash, pos = lk.pos,
				place = lk.place}
		end
		-- occupied (first, and alone when it fails: it is cheap, the rest is not): a creature
		-- in every cavern but the hall, none in the hall. A creature holds its cavern only
		-- where its pos is a walking cell on the nodes, and a creature or a place of interest
		-- whose pos is none (in rock, a statue, liquid or a hole) fails it.
		if on("occupied") then
			local held, buf = {}, {data = {}, p2 = {}}
			local function stands(q)
				local x, y, z = q.pos.x, q.pos.y, q.pos.z
				return Wk.walk_cell(Wk.region(c, {x = x, y = y - 1, z = z}, {x = x, y = y + 1, z = z}, buf),
					x, y, z)
			end
			for _, cr in ipairs(creatures) do
				if stands(cr) then
					held[cr.site] = (held[cr.site] or 0) + 1
				else
					fail(("occupied: %s of cavern %d stands at %d,%d,%d, not on a walking cell"):format(
						tostring(cr.id), cr.site, cr.pos.x, cr.pos.y, cr.pos.z))
				end
				if cr.site == layout.hall.site then fail("occupied: a creature stands in the arrival hall") end
			end
			for _, po in ipairs(layout.placements.pois or {}) do
				if not stands(po) then
					fail(("occupied: the place of interest %s of site %d stands at %d,%d,%d, not on a walking cell"):format(
						tostring(po.kind), po.site, po.pos.x, po.pos.y, po.pos.z))
				end
			end
			for _, s in ipairs(layout.sites) do
				if s.kind ~= "gallery" and s.kind ~= "hall" then
					counts.caverns = (counts.caverns or 0) + 1
					if not held[s.id] then fail(("occupied: cavern %d (%s) holds no creature"):format(s.id,
						tostring(s.type)))
					end
				end
			end
			-- the mini-boss's nest: level dry ground of 9 x 9 round her pos with four free rows
			-- (MODEL's handover for the Cradleback; layout.lua holds it as a hard zone)
			for _, b in ipairs(layout.placements.bosses) do
				local x, y, z = b.pos.x, b.pos.y, b.pos.z
				local g = Wk.region(c, {x = x - 4, y = y - 1, z = z - 4}, {x = x + 4, y = y + 4, z = z + 4}, buf)
				local bad = 0
				for dz = -4, 4 do
					for dx = -4, 4 do
						local ok = supports(g.node(x + dx, y - 1, z + dz))
						for dy = 0, 3 do
							if g.node(x + dx, y + dy, z + dz) ~= AIR then ok = false end
						end
						if not ok then bad = bad + 1 end
					end
				end
				if bad > 0 then
					fail(("nest: %s at %d,%d,%d has %d of 81 cells of its 9 x 9 ground not level, dry and four rows free"):format(
						tostring(b.id), x, y, z, bad))
				end
			end
			if #fails > 0 then return {failures = fails, counts = counts} end
		end
		-- every way: its stairs and the body
		for _, way in ipairs(on("ways") and layout.ways or {}) do
			counts.ways = counts.ways + 1
			local g = Wk.way_region(c, by, way)
			for z = g.min.z + 1, g.max.z - 1 do
				for y = g.min.y + 2, g.max.y - 3 do
					for x = g.min.x + 1, g.max.x - 1 do
						if Wk.walk_cell(g, x, y, z) then
							for _, mv in ipairs(Wk.player_moves(g, x, y, z)) do
								if mv[4] == 1 then
									counts.steps = counts.steps + 1
									if not Wk.step_ok(g, mv[1], y, mv[3], mv[5], mv[6]) then
										fail(("stairs: way %d, a rise without a stair at %d,%d,%d"):format(
											way.id, mv[1], y, mv[3]))
									end
								end
							end
						end
					end
				end
			end
			local pa = Wk.anchor(layout, by, way, way.a)
			local pb = Wk.anchor(layout, by, way, way.b)
			local sa = body_near(g, pa.x, pa.y, pa.z, width, height, 3)
			local sb = body_near(g, pb.x, pb.y, pb.z, width, height, 3)
			if not sa or not sb then
				fail(("body: way %d (%s) has no body place at %s"):format(way.id, way.t,
					sa and "its far end" or "its near end"))
			else
				local ok, n = P.body_path(g, sa, sb, width, height)
				counts.body_states = counts.body_states + (n or 0)
				if not ok then
					fail(("body: way %d (%s, sites %d and %d) cannot be walked by the body"):format(
						way.id, way.t, way.a, way.b))
				end
			end
			-- the bank: from the lower cavern's end of the channel to the upper cavern's
			-- inlet (or the hall's spring), never farther than BANK from lava
			if way.lava then
				counts.bank_ways = counts.bank_ways + 1
				local up, down = by[way.up], by[way.down]
				local inlet = way
				for _, w in ipairs(layout.ways) do
					if w.lava and w.down == up.id then inlet = w end
				end
				local depth_down = down.lake and floor((down.lake + down.r) / 2) or 6
				local s = Wk.anchor(layout, by, way, down.id, depth_down)
				local t = Wk.anchor(layout, by, inlet, up.id, 6)
				local sc = Wk.near_cell(g, s.x, s.y, s.z)
				local tc = Wk.near_cell(g, t.x, t.y, t.z)
				local function near_lava(x, y, z)
					for dz = -P.BANK, P.BANK do
						for dx = -P.BANK, P.BANK do
							for dy = -3, 0 do
								if g.node(x + dx, y + dy, z + dz) == LAVA then return true end
							end
						end
					end
					return false
				end
				if not sc or not tc or not Wk.player_path(g, sc, tc, near_lava) then
					fail(("bank: channel way %d (sites %d to %d) has no bank upstream"):format(
						way.id, down.id, up.id))
				end
				-- a way out of the channel's lava and of its two caverns' pools and lakes:
				-- every surface cell the way's trench writes within EXIT_CHANNEL, every one
				-- of a pool or lake within EXIT_LAKE
				local own = {}
				local function mark(reach)
					return function(x, y, z, kind)
						local k = kind == "lava" and g.idx(x, y, z)
						if k and (not own[k] or own[k] < reach) then own[k] = reach end
					end
				end
				for _, q in ipairs(c.prims) do
					local sh = q.shape
					if (sh.edge == way.id and sh.trench) then
						q.write(mark(P.EXIT_CHANNEL), g.min, g.max)
					elseif sh.t == "disc" and (sh.kind == "pool" or sh.kind == "lava_lake") and
							(sh.owners[1] == way.a or sh.owners[1] == way.b) then
						q.write(mark(P.EXIT_LAKE), g.min, g.max)
					end
				end
				local starts = {}
				for _, w in ipairs(layout.ways) do
					for _, id in ipairs({way.a, way.b}) do
						if w.a == id or w.b == id then
							local q = Wk.anchor(layout, by, w, id)
							local cell = Wk.near_cell(g, q.x, q.y, q.z)
							if cell then starts[#starts + 1] = cell end
						end
					end
				end
				local main = P.walk_set(g, starts)
				local far, n, ne, worst = P.exits(g, LAVA, main, function(x, y, z)
					return own[g.idx(x, y, z)]
				end, P.EXIT_LAKE)
				counts.lava_surface = (counts.lava_surface or 0) + n
				counts.lava_exits = (counts.lava_exits or 0) + ne
				counts.lava_far = (counts.lava_far or 0) + far
				if far > 0 then
					fail(("exits: channel way %d (sites %d and %d): %d of %d lava surface cells have no way out in reach, first at %d,%d,%d"):format(
						way.id, way.a, way.b, far, n, worst[1], worst[2], worst[3]))
				end
			end
		end
		-- the lava's way: from the hall downstream to Round 91's altar runs a chain of
		-- channel ways (the bank proof above walks each one along its lava), so a player who
		-- follows the lava down reaches the altar; the forks on it are counted (a fork's
		-- other branch ends at another lake)
		if on("lava") and layout.altar then
			local outflows, inflow = {}, {}
			for _, w in ipairs(layout.ways) do
				if w.lava then
					outflows[w.up] = (outflows[w.up] or 0) + 1
					inflow[w.down] = w
				end
			end
			local id, n, forks = layout.altar, 0, 0
			while id ~= layout.hall.site and n <= #layout.ways do
				local w = inflow[id]
				if not w then
					fail(("lava: no channel leads from the hall down to the altar (it stops at site %d)"):format(id))
					break
				end
				n = n + 1
				if (outflows[w.up] or 0) > 1 then forks = forks + 1 end
				id = w.up
			end
			counts.lava_path, counts.lava_forks = n, forks
		end
		-- packs: nobody walks round a pack inside its own cavern. The cavern's walking cells
		-- the pack notices (within its notice radius, and in sight: eye to eye over the
		-- actual relief, any rock on the line hides) cut the cavern: in what is left, no
		-- part touches two of the cavern's targets (each way's mouth, a place of interest),
		-- moving generously (a step up of one, any drop down to five). Sight is taken from
		-- the pack's pos alone.
		local packs = {}
		for _, pk in ipairs(layout.placements.packs) do
			if pk.spot ~= "shore" and pk.spot ~= "guard" then packs[#packs + 1] = pk end
		end
		for _, b in ipairs(layout.placements.bosses) do
			packs[#packs + 1] = {id = b.id, site = b.site, pos = b.pos, notice = layout.params.notice}
		end
		for _, pk in ipairs(on("packs") and packs or {}) do
			counts.packs = counts.packs + 1
			local s = by[pk.site]
			local box = Wk.site_box(by, s)
			local g = Wk.region(c, {x = box.x1, y = box.y1, z = box.z1},
				{x = box.x2, y = box.y2, z = box.z2})
			local dome
			for _, sh in ipairs(layout.shapes) do
				if sh.t == "dome" and sh.owners[1] == s.id then dome = sh end
			end
			local ex, ey, ez = pk.pos.x + 0.5, pk.pos.y + 1.5, pk.pos.z + 0.5
			local r2 = pk.notice * pk.notice
			local function sees(x, fy, z)
				local tx, ty, tz = x + 0.5, fy + 1.5, z + 0.5
				local dx, dz = tx - ex, tz - ez
				if dx * dx + dz * dz > r2 then return false end
				local n = floor(sqrt(dx * dx + dz * dz) * 4) + 1
				for k = 1, n - 1 do
					local f = k / n
					local id = g.node(floor(ex + dx * f), floor(ey + (ty - ey) * f), floor(ez + dz * f))
					if id ~= AIR and id ~= LAVA then return false end
				end
				return true
			end
			-- the cavern's walking cells, one per column, and the ones nobody is noticed on
			local cell, free = {}, {}
			local function key(x, z) return (z - box.z1) * 4096 + (x - box.x1) end
			for z = box.z1, box.z2 do
				for x = box.x1, box.x2 do
					if dome and R.dome_column(dome, x, z) then
						for yy = s.y + Wk.REL_LO, s.y + Wk.REL_HI do
							if Wk.walk_cell(g, x, yy, z) then
								local k = key(x, z)
								cell[k] = yy
								counts.pack_cells = counts.pack_cells + 1
								if not sees(x, yy, z) then free[k] = true; counts.pack_blind = (counts.pack_blind or 0) + 1 end
								break
							end
						end
					end
				end
			end
			-- the targets, where one leaves the cavern or goes to: each way's mouth (the
			-- cavern's cells beside the way's own tunnel cells outside the cavern's outline),
			-- a drop's hole (the cells beside it), a place of interest (its cells within 1.5)
			local targets = {}
			local function beside(name, marked)
				local list = {}
				for z = box.z1, box.z2 do
					for x = box.x1, box.x2 do
						if cell[key(x, z)] then
							for _, d in ipairs(DIRS) do
								if marked(x + d[1], z + d[2]) then list[#list + 1] = key(x, z); break end
							end
						end
					end
				end
				targets[#targets + 1] = {name = name, cells = list}
			end
			for _, way in ipairs(layout.ways) do
				if (way.a == s.id or way.b == s.id) and not way.lava then
					local cols = {}
					for _, q in ipairs(c.prims) do
						if q.shape.edge == way.id then
							q.write(function(x, _, z, kind)
								if kind == "air" and not (dome and R.dome_column(dome, x, z)) then
									cols[key(x, z)] = true
								end
							end, {x = box.x1, y = box.y1, z = box.z1}, {x = box.x2, y = box.y2, z = box.z2})
						end
					end
					beside("way " .. way.id, function(x, z) return cols[key(x, z)] end)
				end
			end
			for _, dr in ipairs(layout.drops or {}) do
				if dr.from == s.id then
					beside("drop", function(x, z)
						return (x - dr.x) * (x - dr.x) + (z - dr.z) * (z - dr.z) <= 4
					end)
				end
			end
			for _, po in ipairs(layout.placements.pois) do
				if po.site == s.id then
					local list = {}
					for z = floor(po.pos.z - 1.5), math.ceil(po.pos.z + 1.5) do
						for x = floor(po.pos.x - 1.5), math.ceil(po.pos.x + 1.5) do
							local dx, dz = x - po.pos.x, z - po.pos.z
							if dx * dx + dz * dz <= 2.25 and cell[key(x, z)] then list[#list + 1] = key(x, z) end
						end
					end
					targets[#targets + 1] = {name = po.kind, cells = list}
				end
			end
			-- the parts of what the pack does not notice, each with the targets it touches
			local part = {}
			local nparts = 0
			for k in pairs(free) do
				if not part[k] then
					nparts = nparts + 1
					part[k] = nparts
					local queue, head = {k}, 1
					while queue[head] do
						local q = queue[head]; head = head + 1
						local qx, qz = q % 4096 + box.x1, floor(q / 4096) + box.z1
						local qy = cell[q]
						for _, d in ipairs(DIRS) do
							local nk = key(qx + d[1], qz + d[2])
							local ny = cell[nk]
							if ny and free[nk] and not part[nk] and ny - qy <= 1 and qy - ny <= 5 then
								part[nk] = nparts
								queue[#queue + 1] = nk
							end
						end
					end
				end
			end
			local touched = {}
			for _, t in ipairs(targets) do
				for _, k in ipairs(t.cells) do
					local pid = part[k]
					if pid then
						if touched[pid] and touched[pid] ~= t.name then
							fail(("pack: %s can be walked round, unseen from %s to %s"):format(pk.id,
								touched[pid], t.name))
						end
						touched[pid] = touched[pid] or t.name
					end
				end
			end
		end
		-- leash: every walking cell of a creature's cavern (its outline's columns, the
		-- floor's whole range, under the roof) lies inside the creature's leash box, so a
		-- player standing in the cavern is never out of its reach (packs, mini-bosses,
		-- the worms' lurking spots)
		local site_cells = {}
		for _, cr in ipairs(on("leash") and creatures or {}) do
			counts.leashes = (counts.leashes or 0) + 1
			local s = by[cr.site]
			local list = site_cells[s.id]
			if not list then
				list = {}
				local box = Wk.site_box(by, s)
				local g = Wk.region(c, {x = box.x1, y = box.y1, z = box.z1}, {x = box.x2, y = box.y2, z = box.z2})
				local dome
				for _, sh in ipairs(layout.shapes) do
					if sh.t == "dome" and sh.owners[1] == s.id then dome = sh end
				end
				for z = box.z1, box.z2 do
					for x = box.x1, box.x2 do
						if dome and R.dome_column(dome, x, z) then
							for y = box.y1 + 1, box.y2 - 2 do
								if Wk.walk_cell(g, x, y, z) then list[#list + 1] = {x, y, z} end
							end
						end
					end
				end
				site_cells[s.id] = list
			end
			local b, out = cr.leash, 0
			local first
			local pc = cr.place
			for _, q in ipairs(list) do
				local dx, dz = pc and q[1] - pc.x or 0, pc and q[3] - pc.z or 0
				if pc and dx * dx + dz * dz > pc.r * pc.r then
					-- outside the creature's place (a large cavern's worm): not its to hold
				elseif not b or q[1] < b.min.x or q[1] > b.max.x or q[2] < b.min.y or q[2] > b.max.y or
						q[3] < b.min.z or q[3] > b.max.z then
					out = out + 1
					first = first or q
				end
			end
			if out > 0 then
				fail(("leash: %d of %d walking cells of %s's cavern lie outside its leash box, first at %d,%d,%d"):format(
					out, #list, cr.id, first[1], first[2], first[3]))
			end
		end
		-- poison lakes
		for _, s in ipairs(on("poison") and layout.sites or {}) do
			if s.type == "poison_lake" then
				local box = Wk.site_box(by, s)
				local g = Wk.region(c, {x = box.x1, y = box.y1, z = box.z1},
					{x = box.x2, y = box.y2, z = box.z2})
				-- (only the lake's own water: its site box may hold a diagonal neighbour lake's,
				-- which that lake's own check judges, PACK fix round 1; every water node is
				-- written by exactly one lake's disc)
				local own = {}
				for _, q in ipairs(c.prims) do
					local sh = q.shape
					if sh.t == "disc" and sh.kind == "poison_lake" and sh.owners[1] == s.id then
						q.write(function(x, y, z, kind)
							local k = kind == "water" and g.idx(x, y, z)
							if k then own[k] = true end
						end, g.min, g.max)
					end
				end
				local banks = {}
				for z = box.z1, box.z2 do
					for x = box.x1, box.x2 do
						for y = s.y + Wk.REL_LO, s.y + Wk.REL_HI do
							if Wk.walk_cell(g, x, y, z) then banks[#banks + 1] = {x, z} end
						end
					end
				end
				for z = box.z1, box.z2 do
					for x = box.x1, box.x2 do
						for y = box.y1, box.y2 do
							if g.node(x, y, z) == WATER and own[g.idx(x, y, z)] then
								counts.poison_cells = counts.poison_cells + 1
								for _, d in ipairs({{1, 0, 0}, {-1, 0, 0}, {0, 0, 1}, {0, 0, -1}, {0, -1, 0}}) do
									local id = g.node(x + d[1], y + d[2], z + d[3])
									if id ~= WATER and id ~= ROCK and id ~= BRIM and id ~= STAIR and id ~= SLAB and id ~= OUTER then
										fail(("poison: water at %d,%d,%d can flow"):format(x, y, z))
									end
								end
								local best = math.huge
								for _, b in ipairs(banks) do
									local dx, dz = b[1] - x, b[2] - z
									local d = dx * dx + dz * dz
									if d < best then best = d end
								end
								if best > P.POISON_REACH * P.POISON_REACH then
									fail(("poison: %d,%d,%d lies %.1f nodes from a bank"):format(x, y, z,
										sqrt(best)))
								end
							end
						end
					end
				end
				-- a way out of the lake: every surface cell within EXIT_LAKE of an exit
				local starts = {}
				for _, w in ipairs(layout.ways) do
					if w.a == s.id or w.b == s.id then
						local q = Wk.anchor(layout, by, w, s.id)
						local cell = Wk.near_cell(g, q.x, q.y, q.z)
						if cell then starts[#starts + 1] = cell end
					end
				end
				local far, n, ne, worst = P.exits(g, WATER, P.walk_set(g, starts), function(x, y, z)
					return own[g.idx(x, y, z)] and P.EXIT_LAKE or nil
				end, P.EXIT_LAKE)
				counts.water_surface = (counts.water_surface or 0) + n
				counts.water_exits = (counts.water_exits or 0) + ne
				counts.water_far = (counts.water_far or 0) + far
				if far > 0 then
					fail(("exits: poison lake %d: %d of %d surface cells have no way out within %d, first at %d,%d,%d"):format(
						s.id, far, n, P.EXIT_LAKE, worst[1], worst[2], worst[3]))
				end
			end
		end
		-- gas: every air cell within a cloud's reach is its grotto's own space
		for _, gs in ipairs(on("gas") and layout.placements.gas or {}) do
			counts.gas = (counts.gas or 0) + 1
			local h = math.ceil(gs.radius + (opts.gas_reach or 1))
			local p0 = {x = gs.pos.x - h, y = gs.pos.y - h, z = gs.pos.z - h}
			local p1 = {x = gs.pos.x + h, y = gs.pos.y + h, z = gs.pos.z + h}
			local all = Wk.region(c, p0, p1)
			local own = {}
			local sx, sy = p1.x - p0.x + 1, p1.y - p0.y + 1
			local function put(x, y, z, kind)
				own[((z - p0.z) * sy + (y - p0.y)) * sx + (x - p0.x) + 1] = kind
			end
			for _, q in ipairs(c.prims) do
				local mine = false
				for _, o in ipairs(q.shape.owners or {}) do
					if o == gs.site then mine = true end
				end
				if mine and q.x1 <= p1.x and q.x2 >= p0.x and q.y1 <= p1.y and q.y2 >= p0.y and
						q.z1 <= p1.z and q.z2 >= p0.z then
					q.write(put, p0, p1)
				end
			end
			local foreign = 0
			for z = p0.z, p1.z do
				for y = p0.y, p1.y do
					for x = p0.x, p1.x do
						if all.node(x, y, z) == AIR and
								own[((z - p0.z) * sy + (y - p0.y)) * sx + (x - p0.x) + 1] ~= "air" then
							foreign = foreign + 1
						end
					end
				end
			end
			if foreign > 0 then
				fail(("gas: %s at %d,%d,%d reaches %d air cells of another way or cavern"):format(
					tostring(gs.id), gs.pos.x, gs.pos.y, gs.pos.z, foreign))
			end
		end
		-- calm: the hall and its doorways out of every creature's reach
		if on("calm") and layout.calm then
			local zone = layout.calm.zone
			local function dist(x, y, z)
				local dx = math.max(zone.x1 - x, 0, x - zone.x2)
				local dz = math.max(zone.z1 - z, 0, z - zone.z2)
				-- (feet to feet, as grug_mobs nether_cast.lua C.may_reach measures a reach)
				local dy = math.max(zone.y1 - y, 0, y - zone.y2)
				return sqrt(dx * dx + dy * dy + dz * dz)
			end
			local function far(list, reach, what)
				for _, q in ipairs(list) do
					local d = dist(q.pos.x, q.pos.y, q.pos.z)
					counts.calm = math.min(counts.calm or math.huge, d - reach)
					if d < reach then
						fail(("calm: %s %s stands %.1f from the hall's doorways (at least %d)"):format(what,
							tostring(q.id or q.site), d, reach))
					end
				end
			end
			far(layout.placements.packs, layout.calm.pack, "pack")
			far(layout.placements.lurks or {}, layout.calm.lurk, "worm")
			far(layout.placements.bosses, layout.calm.boss, "mini-boss")
		end
		-- the hall's exits
		local hall = by[layout.hall.site]
		local dirs, ends = {}, {}
		for _, way in ipairs(layout.ways) do
			if way.t == "floor" and (way.a == hall.id or way.b == hall.id) then
				local o = by[way.a == hall.id and way.b or way.a]
				-- (its direction: the way's axis and side, Round 90 PACK)
				if way.axis == "x" then dirs[o.x > hall.x and "x+" or "x-"] = true
				else dirs[o.z > hall.z and "z+" or "z-"] = true end
				ends[o.id] = true
			end
		end
		local nd, ne = 0, 0
		for _ in pairs(dirs) do nd = nd + 1 end
		for _ in pairs(ends) do ne = ne + 1 end
		counts.hall_exits = ne
		if on("hall") then
			if nd < 3 or ne < 3 then fail("hall: fewer than three distinct exits") end
			P.portal(layout, c, by, fail, counts, width, height)
		end
		-- the floors' walk grids, the links
		if not opts.skip_floors and on("floors") then
			for k = 1, #layout.floors do
				local f = Wk.floor(c, layout, k)
				counts.floors = counts.floors + 1
				counts.floor_cells = counts.floor_cells + f.cells
				if f.conflicts > 0 then
					fail(("floors: floor %d has %d columns with a second walking cell"):format(k,
						f.conflicts))
				end
			end
		end
		for _, l in ipairs(on("links") and Wk.links(c, layout, by) or {}) do
			counts.links = counts.links + 1
			if not l.path then fail(("links: %s way %d has no walker's way"):format(l.kind, l.edge)) end
		end
		return {failures = fails, counts = counts}
	end

	return P
end
