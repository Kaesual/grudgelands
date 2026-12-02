-- The Ember Waystones (Round 91 PLACES; the user's rulings Q7 and answers 2 and 3 of
-- 2026-12-01): one on every second floor, each a stone of grug_home's network in a circle of
-- its own (grug_home waypoints_core.lua `circle`): of every faction, hidden until discovered
-- (standing at it or right-clicking it), never a map marker, listed and reached only at the
-- arrival hall's stone (which opens the circle) and at the other Ember Waystones, and from one
-- only those and the hall's stone (the way back), never from outside the Nether, no Claim
-- Stone. Its stone (place_nodes.lua) is the generator's, written at the layout's proved spot
-- like the altar's node, and its row has that place from the start (so a discovered one is a
-- destination after any restart). Without a layout no row is registered, and this record's
-- discoveries stay in the stored list all the same (grug_home.keep_unlisted).
-- Saved state: the discoveries are grug_home's own (player meta "grug_home:waypoints"); an
-- Ember Waystone's id carries the Nether record ("nether_ember_<record>_<n>"), so after a
-- Nether reset no row has an old id: it is never listed and leaves the stored list at the
-- character's next discovery. The stones are band nodes, which the reset deletes.
local P = grug_nether.places

P.EMBER_CIRCLE, P.HALL_STONE = "nether_ember", "nether_hall"
P.EMBER_NODE = "grug_nether:ember_waystone"

local embers = {}    -- {poi, id, spot}
P.embers = embers

local function refusal(player)
	local N = P.layout()
	if not (N and N.ready) then return "The way to the Nether is sealed." end
	if grug_core.nether_reset.behind(player) then
		return "The Nether was renewed; that waystone cannot be reached now."
	end
end

-- the row id of the n-th Ember Waystone of `record`
function P.ember_id(record, n) return ("nether_ember_%d_%d"):format(record, n) end

-- (without a layout: this record's discoveries stay in the stored list)
core.register_on_mods_loaded(function()
	local home = rawget(_G, "grug_home")
	local mapgen = rawget(_G, "grug_mapgen")
	local N = mapgen and mapgen.nether
	if home and home.keep_unlisted and N and not N.ready then
		local prefix = ("nether_ember_%d_"):format(N.record or 0)
		home.keep_unlisted(function(id) return id:sub(1, #prefix) == prefix end)
	end
end)

P.on_layout[#P.on_layout + 1] = function(N, record)
	local home = rawget(_G, "grug_home")
	if not (home and home.register_waystone) then return end
	for _, poi in ipairs(N.placements.pois or {}) do
		if poi.kind == "waystone" and poi.spots.stone then
			local id = P.ember_id(record, #embers + 1)
			local sp = poi.spots.stone
			embers[#embers + 1] = {poi = poi, id = id, spot = {x = sp.x, y = sp.y, z = sp.z}}
			-- (the window's title appends " Waystone": "Floor 4 Ember Waystone")
			home.register_waystone({id = id, label = ("Floor %d Ember"):format(poi.floor),
				pos = {x = sp.x, y = sp.y, z = sp.z}, any = true, hidden = true, no_map = true,
				circle = P.EMBER_CIRCLE, returns = {[P.HALL_STONE] = true}, refuse = refusal})
		end
	end
	if #embers > 0 and home.open_circle then home.open_circle(P.HALL_STONE, P.EMBER_CIRCLE) end
end
