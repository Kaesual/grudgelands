-- Round 90 GEN2: where the glowing rock lies, on the rasterizer's nodes. Shared by
-- tools/r90_gen/portable_test.lua (one layout at three densities) and
-- tools/r90_size/check.lua (every layout of the seed check).
--   local GC = dofile(repo .. "/tools/r90_gen/glow_check.lua")(N, R, Wk)
--   local nodes, cand = GC.nodes(layout, c)  -- every glowing node: {x, y, z, open, floor, host}
--   local bad, floors = GC.bad_floors(layout, nodes)
-- `floor`: a node a player can stand on (two rows of air over it), whatever its host (a
-- cavern's floor node, or a wall or mouth node that happens to have air over it); `open`:
-- beside a node light passes. bad_floors lists each standable one that lies in the arrival
-- hall, a way's mouth band, a way's floor, a stairwell or its connector, on a bridge or at a
-- place's or a creature's spot (the brief's goal 3).
return function(N, R, Wk)
	local GC = {}
	local IDS = {}
	for k, v in pairs(Wk.IDS) do IDS[k] = v end
	IDS.glow = 9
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
							host = L.shapes[q.shape.of]}
					end
				end
			end
		end
		return out, cand
	end

	function GC.bad_floors(L, nodes)
		local by = N.site_index(L)
		local bad = {}
		local function bad_one(why, g)
			bad[#bad + 1] = ("%s at %d,%d,%d"):format(why, g.x, g.y, g.z)
		end
		local hb = L.hall.box
		local spots = {}
		for _, list in ipairs({L.placements.packs, L.placements.lurks, L.placements.bosses, L.placements.pois}) do
			for _, q in ipairs(list) do spots[#spots + 1] = q.pos end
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
		local floors = 0
		for _, g in ipairs(nodes) do
			if g.floor then
				floors = floors + 1
				if g.host.t ~= "dome" then bad_one("a way's floor", g) end
				if g.x >= hb.min.x and g.x <= hb.max.x and g.z >= hb.min.z and g.z <= hb.max.z and
						g.y + 1 >= hb.min.y and g.y + 1 <= hb.max.y then bad_one("the hall", g) end
				for _, q in ipairs(spots) do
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
					if in_box(b, g) then bad_one("a stairwell or a bridge", g) end
				end
			end
		end
		return bad, floors
	end
	return GC
end
