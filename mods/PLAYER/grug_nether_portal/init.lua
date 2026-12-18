--
-- Round 90 lane ENTRY: the way into the Nether and out of it
-- (round90-plan.md section 4, nether-concept.md section 2; rules.lua holds
-- the pure part).
--
--   * The rift's portal: an upright gate placed at runtime near Isquarre's
--     spot, once per world and recorded (mod storage `rift_portal`, bound to
--     the overworld map: cleared by the map reset, kept by a Nether reset).
--     The rift's one throttled pass (grug_mobs/rift.lua) asks for it while a
--     player is near, as it writes the crack: an unloaded or ungenerated
--     site waits for a later pass, so a world gets its portal the first time
--     a player comes there. Its motes ride the same pass.
--   * The hall's portal: the same gate in the arrival hall, placed at
--     runtime for the layout's arrival point (grug_mapgen.nether.hall) when
--     a player first needs it (a trip down, a respawn or a join in the
--     band).
--     It keeps no record: its nodes say whether it stands, and a Nether
--     reset deletes them with the band.
--   * The gate (a right-click on the gate, as on a waystone): down for a level
--     60 character who has defeated Isquarre at least once (grug_achievements'
--     count of the kills the boss ledger credited it with) or turned in a
--     faction's quest against him, a hint naming what is missing otherwise
--     (where he is missing, also when he rises, and a second line naming the
--     character's next story quest and its giver: Round 91.1); up for
--     anyone. Never in combat (the hall must not
--     become an escape from a fight, nor the portal up one from below). A
--     mounted player is dismounted first. Each trip goes through grug_home's
--     one travel path: the destination is emerged first, the arrival judged
--     as every arrival is (grug_home.safe_arrival), the player held in place
--     meanwhile; any refusal leaves the player where they were.
--   * A death in the band respawns in the hall (grug_home's respawn path,
--     register_respawn_home), unless no layout is ready or the character is
--     behind a Nether reset (grug_classes/selection.lua moves those home).
--
-- Saved state: `rift_portal` in this mod's storage (map-bound). No player
-- meta of its own (the gate reads grug_achievements' and grug_quests') and
-- nothing bound to the Nether.
--
grug_nether_portal = {}
local P = grug_nether_portal
local modpath = core.get_modpath("grug_nether_portal")
local R = dofile(modpath .. "/rules.lua")
P.rules = R

local storage = core.get_mod_storage()
local RIFT_KEY = "rift_portal"
local SOURCE = "grug_nether_portal"

grug_core.map_reset.clear("grug_nether_portal: the rift's portal", function()
	storage:set_string(RIFT_KEY, "")
end)

local function notice(player, text)
	grug_core.feed(player, "notice", text, "nether_portal")
end

local function severe(summary, details, key)
	grug_core.severe.report(SOURCE, summary, details or "", "nether_portal:" .. key)
end

local function in_band(pos)
	return pos ~= nil and grug_core.nether.place_at(pos) ~= nil
end

-- The layout's read interface, when a layout reached the world.
local function nether()
	local n = rawget(_G, "grug_mapgen") and grug_mapgen.nether
	if n and n.ready and n.hall then return n end
	return nil
end

--
-- The nodes: the gate's frame, its keystone and its pane, in two sets. The
-- pane is the game's own lava tile (vendored default's eight-frame
-- animation) darkened to banked embers and slowed to a churn, opaque, the
-- same at both ends. The frame is the place's stone, cut: at the rift the
-- charred rock of the site, below the Nether's rock scorched. Its one mark is
-- the keystone at the lintel's middle, standing proud of the frame: the
-- rift's void with its ember glint at the rift, crusted with sulphur below.
-- None of them can be dug, blown up or taken; a right-click on any of them
-- travels.
--
local function fixed(def)
	def.is_ground_content = false
	def.diggable = false
	def.buildable_to = false
	def.floodable = false
	def.drop = ""
	def.on_blast = function() end
	-- nether_keep: the Nether's generator leaves a node of this group where it
	-- stands when a neighbouring chunk is generated later (grug_mapgen
	-- nether/raster.lua kept_names); harmless at the rift
	def.groups = {not_in_creative_inventory = 1, nether_keep = 1}
	def.sounds = default.node_sound_stone_defaults()
	def.drawtype = "nodebox"
	def.paramtype = "light"
	def.paramtype2 = "facedir"
	return def
