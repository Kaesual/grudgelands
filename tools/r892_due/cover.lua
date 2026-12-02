-- Round 89.2 lane DUE: the press's cover map (LuaJIT). For every floor cell of
-- Duewarden's hall (the envelope boss_room_min..max) of the BUILT template: which of
-- the press's two eyes sees a player standing there, by the press's own test
-- (tools/r892_due/hall.lua). Prints the counts and the hidden patches (4-connected),
-- and with OUT writes the grid cover_map.py draws:
--
--   luajit tools/r892_due/cover.lua [REPO] [OUT]
--
-- The grid: one line per z (the envelope's), one character per x:
--   # no floor   C a column   P the press   B both eyes see it   W only the west eye
--   E only the east eye   . hidden from both   (lower case: a stair cell)
-- then `place <name> <x> <z>` lines for the eyes, the dues' places and his marker,
-- and `patch <n> <cells> <cx> <cz> <distance from the arena's middle>`.
local repo = arg and arg[1] or "."
local out = arg and arg[2]
local H = dofile(repo .. "/tools/r892_due/hall.lua")(repo)
local tpl, env = H.tpl, H.ENVELOPE

-- The arena's middle (last_mint.py: relief.pit(64, 25, ...)) and his marker.
local MIDDLE = {x = 64, z = 25}
local boss
for _, row in ipairs(tpl.encounters) do
	if row.room == "boss" then boss = row.pos end
end

local by = {}
local hidden = {}
local counts = {both = 0, west = 0, east = 0, none = 0, all = 0}
for _, cell in ipairs(H.cells) do
	local seen = H.seen_by(cell)
	local kind = seen[1] and seen[2] and "B" or seen[1] and "W" or seen[2] and "E" or "."
	counts.all = counts.all + 1
	if kind == "B" then counts.both = counts.both + 1
	elseif kind == "W" then counts.west = counts.west + 1
	elseif kind == "E" then counts.east = counts.east + 1
	else
		counts.none = counts.none + 1
		hidden[cell.x .. "," .. cell.z] = cell
	end
	if cell.feet == cell.h - 1 then kind = kind:lower() end
	by[cell.x .. "," .. cell.z] = kind
end

-- The hidden patches.
local patches, seen = {}, {}
for k, cell in pairs(hidden) do
	if not seen[k] then
		local list, stack = {}, {cell}
		seen[k] = true
		while #stack > 0 do
			local c = table.remove(stack)
			list[#list + 1] = c
			for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
				local nk = (c.x + d[1]) .. "," .. (c.z + d[2])
				if hidden[nk] and not seen[nk] then
					seen[nk] = true
					stack[#stack + 1] = hidden[nk]
				end
			end
		end
		local sx, sz, near = 0, 0, math.huge
		for _, c in ipairs(list) do
			sx, sz = sx + c.x, sz + c.z
			near = math.min(near, math.sqrt((c.x - boss.x) ^ 2 + (c.z - boss.z) ^ 2))
		end
		local cx, cz = sx / #list, sz / #list
		patches[#patches + 1] = {n = #list, cx = cx, cz = cz, near = near,
			d = math.sqrt((cx - MIDDLE.x) ^ 2 + (cz - MIDDLE.z) ^ 2)}
	end
end
table.sort(patches, function(a, b)
	if a.n ~= b.n then return a.n > b.n end
	return a.cz < b.cz or a.cz == b.cz and a.cx < b.cx
end)

print(("cover: %d floor cells in the hall; both eyes see %d, only the west %d, only the east %d, hidden %d"):format(
	counts.all, counts.both, counts.west, counts.east, counts.none))
for i, p in ipairs(patches) do
	print(("patch %d: %d cells about (%.1f, %.1f), %.1f from the arena's middle, nearest %.1f from his marker"):format(
		i, p.n, p.cx, p.cz, p.d, p.near))
end

if out then
	local columns = {}
	for _, c in ipairs({{53, 18, 55, 20}, {73, 18, 75, 20}, {53, 28, 55, 30}, {73, 28, 75, 30}}) do
		for x = c[1], c[3] - 1 do
			for z = c[2], c[4] - 1 do columns[x .. "," .. z] = true end
		end
	end
	local handle = assert(io.open(out, "w"))
	handle:write(("envelope %d %d %d %d\n"):format(env.x0, env.z0, env.x1, env.z1))
	for z = env.z0, env.z1 do
		local row = {}
		for x = env.x0, env.x1 do
			local k = x .. "," .. z
			row[#row + 1] = by[k] or columns[k] and "C" or (x >= 58 and x < 70 and z >= 8 and z < 12) and "P" or "#"
		end
		handle:write(table.concat(row), "\n")
	end
	for _, name in ipairs({"press_eye_west", "press_eye_east", "dues_west", "dues_east"}) do
		local p = tpl.places[name]
		handle:write(("place %s %d %d\n"):format(name, p.x, p.z))
	end
	handle:write(("place boss %d %d\n"):format(boss.x, boss.z))
	for i, p in ipairs(patches) do
		handle:write(("patch %d %d %.1f %.1f %.1f %.1f\n"):format(i, p.n, p.cx, p.cz, p.d, p.near))
	end
	handle:write(("counts %d %d %d %d %d\n"):format(counts.all, counts.both, counts.west, counts.east, counts.none))
	handle:close()
end
return {counts = counts, patches = patches}
