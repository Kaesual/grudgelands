-- Round 90 lane GEN fixture: the Nether's generator (mods/MAPGEN/grug_mapgen/nether) on
-- generated layouts, over several world seeds and Nether records, at the shipped size and
-- at a small one. Proves on the rasterizer's nodes (proofs.lua) every rule of
-- round90-plan.md section 4 GEN, shows that each proof bites (a broken copy of a layout
-- fails it), that the result does not depend on the order chunks are written in, that the
-- fast path is the plain rock, that nothing above the border chunk is ever written, that
-- the walk grids read with the Expeditions' own reader, and prints the layout's cost and
-- payload for the report.
--   luajit tools/r90_gen/portable_test.lua <repo>
local repo = arg[1] or "."
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
local R = dofile(dir .. "/raster.lua")(Z)
local Wk = dofile(dir .. "/walk.lua")(R)
local P = dofile(dir .. "/proofs.lua")(R, Wk)
local WG = dofile(repo .. "/mods/PLAYER/grug_expeditions/walkgrid.lua")

local failures = 0
local function check(ok, message)
	if ok then print("ok   " .. message) else failures = failures + 1; print("FAIL " .. message) end
end

local function params(over)
	local o = {level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)}
	for k, v in pairs(over or {}) do o[k] = v end
	return N.params(o)
end

