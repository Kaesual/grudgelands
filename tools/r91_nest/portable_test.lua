-- Round 91 lane NEST fixture (LuaJIT, plain 5.1): the Worm Nest as a danger, not a reward (the
-- user's answers after Round 91 WIRE: "the sacs should never give coins ... they should drop
-- nothing at all"; "raise the number of sacs and the number of worms allowed at most a little").
-- Each case fails on the base (round91 4afde255):
--   P  the pay: the brood sac's definition drops nothing (no row, no coin bag, no experience),
--      and nether_places.lua's death boundary settles a sac and a worm a sac became as paying
--      nothing (the drop filter refuses, the boundary's loot and experience guards are set
--      before it runs, so no gear, experience, quest, achievement or participant credit),
--      while the nest's own worm and its mini-boss settle as before; init.lua's boundary
--      honours those guards (read from the file);
--   N  the numbers: the cap 9 (was 6), the sacs a nest 8 and 7 (was 3 to 5), vents 9;
--   G  on the 40 layouts of the seed check (their first attempt): every nest's sacs (the count
--      by its size, never fewer than N.NEST.sacs_min, more than the old five), none on a vent,
--      none in a way's mouth (the generator's own keep capsules), none in the Cradleback's room,
--      spread (no cell within N.NEST.reach of every sac; the most from one cell counted), its
--      vents (at least N.NEST_VENTS, the worms it can hold against the cap counted).
--   luajit tools/r91_nest/portable_test.lua <repo>
local repo = arg[1] or "."
local failures = 0
local function check(ok, message)
	if ok then print("ok   " .. message) else failures = failures + 1; print("FAIL " .. message) end
end
local function read(path)
	local f = assert(io.open(repo .. "/" .. path, "rb"))
	local text = f:read("*a")
	f:close()
	return text
end

local C = dofile(repo .. "/mods/ENTITIES/grug_mobs/nether_cast.lua")

-- ---- P. the pay -------------------------------------------------------------------------------
-- a stand-in engine: whatever the files ask for at load answers a do-nothing
local nop
nop = setmetatable({}, {__index = function() return nop end, __call = function() return nop end})
local function stub()
	return setmetatable({}, {__index = function() return nop end})
end
local function env_of(gm)
	return setmetatable({
		grug_mobs = gm,
		grug_core = stub(),
		grug_mapgen = stub(),
		mobs = stub(),
		core = setmetatable({registered_entities = setmetatable({}, {__index = function(t, k)
			local v = {}
			rawset(t, k, v)
			return v
		end})}, {__index = function() return nop end}),
	}, {__index = _G})
end
do
	local registered = {}
	local gm = stub()
	gm.nether_cast = C
	local K = stub()
	function K.base(def) return def end
	gm.nether_kit = K
	gm.nether_family_kit = stub()
	function gm.register_mob(name, def) registered[name] = def end
	local chunk = assert(loadfile(repo .. "/mods/ENTITIES/grug_mobs/nether_minibosses.lua"))
	setfenv(chunk, env_of(gm))
	local ok, err = pcall(chunk)
	check(ok, "P nether_minibosses.lua loads on the stand-in engine" .. (ok and "" or (": " .. tostring(err))))
	local d = registered["grug_mobs:nether_sac"] or {}
	check(type(d.drops) == "table" and #d.drops == 0 and d._grug_no_coin_bag == true and d._grug_xp_reward == 0,
		"P the sac's definition: no drop row (was one branded coin), no coin bag, no experience (the target " ..
		"frame's \"(no XP)\")")