end

local VOID = "grug_mobs_rift_void.png"
-- The hall's frame: the border rock's breccia, the sheet laid over the world
-- as grug_nether rock.lua lays the Nether's rock (one 256 px sheet over 16 x
-- 16 nodes), so the frame reads as cut from the hall's own rock.
local HALL_FRAME = {name = "grug_nether_border_rock_breccia.png", align_style = "world", scale = 16}
local SETS = {
	rift = {suffix = "", frame = "default_stone_block.png^[colorize:#20151a:185",
		key = VOID .. "^[colorize:#e56c32:70"},
	hall = {suffix = "_hall", frame = HALL_FRAME,
		key = VOID .. "^[colorize:#e0b83a:110"},
}
local PANE_TILE = {name = "default_lava_source_animated.png^[colorize:#4a0800:150",
	backface_culling = false,
	animation = {type = "vertical_frames", aspect_w = 16, aspect_h = 16, length = 8.0}}
-- The pane is thin along z; the frame a whole node; the keystone a whole node
-- with a block standing proud of it on both faces.
local PANE = {-0.5, -0.5, -0.12, 0.5, 0.5, 0.12}
local CUBE = {-0.5, -0.5, -0.5, 0.5, 0.5, 0.5}
local KEY = {CUBE, {-0.25, -0.5, -0.62, 0.25, 0.5, 0.62}}

local NODES = {} -- set -> part -> node name
local function on_construct(pos)
	core.get_meta(pos):set_string("infotext", in_band(pos) and
		"Portal to the rift\nRight-click to climb back" or
		"Portal to the Nether\nRight-click to descend")
end
local function on_rightclick(pos, _, clicker)
	if clicker and clicker:is_player() then P.use(clicker, pos) end
end
for _, set in ipairs({"rift", "hall"}) do
	local t = SETS[set]
	NODES[set] = {pane = "grug_nether_portal:pane" .. t.suffix,
		frame = "grug_nether_portal:frame" .. t.suffix,
		key = "grug_nether_portal:keystone" .. t.suffix}
	local title = set == "rift" and "Portal to the Nether" or "Portal to the Rift"
	core.register_node(NODES[set].pane, fixed({
		description = title,
		tiles = {PANE_TILE},
		use_texture_alpha = "opaque",
		sunlight_propagates = true,
		node_box = {type = "fixed", fixed = PANE},
		light_source = 9,
		on_construct = on_construct,
		on_rightclick = on_rightclick,
	}))
	core.register_node(NODES[set].frame, fixed({
		description = title .. " (frame)",
		tiles = {t.frame},
		node_box = {type = "fixed", fixed = CUBE},
		on_construct = on_construct,
		on_rightclick = on_rightclick,
	}))
	core.register_node(NODES[set].key, fixed({
		description = title .. " (keystone)",
		tiles = {t.key},
		node_box = {type = "fixed", fixed = KEY},
		light_source = 5,
		on_construct = on_construct,
		on_rightclick = on_rightclick,
	}))
end
P.NODES = NODES

local function write_gate(placement, set)
	local names = NODES[set]
	local param2 = R.facedir(placement.axis)
	for _, pos in ipairs(placement.fill) do
		core.set_node(pos, {name = names.frame, param2 = param2})
	end
	for _, cell in ipairs(R.cells(placement.base, placement.axis)) do
		core.set_node(cell.pos, {name = names[cell.part], param2 = param2})
	end
end

--
-- Reading the world for rules.lua's judge.
--
local function def_of(node)
	return node and core.registered_nodes[node.name]
end

-- Free to build in: air or a plant; never a liquid, a hurting node or ignore.
local function clear(pos)
	local node = core.get_node_or_nil(pos)
	if not node or node.name == "ignore" then return nil end
	local def = def_of(node)
	return def ~= nil and def.buildable_to == true and
		(def.liquidtype or "none") == "none" and (def.damage_per_second or 0) <= 0
end

