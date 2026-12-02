-- Round 28 Lane M1 (zone and town names for players), portable test (LuaJIT).
--
--   luajit tools/r28_m1/portable_test.lua [repo]
--
-- Loads the REAL grug_map location_view.lua (pure) and location.lua plus
-- grug_core hud_layout.lua and grug_map atlas.lua on a fake engine. Checks:
--   N  names: the zone's display name; the town's name inside a start town's
--      or capital city's footprint only (not in the rest of its box); a
--      village keeps the zone's name; open sea; the exact footprint query is
--      asked only inside a town's box;
--   D  debounce: the brief's city example (leave and re-enter within the
--      display: each change shows at once and restarts the display, fix
--      0.50.2 ruling H3; it used to wait), A->B->A, A->B->C, an unchanged
--      sample shows nothing;
--   T, P  (zone tooltips and the zone markers' placement; gone in Round
--      44 with the zone markers, which the map window does not draw);
--   R  runtime: banner element on join, the join banner, DISPLAY s then
--      hidden, the debounce through the real globalstep, text_of for the
--      minimap line, no zone-marker provider (Round 44), HUD traffic
--      only on changes, nothing during character creation; N the Nether's
--      names below its border (Round 90), no town or capital there; L layout: the
--      flight-boundary warning between the zone and level-up banners. The
--      per-sample cost is measured by the engine probe
--      (tools/r28_m1/probe.sh), not on this fake world.
-- Prints "R28 M1 PORTABLE PASS checks=<n>" or the failures.
grug_sounds = {play = function() return false end, CLICK_STYLE = ""} -- Round 34 sound hooks: silent here
local repo = arg[1] or "."
local checks, failures = 0, {}
local function check(ok, label)
	checks = checks + 1
	if not ok then failures[#failures + 1] = label end
end

local L = dofile(repo .. "/mods/PLAYER/grug_map/location_view.lua")

-- ---------------------------------------------------------------------------
-- N: which name a position shows
-- ---------------------------------------------------------------------------
-- A small world: Dawnmere Fields (start zone, z < -2300) with the start town
-- Dawnmere at (0, -2550) (a 152 square), Goldmead Vale (-2300 <= z < -1800)
-- with a village at (-120, -2020), Highcourt zone (z >= -1800) with the
-- capital city Highcourt at (0, -1500) (a round city of radius 200 inside its
-- 532 square), open sea beyond |x| > 1000.
local ZONE_NAMES = {elandor_dawnmere_fields = "Dawnmere Fields",
	elandor_goldmead_vale = "Goldmead Vale", elandor_highcourt = "Highcourt"}
local function zone_at(x, z)
	if math.abs(x) > 1000 then return nil end
	if z < -2300 then return "elandor_dawnmere_fields" end
	if z < -1800 then return "elandor_goldmead_vale" end
	return "elandor_highcourt"
end
local footprint_calls = 0
local function footprint_at(x, z)
	footprint_calls = footprint_calls + 1
	if math.abs(x) <= 76 and math.abs(z + 2550) <= 76 then return "hard:anchor_002" end
	if x * x + (z + 1500) * (z + 1500) <= 200 * 200 then return "hard:anchor_008" end
	if x == -120 and z == -2020 then return "functional:village" end
	return nil
end
local TOWNS = {{name = "Dawnmere", x = 0, z = -2550, footprint = "hard:anchor_002"},
	{name = "Highcourt", x = 0, z = -1500, footprint = "hard:anchor_008"}}
local resolve = L.resolver({zone_at = zone_at, names = ZONE_NAMES, towns = TOWNS,
	reach = 266, footprint_at = footprint_at})
do
	check(resolve(0, -2550) == "Dawnmere", "N start town centre shows the town")
	check(resolve(75, -2480) == "Dawnmere", "N start town edge (inside) shows the town")
	check(resolve(90, -2550) == "Dawnmere Fields", "N just outside the start town: zone")
	check(resolve(-120, -2020) == "Goldmead Vale", "N village keeps the zone name")
	check(resolve(0, -1500) == "Highcourt" and resolve(150, -1400) == "Highcourt",
		"N capital city shows the city")
	footprint_calls = 0
	check(resolve(250, -1500) == "Highcourt", "N outside the city, in its zone: zone name")
	check(footprint_calls == 1, "N one exact query inside a town box")
	footprint_calls = 0
	check(resolve(400, -2100) == "Goldmead Vale" and resolve(500, -2600) == "Dawnmere Fields",
		"N plain zone names")
	check(footprint_calls == 0, "N no exact query outside every town box")
	check(resolve(2000, -2000) == L.OPEN_SEA, "N open sea")
	local unnamed = L.resolver({zone_at = function() return "front_x" end, names = {},
		towns = {}, reach = 266, footprint_at = footprint_at})
	check(unnamed(0, 0) == "front_x", "N a zone without a name shows its id")
end

-- ---------------------------------------------------------------------------
-- D: debounce
-- ---------------------------------------------------------------------------
-- The times are written for the first 1.5 s display and scaled to DISPLAY
-- (Round 47 ruling 21: 4 s; tools/r47_nz pins the value).
-- (rounded to 1/64 s, so a display's end is exactly its start + DISPLAY)
local function t(x) return math.floor(x * L.DISPLAY / 1.5 * 64 + 0.5) / 64 end
-- A runtime wait over a display grows by whole seconds, keeping the phase
-- of the one-second samples.
local EXTRA = math.ceil(L.DISPLAY - 1.5)
do
	local s = L.new_state()
	check(L.sample(s, "Dawnmere Fields", t(0)) == "Dawnmere Fields", "D join shows the location")
	check(L.sample(s, "Dawnmere Fields", t(0.5)) == nil, "D busy: nothing")
	check(L.expire(s, "Dawnmere Fields", t(1.4)) == nil, "D before the end: nothing")
	check(L.expire(s, "Dawnmere Fields", t(1.5)) == false, "D end, same place: hide")
	check(s.busy_until == nil, "D idle after hiding")
	check(L.sample(s, "Dawnmere Fields", t(2)) == nil, "D unchanged sample: nothing")
	-- The brief's example: enter the city, leave and re-enter within the
	-- display. Since fix 0.50.2 (ruling H3) every change replaces the
	-- running display at once and starts its time afresh; it used to wait.
	check(L.sample(s, "Highcourt City", t(10)) == "Highcourt City", "D enter city: shows")
	check(L.sample(s, "Highcourt", t(11)) == "Highcourt", "D left the city while busy: shows at once")
	check(s.busy_until == t(11) + L.DISPLAY, "D ...for a full display")
	check(L.expire(s, "Highcourt", t(10) + L.DISPLAY) == nil, "D the first display's end: nothing")
	check(L.sample(s, "Highcourt City", t(11.5)) == "Highcourt City", "D back in: shows again")
	check(L.expire(s, "Highcourt City", t(11.5) + L.DISPLAY) == false,
		"D the last display runs its full time, then hides")
	check(s.shown == "Highcourt City", "D shown is the city")
	-- A -> B -> A
	local a = L.new_state()
	L.sample(a, "A", t(0))
	L.expire(a, "A", t(1.5))
	check(L.sample(a, "B", t(3)) == "B", "D A->B shows B")
	check(L.sample(a, "A", t(4)) == "A", "D A->B->A: A shows at once")
	check(a.busy_until == t(4) + L.DISPLAY, "D the replacing display runs DISPLAY s")
	check(L.expire(a, "A", t(4) + L.DISPLAY) == false, "D then hides")
	-- A -> B -> C
	local c = L.new_state()
	L.sample(c, "A", t(0))
	L.expire(c, "A", t(1.5))
	L.sample(c, "B", t(2))
	check(L.sample(c, "C", t(3)) == "C", "D A->B->C: C shows at once")
	check(L.sample(c, "C", t(3.5)) == nil, "D ...and once")
	check(L.sample(L.new_state(), nil, t(0)) == nil, "D no location: nothing")
end

-- ---------------------------------------------------------------------------
-- R: runtime (location.lua on a fake engine)
-- ---------------------------------------------------------------------------
local now_us = 0
local joins, leaves, steps, loaded, logs = {}, {}, {}, {}, {}
local players = {}
local function new_player(name, pos)
	local p = {name = name, pos = pos, huds = {}, next_id = 0, sent = 0}
	function p:get_player_name() return self.name end
	function p:get_pos() return {x = self.pos.x, y = self.pos.y, z = self.pos.z} end
	function p:hud_add(def)
		self.next_id = self.next_id + 1
		local copy = {}
		for k, v in pairs(def) do copy[k] = v end
		self.huds[self.next_id] = copy
		self.sent = self.sent + 1
		return self.next_id
	end
	function p:hud_change(id, stat, value)
		assert(self.huds[id], "hud_change on a removed element")
		self.huds[id][stat] = value
		self.sent = self.sent + 1
	end
	return p
end
rawset(_G, "core", {
	get_current_modname = function() return "grug_map" end,
	get_modpath = function() return repo .. "/mods/PLAYER/grug_map" end,
	get_us_time = function() return now_us end,
	-- Round 30 P3 caches the zone-marker grid in the world directory; a path
	-- that never exists makes every run sample afresh and the write a no-op.
	get_worldpath = function() return "/nonexistent/grug_r28_m1_world" end,
	safe_file_write = function() return false end,
	log = function(_, text) logs[#logs + 1] = text end,
	register_on_mods_loaded = function(fn) loaded[#loaded + 1] = fn end,
	register_on_joinplayer = function(fn) joins[#joins + 1] = fn end,
	register_on_leaveplayer = function(fn) leaves[#leaves + 1] = fn end,
	register_globalstep = function(fn) steps[#steps + 1] = fn end,
	get_connected_players = function()
		local list = {}
		for _, p in pairs(players) do list[#list + 1] = p end
		table.sort(list, function(a, b) return a.name < b.name end)
		return list
	end,
	get_player_by_name = function(name) return players[name] end,
	get_player_window_information = function() return nil end,
})
local STASIS = {}
rawset(_G, "grug_core", {
	player_in_creation_stasis = function(name) return STASIS[name] == true end,
	FEED_COLOR = {notice = 0xf0e6c8},
	zone_authority_installed = function() return true end,
	settlement_socket_settlements = function()
		return {{key = "dawnmere", display_name = "Dawnmere", anchor = {x = 0, y = 10, z = -2550}},
			{key = "highcourt", display_name = "Highcourt", anchor = {x = 0, y = 10, z = -1500}},
			{key = "goldmead_village", display_name = "Goldmead Village",
				anchor = {x = -120, y = 10, z = -2020}}}
	end,
})
dofile(repo .. "/mods/CORE/grug_core/hud_layout.lua")
local RECORDS = {
	elandor_dawnmere_fields = {id = "elandor_dawnmere_fields", numeric_id = 6,
		display_name = "Dawnmere Fields", level_min = 1, level_max = 10},
	elandor_goldmead_vale = {id = "elandor_goldmead_vale", numeric_id = 7,
		display_name = "Goldmead Vale", level_min = 11, level_max = 20},
	elandor_highcourt = {id = "elandor_highcourt", numeric_id = 8,
		display_name = "Highcourt", level_min = 20, level_max = 30},
}
local zone_queries = 0
rawset(_G, "grug_zones", {
	id_at = function(x, z) zone_queries = zone_queries + 1 return zone_at(x, z) end,
	get = function(id) return RECORDS[id] end,
	water_class_at = function(x) return math.abs(x) > 1000 and "deep_ocean" or "land" end,
	hard_footprint_in = function(min_x, min_z)
		local id = footprint_at(min_x, min_z)
		if id and id:find("^hard:") then return id, "town" end
		if id then return id, "landmark" end
		return nil
	end,
})
rawset(_G, "grug_home", {locations = function()
	return {{id = "highcourt", label = "Highcourt", pos = {x = -60, y = 10, z = -1520}}}
end})
rawset(_G, "grug_map", {atlas = dofile(repo .. "/mods/PLAYER/grug_map/atlas.lua")})
grug_map.atlas.set_base_texture("base.png")
dofile(repo .. "/mods/PLAYER/grug_map/location.lua")
local M = grug_map.location
check(type(M) == "table" and M.text_at({x = 0, y = 0, z = -2550}) == "Dawnmere",
	"R location.lua publishes text_at")
for _, fn in ipairs(loaded) do fn() end
check(#grug_map.atlas.collect_markers(nil, {zone = true}) == 0 and #loaded == 0,
	"R no zone markers and no placement at start (Round 44)")

local function step(seconds)
	local target = now_us + seconds * 1e6
	while now_us < target do
		now_us = now_us + 50000
		for _, fn in ipairs(steps) do fn(0.05) end
	end
end
do
	local p = new_player("p1", {x = 300, y = 10, z = -2600})
	players.p1 = p
	for _, fn in ipairs(joins) do fn(p) end
	local banner
	for id, def in pairs(p.huds) do
		-- The banner, not its PvP subtitle (Round 31) on the same anchor.
		if def.type == "text" and def.position and def.position.y == 0 and def.size then
			banner = id
		end
	end
	check(banner and p.huds[banner].size.x == 2.5 and p.huds[banner].style == 1,
		"R banner element added on join at 2.5x, bold, top centre")
	check(banner and p.huds[banner].offset.y == grug_core.hud_layout.zone_banner_offset(nil).y,
		"R banner at its layout anchor")
	step(1.0)
	check(p.huds[banner].text == "Dawnmere Fields", "R join shows the location")
	check(M.text_of(p) == "Dawnmere Fields" and M.text_of("p1") == "Dawnmere Fields",
		"R text_of feeds the minimap line")
	step(1.6 + EXTRA)
	check(p.huds[banner].text == "", "R hidden after DISPLAY s")
	local sent = p.sent
	step(5)
	check(p.sent == sent, "R a player standing still sends nothing")
	-- Walk into the start town.
	p.pos = {x = 10, y = 10, z = -2540}
	step(1.1)
	check(p.huds[banner].text == "Dawnmere", "R entering the start town shows its name")
	-- Leave and come back within the display: each crossing shows at the
	-- next sample, the last one for the full display (fix 0.50.2 ruling H3;
	-- it used to wait for the running display).
	p.pos = {x = 300, y = 10, z = -2600}
	step(1.0)
	check(M.text_of(p) == "Dawnmere Fields", "R the minimap line follows at once")
	check(p.huds[banner].text == "Dawnmere Fields", "R leaving replaces the town's banner")
	p.pos = {x = 10, y = 10, z = -2540}
	step(1.0)
	check(p.huds[banner].text == "Dawnmere", "R coming back shows the town again")
	step(L.DISPLAY - 1.1)
	check(p.huds[banner].text == "Dawnmere", "R ...for its full display")
	step(1.3)
	check(p.huds[banner].text == "", "R then it hides")
	-- A -> B -> C: start zone, Goldmead (village), Highcourt city.
	p.pos = {x = -120, y = 10, z = -2020}
	step(1.1)
	check(p.huds[banner].text == "Goldmead Vale", "R the village shows its zone")
	p.pos = {x = 0, y = 10, z = -1500}
	step(1.0)
	check(p.huds[banner].text == "Highcourt", "R the city replaces the village's banner")
	step(L.DISPLAY - 1.1)
	check(p.huds[banner].text == "Highcourt", "R ...for its full display")
	step(1.3)
	check(p.huds[banner].text == "", "R and hides")
	for _, fn in ipairs(leaves) do fn(p) end
	players.p1 = nil
	check(M.text_of("p1") == "", "R leave clears the player")
end

-- The Nether (Round 90 lane ZONE, the real grug_core/nether.lua): below the
-- border its places' names, whatever lies above (here the Highcourt city,
-- whose capital would play its music); back up, the zone's name again.
do
	grug_core.nether = dofile(repo .. "/mods/CORE/grug_core/nether.lua")
	grug_core.nether.set_hall({min = {x = -10, y = -5210, z = -1510}, max = {x = 10, y = -5200, z = -1490}})
	local p = new_player("p3", {x = 0, y = 10, z = -1500})
	players.p3 = p
	for _, fn in ipairs(joins) do fn(p) end
	local banner
	for id, def in pairs(p.huds) do
		if def.type == "text" and def.position and def.position.y == 0 and def.size then
			banner = id
		end
	end
	step(1.1)
	check(M.text_of(p) == "Highcourt", "N the city above")
	p.pos = {x = 0, y = -6000, z = -1500}
	step(1.1)
	check(p.huds[banner].text == "The Nether" and M.text_of(p) == "The Nether",
		"N below the border: The Nether")
	check(M.capital_of("p3") == nil and not M.in_town("p3"), "N no capital and no town down there")
	check(M.text_at({x = 0, y = -6000, z = -1500}) == "The Nether", "N text_at agrees")
	p.pos = {x = 0, y = -5209.5, z = -1500}
	step(1.1)
	check(p.huds[banner].text == "Arrival Hall" and M.text_of(p) == "Arrival Hall", "N the hall's name")
	p.pos = {x = 300, y = -4000, z = -2600}
	step(1.1)
	check(M.text_of(p) == "Dawnmere Fields", "N above the border the zone again")
	for _, fn in ipairs(leaves) do fn(p) end
	players.p3 = nil
	grug_core.nether = nil
end

-- Character creation: the player waits at the engine's spawn spot in
-- stasis; nothing names it, and release shows the start town.
do
	STASIS.p2 = true
	local p = new_player("p2", {x = 300, y = 10, z = -2600})
	players.p2 = p
	for _, fn in ipairs(joins) do fn(p) end
	local banner
	for id, def in pairs(p.huds) do
		-- The banner, not its PvP subtitle (Round 31) on the same anchor.
		if def.type == "text" and def.position and def.position.y == 0 and def.size then
			banner = id
		end
	end
	step(3)
	check(p.huds[banner].text == "" and M.text_of(p) == "",
		"R creation stasis: no banner and no minimap line")
	STASIS.p2 = nil
	p.pos = {x = 10, y = 10, z = -2540}
	step(1.1)
	check(p.huds[banner].text == "Dawnmere" and M.text_of(p) == "Dawnmere",
		"R after release the first sample shows the start town")
	for _, fn in ipairs(leaves) do fn(p) end
	players.p2 = nil
end

-- Layout: the flight-boundary warning sits below the zone banner and above
-- the level-up banner (0.25 H, size 2) at 720p and the usual scalings.
do
	local layout = grug_core.hud_layout
	for _, w in ipairs({{720, 1, 1}, {1080, 1, 1}, {1080, 1.5, 1.5}, {1440, 2, 2}}) do
		local window = {size = {x = w[1] * 16 / 9, y = w[1]}, real_hud_scaling = w[2],
			real_gui_scaling = w[3]}
		local hud, gui = w[2], w[3]
		local banner = layout.zone_banner_offset(window)
		local banner_bottom = (banner.y + math.ceil(20 * 2.5 * gui / hud) / 2) * hud
		local warning = layout.flight_warning_offset(window)
		local line = math.ceil(20 * gui / hud) * hud
		local top, bottom = warning.y * hud - line / 2, warning.y * hud + line / 2
		local target_bottom = (layout.TARGET_FRAME_Y + math.ceil(20 * gui / hud) / 2) * hud
		local banner_top = (banner.y - math.ceil(20 * 2.5 * gui / hud) / 2) * hud
		check(banner_top > target_bottom, "L zone banner below the target frame at " .. w[1])
		check(top > banner_bottom, "L flight warning below the zone banner at " .. w[1])
		check(bottom < 0.25 * w[1] - 20 * gui, "L flight warning above the level-up banner at " ..
			w[1] .. "p scale " .. w[2])
	end
	check(layout.anchors.flight_warning.position.y == 0 and
		layout.anchors.flight_warning.offset.y == layout.flight_warning_offset(nil).y,
		"L flight warning anchor")
end

if #failures > 0 then
	for _, label in ipairs(failures) do print("FAIL " .. label) end
	error(("R28 M1 PORTABLE FAIL %d/%d"):format(#failures, checks), 0)
end
print("R28 M1 PORTABLE PASS checks=" .. checks)
