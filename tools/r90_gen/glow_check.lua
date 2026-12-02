-- Round 90 GEN2: where the glowing rock lies, on the rasterizer's nodes. Shared by
-- tools/r90_gen/portable_test.lua (one layout at three densities) and
-- tools/r90_size/check.lua (every layout of the seed check).
--   local GC = dofile(repo .. "/tools/r90_gen/glow_check.lua")(N, R, Wk)
--   local nodes, cand = GC.nodes(layout, c)  -- every glowing node: {x, y, z, open, floor, host}
--   local bad, floors = GC.bad_floors(layout, nodes, c)
-- `floor`: a node a player can stand on (two rows of air over it), whatever its host (a
-- cavern's floor node, a place's own (Round 91 PLACES' fix round 1: a `poi` shape's cells of
-- kind "glow"), or a wall or mouth node that happens to have air over it); `open`: beside a
-- node light passes. bad_floors lists each standable one that lies where one must stand.
-- "Must" is decided two ways (the user's word of 2026-12-01, fix round 1):
--   by its class: the arrival hall, the altar's hall (but the plateau's 13), a way's floor, a
--   way's mouth band, a stairwell or its connector, a bridge (a span) or a gallery's deck, a
--   lake cavern's floor (its shelves and exits), within 2 nodes of a creature's, a mini-boss's
--   or a place's spot (a cavern's glow; a worm's rim with it), and for a place's own glow the
--   very cells its proofs need: an interactable's node and front cell, the counter's line, a
--   refuge, an audit's, a vent's or a sac's spot, a statue, a creature's spot, the mini-boss's
--   room;
--   by the walker's alternatives: on the rasterizer's nodes, its eight neighbours at its
--   height (each a walking cell or not: a floor node, two rows a player passes over it) let
--   a player step round it (layout.lua N.way_round: every walking neighbour of its four
--   sides on one unbroken run round it), so no corridor or ledge one cell wide runs over it.
return function(N, R, Wk)
	local GC = {}
	local IDS = {}
	for k, v in pairs(Wk.IDS) do IDS[k] = v end
	IDS.glow = 9
	-- (a place's nodes: their own ids, a player passes those of walk class "air")
	local PASS = {[IDS.air] = true}
	local n = 100
	for kind, k in pairs(R.PLACE_KINDS or {}) do
		n = n + 1
		IDS[kind] = n
		if k.walk == "air" then PASS[n] = true end
	end
	-- (a step's stair, slab or corner is ground one walks on as well, and a place's node of the
	-- floor's walk class: a vent stone, the bone deck)
	local SOLID = {[IDS.rock] = true, [IDS.brimstone] = true, [IDS.glow] = true, [IDS.stair] = true,
		[IDS.slab] = true, [IDS.outer] = true}
	for kind, k in pairs(R.PLACE_KINDS or {}) do
		if k.walk == "brimstone" then SOLID[IDS[kind]] = true end
	end
	GC.IDS = IDS
	local sqrt, abs, max, min = math.sqrt, math.abs, math.max, math.min

	function GC.nodes(L, c)
		local out, cand, buf = {}, 0, {}
		for _, q in ipairs(c.prims) do
			if q.t == "glow" then
				local cells = R.glow_cells(L.shapes[q.shape.of], q.shape.spec, c)
				cand = cand + #cells
				for _, cl in ipairs(cells) do
					local x, y, z = cl[1], cl[2], cl[3]
					local e0, e1 = {x = x - 1, y = y - 1, z = z - 1}, {x = x + 1, y = y + 2, z = z + 1}
					R.write(c, IDS, e0, e1, buf, nil, e0, e1)
					local function at(dx, dy, dz) return buf[(dz + 1) * 12 + (dy + 1) * 3 + (dx + 1) + 1] end
					if at(0, 0, 0) == IDS.glow then
						local open = false
						for _, d in ipairs({{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}}) do
							local v = at(d[1], d[2], d[3])
							if v ~= IDS.brimstone and v ~= IDS.rock and v ~= IDS.glow then open = true end
						end
						out[#out + 1] = {x = x, y = y, z = z, open = open,
							floor = at(0, 1, 0) == IDS.air and at(0, 2, 0) == IDS.air,
							host = L.shapes[q.shape.of], planned = cl.floor}
					end
				end
			end
		end
		-- a place's own glowing floor (its `poi` shape's lights of kind "glow")
		for _, sh in ipairs(L.shapes) do
			if sh.t == "poi" then
				for _, lt in ipairs(sh.lights or {}) do
					if lt.kind == "glow" then
						cand = cand + 1
						local x, y, z = lt.x, lt.y, lt.z
						local e0, e1 = {x = x - 1, y = y - 1, z = z - 1}, {x = x + 1, y = y + 2, z = z + 1}
						R.write(c, IDS, e0, e1, buf, nil, e0, e1)
						local function at(dx, dy, dz) return buf[(dz + 1) * 12 + (dy + 1) * 3 + (dx + 1) + 1] end
						if at(0, 0, 0) == IDS.glow then
							out[#out + 1] = {x = x, y = y, z = z, open = true,
								floor = PASS[at(0, 1, 0)] == true and PASS[at(0, 2, 0)] == true, host = sh}
						end
					end
				end
			end
		end
		return out, cand
	end

	-- whether a player always steps round the glowing node g: its eight neighbours at its
	-- height, each a walking cell or not (a floor node, two rows a player passes over it),
	-- N.way_round (every walking neighbour of its four sides on one unbroken run round it)
	local ring_buf = {}
	function GC.ring_ok(c, g)
		local e0, e1 = {x = g.x - 1, y = g.y, z = g.z - 1}, {x = g.x + 1, y = g.y + 2, z = g.z + 1}
		R.write(c, IDS, e0, e1, ring_buf, nil, e0, e1)
		local w = {}
		for i, d in ipairs(N.RING8) do
			local function at(dy) return ring_buf[(d[2] + 1) * 9 + dy * 3 + (d[1] + 1) + 1] end
			w[i] = SOLID[at(0)] == true and PASS[at(1)] == true and PASS[at(2)] == true
		end
		return N.way_round(w)
	end

	function GC.bad_floors(L, nodes, c)
		local by = N.site_index(L)
		local bad = {}
		local function bad_one(why, g)
			bad[#bad + 1] = ("%s at %d,%d,%d"):format(why, g.x, g.y, g.z)
		end
		local hb = L.hall.box
		local spots = {}
		-- (a place's own glow lies beside its key spots by design: for it, every spot but the
		-- places', whose own cells `must` names)
		local creature_spots = {}
		for _, list in ipairs({L.placements.packs, L.placements.lurks, L.placements.bosses, L.placements.pois}) do
			for _, q in ipairs(list) do
				spots[#spots + 1] = q.pos
				if list ~= L.placements.pois then creature_spots[#creature_spots + 1] = q.pos end
			end
		end
		-- a place's cells where one must stand (by its record's spots, x,z)
		local must, rooms = {}, {}
		local function mk(q) if q then must[q.x .. "," .. q.z] = q.y end end
		for _, po in ipairs(L.placements.pois) do
			local sp = po.spots or {}
			for name, v in pairs(sp) do
				if type(v) == "table" and v.front then mk(v); mk(v.front) end
				if name ~= "glow" and type(v) == "table" and v[1] and type(v[1]) == "table" and v[1].x then
					for _, q in ipairs(v) do mk(q) end
				end
			end
			for _, f in ipairs(po.creatures and po.creatures.families or {}) do mk(f.pos) end
			for _, list in ipairs({po.creatures and po.creatures.packs or {}, po.creatures and po.creatures.lurks or {}}) do
				for _, q in ipairs(list) do mk(q.pos) end
			end
			if sp.boss then
				local b = sp.boss
				local h = math.floor(b.size / 2)
				rooms[#rooms + 1] = {x1 = b.x1 or b.x - h, x2 = b.x2 or b.x + h, z1 = b.z1 or b.z - h,
					z2 = b.z2 or b.z + h, y = b.y}
			end
		end
		local bands = {}
		for _, w in ipairs(L.ways) do
			if (w.t == "floor" or w.t == "descent") and not w.lava then
				for _, pair in ipairs({{w.a, w.b}, {w.b, w.a}}) do
					local s, o = by[pair[1]], by[pair[2]]
					if s.kind ~= "gallery" then
						local sign
						if w.axis == "x" then sign = o.x > s.x and 1 or -1 else sign = o.z > s.z and 1 or -1 end
						local b = N.mouth_band(s, w.axis, sign)
						b.y = s.y
						bands[#bands + 1] = b
					end
				end
			end
		end
		local way_t = {}
		for _, w in ipairs(L.ways) do way_t[w.id] = w.t end
		local keep_boxes = {}
		for _, sh in ipairs(L.shapes) do
			if ((sh.t == "seg" or sh.t == "capsule") and way_t[sh.edge] == "ramp") or sh.t == "span" or
					sh.t == "blob" then
				local b = N.shape_box(sh)
				if sh.t == "capsule" then b.line = sh end
				keep_boxes[#keep_boxes + 1] = b
			end
		end
		-- (a connector by its line: its box is a diagonal's)
		local function in_box(b, g)
			if not (g.x >= b.x1 - 1 and g.x <= b.x2 + 1 and g.z >= b.z1 - 1 and g.z <= b.z2 + 1 and
					g.y >= b.y1 - 2 and g.y <= b.y2) then return false end
			local c = b.line
			if not c then return true end
			local vx, vz = c.x2 - c.x1, c.z2 - c.z1
			local len2 = vx * vx + vz * vz
			local u = len2 > 0 and max(0, min(1, ((g.x - c.x1) * vx + (g.z - c.z1) * vz) / len2)) or 0
			local ex, ez = g.x - (c.x1 + u * vx), g.z - (c.z1 + u * vz)
			return sqrt(ex * ex + ez * ez) <= c.hw + 1
		end
		-- (the altar's plateau's own glowing floor, Round 91 PLACES: the user's word of
		-- 2026-12-01; `altar.glow`, the arena proof states it)
		local plateau = {}
		for _, q in ipairs(L.arena and L.arena.glow or {}) do plateau[q.x .. "," .. (q.y - 1) .. "," .. q.z] = true end
		local floors = 0
		for _, g in ipairs(nodes) do
			if g.floor and not (g.host.t == "arena" and plateau[g.x .. "," .. g.y .. "," .. g.z]) then
				floors = floors + 1
				local poi = g.host.t == "poi"
				if g.host.t ~= "dome" and not poi then bad_one("a way's floor", g) end
				local hs = g.host.t == "dome" and by[g.host.owners[1]]
				if hs and (hs.type == "lava_lake" or hs.type == "poison_lake" or hs.kind == "hall") then
					bad_one("a lake's or a hall's floor", g)
				end
				if poi then
					local y = must[g.x .. "," .. g.z]
					if y and math.abs(y - 1 - g.y) <= 3 then bad_one("a place's spot", g) end
					for _, rm in ipairs(rooms) do
						if g.x >= rm.x1 and g.x <= rm.x2 and g.z >= rm.z1 and g.z <= rm.z2 and
								math.abs(rm.y - 1 - g.y) <= 3 then
							bad_one("a mini-boss's room", g)
						end
					end
				end
				if c and not GC.ring_ok(c, g) then bad_one("a cell with no way round (" .. g.host.t .. ")", g) end
				if g.x >= hb.min.x and g.x <= hb.max.x and g.z >= hb.min.z and g.z <= hb.max.z and
						g.y + 1 >= hb.min.y and g.y + 1 <= hb.max.y then bad_one("the hall", g) end
				for _, q in ipairs(poi and creature_spots or spots) do
					if abs(q.x - g.x) <= 2 and abs(q.z - g.z) <= 2 and abs(q.y - 1 - g.y) <= 3 then
						bad_one("a spot", g)
					end
				end
				for _, b in ipairs(bands) do
					local vx, vz = b.x2 - b.x1, b.z2 - b.z1
					local len2 = vx * vx + vz * vz
					local u = max(0, min(1, ((g.x - b.x1) * vx + (g.z - b.z1) * vz) / len2))
					local ex, ez = g.x - (b.x1 + u * vx), g.z - (b.z1 + u * vz)
					if sqrt(ex * ex + ez * ez) <= b.w and abs(g.y + 1 - b.y) <= 6 then
						bad_one("a mouth band", g)
					end
				end
				for _, b in ipairs(keep_boxes) do
					if in_box(b, g) then bad_one("a stairwell or a bridge (" .. g.host.t .. ")", g) end
				end
			end
		end
		return bad, floors
	end
	return GC
end
