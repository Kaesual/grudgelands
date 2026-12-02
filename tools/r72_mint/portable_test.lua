-- Round 72 lane MINT portable test (LuaJIT): The Last Mint (levels 60-69, four players,
-- the lava lake; docs/planning/round72-last-mint.md with the round's rulings,
-- round72-plan.md section 2.9). Proved over the written template's cells, not by eye,
-- as tools/r71_l20 does for The Stilled Seam, and the Expedition's code on small fakes.
-- The engine half is tools/r72_mint/run.sh, the numbers tools/r72_mint/balance.py.
-- Prints "R72 MINT PORTABLE PASS checks=<n>".
--
--   luajit tools/r72_mint/portable_test.lua [REPO]
--
-- A. The catalogue row; who may create and enter at 60 and at 69 (the real runs.lua).
-- B. The chest's table.
-- C. The template: palette, places.
-- D. The grid: the footprint, pinned (Round 73 lane MINT's redesign).
-- E. Ore and gem: eight places at reach, hull behind; T6 writes Abyssal Crystal and Diamond.
-- F. The free height over every floor cell; wisps within seven nodes (Round 73: the floor is a
--    height map with stairs, proved by the shared proof in Q).
-- G. The routes for a player and a mob, the door, the hull.
-- H. The lake: basin, lava, five pillars, six level jumps, no way out.
-- I. The shot lines: open, through the gaps only, every top clear.
-- J. The roster and its places, the two ambush candidates, the critters.
-- K. No pack can be walked round; no two packs linked; the arrival out of sight.
-- L. The light.
-- M. The traps on this template (the real traps.lua): chosen per creation, firing at a
--    player, never at a mob; nobody waiting on a top is hit, a jumper is.
-- N. Lava: five ticks kill; Return Home refused in lava inside an Expedition only.
-- O. The lava guard (grug_core/lava_guard.lua).
-- P. Duewarden, the names through 69, the quest and its rows.
-- Q. The shared proof (tools/expedition_templates/proofs.lua), every rule on.
local repo = arg[1] or "."
local checks = 0
local function check(ok, label)
	checks = checks + 1
	if not ok then error("FAIL " .. label, 2) end
end
local function eq(a, b, label)
	check(a == b, label .. ": " .. tostring(a) .. " ~= " .. tostring(b))
end
local function read_file(path)
	local handle = assert(io.open(repo .. "/" .. path, "r"))
	local text = handle:read("*a")
	handle:close()
	return text
end

local C = dofile(repo .. "/mods/PLAYER/grug_expeditions/catalogue.lua")
local L = dofile(repo .. "/mods/PLAYER/grug_expeditions/loot.lua")
local T = dofile(repo .. "/mods/PLAYER/grug_expeditions/template.lua")
local ID = "last_mint"

-- ---- C. The template, read as the game reads it ------------------------------------
local _, ffi = pcall(require, "ffi")
ffi.cdef[[int uncompress(uint8_t *dest, unsigned long *destLen, const uint8_t *src, unsigned long srcLen);]]
local zlib = ffi.load("z")
local function inflate(bytes)
	local out, size = ffi.new("uint8_t[?]", 4194304), ffi.new("unsigned long[1]", 4194304)
	assert(zlib.uncompress(out, size, bytes, #bytes) == 0)
	return ffi.string(out, size[0])
end
local file = assert(io.open(repo .. "/mods/PLAYER/grug_expeditions/templates/" .. ID .. ".exp", "rb"))
local tpl = T.parse(file:read("*a"), inflate, ID)
file:close()
T.check_fits(tpl, C.BOX, {"arrival", "start_waystone", "end_waystone"}, ID)
local sx, sy, sz = tpl.size.x, tpl.size.y, tpl.size.z
eq(sx .. "x" .. sy .. "x" .. sz, "128x64x128", "C the whole box")

-- Every palette node by what it does to a walker and to a fall, from the registry (Round 73:
-- stairs, lamps, candles, carpets and the falls' flowing lava joined the palette): walkable
-- is solid, lava is lava, the rest is open.
local PR = dofile(repo .. "/tools/expedition_templates/proofs.lua")
local REG = PR.registry(repo)
local LAVA, FLOWING = "default:lava_source", "default:lava_flowing"
local SOLID = {}
for _, name in ipairs(tpl.nodes) do
	if name ~= "air" and REG(name).walkable ~= false then SOLID[name] = true end
end
-- The game removes some of default's nodes (grug_materials content_curation.lua): none
-- of them may stand in the palette, or the server stops at load.
local curated = read_file("mods/ITEMS/grug_materials/content_curation.lua")
for _, name in ipairs(tpl.nodes) do
	check(not curated:find('"' .. name .. '"', 1, true), "C a node the game has: " .. name)
end
local kinds = {}
for index, name in ipairs(tpl.nodes) do
	kinds[index - 1] = SOLID[name] and "solid" or (name == LAVA or name == FLOWING) and "lava" or "open"
end
local rows = sx * sy
local function at(x, y, z) return z * rows + y * sx + x + 1 end
local function inside(x, y, z)
	return x >= 0 and y >= 0 and z >= 0 and x < sx and y < sy and z < sz
end
local function name_at(x, y, z) return tpl.nodes[tpl.cells:byte(at(x, y, z)) + 1] end
local function kind(x, y, z) return kinds[tpl.cells:byte(at(x, y, z))] end
local DOOR, ORE, GEM = "grug_expeditions:reward_door", C.TEMPLATE_ORE, C.TEMPLATE_GEM
-- `changed`: node names read as air (the door, the dug ore).
local function solid(x, y, z, changed)
	if not inside(x, y, z) then return true end
	if changed and changed[name_at(x, y, z)] then return false end
	return kind(x, y, z) == "solid"
end
local function open(x, y, z, changed)
	return inside(x, y, z) and not solid(x, y, z, changed) and kind(x, y, z) ~= "lava"
end

local FLOOR, F, EYE = 31, 32, 33
local places = tpl.places
for name, node in pairs({start_waystone = "grug_expeditions:waystone",
	end_waystone = "grug_expeditions:waystone", chest = "grug_expeditions:reward_chest", door = DOOR}) do
	local p = assert(places[name], name)
	eq(name_at(p.x, p.y, p.z), node, "C place " .. name)
end
local function within(p, r) return p.x >= r[1] and p.x < r[3] and p.z >= r[2] and p.z < r[4] end
-- The rooms' envelopes (the plan's, mirrored on z) and the pack rooms as built (Round 73: the
-- rooms' bounding boxes, the passages' mouths where the floor leaves them).
local ENVELOPE = {arrival = {8, 96, 32, 122}, bins = {48, 88, 80, 120}, furnace = {96, 88, 120, 120},
	lake = {96, 40, 120, 80}, cooling = {96, 8, 120, 32}, vestibule = {48, 48, 80, 72},
	press = {48, 8, 80, 40}, store = {8, 8, 32, 40}}
local PACK_ROOM = {pack_a = {52, 93, 77, 114}, pack_b = {97, 91, 120, 115}, pack_c = {96, 8, 120, 27},
	pack_d = {50, 49, 78, 71}, boss = {50, 12, 78, 38}}
local ROOM_BOX = {{8, 96, 32, 121}, PACK_ROOM.pack_a, PACK_ROOM.pack_b, PACK_ROOM.pack_c, PACK_ROOM.pack_d,
	PACK_ROOM.boss, {8, 8, 32, 40}, {96, 40, 120, 44}, {96, 76, 120, 80}}
check(within(places.start_waystone, ENVELOPE.arrival) and within(places.arrival, ENVELOPE.arrival),
	"C the start waystone and the arrival in room 0")
check(within(places.end_waystone, ENVELOPE.store) and within(places.chest, ENVELOPE.store),
	"C chest and end waystone in the store")
-- The boss's range: the hall's envelope (BOSSRESET's places).
local bmin, bmax = assert(places.boss_room_min), assert(places.boss_room_max)
eq(bmin.x .. "," .. bmin.z .. "," .. bmax.x .. "," .. bmax.z, "48,8,79,39", "C the boss's envelope")

-- A cell a walker stands in: a floor below, two open cells (lava is none).
local function standable(x, y, z, changed)
	return solid(x, y - 1, z, changed) and open(x, y, z, changed) and open(x, y + 1, z, changed)
end

-- The floor as the shared proof reads it (Round 73): the height map a player walks from the
-- arrival, the door open and the ore dug.
local ALL_OPEN = {[DOOR] = true, [ORE] = true, [GEM] = true}
local map = PR.map(tpl, REG, {open = ALL_OPEN})
local function floor_at(x, z) return map.height(x, z) end

-- ---- D. The grid ---------------------------------------------------------------------
-- One cell for 4 x 4 nodes, as the plan's grid: '#' holds no floor cell, '~' the lake's
-- open basin, '.' floor. Pinned: the footprint of Round 73 lane MINT's redesign.
local GRID = {
	"################################",
	"################################",
	"##......################......##",
	"##......###.........###.......##",
	"##..................##........##",
	"##..................#.........##",
	"##........##........#..##....###",
	"##......####........#..###...###",
	"##......####........#..###...###",
	"####...#####........#...##..####",
	"###############...###..#......##",
	"###############..####..#~~~~~~##",
	"############........#..#~~~~~~##",
	"############........#..#~~..~~##",
	"############...........#~~~~~~##",
	"############...........#~~~~~~##",
	"############........####~~..~~##",
	"############........####~~~~~~##",
	"########################~~~~~~##",
	"########################......##",
	"####################.#####...###",
	"#################........#...###",
	"################..............##",
	"#############......####.......##",
	"###.....#####.......####......##",
	"##........##........####......##",
	"##..................####......##",
	"##..................####......##",
	"##......#####......#####......##",
	"###....#########################",
	"####...#########################",
	"################################",
}
local grid_out = {}
for row = 0, 31 do
	local line = {}
	for col = 0, 31 do
		local floor, lake = 0, 0
		for dz = 0, 3 do
			for dx = 0, 3 do
				local x, z = 4 * col + dx, 4 * row + dz
				if floor_at(x, z) then floor = floor + 1 end
				if kind(x, 7, z) == "lava" then lake = lake + 1 end
			end
		end
		line[#line + 1] = floor > 0 and (lake > floor and "~" or ".") or (lake > 0 and "~" or "#")
	end
	grid_out[#grid_out + 1] = table.concat(line)
end
if os.getenv("PRINT_GRID") then print(table.concat(grid_out, "\n")) end
for row = 1, 32 do eq(grid_out[row], GRID[row], "D the grid's row " .. row) end

-- ---- E. Ore and gem ------------------------------------------------------------------
-- Eight shared places on rock plinths at the wall: one ore after pack a, one gem after
-- pack c, four ore and two gems in the store (plan "Ore and rewards"). None on a pillar
-- or a lake wall.
local WANT = {
	{ORE, 76, 98, "bins"}, {GEM, 119, 11, "cooling"},
	{ORE, 8, 31, "store"}, {ORE, 31, 33, "store"}, {ORE, 31, 27, "store"}, {ORE, 8, 11, "store"},
	{GEM, 8, 19, "store"}, {GEM, 31, 11, "store"},
}
check(tpl.dig[ORE] and tpl.dig[GEM], "E both marked")
local marks = 0
for name in pairs(tpl.dig) do
	marks = marks + 1
	check(name == ORE or name == GEM, "E only ore and gem are marked")
end
eq(marks, 2, "E two marks")
local found, ORE_Y = 0, {}
for z = 0, sz - 1 do
	for y = 0, sy - 1 do
		for x = 0, sx - 1 do
			local name = name_at(x, y, z)
			if name == ORE or name == GEM then
				found = found + 1
				ORE_Y[x .. "," .. z] = y
			end
		end
	end
end
eq(found, #WANT, "E exactly eight cells")
-- Each at eye height over the floor beside it (Round 73: the local floor), on a plinth.
for _, spot in ipairs(WANT) do
	local node, x, z = spot[1], spot[2], spot[3]
	local label = ("E %s at %d,%d"):format(node, x, z)
	local y = ORE_Y[x .. "," .. z]
	check(y and name_at(x, y, z) == node, label)
	eq(name_at(x, y - 1, z), "default:stone", label .. ": on a rock plinth")
	check(within({x = x, z = z}, ENVELOPE[spot[4]]), label .. " in the " .. spot[4])
	check(not within({x = x, z = z}, ENVELOPE.lake), label .. ": away from the lake")
	local reach, behind = 0, 0
	for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
		local nx, nz = x + d[1], z + d[2]
		if floor_at(nx, nz) == y - 1 then
			reach = reach + 1
		elseif solid(nx, y, nz) and solid(nx + d[1], y, nz + d[2]) and name_at(nx, y, nz) == "default:stone" then
			behind = behind + 1
		end
	end
	check(reach >= 1 and behind >= 1, label .. ": at reach with hull behind")
end

-- The T6 run writes Abyssal Crystal and Diamond in these places (catalogue.swaps), and
-- only those are marked.
local ids_by_name, next_cid = {}, 0
_G.core = {registered_nodes = setmetatable({}, {__index = function() return {} end}),
	get_content_id = function(name)
		if not ids_by_name[name] then next_cid = next_cid + 1; ids_by_name[name] = next_cid end
		return ids_by_name[name]
	end}
T.resolve(tpl, C.swaps())
_G.core = nil
for level = 60, 69 do eq(C.tier_of(level).tier, 6, "E T6 at " .. level) end
local t6 = C.tier_of(60)
eq(t6.ore, "grug_materials:abyssal_crystal_ore", "E T6's ore")
eq(t6.gem, "grug_materials:stone_with_diamond", "E T6's gem")
local variant = tpl.variants[6]
for name in pairs(variant.dig) do
	check(name == t6.ore or name == t6.gem, "E T6 marks only its ore and gem: " .. name)
end
for _, spot in ipairs(WANT) do
	eq(variant.ids[tpl.cells:byte(at(spot[2], ORE_Y[spot[2] .. "," .. spot[3]], spot[3]))],
		ids_by_name[spot[1] == ORE and t6.ore or t6.gem],
		("E T6 writes its own at %d,%d"):format(spot[2], spot[3]))
end

-- ---- F. The floor, the free height --------------------------------------------------------
-- Round 73: the floor is a height map with stairs, proved by the shared proof (section Q:
-- surface, relief, perches, free height, head room). Here the 3D flood the store's seal
-- needs, and the wisp rooms' own rule: a wisp in rooms 2, 3 and 4 stays within seven
-- nodes of the local floor.
local function flood(changed)
	local seen, queue, head = {}, {}, 1
	local p = places.arrival
	queue[1] = {p.x, p.y, p.z}
	seen[at(p.x, p.y, p.z)] = true
	while queue[head] do
		local c = queue[head]
		head = head + 1
		for _, d in ipairs({{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}}) do
			local x, y, z = c[1] + d[1], c[2] + d[2], c[3] + d[3]
			if inside(x, y, z) and not seen[at(x, y, z)] and not solid(x, y, z, changed) then
				seen[at(x, y, z)] = true
				queue[#queue + 1] = {x, y, z}
			end
		end
	end
	return seen, head - 1
end
local open_all = flood(ALL_OPEN)
local WISP_ROOMS = {pack_b = true, pack_c = true, pack_d = true}
local lowest, floor_cells, levels = 99, {}, {}
for _, cell in ipairs(map.list) do
	local h = 0
	while open(cell.x, cell.h + h, cell.z) do h = h + 1 end
	-- A waystone's or the chest's cell is furniture, not air: the proof's free height.
	if open(cell.x, cell.h, cell.z) then lowest = math.min(lowest, h) end
	floor_cells[#floor_cells + 1] = {x = cell.x, z = cell.z, h = h, y = cell.h}
	levels[cell.h] = (levels[cell.h] or 0) + 1
	for key, r in pairs(PACK_ROOM) do
		if WISP_ROOMS[key] and within(cell, r) then
			check(h <= 7, ("F at most seven nodes of air in %s at %d,%d: %d"):format(key, cell.x, cell.z, h))
		end
	end
end
check(lowest >= 5, "F five nodes of air over every floor cell: " .. lowest)
local spread = {}
for y = 0, sy - 1 do if levels[y] then spread[#spread + 1] = y .. ":" .. levels[y] end end
print(("floor cells: %d, the lowest free height %d, by height %s"):format(#floor_cells, lowest,
	table.concat(spread, " ")))

-- ---- G. The routes ---------------------------------------------------------------------
-- A walk over the height map (Round 73): a step to a neighbour within one node, no leap
-- (so no way over the lake); a body `wide` cells to each side on floor within one node of
-- its centre, `tall` cells open over each (`changed` names read as air: the door).
local function walk(changed, wide, tall, from, to)
	local function free(x, z)
		local h = floor_at(x, z)
		if not h then return false end
		for dz = -wide, wide do
			for dx = -wide, wide do
				local nh = floor_at(x + dx, z + dz)
				if not nh or math.abs(nh - h) > 1 then return false end
				for y = nh, nh + tall - 1 do
					if not open(x + dx, y, z + dz, changed) then return false end
				end
			end
		end
		return true
	end
	if not free(from[1], from[2]) then return nil end
	local key = function(x, z) return z * sx + x end
	local seen, queue, head = {[key(from[1], from[2])] = 0}, {from}, 1
	while queue[head] do
		local c = queue[head]
		head = head + 1
		local steps = seen[key(c[1], c[2])]
		if c[1] == to[1] and c[2] == to[2] then return steps end
		for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
			local x, z = c[1] + d[1], c[2] + d[2]
			if seen[key(x, z)] == nil and free(x, z) and math.abs(floor_at(x, z) - floor_at(c[1], c[2])) <= 1 then
				seen[key(x, z)] = steps + 1
				queue[#queue + 1] = {x, z}
			end
		end
	end
	return nil
end
local OPEN_DOOR = {[DOOR] = true}
local start = {places.arrival.x, places.arrival.z}
local approach, exit = {108, 78}, {108, 41}
local chest_side = {places.chest.x + 2, places.chest.z}
local to_lake = walk(nil, 0, 2, start, approach)
check(to_lake, "G a player walks from the arrival to the lake")
local from_lake = walk(OPEN_DOOR, 0, 2, exit, chest_side)
check(from_lake, "G and from the lake to the chest, the door open")
check(walk(ALL_OPEN, 0, 2, start, exit) == nil, "G nobody walks round the lake")
check(walk(ALL_OPEN, 0, 2, exit, start) == nil, "G nor back round it")
check(walk(nil, 0, 2, exit, chest_side) == nil, "G nobody walks through the shut door")
-- A mob: a Seep three cells wide, an elite three tall.
check(walk(nil, 1, 3, {places.arrival.x, places.arrival.z}, approach), "G a mob walks to the lake")
check(walk(OPEN_DOOR, 1, 3, exit, chest_side), "G and from it to the store")
local boss_row
for _, row in ipairs(tpl.encounters) do
	if row.tier == "boss" then boss_row = row end
end
check(walk(nil, 1, 3, exit, {boss_row.pos.x, boss_row.pos.z}), "G the way to Duewarden")
-- The store: sealed with the door shut, the ore dug or not; the hull holds.
local function reaches(seen, r)
	for z = r[2], r[4] - 1 do
		for x = r[1], r[3] - 1 do
			for y = 28, 38 do
				if seen[at(x, y, z)] then return true end
			end
		end
	end
	return false
end
local store = ENVELOPE.store
check(not reaches(flood(), store), "G the store is sealed with the door shut")
check(not reaches(flood({[ORE] = true, [GEM] = true}), store), "G digging opens no way in")
check(reaches(open_all, store), "G the door opens the way")
for z = 0, sz - 1 do
	for y = 0, sy - 1 do
		for x = 0, sx - 1 do
			if x == 0 or y == 0 or z == 0 or x == sx - 1 or y == sy - 1 or z == sz - 1 then
				check(not open_all[at(x, y, z)], "G the hull holds")
			end
		end
	end
end
print(("route: %d steps to the lake, %d from it to the chest"):format(to_lake, from_lake))

-- ---- H. The lake ----------------------------------------------------------------------
-- The plan's section: a basin of 24 x 32, lava at y 2-7 (its surface 7.5), five 4 x 4
-- pillars solid from the bed through y 31, landings at y 31 on both ends, air to y 59.
local BASIN = {96, 44, 120, 76}
local PILLARS = {{106, 70, 110, 74}, {106, 64, 110, 68}, {106, 58, 110, 62}, {106, 52, 110, 56},
	{106, 46, 110, 50}}
local TOPS = {{96, 76, 120, 80}}
for _, p in ipairs(PILLARS) do TOPS[#TOPS + 1] = p end
TOPS[#TOPS + 1] = {96, 40, 120, 44}
local LAVA_LO, LAVA_HI, AIR_HI = 2, 7, 59
local function in_pillar(x, z)
	for _, p in ipairs(PILLARS) do
		if within({x = x, z = z}, p) then return true end
	end
	return false
end
local lava_cells, fall_cells = 0, 0
for z = 0, sz - 1 do
	for y = 0, sy - 1 do
		for x = 0, sx - 1 do
			local in_basin = within({x = x, z = z}, BASIN)
			local k = kind(x, y, z)
			if k == "lava" and not in_basin then
				-- Round 73: the three lava falls, far from the lake (the proof's lava rule
				-- holds them closed).
				fall_cells = fall_cells + 1
				check(y > LAVA_HI + 20, ("H a fall's lava, not the lake's: %d,%d,%d"):format(x, y, z))
			elseif k == "lava" then
				lava_cells = lava_cells + 1
				check(y >= LAVA_LO and y <= LAVA_HI and not in_pillar(x, z),
					("H lava only in the basin's bed: %d,%d,%d"):format(x, y, z))
				-- Nothing beside or below it to flow into: the guard's ground rule.
				for _, d in ipairs({{1, 0, 0}, {-1, 0, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}}) do
					local k2 = kind(x + d[1], y + d[2], z + d[3])
					check(k2 == "lava" or k2 == "solid", ("H the lava at %d,%d,%d can flow"):format(x, y, z))
				end
			elseif in_basin then
				if in_pillar(x, z) then
					check((y <= FLOOR or y > AIR_HI) == (k == "solid"), ("H a pillar at %d,%d,%d"):format(x, y, z))
				elseif y < LAVA_LO then
					check(k == "solid", "H the bed")
				elseif y <= LAVA_HI then
					check(false, ("H no lava at %d,%d,%d"):format(x, y, z))
				elseif y <= AIR_HI then
					-- torches on the gaps' faces at the tops' height are open too
					check(k == "open", ("H the lake's air at %d,%d,%d"):format(x, y, z))
				else
					check(k == "solid", "H the roof")
				end
			end
		end
	end
end
eq(lava_cells, (24 * 32 - 5 * 16) * (LAVA_HI - LAVA_LO + 1), "H the lava's cells")
print(("lava: %d cells in the lake, %d in the three falls"):format(lava_cells, fall_cells))
-- The basin's sides are walls to y 59 (x) or the landings' bodies to y 31 (z): no rim.
for z = BASIN[2], BASIN[4] - 1 do
	for y = 0, AIR_HI do
		check(solid(BASIN[1] - 1, y, z) and solid(BASIN[3], y, z), "H the side walls stand")
	end
end
for x = BASIN[1], BASIN[3] - 1 do
	for y = 0, FLOOR do
		check(solid(x, y, BASIN[2] - 1) and solid(x, y, BASIN[4]), "H the landings' faces stand")
	end
end
-- No ledge, shelf or climb anywhere below the tops: nothing in the basin to stand on.
for z = BASIN[2], BASIN[4] - 1 do
	for x = BASIN[1], BASIN[3] - 1 do
		for y = LAVA_LO, FLOOR do
			check(not standable(x, y, z, ALL_OPEN), ("H a ledge at %d,%d,%d"):format(x, y, z))
		end
	end
end
-- The tops: every cell a floor at y 31, the same height on all seven; four deep, and
-- the six gaps between them two node rows, open from the lava to the roof over the
-- basin's whole width.
local GAP = 2
for i, top in ipairs(TOPS) do
	eq(top[4] - top[2], 4, "H a top four deep, its runway: " .. i)
	for z = top[2], top[4] - 1 do
		for x = math.max(top[1], 106), math.min(top[3], 110) - 1 do
			check(standable(x, F, z), ("H the top %d stands at %d,%d"):format(i, x, z))
		end
	end
	if i > 1 then
		local higher = TOPS[i - 1]
		eq(higher[2] - top[4], GAP, "H the gap before top " .. i)
		for z = top[4], higher[2] - 1 do
			for x = BASIN[1], BASIN[3] - 1 do
				for y = LAVA_HI + 1, AIR_HI do
					check(open(x, y, z), ("H the gap at %d,%d,%d"):format(x, y, z))
				end
			end
		end
	end
end
-- The jump (the pinned engine: src/defaultsettings.cpp walk 4, jump 6.5; gravity 9.81
-- doubled by src/client/clientenvironment.cpp): a level jump from walking speed, and the
-- distance the body's centre must cover from one top's edge to the next (its box,
-- 0.6 wide, stands while it overlaps a top).
local WALK, JUMP, GRAVITY, HALF = 4, 6.5, 2 * 9.81, 0.3
local flight = 2 * JUMP / GRAVITY
local travel = WALK * flight
local need = GAP - 2 * HALF
check(travel > GAP and travel - need > 1, ("H a walking jump carries %.2f nodes, the gap needs %.2f"):format(
	travel, need))
print(("lake: rise %.2f, flight %.3f s, travel %.2f nodes; a gap of %d needs %.1f"):format(
	JUMP * JUMP / (2 * GRAVITY), flight, travel, GAP, need))
-- A miss falls 24 nodes into the lava; one Blink (10 m) from its surface reaches no top.
local DROP = (FLOOR + 0.5) - (LAVA_HI + 0.5)
eq(DROP, 24, "H the drop")
check(read_file("mods/PLAYER/grug_abilities/kits_mage.lua"):find("Teleport up to 10 m", 1, true), "H Blink is 10 m")
check(LAVA_HI + 0.5 + 1.47 + 10 < FLOOR + 0.5, "H no single Blink out of the lava")

-- ---- I. The shot lines ------------------------------------------------------------------
-- Two of four, one per group (W1/W2, W3/W4), each along x through a gap's middle a node
-- and a half over the tops, every 2 s, the second group 1 s after the first (Round 74).
local traps_text = read_file("mods/PLAYER/grug_expeditions/traps.lua")
local BALL = tonumber(traps_text:match("\nlocal BALL = ([%d%.]+)\n"))
check(BALL and traps_text:find("\nlocal REACH = BALL %+ 0%.3\n"), "I traps.lua's ball and reach")
local REACH = BALL + 0.3
local SNEAK_EDGE = 0.6 * 0.49 -- localplayer.cpp: the box's extent x 0.49 over a sneak node's edge
local walls, floors = {}, {}
for _, row in ipairs(tpl.traps) do
	if row.kind == "wall" then walls[#walls + 1] = row else floors[#floors + 1] = row end
end
eq(#walls, 4, "I four wall candidates")
local GAP_MIDDLES = {}
for i = 2, #TOPS do GAP_MIDDLES[(TOPS[i][4] + TOPS[i - 1][2] - 1) / 2] = true end
local per_group = {}
for _, w in ipairs(walls) do
	per_group[w.group] = (per_group[w.group] or 0) + 1
	eq(w.pick, 1, "I one of each group")
	-- 6 s and 3 s until Round 74 (the user's ruling).
	eq(w.period, 2, "I every 2 s")
	check((w.group == "w1" and w.offset == 0) or (w.group == "w2" and w.offset == 1), "I the offsets")
	check(w.axis == "+x" or w.axis == "-x", "I along x")
	eq(w.pos.y, F + 0.5, "I a node and a half over the tops")
	check(GAP_MIDDLES[w.pos.z], "I through a gap's middle: " .. w.pos.z)
	local sign = w.axis == "+x" and 1 or -1
	check((sign == 1 and math.abs(w.pos.x - (BASIN[1] - 0.4)) < 1e-9) or
		(sign == -1 and math.abs(w.pos.x - (BASIN[3] - 0.6)) < 1e-9), "I the muzzle just inside the wall")
	-- Every cell the ball's cross-section touches is open from the muzzle to the far wall.
	local y0, y1 = math.floor(w.pos.y - BALL + 0.5), math.floor(w.pos.y + BALL + 0.5)
	local z0, z1 = math.floor(w.pos.z - BALL + 0.5), math.floor(w.pos.z + BALL + 0.5)
	for x = BASIN[1], BASIN[3] - 1 do
		for y = y0, y1 do
			for z = z0, z1 do check(open(x, y, z), ("I the flight at %d,%d,%d"):format(x, y, z)) end
		end
	end
	check(solid(sign == 1 and BASIN[3] or BASIN[1] - 1, y0, z0), "I stone stops it at the far wall")
end
eq(per_group.w1, 2, "I W1 and W2")
eq(per_group.w2, 2, "I W3 and W4")
-- Every top is clear: the closest a standing body comes to any line, its centre over the
-- top (no overhang), and at the sneak edge, stays beyond the ball's reach.
local closest_flat, closest_edge = math.huge, math.huge
for _, top in ipairs(TOPS) do
	for _, w in ipairs(walls) do
		local nearest = math.min(math.abs(top[2] - 0.5 - w.pos.z), math.abs(top[4] - 0.5 - w.pos.z))
		closest_flat = math.min(closest_flat, nearest)
		closest_edge = math.min(closest_edge, nearest - SNEAK_EDGE)
	end
end
check(closest_flat - REACH >= 0.3 - 1e-9, "I a body standing on a top is clear: " .. closest_flat)
check(closest_edge > REACH, "I even at the sneak edge: " .. closest_edge)
print(("shots: the closest line %.2f from a top's edge (reach %.1f), %.3f at the sneak edge"):format(
	closest_flat, REACH, closest_edge))

-- ---- J. The roster ----------------------------------------------------------------------
-- The plan's starting roster with one normal more in every pack (balance.py: at four
-- players a run at 60 was short of ten minutes), the families' own view ranges.
local function view_of(file)
	return tonumber(read_file("mods/ENTITIES/grug_mobs/" .. file):match("view_range = (%d+)"))
end
local VIEW = {["grug_mobs:lava_flan"] = view_of("lava_flan.lua"), ["grug_mobs:ember_wisp"] = view_of("ember_wisp.lua"),
	["grug_mobs:land_guard"] = view_of("land_guard.lua")}
VIEW["grug_mobs:duewarden"] = view_of("duewarden.lua") -- his own file since Round 89.2 DUE
eq(VIEW["grug_mobs:duewarden"], 14, "J Duewarden 14")
eq(VIEW["grug_mobs:lava_flan"], 10, "J a Seep sees 10")
eq(VIEW["grug_mobs:ember_wisp"], 16, "J a Wisp 16")
eq(VIEW["grug_mobs:land_guard"], 14, "J a Sentinel 14")
local ROSTER = {
	pack_a = {["grug_mobs:lava_flan/normal"] = 5},
	pack_b = {["grug_mobs:lava_flan/normal"] = 3, ["grug_mobs:lava_flan/elite"] = 1, ["grug_mobs:ember_wisp/normal"] = 1},
	pack_c = {["grug_mobs:lava_flan/normal"] = 3, ["grug_mobs:lava_flan/elite"] = 1, ["grug_mobs:ember_wisp/normal"] = 1},
	pack_d = {["grug_mobs:land_guard/elite"] = 1, ["grug_mobs:ember_wisp/normal"] = 3},
	boss = {["grug_mobs:duewarden/boss"] = 1},
	-- Round 73: the two ambush candidates, three Seeps each (balance.py: about half a room
	-- pack), and the critters.
	ambush_drift = {["grug_mobs:lava_flan/normal"] = 3},
	ambush_flue = {["grug_mobs:lava_flan/normal"] = 3},
	bats = {["grug_mobs:cave_bat/critter"] = 1},
	bats_store = {["grug_mobs:cave_bat/critter"] = 1},
	crawlers = {["grug_mobs:cave_crawler/critter"] = 1},
	weevils = {["grug_mobs:bone_weevil/critter"] = 1},
}
local AMBUSH_ROOM = {ambush_drift = true, ambush_flue = true}
local SPREAD = {{0, 0}, {3, 0}, {-3, 0}, {0, 3}, {0, -3}, {3, 3}, {-3, 3}, {3, -3}, {-3, -3}} -- encounters.lua
-- A mob's look starts at its object's place + 1: its feet less the collision box's floor
-- (lava_flan.lua -0.5, ember_wisp.lua 0.2, land_guard.lua -1.01; an elite and the boss at
-- 1.4, levels.lua). Duewarden's body (Round 89.2 DUE, grug_mobs.boss_bodies) has its
-- feet at the origin: his look starts a node over his feet.
local MOB_EYE = {["grug_mobs:lava_flan/normal"] = 1.5, ["grug_mobs:lava_flan/elite"] = 1.7,
	["grug_mobs:ember_wisp/normal"] = 0.8, ["grug_mobs:land_guard/elite"] = 2.41, ["grug_mobs:duewarden/boss"] = 1}
local got, packs, spots = {}, {}, {}
local critters = 0
for _, row in ipairs(tpl.encounters) do
	eq(row.pos.y, floor_at(row.pos.x, row.pos.z), "J on the floor")
	local k = row.mob .. "/" .. row.tier
	got[row.room] = got[row.room] or {}
	got[row.room][k] = (got[row.room][k] or 0) + row.count
	if row.tier == "critter" then
		-- A critter: never in a pack's room (concept section 4.8).
		critters = critters + row.count
		for key, r in pairs(PACK_ROOM) do check(not within(row.pos, r), "J a critter outside " .. key) end
	else
	check(VIEW[row.mob], "J a known family: " .. row.mob)
	packs[row.room] = packs[row.room] or {}
	for index = 1, row.count do
		local offset = SPREAD[(index - 1) % #SPREAD + 1]
		local spot = {x = row.pos.x + offset[1], z = row.pos.z + offset[2], view = VIEW[row.mob],
			room = row.room, mob = row.mob, eye = MOB_EYE[row.mob .. "/" .. row.tier]}
		check(standable(spot.x, floor_at(spot.x, spot.z), spot.z), ("J room for a mob at %d,%d"):format(spot.x, spot.z))
		if AMBUSH_ROOM[row.room] then
			for key, r in pairs(PACK_ROOM) do check(not within(spot, r), "J an ambush outside " .. key) end
		else
			check(within(spot, PACK_ROOM[row.room]), "J " .. row.room .. " in its room")
		end
		table.insert(packs[row.room], spot)
		spots[#spots + 1] = spot
	end
	end
end
check(critters >= 3 and critters <= 6, "J three to six critters: " .. critters)
for room, want in pairs(ROSTER) do
	for k, n in pairs(want) do eq(got[room] and got[room][k], n, "J " .. room .. " " .. k) end
	for k in pairs(got[room] or {}) do check(want[k], "J nothing else in " .. room .. ": " .. k) end
end
for room in pairs(got) do check(ROSTER[room], "J a known room: " .. room) end
eq(boss_row.pos.x .. "," .. boss_row.pos.z, "64,23", "J Duewarden's place")
-- The floor traps: two of four in rooms 2, 4 and 5, never on a pillar.
local FLOOR_ROOMS = {f1 = "pack_b", f2 = "pack_d", f3 = "boss"}
local per_floor = {}
for _, row in ipairs(floors) do
	per_floor[row.group] = (per_floor[row.group] or 0) + 1
	eq(row.pick, 2, "J two of each floor group")
	check(within(row.pos, PACK_ROOM[FLOOR_ROOMS[row.group]]), "J the floor trap in its room")
	check(standable(row.pos.x, row.pos.y, row.pos.z) and floor_at(row.pos.x, row.pos.z) == row.pos.y,
		"J a floor trap on the floor")
end
eq(per_floor.f1, 4, "J F1-F4")
eq(per_floor.f2, 4, "J F5-F8")
eq(per_floor.f3, 4, "J F9-F12")

-- ---- K. No walking round, no link, the arrival --------------------------------------------
-- The shared proof (tools/expedition_templates/proofs.lua, Round 73 TOOLS): the floor as a
-- height map from the written file (door open, ore dug), sight over its relief and the
-- light. A straight look from feet + 1 to feet + 1 (mobs_redo): walkable nodes stop it by
-- their boxes; lanterns, ropes and torches do not. Every floor cell of a pack's room is
-- noticed by that pack (the user's rule, 2026-11-08): section Q.
local function sees(x0, z0, x1, z1) return PR.sees(map, x0, z0, x1, z1) end
-- The boss is not walked round: the door holds until he dies. For the record, his share.
do
	local cells, seen = 0, 0
	for _, cell in ipairs(floor_cells) do
		if within(cell, PACK_ROOM.boss) then
			cells = cells + 1
			if PR.noticed(map, packs.boss, cell.x, cell.z, 0) then seen = seen + 1 end
		end
	end
	print(("boss: %d of %d floor cells in Duewarden's view"):format(seen, cells))
end
-- No pack links to the next: nobody of one pack sees anybody of another, and no floor
-- cell lies in the sight of two packs, so a player anywhere wakes one pack at most.
local nearest = math.huge
for i, a in ipairs(spots) do
	for j = i + 1, #spots do
		local b = spots[j]
		if a.room ~= b.room then
			local d = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
			nearest = math.min(nearest, d)
			if d <= math.max(a.view, b.view) then
				check(not sees(a.x, a.z, b.x, b.z), ("K %s and %s are linked"):format(a.room, b.room))
			end
		end
	end
end
local shared = 0
for _, cell in ipairs(floor_cells) do
	local first
	for _, spot in ipairs(spots) do
		local d2 = (spot.x - cell.x) ^ 2 + (spot.z - cell.z) ^ 2
		if spot.room ~= first and d2 <= spot.view * spot.view and sees(spot.x, spot.z, cell.x, cell.z) then
			if first then
				shared = shared + 1
				print(("two packs see %d,%d: %s, %s"):format(cell.x, cell.z, first, spot.room))
				break
			end
			first = spot.room
		end
	end
end
eq(shared, 0, "K no floor cell in two packs' sight")
print(("nearest mobs of two packs: %.1f nodes"):format(nearest))
-- Sight counts as a pull: the arrival and the start waystone lie beyond every pack's
-- view range + 8, and nobody waits on the lake.
for _, spot in ipairs(spots) do
	for _, p in ipairs({places.arrival, places.start_waystone}) do
		local d = math.sqrt((spot.x - p.x) ^ 2 + (spot.z - p.z) ^ 2)
		check(d > spot.view + 8, ("K the arrival is out of %s's sight"):format(spot.room))
	end
	check(not within(spot, ENVELOPE.lake), "K no mob on the lake")
end

-- ---- L. The light ----------------------------------------------------------------------
-- The shared proof's zones and line of sight (section Q); here the lake's own rule: every
-- top lit for the jump, at eye height.
do
	local light = PR.light(map)
	local tops_darkest = 99
	for _, cell in ipairs(floor_cells) do
		if within(cell, ENVELOPE.lake) then
			tops_darkest = math.min(tops_darkest, light[map.at(cell.x, cell.y + 1, cell.z)] or 0)
		end
	end
	print(("light on the lake's tops: the darkest %d"):format(tops_darkest))
	check(tops_darkest >= PR.LIGHT_USUAL, "L every top lit for the jump: " .. tops_darkest)
end

-- ---- A. The catalogue row; who may create and enter (the real runs.lua) -----------------
local row = C.definition(ID)
check(row ~= nil, "A the row")
eq(row.name, "The Last Mint", "A its name")
eq(row.level, 60, "A from 60")
eq(row.max_level, 69, "A to 69")
eq(row.max_players, 4, "A four players")
eq(row.template, ID, "A its template")
check(not row.hidden, "A offered")
local offered = false
for _, r in ipairs(C.list()) do offered = offered or r.id == ID end
check(offered, "A a dialog offers it")
eq(C.entry_level(60), 58, "A 60 needs 58")
eq(C.entry_level(61), 59, "A 61 needs 59")
eq(C.entry_level(69), 60, "A 69 needs 60")
do
	local levels, parties, combat = {}, {}, {}
	local function person(name, level)
		levels[name] = level
		return {get_player_name = function() return name end, get_hp = function() return 100 end}
	end
	_G.core = {after = function() end, register_on_leaveplayer = function() end,
		register_on_joinplayer = function() end, log = function() end}
	_G.grug_home = {register_on_teleport = function() end}
	_G.grug_parties = {view = function(name) return parties[name] end,
		register_on_member_left = function() end, register_on_change = function() end}
	_G.grug_xp = {get_level = function(p) return levels[p:get_player_name()] end}
	_G.grug_core = {feed = function() end, in_combat = function(p) return combat[p:get_player_name()] end}
	_G.grug_expeditions = {templates = {[ID] = tpl}}
	local E = grug_expeditions
	local queue = {}
	local preparation = {init = function() end, cancel = function() end, status = function() end,
		enqueue = function(run, _, finish) queue[#queue + 1] = finish end}
	assert(loadfile(repo .. "/mods/PLAYER/grug_expeditions/runs.lua"))(C, preparation)
	local lead, mid, low, cap = person("lead", 60), person("mid", 58), person("low", 57), person("cap", 59)
	local function bonuses(p)
		local out = {}
		for _, r in ipairs(E.offered_levels(p, ID)) do out[#out + 1] = r.level end
		return table.concat(out, ",")
	end
	eq(bonuses(low), "", "A nothing at 57")
	eq(bonuses(mid), "60", "A only 60 at 58")
	eq(bonuses(cap), "60,61", "A 60 and 61 at 59")
	eq(bonuses(lead), "60,61,62,63,64,65,66,67,68,69", "A every level at 60")
	local ok, why = E.can_create(low, ID, 0)
	check(not ok and why == "This level of the Expedition needs level 58.", "A 57 cannot create: " .. tostring(why))
	check(E.can_create(lead, ID, 9), "A 60 creates at 69")
	-- A party of five at 60: two at 60, one at 58, one at 57, one at 59.
	local fifth, sixth = person("fifth", 60), person("sixth", 60)
	local party = {id = 1, leader = "lead", members = {}}
	for _, name in ipairs({"lead", "mid", "low", "cap", "fifth", "sixth"}) do
		party.members[#party.members + 1] = {name = name, level = levels[name], online = true}
		parties[name] = party
	end
	local run = assert(E.create(lead, ID, 0))
	eq(run.level, 60, "A a run at 60")
	eq(run.max_players, 4, "A four places")
	check(not E.may_enter(mid, run), "A nobody enters while it is prepared")
	queue[1](true)
	eq(run.state, "ready", "A ready")
	check(E.can_enter(lead, run) and E.can_enter(mid, run) and E.can_enter(cap, run), "A 60, 58 and 59 enter at 60")
	ok, why = E.can_enter(low, run)
	check(not ok and why == "This Expedition needs level 58.", "A 57 is refused at 60: " .. tostring(why))
	combat.lead = true
	ok, why = E.can_enter(lead, run)
	check(not ok and why == "Cannot travel in combat.", "A not in combat")
	combat.lead = nil
	for _, name in ipairs({"lead", "mid", "cap", "fifth"}) do run.entered[name] = true end
	ok, why = E.may_enter(sixth, run)
	check(not ok and why == "This Expedition is full.", "A a fifth player finds it full")
	check(E.may_enter(fifth, run), "A one who entered goes back in")
	-- At 69: a solo player of 60 creates it; 59 is refused.
	local solo, near = person("solo", 60), person("near", 59)
	local high = assert(E.create(solo, ID, 9))
	queue[2](true)
	eq(high.level, 69, "A a run at 69")
	check(E.can_enter(solo, high), "A 60 enters at 69")
	parties.solo = {id = 2, leader = "solo", members = {{name = "solo", level = 60, online = true},
		{name = "near", level = 59, online = true}}}
	parties.near = parties.solo
	high.owner = {kind = "party", id = 2}
	ok, why = E.can_enter(near, high)
	check(not ok and why == "This Expedition needs level 60.", "A 59 is refused at 69: " .. tostring(why))
	_G.core, _G.grug_home, _G.grug_parties, _G.grug_xp, _G.grug_core, _G.grug_expeditions = nil
end

-- ---- B. The chest's table ----------------------------------------------------------------
local registry = read_file("mods/ITEMS/grug_materials/registry.lua")
local ORE_ITEMS = {["grug_materials:emberglass_shard"] = true}
for item in registry:gmatch('raw_item = "([^"]+)"') do ORE_ITEMS[item] = true end
for item in registry:gmatch('cut_item = "([^"]+)"') do ORE_ITEMS[item] = true end
check(ORE_ITEMS["grug_materials:rough_diamond"] and ORE_ITEMS["grug_materials:emberglass"], "B the ore items")
L.check(ORE_ITEMS)
local tbl = assert(L.TABLES[ID], "B the table")
local known = {}
for name in read_file("mods/ENTITIES/grug_mobs/items.lua"):gmatch('material%("([%w_]+)"') do
	known["grug_mobs:" .. name] = true
end
local PAINTING = "grug_decor:painting_last_mint"
local painting_registered = false
for _, art in ipairs(dofile(repo .. "/mods/ITEMS/grug_decor/paintings_catalog.lua")) do
	painting_registered = painting_registered or
		("grug_decor:painting_" .. art.id == PAINTING and art.expedition == ID)
end
check(painting_registered, "B the painting is registered for this Expedition")
local painting_row
for _, entry in ipairs(tbl.materials) do
	if entry.item == PAINTING then painting_row = entry end
end
check(painting_row and painting_row.min == 1 and painting_row.max == 1 and
	painting_row.chance == 2, "B the registered painting is a single 2% reward")
for _, level in ipairs({60, 65, 69}) do
	local plan = L.plan(tbl, level, function(lo) return lo end, {80, 240})
	local gear, coins, items = {}, 0, {}
	for _, entry in ipairs(plan) do
		if entry.quality then gear[#gear + 1] = entry.quality end
		if entry.copper then coins = coins + entry.copper end
		if entry.item then
			check((known[entry.item] or entry.item == PAINTING) and not ORE_ITEMS[entry.item],
				"B a material or the Expedition painting, no ore: " .. entry.item)
			items[entry.item] = entry.count
		end
	end
	eq(table.concat(gear, ","), "2,3", "B an Uncommon and, at 25 %, a Rare at " .. level)
	eq(coins, 800, "B ten kill bags at " .. level)
	eq(items["grug_mobs:stone_core"], 3, "B Stone Core at " .. level)
	eq(items["grug_mobs:slime_gel"], 1, "B Slime Gel at " .. level)
	check(#plan <= L.slots(plan), "B the plan fits")
end
eq(tbl.gear[2].chance, 25, "B the Rare's chance")
-- What the families drop, through the Expedition's filter (encounters.lua): every mineral
-- goes, Slime Gel and Heavy Leather stay; Duewarden drops nothing.
for _, file in ipairs({"lava_flan.lua", "ember_wisp.lua", "land_guard.lua"}) do
	local text = read_file("mods/ENTITIES/grug_mobs/" .. file)
	local drops = text:match("drops = (%b{})")
	for item in drops:gmatch('name = "([^"]+)"') do
		if item:find("^grug_materials:") then
			check(ORE_ITEMS[item], "B the filter takes " .. item .. " from " .. file)
		else
			check(item == "grug_mobs:slime_gel" or item == "grug_mobs:heavy_leather", "B kept: " .. item)
		end
	end
end

-- ---- M. The traps on this template (the real traps.lua) ----------------------------------
do
	local clock, timers, objects, entity_defs, players, hooks = 0, {}, {}, {}, {}, {ready = {}, enter = {}, ended = {}}
	local MINP = {x = 8064, y = -112, z = -1616}
	local marks = {}
	local function key(p) return p.x .. "," .. p.y .. "," .. p.z end
	vector = {}
	function vector.new(x, y, z) return {x = x, y = y, z = z} end
	function vector.copy(v) return {x = v.x, y = v.y, z = v.z} end
	function vector.add(a, b)
		if type(b) == "number" then return {x = a.x + b, y = a.y + b, z = a.z + b} end
		return {x = a.x + b.x, y = a.y + b.y, z = a.z + b.z}
	end
	function vector.multiply(a, s) return {x = a.x * s, y = a.y * s, z = a.z * s} end
	function vector.distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
	local function node_name(pos)
		if marks[key(pos)] then return marks[key(pos)] end
		local x, y, z = pos.x - MINP.x, pos.y - MINP.y, pos.z - MINP.z
		if not inside(x, y, z) then return "default:stone" end
		return name_at(x, y, z)
	end
	local registered = setmetatable({}, {__index = function(_, name)
		return {walkable = SOLID[name] == true}
	end})
	_G.core = {
		registered_nodes = registered,
		get_modpath = function() return repo .. "/mods/PLAYER/grug_expeditions" end,
		get_current_modname = function() return "grug_expeditions" end,
		log = function(_, text) error("unexpected log: " .. tostring(text)) end,
		after = function(seconds, fn, ...) timers[#timers + 1] = {at = clock + seconds, fn = fn, args = {...}} end,
		register_node = function(name, def) rawset(registered, name, def) end,
		register_entity = function(name, def) entity_defs[name] = def end,
		get_node_or_nil = function(pos) return {name = node_name(pos)} end,
		get_node = function(pos) return {name = node_name(pos)} end,
		set_node = function(pos, node) marks[key(pos)] = node.name end,
		add_particle = function() end,
		get_player_by_name = function(name) return players[name] end,
		-- Traps never look at objects: a mob is never asked about.
		get_objects_inside_radius = function() error("a trap looked for objects") end,
		objects_inside_radius = function() error("a trap looked for objects") end,
	}
	core.add_entity = function(pos, name)
		local def = assert(entity_defs[name], "no entity " .. name)
		local object = {pos = vector.copy(pos), velocity = {x = 0, y = 0, z = 0}}
		local ent = setmetatable({object = object}, {__index = def})
		function object.get_luaentity() return not object.removed and ent or nil end
		function object.set_velocity(_, v) object.velocity = vector.copy(v) end
		function object.get_pos() return not object.removed and vector.copy(object.pos) or nil end
		function object.remove() object.removed = true end
		objects[#objects + 1] = object
		return object
	end
	_G.grug_core = {ARMOR_APPLIED_CUSTOM_TYPE = "grug_core:player_armor_applied",
		particles = {register = function() end, play = function() end},
		mono_time = function() return clock end,
		base_pool = function(level)
			level = math.max(1, math.min(60, level))
			return math.floor(20 + 5 * level + 0.66 * level * level + 0.5)
		end,
		apply_player_armor = function(_, damage) return damage end}
	_G.grug_expeditions = {templates = {[ID] = tpl}, definition = function() return {template = ID} end,
		register_on_ready = function(fn) table.insert(hooks.ready, fn) end,
		register_on_enter = function(fn) table.insert(hooks.enter, fn) end,
		register_on_end = function(fn) table.insert(hooks.ended, fn) end}
	-- Round 72 SHIFT: traps.lua hangs Auditor Nemm's two hooks on grug_mobs.
	_G.grug_mobs = {}
	-- Round 73 GAME: traps.lua hears every teleport (the ambush, tools/r73_game).
	_G.grug_home = {register_on_teleport = function() end}
	dofile(repo .. "/mods/PLAYER/grug_expeditions/traps.lua")
	local TR = grug_expeditions.traps
	local function step()
		clock = clock + 0.05
		while true do
			local first
			for index, timer in ipairs(timers) do
				if timer.at <= clock + 1e-9 and (not first or timer.at < timers[first].at) then first = index end
			end
			if not first then break end
			local timer = table.remove(timers, first)
			timer.fn(unpack(timer.args))
		end
		for _, object in ipairs(objects) do
			if not object.removed then
				object.pos = vector.add(object.pos, vector.multiply(object.velocity, 0.05))
				object:get_luaentity():on_step(0.05)
			end
		end
	end
	local function run_for(seconds)
		local stop = clock + seconds
		while clock < stop - 1e-9 do step() end
	end
	local function new_player(name, x, y, z)
		local p = {name = name, hp = 10000, hits = 0}
		p.pos = {x = MINP.x + x, y = MINP.y + y, z = MINP.z + z}
		function p.get_player_name() return name end
		function p.get_pos() return vector.copy(p.pos) end
		function p.get_hp() return p.hp end
		function p.set_hp(_, hp) p.hits, p.hp = p.hits + 1, hp end
		players[name] = p
		return p
	end
	local next_id = 0
	local function new_run(level)
		next_id = next_id + 1
		local run = {id = next_id, expedition = ID, level = level, minp = MINP, inside = {}, state = "ready"}
		for _, fn in ipairs(hooks.ready) do fn(run) end
		return run
	end
	local function end_run(run)
		run.state = "ended"
		for name in pairs(run.inside) do run.inside[name] = nil end
		for _, fn in ipairs(hooks.ended) do fn(run, "empty") end
		players = {}
	end
	-- The choice: per creation, two of each floor group's four, one of each wall group's two;
	-- over many creations every candidate is armed sometimes.
	math.randomseed(72)
	local seen, cells = {}, {}
	for _ = 1, 100 do
		local run = new_run(60)
		local chosen = TR.chosen(run)
		local per = {}
		for _, t in ipairs(chosen.floor) do
			per[t.group] = (per[t.group] or 0) + 1
			seen[t.group .. key(t.cell)] = true
			check(not cells[key(t.cell)] or cells[key(t.cell)] == t.group, "M a cell in one group")
			cells[key(t.cell)] = t.group
		end
		for _, w in ipairs(chosen.wall) do
			per[w.group] = (per[w.group] or 0) + 1
			seen[w.group .. key(w.muzzle)] = true
		end
		check(per.f1 == 2 and per.f2 == 2 and per.f3 == 2 and per.w1 == 1 and per.w2 == 1, "M the picks")
		end_run(run)
	end
	local armed = 0
	for _ in pairs(seen) do armed = armed + 1 end
	eq(armed, 16, "M every candidate is armed in some creation")
	-- A floor trap fires at a player: the ring, the hit 1.5 s later, the mark; nobody else.
	local run = new_run(60)
	local chosen = TR.chosen(run)
	local trap = chosen.floor[1]
	local rel = {x = trap.cell.x - MINP.x, y = trap.cell.y - MINP.y, z = trap.cell.z - MINP.z}
	local victim = new_player("victim", rel.x, rel.y - 0.5, rel.z)
	local far = new_player("far", places.arrival.x, places.arrival.y - 0.5, places.arrival.z)
	run.inside.victim, run.inside.far = true, true
	for _, fn in ipairs(hooks.enter) do fn(run, "victim") end
	run_for(1.0)
	eq(victim.hits, 0, "M nothing before the ring has run")
	run_for(1.0)
	eq(victim.hits, 1, "M the hit after 1.5 s")
	eq(10000 - victim.hp, math.floor(0.45 * 2696 + 0.5), "M 45 % of the level 60 pool")
	eq(far.hits, 0, "M nobody far away")
	eq(marks[key(trap.cell)], "grug_expeditions:trap_mark", "M its mark")
	end_run(run)
	-- The lake: nobody waiting on a top or a landing is hit, at its middle or at its edge
	-- (0.29 over it, the sneak's limit), over 12 s, six periods of both groups; a player in a
	-- gap's middle, on the line, is. A hit bursts on its player and reaches whoever stands
	-- within 2 of it (traps.lua): so the plan's "cross separately".
	local lines_hit = {}
	for attempt = 1, 40 do
		run = new_run(60)
		chosen = TR.chosen(run)
		local waiting = {}
		for i, top in ipairs(TOPS) do
			for _, z in ipairs({(top[2] + top[4] - 1) / 2, top[2] - 0.5 + 0.29, top[4] - 0.5 - 0.29}) do
				for _, x in ipairs({106, 109.5}) do
					local p = new_player(("w%d_%g_%g"):format(i, x, z), x, F - 0.5, z)
					run.inside[p.name] = true
					waiting[#waiting + 1] = p
				end
			end
		end
		for _, fn in ipairs(hooks.enter) do fn(run, waiting[1].name) end
		local launched = #objects
		run_for(12.5)
		check(#objects - launched >= 4, "M both groups fired twice over the waiting")
		for _, p in ipairs(waiting) do eq(p.hits, 0, "M nobody waiting on a top is hit: " .. p.name) end
		for name in pairs(run.inside) do run.inside[name], players[name] = nil, nil end
		local line = chosen.wall[1 + attempt % 2]
		local jumper = new_player("jumper", 107.5, F - 0.5 + 0.6, line.muzzle.z - MINP.z)
		run.inside.jumper = true
		run_for(6.5)
		check(jumper.hits >= 1, "M a player on the line is hit")
		lines_hit[key(line.muzzle)] = true
		end_run(run)
	end
	local covered = 0
	for _ in pairs(lines_hit) do covered = covered + 1 end
	eq(covered, 4, "M every shot line was tried")
	_G.core, _G.grug_core, _G.grug_expeditions, _G.vector, _G.grug_mobs = nil
end

-- ---- N. Lava: five ticks kill; Return Home refused in it inside an Expedition only -----
do
	_G.core = {register_globalstep = function() end,
		get_item_group = function(name, group)
			return group == "lava" and (name == LAVA or name == "default:lava_flowing") and 3 or 0
		end}
	_G.grug_core = {}
	-- Round 81: the per-player passes register through grug_core.
	dofile(repo .. "/tools/r81_passes/all_players_pass.lua")(grug_core, core)
	dofile(repo .. "/mods/CORE/grug_core/environment_damage.lua")
	local reason = {type = "node_damage", from = "engine", node = LAVA}
	check(grug_core.is_engine_lava_damage(reason), "N the engine's lava tick")
	check(grug_core.bypasses_absorb(reason), "N no shield soaks it")
	for _, hp in ipairs({2696, 3000, 4100, 5300}) do
		local tick = grug_core.lava_damage(hp)
		check(5 * tick >= hp and 4 * tick < hp, ("N five ticks kill a full %d"):format(hp))
	end
	-- The central modifier replaces the flat damage with that share (combat.lua).
	local combat = read_file("mods/CORE/grug_core/combat.lua")
	check(combat:find("if grug_core.is_engine_lava_damage(reason) then", 1, true) and
		combat:find("hp_change = -grug_core.lava_damage(max_hp)", 1, true), "N combat.lua takes the share")
	check(read_file("mods/BASE/default/nodes.lua"):match('"default:lava_source".-damage_per_second = 4 %* 2'),
		"N the template's lava ticks")
end
do
	local minp = C.slot_box(1)
	local chat, combat, cooling = {}, false, true
	local function node_name(pos)
		local slot = C.slot_at(pos)
		if slot then
			local x, y, z = pos.x - minp.x, pos.y - minp.y, pos.z - minp.z
			return slot == 1 and inside(x, y, z) and name_at(x, y, z) or "default:stone"
		end
		-- the map: a lava pool below y 1
		return pos.y <= 0 and LAVA or "air"
	end
	local hold
	_G.core = {get_node_or_nil = function(pos) return {name = node_name(pos)} end,
		registered_nodes = setmetatable({}, {__index = function(_, name) return {walkable = SOLID[name] == true} end}),
		get_item_group = function(name, group) return group == "lava" and name == LAVA and 3 or 0 end,
		chat_send_player = function(_, text) chat[#chat + 1] = text end,
		register_on_joinplayer = function() end, register_on_leaveplayer = function() end,
		register_on_dieplayer = function() end}
	_G.grug_home = {get = function() return {id = "inn", pos = {x = 0, y = 10, z = 0}} end}
	_G.grug_core = {in_combat = function() return combat end, release_movement = function() end,
		register_world_exception = function() end, register_lava_hold = function(fn) hold = fn end}
	_G.grug_mounts = {register_summon_guard = function() end}
	_G.grug_mobs = {set_spawn_free_field = function() end}
	dofile(repo .. "/mods/PLAYER/grug_home/travel.lua")
	_G.grug_expeditions = {slot_box = C.slot_box, slot_at = C.slot_at, catalogue = C}
	dofile(repo .. "/mods/PLAYER/grug_expeditions/guard.lua")
	-- The lava hold covers every box and nothing of the map.
	check(hold and hold({x = minp.x + 100, y = minp.y + 5, z = minp.z + 60}), "N the box's lava is held")
	local _, last = C.slot_box(C.SLOTS)
	check(hold({x = last.x, y = last.y, z = last.z}), "N the last box's too")
	check(not hold({x = 0, y = 0, z = 0}), "N the map's lava is not")
	local function at_pos(x, y, z, on_map)
		local pos = on_map and {x = x, y = y, z = z} or {x = minp.x + x, y = minp.y + y, z = minp.z + z}
		return {get_player_name = function() return "ann" end, get_hp = function() return 100 end,
			get_pos = function() return pos end,
			get_meta = function()
				return {get_string = function() return cooling and tostring(os.time() + 600) or "" end}
			end}
	end
	local REFUSED, PASSED = "Cannot return home from the lava.", "Return home is cooling down."
	local function asks(label, want, ...)
		chat = {}
		check(grug_home.return_home(at_pos(...)) == false, label .. ": no trip in this test")
		eq(chat[1], want, label)
	end
	asks("N in the lake's lava", REFUSED, 100.5, 5.2, 60)
	asks("N falling into it", REFUSED, 107.5, 20, 68.5)
	asks("N jumping over a gap", REFUSED, 107.5, 32.2, 62.5)
	-- Sliding down a pillar's face (the engine holds the body's centre 0.3 off it), the
	-- foot's corner on the face itself, either side of it by a rounding, at a node's top
	-- height and between: still a fall (review F1).
	for _, y in ipairs({25.5, 20.3, 12.5}) do
		for _, e in ipairs({0, 1e-6, -1e-6}) do
			asks(("N sliding down P1's face, y %g, %g"):format(y, e), REFUSED, 107.5, y, 69.2 + e)
			asks(("N sliding down P2's face, y %g, %g"):format(y, e), REFUSED, 107.5, y, 67.8 + e)
			asks(("N sliding down P1's side, y %g, %g"):format(y, e), REFUSED, 105.2 + e, y, 72)
		end
	end
	asks("N standing on a pillar", PASSED, 107.5, 31.5, 72)
	asks("N standing, the feet a rounding below the top", PASSED, 107.5, 31.5 - 1e-6, 69.25)
	asks("N standing, a rounding above", PASSED, 107.5, 31.5 + 1e-6, 69.25)
	asks("N at a pillar's edge, the centre over the gap", PASSED, 107.5, 31.5, 69.25)
	asks("N on a landing", PASSED, 100, 31.5, 78)
	asks("N in a room", PASSED, places.arrival.x, places.arrival.y - 0.5, places.arrival.z)
	asks("N lava outside an Expedition", PASSED, 0.5, -2, 0.5, true)
	combat = true
	asks("N combat first", "Cannot return home in combat.", 100.5, 5.2, 60)
	combat = false
	_G.core, _G.grug_home, _G.grug_core, _G.grug_mounts, _G.grug_mobs, _G.grug_expeditions = nil
end

-- ---- O. The lava guard (grug_core/lava_guard.lua) -----------------------------------------
do
	local minp = C.slot_box(1)
	local box = {x = minp.x + 100, y = minp.y + 8, z = minp.z + 60}
	local outside = {x = 0, y = -10, z = 0}
	local loaded, transformed, swaps, nodes = {}, {}, {}, {}
	local function key(p) return p.x .. "," .. p.y .. "," .. p.z end
	local torch_flooded = 0
	_G.core = {
		registered_nodes = {
			air = {},
			[LAVA] = {groups = {lava = 3, liquid = 2}, liquidtype = "source"},
			["default:lava_flowing"] = {groups = {lava = 3, liquid = 2}, liquidtype = "flowing"},
			["default:water_flowing"] = {groups = {water = 3}, liquidtype = "flowing"},
			["grug_core:water_barrier"] = {floodable = true},
			["default:torch_wall"] = {floodable = true,
				on_flood = function() torch_flooded = torch_flooded + 1 return false end},
		},
		register_on_mods_loaded = function(fn) loaded[#loaded + 1] = fn end,
		register_on_liquid_transformed = function(fn) transformed[#transformed + 1] = fn end,
		override_item = function(name, fields)
			for k, v in pairs(fields) do core.registered_nodes[name][k] = v end
		end,
		get_node_or_nil = function(pos) return {name = nodes[key(pos)] or "air"} end,
		swap_node = function(pos, node) swaps[#swaps + 1] = {pos = pos, name = node.name}; nodes[key(pos)] = node.name end,
	}
	_G.grug_core = {WATER_BARRIER = "grug_core:water_barrier"}
	dofile(repo .. "/mods/CORE/grug_core/lava_guard.lua")
	grug_core.register_lava_hold(function(pos) return C.slot_at(pos) ~= nil end)
	for _, fn in ipairs(loaded) do fn() end
	local flood = core.registered_nodes["default:torch_wall"].on_flood
	check(flood(box, {name = "default:torch_wall"}, {name = "default:lava_flowing"}) == true and torch_flooded == 0,
		"O no lava floods a torch in a box")
	check(flood(outside, {name = "default:torch_wall"}, {name = "default:lava_flowing"}) == false and torch_flooded == 1,
		"O the map's lava floods as before")
	check(flood(box, {name = "default:torch_wall"}, {name = "default:water_flowing"}) == false and torch_flooded == 2,
		"O water is the water guard's")
	check(core.registered_nodes["grug_core:water_barrier"].on_flood(box, {name = "grug_core:water_barrier"},
		{name = LAVA}) == true, "O the barrier refuses lava in a box")
	local function transform(pos, now, old)
		nodes[key(pos)] = now
		swaps = {}
		for _, fn in ipairs(transformed) do fn({pos}, {{name = old}}) end
		return nodes[key(pos)], #swaps
	end
	local now, n = transform(box, "default:lava_flowing", "air")
	check(now == "grug_core:water_barrier" and n == 1, "O lava flowing into air in a box: set back, a barrier")
	now, n = transform(box, "air", LAVA)
	check(now == LAVA and n == 1, "O lava leaving its place in a box: put back")
	now, n = transform(outside, "default:lava_flowing", "air")
	check(now == "default:lava_flowing" and n == 0, "O the map's lava flows")
	now, n = transform(box, "default:water_flowing", "air")
	check(now == "default:water_flowing" and n == 0, "O water is the water guard's")
	_G.core, _G.grug_core = nil
end

-- ---- P. Duewarden, the names, the quest ----------------------------------------------------
-- Round 89.2 DUE: his own file and body (the Walking Die), his skills there
-- (tools/r892_due); the Sentinel's file holds the Sentinel alone.
local due_file = read_file("mods/ENTITIES/grug_mobs/duewarden.lua")
check(due_file:find('local NAME = "grug_mobs:duewarden"', 1, true) and
	due_file:find("grug_mobs.register_mob(NAME, def)", 1, true), "P Duewarden is registered")
check(due_file:find("local BODY = grug_mobs.boss_bodies.duewarden", 1, true), "P on his own body")
check(not read_file("mods/ENTITIES/grug_mobs/land_guard.lua"):find("duewarden", 1, true), "P not in the Sentinel's file")
check(due_file:find("drops = {},", 1, true) and due_file:find("walk_chance = 0", 1, true),
	"P he drops nothing and stands")
local HP_SCALE = tonumber(due_file:match("local HP_SCALE = (%d+)"))
eq(HP_SCALE, 9, "P his HP: nine elites' (Round 89.2, balance.py)")
check(read_file("mods/ENTITIES/grug_mobs/disposition.lua"):find('classify("aggressive", {"duewarden"', 1, true),
	"P aggressive")
check(read_file("mods/PLAYER/grug_achievements/creatures.lua"):find('"duewarden",', 1, true), "P one of the others")
local json = dofile(repo .. "/tools/r28_b4_quests/json.lua")
local names_text = read_file("mods/ENTITIES/grug_mobs/data/names.json")
check(names_text:find('"world/duewarden/L60-69": "Duewarden"', 1, true), "P his name's slot")
local NC = dofile(repo .. "/mods/ENTITIES/grug_mobs/names_core.lua")
local index = NC.build(json.decode(names_text).names)
for level = row.level, row.max_level do
	eq(NC.lookup(index, "duewarden", nil, level), "Duewarden", "P Duewarden at " .. level)
	eq(NC.lookup(index, "lava_flan", nil, level), "Lava Seep", "P a Seep at " .. level)
	eq(NC.lookup(index, "ember_wisp", nil, level), "Ember Wisp", "P a Wisp at " .. level)
	eq(NC.lookup(index, "land_guard", nil, level), "Bedrock Sentinel", "P a Sentinel at " .. level)
end
eq(NC.lookup(index, "duewarden", nil, nil), "Duewarden", "P the kill objective's one name")
-- The quest: the Seam's shape at 60, the four approved texts.
local home = json.decode(read_file("mods/PLAYER/grug_quests/data/zones/elandor_highcourt.quests.json"))
local quest
for _, q in ipairs(home.quests) do
	if q.id == "capital_last_mint" then quest = q end
end
check(quest ~= nil, "P the quest lives in its first variant's file")
eq(quest.title, "Party: The Last Mint", "P the title")
eq(quest.level, 60, "P level 60, open from 58")
eq(quest.line, "guild", "P the guild leaders' line")
check(quest.optional == true and quest.group == true, "P optional, a group quest")
eq(quest.story, nil, "P no story flag")
eq(#quest.requires, 0, "P it requires nothing")
eq(quest.rewards.weight, 4, "P weight 4")
eq(quest.rewards.items, nil, "P no item")
eq(quest.rewards.reputation, nil, "P no reputation")
eq(#quest.objectives, 1, "P one objective")
eq(quest.objectives[1].type, "kill", "P a kill")
eq(quest.objectives[1].roles[1], "duewarden", "P Duewarden")
eq(quest.objectives[1].count, 1, "P once")
eq(quest.objectives[1].area, nil, "P at any level, in no area")
local doc = read_file("docs/planning/round72-last-mint.md")
local function approved(head)
	local at_head = assert(doc:find("**" .. head .. "**", 1, true), head)
	return doc:match("\n> ([^\n]+)\n", at_head)
end
local TEXTS = {accord = {approved("The Accord \226\128\148 offer"), approved("The Accord \226\128\148 completion")},
	throng = {approved("The Throng \226\128\148 offer"), approved("The Throng \226\128\148 completion")}}
local VARIANTS = {
	{"elandor_highcourt", "highcourt", "accord"}, {"elandor_dur_brannoc", "dur_brannoc", "accord"},
	{"elandor_lethariel", "lethariel", "accord"}, {"kragmar_gor_drazhak", "gor_drazhak", "throng"},
	{"kragmar_kezamba", "kezamba", "throng"}, {"kragmar_nhal_veyr", "nhal_veyr", "throng"},
}
eq(#quest.variants, #VARIANTS, "P six variants")
for i, want in ipairs(VARIANTS) do
	local v = quest.variants[i]
	eq(v.zone, want[1], "P variant " .. i)
	eq(v.givers[1], "r58_guild_leader_" .. want[2], "P the leader of " .. want[2])
	eq(v.turnins, nil, "P turned in at the giver")
	eq(v.text, TEXTS[want[3]][1], "P the offer in " .. want[2])
	eq(v.completion, TEXTS[want[3]][2], "P the completion in " .. want[2])
end
-- The giver names the plan gives are the guild leaders'.
local npcs = read_file("mods/PLAYER/grug_quests/npcs.lua")
for _, title in ipairs({"Alis Cartwright", "Hadrin Beamset", "Caelir Veinward", "Drava Flintshoulder",
		"Iven Lastshift", "Ombali Ropekeeper"}) do
	check(npcs:find('title = "' .. title .. '"', 1, true), "P a guild leader: " .. title)
end
eq(tonumber(read_file("mods/PLAYER/grug_quests/validate.lua"):match("V%.EXPEDITION_TARGETS%.duewarden = (%d+)")),
	row.level, "P the game's validator")
eq(tonumber(read_file("tools/r28_design/validate.py"):match('EXPEDITION_TARGETS%["duewarden"%] = (%d+)')),
	row.level, "P the design validator")
check(read_file("tools/r60_capitals/build_structure.py"):find('"id": "capital_last_mint"', 1, true), "P the builder's row")

-- ---- Q. The user's room rules, by the shared proof ------------------------------------
-- Round 72 PROOF (round72-plan.md section 2.9) and Round 73 (the concept section 7): every
-- rule of tools/expedition_templates/proofs.lua. No pack can be walked round: every floor
-- cell of a pack's room noticed by that pack, and no walk from its way in to its way on,
-- or to the ore after it (a hand's reach, 4 nodes), keeps out of every cell it notices.
-- The ways are passage cells no pack notices. Duewarden is left out: the reward door holds
-- until he dies (section K). The lake's leaps are part of the floor's walk.
-- Round 73 lane MINT: every rule on (no report switch). The mouths are the floor cells
-- just outside a room's box beside one inside it (the passages' ends); the ambush markers
-- are normal Seeps, 1 x 1.7 nodes.
do
	local WAYS = {pack_a = {{40, 108}, {70, 86}, {WANT[1][2], WANT[1][3]}}, pack_b = {{90, 86}, {108, 84}},
		pack_c = {{108, 38}, {88, 30}, {WANT[2][2], WANT[2][3]}}, pack_d = {{88, 50}, {64, 42}}}
	local function in_box(x, z)
		for _, r in ipairs(ROOM_BOX) do
			if x >= r[1] and x < r[3] and z >= r[2] and z < r[4] then return true end
		end
		return false
	end
	-- The passages' own ends and junctions (passages.py `mouth(0) + mouth(1)`, the source's
	-- `build.mouths`, printed from it: regenerate when a passage moves). The flue run's east
	-- end is left out on purpose: a dead end at its lava fall, not a mouth (Round 73 review).
	local PASSAGE_MOUTHS = (
		"29,104 30,105 30,106 30,107 30,108 31,19 31,20 31,21 31,22 31,23 31,24 31,109 50,23 51,20 51,21 " ..
		"51,22 52,18 52,19 53,103 54,104 54,105 54,106 54,107 55,108 61,38 61,51 62,38 62,51 63,37 63,50 " ..
		"64,37 64,50 65,37 65,50 66,36 66,49 67,36 67,95 68,95 69,95 70,95 71,95 72,95 76,58 76,59 76,60 " ..
		"76,61 76,62 77,58 77,59 77,60 77,61 77,62 91,90 92,88 92,89 93,87 93,88 94,86 94,87 96,94 96,95 " ..
		"97,17 97,18 97,19 97,20 97,21 97,22 97,93 97,94 98,92 99,91 105,26 105,41 105,81 106,26 106,41 " ..
		"106,81 106,93 107,26 107,40 107,80 107,81 107,93 108,26 108,40 108,80 108,93 109,25 109,39 109,40 " ..
		"109,80 109,92 109,93 110,25 110,39 110,79 110,80 110,92 111,25 111,79 111,92 112,79 ")
	local mouths = {}
	for x, z in PASSAGE_MOUTHS:gmatch("(%d+),(%d+)") do mouths[#mouths + 1] = {tonumber(x), tonumber(z)} end
	for _, cell in ipairs(map.list) do
		if not in_box(cell.x, cell.z) then
			for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
				if floor_at(cell.x + d[1], cell.z + d[2]) and in_box(cell.x + d[1], cell.z + d[2]) then
					mouths[#mouths + 1] = {cell.x, cell.z}
					break
				end
			end
		end
	end
	-- The Sentinel and Duewarden, 2.61 at the elite tier's 1.4 (levels.lua), the tallest.
	local spec = {name = ID, tallest = 2.61 * 1.4, ambushes = 2, packs = {}, mouths = mouths,
		sizes = {["grug_mobs:lava_flan"] = {1, 1.7}}}
	for _, key in ipairs({"pack_a", "pack_b", "pack_c", "pack_d", "boss"}) do
		local r = PACK_ROOM[key]
		-- Duewarden's hall is fighting floor (light, no ambush) but not covered: the door
		-- holds until he dies (section K).
		spec.packs[key] = {spots = packs[key], ways = WAYS[key], cover = key ~= "boss",
			room = function(x, z) return x >= r[1] and x < r[3] and z >= r[2] and z < r[4] end}
	end
	print(("mouths: %d cells"):format(#mouths))
	PR.enforce(PR.prove(map, spec), check, nil)
end

print(("R72 MINT PORTABLE PASS checks=%d"):format(checks))
