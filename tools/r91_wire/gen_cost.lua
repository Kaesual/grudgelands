-- Round 91 lane WIRE: the generation's cost offline, as mapgen.lua writes a chunk (its
-- emerged area: R.write, then R.light over the nodes just written), on the same seed before
-- and after (run it on each tree; tools/r91_hall/gen_cost.lua's method). Two sets of chunks
-- of the accepted layout: those the places this lane changes touch (the Bone Bridges' bone,
-- the Fallen Camps' and the Worm Nests' cells), and every fifth chunk of the level (a sample
-- of the band). Also the nodes those places write, by kind.
--   luajit tools/r91_wire/gen_cost.lua <repo> [seed/record]
local repo, spec = arg[1], arg[2] or "12345/0"
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local P = dofile(dir .. "/proofs.lua")(R, Wk)
local seed, record = spec:match("^(.-)/(%d+)$")
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
local t_build = os.clock()
local L = assert(N.build(p, N.seed_text(seed, tonumber(record), 1), function(LL)
	local rep = P.run(LL, R.compile(LL, N.shape_box), N.site_index(LL), {gas_reach = N.GAS_REACH})
	return #rep.failures == 0
end))
t_build = os.clock() - t_build
local c = R.compile(L, N.shape_box)
-- every kind its own id (the places' kinds from 20 on), the light classes as mapgen.lua
local IDS = {rock = 1, brimstone = 2, air = 3, lava = 4, stair = 5, water = 6, slab = 7, outer = 8, glow = 9}
local CLASS = {}
for i = 1, 9 do CLASS[i] = i end
local kinds = {}
for kind in pairs(R.PLACE_KINDS) do kinds[#kinds + 1] = kind end
table.sort(kinds)
for i, kind in ipairs(kinds) do
	IDS[kind] = 19 + i
	CLASS[19 + i] = R.L_IDS[kind]
end
local GLOW = N.GLOW_LIGHT or 0
local function chunk_of(v) return math.floor((v + 32) / 80) end
local function decode(k)
	local cx = (k + 512) % 1024 - 512
	local rest = (k - cx) / 1024
	local cy = (rest + 512) % 1024 - 512
	return cx, cy, (rest - cy) / 1024
end
local kind_of = {}
for _, po in ipairs(L.placements.pois) do kind_of[po.site] = po.kind end
local mine, all, written = {}, {}, {}
for k in pairs(c.index) do all[#all + 1] = k end
table.sort(all)
for _, q in ipairs(c.prims) do
	local sh = q.shape
	local k = sh.t == "bone" and "bone_bridge" or (sh.t == "poi" and kind_of[sh.site])
	if k == "bone_bridge" or k == "camp" or k == "nest" then
		for cz = chunk_of(q.z1), chunk_of(q.z2) do
			for cy = chunk_of(q.y1), chunk_of(q.y2) do
				for cx = chunk_of(q.x1), chunk_of(q.x2) do mine[(cz * 1024 + cy) * 1024 + cx] = true end
			end
		end
		q.write(function(_, _, _, kind)
			local key = k .. ":" .. kind
			written[key] = (written[key] or 0) + 1
		end, {x = q.x1, y = q.y1, z = q.z1}, {x = q.x2, y = q.y2, z = q.z2})
	end
end
local data, p2, light = {}, {}, {}
local function cost(k)
	local cx, cy, cz = decode(k)
	local e0 = {x = cx * 80 - 48, y = cy * 80 - 48, z = cz * 80 - 48}
	local e1 = {x = e0.x + 111, y = e0.y + 111, z = e0.z + 111}
	local t0 = os.clock()
	R.write(c, IDS, e0, e1, data, p2, e0, e1)
	R.light(c, 13, e0, e1, light, e0, {x = e1.x, y = math.min(e1.y, R.BORDER_TOP), z = e1.z}, GLOW,
		{data = data, class = CLASS})
	return (os.clock() - t0) * 1000
end
local function stats(list)
	table.sort(list)
	local s = 0
	for _, v in ipairs(list) do s = s + v end
	return ("%d chunks: mean %.1f ms, median %.1f, worst %.1f"):format(#list, s / #list,
		list[math.floor(#list / 2) + 1], list[#list])
end
local a, b = {}, {}
local keys = {}
for k in pairs(mine) do keys[#keys + 1] = k end
table.sort(keys)
for _, k in ipairs(keys) do a[#a + 1] = cost(k) end
for i = 1, #all, 5 do b[#b + 1] = cost(all[i]) end
print(("%s %s attempt %d (build and proofs %.1f s): the bridges', camps' and nests' chunks %s; every fifth " ..
	"chunk of the level %s"):format(N.SCHEMA, spec, L.attempt, t_build, stats(a), stats(b)))
local wk = {}
for key in pairs(written) do wk[#wk + 1] = key end
table.sort(wk)
local parts = {}
for _, key in ipairs(wk) do parts[#parts + 1] = key .. " " .. written[key] end
print("nodes written by those places: " .. table.concat(parts, ", "))
