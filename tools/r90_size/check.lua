-- Round 90 lane SIZE, part B: the Nether's seed check. For world seeds x Nether records at
-- the shipped size (or a size of sizes.lua): the layout's attempts (with every proof as the
-- accept rule, as main.lua builds it), every proof's result, the costs (build, proofs,
-- payload) and the placements (every cavern occupied, by arrangement and spot, the pack
-- sizes, the mini-boss sites and places of interest per floor, same arrangements side by
-- side), and the glowing rock a player can stand on where one must stand (GEN2,
-- tools/r90_gen/glow_check.lua: none); the altar's long hall (Round 91 HALL): its footprint,
-- its ways in, the nearest other walking cell to its plateau and the creatures' margin; its
-- natural walls and vault and what must hold with them (Round 91 SHAPE,
-- tools/r91_shape/hall_check.lua), the strongrooms (SHAPE: one a layout where a cavern allows
-- it). One JSON object per layout to out.json (appended), a line per layout to stdout.
--   luajit tools/r90_size/check.lua <repo> <first> <last> [out.json] [size]
--   luajit tools/r90_size/check.lua <repo> specs <seed/record,...> [out.json] [size]
-- Layout i (from 1): world seed 1000 + 7919 * ceil(i / 5), record (i - 1) % 5: five records
-- per world seed; or the layouts named (`specs`).
local repo, first, last, out_path, size_name = arg[1], tonumber(arg[2]), tonumber(arg[3]), arg[4],
	arg[5]
local specs
if arg[2] == "specs" then
	specs = {}
	for sp in arg[3]:gmatch("[^,]+") do specs[#specs + 1] = sp end
	first, last = 1, #specs
end
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local P = dofile(dir .. "/proofs.lua")(R, Wk)
-- (Round 90 GEN2) the glowing rock a player can stand on, never where one must stand
local GC = dofile(repo .. "/tools/r90_gen/glow_check.lua")(N, R, Wk)
-- (Round 91 SHAPE) the altar's hall's natural walls and vault, and what must hold with them
local HC = dofile(repo .. "/tools/r91_shape/hall_check.lua")(N, R, Wk)
local o = {level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)}
if size_name then
	for k, v in pairs(assert(dofile(repo .. "/tools/r90_size/sizes.lua")[size_name])) do o[k] = v end
