-- Round 90 lane SIZE, part B: the Nether's seed check. For world seeds x Nether records at
-- the shipped size (or a size of sizes.lua): the layout's attempts (with every proof as the
-- accept rule, as main.lua builds it), every proof's result, the costs (build, proofs,
-- payload) and the placements (every cavern occupied, by arrangement and spot, the pack
-- sizes, the mini-boss sites and places of interest per floor, same arrangements side by
-- side), and the glowing rock a player can stand on where one must stand (GEN2,
-- tools/r90_gen/glow_check.lua: none). One JSON object per layout to out.json (appended), a
-- line per layout to stdout.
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
local o = {level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)}
if size_name then
	for k, v in pairs(assert(dofile(repo .. "/tools/r90_size/sizes.lua")[size_name])) do o[k] = v end
end
local p = N.params(o)
local floor = math.floor

local function ser(v, out)
	local t = type(v)
	if t == "number" then
		out[#out + 1] = v == floor(v) and tostring(v) or ("%.17g"):format(v)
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
		local poi_kinds = {}
		for _, po in ipairs(PL.pois) do bump(per[by[po.site].k], "pois"); bump(poi_kinds, po.kind) end
		-- the exceptions to "a pack at the centre", by kind
		local exc = {}
		for _, s in ipairs(L.sites) do
			if s.kind ~= "gallery" and s.kind ~= "hall" then
				if s.arrangement == "boss" then bump(exc, "mini-boss site")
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
			if s.kind ~= "gallery" and s.kind ~= "hall" and not held[s.id] then empty = empty + 1 end
		end
		res.arrangements, res.spots, res.pack_sizes, res.per_floor = arr, spots, sizes, per
		res.exceptions, res.poi_kinds, res.empty = exc, poi_kinds, empty
		res.same_side_by_side, res.same_name_side_by_side, res.ways_between_caverns = same, same_names, ways
		res.packs, res.lurks, res.bosses, res.pois = #PL.packs, #PL.lurks, #PL.bosses, #PL.pois
		res.failures = last_rep.failures
		local nodes = GC.nodes(L, R.compile(L, N.shape_box))
		local bad, floors = GC.bad_floors(L, nodes)
		res.glow = {nodes = #nodes, floors = floors, bad = #bad, first_bad = bad[1]}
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
		print(("  glow: %d nodes, %d a player can stand on, %d where one must stand%s"):format(
			res.glow.nodes, res.glow.floors, res.glow.bad, res.glow.first_bad and (" (" .. res.glow.first_bad .. ")") or ""))
	end
end
if out then out:close() end
