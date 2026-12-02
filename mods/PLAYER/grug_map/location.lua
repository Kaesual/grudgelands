-- Zone and town names for players (Round 28 Lane M1; docs/design/world_map.md
-- "Zone and town names"). Why: players could not tell which zone they were
-- in, and quest texts and level routes now name zones.
--
--   * one location per player, sampled every second: the zone's display
--     name, or the town's name inside a start town or capital city (their
--     protected footprint, grug_zones.hard_footprint_in); villages, outposts,
--     camps and POIs keep the zone's name; on the arena Breach Road's
--     footprint (grug_mapgen.breach, Round 85) "Breach Road"; inside a Claim
--     Stone's claim (grug_housing.claim_at, exact in 3D, every claim state;
--     fix 0.50.2) the home's name (grug_housing.home_name, Round 86: for
--     everybody, the owner too) with the house icon before it, in place of
--     the zone's name only;
--   * inside a box of a live Expedition (grug_expeditions.run_at, arithmetic;
--     Round 71) that Expedition's name, not "Open sea";
--   * in the Nether (Round 90, grug_core.nether) its place's name (NAMES:
--     "The Nether", "Arrival Hall") before everything else; nothing of the
--     surface above counts there: no town, capital, claim, arena or
--     Expedition, and no zone discovery;
--   * the Map tab's location line shows the same text (window.lua);
--   * the line under the minimap shows it (minimap.lua reads text_of);
--   * whether the player stands in a start town or capital (in_town, the
--     quieter town bed of grug_ambience) and in which capital, with a few
--     nodes of hysteresis at the city border (capital_of, Round 35: music
--     plays only in the six capitals);
--   * the territory status at the same position (Round 32: friendly,
--     contested or enemy, grug_pvp.territory_at, sampled with the name)
--     colours the minimap line and both banner lines;
--   * the entry banner shows a new location or status top centre for
--     DISPLAY seconds, with the territory line under the name; a change at
--     a sample replaces a running banner and starts its time afresh (fix
--     0.50.2 ruling H3, location_view.lua);
--   * a changed zone at a sample, and a player's first sample, go to the
--     zone discovery (zone_discovery.lua, Round 47) when init.lua installed
--     it as `discovery`;
--   * (until Round 44 the Map tab also got one marker per zone with its
--     level band, placed at start; the map window draws none, ruling 12,
--     so the placement and its zone-grid cache are gone).
--
-- Pure rules: location_view.lua.

local layout = grug_core.hud_layout
local L = dofile(core.get_modpath(core.get_current_modname()) .. "/location_view.lua")
local M = {view = L}
grug_map.location = M

-- Half the capital city's reserved square (source/simple_map.lua,
-- hard_capital_city_v1 bound_width 532), which is larger than a start town's
-- (152): a town is asked about only inside this box round its anchor.
local TOWN_REACH = 266
local TICK = 0.1
-- No territory status (the open sea, no faction): the calm notice colour.
local COLOR = grug_core.FEED_COLOR.notice

-- Comparison figures for the report: samples and their summed cost.
M.stats = {samples = 0, us = 0}