-- A deterministic text of plain data, for digests and the payload's size.
local function ser(v, out)
	local t = type(v)
	if t == "number" then
		-- (a zero as "0" whatever its sign: LuaJIT on arm64 prints a double -0 as "-0", an integer
		-- zero as "0", and which one a value is can vary from run to run; Round 91.1)
		out[#out + 1] = v == 0 and "0" or (v == math.floor(v) and tostring(v) or ("%.17g"):format(v))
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
local function text_of(v) return table.concat(ser(v, {})) end
-- (GEN2) the glowing rock is brimstone to a walker and the proofs (Wk.IDS); these ids tell
-- it apart, and the glowing node's light
local GLOW_IDS = {}
for k, v in pairs(Wk.IDS) do GLOW_IDS[k] = v end
GLOW_IDS.glow = 9
-- (Round 91 PLACES: the pin tells every place's kind apart, each its own id from 20 on)
local PIN_IDS = {}
for k, v in pairs(GLOW_IDS) do PIN_IDS[k] = v end
do
	local kinds = {}
	for kind in pairs(R.PLACE_KINDS) do kinds[#kinds + 1] = kind end
	table.sort(kinds)
	for i, kind in ipairs(kinds) do PIN_IDS[kind] = 19 + i end
end
local GLOW_LIGHT = N.GLOW_LIGHT

check(Z.BORDER_BOTTOM_Y == -5072 and Z.TOP_Y == -4993 and Z.level_bottom(1) == -7952,
	"the band's numbers are the plan's: border chunk -5072..-4993, level 1 down to -7952")

-- ---- 1. many layouts: every proof, over seeds and records -------------------------------
local cases = {}
for _, seed in ipairs({"12345", "1", "987654321", "18446744073709551615"}) do
	for _, record in ipairs({0, 1, 7}) do cases[#cases + 1] = {seed = seed, record = record} end
end
local p = params()
local digests, total_us, proof_s, first = {}, 0, 0, nil
local all_ok, attempts_max = true, 0
local stat = {sites = 0, packs = 0, bosses = 0, pois = 0, lakes = 0, drops = 0, ramps = 0,
	descents = 0, chasms = 0, poison = 0}
-- (Round 90 COMPACT: built as main.lua builds it, every proof the accept rule: the closer
-- caverns leave an attempt failing a proof now and then, and the next derived seed is taken)
local function accepting()
	local last = {}
	return function(LL)
		local cc = R.compile(LL, N.shape_box)
		local t1 = os.clock()
		local rp = P.run(LL, cc, N.site_index(LL))
		proof_s = proof_s + os.clock() - t1
		last.c, last.rep = cc, rp
		if #rp.failures > 0 then return false, "proofs: " .. rp.failures[1] end
		return true
	end, last
end
for _, cs in ipairs(cases) do
	local t0 = os.clock()
	local accept, last = accepting()
	local L, why = N.build(p, N.seed_text(cs.seed, cs.record, 1), accept)
	total_us = total_us + (os.clock() - t0)
	if not L then
		all_ok = false
		print("FAIL layout seed " .. cs.seed .. " record " .. cs.record .. ": " .. tostring(why))
		failures = failures + 1
	else
		attempts_max = math.max(attempts_max, L.attempt)
		local c = last.c
		local by = N.site_index(L)
		local rep = last.rep
		if #rep.failures > 0 then
			all_ok = false
			print(("FAIL proofs seed %s record %d: %s"):format(cs.seed, cs.record,
				table.concat(rep.failures, "; ", 1, math.min(6, #rep.failures))))
			failures = failures + 1
		end
		digests[cs.seed .. "/" .. cs.record] = text_of(L.shapes)
		first = first or {L = L, c = c, by = by, rep = rep}
		for _, b in ipairs(L.placements.bosses) do
			local bs = N.site_index(L)[b.site]
			stat.boss_rmin = math.min(stat.boss_rmin or 99, bs.rmin)
			stat.boss_wall = math.min(stat.boss_wall or 99, math.max(5, math.floor(bs.wall * 0.75 + 0.5)))
		end
		stat.sites = stat.sites + #L.sites
		stat.packs = stat.packs + #L.placements.packs
		stat.bosses = stat.bosses + #L.placements.bosses
		stat.pois = stat.pois + #L.placements.pois
		stat.lakes = stat.lakes + #L.lakes
		stat.drops = stat.drops + #L.drops
		for _, w in ipairs(L.ways) do
			if w.t == "ramp" then stat.ramps = stat.ramps + 1 end
			if w.t == "descent" then stat.descents = stat.descents + 1 end
		end
		local chasms = 0
		for _, s in ipairs(L.sites) do
			if s.type == "chasm" then stat.chasms, chasms = stat.chasms + 1, chasms + 1 end
			if s.type == "poison_lake" then stat.poison = stat.poison + 1 end
		end
		stat.chasms_min = math.min(stat.chasms_min or 999, chasms)
		-- (Round 90 GEN2, the user's ruling 16: worms stand with a mobile pack) the caverns
		-- that hold worms, and those that hold worms alone, by type
		local held = {}
		for _, pk in ipairs(L.placements.packs) do held[pk.site] = "pack" end
		for _, lk in ipairs(L.placements.lurks) do
			held[lk.site] = held[lk.site] == "pack" and "both" or (held[lk.site] or "worms")
		end
		stat.alone = stat.alone or {}
		for id, h in pairs(held) do
			local s = by[id]
			if h ~= "pack" then
				local t = s.altar and "altar" or s.type
				local a = stat.alone[t] or {worms = 0, alone = 0}
				a.worms = a.worms + 1
				if h == "worms" then a.alone = a.alone + 1 end
				-- (a statue gallery alone only where the pack rule's reach does not hold or
				-- the lava's pool lies in its middle)
				if t == "statue_gallery" and h == "worms" and s.reach <= p.notice - 1 and
						not s.channel then a.small = (a.small or 0) + 1 end
				stat.alone[t] = a
			end
		end
		-- (Round 90 PACK: the floor ways' rock rim to rim by reach, a dogleg's offset added;
		-- the stairwells between each two floors)
		local wells = {}
		for _, w in ipairs(L.ways) do
			local a, b = by[w.a], by[w.b]
			if w.t == "floor" then
				local along = w.axis == "x" and math.abs(b.x - a.x) or math.abs(b.z - a.z)
				local cross = w.axis == "x" and math.abs(b.z - a.z) or math.abs(b.x - a.x)
				stat.gaps = stat.gaps or {}
				stat.gaps[#stat.gaps + 1] = along - a.reach - b.reach + cross
			elseif w.t == "ramp" then
				local k = math.min(a.k, b.k)
				wells[k] = (wells[k] or 0) + 1
			end
		end
		for k = 1, #L.floors - 1 do stat.wells_min = math.min(stat.wells_min or 99, wells[k] or 0) end
	end
end
table.sort(stat.gaps)
check(stat.gaps[math.floor(#stat.gaps / 2) + 1] <= 10 and stat.gaps[#stat.gaps] <= 30 and
	stat.wells_min >= 6, ("Round 90 PACK: the floor ways' rock rim to rim by reach, median %d " ..
	"(at most 10), longest %d (at most 30); at least %d stairwells between any two floors (6)"):format(
	stat.gaps[math.floor(#stat.gaps / 2) + 1], stat.gaps[#stat.gaps], stat.wells_min))
do
	-- (GEN2) worm fields, plains and chasms hold their worms beside a pack (worms alone
	-- only where no pack's spot fits: a drop's hole, the hall's calm); a statue gallery
	-- within the pack rule's reach likewise; chasms toward 25 to 30 a layout
	local mixed, alone, small, total, alone_all = 0, 0, 0, 0, 0
	local parts = {}
	for t, a in pairs(stat.alone) do
		total, alone_all = total + a.worms, alone_all + a.alone
		if t == "worm_field" or t == "plain" or t == "chasm" then
			mixed, alone = mixed + a.worms, alone + a.alone
		end
		small = small + (a.small or 0)
		parts[#parts + 1] = ("%s %d of %d"):format(t, a.alone, a.worms)
	end
	table.sort(parts)
	check(alone <= 0.1 * mixed and small <= 0.1 * mixed and stat.chasms_min >= 20 and
		stat.chasms / #cases >= 25, ("Round 90 GEN2: worms alone in %d of %d worm fields, plains " ..
		"and chasms (at most a tenth), %d small statue galleries alone; in all %d of %d caverns " ..
		"with worms hold them alone (%s); chasms %.1f a layout (fewest %d)"):format(alone, mixed,
		small, alone_all, total, table.concat(parts, ", "), stat.chasms / #cases, stat.chasms_min))
end
check(all_ok and attempts_max < p.attempts, ("%d layouts (4 world seeds x records 0, 1, 7) pass every proof (stairs, body, " ..
	"bank, the lava's way to the altar, packs, leash, every cavern occupied, poison, exits, " ..
	"hall and portal with the waystone, calm, floors, links, gas); " ..
	"the most derived seeds one needed: %d, within the game's bound N.DEFAULTS.attempts"):format(
	#cases, attempts_max))
print(("     per layout on average: %.1f caverns, %.1f packs, %.1f mini-boss sites, %.1f places, " ..
	"%.1f lava lakes, %.1f poison lakes, %.1f drops, %.1f ramps, %.1f descents, %.1f chasms; " ..
	"build %.0f ms, proofs %.0f ms"):format(stat.sites / #cases, stat.packs / #cases,
	stat.bosses / #cases, stat.pois / #cases, stat.lakes / #cases, stat.poison / #cases,
	stat.drops / #cases, stat.ramps / #cases, stat.descents / #cases, stat.chasms / #cases,
	total_us * 1000 / #cases, proof_s * 1000 / #cases))
-- Cradleback (MODEL's handover: a collision box 1.90 x 2.20 x 2.55, a cavern of 9 x 9 with
-- 4 free rows proposed): the smallest mini-boss cavern of these layouts
check(stat.boss_rmin * 2 + 1 >= 9 and stat.boss_wall >= 4, ("the smallest mini-boss cavern " ..
	"is %d nodes across at its narrowest with walls of %d rows at least (Cradleback: 9 x 9, 4 rows)"):format(
	stat.boss_rmin * 2 + 1, stat.boss_wall))
do
	local a = N.build(p, N.seed_text("12345", 0, 1), (accepting()))
	check(text_of(a.shapes) == digests["12345/0"], "the same seed and record give the same layout")
	check(digests["12345/0"] ~= digests["12345/1"] and digests["12345/1"] ~= digests["12345/7"] and
		digests["12345/0"] ~= digests["1/0"], "another record or world seed gives another layout")
end

-- ---- 2. the layout's content ------------------------------------------------------------
local L, c, by = first.L, first.c, first.by
do
	local hall = by[L.hall.site]
	local highest = true
	for _, s in ipairs(L.sites) do
		if s.id ~= hall.id and s.y >= hall.y then highest = false end
	end
	check(highest, "the arrival hall is the highest cavern")
	local g = Wk.region(c, {x = hall.x - 16, y = hall.y - 4, z = hall.z - 16},
		{x = hall.x + 16, y = hall.y + 6, z = hall.z + 16})
	local a = L.hall.arrival
	check(Wk.walk_cell(g, a.x, a.y, a.z), "the hall's arrival point is a walking cell")
	local b = L.hall.box
	check(b.min.x <= hall.x - 14 and b.max.x >= hall.x + 14 and b.min.y <= hall.y and
		b.max.y >= hall.y + hall.wall, "the hall's box (grug_core.nether.set_hall) holds the hall")
	local in_hall = false
	for _, pk in ipairs(L.placements.packs) do
		if pk.site == hall.id then in_hall = true end
	end
	for _, bs in ipairs(L.placements.bosses) do
		if bs.site == hall.id then in_hall = true end
	end
	check(not in_hall, "no pack and no mini-boss site in the hall")
	local types, lake_on = {}, {}
	for _, s in ipairs(L.sites) do types[s.type] = (types[s.type] or 0) + 1 end
	for _, id in ipairs(L.lakes) do lake_on[by[id].k] = true end
	local floors_with_lakes = 0
	for _ in pairs(lake_on) do floors_with_lakes = floors_with_lakes + 1 end
	check((types.poison_lake or 0) > 0 and (types.statue_gallery or 0) > 0 and
		(types.worm_field or 0) > 0 and (types.sulphur_grotto or 0) > 0 and
		(types.lava_lake or 0) >= 1 and types.altar == 1, "every cavern type occurs (poison lake, " ..
		"statue gallery, worm field, sulphur grotto, a lava lake and, Round 91 HALL, the altar's hall " ..
		"in place of the deepest lava lake)")
	local altars = 0
	for _, s in ipairs(L.sites) do if s.altar then altars = altars + 1; check(L.arena and L.arena.site == s.id,
		"the altar's site carries the long hall (layout.arena, Round 91 HALL)") end end
	check(altars == 1, "exactly one site is the altar's hall")
	local alike = false
	for _, w in ipairs(L.ways) do
		if by[w.a].type == by[w.b].type and by[w.a].type ~= "gallery" then alike = true end
	end
	check(not alike, "no two caverns of one type side by side")
	local climbs = false
	for _, w in ipairs(L.ways) do
		if w.lava and by[w.down].y > by[w.up].y then climbs = true end
	end
	check(not climbs, "no lava channel climbs away from the entrance")
	local kinds = {}
	for _, po in ipairs(L.placements.pois) do kinds[po.kind] = true end
	local nk = 0
	for _ in pairs(kinds) do nk = nk + 1 end
	-- (Round 90 SIZE: one or two mini-boss sites a floor)
	check(nk >= 5 and #L.placements.bosses >= #L.floors and #L.placements.bosses <= 2 * #L.floors and
		#L.placements.gas > 0 and
		#L.placements.lurks > 0, ("placements: %d packs, %d mini-boss sites, %d kinds of places, " ..
		"%d gas sites, %d worm spots"):format(#L.placements.packs, #L.placements.bosses, nk,
		#L.placements.gas, #L.placements.lurks))
	-- every placement stands on a walking cell of its cavern
	local stands = true
	for _, list in ipairs({L.placements.packs, L.placements.bosses}) do
		for _, pk in ipairs(list) do
			local s = by[pk.site]
			local gg = Wk.region(c, {x = pk.pos.x - 2, y = pk.pos.y - 2, z = pk.pos.z - 2},
				{x = pk.pos.x + 2, y = pk.pos.y + 3, z = pk.pos.z + 2})
			-- (at its floor's height there: the floor is a height field)
			if not Wk.walk_cell(gg, pk.pos.x, pk.pos.y, pk.pos.z) or
					math.abs(pk.pos.y - s.y) > 5 then
				stands = false
			end
		end
	end
	check(stands, "every pack and mini-boss site stands on a walking cell of its cavern's floor")
end

-- ---- 3. each proof bites: a broken copy of the layout fails it --------------------------
local function copy(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = copy(x) end
	return o
end
local function proofs_of(layout, opts)
	local cc = R.compile(layout, N.shape_box)
	return P.run(layout, cc, N.site_index(layout), opts or {skip_floors = true})
end
local function has(rep, word)
	for _, f in ipairs(rep.failures) do
		if f:find(word, 1, true) == 1 then return true end
	end
	return false
end
do
	-- a stair run without its stairs: every seg's run moved to rise with no stair nodes
	local B = copy(L)
	for _, sh in ipairs(B.shapes) do
		if sh.t == "seg" and sh.n ~= 0 then sh.t = "box"; sh.kind = "air"
			local b = N.shape_box({t = "seg", axis = sh.axis, a1 = sh.a1, a2 = sh.a2, line = sh.line,
				s1 = sh.s1, n = sh.n, run = sh.run, trench = sh.trench})
			sh.x1, sh.x2, sh.z1, sh.z2, sh.y1, sh.y2 = b.x1, b.x2, b.z1, b.z2,
				math.max(sh.s1, sh.s1 + sh.n), math.max(sh.s1, sh.s1 + sh.n) + 3
			break
		end
	end
	local rep = proofs_of(B, {skip_floors = true, only = {ways = true}})
	check(has(rep, "body:"), "a tunnel whose stairs are cut away fails the body proof")
	local B3 = copy(L)
	-- a one-node ledge in a cavern floor (no stair): a box of rock one node high
	local s
	for _, si in ipairs(B3.sites) do
		if not s and (si.type == "plain" or si.type == "worm_field") and not si.channel then s = si end
	end
	B3.shapes[#B3.shapes + 1] = {t = "box", owners = {s.id}, kind = "brimstone", x1 = s.x - 3,
		x2 = s.x + 3, z1 = s.z - 3, z2 = s.z + 3, y1 = s.y, y2 = s.y}
	check(has(proofs_of(B3, {skip_floors = true, only = {ways = true}}), "stairs:"), "a one-node ledge without a stair fails the stair proof")
	-- a narrow way: every tunnel one lane wide
	local B4 = copy(L)
	for _, sh in ipairs(B4.shapes) do
		if sh.t == "seg" and not sh.trench then
			sh.t = "box"; sh.kind = "air"
			local x_axis = sh.axis == "x"
			sh.x1 = x_axis and sh.a1 or sh.line
			sh.x2 = x_axis and sh.a2 or sh.line
			sh.z1 = x_axis and sh.line or sh.a1
			sh.z2 = x_axis and sh.line or sh.a2
			sh.y1, sh.y2 = sh.s1, sh.s1 + 3
		end
	end
	-- (Round 90 PACK: every failure kept; the stairs proof's 50 came first and hid the body's)
	check(has(proofs_of(B4, {skip_floors = true, limit = 100000, only = {ways = true}}), "body:"),
		"tunnels one node wide fail the body proof")
	-- packs that notice less than their caverns' reach (10 of up to 15): the pack rule,
	-- whose targets are where the ways' tunnels meet the cavern, finds a hidden rim
	-- (Round 90 PACK: 12 no longer met a rim joining two mouths on this layout, 11 does in
	-- 4 caverns; 10 keeps a margin)
	local B5 = copy(L)
	for _, pk in ipairs(B5.placements.packs) do pk.notice = 10 end
	check(has(proofs_of(B5, {skip_floors = true, only = {packs = true}}), "pack:"), "packs with a notice radius of 10 fail the pack rule (a hidden rim joins two mouths)")
	-- leash boxes whose lowest row is the site's height less one (the floor reaches 5 lower)
	local B5b = copy(L)
	local byb = N.site_index(B5b)
	for _, pk in ipairs(B5b.placements.packs) do pk.leash.min.y = byb[pk.site].y - 1 end
	check(has(proofs_of(B5b, {skip_floors = true, only = {leash = true}}), "leash:"), "leash boxes that stop one row under the site's height fail the leash proof")
	-- a cavern whose creatures are taken away, a worm moved into the arrival hall: the
	-- occupied proof (Round 90 SIZE: every cavern but the hall holds a creature)
	local B5e = copy(L)
	local gone = B5e.placements.packs[1].site
	for _, list in ipairs({B5e.placements.packs, B5e.placements.lurks, B5e.placements.bosses}) do
		for i = #list, 1, -1 do if list[i].site == gone then table.remove(list, i) end end
	end
	local occ = {skip_floors = true, only = {occupied = true}}
	check(has(proofs_of(B5e, occ), "occupied: cavern " .. gone), "a cavern with no creature fails the occupied proof")
	local B5f = copy(L)
	B5f.placements.lurks[1].site = B5f.hall.site
	check(has(proofs_of(B5f, occ), "occupied: a creature stands"), "a worm in the arrival hall fails the occupied proof")
	-- (fix round 1: a worm stood inside a statue and passed, the proof only counted the list)
	local B5g = copy(L)
	local sunk = B5g.placements.lurks[1].site
	for _, list in ipairs({B5g.placements.packs, B5g.placements.lurks, B5g.placements.bosses}) do
		for _, q in ipairs(list) do
			if q.site == sunk then q.pos.y = q.pos.y - 3 end
		end
	end
	local rep5g = proofs_of(B5g, occ)
	check(has(rep5g, "occupied: lurk_1 of cavern " .. sunk) and has(rep5g, "occupied: cavern " .. sunk),
		"a cavern whose creatures stand in its rock fails the occupied proof")
	check(#proofs_of(L, occ).failures == 0, "the layout itself passes the occupied proof")
	-- (Round 90 PACK: the mini-boss's nest) a mini-boss lifted one row over her ground
	local B5n = copy(L)
	B5n.placements.bosses[1].pos.y = B5n.placements.bosses[1].pos.y + 1
	check(has(proofs_of(B5n, occ), "nest:"), "a mini-boss off her 9 x 9 ground fails the nest proof")
	-- (COMPACT, the user's ruling 4: the hall stays calm) a worm moved to the hall's
	-- doorway fails the calm proof; the layout itself passes it
	local calm = {skip_floors = true, only = {calm = true}}
	check(#proofs_of(L, calm).failures == 0, "the layout itself passes the calm proof")
	local B5h = copy(L)
	local z = B5h.calm.zone
	B5h.placements.lurks[1].pos = {x = z.x2 + 10, y = B5h.hall.centre.y, z = math.floor((z.z1 + z.z2) / 2)}
	check(has(proofs_of(B5h, calm), "calm: worm"), "a worm 10 nodes off the hall's doorways fails the calm proof")
	-- no shelves at the lakes' and pools' shores: the exit proof
	local B5c = copy(L)
	for _, sh in ipairs(B5c.shapes) do
		if sh.t == "exit" then sh.dirs = {} end
	end
	local rep5c = proofs_of(B5c, {skip_floors = true, only = {ways = true, poison = true}})
	local lakes_fail, poison_fail = false, false
	for _, f in ipairs(rep5c.failures) do
		if f:find("exits: poison lake", 1, true) == 1 then poison_fail = true end
		if f:find("exits: channel way", 1, true) == 1 then lakes_fail = true end
	end
	check(poison_fail and lakes_fail, "lakes and pools without their shelves fail the exit proof (poison and lava)")
	-- channels without their niches
	local B5d = copy(L)
	for _, sh in ipairs(B5d.shapes) do
		if sh.t == "seg" and sh.trench then sh.no_niche = {{-1e9, 1e9}} end
	end
	check(has(proofs_of(B5d, {skip_floors = true, only = {ways = true}}), "exits: channel way"), "channels without their niches fail the exit proof")
	-- a poison lake made wider than the rule allows
	local B6 = copy(L)
	for _, sh in ipairs(B6.shapes) do
		if sh.t == "disc" and sh.kind == "poison_lake" then sh.r = 30 end
	end
	check(has(proofs_of(B6, {skip_floors = true, only = {poison = true}}), "poison:"), "a poison lake 30 nodes wide fails the poison rule")
	-- (PACK fix round 1) a pocket of poison water with no way out in a lake's site box
	-- corner: another lake's water is that lake's to judge, this lake passes; its own fails
	do
		local lake, other
		for _, st_ in ipairs(L.sites) do
			if st_.type == "poison_lake" then
				if not lake then lake = st_ elseif not other then other = st_ end
			end
		end
		local function pocket(owner)
			local B = copy(L)
			-- (a corner in rock: no other cavern of the floor reaches it)
			local x, z
			for _, q in ipairs({{1, 1}, {1, -1}, {-1, 1}, {-1, -1}}) do
				local cx, cz = lake.x + q[1] * (lake.reach + 1), lake.z + q[2] * (lake.reach + 1)
				local free = true
				for _, o in ipairs(L.sites) do
					if o.id ~= lake.id and o.k == lake.k and o.reach and
							(o.x - cx) ^ 2 + (o.z - cz) ^ 2 < (o.reach + 4) ^ 2 then free = false end
				end
				if free and not x then x, z = cx, cz end
			end
			x, z = x or lake.x + lake.reach + 1, z or lake.z + lake.reach + 1
			B.shapes[#B.shapes + 1] = {t = "disc", owners = {owner}, kind = "poison_lake", x = x, z = z,
				r = 1, y1 = lake.y - 4, y2 = lake.y - 1}
			B.shapes[#B.shapes + 1] = {t = "box", owners = {owner}, kind = "air", x1 = x - 1, x2 = x + 1,
				z1 = z - 1, z2 = z + 1, y1 = lake.y - 1, y2 = lake.y + 1}
			local rep = proofs_of(B, {skip_floors = true, limit = 100000, only = {poison = true}})
			for _, f in ipairs(rep.failures) do
				if f:find("poison lake " .. lake.id .. ":", 1, true) then return true end
			end
			return false
		end
		check(lake and other and not pocket(other.id) and pocket(lake.id),
			"a pocket of another lake's water in a poison lake's box corner leaves the lake passing; a pocket of its own fails it")
	end
	-- a channel whose lava stops halfway: the bank has nothing to follow
	local B7 = copy(L)
	for _, sh in ipairs(B7.shapes) do
		if sh.t == "seg" and sh.trench then sh.trench = nil end
	end
	check(has(proofs_of(B7, {skip_floors = true, only = {ways = true}}), "bank:"), "channels without lava fail the bank proof")
	-- a gas cloud moved into a way that is not its grotto's: a burst would reach it
	local B8 = copy(L)
	local cloud = B8.placements.gas[1]
	for _, sh in ipairs(B8.shapes) do
		if sh.t == "seg" and sh.owners[1] ~= cloud.site and sh.owners[2] ~= cloud.site and
				sh.n == 0 then
			local mid = math.floor((sh.a1 + sh.a2) / 2)
			cloud.pos = sh.axis == "x" and {x = mid, y = sh.s1 + 1, z = sh.line} or
				{x = sh.line, y = sh.s1 + 1, z = mid}
			break
		end
	end
	check(has(proofs_of(B8, {skip_floors = true, only = {gas = true}}), "gas:"), "a gas cloud in another cavern's way fails the gas proof")
	-- the hall's portal: a pillar of rock where the gate stands, and a gate moved into the
	-- hall's wall
	local B9 = copy(L)
	local pt = B9.hall.portal
	B9.shapes[#B9.shapes + 1] = {t = "box", owners = {B9.hall.site}, kind = "brimstone",
		x1 = pt.x, x2 = pt.x, z1 = pt.z + 1, z2 = pt.z + 1, y1 = pt.y, y2 = pt.y + 1}
	check(has(proofs_of(B9, {skip_floors = true, only = {hall = true}}), "portal:"), "a rock where the hall's gate stands fails the portal proof")
	local B10 = copy(L)
	B10.hall.portal.x = B10.hall.centre.x + by[L.hall.site].reach
	check(has(proofs_of(B10, {skip_floors = true, only = {hall = true}}), "portal:"), "a gate in the hall's wall fails the portal proof")
	-- ENTRY's waystone in the hall's wall, and on the gate's front cell
	local B11 = copy(L)
	B11.hall.waystone.x = B11.hall.centre.x - by[L.hall.site].reach
	check(has(proofs_of(B11, {skip_floors = true, only = {hall = true}}), "portal:"), "a waystone in the hall's wall fails the portal proof")
	local B12 = copy(L)
	B12.hall.waystone.x, B12.hall.waystone.z = B12.hall.portal.x - 1, B12.hall.portal.z
	check(has(proofs_of(B12, {skip_floors = true, only = {hall = true}}), "portal:"), "a waystone on the gate's front cell fails the portal proof")
end

-- ---- 4. chunk order, the fast path, the border's top -----------------------------------
do
	local hall = by[L.hall.site]
	local function chunk_min(v) return math.floor((v + 32) / 80) * 80 - 32 end
	local cx, cy, cz = chunk_min(hall.x), chunk_min(hall.y), chunk_min(hall.z)
	local chunks = {}
	for _, dy in ipairs({0, -80}) do
		for _, dx in ipairs({0, 80}) do chunks[#chunks + 1] = {x = cx + dx, y = cy + dy, z = cz} end
	end
	local emin = {x = cx - 16, y = cy - 96, z = cz - 16}
	local emax = {x = cx + 175, y = cy + 95, z = cz + 95}
	local function run(order)
		local data, p2 = {}, {}
		for _, k in ipairs(order) do
			local m = chunks[k]
			R.write(c, GLOW_IDS, emin, emax, data, p2, {x = m.x - 16, y = m.y - 16, z = m.z - 16},
				{x = m.x + 95, y = m.y + 95, z = m.z + 95})
		end
		return data, p2
	end
	local a, ap = run({1, 2, 3, 4})
	local b, bp = run({4, 3, 2, 1})
	local d, dp = {}, {}
	R.write(c, GLOW_IDS, emin, emax, d, dp, emin, emax)
	local diff, n, air = 0, 0, 0
	for i, v in pairs(d) do
		n = n + 1
		if v == Wk.IDS.air then air = air + 1 end
		if a[i] ~= v or b[i] ~= v or ap[i] ~= dp[i] or bp[i] ~= dp[i] then diff = diff + 1 end
	end
	local glowing = 0
	for _, v in pairs(d) do if v == GLOW_IDS.glow then glowing = glowing + 1 end end
	check(n > 3000000 and air > 10000 and glowing > 20 and diff == 0, ("four chunks round the hall " ..
		"with their shells in two orders and one direct write agree on %d nodes (%d of them air, " ..
		"%d glowing rock, %d differ)"):format(n, air, glowing, diff))
	-- What stands at runtime stays (R.find_kept, R.write_keeping, as mapgen.lua calls them):
	-- torches (any id of the kept set) in a block of a chunk generated before, which the
	-- shell of a neighbour generated later holds, keep their node and param2, in either
	-- order; every other node is the layout's. The map is the two chunks beside each other
	-- and their shells; a chunk's emerged area is read from it (no data: ignore) and blitted
	-- back whole, as the engine does (blitBackAll overwrites generated blocks).
	do
		local TORCH, IGNORE = 99, 0
		local keep = {[TORCH] = true}
		local sx, sxy = emax.x - emin.x + 1, (emax.x - emin.x + 1) * (emax.y - emin.y + 1)
		local function mi(x, y, z) return (z - emin.z) * sxy + (y - emin.y) * sx + (x - emin.x) + 1 end
		local kept, vd, vp = {}, {}, {}
		local function gen(map, mp2, m)
			local e0 = {x = m.x - 16, y = m.y - 16, z = m.z - 16}
			local e1 = {x = m.x + 95, y = m.y + 95, z = m.z + 95}
			local j = 0
			for z = e0.z, e1.z do
				for y = e0.y, e1.y do
					local i = mi(e0.x, y, z)
					for _ = e0.x, e1.x do
						j = j + 1
						vd[j], vp[j] = map[i] or IGNORE, mp2[i] or 0
						i = i + 1
					end
				end
			end
			local nk = R.find_kept(vd, j, keep, kept)
			R.write_keeping(c, GLOW_IDS, e0, e1, vd, vp, kept, nk)
			j = 0
			for z = e0.z, e1.z do
				for y = e0.y, e1.y do
					local i = mi(e0.x, y, z)
					for _ = e0.x, e1.x do
						j = j + 1
						map[i], mp2[i] = vd[j], vp[j]
						i = i + 1
					end
				end
			end
			return nk
		end
		-- torches in every air cell over rock in the 16 nodes of chunk `m` next to x0..x0+15
		local function torch(map, mp2, m, x0, list)
			for z = m.z, m.z + 79 do
				for y = m.y + 1, m.y + 78 do
					for x = x0, x0 + 15 do
						local i = mi(x, y, z)
						if map[i] == Wk.IDS.air and map[mi(x, y - 1, z)] == Wk.IDS.brimstone then
							map[i], mp2[i] = TORCH, 1 + (x + z) % 5
							list[#list + 1] = {i, mp2[i]}
						end
					end
				end
			end
		end
		local m1, m2 = chunks[1], chunks[2]
		local ma, pa, ta = {}, {}, {}
		gen(ma, pa, m1)
		torch(ma, pa, m1, m1.x + 64, ta) -- the block of chunk 1 in chunk 2's shell
		local kept_a = gen(ma, pa, m2)
		local mb, pb, tb = {}, {}, {}
		gen(mb, pb, m2)
		torch(mb, pb, m2, m2.x, tb) -- the block of chunk 2 in chunk 1's shell
		local kept_b = gen(mb, pb, m1)
		local lost = 0
		for _, t in ipairs(ta) do if ma[t[1]] ~= TORCH or pa[t[1]] ~= t[2] then lost = lost + 1 end end
		for _, t in ipairs(tb) do if mb[t[1]] ~= TORCH or pb[t[1]] ~= t[2] then lost = lost + 1 end end
		local other, cells = 0, 0
		for z = m1.z - 16, m1.z + 95 do
			for y = m1.y - 16, m1.y + 95 do
				for x = m1.x - 16, m2.x + 95 do
					local i = mi(x, y, z)
					local va, vb = ma[i], mb[i]
					if va ~= TORCH and vb ~= TORCH then
						cells = cells + 1
						if va ~= d[i] or vb ~= d[i] or (pa[i] or 0) ~= dp[i] or (pb[i] or 0) ~= dp[i] then
							other = other + 1
						end
					end
				end
			end
		end
		check(#ta > 50 and #tb > 50 and kept_a == #ta and kept_b == #tb and lost == 0 and other == 0,
			("torches in a generated block a neighbour's shell holds stay, node and param2, in " ..
			"both orders (%d and %d torches, %d lost); the other %d nodes are the layout's " ..
			"(%d differ)"):format(#ta, #tb, lost, cells, other))
	end
	-- the fast path: a chunk far from every shape is exactly the plain rock
	local far = {x = 4000 - 32, y = -6032, z = -32}
	local e0 = {x = far.x - 16, y = far.y - 16, z = far.z - 16}
	local e1 = {x = far.x + 95, y = far.y + 95, z = far.z + 95}
	local data = {}
	R.write(c, Wk.IDS, e0, e1, data, nil, e0, e1)
	local plain = #R.prims_in(c, e0, e1) == 0
	for i = 1, 112 * 112 * 112 do
		if data[i] ~= Wk.IDS.brimstone then plain = false end
	end
	check(plain, "a chunk no shape meets is all brimstone (the fast path's cached area)")
	-- the border chunk and the chunk above: nothing at or above -4992 is ever written
	local b0 = {x = -48, y = -5088, z = -48}
	local b1 = {x = 63, y = -4977, z = 63}
	local bd = {}
	R.write(c, Wk.IDS, b0, b1, bd, nil, b0, b1)
	local sx, sxy = 112, 112 * 112
	local above, rock, other = 0, 0, 0
	for z = 0, 111 do
		for y = 0, 111 do
			for x = 0, 111 do
				local v = bd[z * sxy + y * sx + x + 1]
				local wy = b0.y + y
				if wy > -4993 then
					if v ~= nil then above = above + 1 end
				elseif wy >= -5072 then
					if v == Wk.IDS.rock then rock = rock + 1 else other = other + 1 end
				end
			end
		end
	end
	check(above == 0 and other == 0 and rock == 112 * 112 * 80,
		"the border chunk is border rock whole and nothing above its top is written")
	local top = -math.huge
	for _, q in ipairs(c.prims) do top = math.max(top, q.y2) end
	check(top <= Z.BORDER_BOTTOM_Y - 9, ("every shape stays below the border chunk (highest %d)"):format(top))
end

-- ---- 4b. the band's light: R.light against an independent spread over a larger box ----
do
	-- a chunk round the hall's spring and a lava lake's chunk, each with its shell
	local function chunk_min(v) return math.floor((v + 32) / 80) * 80 - 32 end
	local lake
	for _, s in ipairs(L.sites) do if s.type == "lava_lake" and not lake then lake = s end end
	local worst, lit_total, n_total, glow_sources, known_differ = 0, 0, 0, 0, 0
	-- (GEN2: and a plain cavern's chunk, lit by its glowing rock alone)
	local dark
	for _, s in ipairs(L.sites) do
		if not dark and s.type == "plain" and not s.channel then dark = s end
	end
	for _, s in ipairs({by[L.hall.site], lake, dark}) do
		local m = {x = chunk_min(s.x), y = chunk_min(s.y), z = chunk_min(s.z)}
		local e0 = {x = m.x - 16, y = m.y - 16, z = m.z - 16}
		local e1 = {x = m.x + 95, y = m.y + 95, z = m.z + 95}
		local light = {}
		local lit = R.light(c, 13, e0, e1, light, e0, e1, GLOW_LIGHT)
		-- (as mapgen.lua calls it: the area's nodes as written read, not rasterized again)
		local kd, light2 = {}, {}
		R.write(c, GLOW_IDS, e0, e1, kd, nil, e0, e1)
		R.light(c, 13, e0, e1, light2, e0, e1, GLOW_LIGHT, {data = kd,
			class = {[1] = 1, [2] = 2, [3] = 3, [4] = 4, [5] = 5, [6] = 6, [7] = 7, [8] = 8, [9] = 9,
				[Wk.DECOR] = 3, [Wk.PLINTH] = 2}})
		for i = 1, 112 * 112 * 112 do
			if light2[i] ~= light[i] then known_differ = known_differ + 1 end
		end
		-- the reference: every node of a box 14 larger, every lava node a source of 13 and
		-- every glowing node one of GLOW_LIGHT (GEN2) that passes no light, a plain
		-- breadth-first spread through the nodes light passes
		local g0 = {x = e0.x - 14, y = e0.y - 14, z = e0.z - 14}
		local g1 = {x = e1.x + 14, y = e1.y + 14, z = e1.z + 14}
		local g = Wk.region(c, g0, g1)
		local gd = {}
		R.write(c, GLOW_IDS, g0, g1, gd, nil, g0, g1)
		-- (a place's decor passes light, Round 91 PLACES)
		local passes = {[Wk.IDS.air] = true, [Wk.IDS.lava] = true, [Wk.IDS.stair] = true,
			[Wk.IDS.water] = true, [Wk.IDS.slab] = true, [Wk.IDS.outer] = true, [Wk.DECOR] = true}
		local val, q, head, tail = {}, {}, 1, 0
		local n = g.sx * g.sy * g.sz
		for i = 1, n do
			if g.data[i] == Wk.IDS.lava then val[i] = 13; tail = tail + 1; q[tail] = i
			elseif gd[i] == GLOW_IDS.glow then
				val[i] = GLOW_LIGHT; tail = tail + 1; q[tail] = i; glow_sources = glow_sources + 1
			else val[i] = 0 end
		end
		local sx, sxy = g.sx, g.sx * g.sy
		while head <= tail do
			local i = q[head]; head = head + 1
			local v = val[i] - 1
			if v > 0 then
				local k = i - 1
				local x, y, z = k % sx, math.floor(k / sx) % g.sy, math.floor(k / sxy)
				for _, j in ipairs({x > 0 and i - 1, x < sx - 1 and i + 1, y > 0 and i - sx,
						y < g.sy - 1 and i + sx, z > 0 and i - sxy, z < g.sz - 1 and i + sxy}) do
					if j and passes[g.data[j]] and val[j] < v then val[j] = v; tail = tail + 1; q[tail] = j end
				end
			end
		end
		local wrong = 0
		for z = e0.z, e1.z do
			for y = e0.y, e1.y do
				for x = e0.x, e1.x do
					local i = ((z - e0.z) * 112 + (y - e0.y)) * 112 + (x - e0.x) + 1
					local want = val[g.idx(x, y, z)] * 17
					if passes[g.node(x, y, z)] and light[i] ~= want then wrong = wrong + 1 end
				end
			end
		end
		worst = math.max(worst, wrong)
		lit_total, n_total = lit_total + lit, n_total + 1
	end
	check(worst == 0 and lit_total > 1000 and glow_sources > 50 and known_differ == 0, ("the band's " ..
		"light (R.light) equals a plain spread from every lava node and every glowing node (%d) over " ..
		"a larger box, in a chunk round the hall's spring, a lava lake's chunk and a plain cavern's " ..
		"chunk with their shells (%d lit nodes, %d differ); read from the written area as mapgen.lua " ..
		"does, the same (%d differ)"):format(glow_sources, lit_total, worst, known_differ))
end

-- ---- 4c. the glowing rock (GEN2, the user's ruling 18) -------------------------------
-- Its nodes at the three densities on the same layout; where they lie: none in a floor
-- where goal 3 of the brief forbids it (the arrival hall, a way's mouth band, a
-- stairwell, a bridge, a place's or a creature's spot), each beside the air it lights
-- (almost always: a later shape may close it in). The floor's damage: players only.
do
	local GC = dofile(repo .. "/tools/r90_gen/glow_check.lua")(N, R, Wk)
	local function with(density)
		return N.build(params({glow = density}), N.seed_text("12345", 0, 1), function(LL)
			return LL.seed == L.seed
		end)
	end
	local counts = {}
	local bad, floors = {}, 0
	for _, dens in ipairs({"thin", "middle", "dense"}) do
		local LL = dens == p.glow and L or with(dens)
		local cc = R.compile(LL, N.shape_box)
		local nodes, cand = GC.nodes(LL, cc)
		local fl, open = 0, 0
		for _, g in ipairs(nodes) do
			if g.floor then fl = fl + 1 end
			if g.open then open = open + 1 end
		end
		counts[dens] = {n = #nodes, cand = cand, floor = fl, open = open}
		-- no glowing node a player can stand on where one must stand (GC.bad_floors)
		local b, f = GC.bad_floors(LL, nodes, cc)
		for _, x in ipairs(b) do bad[#bad + 1] = x end
		floors = floors + f
	end
	local th, mi, de = counts.thin, counts.middle, counts.dense
	-- (the user's pick of 2026-12-01: dense, light 8)
	check(p.glow == "dense" and N.GLOW_LIGHT == 8 and th.n > 1000 and mi.n > 1.6 * th.n and
		de.n > 1.6 * mi.n and de.open >= 0.95 * de.n, ("the glowing rock at the three densities on " ..
		"12345/0: thin %d, middle %d, dense %d nodes (shipped, light %d; %d, %d, %d in a floor); %d of " ..
		"the dense's lie beside air"):format(th.n, mi.n, de.n, N.GLOW_LIGHT, th.floor, mi.floor,
		de.floor, de.open))
	check(#bad == 0 and floors > 50, ("no glowing node in a floor (%d over the three densities) lies " ..
		"in the hall, a way's mouth band, a stairwell or its connector, on a bridge or at a place's " ..
		"or a creature's spot (%d do%s)"):format(floors, #bad, bad[1] and (": " .. bad[1]) or ""))
	-- the node and its damage (grug_nether glow.lua) with a stand-in engine: a player on
	-- it loses 5 % of the pool a second for the visit's elapsed time (at most 2 s), with
	-- the feet on the node's top, a hair under or over it, and anywhere over its top
	-- face; beside it, 0.2 over it (a jump), above the band nothing; the visit is a
	-- player pass, the node hurts nothing else (fix round 1: the read was the node below
	-- for feet a hair under the top)
	do
		local def, pass, period, hazard, cause
		local nodes = {}
		local env = {
			core = {register_node = function(name, d) def = d; def.name = name end,
				get_node_or_nil = function(pos) return nodes[pos.x .. "," .. pos.y .. "," .. pos.z] end,
				get_modpath = function(m) return repo .. "/mods/MAPGEN/" .. m end},
			grug_core = {nether = {place_at = function(pos) return pos.y <= Z.TOP_Y and "nether" or nil end},
				register_hazard_damage = function(t) hazard = t end,
				register_death_cause = function(k) cause = k end,
				register_player_pass = function(per, fn) period, pass = per, fn end},
			grug_nether = {gas = {pool_share = function(hp_max, percent)
				return math.max(1, math.ceil(hp_max * percent / 100)) end}},
			default = {node_sound_stone_defaults = function() return {} end},
			math = math, ipairs = ipairs, pairs = pairs, dofile = dofile, tonumber = tonumber,
		}
		local chunk = assert(loadfile(repo .. "/mods/ITEMS/grug_nether/glow.lua"))
		setfenv(chunk, env)
		chunk()
		local G = env.grug_nether.glow
		local function player(x, y, z, pool)
			local o = {hp = pool or 400, hits = {}}
			function o:get_pos() return {x = x, y = y, z = z} end
			function o:get_hp() return self.hp end
			function o:set_hp(v, reason) self.hits[#self.hits + 1] = {self.hp - v, reason}; self.hp = v end
			function o:get_properties() return {hp_max = pool or 400} end
			return o
		end
		nodes["10,-6000,10"] = {name = G.NODE}
		nodes["11,-6000,10"] = {name = "grug_nether:brimstone"}
		nodes["10,-6001,10"] = {name = "grug_nether:brimstone"}
		nodes["10,-4900,10"] = {name = G.NODE}
		-- each: x, feet y, z, elapsed, the damage it must take[, the pool] (delta review 1:
		-- whole ticks of the elapsed time, so a jittered visit hits the same and a tiny pool
		-- takes its pool share, ceil(5 %), once a tick)
		local cases = {
			{"on its top", 10.2, -5999.5, 9.8, 1, 20},
			{"a hair under its top", 10, -5999.5000001, 10, 1, 20},
			{"a hair over its top", 10, -5999.4999999, 10, 1, 20},
			{"over its top face's edge", 10.49, -5999.5, 9.51, 1, 20},
			{"a visit 0.1 s late", 10, -5999.5, 10, 1.1, 20},
			{"a visit 0.1 s early", 10, -5999.5, 10, 0.9, 20},
			{"half a second, one tick", 10, -5999.5, 10, 0.5, 20},
			{"0.4 s, no tick yet", 10, -5999.5, 10, 0.4, 0},
			{"1.6 s, two ticks", 10, -5999.5, 10, 1.6, 40},
			{"after a stall, capped at two ticks", 10, -5999.5, 10, 5, 40},
			{"a pool of 21, 1.05 s", 10, -5999.5, 10, 1.05, 2, 21},
			{"a pool of 21, 0.95 s", 10, -5999.5, 10, 0.95, 2, 21},
			{"beside it", 10.51, -5999.5, 10, 1, 0},
			{"in a jump, 0.2 over it", 10, -5999.3, 10, 1, 0},
			{"above the band", 10, -4899.5, 10, 1, 0},
		}
		local wrong = {}
		for _, cs in ipairs(cases) do
			local pl = player(cs[2], cs[3], cs[4], cs[7])
			pass(pl, cs[5])
			local got = pl.hits[1] and pl.hits[1][1] or 0
			local r = pl.hits[1] and pl.hits[1][2] or {}
			if got ~= cs[6] or (got > 0 and r.custom_type ~= G.TYPE) then
				wrong[#wrong + 1] = ("%s: %d, not %d"):format(cs[1], got, cs[6])
			end
		end
		check(def and def.name == "grug_nether:glowing_brimstone" and def.light_source == GLOW_LIGHT and
			def.diggable == false and def.is_ground_content == false and def.damage_per_second == nil and
			def.walkable ~= false and period == 1 and hazard == G.TYPE and cause == G.TYPE and #wrong == 0,
			("the glowing rock: light %s (layout.lua N.GLOW_LIGHT), not dug, no damage_per_second (a " ..
			"creature takes nothing); a player on it loses ceil(5 %%) of the pool a whole tick of the " ..
			"visit's time, two at most (%d cases: on its top, a hair under and over it, its edge, " ..
			"jittered visits, 0.4 to 1.6 s, a stall, a pool of 21; beside it, in a jump, above the " ..
			"band nothing)%s"):format(tostring(def and def.light_source),
			#cases, wrong[1] and (": " .. table.concat(wrong, "; ")) or ""))
	end
end

-- ---- 5. the walk data with the Expeditions' reader ---------------------------------------
do
	local f = Wk.floor(c, L, 1)
	local g = WG.new(f)
	local hall = by[L.hall.site]
	local a = L.hall.arrival
	local s = WG.cell(g, a.x - f.x0, a.y - f.base_y, a.z - f.z0, 2)
	-- the floor cell farthest from the arrival a body of two reaches over the masks
	local t, best = nil, -1
	if s then
		for i, cost in pairs(WG.distances(g, s, 2)) do
			if cost > best or (cost == best and i < t) then t, best = i, cost end
		end
	end
	local far_x, far_z = t and WG.xz(g, t)
	local path = s and t and WG.path(g, s, t, 2)
	check(f.conflicts == 0 and s ~= nil and t ~= nil and path ~= nil, ("floor 1's grid (%d x %d, %d " ..
		"walking cells) reads with grug_expeditions/walkgrid.lua; a body of two walks it from the " ..
		"hall's arrival to the floor's farthest cell it reaches, %d,%d (%d cells)"):format(f.sx, f.sz,
		f.cells, (far_x or 0) + f.x0, (far_z or 0) + f.z0, path and #path or 0))
	local links = Wk.links(c, L, by)
	local ok, cells = true, 0
	for _, l in ipairs(links) do
		if not l.path then ok = false else cells = cells + #l.path end
		if l.path and (l.path[1].y ~= l.from.pos.y or l.path[#l.path].y ~= l.to.pos.y) then ok = false end
	end
	check(ok and #links > 0, ("%d links (ramps and descents) each a walker's way from its upper " ..
		"cavern to its lower one (%d cells)"):format(#links, cells))
	print(("     walk data sizes: floor grid %d bytes per floor (4 planes), links %d cells"):format(
		#f.grid, cells))
end

-- ---- 6. two sizes: the layout's cost and payload ------------------------------------------
-- (Round 90 SIZE: the shipped size is B, 8 floors; PACK: a quarter of it for comparison,
-- 4 floors of about 30 caverns)
for _, size in ipairs({{label = "shipped 8 floors", over = {}},
		{label = "small 4 floors of 30", over = {floors = 4, caverns = {28, 32}, lakes = 3, wells = 10}}}) do
	local pp = params(size.over)
	local t0 = os.clock()
	local LL = N.build(pp, N.seed_text("12345", 0, 1), (accepting()))
	local t_build = os.clock() - t0
	local cc = R.compile(LL, N.shape_box)
	local t1 = os.clock()
	local rep = P.run(LL, cc, N.site_index(LL))
	local t_proof = os.clock() - t1
	local payload = text_of(LL)
	local b = {x1 = math.huge, x2 = -math.huge, z1 = math.huge, z2 = -math.huge,
		y1 = math.huge, y2 = -math.huge}
	for _, q in ipairs(cc.prims) do
		b.x1, b.x2 = math.min(b.x1, q.x1), math.max(b.x2, q.x2)
		b.z1, b.z2 = math.min(b.z1, q.z1), math.max(b.z2, q.z2)
		b.y1, b.y2 = math.min(b.y1, q.y1), math.max(b.y2, q.y2)
	end
	local chunks = 0
	for _ in pairs(cc.index) do chunks = chunks + 1 end
	check(#rep.failures == 0, ("%s: %d caverns, %d ways, %d shapes, box %d x %d x %d nodes, %d " ..
		"map chunks touched; build %.0f ms, proofs %.0f ms, payload %d bytes"):format(size.label,
		#LL.sites, #LL.ways, #LL.shapes, b.x2 - b.x1 + 1, b.z2 - b.z1 + 1, b.y2 - b.y1 + 1, chunks,
		t_build * 1000, t_proof * 1000, #payload))
end

-- ---- 7. the output pin: what the generator writes for one fixed seed and record ------
-- Every node of the shipped level (seed 12345, record 0, the chunks the layout touches,
-- each with its shell; the glowing rock told apart from brimstone, GEN2) and the placements, as two checksums beside N.SCHEMA in
-- tools/r90_gen/output_pin.txt. A change of what the generator produces changes them; with
-- the same SCHEMA that is a release that would leave seams without a Nether reset (upgrade
-- contract 6.2): raise N.SCHEMA (its proof cache and nether:changed follow it) and write
-- the new line into the pin. One line per architecture, keyed by LuaJIT's jit.arch (Round
-- 91.1): the same seed builds another level on arm64 than on x64 (found by the round's
-- baseline run; cause not established), so each machine pins its own; a line is written on
-- its own architecture.
do
	local M31 = 2147483647
	local LP = N.build(p, N.seed_text("12345", 0, 1), (accepting()))
	local cc = R.compile(LP, N.shape_box)
	local keys = {}
	for k in pairs(cc.index) do keys[#keys + 1] = k end
	table.sort(keys)
	local h = 7
	local data, p2 = {}, {}
	for _, k in ipairs(keys) do
		local cx = (k + 512) % 1024 - 512
		local rest = (k - cx) / 1024
		local cy = (rest + 512) % 1024 - 512
		local cz = (rest - cy) / 1024
		local e0 = {x = cx * 80 - 48, y = cy * 80 - 48, z = cz * 80 - 48}
		local e1 = {x = e0.x + 111, y = e0.y + 111, z = e0.z + 111}
		R.write(cc, PIN_IDS, e0, e1, data, p2, e0, e1)
		for i = 1, 112 * 112 * 112 do
			h = (h * 31 + (data[i] or 0) * 4 + (p2[i] or 0)) % M31
		end
	end
	local ph = 7
	local text = text_of(LP.placements) .. text_of(LP.hall)
	for i = 1, #text do ph = (ph * 31 + text:byte(i)) % M31 end
	local arch = jit and jit.arch or "lua"
	local line = ("%s SCHEMA %s NODES %d PLACEMENTS %d"):format(arch, N.SCHEMA, h, ph)
	local pin = ""
	local f = io.open(repo .. "/tools/r90_gen/output_pin.txt", "r")
	if f then
		for l in f:lines() do
			if l:sub(1, #arch + 1) == arch .. " " then pin = l end
		end
		f:close()
	end
	local pin_schema = pin:match("^%S+ SCHEMA (%S+)")
	if pin == line then
		check(true, "the generator's output matches its pin for " .. N.SCHEMA .. " on " .. arch)
	elseif pin_schema == N.SCHEMA then
		check(false, "the generator's output changed under the same N.SCHEMA: raise N.SCHEMA " ..
			"(a Nether reset) and pin: " .. line)
	elseif pin == "" then
		check(false, "no pin line for " .. arch .. " yet: add " .. line .. " to tools/r90_gen/output_pin.txt")
	else
		check(false, "N.SCHEMA changed: write the new pin into tools/r90_gen/output_pin.txt: " .. line)
	end
end

if failures > 0 then error(failures .. " failure(s)", 0) end
print("all passed")