-- Ground a gate or a player stands on: a full, solid, harmless node, never a
-- tree or its leaves.
local function stand(pos)
	local node = core.get_node_or_nil(pos)
	if not node or node.name == "ignore" then return nil end
	local def = def_of(node)
	return def ~= nil and def.walkable ~= false and (def.drawtype or "normal") == "normal" and
		(def.liquidtype or "none") == "none" and (def.damage_per_second or 0) <= 0 and
		core.get_item_group(node.name, "leaves") == 0 and core.get_item_group(node.name, "tree") == 0
end

-- The rift's world: a column's ground is the first node down from SCAN above
-- the anchor that is not free; the column must be open there (a cliff above
-- the window has no ground here) and that node must stand.
local function rift_world(anchor)
	local top, bottom = anchor.y + R.SCAN, anchor.y - R.SCAN
	-- each column is read once per search (the candidates share columns)
	local memo = {}
	local function column(x, z)
		local open = clear({x = x, y = top, z = z})
		if open == nil then return nil end
		if not open then return false end
		for y = top - 1, bottom, -1 do
			local pos = {x = x, y = y, z = z}
			local free = clear(pos)
			if free == nil then return nil end
			if not free then
				local ok = stand(pos)
				if ok == nil then return nil end
				return ok and y or false
			end
		end
		return false
	end
	return {
		ground = function(x, z)
			local k = x .. "," .. z
			local h = memo[k]
			if h == nil then
				h = column(x, z)
				if h == nil then return nil end
				memo[k] = h
			end
			return h
		end,
		stand = stand,
		clear = clear,
		-- Never a town, road, landmark or POI, never immutable ground, never a
		-- claim (the terrain-damage guard and the housing claims).
		writable = function(pos)
			if grug_core.world_feature_at(pos) ~= nil then return false end
			if not grug_core.world_alterable(pos) then return false end
			local housing = rawget(_G, "grug_housing")
			if housing and housing.claim_at and housing.claim_at(pos) then return false end
			return true
		end,
	}
end

-- The hall's world: GEN's floor, nothing to search and nothing to guard (the
-- band is the game's alone; only air cells are written). A torch (anyone may
-- place one in the hall) never closes the approach: it is walked through, as
-- grug_home.safe_arrival judges it on the arrival cell.
local function passable(pos)
	local free = clear(pos)
	if free ~= false then return free end
	local node = core.get_node_or_nil(pos)
	return node ~= nil and core.get_item_group(node.name, "torch") > 0
end
local hall_world = {stand = stand, clear = clear, passable = passable}

--
-- The rift's portal.
--
P.rift_world = rift_world -- for probes

-- The record, read once at load (after the map reset's clear above, which
-- runs during this load when a map reset applies) and kept in memory.
local rift = R.decode(storage:get_string(RIFT_KEY))
local function rift_record()
	return rift
end
P.rift_record = rift_record

-- The portal's ground at the rift is guarded (rules.lua M.guarded) through
-- the game's own paths, as a Claim Stone's arrival cube is
-- (grug_housing/protection.lua): digging and placing by anybody but the
-- protection_bypass privilege (core.is_protected; bucketed liquids, torches
-- and saplings included), and every system change: liquids flowing in
-- (water_guard.lua asks the world alteration guards), growing trees and
-- plants, fire, blasts and mobs (the terrain guard, grug_core.world_alterable),
-- natural renewal; falling nodes landing in it drop as items. A player or a
-- mount standing in the cells blocks nothing (an arrival judges nodes only).
local function guarded(pos)
	return rift ~= nil and pos ~= nil and R.guarded(rift, pos)
end
P.guarded = guarded
local previous_is_protected = core.is_protected
function core.is_protected(pos, name)
	if guarded(pos) then
		return name == "" or not core.check_player_privs(name, {protection_bypass = true})
	end
	return previous_is_protected(pos, name)
end
grug_core.register_world_alteration_guard(function(pos) return not guarded(pos) end)
grug_core.register_natural_renewal_guard(function(pos) return not guarded(pos) end)
grug_core.register_protection_reason(function(pos)
	if guarded(pos) then return "nether_portal", "The rift's portal – protected" end
end)
do
	local falling = core.registered_entities and core.registered_entities["__builtin:falling_node"]
	if falling and type(falling.try_place) == "function" then
		local try_place = falling.try_place
		-- builtin falling.lua places into the cell it lands on or the one above
		falling.try_place = function(self, bcp, bcn)
			if guarded(bcp) or guarded({x = bcp.x, y = bcp.y + 1, z = bcp.z}) then
				return false
			end
			return try_place(self, bcp, bcn)
		end
	end
