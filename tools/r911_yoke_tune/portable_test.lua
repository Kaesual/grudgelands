-- Round 91.1 YOKE-TUNE fixture (plain Lua 5.1 / LuaJIT, a fake engine): Yokehorn's pour,
-- marks, the altar's kept columns and the lava's debt after ruling 11, on the REAL rules
-- (yokehorn_rules.lua), the REAL fight (yokehorn.lua), the REAL demonic lava
-- (demonic_lava.lua) and the REAL arena and hall data. The fake engine and the arena are
-- Round 91 BOSS's own (tools/r91_boss/portable_test.lua up to its first group, run as it
-- is), so this fixture fights on exactly what that one does.
--   S  the shared flow: a caller that passes nothing gets 3 steps, 48 cells and 12 s
--   F  the pour's flow: 13 cells and 5 across on flat ground, its cap of 24 down a slope,
--      8 s a cell; a kept column is a wall, a kept source writes nothing
--   A  every pour on the real plateau (each feet cell a source): at most 24 cells, none in
--      the altar's kept columns, every pool gone before the next pour of any phase
--   M  the marks: 2, 3 and 3 by phase; phase 3 marks 3 of 5 and both of 2
--   K  the altar's kept columns in the fight: a pour beside them and on them, a yoke's
--      furrow toward the altar, a dive's flood (a player pays while it runs), the
--      foreclosure takes them
--   D  no debt from standing in his lava
--   T  the pour's shapes on Round 91 LAVA's stand-in plateau (printed for the document)
-- Usage: luajit tools/r911_yoke_tune/portable_test.lua <repo>
local repo = arg[1] or "."

