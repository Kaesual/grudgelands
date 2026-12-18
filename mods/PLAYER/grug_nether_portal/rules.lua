--
-- Round 90 lane ENTRY: the Nether's portals, their pure rules (round90-plan.md
-- section 4, nether-concept.md section 2). init.lua is the engine half;
-- tools/r90_entry/portable_test.lua drives this file directly. Plain Lua 5.1,
-- no `core` call, no globals.
--
-- A portal is an upright gate, the same at both ends: a frame five nodes wide
-- and four high (two posts, a lintel with a keystone at its middle) round a
-- glowing pane three wide and three high, one node deep. `base` is the pane's
-- bottom-centre cell (the feet row of someone standing before it), `axis`
-- the direction the gate's plane runs in ("x" or "z") and `side` (+1 or -1)
-- the way its front faces along the other axis. A trip arrives FRONT cells in
-- front of the pane's centre.
--
local M = {}

-- The gate: level 60 and Isquarre the Tithe-Eater defeated once (the user's
-- ruling of 2026-12-02, replacing Round 90's "his quest turned in"). The
-- defeat is the character's own count of his kills, DEFEATS: the counter
-- grug_achievements keeps in player meta for "The Last Claim Denied", one
-- for every kill the boss ledger credits (grug_mobs/bosses.lua: each
-- participant in range or within the death grace), from the moment he falls.
-- A character who turned in either faction's quest against him (QUESTS)
-- passes as before, so nobody who passed Round 90's gate is shut out.
M.DEFEATS = "boss:rift"
M.QUESTS = {"accord_main_collector", "throng_main_finale"}
M.LEVEL = 60
-- Each faction's finale, whose chain of prerequisites is its story: the
-- refusal for Isquarre names the character's next quest of it (Round 91.1
-- ruling 4, grug_quests story.lua).
M.FINALE = {accord = "accord_main_collector", throng = "throng_main_finale"}

