-- Round 91 lane PLACES fixture, part 1: the places of interest in the Nether's generator
-- (mods/MAPGEN/grug_mapgen/nether: layout.lua N.PLACE, plan_places, realize, bridge;
-- raster.lua writers.poi, writers.bone, the altar's node and light, the hall's glow;
-- proofs.lua P.places). On three real layouts built as main.lua builds them (every proof the
-- accept rule): 32 places, 4 a floor, the kinds and forms, the records CAST, MINIBOSS and the
-- game logic read, the creatures' spots on the nodes; each new proof bites (a broken copy
-- fails it); the altar's node by a writer id (air while ALTAR's node is not registered) and
-- its light; the new writers independent of the order chunks are written in.
--   luajit tools/r91_places/portable_test.lua <repo>
local repo = arg[1] or "."
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local P = dofile(dir .. "/proofs.lua")(R, Wk)

local failures = 0
local function check(ok, message)
	if ok then print("ok   " .. message) else failures = failures + 1; print("FAIL " .. message) end
end
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
local function copy(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = copy(x) end
	return o
end
local function has(rep, word)
	for _, f in ipairs(rep.failures) do
		if f:find(word, 1, true) then return true end
	end
	return false
end
local function sorted_keys(t)
	local ks = {}
	for k in pairs(t) do ks[#ks + 1] = k end
	table.sort(ks)
	return ks
end

-- ---- 1. three layouts, every proof the accept rule ----------------------------------------
local SEEDS = {{"12345", 0}, {"1", 1}, {"987654321", 7}}
local built = {}
local KINDS = {"geysers", "counting_house", "cathedral", "voices", "bone_bridge", "camp", "nest", "waystone"}
local FAMILIES = {latchstone = true, bankbreaker = true, stillvoice = true}
for _, sd in ipairs(SEEDS) do
	local last = {}
	local t0 = os.clock()
	local L, why = N.build(p, N.seed_text(sd[1], sd[2], 1), function(LL)
		local c = R.compile(LL, N.shape_box)
		local rep = P.run(LL, c, N.site_index(LL), {gas_reach = N.GAS_REACH})
		last.c, last.rep = c, rep
		if #rep.failures > 0 then return false, "proofs: " .. rep.failures[1] end
		return true
	end)
	local case = sd[1] .. "/" .. sd[2]
	if not L then
		check(false, ("layout %s: %s"):format(case, tostring(why)))
	else
		local by = N.site_index(L)
		built[#built + 1] = {L = L, c = last.c, by = by, case = case}
		local per, kinds, forms = {}, {}, {}
		for k = 1, #L.floors do per[k] = 0 end
		local held = {}
		for _, po in ipairs(L.placements.pois) do
			per[po.floor] = per[po.floor] + 1
			kinds[po.kind] = (kinds[po.kind] or 0) + 1
			forms[#forms + 1] = po.kind .. ":" .. po.form
			if po.boss then held[#held + 1] = po.boss .. "@" .. po.kind end
		end
		local four = true
		for k = 1, #L.floors do if per[k] ~= p.pois then four = false end end
		local kc = {}
		for _, k in ipairs(KINDS) do kc[#kc + 1] = k .. " " .. (kinds[k] or 0) end
		local fb = {}
		for _, f in ipairs(L.place_fallbacks) do fb[#fb + 1] = ("%d:%s>%s"):format(f.floor, f.wanted, tostring(f.took)) end
		local ct = last.rep.counts
		check(#last.rep.failures == 0 and #L.placements.pois == 32 and four, ("%s (attempt %d, %.1f s): %d " ..
			"places, %d a floor on every floor (%s); held by %s; fallbacks %s; the places' proofs: %d " ..
			"body walks from a way to a front cell, %d deck cells, %d pool surface cells"):format(case,
			L.attempt, os.clock() - t0, #L.placements.pois, p.pois, table.concat(kc, ", "),
			#held > 0 and table.concat(held, ", ") or "none", #fb > 0 and table.concat(fb, " ") or "none",
			ct.places_reach or 0, ct.places_deck or 0, ct.places_pool or 0))
	end
end
local first = built[1]
if not first then error(failures .. " failure(s)", 0) end

-- ---- 2. the records -------------------------------------------------------------------------
do
	local bad, n, fams, spots = {}, 0, {}, {}
	local function no(what) bad[#bad + 1] = what end
	for _, b in ipairs(built) do
		local L, c, by = b.L, b.c, b.by
		local ids = {}
		for _, po in ipairs(L.placements.pois) do
			n = n + 1
			local s = by[po.site]
			if ids[po.id] or po.id ~= "poi_" .. po.site then no("id " .. tostring(po.id)) end
			ids[po.id] = true
			local def = N.PLACE[po.kind]
			if not def then no("kind " .. tostring(po.kind)) else
				local okf = false
				for _, f in ipairs(def.forms) do if f == po.form then okf = true end end
				if not okf then no("form " .. po.kind .. ":" .. tostring(po.form)) end
			end
			if po.floor ~= s.k or not po.pos or not po.seed or not po.size then no("site fields of " .. po.id) end
			local ax, az = po.axis.x, po.axis.z
			if math.abs(ax) + math.abs(az) ~= 1 then no("axis of " .. po.id) end
			-- the kinds' spots
			local sp = po.spots
			local need = ({geysers = {"bloom", "vents", "refuges"}, counting_house = {"box", "audit"},
				cathedral = {"lectern", "statues", "living", "order"}, voices = {"stone"},
				bone_bridge = {"islet", "deck"}, camp = {"stash"}, nest = {"vents", "sacs"},
				waystone = {"stone"}})[po.kind] or {}
			for _, k in ipairs(need) do
				if sp[k] == nil then no(po.kind .. " without spots." .. k) end
				spots[po.kind .. "." .. k] = true
			end
			if po.kind == "geysers" and (not po.period or po.period < N.VENT_PERIOD[1] or po.period > N.VENT_PERIOD[2]) then
				no("geysers' period")
			end
			if po.kind == "cathedral" and (#sp.living < 2 or #sp.living > 4) then no("living statues " .. #sp.living) end
			if po.boss then
				local room = N.BOSS_ROOM[po.boss]
				if not room or not sp.boss or sp.boss.size ~= room[1] or sp.boss.rows ~= room[2] then
					no("the room of " .. tostring(po.boss))
				end
			end
			-- CAST's contract (nether-generator.md "What the cast reads"): each family on a
			-- walking cell with three rows clear, four over a Bankbreaker's, a Stillvoice's four
			-- sides dry walking ground, every creature of the place's own site
			for _, f in ipairs(po.creatures.families) do
				fams[f.family] = (fams[f.family] or 0) + 1
				if not FAMILIES[f.family] then no("family " .. tostring(f.family)) end
				local q = f.pos
				local g = Wk.region(c, {x = q.x - 1, y = q.y - 2, z = q.z - 1}, {x = q.x + 1, y = q.y + 4, z = q.z + 1})
				local rows = N.FAMILY_ROWS[f.family] or 3
				local clear = true
				for dy = 0, rows - 1 do
					if g.node(q.x, q.y + dy, q.z) ~= Wk.IDS.air then clear = false end
				end
				if not Wk.walk_cell(g, q.x, q.y, q.z) or not clear then no(f.family .. " at " .. q.x .. "," .. q.y .. "," .. q.z) end
				if f.facing and math.abs(f.facing.x) + math.abs(f.facing.z) ~= 1 then no("facing of " .. f.family) end
				if f.family == "stillvoice" then
					for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
						local wet = false
						for dy = -1, 1 do
							local id = g.node(q.x + d[1], q.y + dy - 1, q.z + d[2])
							if id == Wk.IDS.water or id == Wk.IDS.lava then wet = true end
						end
						if wet then no("a Stillvoice beside water or lava at " .. q.x .. "," .. q.z) end
					end
				end
			end
			for _, pk in ipairs(po.creatures.packs) do
				if not pk.size or not pk.notice or not pk.leash then no("pack fields of " .. po.id) end
			end
			-- the cavern holds no ordinary arrangement of its own
			for _, list in ipairs({L.placements.packs, L.placements.lurks}) do
				for _, q in ipairs(list) do if q.site == po.site then no("an ordinary creature in " .. po.id) end end
			end
		end
		-- the geysers' clouds are the vents', on the place's clock; the grotto has no others
		for _, gs in ipairs(L.placements.gas) do
			local s = by[gs.site]
			if s.place then
				if not gs.poi or gs.phase == nil or not gs.period or gs.radius ~= N.VENT_R then no("a geyser's cloud") end
			elseif gs.poi then
				no("a vent cloud outside its place")
			end
		end
	end
	local fk = {}
	for _, k in ipairs(sorted_keys(fams)) do fk[#fk + 1] = k .. " " .. fams[k] end
	check(#bad == 0, ("the %d records (three layouts): ids, kinds and forms, axes, every kind's spots (%d " ..
		"kinds of spot), the geysers' clocks (their clouds the vents' alone), 2 to 4 living statues, the " ..
		"mini-bosses' rooms; CAST's families (%s) on walking cells with their rows clear, a Stillvoice " ..
		"on dry ground; no ordinary pack or worm in a place's cavern%s"):format(n, #sorted_keys(spots),
		table.concat(fk, ", "), #bad > 0 and (": " .. table.concat(bad, "; ", 1, math.min(6, #bad))) or ""))
end

-- ---- 3. the altar's node: a writer id, air while ALTAR's node is not registered; its light --
do
	local L, c = first.L, first.c
	local A = L.arena
	local function ids_for(registered)
		local cid = function(name) return ({["grug_nether:tithe_altar"] = 501})[name] or 400 end
		local out, levels = R.place_ids(registered, cid, 126)
		return out, levels
	end
	local with, lv_with = ids_for({["grug_nether:tithe_altar"] = {light_source = 9}})
	local without, lv_without = ids_for({})
	local IDS = {}
	for k, v in pairs(Wk.IDS) do IDS[k] = v end
	IDS.glow = 9
	local function at_node(place_ids)
		local ids = {}
		for k, v in pairs(IDS) do ids[k] = v end
		for k, v in pairs(place_ids) do ids[k] = v end
		local d = {}
		local q = A.node
		R.write(c, ids, q, q, d, nil, q, q)
		return d[1]
	end
	-- its light: the altar a source of its level that passes light (its own cell lit too), as
	-- a plain spread from it over the hall's nodes
	-- (the window reaches the crown: the altar lies 14 from it since Round 91.1, 11 before)
	local q = A.node
	local e0 = {x = q.x - 15, y = q.y - 6, z = q.z - 15}
	local e1 = {x = q.x + 15, y = q.y + 8, z = q.z + 15}
	local light, base = {}, {}
	R.light(c, 13, e0, e1, light, e0, e1, N.GLOW_LIGHT, nil, lv_with)
	R.light(c, 13, e0, e1, base, e0, e1, N.GLOW_LIGHT)
	-- (the reference over a box grown by the altar's reach: a path may leave the window)
	local g0 = {x = e0.x - 9, y = e0.y - 9, z = e0.z - 9}
	local g1 = {x = e1.x + 9, y = e1.y + 9, z = e1.z + 9}
	local g = Wk.region(c, g0, g1)
	local passes = {[Wk.IDS.air] = true, [Wk.IDS.lava] = true, [Wk.IDS.stair] = true, [Wk.IDS.water] = true,
		[Wk.IDS.slab] = true, [Wk.IDS.outer] = true, [Wk.DECOR] = true}
	local val, qq, head, tail = {}, {}, 1, 1
	local start = g.idx(q.x, q.y, q.z)
	val[start], qq[1] = 9, {q.x, q.y, q.z}
	while head <= tail do
		local cq = qq[head]; head = head + 1
		local x, y, z = cq[1], cq[2], cq[3]
		local v = val[g.idx(x, y, z)] - 1
		if v > 0 then
			for _, d in ipairs({{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}}) do
				local nx, ny, nz = x + d[1], y + d[2], z + d[3]
				local j = g.idx(nx, ny, nz)
				if j and passes[g.node(nx, ny, nz)] and (val[j] or 0) < v then
					val[j] = v; tail = tail + 1; qq[tail] = {nx, ny, nz}
				end
			end
		end
	end
	local sx, sxy = e1.x - e0.x + 1, (e1.x - e0.x + 1) * (e1.y - e0.y + 1)
	local function idx(x, y, z) return (z - e0.z) * sxy + (y - e0.y) * sx + (x - e0.x) + 1 end
	local wrong, raised = 0, 0
	for z = e0.z, e1.z do
		for y = e0.y, e1.y do
			for x = e0.x, e1.x do
				local i = idx(x, y, z)
				local want = math.max(base[i] or 0, (val[g.idx(x, y, z)] or 0) * 17)
				if light[i] ~= want then wrong = wrong + 1 end
				if light[i] > (base[i] or 0) then raised = raised + 1 end
			end
		end
	end
	local crown = idx(A.centre.x, A.centre.y + 2, A.centre.z)
	check(at_node(with) == 501 and at_node(without) == 126 and lv_with.altar == 9 and lv_without.altar == nil and
		wrong == 0 and raised > 50, ("the altar's node at altar.node: the writer's id for " ..
		"grug_nether:tithe_altar where it is registered (%s), air where not (%s); with a light_source of 9 " ..
		"it is a source of the band's light (R.light): %d nodes lit brighter, %d differ from a plain " ..
		"spread from it; the crown reads %d"):format(tostring(at_node(with)), tostring(at_node(without)),
		raised, wrong, math.floor(light[crown] / 17)))
end

-- ---- 4. each new proof bites ------------------------------------------------------------------
local function proofs_of(layout, only)
	local cc = R.compile(layout, N.shape_box)
	return P.run(layout, cc, N.site_index(layout), {skip_floors = true, limit = 100000, only = only,
		gas_reach = N.GAS_REACH})
end
local PLACES = {places = true}
do
	local L = first.L
	local t0 = os.clock()
	check(#proofs_of(L, PLACES).failures == 0, ("the layout itself passes the places' proofs alone (%.1f s)"):format(
		os.clock() - t0))
	local function find(LL, kind, pred)
		for _, po in ipairs(LL.placements.pois) do
			if po.kind == kind and (not pred or pred(po)) then return po end
		end
	end
	local function poi_shape(LL, site)
		for _, sh in ipairs(LL.shapes) do if sh.t == "poi" and sh.site == site then return sh end end
	end
	-- an interactable's front cell blocked by a crate; the interactable itself gone
	local B1 = copy(L)
	local h1 = find(B1, "counting_house")
	local f = h1.spots.box.front
	B1.shapes[#B1.shapes + 1] = {t = "box", owners = {h1.site}, kind = "crate", x1 = f.x, x2 = f.x, z1 = f.z, z2 = f.z,
		y1 = f.y, y2 = f.y}
	local B2 = copy(L)
	local h2 = find(B2, "counting_house")
	local sh2 = poi_shape(B2, h2.site)
	local keep = {}
	for i = 1, #sh2.cells, 5 do
		if sh2.cells[i + 3] ~= "strongbox" then
			for j = 0, 4 do keep[#keep + 1] = sh2.cells[i + j] end
		end
	end
	sh2.cells = keep
	check(has(proofs_of(B1, PLACES), "front cell") and has(proofs_of(B2, PLACES), "does not stand"),
		"a crate on the strongbox's front cell, a strongbox gone fail the places' proof")
	-- a wall across the place between its ways and its head: the body's reach
	local B3 = copy(L)
	local h3 = find(B3, "counting_house")
	local f3 = h3.spots.box.front
	B3.shapes[#B3.shapes + 1] = {t = "box", owners = {h3.site}, kind = "brimstone", x1 = f3.x - 2,
		x2 = f3.x + 2, z1 = f3.z - 2, z2 = f3.z + 2, y1 = f3.y + 2, y2 = f3.y + 2}
	-- (a roof two rows over the front cell: the body, three high, no longer gets there)
	check(has(proofs_of(B3, PLACES), "the body cannot walk"), "a roof two rows over the strongbox's front cell fails the reach proof")
	-- two geysers' vents linked; a refuge in a cloud
	local B4 = copy(L)
	local g4 = find(B4, "geysers")
	if g4 then
		local v1, v2 = g4.spots.vents[1], g4.spots.vents[2]
		v2.x, v2.y, v2.z = v1.x + 3, v1.y, v1.z
		local B5 = copy(L)
		local g5 = find(B5, "geysers")
		local r5 = g5.spots.refuges[1]
		r5.x, r5.y, r5.z = g5.spots.vents[1].x + 1, g5.spots.vents[1].y, g5.spots.vents[1].z
		check(has(proofs_of(B4, PLACES), "linked") and has(proofs_of(B5, PLACES), "cloud"),
			"two vents three nodes apart, a refuge beside a vent fail the geysers' proof")
	else
		check(false, "the first layout has no Sulphur Geysers")
	end
	-- a pool's bank cut away (its water can flow)
	local v6 = find(L, "voices")
	if v6 then
		local B6 = copy(L)
		local sh6 = poi_shape(B6, v6.site)
		local wx, wy, wz
		for i = 1, #sh6.cells, 5 do
			if sh6.cells[i + 3] == "water" and not wx then wx, wy, wz = sh6.cells[i], sh6.cells[i + 1], sh6.cells[i + 2] end
		end
		-- (air under the water: it flows down)
		B6.shapes[#B6.shapes + 1] = {t = "box", owners = {v6.site}, kind = "air", x1 = wx, x2 = wx, z1 = wz, z2 = wz,
			y1 = wy - 1, y2 = wy - 1}
		check(has(proofs_of(B6, PLACES), "can flow"), "a Hall of Voices' pool with air under its water fails the pool proof")
	else
		check(false, "the first layout has no Hall of Voices")
	end
	-- a Bone Bridge without its rails; a living statue's cell blocked; a mini-boss's room
	local B7 = copy(L)
	local kept = {}
	for _, sh in ipairs(B7.shapes) do if sh.t ~= "bone" then kept[#kept + 1] = sh end end
	-- (the glow's hosts by index: renumber them)
	local old = {}
	for i, sh in ipairs(B7.shapes) do old[sh] = i end
	local new = {}
	for i, sh in ipairs(kept) do new[old[sh]] = i end
	for _, sh in ipairs(kept) do if sh.t == "glow" then sh.of = new[sh.of] end end
	B7.shapes = kept
	check(has(proofs_of(B7, PLACES), "a fall into the chasm"), "a Bone Bridge without its rails fails the bridge proof (a lethal fall)")
	local B8 = copy(L)
	local c8 = find(B8, "cathedral")
	local st = c8.spots.statues[c8.spots.living[1]]
	B8.shapes[#B8.shapes + 1] = {t = "box", owners = {c8.site}, kind = "crate", x1 = st.x, x2 = st.x, z1 = st.z,
		z2 = st.z, y1 = st.y + 1, y2 = st.y + 1}
	check(has(proofs_of(B8, PLACES), "living statue"), "a living statue's cell without its rows clear fails the statues proof")
	local B9 = copy(L)
	local h9 = find(B9, "cathedral", function(po) return po.boss ~= nil end) or find(B9, "bone_bridge",
		function(po) return po.boss ~= nil end) or find(B9, "voices", function(po) return po.boss ~= nil end) or
		find(B9, "nest", function(po) return po.boss ~= nil end)
	if h9 then
		local rb = h9.spots.boss
		B9.shapes[#B9.shapes + 1] = {t = "box", owners = {h9.site}, kind = "crate", x1 = rb.x + 1, x2 = rb.x + 1,
			z1 = rb.z, z2 = rb.z, y1 = rb.y, y2 = rb.y}
		check(has(proofs_of(B9, PLACES), "room"), ("a crate in the %s's room fails the room proof"):format(h9.boss))
	else
		check(false, "the first layout has no place a mini-boss holds")
	end
	-- a nest's vent by the arrival hall (a new worm there): the calm proof
	local B10 = copy(L)
	local n10 = find(B10, "nest")
	local zc = B10.calm.zone
	n10.spots.vents[1] = {x = zc.x2 + 5, y = zc.y1, z = zc.z1}
	check(has(proofs_of(B10, {calm = true}), "calm: place's worm"), "a nest's vent five nodes off the hall's doorways fails the calm proof")
	-- every way into the beach reaches its return point (HALL's review L1): a wall round one mouth
	local B11 = copy(L)
	local A = B11.arena
	local by11 = N.site_index(B11)
	local way
	for _, w in ipairs(B11.ways) do if (w.a == A.site or w.b == A.site) and not way then way = w end end
	local q = Wk.anchor(B11, by11, way, A.site, 6)
	B11.shapes[#B11.shapes + 1] = {t = "box", owners = {A.site}, kind = "brimstone", x1 = q.x - 4, x2 = q.x + 4,
		z1 = q.z - 4, z2 = q.z + 4, y1 = q.y - 2, y2 = q.y + 4}
	check(has(proofs_of(B11, {arena = true}), "return point"), "a way's mouth walled off from the beach's return point fails the arena proof")
	-- a glowing floor node of the plateau moved onto the path (the user's word of 2026-12-01:
	-- a few in the plateau's floor, never on the path, shelves, landing or by the altar)
	local B13 = copy(L)
	B13.arena.glow[1] = copy(B13.arena.path[5])
	check(has(proofs_of(B13, {arena = true}), "plateau's glowing cell") and #L.arena.glow == #N.HALL.FLOOR_GLOW,
		("the plateau's %d glowing floor cells (altar.glow) stated by the arena proof: one on the path fails it"):format(
		#L.arena.glow))
	-- the altar's cell without its node
	local B12 = copy(L)
	for _, sh in ipairs(B12.shapes) do if sh.t == "arena" then sh.altar = nil end end
	check(has(proofs_of(B12, {arena = true}), "altar's cell"), "the altar's cell without its node fails the arena proof")
	-- (fix round 1, the generator's review M1) the strongroom's counter with a gap of its own
	-- cut beside a wall's end: the walker reaches the strongbox past the counter
	local B14 = copy(L)
	local h14 = find(B14, "counting_house", function(po) return po.spots.gap ~= nil end)
	if h14 then
		local sh14 = poi_shape(B14, h14.site)
		local gy = h14.spots.gap[1].y
		local gap = {}
		for _, q in ipairs(h14.spots.gap) do gap[q.x .. "," .. q.z] = true end
		-- (the counter's cell nearest the gap but three nodes off it: inside the cavern)
		local cx, cz, best
		local g1 = h14.spots.gap[1]
		local cells = sh14.fills[1].cells
		for i = 1, #cells, 2 do
			local x, z = cells[i], cells[i + 1]
			local near = false
			for dx = -3, 3 do for dz = -3, 3 do if gap[(x + dx) .. "," .. (z + dz)] then near = true end end end
			local d = math.abs(x - g1.x) + math.abs(z - g1.z)
			if not near and (not best or d < best) then cx, cz, best = x, z, d end
		end
		-- (a two-wide breach, as the gap: the walker's moves)
		local ax14, az14 = h14.axis.x, h14.axis.z
		B14.shapes[#B14.shapes + 1] = {t = "box", owners = {h14.site}, kind = "air",
			x1 = math.min(cx, cx - az14), x2 = math.max(cx, cx - az14), z1 = math.min(cz, cz + ax14),
			z2 = math.max(cz, cz + ax14), y1 = gy, y2 = gy + 1}
		check(has(proofs_of(B14, PLACES), "past the counter"), ("a breach in the strongroom's counter at %d,%d " ..
			"fails the vault proof (the strongbox reached only through the counter's gap)"):format(cx, cz))
	else
		check(false, "the first layout has no strongroom")
	end
	-- (review L2) CAST's headroom: a roof in a Bankbreaker's fourth row; the held mini-boss by
	-- the hall's doorways (calm)
	local B15 = copy(L)
	local bb
	for _, po in ipairs(B15.placements.pois) do
		for _, f in ipairs(po.creatures.families) do if f.family == "bankbreaker" and not bb then bb = {po = po, f = f} end end
	end
	B15.shapes[#B15.shapes + 1] = {t = "box", owners = {bb.po.site}, kind = "brimstone", x1 = bb.f.pos.x,
		x2 = bb.f.pos.x, z1 = bb.f.pos.z, z2 = bb.f.pos.z, y1 = bb.f.pos.y + 3, y2 = bb.f.pos.y + 3}
	local B16 = copy(L)
	local h16 = find(B16, "cathedral", function(po) return po.boss ~= nil end) or find(B16, "voices",
		function(po) return po.boss ~= nil end) or find(B16, "nest", function(po) return po.boss ~= nil end) or
		find(B16, "bone_bridge", function(po) return po.boss ~= nil end)
	local zc16 = B16.calm.zone
	h16.spots.boss.x, h16.spots.boss.y, h16.spots.boss.z = zc16.x2 + 8, zc16.y1, zc16.z1
	local same = true
	for k, v in pairs(N.FAMILY_ROWS) do if P.FAMILY_ROWS[k] ~= v then same = false end end
	check(same and has(proofs_of(B15, PLACES), "rows clear") and has(proofs_of(B16, {calm = true}), "calm: held mini-boss"),
		"a roof in a Bankbreaker's fourth row fails the families' proof (P.FAMILY_ROWS = N.FAMILY_ROWS); a held " ..
		"mini-boss eight nodes off the hall's doorways fails the calm proof")
	-- (the user's word of 2026-12-01) the places' glowing floor: none where one must stand
	-- (tools/r90_gen/glow_check.lua on the nodes); one moved onto the strongbox's front cell
	-- fails it
	local GC = dofile(repo .. "/tools/r90_gen/glow_check.lua")(N, R, Wk)
	local c0 = R.compile(L, N.shape_box)
	local nodes0 = GC.nodes(L, c0)
	local bad0, floors0 = GC.bad_floors(L, nodes0, c0)
	local per, few = {}, {}
	for _, po in ipairs(L.placements.pois) do
		local n = #(po.spots.glow or {})
		per[po.kind] = (per[po.kind] or 0) + n
		-- (a nest the Cradleback holds may have none: her room takes its centre, where a nest's
		-- glow lies; Round 91 SHAPE's layout of 12345/0 has one)
		if po.kind ~= "bone_bridge" and n < 1 and not (po.kind == "nest" and po.boss) then few[#few + 1] = po.kind end
	end
	local B17 = copy(L)
	local h17 = find(B17, "counting_house")
	local sh17 = poi_shape(B17, h17.site)
	local f17 = h17.spots.box.front
	for _, v in ipairs({f17.x, f17.y - 1, f17.z, "glow", 0}) do sh17.cells[#sh17.cells + 1] = v end
	sh17.lights = sh17.lights or {}
	sh17.lights[#sh17.lights + 1] = {x = f17.x, y = f17.y - 1, z = f17.z, kind = "glow"}
	local c17 = R.compile(B17, N.shape_box)
	local bad17 = GC.bad_floors(B17, GC.nodes(B17, c17), c17)
	local spot17 = false
	for _, b in ipairs(bad17) do if b:find("a place's spot", 1, true) then spot17 = true end end
	local pk = {}
	for _, k in ipairs(sorted_keys(per)) do pk[#pk + 1] = k .. " " .. per[k] end
	check(#bad0 == 0 and #few == 0 and spot17, ("the glowing floor of %s: %d nodes a player can stand on, none " ..
		"where one must stand%s; the places' own (%s), every place but a Bone Bridge with some%s; one on the " ..
		"strongbox's front cell fails the check"):format(first.case, floors0, bad0[1] and (" (" .. bad0[1] .. ")") or "",
		table.concat(pk, ", "), #few > 0 and (" (not: " .. table.concat(few, " ") .. ")") or ""))
end

-- ---- 5. walk data: a plinth's top is a walking cell nobody steps up onto ------------------
do
	local L, c = first.L, first.c
	local po
	for _, q in ipairs(L.placements.pois) do if q.kind == "cathedral" and not po then po = q end end
	local st = po.spots.statues[po.spots.living[1]]
	local g = Wk.region(c, {x = st.x - 2, y = st.y - 3, z = st.z - 2}, {x = st.x + 2, y = st.y + 4, z = st.z + 2})
	local up = 0
	for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
		for _, mv in ipairs(Wk.player_moves(g, st.x + d[1], st.y - 1, st.z + d[2])) do
			if mv[1] == st.x and mv[3] == st.z then up = up + 1 end
		end
	end
	local down = #Wk.player_moves(g, st.x, st.y, st.z)
	check(Wk.walk_cell(g, st.x, st.y, st.z) and g.node(st.x, st.y - 1, st.z) == Wk.PLINTH and up == 0 and down > 0,
		("a living statue's cell over its plinth is a walking cell (its stone's feet, MODEL: the cell's centre " ..
		"less 0.5), no walker steps up onto it from the floor (%d moves), one steps down from it (%d)"):format(up, down))
end

-- ---- 6. the new writers in any order of chunks -------------------------------------------
do
	local L, c = first.L, first.c
	local IDS = {}
	for k, v in pairs(Wk.IDS) do IDS[k] = v end
	local kinds = sorted_keys(R.PLACE_KINDS)
	for i, k in ipairs(kinds) do IDS[k] = 19 + i end
	local diff, boxes, nodes = 0, 0, {}
	for _, sh in ipairs(L.shapes) do
		if sh.t == "poi" or sh.t == "bone" then
			boxes = boxes + 1
			local e0 = {x = sh.x1 - 2, y = sh.y1 - 2, z = sh.z1 - 2}
			local e1 = {x = sh.x2 + 2, y = sh.y2 + 2, z = sh.z2 + 2}
			local whole, parts = {}, {}
			R.write(c, IDS, e0, e1, whole, nil, e0, e1)
			local mx, mz = math.floor((e0.x + e1.x) / 2), math.floor((e0.z + e1.z) / 2)
			for _, w in ipairs({{e0.x, mx, e0.z, mz}, {mx + 1, e1.x, e0.z, mz}, {e0.x, mx, mz + 1, e1.z},
					{mx + 1, e1.x, mz + 1, e1.z}}) do
				R.write(c, IDS, e0, e1, parts, nil, {x = w[1], y = e0.y, z = w[3]}, {x = w[2], y = e1.y, z = w[4]})
			end
			for i = 1, #whole do
				if whole[i] ~= parts[i] then diff = diff + 1 end
				local id = whole[i]
				if id and id >= 20 then nodes[id] = (nodes[id] or 0) + 1 end
			end
		end
	end
	local nk = {}
	for i, k in ipairs(kinds) do
		if nodes[19 + i] then nk[#nk + 1] = k .. " " .. nodes[19 + i] end
	end
	check(diff == 0 and boxes >= 32, ("every place's " ..
		"nodes (%d shapes) the same written whole or in four quarters (%d differ): %s"):format(boxes, diff,
		table.concat(nk, ", ")))
end

-- ---- 7. the places' game logic (part 2, tools/r91_places/logic.lua) ------------------------
dofile(repo .. "/tools/r91_places/logic.lua")(repo, first.L, check)

if failures > 0 then error(failures .. " failure(s)", 0) end
print("all passed")