end
do
	-- the boundary and the drop filter the file wraps, recorded
	local settled, filtered = {}, {}
	local gm = stub()
	gm.nether_cast = C
	gm.nether_minibosses = {PALE = "grug_mobs:nether_gargoyle_boss_pale", EMBER = "grug_mobs:nether_gargoyle_boss_ember",
		WIDOW = "grug_mobs:nether_succubus_boss", PLUMB = "grug_mobs:nether_demon_boss", SAC = "grug_mobs:nether_sac"}
	function gm.settle_mob_death(self)
		settled[#settled + 1] = {name = self.name, loot = self.temp.grug_kill_loot_settled == true,
			xp = self.temp.grug_xp_settled == true}
		return true
	end
	function gm._item_drop_filter(self, drops)
		filtered[#filtered + 1] = self.name
		return drops
	end
	local env = env_of(gm)
	local chunk = assert(loadfile(repo .. "/mods/ENTITIES/grug_mobs/nether_places.lua"))
	setfenv(chunk, env)
	local ok, err = pcall(chunk)
	check(ok, "P nether_places.lua loads on the stand-in engine" .. (ok and "" or (": " .. tostring(err))))
	local function body(name, place)
		place.size, place.dead, place.live = place.size or 1, 0, {}
		return {name = name, temp = {grug_nether_place = place}}
	end
	local ROW = {{name = C.COIN, chance = 1, min = 1, max = 1}}
	local cases = {
		{"sac", body("sac", {id = "poi:7:sac:1", kind = "sac"}), false},
		{"risen worm", body("risen", {id = "poi:7:risen:1", kind = "lurk", risen = true}), false},
		{"the nest's own worm", body("worm", {id = "poi:7:lurk:1", kind = "lurk"}), true},
		{"the nest's Cradleback", body("boss", {id = "poi:7:boss", kind = "boss"}), true},
		{"a Wickling pack's member", body("imp", {id = "pack:3", kind = "pack", size = 3}), true},
	}
	local good, bad = 0, {}
	for _, c in ipairs(cases) do
		local n0 = #settled
		local rows = ok and env.grug_mobs._item_drop_filter(c[2], ROW)
		if ok then env.grug_mobs.settle_mob_death(c[2]) end
		local s = settled[n0 + 1]
		local paid = rows == ROW and s and not s.loot and not s.xp
		local unpaid = rows == nil and s and s.loot and s.xp
		if (c[3] and paid) or (not c[3] and unpaid) then good = good + 1 else bad[#bad + 1] = c[1] end
	end
	check(good == #cases, ("P the death boundary: a sac and a worm a sac became pay nothing (the drop filter " ..
		"refuses, the loot and experience guards set before the boundary runs), the nest's own worm, its " ..
		"Cradleback and a pack pay as before (%d of %d%s)"):format(good, #cases,
		#bad > 0 and ("; wrong: " .. table.concat(bad, ", ")) or ""))
	local risen = cases[2][2].temp.grug_nether_place
	check(risen.gone == true, "P a risen worm killed is still gone for good")
	-- init.lua's boundary honours the two guards: the loot hooks and the experience (with the
	-- quest, achievement and participant credit after it)
	local init = read("mods/ENTITIES/grug_mobs/init.lua")
	check(init:find("if not self.temp.grug_kill_loot_settled then", 1, true) ~= nil and
		init:find("if self.temp.grug_xp_settled then\n\t\treturn false", 1, true) ~= nil and
		init:find("for _, callback in ipairs(eligible_kill_callbacks)", 1, true) ~= nil,
		"P init.lua's death boundary skips its loot hooks and its experience, quest and achievement credit " ..
		"under those guards")
end

-- ---- N. the numbers ---------------------------------------------------------------------------
local dir = repo .. "/mods/MAPGEN/grug_mapgen/nether"
local Z = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
local N = dofile(dir .. "/layout.lua")
check(C.SAC.cap == 9 and N.NEST and N.NEST.sacs[1] == 8 and N.NEST.sacs[2] == 7 and N.NEST.vents == C.SAC.cap and
	N.NEST.sacs_min > 5 and N.NEST_VENTS == 7, "N about half more: the cap 9 worms a nest (was 6), 8 sacs in the " ..
	"larger nests and 7 in the smaller (was 3 to 5), at least " .. tostring(N.NEST and N.NEST.sacs_min) ..
	", up to 9 vents (at least 7, was 5)")
check(C.SAC.ripen[1] == 20 and C.SAC.ripen[2] == 30 and C.SAC.respawn == 300 and C.SAC.warn == 6,
	"N the ripening 20 to 30 s and the return after 5 minutes stay (the user: good)")

-- ---- G. the 40 layouts --------------------------------------------------------------------------
-- (on the base the shipped numbers stand in for N.NEST, so the case runs and fails there)
local NEST = N.NEST or {sacs = {8, 7}, large = 7, sacs_min = 6, reach = 4}
do
	local p = N.params({level = 1, level_top = Z.BORDER_BOTTOM_Y - 1, level_bottom = Z.level_bottom(1)})
	local function capsule(k, x, z)
		local vx, vz = k.x2 - k.x1, k.z2 - k.z1
		local len2 = vx * vx + vz * vz
		local u = len2 > 0 and ((x - k.x1) * vx + (z - k.z1) * vz) / len2 or 0
		if u < 0 then u = 0 elseif u > 1 then u = 1 end
		local ex, ez = x - (k.x1 + u * vx), z - (k.z1 + u * vz)
		return math.sqrt(ex * ex + ez * ez) - k.w
	end
	local nests, held, sacs, on_vent, in_mouth, in_room, unspread, few = 0, 0, 0, 0, 0, 0, 0, 0
	local by_n, most, vents, room_for = {}, {}, {}, {}
	local first_bad
	local R2 = NEST.reach * NEST.reach
	for i = 1, 40 do
		local seed, rec = tostring(1000 + 7919 * math.ceil(i / 5)), (i - 1) % 5
		N.place_keep = {}
		local L = N.build(p, N.seed_text(seed, rec, 1), function() return true end)
		local keep = N.place_keep
		N.place_keep = nil
		local by = N.site_index(L)
		for _, po in ipairs(L.placements.pois) do
			if po.kind == "nest" then
				nests = nests + 1
				local s = by[po.site]
				local F = s.rmin - 2
				local list = po.spots.sacs or {}
				local n = #list
				sacs = sacs + n
				by_n[n] = (by_n[n] or 0) + 1
				local want = NEST.sacs[F >= NEST.large and 1 or 2]
				local function bad(why)
					first_bad = first_bad or ("%s/%d nest %s (%s, F %d): %s"):format(seed, rec, po.id, po.form, F, why)
				end
				if n < NEST.sacs_min or n ~= want then few = few + 1; bad(n .. " sacs, " .. want .. " planned") end
				local nv = #(po.spots.vents or {})
				vents[nv] = (vents[nv] or 0) + 1
				local hold = math.min(C.SAC.cap, nv) - #(po.creatures.lurks or {})
				room_for[hold] = (room_for[hold] or 0) + 1
				local b = po.spots.boss
				if b then held = held + 1 end
				for _, q in ipairs(list) do
					for _, v in ipairs(po.spots.vents or {}) do
						if v.x == q.x and v.z == q.z then on_vent = on_vent + 1; bad("a sac on a vent") end
					end
					for _, k in ipairs(keep[po.site] or {}) do
						if capsule(k, q.x, q.z) <= 0 then in_mouth = in_mouth + 1; bad("a sac in a way's mouth") end
					end
					if b and b.x1 and q.x >= b.x1 and q.x <= b.x2 and q.z >= b.z1 and q.z <= b.z2 then
						in_room = in_room + 1
						bad("a sac in the Cradleback's room")
					end
				end
				-- the most sacs within reach of one cell of the cavern
				local m = 0
				for x = s.x - s.reach, s.x + s.reach do
					for z = s.z - s.reach, s.z + s.reach do
						local c = 0
						for _, q in ipairs(list) do
							local dx, dz = q.x - x, q.z - z
							if dx * dx + dz * dz <= R2 then c = c + 1 end
						end
						if c > m then m = c end
					end
				end
				most[m .. "/" .. n] = (most[m .. "/" .. n] or 0) + 1
				if n > 0 and m >= n then unspread = unspread + 1; bad("every sac within reach of one cell") end
			end
		end
	end
	local function hist(h)
		local keys = {}
		for k in pairs(h) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		local out = {}
		for _, k in ipairs(keys) do out[#out + 1] = k .. ": " .. h[k] end
		return table.concat(out, ", ")
	end
	check(nests >= 150 and few == 0 and on_vent == 0 and in_mouth == 0 and in_room == 0,
		("G the 40 layouts' %d nests (%d the Cradleback holds): %d sacs, each nest its planned 8 or 7 (sacs a nest " ..
		"%s), none on a vent (%d), in a way's mouth (%d) or in the Cradleback's room (%d)%s"):format(nests, held,
		sacs, hist(by_n), on_vent, in_mouth, in_room, first_bad and ("; first: " .. first_bad) or ""))
	check(unspread == 0, ("G spread: no cell within %d nodes of every sac of its nest (%d do); the most from one " ..
		"cell, by nests: %s"):format(NEST.reach, unspread, hist(most)))
	local vmin = math.huge
	for k in pairs(vents) do vmin = math.min(vmin, k) end
	check(vmin >= N.NEST_VENTS, ("G every nest %d vents or more (vents a nest: %s); the worms its sacs can add " ..
		"beside its two starting ones before the cap or its vents stop them: %s"):format(N.NEST_VENTS, hist(vents),
		hist(room_for)))
end

if failures > 0 then error(failures .. " failure(s)", 0) end
print("all passed")
