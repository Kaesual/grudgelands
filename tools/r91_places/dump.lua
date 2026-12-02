-- Round 91 PLACES: every place of interest of real layouts in plan, for the plan-view page
-- (tools/r91_places/page.py). Per place: its cavern seen from above on the rasterizer's own
-- nodes (each column its topmost walking surface or what stands on it near the site's
-- height), its spots and creatures, and its record's measures.
--   luajit tools/r91_places/dump.lua <repo> <out.json> <seed/record> ...
local repo, out_path = arg[1], arg[2]
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local P = dofile(dir .. "/proofs.lua")(R, Wk)
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
local floor = math.floor

local IDS, CH = {}, {}
for k, v in pairs(Wk.IDS) do IDS[k] = v end
IDS.glow = 9
local kinds = {}
for k in pairs(R.PLACE_KINDS) do kinds[#kinds + 1] = k end
table.sort(kinds)
-- one character per kind of node (page.py colours them)
local SYM = {vent = "v", bone = "b", plinth = "P", statue = "S", statue_broken = "s", desk = "d", counter = "C",
	strongbox = "X", lectern = "T", bloom = "*", speaking_stone = "O", crate = "c", supply_pack = "$",
	standing_stone = "I", rail = "|", rib = "+", altar = "A", bedroll = "=", banner = "f", coin_heap = "o",
	fire_ring = "@"}
for i, k in ipairs(kinds) do IDS[k] = 100 + i; CH[100 + i] = SYM[k] or "?" end

local function json(v)
	local t = type(v)
	if t == "number" then return v == floor(v) and ("%d"):format(v) or ("%.3f"):format(v)
	elseif t == "string" then return ("%q"):format(v):gsub("\\\n", "\\n")
	elseif t == "boolean" then return tostring(v)
	elseif t == "nil" then return "null" end
	if #v > 0 or next(v) == nil then
		local parts = {}
		for i = 1, #v do parts[i] = json(v[i]) end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = ("%q:%s"):format(k, json(v[k])) end
	return "{" .. table.concat(parts, ",") .. "}"
end

local result = {layouts = {}}
for i = 3, #arg do
	local seed, record = arg[i]:match("^(.-)/(%d+)$")
	record = tonumber(record)
	local L = N.build(p, N.seed_text(seed, record, 1), function(LL)
		local c = R.compile(LL, N.shape_box)
		local rep = P.run(LL, c, N.site_index(LL), {gas_reach = N.GAS_REACH, skip_floors = true})
		if #rep.failures > 0 then return false, rep.failures[1] end
		return true
	end)
	local c = R.compile(L, N.shape_box)
	local by = N.site_index(L)
	local entry = {case = seed .. "/" .. record, places = {}}
	for _, po in ipairs(L.placements.pois) do
		local s = by[po.site]
		local R0 = s.kind == "gallery" and s.reach + 3 or s.reach + 1
		local e0 = {x = floor(s.x - R0), y = s.y - 8, z = floor(s.z - R0)}
		local e1 = {x = floor(s.x + R0), y = s.y + 6, z = floor(s.z + R0)}
		local d = {}
		R.write(c, IDS, e0, e1, d, nil, e0, e1)
		local sx, sy = e1.x - e0.x + 1, e1.y - e0.y + 1
		local function at(x, y, z) return d[((z - e0.z) * sy + (y - e0.y)) * sx + (x - e0.x) + 1] end
		-- rows from north (+z) to south, columns west (-x) to east: the plan as seen from above
		local rows = {}
		for z = e1.z, e0.z, -1 do
			local row = {}
			for x = e0.x, e1.x do
				local ch, open = "#", false
				for y = s.y + 5, s.y - 6, -1 do
					local id = at(x, y, z)
					if CH[id] then ch = CH[id]; break end
					if id == IDS.water then ch = "~"; break end
					if id == IDS.lava then ch = "L"; break end
					if id == IDS.air then
						open = true
						local u = at(x, y - 1, z)
						if u and u ~= IDS.air then
							local lvl = y - s.y
							ch = u == IDS.glow and "g" or (u == IDS.stair or u == IDS.outer or u == IDS.slab) and "," or
								(CH[u] or (lvl < 0 and "-" or tostring(math.min(5, lvl))))
							break
						end
					end
					-- (air all the way down: open below, the chasm under a bridge)
					if y == s.y - 6 and open then ch = " " end
				end
				row[#row + 1] = ch
			end
			rows[#rows + 1] = table.concat(row)
		end
		local marks = {}
		local function mark(kind, q, label)
			marks[#marks + 1] = {kind = kind, x = q.x - e0.x, z = e1.z - q.z, label = label}
		end
		for _, f in ipairs(po.creatures.families) do mark(f.family, f.pos) end
		for _, pk in ipairs(po.creatures.packs) do mark("pack", pk.pos, tostring(pk.size)) end
		for _, lk in ipairs(po.creatures.lurks) do mark("worm", lk.pos) end
		for _, q in ipairs(po.spots.sacs or {}) do mark("sac", q) end
		for _, q in ipairs(po.spots.refuges or {}) do mark("refuge", q) end
		for _, q in ipairs(po.spots.audit or {}) do mark("audit", q) end
		if po.spots.stone and po.kind == "waystone" then mark("waystone", po.spots.stone) end
		if po.spots.boss then mark("boss", po.spots.boss, po.boss) end
		entry.places[#entry.places + 1] = {kind = po.kind, form = po.form, id = po.id, floor = po.floor,
			site_type = s.type, rmin = s.rmin or 0, reach = s.reach, boss = po.boss, rows = rows, marks = marks,
			w = sx, h = e1.z - e0.z + 1, vents = #(po.spots.vents or {}), period = po.period,
			statues = #(po.spots.statues or {}), living = #(po.spots.living or {}),
			fam = #po.creatures.families, packs = #po.creatures.packs, worms = #po.creatures.lurks}
	end
	entry.fallbacks = L.place_fallbacks
	result.layouts[#result.layouts + 1] = entry
end
local f = assert(io.open(out_path, "w"))
f:write(json(result))
f:close()
print("wrote " .. out_path)