end
local p = N.params(o)
local floor = math.floor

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
local function json(v)
	local t = type(v)
	if t == "number" then
		return v == floor(v) and ("%d"):format(v) or ("%.3f"):format(v)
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
	for k in pairs(v) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do
		parts[#parts + 1] = ("%q:%s"):format(k, json(v[k] ~= nil and v[k] or v[tonumber(k)]))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end
local function bump(t, k, n) t[k] = (t[k] or 0) + (n or 1) end

local out = out_path and io.open(out_path, "a")
for i = first, last do
	local seed, record = tostring(1000 + 7919 * math.ceil(i / 5)), (i - 1) % 5
	if specs then
		seed, record = specs[i]:match("^(.-)/(%d+)$")
		record = tonumber(record)
	end
	local res = {case = seed .. "/" .. record}
	local t_proofs, proof_runs, last_rep = 0, 0, nil
	local t0 = os.clock()
	local L, why = N.build(p, N.seed_text(seed, record, 1), function(layout)
		local t1 = os.clock()
		local c = R.compile(layout, N.shape_box)
		local rep = P.run(layout, c, N.site_index(layout), {gas_reach = N.GAS_REACH})
		t_proofs, proof_runs, last_rep = t_proofs + os.clock() - t1, proof_runs + 1, rep
		if #rep.failures > 0 then return false, "proofs: " .. table.concat(rep.failures, "; ", 1, math.min(5, #rep.failures)) end
		return true
	end)
	res.t_total = os.clock() - t0
	res.t_proofs, res.proof_runs = t_proofs, proof_runs
	if not L then
		res.failed = why
	else
		res.attempt, res.rejected = L.attempt, L.rejected
		res.t_build = res.t_total - t_proofs
		res.payload = #table.concat(ser(L, {}))
		res.counts = last_rep.counts
		local by = N.site_index(L)
		local PL = L.placements
		local arr, spots, sizes, per = {}, {}, {}, {}
		for k = 1, p.floors do per[k] = {caverns = 0, packs = 0, lurks = 0, bosses = 0, pois = 0} end
		local held = {}
		for _, s in ipairs(L.sites) do
			if s.kind ~= "gallery" and s.kind ~= "hall" then
				per[s.k].caverns = per[s.k].caverns + 1
				bump(arr, (s.altar and "altar" or s.type) .. ":" .. tostring(s.arrangement))
			end
		end
		for _, pk in ipairs(PL.packs) do
			bump(sizes, tostring(pk.size)); bump(spots, "pack:" .. pk.spot)
			bump(per[by[pk.site].k], "packs"); held[pk.site] = true
		end
		for _, lk in ipairs(PL.lurks) do
			local s = by[lk.site]
			local whole = lk.place.r == s.reach and lk.place.x == s.x and lk.place.z == s.z
			bump(spots, "worm:" .. lk.spot .. (whole and ":whole" or ":part"))
			bump(per[s.k], "lurks"); held[lk.site] = true
		end
		for _, b in ipairs(PL.bosses) do bump(per[by[b.site].k], "bosses"); held[b.site] = true end
		-- (Round 91 PLACES: a place's own creatures hold its cavern; its kinds, forms, the
		-- mini-boss families holding one, the slots another kind took)
		local poi_kinds, poi_forms, poi_held = {}, {}, {}
		for _, po in ipairs(PL.pois) do
			bump(per[by[po.site].k], "pois"); bump(poi_kinds, po.kind); bump(poi_forms, po.kind .. ":" .. po.form)
			if po.boss then bump(poi_held, po.boss) end
			local cr = po.creatures or {}
			if #(cr.packs or {}) + #(cr.lurks or {}) + #(cr.families or {}) > 0 then held[po.site] = true end
		end
		res.poi_forms, res.poi_held = poi_forms, poi_held
		res.poi_fallbacks = {}
		for _, f in ipairs(L.place_fallbacks or {}) do
			res.poi_fallbacks[#res.poi_fallbacks + 1] = ("%d:%s>%s"):format(f.floor, f.wanted, tostring(f.took))
		end
		-- the exceptions to "a pack at the centre", by kind
		local exc = {}
		for _, s in ipairs(L.sites) do
			if s.kind == "altar" then
				bump(exc, "the altar's hall: none (Yokehorn's)")
			elseif s.kind ~= "gallery" and s.kind ~= "hall" then
				if s.arrangement == "place" then bump(exc, "a place of interest: its own creatures")
				elseif s.arrangement == "boss" then bump(exc, "mini-boss site")
				elseif s.type == "poison_lake" or s.type == "lava_lake" then
					bump(exc, s.altar and "altar lake: worms on the shore" or
						(s.type == "lava_lake" and "lava lake: a worm on the island" or "poison lake: worms on the shore"))
				elseif s.type == "statue_gallery" then bump(exc, "statue gallery: worms")
				elseif s.channel and s.arrangement:find("pack") then bump(exc, "lava through it: the pack on the bank")
				elseif s.arrangement == "worm" and s.type ~= "chasm" and s.type ~= "plain" then
					bump(exc, "a drop's hole: one worm clear of it")
				end
			end
		end
		local same, same_names, ways = 0, 0, 0
		local sig = {}
		for _, pk in ipairs(PL.packs) do sig[pk.site] = pk.size end
		for _, w in ipairs(L.ways) do
			local a, b = by[w.a], by[w.b]
			if a.arrangement and b.arrangement and a.arrangement ~= "boss" then
				ways = ways + 1
				if a.arrangement == b.arrangement then
					same_names = same_names + 1
					if sig[a.id] == sig[b.id] then same = same + 1 end
				end
			end
		end
		local empty = 0
		for _, s in ipairs(L.sites) do
			if s.kind ~= "gallery" and s.kind ~= "hall" and s.kind ~= "altar" and not held[s.id] then
				empty = empty + 1
			end
		end
		res.arrangements, res.spots, res.pack_sizes, res.per_floor = arr, spots, sizes, per
		res.exceptions, res.poi_kinds, res.empty = exc, poi_kinds, empty
		res.same_side_by_side, res.same_name_side_by_side, res.ways_between_caverns = same, same_names, ways
		res.packs, res.lurks, res.bosses, res.pois = #PL.packs, #PL.lurks, #PL.bosses, #PL.pois
		res.failures = last_rep.failures
		local cc = R.compile(L, N.shape_box)
		local nodes = GC.nodes(L, cc)
		local bad, floors = GC.bad_floors(L, nodes, cc)
		res.glow = {nodes = #nodes, floors = floors, bad = #bad, first_bad = bad[1]}
		-- (Round 91 HALL) the altar's hall: its footprint along and across its axis (the
		-- beach's outline to the pool's far wall), the ways into it, the proofs' margins
		local A = L.arena
		if A then
			local beach
			for _, sh in ipairs(L.shapes) do
				if sh.t == "dome" and sh.owners[1] == A.site then beach = sh end
			end
			local h = {x = A.centre.x, z = A.centre.z, ax = A.axis.x, az = A.axis.z}
			-- (the pool's far wall and widest point as its natural outline draws it, SHAPE)
			local arena
			for _, sh in ipairs(L.shapes) do if sh.t == "arena" then arena = sh end end
			local u_lo, u_hi, v_hi = 0, 0, 0
			for v = -N.HALL.POOL_HI, N.HALL.POOL_HI do
				for u = -N.HALL.POOL_HI, N.HALL.POOL_HI do
					if R.arena_inside(arena, u, v) then u_hi, v_hi = math.max(u_hi, u), math.max(v_hi, math.abs(v)) end
				end
			end
			for z = beach.z - beach.reach, beach.z + beach.reach do
				for x = beach.x - beach.reach, beach.x + beach.reach do
					if R.dome_column(beach, x, z) then
						local u, v = N.hall_uv(h, x, z)
						u_lo, v_hi = math.min(u_lo, u), math.max(v_hi, math.abs(v))
					end
				end
			end
			local ways = 0
			for _, w in ipairs(L.ways) do
				if w.a == A.site or w.b == A.site then ways = ways + 1 end
			end
			local ct = res.counts
			res.arena = {length = u_hi - u_lo + 1, width = 2 * v_hi + 1, ways = ways,
				floor = by[A.site].k, reach_min = (ct.arena_reach_min or 1e9) < 1e9 and ct.arena_reach_min or -1,
				creature_margin = ct.arena_creature_margin, lava = ct.arena_lava, exits = ct.arena_exits,
				plateau = ct.arena_plateau}
			-- (Round 91 SHAPE: tools/r91_shape/hall_check.lua on the nodes)
			local hc = HC.check(L, cc)
			res.shape = {ok = hc.ok, natural = hc.natural, holds = hc.holds, pool_lo = hc.pool_lo,
				pool_hi = hc.pool_hi, walls = hc.walls, teeth = hc.teeth, low = hc.low, ledges = hc.ledges,
				low_room = hc.low_room, room_min = hc.room_min, blocked = hc.blocked, lines = hc.lines,
				grid_bad = hc.grid_bad, text = hc.text, clamped = R.arena_geo(arena).clamped,
				teeth_columns = R.arena_geo(arena).teeth}
		end
		-- (Round 91 SHAPE: a strongroom in every layout where a cavern allows it)
		res.strongrooms = poi_forms["counting_house:strongroom"] or 0
	end
	if out then out:write(json(res), "\n"); out:flush() end
	if res.failed then
		print(("%s FAILED after %d proof runs: %s"):format(res.case, proof_runs, res.failed:sub(1, 400)))
	else
		print(("%s att %d: %d caverns (%d empty), %d packs, %d worms, %d mini-boss sites, %d places, " ..
			"lava way %d ways %d forks, build %.1fs proofs %.1fs (%d runs), payload %d"):format(res.case,
			res.attempt, res.counts.caverns or 0, res.empty, res.packs, res.lurks, res.bosses, res.pois,
			res.counts.lava_path or -1, res.counts.lava_forks or -1, res.t_build, t_proofs, proof_runs,
			res.payload))
		for _, r in ipairs(res.rejected or {}) do print("  rejected: " .. r:sub(1, 300)) end
		do
			local ks = {}
			for k in pairs(res.poi_kinds) do ks[#ks + 1] = k end
			table.sort(ks)
			local parts = {}
			for _, k in ipairs(ks) do parts[#parts + 1] = k .. " " .. res.poi_kinds[k] end
			local hs = {}
			for k, v in pairs(res.poi_held) do hs[#hs + 1] = k .. " " .. v end
			table.sort(hs)
			print(("  places: %s; held by %s; fallbacks %s"):format(table.concat(parts, ", "),
				#hs > 0 and table.concat(hs, ", ") or "none",
				#res.poi_fallbacks > 0 and table.concat(res.poi_fallbacks, " ") or "none"))
		end
		print(("  glow: %d nodes, %d a player can stand on, %d where one must stand%s"):format(
			res.glow.nodes, res.glow.floors, res.glow.bad, res.glow.first_bad and (" (" .. res.glow.first_bad .. ")") or ""))
		local a = res.arena
		if a then
			print(("  altar's hall: %d x %d nodes, %d ways in (all at the beach), nearest other walking " ..
				"cell %.1f from the plateau, creatures' margin %.1f, %d lava cells, %d exits"):format(a.length,
				a.width, a.ways, a.reach_min, a.creature_margin, a.lava, a.exits))
		end
		if res.shape then
			print(("  the hall's shape %s: %s; %d columns raised to the design's roof, %d under teeth"):format(
				res.shape.ok and "ok" or "FAILS", res.shape.text, res.shape.clamped, res.shape.teeth_columns))
		end
		print(("  strongrooms %d of %d counting houses"):format(res.strongrooms, res.poi_kinds.counting_house or 0))
	end
end
if out then out:close() end