-- The movement hold of a trip (grug_core's movement aggregator).
M.HOLD = "grug_nether_portal:trip"

-- The arrival in front of the gate, and how far from the clicked node the
-- player may be when the trip goes (the player is held, so only a push moves
-- them).
M.FRONT = 2
M.NEAR = 5

-- The rift's portal: on rings round Isquarre's spot (the site's anchor, where
-- he spawns and to which his leash of 24 binds him; he notices a player 20
-- nodes away). Every ring lies 30 nodes or more from it, so a player at the
-- portal is never seen by him at home; every ring lies inside the rift's
-- range (48), so the rift's own pass places the portal and shows its motes.
-- The site is a small pad in steep land (Tombroad Ambush, measured on seed
-- 12345: slopes of about a node per node from 15 nodes out), so the rings
-- are dense: every radius, DIRECTIONS directions each.
M.RING_MIN, M.RING_MAX = 30, 44
M.DIRECTIONS = 64
-- The ground is searched this far above and below the anchor.
M.SCAN = 24
-- A footprint column up to FOUNDATION lower than the highest gets frame
-- nodes under the gate; the approach may step down STEP.
M.FOUNDATION = 2
M.STEP = 1

-- The cells a trip up may arrive in, in order (FRONT cells straight in
-- front, then one further, then beside it, then one nearer), each on the
-- gate's ground or a step below it: a node a player placed in front of the
-- portal does not shut the way up.
M.UP_CELLS = {{2, 0}, {3, 0}, {2, -1}, {2, 1}, {1, 0}}

-- The rift's portal guards its ground: the columns of its footprint and of
-- its approach (GUARD_DEPTH in front, the whole width), from GUARD_BELOW rows
-- under its foot up to the sky, so no player's dig or placement, liquid,
-- falling node, growing tree, fire, blast or mob can close the way up or
-- take the floor from under its arrival cells (UP_CELLS lie inside it).
M.GUARD_DEPTH = 3
M.GUARD_BELOW = 2

local floor = math.floor

local function sign(v)
	return v < 0 and -1 or 1
end

-- The cell `d` nodes along the front's direction and `l` along the plane
-- from `base`, `h` rows up.
function M.offset(base, axis, side, d, l, h)
	local y = base.y + (h or 0)
	if axis == "x" then
		return {x = base.x + l, y = y, z = base.z + side * d}
	end
	return {x = base.x + side * d, y = y, z = base.z + l}
end

-- The gate's shape, rows from the foot up, columns l = -2..2 along the
-- plane: "frame" the posts and the lintel, "key" the lintel's keystone,
-- "pane" the glowing surface a player right-clicks.
M.SHAPE = {
	{"frame", "pane", "pane", "pane", "frame"},
	{"frame", "pane", "pane", "pane", "frame"},
	{"frame", "pane", "pane", "pane", "frame"},
	{"frame", "frame", "key", "frame", "frame"},
}
M.WIDTH, M.HEIGHT = 5, #M.SHAPE

-- Every cell of the footprint (the box the placement keeps free).
function M.box(base, axis)
	local out = {}
	for h = 0, M.HEIGHT - 1 do
		for l = -2, 2 do
			out[#out + 1] = M.offset(base, axis, 1, 0, l, h)
		end
	end
	return out
end

-- The cells the gate writes: {pos, part = "frame" | "key" | "pane"}.
function M.cells(base, axis)
	local out = {}
	for h = 0, M.HEIGHT - 1 do
		for l = -2, 2 do
			local part = M.SHAPE[h + 1][l + 3]
			if part ~= "." then
				out[#out + 1] = {pos = M.offset(base, axis, 1, 0, l, h), part = part}
			end
		end
	end
	return out
end

-- The gate's facedir: the pane's node box is thin along z (facedir 0), turned
-- for a gate whose plane runs along z.
function M.facedir(axis)
	return axis == "x" and 0 or 1
end

-- The arrival cell `d` in front and `l` beside the pane's foot.
function M.front(base, axis, side, d, l)
	return M.offset(base, axis, side, d or M.FRONT, l or 0, 0)
end

-- Whether a player may go down: ok, and what is missing ({level = true,
-- boss = true}). `defeats` is the character's DEFEATS count (nil as 0);
-- `held(id)` answers "active", "completed" or nil.
function M.gate(level, defeats, held)
	local missing = {}
	if (level or 0) < M.LEVEL then missing.level = true end
	local done = (defeats or 0) > 0
	for _, id in ipairs(M.QUESTS) do
		if not done and held(id) == "completed" then done = true end
	end
	if not done then missing.boss = true end
	return not (missing.level or missing.boss), missing
end

-- The hint that names what is missing, one feed line each (`boss` is
-- Isquarre's name): the requirement, and where he is missing a second line
-- saying when he rises (Round 91.1 ruling 3; grug_mobs rift_core.lua
-- `eligible` and `may_spawn`). A feed line is one unwrapped HUD text, so the
-- sentences go on lines of their own, each under its key in HINT_KEYS and
-- living NOTICE_LIFE seconds (the feed's default 2.5 s is too short to read
-- them), the next story quest's line (grug_quests story.lua) the third.
M.BOSS_TAIL = "He appears at the rift only for players who have reached the finale of " ..
	"their faction's story questline, and then always, about five minutes after each defeat."
M.NOTICE_LIFE = 15
M.HINT_KEYS = {"nether_portal", "nether_portal_tail"}
M.STORY_KEY = "nether_portal_story"
function M.hint(missing, boss)
	if missing.level and missing.boss then
		return {("The portal does not open for you: reach level %d and defeat %s."):format(M.LEVEL, boss),
			M.BOSS_TAIL}
	elseif missing.level then
		return {("The portal does not open for you: reach level %d."):format(M.LEVEL)}
	end
	return {"The portal does not open for you: defeat " .. boss .. " first.", M.BOSS_TAIL}
end

-- The rift's candidate gates round the anchor, in a fixed order: the rings
-- from the nearest, each from east round, each gate facing the anchor (its
-- front toward it); then the same places with the other three facings.
function M.rift_candidates(anchor)
	local out, others = {}, {}
	for r = M.RING_MIN, M.RING_MAX do
		for k = 0, M.DIRECTIONS - 1 do
			local a = 2 * math.pi * k / M.DIRECTIONS
			local dx, dz = floor(r * math.cos(a) + 0.5), floor(r * math.sin(a) + 0.5)
			local x, z = anchor.x + dx, anchor.z + dz
			local axis, side
			if math.abs(dx) >= math.abs(dz) then
				axis, side = "z", -sign(dx)
			else
				axis, side = "x", -sign(dz)
			end
			out[#out + 1] = {x = x, z = z, axis = axis, side = side}
			for _, f in ipairs({{"x", 1}, {"x", -1}, {"z", 1}, {"z", -1}}) do
				if f[1] ~= axis or f[2] ~= side then
					others[#others + 1] = {x = x, z = z, axis = f[1], side = f[2]}
				end
			end
		end
	end
	for _, c in ipairs(others) do out[#out + 1] = c end
	return out
end

-- The hall's candidate gates: each has GEN's arrival point FRONT cells in
-- front of it. Behind the arrival (seen from the hall's centre) first, along
-- the larger offset, then the other axis; then between the arrival and the
-- centre.
function M.hall_candidates(arrival, centre)
	local dx, dz = arrival.x - centre.x, arrival.z - centre.z
	local sx, sz = sign(dx), sign(dz)
	local along_x = {axis = "z", s = sx, n = "x"}
	local along_z = {axis = "x", s = sz, n = "z"}
	local order = math.abs(dx) >= math.abs(dz) and {along_x, along_z} or {along_z, along_x}
	local out = {}
	for _, away in ipairs({1, -1}) do
		for _, o in ipairs(order) do
			-- the base lies `away * s * FRONT` from the arrival along the normal,
			-- and faces back toward it
			local side = -away * o.s
			local c = {axis = o.axis, side = side}
			if o.n == "x" then
				c.x, c.z = arrival.x - side * M.FRONT, arrival.z
			else
				c.x, c.z = arrival.x, arrival.z - side * M.FRONT
			end
			out[#out + 1] = c
		end
	end
	return out
end

-- Judges a candidate gate `c` ({x, z, axis, side}) in a world `w`:
--   w.ground(x, z)  the top ground node's y of that column, false where there
--                   is none to build on, nil where a node is not loaded;
--   w.stand(pos)    true when pos is ground a gate or a player stands on,
--                   false when not, nil when not loaded;
--   w.clear(pos)    true when pos is free to build in (air, a plant), false,
--                   or nil when not loaded;
--   w.writable(pos) (optional) false where the game must not write;
--   w.passable(pos) (optional) for the approach's cells, which are walked
--                   through and never written: clear by default.
-- `opts.g`: the floor row is fixed (the hall: no foundation, no step, every
-- column on it); otherwise each column's ground is searched, the gate stands
-- on the highest of its five, a column up to FOUNDATION lower gets frame
-- nodes under the gate, and the approach may lie STEP lower.
-- Returns the placement {base, axis, side, fill = {pos...}}, or false and a
-- reason, or nil and "unloaded".
function M.judge(c, w, opts)
	opts = opts or {}
	local function ground(x, z)
		if opts.g then
			local ok = w.stand({x = x, y = opts.g, z = z})
			if ok == nil then return nil end
			return ok and opts.g or false
		end
		return w.ground(x, z)
	end
	local foundation = opts.g and 0 or M.FOUNDATION
	local step = opts.g and 0 or M.STEP
	local heights, g = {}, nil
	local foot = {x = c.x, y = 0, z = c.z}
	for l = -2, 2 do
		local p = M.offset(foot, c.axis, c.side, 0, l, 0)
		local h = ground(p.x, p.z)
		if h == nil then return nil, "unloaded" end
		if not h then return false, "ground" end
		heights[l] = h
		g = math.max(g or h, h)
	end
	local base = {x = c.x, y = g + 1, z = c.z}
	local writes, fill = {}, {}
	for l = -2, 2 do
		local h = heights[l]
		if g - h > foundation then return false, "uneven" end
		for y = h + 1, g do
			local cell = M.offset({x = c.x, y = y, z = c.z}, c.axis, c.side, 0, l, 0)
			fill[#fill + 1] = cell
			writes[#writes + 1] = cell
		end
	end
	for _, pos in ipairs(M.box(base, c.axis)) do
		writes[#writes + 1] = pos
	end
	for _, pos in ipairs(writes) do
		local free = w.clear(pos)
		if free == nil then return nil, "unloaded" end
		if not free then return false, "blocked" end
		if w.writable and not w.writable(pos) then return false, "protected" end
	end
	-- the approach: ground at most a step lower, and room for a player from it
	-- up to the gate's foot
	for d = 1, M.FRONT do
		local p = M.offset(base, c.axis, c.side, d, 0, 0)
		local h = ground(p.x, p.z)
		if h == nil then return nil, "unloaded" end
		if not h or h > g or g - h > step then return false, "approach" end
		for y = h + 1, g + 2 do
			local free = (w.passable or w.clear)({x = p.x, y = y, z = p.z})
			if free == nil then return nil, "unloaded" end
			if not free then return false, "approach" end
		end
	end
	return {base = base, axis = c.axis, side = c.side, fill = fill}
end

-- The first candidate that passes; nil and "unloaded" as soon as one needs a
-- node that is not loaded (the search waits rather than skip it, so its
-- answer depends on the ground alone), or nil and "none". `reasons`, when
-- given, counts each refusal's reason.
function M.choose(candidates, w, opts, reasons)
	for _, c in ipairs(candidates) do
		local placement, why = M.judge(c, w, opts)
		if placement then return placement end
		if placement == nil then return nil, why end
		if reasons then reasons[why] = (reasons[why] or 0) + 1 end
	end
	return nil, "none"
end

-- "a 3, b 1" of a reasons table, sorted by name.
function M.reasons_text(reasons)
	local keys, out = {}, {}
	for k in pairs(reasons) do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in ipairs(keys) do out[#out + 1] = k .. " " .. reasons[k] end
	return table.concat(out, ", ")
end

-- Whether `pos` lies in the ground the portal of `record` guards.
function M.guarded(record, pos)
	local b = record.base
	local x, y, z = floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5)
	if y < b.y - M.GUARD_BELOW then return false end
	local d, l
	if record.axis == "x" then
		l, d = x - b.x, (z - b.z) * record.side
	else
		l, d = z - b.z, (x - b.x) * record.side
	end
	return l >= -2 and l <= 2 and d >= 0 and d <= M.GUARD_DEPTH
end

-- The rift portal's record (mod storage): "x y z axis side" of its base.
function M.encode(p)
	return ("%d %d %d %s %d"):format(p.base.x, p.base.y, p.base.z, p.axis, p.side)
end

function M.decode(text)
	local x, y, z, axis, side = (text or ""):match("^(%-?%d+) (%-?%d+) (%-?%d+) ([xz]) (%-?1)$")
	if not x then return nil end
	return {base = {x = tonumber(x), y = tonumber(y), z = tonumber(z)}, axis = axis,
		side = tonumber(side)}
end

-- Whether a death at `place` (grug_core.nether.place_at) respawns in the
-- hall: anywhere in the band, the border chunk included, when a layout is
-- ready and the character is not behind a Nether reset (RESET moves those).
function M.respawns_in_hall(place, ready, behind)
	return place ~= nil and ready == true and not behind
end

return M