end

-- The search runs once per session after an emerge of the rings; an area that
-- is not loaded yet makes it wait RIFT_RETRY passes; a site with no room is
-- reported once and searched again at the next start.
local RIFT_RETRY = 10
local rift_state = {busy = false, wait = 0, failed = false}

local function rift_search(s)
	local reasons, t0 = {}, core.get_us_time()
	local placement, why = R.choose(R.rift_candidates(s.anchor), rift_world(s.anchor), nil, reasons)
	core.log("action", ("[grug_nether_portal] the rift's portal: search %s in %.0f ms (%s)"):format(
		placement and "found" or why, (core.get_us_time() - t0) / 1000, R.reasons_text(reasons)))
	if not placement then
		if why == "unloaded" then
			rift_state.wait = RIFT_RETRY
		else
			rift_state.failed = true
			severe("no room for the Nether's portal near the rift", ("site %s at %d,%d,%d: " ..
				"none of the %d candidate gates fits (%s)"):format(s.key, s.anchor.x, s.anchor.y,
				s.anchor.z, #R.rift_candidates(s.anchor), R.reasons_text(reasons)), "rift_site")
		end
		return false
	end
	write_gate(placement, "rift")
	storage:set_string(RIFT_KEY, R.encode(placement))
	rift = R.decode(R.encode(placement))
	core.log("action", ("[grug_nether_portal] the rift's portal placed at %d,%d,%d (%s, %d), " ..
		"%d foundation nodes"):format(placement.base.x, placement.base.y, placement.base.z,
		placement.axis, placement.side, #placement.fill))
	return true
end

local function place_rift(s)
	if rift_state.busy or rift_state.failed then return end
	if rift_state.wait > 0 then
		rift_state.wait = rift_state.wait - 1
		return
	end
	rift_state.busy = true
	-- every candidate gate and its approach
	local reach = R.RING_MAX + R.FRONT + 3
	core.emerge_area({x = s.anchor.x - reach, y = s.anchor.y - R.SCAN - 1, z = s.anchor.z - reach},
		{x = s.anchor.x + reach, y = s.anchor.y + R.SCAN + 5, z = s.anchor.z + reach},
		function(_, _, remaining)
			if remaining > 0 then return end
			core.after(0, function()
				rift_state.busy = false
				rift_search(s)
			end)
		end)
end

-- The portal's motes: rising through the pane (the rift's own effect, in a
-- box round the pane's foot), MOTES a second while a player is near: about
-- 15 alive at once.
local MOTES = 6
local function emit(record)
	local b = record.base
	grug_core.particles.play("rift_crack", {caster = {x = b.x - 1.5, y = b.y - 0.4, z = b.z - 1.5},
		size = {3, 3}, n = MOTES})
end

grug_mobs.register_on_rift_near(function(s)
	local record = rift_record()
	if record then return emit(record) end
	place_rift(s)
end)

--
-- The hall's waystone (Round 90, the user's ask): an ordinary stone of the
-- waystone network (grug_home/waypoints.lua), registered below as the row
-- HALL_STONE (any faction, hidden until discovered, no map marker). Its node
-- is the waystone's shape in the Nether's scorched colours; a right-click is
-- the waystone's. Its place: GEN's `hall.waystone`. It is written with the
-- hall's portal and found again by its node.
--
local HALL_STONE = "nether_hall"
local STONE = "grug_nether_portal:waystone"
local SCORCH = "^[colorize:#3a2608:120"
core.register_node(STONE, fixed({
	description = "Waystone",
	tiles = {"grug_mapgen_waystone_top.png" .. SCORCH, "grug_mapgen_waystone_top.png" .. SCORCH,
		"grug_mapgen_waystone.png" .. SCORCH},
	light_source = 4,
	node_box = {type = "fixed", fixed = {{-0.4, -0.5, -0.4, 0.4, -0.3, 0.4},
		{-0.25, -0.3, -0.25, 0.25, 1, 0.25}}},
	on_rightclick = function(pos, _, clicker)
		if clicker and clicker:is_player() then grug_home.use_waystone(clicker, pos) end
	end,
}))
P.STONE = STONE

local function whole(v) return type(v) == "number" and v == math.floor(v) end

-- The stone's cell (the first air row over the hall's floor): GEN's
-- `hall.waystone`, proved per layout. A layout without it is the generator's
-- fault: reported loudly once, and the hall then has no stone.
local spot_reported = false
local function stone_spot(n)
	local w = n.hall.waystone
	if type(w) == "table" and whole(w.x) and whole(w.y) and whole(w.z) then
		return {x = w.x, y = w.y, z = w.z}
	end
	if not spot_reported then
		spot_reported = true
		severe("the Nether's layout names no spot for the hall's waystone",
			"grug_mapgen.nether.hall.waystone is " .. type(w), "no_waystone_spot")
	end
	return nil
end
P.stone_spot = stone_spot

-- Writes the stone when its cell is loaded and free on a standing floor;
-- once per session, like the portal.
local stone_state -- nil until judged, then "done" or "failed"
local function hall_stone_now()
	if stone_state then return stone_state == "done" end
	local n = nether()
	if not n then return false end
	local spot = stone_spot(n)
	if not spot then
		stone_state = "failed"
		return false
	end
	local node = core.get_node_or_nil(spot)
	if not node then return false end
	if node.name == STONE then
		stone_state = "done"
		grug_home.place_waystone(HALL_STONE, spot)
		return true
	end
	local free, floor = clear(spot), stand({x = spot.x, y = spot.y - 1, z = spot.z})
	if free == nil or floor == nil then return false end
	if free and floor then
		core.set_node(spot, {name = STONE})
		stone_state = "done"
		grug_home.place_waystone(HALL_STONE, spot)
		core.log("action", ("[grug_nether_portal] the hall's waystone placed at %d,%d,%d"):format(
			spot.x, spot.y, spot.z))
		return true
	end
	stone_state = "failed"
	severe("no room for the waystone in the Nether's arrival hall", ("cell %d,%d,%d"):format(
		spot.x, spot.y, spot.z), "hall_stone")
	return false
end

--
-- The hall's portal: found by its nodes, written once per layout.
--
local hall_placement -- this session's, once found or written
local hall_failed = false

-- Places it now when its area is loaded; true when it stands.
local hall_portal_now
local function hall_gate_now()
	if hall_placement then return true end
	local n = nether()
	if not n or hall_failed then return false end
	local candidates = R.hall_candidates(n.hall.arrival, n.hall.centre)
	for _, c in ipairs(candidates) do c.y = n.hall.arrival.y end
	-- GEN's reserved spot first, when its layout offers one (`hall.portal`:
	-- the pane's foot cell {x, y, z} on a level floor, its plane's `axis` and
	-- the `side` its front faces; requested from GEN, optional until then)
	local spot = n.hall.portal
	if type(spot) == "table" and whole(spot.x) and whole(spot.y) and whole(spot.z) and
			(spot.axis == "x" or spot.axis == "z") and (spot.side == 1 or spot.side == -1) then
		table.insert(candidates, 1, {x = spot.x, y = spot.y, z = spot.z, axis = spot.axis,
			side = spot.side})
	end
	for _, c in ipairs(candidates) do
		local base = {x = c.x, y = c.y, z = c.z}
		local node = core.get_node_or_nil(base)
		if not node then return false end
		if node.name == NODES.hall.pane then
			hall_placement = {base = base, axis = c.axis, side = c.side, fill = {}}
			return true
		end
	end
	local placement, why
	for _, c in ipairs(candidates) do
		placement, why = R.judge(c, hall_world, {g = c.y - 1})
		if placement or placement == nil then break end
	end
	if not placement then
		if why ~= "unloaded" then
			hall_failed = true
			severe("no room for the portal in the Nether's arrival hall", ("arrival %d,%d,%d: " ..
				"none of the %d candidate gates fits"):format(n.hall.arrival.x, n.hall.arrival.y,
				n.hall.arrival.z, #candidates), "hall_room")
		end
		return false
	end
	write_gate(placement, "hall")
	hall_placement = placement
	core.log("action", ("[grug_nether_portal] the hall's portal placed at %d,%d,%d (%s, %d), " ..
		"Nether record %d"):format(placement.base.x, placement.base.y, placement.base.z,
		placement.axis, placement.side, n.record))
	return true
end
-- The gate and the stone beside it; true when the gate stands.
function hall_portal_now()
	local gate = hall_gate_now()
	if gate then hall_stone_now() end
	return gate
end
P.hall_portal_now = hall_portal_now

-- Places it as soon as its area is in memory (an emerge when not).
local hall_emerging = false
local function ensure_hall_portal()
	if hall_portal_now() or hall_failed or hall_emerging then return end
	local n = nether()
	if not n then return end
	local a = n.hall.arrival
	local r = R.FRONT * 2 + 3
	hall_emerging = true
	core.emerge_area({x = a.x - r, y = a.y - 2, z = a.z - r}, {x = a.x + r, y = a.y + 5, z = a.z + r},
		function(_, _, remaining)
			if remaining > 0 then return end
			core.after(0, function()
				hall_emerging = false
				hall_portal_now()
			end)
		end)
end
P.ensure_hall_portal = ensure_hall_portal

--
-- The trips.
--
local function boss_name()
	local names = rawget(_G, "grug_mobs") and grug_mobs.names
	local ok, name = pcall(function() return names.required("rift_boss") end)
	return ok and name or "Isquarre the Tithe-Eater"
end

-- A feet position standing on the ground under `cell` (the registry's
-- arrival convention, grug_home.safe_arrival).
local function feet(cell)
	return {x = cell.x, y = cell.y - 0.49, z = cell.z}
end

local function arrive_hall()
	local n = nether()
	if not n then return nil, "The way down is sealed." end
	-- nobody goes down where no portal leads back up (its area is loaded now:
	-- the trip's emerge covers it)
	if not hall_portal_now() then return nil, "The way down could not be opened." end
	local arrival = grug_home.safe_arrival(feet(n.hall.arrival))
	if not arrival then
		severe("the Nether's arrival point is not free", ("arrival %d,%d,%d"):format(
			n.hall.arrival.x, n.hall.arrival.y, n.hall.arrival.z), "hall_cell")
		return nil, "The way down could not be opened."
	end
	return arrival
end

local function arrive_rift()
	local record = rift_record()
	if not record then return nil, "The way up is closed." end
	for _, cell in ipairs(R.UP_CELLS) do
		local at = R.front(record.base, record.axis, record.side, cell[1], cell[2])
		for dy = 0, -R.STEP, -1 do
			local arrival = grug_home.safe_arrival(feet({x = at.x, y = at.y + dy, z = at.z}))
			if arrival then return arrival end
		end
	end
	core.log("warning", "[grug_nether_portal] every arrival in front of the rift's portal is blocked")
	return nil, "The way out of the portal at the rift is blocked."
end

-- Whether `player` may take the trip down now; nil, or the refusal's text
-- and, when the gate refused, what is missing (rules.lua gate) and the
-- hint's lines (rules.lua hint; the text is the first).
local no_layout_reported = false -- one report per start
local function refused_down(player)
	-- Isquarre's defeats: grug_achievements' counter (rules.lua DEFEATS), read
	-- through its own rules, never copied
	local defeats = grug_achievements.rules.count(player:get_meta(), R.DEFEATS)
	local ok, missing = R.gate(grug_xp.get_level(player), defeats, function(id)
		return grug_quests.quest_held(player, id)
	end)
	if not ok then
		local lines = R.hint(missing, boss_name())
		return lines[1], missing, lines
	end
	if not nether() then
		if not no_layout_reported then
			no_layout_reported = true
			severe("the Nether has no layout: its portal at the rift stays shut",
				"grug_mapgen.nether.ready is false", "no_layout")
		end
		return "The way down is sealed."
	end
	return nil
end

local function refused_any(player)
	if player:get_hp() <= 0 then return "" end
	if grug_core.in_combat(player) then return "Cannot travel in combat." end
	return nil
end

-- The travel path's stall time (grug_home/travel.lua prepare), and the
-- trip that holds each player.
local STALL = 30
local holding = {}
core.register_on_leaveplayer(function(player) holding[player:get_player_name()] = nil end)

-- One trip through grug_home's travel path, the player held meanwhile:
-- `spec` = {destination (a cell), still(p) -> nil or the refusal ("" for
-- none to show) on the trip's step, arrive() -> arrival or nil and why, way
-- (for the log), told (the line at the start)}. Returns true, or false and
-- the refusal.
local function travel(player, spec)
	local destination = spec.destination
	grug_mounts.dismount(player, nil, true)
	grug_core.hold_movement(player, R.HOLD)
	local name = player:get_player_name()
	local token = {}
	holding[name] = token
	local emerged, judged, why = false, false, nil
	local function release(p)
		if holding[name] == token then holding[name] = nil end
		grug_core.release_movement(p, R.HOLD)
	end
	-- A trip that grug_home.cancel cut off (another of its trips, a home set
	-- meanwhile) calls none of these callbacks: the hold goes once no trip is
	-- prepared any more after the travel path's own stall time.
	core.after(STALL + 1, function()
		local p = core.get_player_by_name(name)
		if p and holding[name] == token and not grug_home.is_pending(p) then release(p) end
	end)
	local started = grug_home.travel(player, {
		pos = {x = destination.x, y = destination.y, z = destination.z},
		unavailable = "The way could not be opened.",
		-- After the emerge, on the server step: the trip still stands while
		-- `spec.still` has no refusal.
		check = function(p)
			emerged = true
			local text = spec.still(p)
			if text then
				release(p)
				if text ~= "" then notice(p, text) end
				return false
			end
			return true
		end,
		arrival = function(p)
			judged = true
			release(p)
			local arrival
			arrival, why = spec.arrive()
			return arrival
		end,
		fallback = function(p)
			release(p)
			if emerged and not judged then
				severe("the portal's destination could not be generated", ("%s, %d,%d,%d"):format(
					spec.way, destination.x, destination.y, destination.z), "prepare")
			elseif not emerged then
				-- a stall (30 s without the emerge's end) is load, not a fault
				core.log("warning", ("[grug_nether_portal] the way %s stalled at %d,%d,%d"):format(
					spec.way, destination.x, destination.y, destination.z))
			end
			notice(p, why or "The way could not be opened. Please try again.")
		end})
	if not started then
		release(player)
		return false, "Travel is already being prepared."
	end
	notice(player, spec.told)
	return true
end

local function trip(player, clicked, down)
	local destination
	if down then
		destination = nether().hall.arrival
	else
		local record = rift_record()
		if not record then
			severe("the Nether's hall portal found no portal at the rift",
				"no rift_portal record", "no_rift")
			return notice(player, "The way up is closed.")
		end
		destination = R.front(record.base, record.axis, record.side)
	end
	local ok, text = travel(player, {destination = destination, way = down and "down" or "up",
		told = down and "The portal draws you down." or "The portal draws you up.",
		-- the trip stands while the player lives, is out of combat, stays at
		-- the portal and (down) still passes the gate
		still = function(p)
			local refusal = refused_any(p) or (down and refused_down(p))
			if refusal then return refusal end
			local at = p:get_pos()
			if not at or vector.distance(at, clicked) > R.NEAR then return "Travel canceled." end
		end,
		arrive = down and arrive_hall or arrive_rift})
	if not ok then notice(player, text) end
end

-- The hall's waystone as a row of the waystone network. A trip to it is the
-- portal's trip (the hall emerged, the player held, the stone's side judged
-- by the waystones' own arrival rule); the gate is not asked again, the
-- discovery is the proof. Refused when the Nether has no layout or the
-- character is behind a Nether reset.
local function stone_refusal(player)
	if not nether() then return "The way to the Nether is sealed." end
	if grug_core.nether_reset.behind(player) then
		return "The Nether was renewed; that waystone cannot be reached now."
	end
end
do
	local n = nether()
	grug_home.register_waystone({id = HALL_STONE, label = grug_core.nether.NAMES.hall,
		-- its position once the stone stands (grug_home.place_waystone,
		-- hall_stone_now): a stone that could not be placed is discovered by nobody
		any = true, hidden = true, no_map = true,
		refuse = stone_refusal,
		travel = function(player, _, still)
			return travel(player, {destination = n.hall.arrival, way = "to the hall's waystone",
				told = "You travel to the " .. grug_core.nether.NAMES.hall .. ".",
				still = function(p)
					local refusal = refused_any(p) or stone_refusal(p)
					if refusal then return refusal end
					if not still(p) then return "Travel canceled." end
				end,
				arrive = function()
					if not nether() then return nil, "The way to the Nether is sealed." end
					if not hall_portal_now() or not hall_stone_now() then
						return nil, "The " .. grug_core.nether.NAMES.hall .. " cannot be reached right now."
					end
					local arrival = grug_home.waystone_arrival(HALL_STONE)
					if not arrival then
						severe("the Nether hall's waystone has no free side", "", "hall_stone_cell")
						return nil, "The " .. grug_core.nether.NAMES.hall .. " cannot be reached right now."
					end
					return arrival
				end})
		end})
end
P.HALL_STONE = HALL_STONE

-- The gate's refusal (Round 91.1): the hint's lines, then, where Isquarre is
-- missing, the character's next story quest (ruling 4; nothing for a
-- character without a faction or holding its finale), each under its own
-- key (a repeated click replaces them) and living R.NOTICE_LIFE: the
-- requirement on top, the story line lowest.
local function gate_notices(player, lines, missing)
	for i, line in ipairs(lines) do
		grug_core.feed(player, "notice", line, R.HINT_KEYS[i], R.NOTICE_LIFE)
	end
	if not missing.boss then return end
	local finale = R.FINALE[grug_factions.get_faction(player) or ""]
	local line = finale and grug_quests.story.player_line(player, finale)
	if line then grug_core.feed(player, "notice", line, R.STORY_KEY, R.NOTICE_LIFE) end
end

-- A right-click on the gate.
function P.use(player, pos)
	if grug_home.is_pending(player) then return end
	local text = refused_any(player)
	if text then
		if text ~= "" then notice(player, text) end
		return
	end
	local down = not in_band(pos)
	if down then
		local missing, lines
		text, missing, lines = refused_down(player)
		if lines then return gate_notices(player, lines, missing) end
		if text then return notice(player, text) end
	end
	trip(player, pos, down)
end

--
-- A death in the band respawns in the hall. grug_home asks on every look at
-- the home: at the death (the player where they fell) and on arrival (the
-- player held at the hall's arrival, in the hall), so both looks agree.
-- RESET's trip home from the waiting point is never caught: that point is
-- above the band, and a character behind the record is RESET's.
--
grug_home.register_respawn_home(function(player)
	local n = nether()
	local pos = player:get_pos()
	local place = pos and grug_core.nether.place_at(pos)
	if hall_failed or
			not R.respawns_in_hall(place, n ~= nil, grug_core.nether_reset.behind(player)) then
		return nil
	end
	local a = n.hall.arrival
	return {id = "nether:hall", pos = vector.new(a.x, a.y, a.z), arrival = vector.new(feet(a))}
end)

-- Whoever lands in the hall (a respawn's first teleport) finds its portal.
grug_home.register_on_teleport(function(player)
	local pos = player:get_pos()
	if pos and grug_core.nether.place_at(pos) == "hall" then ensure_hall_portal() end
end)

-- A reconnect below the border keeps the position the engine stored: the
-- character stood in a generated place, and a block lost to a crash before
-- its save is generated again exactly (the layout depends on the seed and the
-- Nether record alone). A join anywhere in the band finds the hall's portal
-- and stone, so that after a restart the stone has its place (and can be
-- used and discovered) before anyone walks to it: once per session, one
-- emerge of the hall's area from disk. A character behind a Nether reset is
-- RESET's.
core.register_on_joinplayer(function(player)
	local name = player:get_player_name()
	core.after(0, function()
		local p = core.get_player_by_name(name)
		if not p or grug_core.nether_reset.behind(p) then return end
		if in_band(p:get_pos()) then ensure_hall_portal() end
	end)
end)
