-- Round 89.2 lane MODELS portable test (round89.2-plan.md §3 "The body table", §4
-- MODELS): the three picked boss bodies as the game carries them.
--   S  the table's shape: grug_mobs.boss_bodies[flintback|auditor_nemm|duewarden] with
--      its mesh and textures present in grug_mobs (Duewarden's three heat states), the
--      visual size and both boxes at the normal tier, so that the elite tier's scale
--      (levels.lua, read from the file) makes them the draft's sizes;
--   F  the frames: every animation range and named clip inside its file's frames (the
--      B3D's own ANIM chunk), each the draft's clip (measure.lua, build.py's output),
--      every speed positive, only the roll looping, the death holding its last frame;
--   B  the boxes against the bodies (measure.lua): feet at the origin, the collision
--      box square and as tall as the standing body, the selection box round the
--      standing body and turning with it, Flintback's curled width;
--   R  the boxes against the rooms: the collision box's walk-grid class at the elite
--      size (the grids are built for bodies up to two nodes wide), the boss marker of
--      each room's built template on the grid for that class, the share of the boss
--      room's floor the class reaches from it (printed), and the highest pose under the
--      room's overhead (the draft's measurement, tools/boss_draft/models/clips.json).
-- Usage (repo root): luajit tools/r892_models/portable_test.lua [REPO]
-- Prints "R892 MODELS PORTABLE PASS checks=<n>" or raises.
local repo = arg[1] or "."
local checks = 0
local function check(ok, label)
	checks = checks + 1
	if not ok then error("FAIL " .. label, 2) end
end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-9) end
local function read(path)
	local handle = io.open(repo .. "/" .. path, "rb")
	if not handle then return nil end
	local text = handle:read("*a")
	handle:close()
	return text
end
local MOBS = "mods/ENTITIES/grug_mobs/"

grug_mobs = {}
dofile(repo .. "/" .. MOBS .. "boss_bodies.lua")
local bodies = grug_mobs.boss_bodies
local measure = dofile(repo .. "/tools/r892_models/measure.lua")

local ELITE = tonumber(read(MOBS .. "levels.lua"):match("\telite = {[^}]-scale = ([%d%.]+)"))
check(ELITE == 1.4, "S0 the elite tier's scale is 1.4 (levels.lua)")

local BOSSES = {"flintback", "auditor_nemm", "duewarden"}
local SKILLS = {
	flintback = {stamp = "Stamp", curl = "Curl", roll = "Roll", dazed = "Dazed"},
	auditor_nemm = {marked_spot = "Marked spot", shift_change = "Shift change",
		wage_brand = "Wage brand"},
	duewarden = {die_strike = "Die strike", press_call = "Press call", dues = "Dues"},
}
-- the mobs_redo animation names and the draft's clips they play
local BASIC = {stand = "Stand", walk = "Walk", run = "Walk", punch = "Attack", die = "Die"}

