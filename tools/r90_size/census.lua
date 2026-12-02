-- Round 90 lane SIZE, fix round 1: the placements' census. For each layout given, every
-- placement the layout emits (packs, mini-bosses, worms, places of interest) is looked up
-- on the generator's own nodes: does its pos stand on a walking cell (Wk.walk_cell: a
-- support below, two rows of air)? A miss is printed with its kind, spot, cavern type and
-- arrangement and the column's nodes y-1 .. y+2; the totals by kind and cavern type at the
-- end. No proofs: the layouts are built as `N.build` gives them without an accept rule.
--   luajit tools/r90_size/census.lua <repo> <seed/record> [seed/record ...]
local repo = arg[1]
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
local NAME = {}
for k, v in pairs(Wk.IDS) do NAME[v] = k end

local total, bad, by_kind = 0, 0, {}
local function bump(k, ok)
	local t = by_kind[k] or {0, 0}
	t[1] = t[1] + 1
	if not ok then t[2] = t[2] + 1 end
	by_kind[k] = t
end
for i = 2, #arg do
	local seed, record = arg[i]:match("^(.-)/(%d+)$")
	local L = assert(N.build(p, N.seed_text(seed, tonumber(record), 1)))
	local c = R.compile(L, N.shape_box)
	local by = N.site_index(L)
	local PL = L.placements
	local n, miss = 0, 0
	local function look(kind, list)
		for j, q in ipairs(list) do
			local s = by[q.site]
			local x, y, z = q.pos.x, q.pos.y, q.pos.z
			local g = Wk.region(c, {x = x, y = y - 1, z = z}, {x = x, y = y + 2, z = z})
			local ok = Wk.walk_cell(g, x, y, z)
			n, total = n + 1, total + 1
			bump(kind .. ":" .. tostring(q.spot or q.kind) .. " in " .. (s.altar and "altar" or tostring(s.type)), ok)
			if not ok then
				miss, bad = miss + 1, bad + 1
				local col = {}
				for yy = y - 1, y + 2 do col[#col + 1] = NAME[g.node(x, yy, z)] end
				print(("MISS %s %s %d (%s) in cavern %d %s (%s) at %d,%d,%d (%+d,%+d off its centre): %s"):format(
					arg[i], kind, j, tostring(q.spot or q.kind), s.id, tostring(s.type),
					tostring(s.arrangement), x, y, z, x - s.x, z - s.z, table.concat(col, ",")))
			end
		end
	end
	look("pack", PL.packs)
	look("boss", PL.bosses)
	look("worm", PL.lurks)
	look("poi", PL.pois)
	print(("%s attempt %d: %d placements, %d not on a walking cell"):format(arg[i], L.attempt, n, miss))
	io.stdout:flush()
	c, L = nil, nil
	collectgarbage()
end
local keys = {}
for k in pairs(by_kind) do keys[#keys + 1] = k end
table.sort(keys)
for _, k in ipairs(keys) do print(("  %-40s %6d  missed %d"):format(k, by_kind[k][1], by_kind[k][2])) end
print(("census: %d layouts, %d placements, %d not on a walking cell"):format(#arg - 1, total, bad))
if bad > 0 then error(bad .. " placement(s) not on a walking cell", 0) end