-- ---- Round 91 BOSS's fake engine and arena, cut at its first group --------------------
local H
do
	local f = assert(io.open(repo .. "/tools/r91_boss/portable_test.lua", "rb"))
	local text = f:read("*a")
	f:close()
	local stop = assert(text:find("\n-- ==== B: the definitions", 1, true), "the boss fixture's first group")
	local exports = {"check", "eq", "run", "set", "name_at", "L", "A", "YK", "Y", "D", "N", "P", "at",
		"summon_fight", "to_fight_start", "fight_t", "wipe", "regroup", "GROUP", "alice", "bryn", "cara",
		"dov", "kai", "START", "boss", "lava_count", "off_path", "damage_of", "debt", "die", "revive",
		"join", "new_player", "copy", "hurt_boss", "said_like", "live_objects", "connected"}
	local parts = {}
	for _, name in ipairs(exports) do parts[#parts + 1] = name .. " = " .. name end
	local chunk = assert(loadstring(text:sub(1, stop) ..
		"\nreturn {counts = function() return failures, checks end, " .. table.concat(parts, ", ") .. "}\n",
		"=r91_boss harness"))
	H = chunk()
end
local check, eq, run, set, name_at = H.check, H.eq, H.run, H.set, H.name_at
local L, A, YK, Y, D, P, at = H.L, H.A, H.YK, H.Y, H.D, H.P, H.at
local floor, sqrt = math.floor, math.sqrt
local NODE = L.NODE
local KEEP = Y.altar_keep(D)

-- Every demonic lava cell of a flow's session from the writer's own view: live + pending.
local function busy(s)
	local live, pending = L.count(s)
	return live + pending
end
-- Steps the world until the session holds nothing (or `max` seconds); the seconds it took.
local function until_empty(s, max)
	local t0 = L.now()
	while busy(s) > 0 and L.now() - t0 < max do run(0.05, 0.05) end
	return L.now() - t0
end
-- The demonic lava cells written in [x0, x1] x [z0, z1] (any row in the box).
local function cells_in(x0, x1, z0, z1, y0, y1)
	local out = {}
	for x = x0, x1 do
		for z = z0, z1 do
			for y = y0, y1 do
				if name_at(x, y, z) == NODE then out[#out + 1] = {x = x, y = y, z = z} end
			end
		end
	end
	return out
end
-- The kept columns of the plateau's ground (the altar's own column included), rows round
-- the rim: whether any holds demonic lava now.
local kept_cells = {}
do
	local r = math.ceil(Y.PAY_RADIUS)
	for x = D.node.x - r, D.node.x + r do
		for z = D.node.z - r, D.node.z + r do
			if KEEP(x, z) then
				for y = D.node.y - 3, D.node.y + 3 do kept_cells[#kept_cells + 1] = {x = x, y = y, z = z} end
			end
		end
	end
end
local function kept_lava()
	local n = 0
	for _, c in ipairs(kept_cells) do if name_at(c.x, c.y, c.z) == NODE then n = n + 1 end end
	return n
end

-- A flat pad and a slope away from the hall, in the band (P), each its own session box.
local function pad(x0, x1, z0, z1, level_at)
	local heights = {}
	for x = x0, x1 do
		heights[x] = {}
		for z = z0, z1 do
			local h = P + (level_at and level_at(x, z) or 0)
			heights[x][z] = h
			for y = P - 30, h do set(x, y, z, "grug_nether:brimstone") end
		end
	end
	return {minp = {x = x0, y = P - 30, z = z0}, maxp = {x = x1, y = P + 6, z = z1}, heights = heights}
end

-- ==== S, F: the shared flow and the pour's own ==========================================
do
	eq(L.FLOW_BUDGET, 3, "S the shared budget stays 3")
	eq(L.FLOW_MAX_CELLS, 48, "S the shared cap stays 48")
	eq(L.FLOW_LIFE, 12, "S the shared life stays 12 s")
	eq(Y.POUR_FLOW_BUDGET, 2, "F the pour's budget: 2 level steps")
	eq(Y.POUR_FLOW_CELLS, 24, "F the pour's cap: 24 cells")
	eq(Y.POUR_FLOW_LIFE, 8, "F the pour's life: 8 s")
	local s = assert(L.open(pad(300, 320, 300, 320)))
	local src = {x = 310, y = P + 1, z = 310}
	-- a caller that passes nothing: the shared diamond of 25 that lives 12 s
	local t0 = L.now()
	local f = L.flow(s, src, t0)
	run(1.2)
	eq(#cells_in(300, 320, 300, 320, P + 1, P + 1), 25, "S no arguments: 25 cells on flat ground")
	eq(f.life, 12, "S ... each living 12 s")
	run(12 - 1.2 - 0.3)
	eq(#cells_in(300, 320, 300, 320, P + 1, P + 1), 25, "S ... all still there at 11.7 s")
	local took = until_empty(s, 10)
	check(took > 0.2 and L.now() - t0 <= 12 + 3 * L.FLOW_TICK + 0.2, "S ... gone by 12.75 s")
	-- the pour's numbers: a diamond of 13, 5 across
	t0 = L.now()
	f = L.flow(s, src, t0, Y.POUR_FLOW_LIFE, Y.POUR_FLOW_BUDGET, Y.POUR_FLOW_CELLS)
	run(1.2)
	local cells = cells_in(300, 320, 300, 320, P + 1, P + 1)
	eq(#cells, 13, "F the pour on flat ground: 13 cells")
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, c in ipairs(cells) do
		x0, x1, z0, z1 = math.min(x0, c.x), math.max(x1, c.x), math.min(z0, c.z), math.max(z1, c.z)
	end
	check(x1 - x0 + 1 == 5 and z1 - z0 + 1 == 5, "F ... 5 across each way")
	run(Y.POUR_FLOW_LIFE - 1.2 - 0.3)
	eq(#cells_in(300, 320, 300, 320, P + 1, P + 1), 13, "F ... all still there at 7.7 s")
	until_empty(s, 10)
	check(L.now() - t0 <= Y.POUR_FLOW_LIFE + 2 * L.FLOW_TICK + 0.2, ("F ... and gone by 8.5 s (%.2f)"):format(
		L.now() - t0))
	-- a kept disk beside the source: a wall; a source inside it writes nothing
	local function keep(x, z) return (x - 312) * (x - 312) + (z - 310) * (z - 310) <= 1 end
	f = L.flow(s, src, L.now(), Y.POUR_FLOW_LIFE, Y.POUR_FLOW_BUDGET, Y.POUR_FLOW_CELLS, keep)
	run(1.2)
	cells = cells_in(300, 320, 300, 320, P + 1, P + 1)
	local inside = 0
	for _, c in ipairs(cells) do if keep(c.x, c.z) then inside = inside + 1 end end
	eq(inside, 0, "F a kept column is never written")
	check(#cells > 0 and #cells < 13, "F ... the flow spreads round it (" .. #cells .. " cells)")
	until_empty(s, 10)
	eq(L.flow(s, {x = 312, y = P + 1, z = 310}, L.now(), Y.POUR_FLOW_LIFE, Y.POUR_FLOW_BUDGET,
		Y.POUR_FLOW_CELLS, keep), nil, "F a source in a kept column writes nothing")
	L.close(s)
	run(0.2)
	-- a slope one node down every column: each pour down renews the budget, the cap stops it
	s = assert(L.open(pad(340, 380, 300, 304, function(x) return -(x - 340) end)))
	t0 = L.now()
	f = L.flow(s, {x = 341, y = P, z = 302}, t0, Y.POUR_FLOW_LIFE, Y.POUR_FLOW_BUDGET, Y.POUR_FLOW_CELLS)
	run(8)
	eq(f.written, Y.POUR_FLOW_CELLS, "F down a slope: the cap of 24 (" .. f.written .. " written)")
	until_empty(s, 20)
	local d = L.flow(s, {x = 341, y = P, z = 302}, L.now())
	run(8)
	check(d.written > Y.POUR_FLOW_CELLS and d.written <= L.FLOW_MAX_CELLS,
		"S the shared cap on the same slope: up to 48 (" .. d.written .. ")")
	until_empty(s, 20)
	L.close(s)
	run(0.2)
end

-- ==== A: every pour on the real plateau ==================================================
do
	local s = assert(L.open({minp = D.box.min, maxp = D.box.max,
		heights = L.scan_heights(D.box.min, D.box.max, name_at)}))
	local sources = {}
	for _, c in ipairs(D.plateau) do sources[#sources + 1] = c end
	for _, c in ipairs(D.landing) do sources[#sources + 1] = c end
	for _, sh in ipairs(D.shelves) do
		if sh.kind == "plateau" then for _, c in ipairs(sh.cells) do sources[#sources + 1] = c end end
	end
	local most, longest, in_keep, kept_src, capped, total = 0, 0, 0, 0, 0, 0
	local by_cells = {}
	-- (L.trace sees every written cell of the session: the kept columns' check)
	L.trace = function(kind, r, _, _, result)
		if kind == "appear" and result == "written" and KEEP(r.x, r.z) then in_keep = in_keep + 1 end
	end
	for _, c in ipairs(sources) do
		local t0 = L.now()
		local f = L.flow(s, c, t0, Y.POUR_FLOW_LIFE, Y.POUR_FLOW_BUDGET, Y.POUR_FLOW_CELLS, KEEP)
		if not f then
			kept_src = kept_src + 1
			check(KEEP(c.x, c.z), ("A no flow only from a kept column (%d,%d)"):format(c.x, c.z))
		else
			local took = until_empty(s, 30)
			most = math.max(most, f.written)
			longest = math.max(longest, took)
			if f.written >= Y.POUR_FLOW_CELLS then capped = capped + 1 end
			by_cells[f.written] = (by_cells[f.written] or 0) + 1
			total = total + 1
		end
	end
	L.trace = nil
	local every = math.min(Y.POUR_EVERY[1], Y.POUR_EVERY[2], Y.POUR_EVERY[3])
	print(("A %d pours on the plateau, its shelves and landing: at most %d cells (%d at the cap), " ..
		"the longest pool %.2f s; %d sources in the altar's kept columns write nothing"):format(total, most,
		capped, longest, kept_src))
	local hist = {}
	for n = 1, Y.POUR_FLOW_CELLS do if by_cells[n] then hist[#hist + 1] = n .. ":" .. by_cells[n] end end
	print("A cells:sources " .. table.concat(hist, " "))
	check(most <= Y.POUR_FLOW_CELLS, "A no pour writes more than 24 cells")
	eq(in_keep, 0, "A no pour writes a cell in the altar's kept columns")
	check(kept_src > 0, "A a carrier beside the altar pours nothing there")
	check(longest < every, ("A every pool is gone before the next pour of any phase (%.2f s < %d s)"):format(
		longest, every))
	L.close(s)
	run(0.2)
end

-- The fight's other skills held back (the one under test is set due by hand).
local function hold(f, keep)
	for _, sk in ipairs({"sweep", "pour", "yoke", "collect"}) do
		if sk ~= keep then f.last[sk] = 1e9 end
	end
end
local function marked(list)
	local n = 0
	for _, p in ipairs(list) do if p.statuses.nether_pour then n = n + 1 end end
	return n
end

-- ==== M: the marks by phase ================================================================
local eve = H.new_player("eve", at(0, -5, 1), "throng")
H.join(eve)
do
	eq(Y.pour_count(1, 5), 2, "M phase 1 marks two")
	eq(Y.pour_count(2, 5), 3, "M phase 2 marks three")
	eq(Y.pour_count(3, 5), 3, "M phase 3 marks at most three")
	eq(Y.pour_count(3, 8), 3, "M ... of eight too")
	eq(Y.pour_count(3, 2), 2, "M ... and both of two")
	eq(Y.pour_count(3, 1), 1, "M ... one alone")
	H.regroup()
	H.revive(eve, at(0, -5, 1))
	H.summon_fight()
	H.to_fight_start()
	local f = YK.fight()
	eq(f.roster_n, 5, "M a roster of five")
	local five = {H.alice, H.bryn, H.cara, H.dov, eve}
	hold(f, "pour")
	f.phase = 3
	-- each on a spot of its own, apart
	local spots = {at(0, 0, 2), at(6.5, 3, 1), at(-14, 0, 0), at(0, 14, 0), at(0, -14, 0)}
	for i, p in ipairs(five) do p.pos = H.copy(spots[i]) end
	f.last.pour = H.fight_t() - 100
	run(Y.GAP + 0.6)
	f.last.pour = 1e9
	eq(marked(five), 3, "M phase 3: three of five marked")
	run(Y.POUR_MARK + 0.3)
	-- two left alive
	H.die(H.cara)
	H.die(H.dov)
	H.die(eve)
	run(1.2)
	f.last.pour = H.fight_t() - 100
	run(Y.GAP + 0.6)
	f.last.pour = 1e9
	eq(marked({H.alice, H.bryn}), 2, "M phase 3 with two alive: both marked")
	run(Y.POUR_MARK + 0.3)
	H.wipe()
	eq(A.state(), "idle", "M idle")
	H.revive(eve, at(0, -5, 1))
end

-- ==== K, D: the altar's kept columns and the lava's debt in the fight =====================
do
	H.regroup()
	H.revive(eve, at(0, -5, 1))
	H.summon_fight()
	H.to_fight_start()
	local f = YK.fight()
	local b = H.boss()
	hold(f)
	b.object.pos = at(-8, 0, 0)
	local ax, az = D.axis.x, D.axis.z
	-- feet over the altar's node offset by (u, v) hall steps (the rim's feet row)
	local function by_altar(u, v)
		return {x = D.node.x + u * ax - v * az, y = D.node.y - 0.5, z = D.node.z + u * az + v * ax}
	end
	local five = {H.alice, H.bryn, H.cara, H.dov, eve}
	-- a pour three in from the altar (outside the kept disk) and one beside it (inside)
	f.phase = 1
	H.alice.pos, H.bryn.pos = by_altar(-3, 0), by_altar(-1, 1)
	H.cara.pos, H.dov.pos, eve.pos = at(-14, 0, 0), at(0, 14, 0), at(0, -14, 0)
	for _, p in ipairs({H.cara, H.dov, eve}) do H.die(p) end
	run(1.2)
	local seen, written = 0, 0
	f.last.pour = H.fight_t() - 100
	run(Y.GAP + 0.6)
	f.last.pour = 1e9
	eq(marked({H.alice, H.bryn}), 2, "K both beside the altar marked")
	local l0 = H.lava_count(H.off_path)
	run(Y.POUR_MARK + 2, 0.1, function()
		seen = math.max(seen, kept_lava())
		written = math.max(written, H.lava_count(H.off_path) - l0)
	end)
	eq(seen, 0, "K no pour's lava in the altar's kept columns")
	check(written > 0, "K ... the pour three in from it flows (" .. written .. " cells)")
	run(Y.POUR_FLOW_LIFE + 1)
	eq(H.lava_count(H.off_path), 0, "K the pools are gone after 8 s")
	-- the yoke toward a player beside the altar: the furrow stops short of the kept columns
	for _, p in ipairs({H.cara, H.dov, eve}) do H.revive(p) end
	H.regroup()
	H.revive(eve, at(0, -5, 1))
	run(1.2)
	-- (the three just revived are off the roster: alice and bryn fight on)
	H.alice.pos = by_altar(-1, 0)
	H.bryn.pos = at(-6, 6, 1)
	b.object.pos = at(-D.radius + 2, 0, 0)
	f.last.yoke = nil
	f.t0 = L.now() - Y.YOKE_FIRST
	seen, written = 0, 0
	local furrow0 = f.furrow or 0
	run(Y.YOKE_WINDUP + 4, 0.1, function() seen = math.max(seen, kept_lava()) end)
	check((f.furrow or 0) - furrow0 > 10, "K the yoke ran toward the altar (" .. ((f.furrow or 0) - furrow0) ..
		" furrow cells)")
	eq(seen, 0, "K no furrow cell in the altar's kept columns")
	run(Y.FURROW_LIFE + 1)
	hold(f)
	-- a dive's flood over the altar's quarter: the kept columns stay dry, and a player pays
	H.revive(H.alice, by_altar(-1, 1))
	H.revive(H.bryn, at(-6, 6, 1))
	f.debt = {}
	b.object.pos = at(-6, 0, 1)
	local lf = H.lava_count(H.off_path)
	H.hurt_boss(0.64)
	local flood, owed, paid_in_flood = 0, false, false
	seen = 0
	run(Y.WADE + 0.3 + Y.FLOOD_TIME - 1, 0.1, function()
		local n = H.lava_count(H.off_path) - lf
		flood = math.max(flood, n)
		seen = math.max(seen, kept_lava())
		-- (her debt comes once the flood lies, so she pays in it)
		if n > 0 and not owed then
			owed = true
			YK.add_debt("alice", 5)
		elseif owed and n > 0 and H.debt("alice") == 0 then
			paid_in_flood = true
		end
	end)
	eq(f.phase, 2, "K the first dive came")
	check(flood >= 60, "K two quarters of the rim flood (" .. flood .. " cells)")
	eq(seen, 0, "K no flood cell in the altar's kept columns")
	check(paid_in_flood, "K a player pays at the altar while the flood runs")
	-- D: standing in his lava brings no debt (the payment still waits for dry feet)
	eq(Y.DEBT_LAVA, 0, "D the lava's debt is 0")
	local c = at(0, 2, 2)
	local feet = {x = floor(c.x + 0.5), y = floor(c.y + 0.5), z = floor(c.z + 0.5)}
	set(feet.x, feet.y, feet.z, NODE)
	H.bryn.pos = {x = feet.x, y = feet.y - 0.4, z = feet.z}
	local d0 = H.debt("bryn")
	run(3.2)
	eq(H.debt("bryn"), d0, "D three seconds in his lava: no debt")
	set(feet.x, feet.y, feet.z, "air")
	run(Y.DIVE_TIME + 2)
	-- the foreclosure takes the kept columns too
	hold(f)
	f.t0 = L.now() - Y.FORECLOSE_AT
	run(0.6 + Y.FORECLOSE_WINDUP + 2 * Y.FORECLOSE_STEP + 0.6)
	local stand, wet = 0, 0
	for _, cell in ipairs(D.plateau) do
		if KEEP(cell.x, cell.z) then
			stand = stand + 1
			if name_at(cell.x, cell.y, cell.z) == NODE then wet = wet + 1 end
		end
	end
	check(stand > 0 and wet == stand, ("K the foreclosure takes the kept plateau cells (%d of %d)"):format(wet, stand))
	eq(name_at(D.node.x, D.node.y + 1, D.node.z), NODE, "K ... and the altar's table top")
	H.wipe()
	eq(A.state(), "idle", "K idle")
	eq(H.lava_count(), 0, "K no lava left")
end

-- ==== T: the pour's shapes on the stand-in plateau (Round 91 LAVA's cases) ===============
do
	local stand_mod = dofile(repo .. "/tools/r91_lava/grug_probe_r91_lava/stand.lua")
	local c = {x = 500, y = P, z = 500}
	local S = stand_mod.new(c)
	local key_node = {rock = "grug_nether:brimstone", air = "air", lava = "grug_nether:lava"}
	for _, fl in ipairs(S.fills) do
		local name = key_node[fl.node]
		for x = fl.minp.x, fl.maxp.x do
			for y = fl.minp.y, fl.maxp.y do
				for z = fl.minp.z, fl.maxp.z do set(x, y, z, name) end
			end
		end
	end
	local s = assert(L.open({minp = S.minp, maxp = S.maxp, heights = L.scan_heights(S.minp, S.maxp, name_at)}))
	local cases = {
		-- (the stand at radius 16 since Round 91.1, YOKE-HALL)
		{"rim, outer edge", 16, 0}, {"rim, one in from the edge", 15, 0}, {"rim, middle of the ring", 14, 2},
		{"middle ring", 9, 0}, {"middle ring, inner edge", 7, 1}, {"crown, edge", 6, 0},
		{"crown, centre", 0, 0}, {"path", -30, 0},
	}
	for _, case in ipairs(cases) do
		local src = L.feet(s, c.x + case[2], c.z + case[3])
		local f = L.flow(s, src, L.now(), Y.POUR_FLOW_LIFE, Y.POUR_FLOW_BUDGET, Y.POUR_FLOW_CELLS)
		run(Y.POUR_FLOW_LIFE - 0.3)
		local cells = cells_in(S.minp.x, S.maxp.x, S.minp.z, S.maxp.z, S.minp.y, S.maxp.y)
		local by = {}
		for _, cell in ipairs(cells) do
			local lv = cell.y - 1 - P
			by[lv] = (by[lv] or 0) + 1
		end
		print(("T stand pour from the %s: %d cells (rim %d, middle %d, crown %d)"):format(case[1], #cells,
			by[0] or 0, by[1] or 0, by[2] or 0))
		check(#cells <= Y.POUR_FLOW_CELLS and f.written == #cells, "T " .. case[1] .. ": at most 24")
		until_empty(s, 10)
	end
	L.close(s)
	run(0.2)
end

local failures, checks = H.counts()
print(("R911 YOKE-TUNE PORTABLE %s checks=%d failures=%d"):format(failures == 0 and "PASS" or "FAIL", checks,
	failures))
if failures > 0 then error(("r911_yoke_tune: %d failures"):format(failures)) end
