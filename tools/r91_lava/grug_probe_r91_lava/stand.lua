-- Round 91 LAVA: the stand-in arena (plain Lua 5.1, no engine call), built by
-- the fixture (tools/r91_lava/portable_test.lua) in its fake world and by the
-- probe (init.lua beside this file) in one map chunk of the Nether band. The
-- hall of the encounter design (section 2.2) shrunk to one chunk: a terraced
-- plateau of radius 16 (rim at the floor F, middle ring F + 1, crown F + 2; 13
-- until Round 91.1) in a lava lake one row deep two below the floor (LAKE past
-- the rim: the real lake's 7.5 and more do not fit the chunk beside the path),
-- a path three wide and 34 long over the lake to a short beach. No stairs: the height grid is what the
-- writer reads, and a rise of one is a rise of one.
--
-- Node keys: rock, air, lava (Nether lava); the builder resolves them.
local M = {}

M.PLATEAU_R, M.MIDDLE_R, M.CROWN_R = 16, 11.5, 6.5
M.PATH_LENGTH, M.BEACH_DEPTH, M.LAKE = 34, 4, 5

local function p(x, y, z) return {x = x, y = y, z = z} end

-- The plateau's level over the floor at offset (dx, dz) from its centre: 0
-- the rim, 1 the middle ring, 2 the crown; nil off the plateau.
function M.level(dx, dz)
	local d2 = dx * dx + dz * dz
	if d2 > M.PLATEAU_R * M.PLATEAU_R then return nil end
	if d2 <= M.CROWN_R * M.CROWN_R then return 2 end
	if d2 <= M.MIDDLE_R * M.MIDDLE_R then return 1 end
	return 0
end

-- The stand round the plateau's centre column `c` (c.y = F, the rim's floor).
function M.new(c)
	local S = {c = c, F = c.y}
	local F, cx, cz = c.y, c.x, c.z
	local beach_x = cx - M.PLATEAU_R - M.PATH_LENGTH -- the path's first column
	-- The arena's box (the session's): the beach to the pool's far wall, from
	-- the row over the lake to 10 over the crown.
	local far = M.PLATEAU_R + M.LAKE
	S.minp = p(beach_x - M.BEACH_DEPTH, F - 1, cz - far)
	S.maxp = p(cx + far, F + 12, cz + far)
	S.shell_min = p(S.minp.x - 2, F - 4, S.minp.z - 2)
	S.shell_max = p(S.maxp.x + 2, F + 15, S.maxp.z + 2)

	-- The fills in order, later ones win.
	local fills = {}
	local function add(node, a, b) fills[#fills + 1] = {node = node, minp = a, maxp = b} end
	add("rock", S.shell_min, S.shell_max)
	add("air", p(S.minp.x, F - 1, S.minp.z), p(S.maxp.x, F + 14, S.maxp.z))
	add("lava", p(beach_x, F - 2, S.minp.z), p(S.maxp.x, F - 2, S.maxp.z))
	add("rock", p(S.minp.x, F - 1, S.minp.z), p(beach_x - 1, F, S.maxp.z))
	add("rock", p(beach_x, F - 2, cz - 1), p(cx - M.PLATEAU_R, F, cz + 1))
	for dx = -M.PLATEAU_R, M.PLATEAU_R do
		for dz = -M.PLATEAU_R, M.PLATEAU_R do
			local level = M.level(dx, dz)
			if level then add("rock", p(cx + dx, F - 2, cz + dz), p(cx + dx, F + level, cz + dz)) end
		end
	end
	S.fills = fills

	-- The height grid the writer should read: heights[x][z] = floor y.
	local heights = {}
	for x = S.minp.x, S.maxp.x do
		local column = {}
		for z = S.minp.z, S.maxp.z do
			local level = M.level(x - cx, z - cz)
			if level then
				column[z] = F + level
			elseif x < beach_x then
				column[z] = F
			elseif x <= cx - M.PLATEAU_R and z >= cz - 1 and z <= cz + 1 then
				column[z] = F
			end
		end
		heights[x] = column
	end
	S.heights = heights
	return S
end

-- The feet cells of the path (3 x 34), from the beach toward the plateau.
function M.path_cells(S)
	local cells = {}
	local x0 = S.c.x - M.PLATEAU_R - M.PATH_LENGTH
	for x = x0, x0 + M.PATH_LENGTH - 1 do
		for dz = -1, 1 do cells[#cells + 1] = p(x, S.F + 1, S.c.z + dz) end
	end
	return cells
end

-- The feet cells of the plateau, ring by ring from the rim's edge inward.
function M.plateau_cells(S)
	local cells = {}
	local R = M.PLATEAU_R
	for dx = -R, R do
		for dz = -R, R do
			local level = M.level(dx, dz)
			if level then
				cells[#cells + 1] = {x = S.c.x + dx, y = S.F + level + 1, z = S.c.z + dz,
					d2 = dx * dx + dz * dz}
			end
		end
	end
	table.sort(cells, function(a, b)
		if a.d2 ~= b.d2 then return a.d2 > b.d2 end
		if a.x ~= b.x then return a.x < b.x end
		return a.z < b.z
	end)
	return cells
end

-- The column (section 2.2): 3 x 3, 10 high, over the pool beyond the far rim
-- (2 to 4 past it).
function M.column_cells(S)
	local cells = {}
	for y = S.F - 1, S.F + 8 do
		for dx = M.PLATEAU_R + 2, M.PLATEAU_R + 4 do
			for dz = -1, 1 do cells[#cells + 1] = p(S.c.x + dx, y, S.c.z + dz) end
		end
	end
	return cells
end

-- The beach's feet cells (the bound's test needs more than MAX_LIVE cells:
-- 797 + 102 + 90 + 172 = 1,161 against 1,050).
function M.beach_cells(S)
	local cells = {}
	for x = S.minp.x, S.c.x - M.PLATEAU_R - M.PATH_LENGTH - 1 do
		for z = S.minp.z, S.maxp.z do cells[#cells + 1] = p(x, S.F + 1, z) end
	end
	return cells
end

return M