local resolve, town_at
-- The claims (fix 0.50.2): grug_map depends on grug_housing, so it is
-- loaded; a fixture without it names no claim.
local housing = rawget(_G, "grug_housing")
-- The arena Breach Road of this world (grug_mapgen's layout; Round 85): its
-- footprint's columns show its name; a fixture without it names none.
local mapgen = rawget(_G, "grug_mapgen")
local breach = mapgen and mapgen.breach
local floor = math.floor
local function arena_text(pos)
	if breach and breach.inside(floor(pos.x + 0.5), floor(pos.z + 0.5)) then
		return breach.name
	end
end

local function zone_names()
	return setmetatable({}, {__index = function(names, id)
		local record = grug_zones.get(id)
		local name = record and record.display_name or id
		rawset(names, id, name)
		return name
	end})
end

-- The start towns and capital cities: every registered settlement whose
-- anchor column lies in a hard "town" footprint (villages, outposts and
-- camps have none). A capital is told from a start town by its anchor slot
-- in the settlement registry and carries its settlement key.
local function build_resolver()
	if not grug_core.zone_authority_installed() then return nil end
	local towns = {}
	for _, row in ipairs(grug_core.settlement_socket_settlements()) do
		local a = row.anchor
		local id, kind = grug_zones.hard_footprint_in(a.x, a.z, a.x, a.z)
		if kind == "town" then
			towns[#towns + 1] = {name = row.display_name or row.key, x = a.x, z = a.z,
				footprint = id, capital = row.slot == "capital" and row.key or nil}
		end
	end
	return L.resolver({zone_at = grug_zones.id_at, names = zone_names(),
		towns = towns, reach = TOWN_REACH,
		footprint_at = function(x, z) return (grug_zones.hard_footprint_in(x, z, x, z)) end})
end
resolve, town_at = build_resolver()

-- The Nether's place at `pos` (grug_core.nether.place_at), or nil; a
-- fixture's stub grug_core without the zone has none.
local function nether_place(pos)
	local nether = grug_core.nether
	return nether and nether.place_at(pos)
end

-- The location text at a position ("" before the world authority exists),
-- the arena's name on its footprint, the Nether's place below the border.
function M.text_at(pos)
	local place = nether_place(pos)
	if place then return grug_core.nether.NAMES[place] end
	return arena_text(pos) or resolve and resolve(pos.x, pos.z) or ""
end

-- ---------------------------------------------------------------------------
-- Per-player location and the entry banner
-- ---------------------------------------------------------------------------

-- player name -> {state, text, status, town, capital, zone, next_sample,
-- banner, line, offset_y, shown_text, shown_line, shown_color}; `zone` is
-- the last sample's zone id (false for none, nil before the first sample)
local players = {}
-- player name -> true while a banner display runs
local busy = {}

local function now_seconds()
	return core.get_us_time() / 1000000
end

-- The player's current location text ("" before the first sample), the
-- colour of its territory status (the minimap line) and whether it is a
-- home's name (Round 86: shown with the house icon).
function M.text_of(player)
	local name = type(player) == "string" and player or player:get_player_name()
	local rec = players[name]
	if not rec then return "", COLOR, false end
	return rec.text, L.color(rec.status, COLOR), rec.home == true
end

-- The territory status at `pos` for the player: "friendly", "contested",
-- "enemy" or nil. grug_pvp owns the rule (and the depth rule behind it);
-- it does not depend on this mod (nor this one on it), so it is looked up
-- at sample time.
local function territory(player, pos)
	local pvp = rawget(_G, "grug_pvp")
	return pvp and pvp.territory_at(pos, grug_factions.get_faction(player)) or nil
end

-- Whether the player stood inside a start town or capital city at the last
-- sample (grug_ambience, Round 34: a quieter bed).
function M.in_town(name)
	local rec = players[name]
	return rec ~= nil and rec.town == true
end

-- The settlement key of the capital the player counted as in at the last
-- sample (with the border hysteresis of location_view.lua capital_at), or
-- nil (grug_ambience, Round 35: music plays only in the capitals).
function M.capital_of(name)
	local rec = players[name]
	return rec and rec.capital or nil
end

-- The zone a sample found (nil in a town or at sea) against the last one:
-- only a change, or the player's first sample, reaches the discovery. The
-- first sample also names the zone under a town (a new character's start
-- town: its start zone is marked silently).
local function discover(player, rec, zone, pos)
	local discovery = M.discovery
	if not discovery or not resolve then return end
	local key = zone or false
	if rec.zone == key then return end
	if rec.zone == nil then
		discovery.start(player, zone or grug_zones.id_at(pos.x, pos.z))
	end
	rec.zone = key
	discovery.enter(player, zone)
end

-- Returns the location text (nil for none), the territory status and
-- whether the text is a home's name.
local function sample(player, rec)
	local started = core.get_us_time()
	local pos = player:get_pos()
	local place = nether_place(pos)
	if place then
		local text = grug_core.nether.NAMES[place]
		local status = territory(player, pos)
		M.stats.samples = M.stats.samples + 1
		M.stats.us = M.stats.us + (core.get_us_time() - started)
		rec.text, rec.status, rec.town, rec.home, rec.capital = text, status, false, false, nil
		return text, status, false
	end
	local text, town, here, zone = "", false, nil, nil
	local home = false
	if resolve then
		text, town, here, zone = resolve(pos.x, pos.z)
		rec.capital = L.capital_at(town_at, rec.capital, pos.x, pos.z, here)
	end
	-- On the arena's footprint its name, like a claim's below.
	text = arena_text(pos) or text
	-- Inside a claim its name instead (ruling H1, no hysteresis: H2); the
	-- zone handed to the discovery stays the column's.
	local claim = housing and housing.claim_at(pos)
	if claim then text, home = housing.home_name(claim), true end
	-- grug_expeditions does not depend on this mod (nor this one on it).
	local expeditions = rawget(_G, "grug_expeditions")
	local run = expeditions and expeditions.run_at(pos)
	if run then text, home = expeditions.definition(run.expedition).name, false end
	local status = territory(player, pos)
	M.stats.samples = M.stats.samples + 1
	M.stats.us = M.stats.us + (core.get_us_time() - started)
	rec.text, rec.status, rec.town, rec.home = text, status, town == true, home
	discover(player, rec, zone, pos)
	return text ~= "" and text or nil, status, home
end

-- The house icon before a home's name in the banner (Round 86): the
-- banner's and the icon's offset x and the icon's scale for `text` in the
-- window (hud_layout.icon_before_offsets: the banner's bold font at
-- banner_size below) and that size, or nil for no icon. The icon's element
-- is added at the first home a player enters.
local ICON_PX = 32 -- grug_housing.HOME_ICON's side
-- A home's name wider than BANNER_SHARE of the window (with its icon) is
-- drawn smaller than ZONE_BANNER_SIZE until it fits: 24 wide letters at a
-- GUI scaling of 1.5 would otherwise run under the minimap.
local BANNER_SHARE = 0.6
local function banner_size(text, window)
	local size = layout.ZONE_BANNER_SIZE
	local width = window and window.size and tonumber(window.size.x)
	if not width then return size end
	local g = layout.icon_before(text, layout.font_px(size, window), true)
	if g.width <= BANNER_SHARE * width then return size end
	return math.max(1, size * BANNER_SHARE * width / g.width)
end

local function banner_icon(player, rec, text, window)
	if not rec.home or text == "" then return nil end
	if not rec.icon then
		local anchor = layout.anchors.zone_banner
		rec.icon = player:hud_add({type = "image",
			position = {x = anchor.position.x, y = anchor.position.y},
			offset = {x = 0, y = rec.offset_y}, alignment = {x = 0, y = 0},
			scale = {x = 1, y = 1}, text = "", z_index = 2})
		rec.icon_text, rec.icon_x, rec.icon_y, rec.icon_scale = "", 0, rec.offset_y, 1
	end
	local size = banner_size(text, window)
	local icon = layout.icon_before_offsets(text, size, true, window, ICON_PX)
	icon.size = size
	return icon
end

-- The banner's offset x, its size and its icon; only what changed is sent.
local function place_icon(player, rec, icon)
	local size = icon and icon.size or layout.ZONE_BANNER_SIZE
	if (rec.banner_size or layout.ZONE_BANNER_SIZE) ~= size then
		rec.banner_size = size
		player:hud_change(rec.banner, "size", {x = size, y = 0})
	end
	local x = icon and icon.text_x or 0
	if rec.offset_x ~= x then
		rec.offset_x = x
		player:hud_change(rec.banner, "offset", {x = x, y = rec.offset_y})
	end
	if not rec.icon then return end
	local texture = icon and housing.HOME_ICON or ""
	if icon and (rec.icon_x ~= icon.icon_x or rec.icon_y ~= rec.offset_y) then
		rec.icon_x, rec.icon_y = icon.icon_x, rec.offset_y
		player:hud_change(rec.icon, "offset", {x = icon.icon_x, y = rec.offset_y})
	end
	if icon and rec.icon_scale ~= icon.scale then
		rec.icon_scale = icon.scale
		player:hud_change(rec.icon, "scale", {x = icon.scale, y = icon.scale})
	end
	if rec.icon_text ~= texture then
		rec.icon_text = texture
		player:hud_change(rec.icon, "text", texture)
	end
end

-- Name, territory line and their colour; only what changed is sent. "" hides
-- both lines (and the icon).
local function show(player, rec, text, status)
	if text ~= rec.shown_text then
		rec.shown_text = text
		player:hud_change(rec.banner, "text", text)
	end
	if text == "" then place_icon(player, rec, nil) end
	local line = text ~= "" and L.line(status) or ""
	if line ~= rec.shown_line then
		rec.shown_line = line
		player:hud_change(rec.line, "text", line)
	end
	local color = L.color(status, COLOR)
	if text ~= "" and color ~= rec.shown_color then
		rec.shown_color = color
		player:hud_change(rec.banner, "number", color)
		player:hud_change(rec.line, "number", color)
	end
end

local function display(player, rec, text)
	local name = player:get_player_name()
	local window = core.get_player_window_information(name)
	local offset = layout.zone_banner_offset(window)
	if rec.offset_y ~= offset.y then
		rec.offset_y = offset.y
		player:hud_change(rec.banner, "offset", {x = rec.offset_x, y = offset.y})
		player:hud_change(rec.line, "offset", layout.zone_subtitle_offset(window))
	end
	-- The text shown is always this sample's, so rec.home tells its icon.
	place_icon(player, rec, banner_icon(player, rec, text, window))
	show(player, rec, text, rec.state.shown_status)
	busy[name] = true
end

-- Players joining one after another sample in different phases.
local JOIN_PHASE = 0.2
local joined = 0
core.register_on_joinplayer(function(player)
	joined = joined + 1
	local anchor = layout.anchors.zone_banner
	players[player:get_player_name()] = {state = L.new_state(), text = "",
		next_sample = now_seconds() + (joined * JOIN_PHASE) % L.SAMPLE,
		offset_x = 0, offset_y = anchor.offset.y, shown_text = "", shown_line = "",
		shown_color = COLOR,
		banner = player:hud_add(layout.text_element("zone_banner", {number = COLOR,
			text = "", size = {x = layout.ZONE_BANNER_SIZE, y = 0}, style = 1, z_index = 2})),
		line = player:hud_add(layout.text_element("zone_subtitle",
			{number = COLOR, text = "", style = 1, z_index = 2}))}
end)

core.register_on_leaveplayer(function(player)
	local name = player:get_player_name()
	players[name], busy[name] = nil, nil
end)

local elapsed = 0
core.register_globalstep(function(dtime)
	elapsed = elapsed + dtime
	if elapsed < TICK then return end
	elapsed = 0
	local now = now_seconds()
	for _, player in ipairs(core.get_connected_players()) do
		local name = player:get_player_name()
		local rec = players[name]
		-- During character creation the player waits at the waiting point
		-- (or, held during preparation, at its old position): no sample, so
		-- neither the line nor the banner names it; the
		-- first sample after release shows the start town.
		if rec and now >= rec.next_sample and not (grug_core.player_in_creation_stasis and
				grug_core.player_in_creation_stasis(name)) then
			-- A late step does not make up for missed samples.
			local next_sample = rec.next_sample + L.SAMPLE
			rec.next_sample = next_sample > now and next_sample or now + L.SAMPLE
			local text, status, home = sample(player, rec)
			text = L.sample(rec.state, text, now, status, home)
			if text then display(player, rec, text) end
		end
	end
	for name in pairs(busy) do
		local rec = players[name]
		local player = rec and core.get_player_by_name(name)
		if not player then
			busy[name] = nil
		elseif now >= rec.state.busy_until then
			-- A fresh sample decides: the player may have come back already.
			local text, status, home = sample(player, rec)
			local result = L.expire(rec.state, text, now, status, home)
			if result then
				display(player, rec, result)
			else
				show(player, rec, "", nil)
				busy[name] = nil
			end
		end
	end
end)