-- ---- S. The shape ------------------------------------------------------------------------
local count = 0
for _ in pairs(bodies) do count = count + 1 end
check(count == 3, "S1 three bodies, no more")
for _, boss in ipairs(BOSSES) do
	local b = bodies[boss]
	check(type(b) == "table", "S2 " .. boss .. " has a body")
	check(type(b.mesh) == "string" and read(MOBS .. "models/" .. b.mesh) ~= nil,
		"S3 " .. boss .. "'s mesh is in grug_mobs/models")
	check(type(b.textures) == "table" and #b.textures == 1, "S4 " .. boss .. ": one texture, one buffer")
	for _, tex in ipairs(b.textures) do
		check(read(MOBS .. "textures/" .. tex) ~= nil, "S5 " .. tex .. " is in grug_mobs/textures")
	end
	check(near(b.visual_size.x * ELITE, 1, 1e-9) and near(b.visual_size.y * ELITE, 1, 1e-9),
		"S6 " .. boss .. ": the elite tier draws the file at its own size")
	check(#b.collisionbox == 6 and #b.selectionbox == 6, "S7 " .. boss .. ": two boxes of six")
	check(b.no_tint == true, "S8 " .. boss .. ": no tier tint over the painted body")
	check(type(b.animation) == "table" and type(b.clips) == "table", "S9 " .. boss .. ": animation and clips")
	local n = 0
	for _ in pairs(b.clips) do n = n + 1 end
	local want = 0
	for name in pairs(SKILLS[boss]) do
		want = want + 1
		check(b.clips[name] ~= nil, "S10 " .. boss .. " has the clip " .. name)
	end
	check(n == want, "S11 " .. boss .. ": the named clips and no others")
end
local heat = bodies.duewarden.heat_textures
check(heat and #heat == 3 and heat[1] == bodies.duewarden.textures[1], "S12 Duewarden: three heat states, the rest first")
for _, tex in ipairs(heat) do check(read(MOBS .. "textures/" .. tex) ~= nil, "S13 " .. tex .. " is shipped") end
check(heat[2] ~= heat[3] and read(MOBS .. "textures/" .. heat[2]) ~= read(MOBS .. "textures/" .. heat[3])
	and read(MOBS .. "textures/" .. heat[1]) ~= read(MOBS .. "textures/" .. heat[2]), "S14 three different heat textures")
check(bodies.flintback.rolled and bodies.auditor_nemm.rolled == nil, "S15 only Flintback rolls")

-- ---- F. The frames -----------------------------------------------------------------------
-- The frame count of a B3D's ANIM chunk: "ANIM", size, flags, frames, fps (little endian).
local function le32(s, at)
	local a, b, c, d = s:byte(at, at + 3)
	local v = a + b * 256 + c * 65536 + d * 16777216
	return v >= 2147483648 and v - 4294967296 or v
end
for _, boss in ipairs(BOSSES) do
	local b, m = bodies[boss], measure[boss]
	local data = read(MOBS .. "models/" .. b.mesh)
	check(data:sub(1, 4) == "BB3D", "F1 " .. b.mesh .. " is a B3D file")
	local at = data:find("ANIM", 1, true)
	check(at ~= nil and data:find("ANIM", at + 1, true) == nil, "F2 " .. b.mesh .. ": one ANIM chunk")
	local frames = le32(data, at + 12)
	check(frames == m.frames, "F3 " .. b.mesh .. ": " .. frames .. " frames, the draft's")
	local function inside(first, last, label)
		check(first >= 0 and last > first and last <= frames - 1, "F4 " .. boss .. " " .. label
			.. " inside the file's frames 0.." .. (frames - 1))
	end
	local a = b.animation
	local names = {}
	for k in pairs(BASIC) do names[#names + 1] = k end
	if a.shoot_start then names[#names + 1] = "shoot" end
	check((a.shoot_start ~= nil) == (boss == "auditor_nemm"), "F5 only Nemm shoots")
	for _, name in ipairs(names) do
		local first, last, speed = a[name .. "_start"], a[name .. "_end"], a[name .. "_speed"]
		inside(first, last, name)
		local clip = m.clips[BASIC[name] or "Attack"]
		check(first == clip.first and last == clip.last, "F6 " .. boss .. " " .. name .. " plays the draft's "
			.. (BASIC[name] or "Attack"))
		check(type(speed) == "number" and speed > 0, "F7 " .. boss .. " " .. name .. " has its speed")
	end
	check(a.die_loop == false, "F8 " .. boss .. ": the death holds its last frame")
	for name, draft in pairs(SKILLS[boss]) do
		local c = b.clips[name]
		inside(c.frames.x, c.frames.y, name)
		check(c.frames.x == m.clips[draft].first and c.frames.y == m.clips[draft].last,
			"F9 " .. boss .. " " .. name .. " is the draft's " .. draft)
		check(type(c.speed) == "number" and c.speed > 0, "F10 " .. boss .. " " .. name .. " has its speed")
		check(c.loop == (name == "roll"), "F11 " .. boss .. " " .. name .. (name == "roll" and " loops" or " plays once"))
	end
end
-- The roll's speed carries the plan's travel without sliding: 25 frames a turn.
do
	local c, curled = bodies.flintback.clips.roll, measure.flintback.curled
	local turns = 10 / (math.pi * (curled[5] - curled[2]))
	check(math.abs(c.speed - turns * (c.frames.y - c.frames.x + 1)) < 1.5,
		"F12 the roll turns about once per its circumference at 10 nodes a second")
end

-- ---- B. The boxes against the bodies -----------------------------------------------------
local function grown(box)
	local out = {}
	for i = 1, 6 do out[i] = box[i] * ELITE end
	return out
end
for _, boss in ipairs(BOSSES) do
	local b, m = bodies[boss], measure[boss]
	local c, s = grown(b.collisionbox), grown(b.selectionbox)
	local stand = m.clips.Stand.bounds
	check(c[2] == 0 and s[2] == 0, "B1 " .. boss .. ": the feet at the origin")
	check(near(c[1], -c[4], 1e-9) and near(c[3], -c[6], 1e-9) and near(c[4], c[6], 1e-9),
		"B2 " .. boss .. ": the collision box square round the origin")
	check(math.abs(c[5] - m.stand[5]) < 0.02, "B3 " .. boss .. ": the collision box as tall as the body")
	check(b.selectionbox.rotate == true, "B4 " .. boss .. ": the selection box turns with the body")
	for i = 1, 3 do
		check(s[i] <= stand[i] + 0.01 and s[i] > stand[i] - 0.1, "B5 " .. boss .. " selection side " .. i
			.. " at the standing body")
		check(s[i + 3] >= stand[i + 3] - 0.01 and s[i + 3] < stand[i + 3] + 0.1, "B6 " .. boss
			.. " selection side " .. (i + 3) .. " at the standing body")
	end
end
do
	local r, curled = bodies.flintback.rolled, measure.flintback.curled
	check(math.abs(r.width * ELITE - (curled[4] - curled[1])) < 0.01
		and math.abs(r.height * ELITE - (curled[5] - curled[2])) < 0.01, "B7 Flintback's rolled size is the curl's")
	local c = grown(bodies.flintback.collisionbox)
	check(r.width * ELITE <= c[4] - c[1], "B8 ... and no wider than his collision box")
end

-- ---- R. The boxes against the rooms ------------------------------------------------------
local T = dofile(repo .. "/mods/PLAYER/grug_expeditions/template.lua")
local W = dofile(repo .. "/mods/PLAYER/grug_expeditions/walkgrid.lua")
local _, ffi = pcall(require, "ffi")
ffi.cdef[[int uncompress(uint8_t *dest, unsigned long *destLen, const uint8_t *src, unsigned long srcLen);]]
local zlib = ffi.load("z")
local function inflate(bytes)
	local out, size = ffi.new("uint8_t[?]", 4194304), ffi.new("unsigned long[1]", 4194304)
	assert(zlib.uncompress(out, size, bytes, #bytes) == 0)
	return ffi.string(out, size[0])
end
-- the draft's overhead over each marker (clips.json room_measurements)
local clips_json = read("tools/boss_draft/models/clips.json")
local function overhead(room)
	local block = clips_json:match('"' .. room .. '": (%b{})')
	return tonumber(block:match('"overhead": (%d+)'))
end
local ROOMS = {flintback = {"stilled_seam", "seam"}, auditor_nemm = {"second_shift", "shift"},
	duewarden = {"last_mint", "mint"}}
local report = {}
for _, boss in ipairs(BOSSES) do
	local tpl = T.parse(read("mods/PLAYER/grug_expeditions/templates/" .. ROOMS[boss][1] .. ".exp"),
		inflate, ROOMS[boss][1])
	local g = W.new(tpl)
	local marker
	for _, row in ipairs(tpl.encounters) do
		if row.tier == "boss" then
			check(row.mob == "grug_mobs:" .. boss and not marker, "R1 " .. ROOMS[boss][1] .. "'s one boss is " .. boss)
			marker = row.pos
		end
	end
	local a, b = tpl.places.boss_room_min, tpl.places.boss_room_max
	check(marker and a and b, "R2 " .. ROOMS[boss][1] .. " names its boss and his room")
	local x0, x1, z0, z1 = math.min(a.x, b.x), math.max(a.x, b.x), math.min(a.z, b.z), math.max(a.z, b.z)
	local c = grown(bodies[boss].collisionbox)
	local width = math.max(c[4] - c[1], c[6] - c[3])
	local class = W.class(width)
	check(class <= 2, "R3 " .. boss .. " (" .. width .. " nodes) is a body the grids are built for")
	local function reach(cls)
		local t = W.cell(g, marker.x, marker.y, marker.z, cls, false)
		if not t then return nil, 0 end
		local n = 0
		for i in pairs(W.distances(g, t, cls, false)) do
			local x, z = W.xz(g, i)
			if x >= x0 and x <= x1 and z >= z0 and z <= z1 then n = n + 1 end
		end
		return t, n
	end
	local t, cells = reach(class)
	local _, all = reach(1)
	check(t ~= nil, "R4 " .. boss .. "'s marker is on the grid for his class " .. class)
	check(cells > 0 and cells <= all, "R5 " .. boss .. " walks his room's floor")
	local top = 0
	for _, row in pairs(measure[boss].clips) do top = math.max(top, row.bounds[5]) end
	check(top < overhead(ROOMS[boss][2]), "R6 " .. boss .. "'s highest pose (" .. top .. ") under the room's overhead")
	report[#report + 1] = string.format("%s: %.2f wide, class %d; from his marker he reaches %d of the %d floor"
		.. " cells of his room a one-node body reaches (%.0f %%); highest pose %.2f, overhead %d",
		boss, width, class, cells, all, 100 * cells / all, top, overhead(ROOMS[boss][2]))
end

for _, line in ipairs(report) do print("  " .. line) end
print("R892 MODELS PORTABLE PASS checks=" .. checks)
