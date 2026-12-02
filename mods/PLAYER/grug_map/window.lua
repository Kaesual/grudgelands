-- The map window (Round 44, the UI rework spec rulings 10, 12 and 14, §3.6;
-- docs/design/world_map.md "Map window"): its own formspec, opened by Z
-- (grug_keys' zoom edge) and by the Map tab, sized to FRACTION of the
-- player's max_formspec_size (core.get_player_window_information) with a
-- fixed fallback; since Round 67 (ruling 18) of the real window, not the
-- capped viewport of grug_core.ui.window_information. Left the map with
-- its overlay and the quest targets of the selected quest (MAP_SHARE of
-- the width), right the quest boxes (quest_box.lua); a header row with the
-- zoom, location and minimap switch, the layer buttons above the map, all
-- below the shared inventory navigation and its close button.
--
-- The overlay (Round 47 lane ML, the work package's rulings 1-10; until
-- then Round 44's fixed set) is plain image[] elements with positional
-- tooltips. The player picks ONE marker layer with the flat buttons above
-- the map (Round 67 ruling 22; layers.lua: quest givers, bosses, services,
-- travel, places, zone names, none; one or two rows, the active one
-- marked). Selecting a quest is its own mode: only its targets
-- (targets.lua, with objective tooltips) and hand-in NPC are shown, no
-- button marked. Choosing a layer deselects the quest. Every marker sits at
-- its anchor (Round 67 rulings 20 and 21: overlaps are allowed), drawn by
-- importance (markers.rank). In every mode the player's gold arrow and the
-- party's cyan arrows (the member's name as tooltip) on top. Every marker has a
-- tooltip; the client shows the first rect under the pointer
-- (guiFormSpecMenu.cpp drawMenu), so they are sent topmost first. The base
-- image carries only the region names (bake.lua). NPC layers show the own
-- faction only, settlement and place layers both (ruling 5).
--
-- Refresh (spec §3.6): event-driven. A click, zoom, quest selection or a
-- quest change sends the window again, at most once per SEND_GAP_US per
-- player; an event inside that gap is owed and goes out when the gap ends
-- (the trailing send). In a party the arrows are checked every PARTY_US and
-- the window is sent only when a member's arrow moved (every 1 s since
-- Round 67, as no dropdown can be closed by it any more; 2 s since Round 47
-- ruling 8; 5 s before). A layer click is an event like a zoom
-- click. The bounded check also refreshes solo windows after a resize or
-- GUI/HUD scale change; otherwise a solo window needs an event. A scrollbar move never sends (the client moves the
-- image and the overlay together; the server keeps the position and echoes
-- it on the next send) and holds every send for QUIET_US.
local modpath = core.get_modpath(core.get_current_modname())
local atlas = grug_map.atlas
local marker_art = grug_map.markers or dofile(modpath .. "/markers.lua")
local targets = dofile(modpath .. "/targets.lua")
local quest_box = dofile(modpath .. "/quest_box.lua")
local layers = dofile(modpath .. "/layers.lua")

local W = {}
grug_map.window = W
W.FORMNAME = "grug_map:window"
-- About 90 % of the largest formspec the client shows unshrunk (Round 67
-- ruling 18; 85 % of the capped viewport before); the fallback for clients
-- that do not report it (before 5.7); a floor under which the layout would
-- not fit (the client shrinks a form larger than its screen itself).
W.FRACTION = 0.9
W.FALLBACK = {x = 20, y = 12}
W.MIN = {x = 16, y = 10}
W.SEND_GAP_US = 1000000
W.PARTY_US = 1000000
-- A scrollbar move holds every send for QUIET_US (the old Map tab's rule):
-- a form rebuilt while the player drags the scrollbar would break the drag.
W.QUIET_US = 500000
local PASS = 0.1

-- The layout (Round 67): one row above the map holds the zoom, the eight
-- layer buttons and, over the quest column, the location line and the
-- minimap switch. Where the buttons there would be narrower than their
-- text (W.button_min) they take a row of their own across the window (two
-- rows of four where even that is too narrow). The 9:8 map is as large as
-- the height allows, at most MAP_SHARE of the width (equal columns before
-- Round 67); the quest column takes the rest, at least COLUMN_MIN (the room
-- its boxes were tested in), so no empty band stands beside a height-bound
-- map. The 9:8 image fits at 1x; zoomed artwork uses the scroll viewport.
local PAD, HEADER_H, GAP, BAR, BAR_GAP = 0.25, 0.6, 0.3, 0.3, 0.05
local MAP_SHARE, COLUMN_MIN = 0.62, 6.5
-- ZOOM_END: where the zoom controls end and the inline buttons begin.
local ZOOM_END, BUTTON_H, BUTTON_GAP, ROW_GAP, BELOW = 2.3, 0.6, 0.05, 0.1, 0.2
-- A layer button's least width in screen pixels at GUI scale 1 and text
-- growth 1: its longest label ("Services", about 61 px in the 16 px
-- client font) with a little room; W.BUTTON_MIN is that at 72 px a unit.
W.BUTTON_TEXT_PX = 68
W.BUTTON_MIN = W.BUTTON_TEXT_PX / 72
-- Ordinary icons share one extent across both views (markers.lua: 21px
-- HUD-scaled at most since Round 67, since Round 66 fitted to the drawn
-- map); the arrows scale alike from markers.ARROW.
-- Area rings keep their geographic extent with a readable minimum.
local RING_MIN = 0.7
-- Arrows sit on a grid of ARROW_STEP units (about a screen pixel); the
-- party check compares these cells, so a move inside one sends nothing.
local ARROW_STEP = 0.02
local RING = "grug_map_ring.png"
-- A quest marker's texture by its value (grug_quests.marker_states,
-- markers.quest_texture): the status, and a story quest's own (Round 57,
-- "story_<status>"); a story quest is never low (Round 88).
local QUEST_TEXTURE = {low = marker_art.quest_texture("low")}
for _, status in ipairs({"active", "ready", "available"}) do
	QUEST_TEXTURE[status] = marker_art.quest_texture(status)
	QUEST_TEXTURE["story_" .. status] = marker_art.quest_texture("story_" .. status)
end
local SCROLL_X, SCROLL_Y = "grug_map_scroll_x", "grug_map_scroll_y"
local SCROLLBAR_DEFAULTS = "scrollbaroptions[min=0;max=1000;smallstep=10;" ..
	"largestep=100;thumbsize=1;arrows=default]"

local function esc(value)
	return core.formspec_escape(tostring(value or ""))
end

-- The window's size {w, h} for a window information table (or nil): the
-- client's own report, never the capped viewport (Round 67 ruling 18).
function W.window_size(info, header_h)
	local max = type(info) == "table" and info.max_formspec_size
	local w, h = W.FALLBACK.x, W.FALLBACK.y
	if type(max) == "table" and type(max.x) == "number" and type(max.y) == "number" and
			max.x > 0 and max.y > 0 then
		w, h = max.x * W.FRACTION, max.y * W.FRACTION
		-- A height raised to the floor makes the client shrink the form to
		-- the screen's height; the width keeps its FRACTION of the screen at
		-- that shrunk scale (a 2400x1080 phone: 20 x 10, not 16.2 x 10).
		if h < W.MIN.y then w = math.max(w, W.FRACTION * W.MIN.y * max.x / max.y) end
	end
	w, h = math.max(W.MIN.x, w), math.max(W.MIN.y, h)
	return math.floor(w * 100) / 100, math.floor((h - (header_h or 0)) * 100) / 100
end

-- A layer button's least width in units for a window information table
-- (or nil: the 1080p desktop) and a form of form_w x form_h units drawn
-- with text growth `growth`: the client font grows with the GUI scaling
-- (and display density) and the growth, the unit with the form's pixels.
function W.button_min(info, form_w, form_h, growth)
	if type(info) ~= "table" or type(info.size) ~= "table" then return W.BUTTON_MIN end
	local _, per_unit = marker_art.metrics(info, form_w, form_h)
	local scaling = type(info.real_gui_scaling) == "number" and info.real_gui_scaling > 0 and
		info.real_gui_scaling or 1
	return W.BUTTON_TEXT_PX * scaling * (growth or 1) / per_unit
end

-- Geometry inside the body, excluding the shared inventory header, for
-- buttons at least `button_min` units wide (nil: W.BUTTON_MIN). `buttons`
-- is {rows, per_row, x, y, w, h, gap, row_gap, inline}; `location` the
-- location line's {x, w}.
function W.layout(w, h, button_min)
	button_min = button_min or W.BUTTON_MIN
	local count = #layers.LIST
	local width = w - 2 * PAD - GAP
	local cap = math.min(width * MAP_SHARE, width - COLUMN_MIN) - BAR - BAR_GAP
	local function map_at(map_y)
		local viewport_h = h - map_y - PAD - BAR - BAR_GAP
		return math.min(cap, viewport_h * 9 / 8), viewport_h
	end
	local map_y = PAD + HEADER_H + BELOW
	local map_w, viewport_h = map_at(map_y)
	local inline_w = PAD + map_w + BAR + BAR_GAP - ZOOM_END
	local buttons
	if (inline_w - (count - 1) * BUTTON_GAP) / count >= button_min then
		buttons = {rows = 1, per_row = count, x = ZOOM_END, y = PAD, inline = true,
			w = (inline_w - (count - 1) * BUTTON_GAP) / count}
	else
		local row_w = w - 2 * PAD
		local rows, per_row = 1, count
		if (row_w - (count - 1) * BUTTON_GAP) / count < button_min then
			rows, per_row = 2, math.ceil(count / 2)
		end
		local y = PAD + HEADER_H + ROW_GAP
		map_y = y + rows * BUTTON_H + (rows - 1) * ROW_GAP + 0.15
		map_w, viewport_h = map_at(map_y)
		buttons = {rows = rows, per_row = per_row, x = PAD, y = y, inline = false,
			w = (row_w - (per_row - 1) * BUTTON_GAP) / per_row}
	end
	buttons.h, buttons.gap, buttons.row_gap = BUTTON_H, BUTTON_GAP, ROW_GAP
	local column_x = PAD + map_w + BAR + BAR_GAP + GAP
	local location_x = buttons.inline and column_x or ZOOM_END
	return {w = w, h = h, map_x = PAD, map_y = map_y,
		map_w = map_w, map_h = map_w * 8 / 9,
		viewport_w = map_w, viewport_h = viewport_h,
		column = {x = column_x, y = map_y, w = w - PAD - column_x, h = h - PAD - map_y},
		buttons = buttons,
		location = {x = location_x, w = w - PAD - 3.55 - location_x}}
end

-- The layout of the window for a window information table (or nil) below
-- a navigation header of `header_h` units, with text growth `growth`.
function W.layout_for(info, header_h, growth)
	local w, h = W.window_size(info, header_h)
	return W.layout(w, h, W.button_min(info, w, h + header_h, growth))
end

-- The map's drawn pixel width on the reference desktop (1920x1080, HUD and
-- GUI scale 1: layers.REFERENCE) below a navigation header of `header_h`
-- units: the extent at which markers have their full M.SIZE (Round 66
-- ruling 5). The header's height is the only input, so a 1080p desktop is
-- unchanged with either header.
local reference_px, reference_count = {}, 0
function W.reference_map_px(header_h)
	header_h = header_h or grug_inventory.UI.header_h
	local known = reference_px[header_h]
	if known then return known end
	-- a header has one or two heights; the bound only guards the table
	if reference_count >= 8 then reference_px, reference_count = {}, 0 end
	reference_count = reference_count + 1
	local info = layers.REFERENCE
	local w, h = W.window_size(info, header_h)
	local _, per_unit = marker_art.metrics(info, w, h + header_h)
	known = W.layout_for(info, header_h).map_w * per_unit
	reference_px[header_h] = known
	return known
end

--
-- The quest target index (targets.lua), built once every region map is
-- ready (grug_mobs builds them in its own mods-loaded hook, which runs
-- first: grug_map depends on grug_mobs).
--
local index, index_stats = {roles = {}, areas = {}, leaders = {}, entries = 0}, nil
local CELL = 32
core.register_on_mods_loaded(function()
	local SR = grug_mobs.spawn_regions
	CELL = SR.core and SR.core.CELL or CELL
	local started = core.get_us_time()
	index = targets.build({
		zone_ids = SR.zone_ids,
		map = function(zone) return SR.zone_has_recipe(zone) and SR.map(zone) or nil end,
		leader_roles = SR.leader_roles,
		leader_pos = SR.leader_pos,
	})
	index_stats = targets.size(index)
	index_stats.ms = (core.get_us_time() - started) / 1000
	core.log("action", ("[grug_map] quest target index: %d roles, %d regions, %d areas, " ..
		"%d leaders in %.1f ms"):format(index_stats.roles, index_stats.entries,
		index_stats.areas, index_stats.leaders, index_stats.ms))
end)
grug_map.quest_targets = {
	stats = function() return index_stats or targets.size(index) end,
	index = function() return index end,
}

--
-- The window's content
--

-- The location line's text and whether it is a home's name (Round 86).
local function current_zone(player)
	if not grug_core.zone_authority_installed() then return "World map loading", false end
	local text, home = "", false
	if grug_map.location then
		local _
		text, _, home = grug_map.location.text_of(player)
	end
	if text ~= "" then return text, home == true end
	local zone = grug_zones.at(player:get_pos())
	return zone and zone.display_name or "Open sea", false
end

-- The location line: "Current: <text>" in the muted prose; a home's name
-- (Round 86) with the house icon before it, which a hypertext draws inside
-- the line (the icon's side in screen pixels: an em of the line's font at
-- the text growth and the GUI scaling, sitting on the baseline).
local function location_line(player, layout, grown, info)
	local text, home = current_zone(player)
	local x, w = layout.location.x, layout.location.w
	if not home then
		return grug_core.ui.prose(x, PAD, w, 0.65, "Current: " .. text, true, grown, grown)
	end
	local size = math.floor(16 * (grown or 1) + 0.5)
	local gui = info and tonumber(info.real_gui_scaling) or 1
	local icon = math.floor(size * gui + 0.5)
	return ("hypertext[%.3f,%.3f;%.3f,%.3f;;%s]"):format(x, PAD, w, 0.65,
		core.formspec_escape(("<global color=%s size=%d>Current: " ..
			"<img name=%s width=%d height=%d> %s"):format(grug_core.ui.colors.muted, size,
			grug_housing.HOME_ICON, icon, icon, (core.hypertext_escape(text)))))
end

-- An arrow's place on the zoomed map as whole ARROW_STEPs; beyond the map (an
-- Expedition) at its edge.
local function arrow_cell(view, position, layout, zoom)
	local sx, sy = atlas.world_to_screen(view, atlas.on_map(view, position), 0, 0,
		layout.map_w * zoom, layout.map_h * zoom)
	if not sx then return nil end
	return math.floor(sx / ARROW_STEP + 0.5), math.floor(sy / ARROW_STEP + 0.5)
end

-- Marker textures by kind where the provider gives none.
local KIND_TEXTURE = {home = "grug_map_home.png", innkeeper = "grug_map_innkeeper.png"}

-- The session's layer (layers.lua), the default for a new or unknown one.
function W.layer_of(session)
	local layer = layers.BY_ID[session.layer or ""]
	if not layer then
		session.layer = layers.DEFAULT
		layer = layers.BY_ID[layers.DEFAULT]
	end
	return layer
end

-- The markers of a layer from its providers (each NPC of the own faction
-- only, providers.lua; settlements and places of both, layers.lua), in draw
-- order (bottom to top): the former baked kinds first in the baked layer's
-- order, then the rest by importance (markers.rank, Round 67: quest givers
-- by their state, the story marker over the plain one), ties in
-- atlas.collect_markers' order. Zones and None have none.
function W.layer_markers(player, layer)
	if not layer.providers then return {} end
	local rows = atlas.collect_markers(player, layer.providers)
	local keyed = {}
	for index, marker in ipairs(rows) do
		keyed[index] = {marker = marker, index = index,
			rank = (layers.ORDER[marker.kind] or 100) + marker_art.rank(marker)}
	end
	table.sort(keyed, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		return a.index < b.index
	end)
	local result = {}
	for index, row in ipairs(keyed) do result[index] = row.marker end
	return result
end

-- The hand-in NPC of the selected quest (quest mode, ruling 2 and §3; the
-- turn-in of the variant the player took, Round 57): {id, title, position,
-- status} with status "ready" or "active" ("story_ready", "story_active"
-- for a story quest), or nil (an NPC of the other faction stays unmarked,
-- ruling 13 of Round 31).
function W.handin_mark(player, quest)
	local npc = quest and grug_map.quest_npc(quest.npc)
	if not npc or not grug_map.marker_visible(npc, grug_factions.get_faction(player) or "") then
		return nil
	end
	return {id = npc.id, title = npc.title, position = npc.position,
		status = (quest.story and "story_" or "") .. (quest.ready and "ready" or "active")}
end

-- Settlement key -> anchor (a garrison camp's place), built on first need.
local anchors
local function anchor_of(key)
	if not anchors then
		anchors = {}
		for _, row in ipairs(grug_core.settlement_socket_settlements()) do anchors[row.key] = row.anchor end
	end
	return anchors[key]
end
-- Roles outside the region maps that have a place of their own: the rift
-- boss at his clash site (grug_mobs rift.lua).
local ROLE_PLACES = {
	rift_boss = function()
		local rules = grug_mobs.rift_rules
		return rules and grug_mobs.spawn_regions.place(rules.SITE) or nil
	end,
}
local lookup = {
	npc = function(id)
		local npc = grug_map.quest_npc(id)
		return npc and npc.position or nil
	end,
	place = function(ref) return grug_quests.use_place_xz(ref) end,
	area = function(ref) return anchor_of(ref:match("/(.+)$") or ref) end,
	role = function(role) return ROLE_PLACES[role] and ROLE_PLACES[role]() or nil end,
}
W.target_lookup = lookup

-- The selected quest's targets for the player (targets.lua), or nil.
function W.quest_targets(player, quest)
	if not quest then return nil end
	local def = grug_quests.registered_quests[quest.id]
	if not def then return nil end
	-- The targets of the variant the player took (Round 57): its own zone's.
	local variant = grug_quests.variant_of and grug_quests.variant_of(def, {variant = quest.variant})
	if variant then def = {objectives = variant.objectives, zone = variant.zone or def.zone} end
	return targets.targets(index, def, quest.objectives, player:get_pos(), lookup)
end

local function image(list, sx, sy, size, texture, px)
 local extent = math.max(1,math.floor(size*px+0.5))
 local units = extent/px
 local safe = (extent+0.125)/px
 list[#list+1] = ("image[%.6f,%.6f;%.6f,%.6f;%s]"):format(
  sx-units/2,sy-units/2,safe,safe,esc(texture))
end
local function tip(list, sx, sy, size, text)
	if text and text ~= "" then
		list[#list + 1] = ("tooltip[%.3f,%.3f;%.3f,%.3f;%s]"):format(sx - size / 2,
			sy - size / 2, size, size, esc(text))
	end
end

-- Visible source-pixel rectangles prevent transparent corners from claiming
-- a neighboring icon's tooltip. The existing reverse order gives top art
-- ownership wherever actual silhouettes still overlap.
local function icon_tip(list, sx, sy, size, texture, text, px)
 if not text or text == "" then return end
 local pixels=math.max(1,math.floor(size*px+0.5))
 local units=pixels/px
 local rects = marker_art.tip_rectangles(texture,pixels)
 if not rects then return tip(list,sx,sy,size,text) end
 for _, rect in ipairs(rects) do
  list[#list+1] = ("tooltip[%.6f,%.6f;%.6f,%.6f;%s]"):format(
   sx-units/2+rect.x/px, sy-units/2+rect.y/px,
   (rect.w-1+0.125)/px, (rect.h-1+0.125)/px, esc(text))
 end
end

-- The tooltip of quest targets marking `objectives` (indices into the
-- quest's objective rows): one objective line each.
local function objective_lines(quest, objectives)
	local lines = {}
	for _, k in ipairs(objectives or {}) do
		local row = quest.objectives[k]
		if row then lines[#lines + 1] = quest_box.objective_label(row) end
	end
	return table.concat(lines, "\n")
end

-- The overlay inside the map's scroll containers, bottom to top: in quest
-- mode the target rings, the hand-in NPC's question mark and the
-- crosshairs, else the layer's markers or zone labels; then the party's
-- arrows and the player's. Every tooltip after the images, topmost first.
local function overlay(fs, player, session, layout, quest, info, growth)
	local zoom = session.zoom or 1
 local pixels, per_unit = marker_art.metrics(info,layout.w,layout.form_h)
	-- Round 66 ruling 5: sized by the map's drawn pixels (zoom 1) where the
	-- client reported its window; without a report today's HUD size.
	if type(info) == "table" and info.size then
		pixels = marker_art.fit(pixels, layout.map_w * per_unit, W.reference_map_px(layout.header_h))
	end
 local ICON, CROSSHAIR = pixels/per_unit, pixels/per_unit
	local ARROW = marker_art.arrow(pixels) / per_unit
	local view = atlas.view()
	local mw, mh = layout.map_w * zoom, layout.map_h * zoom
	local function at(position)
		return atlas.world_to_screen(view, position, 0, 0, mw, mh)
	end
	-- Draw lists bottom to top, each with its tooltips.
	local under, icons, marks, crosses, arrows = {}, {}, {}, {}, {}
	local tips = {[under] = {}, [icons] = {}, [marks] = {}, [crosses] = {}, [arrows] = {}}
	session.target_count, session.marker_count = 0, 0
	if quest then
		local found = W.quest_targets(player, quest)
		if found then
			local units = mw / (view.max_x - view.min_x)
			for _, ring in ipairs(found.rings) do
				local sx, sy = at(ring)
				if sx then
					local size = math.max(RING_MIN, 2 * targets.ring_radius(ring.size, CELL) * units)
					image(under, sx, sy, size, RING, per_unit)
					tip(tips[under], sx, sy, size, objective_lines(quest, ring.objectives))
					session.target_count = session.target_count + 1
				end
			end
			for _, spot in ipairs(found.crosshairs) do
				local sx, sy = at(spot)
				if sx then
					image(crosses, sx, sy, CROSSHAIR, "grug_map_crosshair.png", per_unit)
					icon_tip(tips[crosses], sx, sy, CROSSHAIR, "grug_map_crosshair.png", objective_lines(quest, spot.objectives), per_unit)
					session.target_count = session.target_count + 1
				end
			end
		end
		local mark = W.handin_mark(player, quest)
		local sx, sy
		if mark then sx, sy = at(mark.position) end
		if sx then
			image(marks, sx, sy, ICON, QUEST_TEXTURE[mark.status], per_unit)
			icon_tip(tips[marks], sx, sy, ICON, QUEST_TEXTURE[mark.status], mark.title, per_unit)
		end
	else
		local layer = W.layer_of(session)
		if layer.zones then
			local metrics = layers.zone_labels.metrics(info, session.zoom, growth)
			for _, zone in ipairs(layers.zones) do
				local sx, sy = at(zone)
				if sx then
					layers.zone_labels.elements(under, sx, sy, zone.name, zone.band, metrics, esc,
						mw, mh)
					session.marker_count = session.marker_count + 1
				end
			end
		end
		for _, marker in ipairs(W.layer_markers(player, layer)) do
			local sx, sy = at(marker.position)
			local texture = marker.kind == "quest" and QUEST_TEXTURE[marker.status] or
				KIND_TEXTURE[marker.kind] or marker.texture
			if sx and texture then
				local size = ICON
				image(icons, sx, sy, size, texture, per_unit)
				icon_tip(tips[icons], sx, sy, size, texture, marker.kind == "quest" and marker.label or marker.detail, per_unit)
				session.marker_count = session.marker_count + 1
			end
		end
	end
	-- The arrows of every mode (ruling 3): the party's with the member's
	-- name, the player's on top, without a tooltip (§8 default).
	for _, marker in ipairs(atlas.collect_markers(player, layers.ARROWS)) do
		local cx, cy = arrow_cell(view, marker.position, layout, zoom)
		if cx then
			local tint = marker.kind == "player" and "gold" or "cyan"
			image(arrows, cx * ARROW_STEP, cy * ARROW_STEP, ARROW,
				("grug_map_heading_%s_%02d.png"):format(tint, atlas.heading_frame(marker.heading)), per_unit)
			if marker.kind == "party" then
				icon_tip(tips[arrows], cx * ARROW_STEP, cy * ARROW_STEP, ARROW,
      ("grug_map_heading_cyan_%02d.png"):format(atlas.heading_frame(marker.heading)), marker.label, per_unit)
			end
		end
	end
	local order = {under, icons, marks, crosses, arrows}
	for _, list in ipairs(order) do
		for _, element in ipairs(list) do fs[#fs + 1] = element end
	end
	local count = 0
	for k = #order, 1, -1 do
		local list = tips[order[k]]
		for i = #list, 1, -1 do
			fs[#fs + 1] = list[i]
			count = count + 1
		end
	end
	session.tooltip_count = count
end

-- The layer buttons above the map (Round 67 ruling 22; a dropdown in the
-- toolbar since 0.63.0, Round 47's row under the map before): one or two
-- rows as wide as the map's viewport, flat (the toolkit's navigation
-- style), the active layer marked by its accent edge, none in quest mode;
-- each button's tooltip its long name. `growth` (nil: 1) is the window's
-- text growth.
local function layer_buttons(fs, layout, session, quest_mode, growth)
	local b = layout.buttons
	local active = not quest_mode and W.layer_of(session).id or nil
	-- The unmarked buttons share one set of styles (style[] takes several
	-- selectors, each with its state): the form goes out on every party
	-- check, and eight separate sets would add about 3 KB to each send.
	local others = {}
	for _, layer in ipairs(layers.LIST) do
		if layer.id ~= active then others[#others + 1] = "grug_map_layer_" .. layer.id end
	end
	fs[#fs + 1] = (grug_core.ui.navigation_style("@", false, 0, 0, 0, 0, false, growth):gsub(
		"%[@(:?%a*);", function(state)
			local selectors = {}
			for i, name in ipairs(others) do selectors[i] = name .. state end
			return "[" .. table.concat(selectors, ",") .. ";"
		end))
	for index, layer in ipairs(layers.LIST) do
		local row, col = math.floor((index - 1) / b.per_row), (index - 1) % b.per_row
		local x, y = b.x + col * (b.w + b.gap), b.y + row * (b.h + b.row_gap)
		local name = "grug_map_layer_" .. layer.id
		if layer.id == active then
			fs[#fs + 1] = grug_core.ui.navigation_style(name, true, x, y, b.w, b.h, false, growth)
		end
		fs[#fs + 1] = ("button[%.3f,%.3f;%.3f,%.2f;%s;%s]"):format(x, y, b.w, b.h, name,
			esc(layer.label))
		fs[#fs + 1] = ("tooltip[%s;%s]"):format(name, esc(layer.title))
	end
end

-- A new session's state: zoom 1, the map's origin, the soft lock on the
-- player (atlas.zoom_view), no quest selection, the default layer.
function W.new_state()
	return {zoom = 1, scroll_x = 0, scroll_y = 0, follow = true, layer = layers.DEFAULT}
end

-- The map area in the Nether (Round 90, plan section 3.2: its map is
-- empty): a dark box with one line in place of the map, its scrollbars and
-- the layer buttons; no marker and no arrow. The quest column stays.
W.NETHER_TEXT = "No map here: the Nether is uncharted."
local function nether_state(fs, layout, session, grown)
	session.target_count, session.marker_count, session.tooltip_count = 0, 0, 0
	local x, y, w, h = layout.map_x, layout.map_y, layout.viewport_w, layout.viewport_h
	fs[#fs + 1] = ("box[%.3f,%.3f;%.3f,%.3f;#0d0806ff]"):format(x, y, w, h)
	-- A hypertext, not prose: a read-only textarea would take the focus, and
	-- the inventory key would no longer close the window.
	fs[#fs + 1] = ("hypertext[%.3f,%.3f;%.3f,%.3f;;%s]"):format(x, y, w, h,
		core.formspec_escape(("<global halign=center valign=middle color=%s size=%d>%s"):format(
			grug_core.ui.colors.muted, math.floor(16 * (grown or 1) + 0.5),
			core.hypertext_escape(W.NETHER_TEXT))))
end

-- The world map with its overlay, scrollbars and layer buttons.
local function world_map(fs, player, session, layout, quest, info, grown)
	local zoom = session.zoom or 1
	local mw, mh = layout.map_w * zoom, layout.map_h * zoom
	local add = {
		("scroll_container[%.3f,%.3f;%.3f,%.3f;%s;horizontal;%.5f]"):format(layout.map_x,
			layout.map_y, layout.viewport_w, layout.viewport_h, SCROLL_X,
			atlas.scroll_factor(layout.map_w, layout.viewport_w, zoom)),
		-- The inner clipper spans the full scaled width so horizontal scrolling
		-- cannot expose an empty strip after leaving the first viewport.
		("scroll_container[0,0;%.3f,%.3f;%s;vertical;%.5f]"):format(math.max(mw, layout.viewport_w), layout.viewport_h,
			SCROLL_Y, atlas.scroll_factor(layout.map_h, layout.viewport_h, zoom)),
		("container[%.3f,%.3f]"):format(math.max(0, (layout.viewport_w - mw) / 2),
			math.max(0, (layout.viewport_h - mh) / 2)),
		("image[0,0;%.3f,%.3f;%s]"):format(mw, mh, esc(atlas.view().texture)),
	}
	for _, element in ipairs(add) do fs[#fs + 1] = element end
	overlay(fs, player, session, layout, quest, info, grown)
	fs[#fs + 1] = "container_end[]scroll_container_end[]scroll_container_end[]"
	-- Scrollbar values are transport state: echoed from the last event.
	local limit = atlas.scroll_limit(zoom)
	local function bar_options(viewport, image_extent)
		local fraction = math.min(1, viewport / image_extent)
		return ("scrollbaroptions[min=0;max=%d;smallstep=40;largestep=900;thumbsize=%d;arrows=hide]"):
			format(limit, math.max(1, math.floor((limit + 1) * fraction)))
	end
	fs[#fs + 1] = bar_options(layout.viewport_w, mw)
	fs[#fs + 1] = ("scrollbar[%.3f,%.3f;%.3f,%.2f;horizontal;%s;%d]"):format(layout.map_x,
		layout.map_y + layout.viewport_h + BAR_GAP, layout.viewport_w, BAR, SCROLL_X, session.scroll_x or 0)
	fs[#fs + 1] = bar_options(layout.viewport_h, mh)
	fs[#fs + 1] = ("scrollbar[%.3f,%.3f;%.2f,%.3f;vertical;%s;%d]"):format(
		layout.map_x + layout.viewport_w + BAR_GAP, layout.map_y, BAR, layout.viewport_h, SCROLL_Y,
		session.scroll_y or 0)
	fs[#fs + 1] = SCROLLBAR_DEFAULTS
	layer_buttons(fs, layout, session, quest ~= nil, grown)
end

-- The whole window for `player` in state `session`, `info` the window
-- information (or nil).
function W.formspec(player, session, info)
	local width = W.window_size(info)
    local navigation_layout = grug_inventory.navigation_layout(player, session, width, info)
    local nav, header_h = grug_inventory.navigation(player, session, "grug_map:atlas", width, navigation_layout)
    local w, h = W.window_size(info, header_h)
	-- Round 66 ruling 4: on a grown viewport ceiling the body text (the
	-- "Current:" line, the zone labels, the quest rows and texts) grows as
	-- this form does, like the shared header; exactly 1 on screens up to
	-- 1620 px high, whose bytes stay as they were. From the raw report.
	local growth = grug_core.ui.text_growth and
		grug_core.ui.text_growth(player, w, h + header_h, info) or 1
	local grown = growth ~= 1 and growth or nil
	local layout = W.layout(w, h, W.button_min(info, w, h + header_h, growth))
	layout.form_h, layout.header_h = h + header_h, header_h
	session.layout = layout
	local zoom = session.zoom or 1
	local journal = grug_quests.journal(player)
	local quest = quest_box.selected(journal, session)
	local cy = PAD + HEADER_H / 2
	local right = w - PAD
	local nether = atlas.in_nether(player:get_pos())
	local minimap = grug_map.minimap.available() and
		("checkbox[%.2f,%.2f;grug_map_minimap;Show minimap;%s]"):format(right - 3.4, cy,
			tostring(grug_map.minimap.enabled(player))) or
		("label[%.2f,%.2f;No minimap available]"):format(right - 3.4, cy)
	local fs = {
		-- max_formspec_size assumes no padding (lua_api.md); the default 0.05
		-- would shrink the form to about 76 % of the screen.
		-- Round 67 ruling 18: no viewport cap, so no padding stands in for one.
		("formspec_version[6]size[%.2f,%.2f]padding[0,0]"):format(w, h + header_h),
		nav,
		("container[0,%.3f]"):format(header_h),
		-- The inventory key closes a form unless the focused element eats it
		-- (guiFormSpecMenu.cpp OnEvent; edit boxes, read-only ones included,
		-- and textlists do). Without this the engine focuses the quest text
		-- (its first edit box, setInitialFocus) and "i" does nothing. Forced
		-- on every send: a resend never leaves the focus in the quest list.
		-- A focused scrollbar keeps only the arrow keys (they scroll the map).
		-- In the Nether (Round 90) no scrollbar is drawn: the zoom-out button
		-- takes the focus (a button eats no key). set_focus only names the
		-- element, which takes the focus when it is created after it
		-- (guiFormSpecMenu.h setFocus), so it stands before both.
		("set_focus[%s;true]"):format(nether and "grug_map_zoom_out" or SCROLL_X),
		-- The zoom on the left of the one row above the map (Round 67; the
		-- "Map" label before it went: the tab names the window).
		("button[%.2f,%.2f;0.6,0.6;grug_map_zoom_out;-]"):format(PAD, PAD),
		("label[%.2f,%.2f;%dx]"):format(PAD + 0.72, cy, zoom),
		("button[%.2f,%.2f;0.6,0.6;grug_map_zoom_in;+]"):format(PAD + 1.25, PAD),
		location_line(player, layout, grown, info),
		minimap,
	}
	if nether then
		nether_state(fs, layout, session, grown)
	else
		world_map(fs, player, session, layout, quest, info, grown)
	end
	fs[#fs + 1] = quest_box.content(session, journal, layout.column, grown,
		grug_xp.get_level(player))
	fs[#fs + 1] = "container_end[]"
	return table.concat(fs)
end


--
-- Sessions, sends and the refresh rule
--

-- player name -> session: the window state (zoom, scroll, follow (the soft
-- lock, atlas.zoom_view), quest selection, the chosen layer), kept between
-- opens until the player leaves (the layer survives an opening, Round 47
-- §8 default: session only); open (see is_open), sent (the last send's
-- core.get_us_time), shown_zoom (its zoom), pending (a send is owed),
-- quiet_until (no send before this, after a scrollbar move), party_sig
-- (the arrows at the last send), party_checked, sends (a counter for
-- probes).
local sessions = {}
W.sessions = sessions

-- The window is open from a send or any other event of it until its quit
-- or until any other form is shown: another form, the death screen, the
-- inventory (a navigation tab) or a close of every form replace it
-- silently, and a refresh must never pop it back over them (or over the
-- game once that form is closed). Every form the server shows passes the
-- wrapper below, which closes the session. A send that crosses a close
-- shows the window again while its quit arrives after it; the next event
-- of the window then proves it is shown and marks it open again.
-- default/node_formspec.lua's shown_form is the backstop: a form other
-- than the window there always means closed.
function W.is_open(name)
	local session = sessions[name]
	if not session or not session.open then return false end
	local shown = default.node_formspec.shown_form(name)
	if shown ~= nil and shown ~= W.FORMNAME then
		session.open = false
		return false
	end
	return true
end

-- Any other form shown (or every form closed) ends the window's session.
local show_formspec = core.show_formspec
function core.show_formspec(playername, formname, formspec)
	local session = sessions[playername]
	if session and formname ~= W.FORMNAME and (formspec ~= "" or formname == "") then
		session.open = false
	end
	return show_formspec(playername, formname, formspec)
end

-- The party's arrow cells ("" outside a party, and in the Nether, whose
-- window draws no arrow): the party check sends only when this differs from
-- the last send's. A member across the Nether's border has no arrow
-- (atlas.same_side, as the party provider).
function W.party_signature(player, session)
	if not grug_parties.in_party(player) then return "" end
	local own = player:get_pos()
	if atlas.in_nether(own) then return "" end
	local group = grug_parties.view(player)
	local layout, zoom, view = session.layout, session.zoom or 1, atlas.view()
	local parts = {}
	for _, member in ipairs(group and group.members or {}) do
		local other = member.online and core.get_player_by_name(member.name)
		if other and layout and atlas.same_side(own, other:get_pos()) then
			local x, y = arrow_cell(view, other:get_pos(), layout, zoom)
			parts[#parts + 1] = member.name .. "@" .. tostring(x) .. "," .. tostring(y)
		end
	end
	return table.concat(parts, "|")
end

-- Whether a send may go out now; otherwise it is owed (pending) and the
-- pass sends it once SEND_GAP_US has passed since the last one.
function W.may_send(session, now)
	if now >= (session.quiet_until or 0) and
			(not session.sent or now - session.sent >= W.SEND_GAP_US) then
		return true
	end
	session.pending = true
	return false
end

local function window_signature(info)
 if not info then return "" end
 local size,max=info.size or {},info.max_formspec_size or {}
 return table.concat({size.x or 0,size.y or 0,max.x or 0,max.y or 0,
  info.real_hud_scaling or 1,info.real_gui_scaling or 1},"|")
end

local function send(player, session, now)
	local name = player:get_player_name()
	local info = core.get_player_window_information(name)
 local form = W.formspec(player, session, info)
 session.window_sig = window_signature(info)
	session.sent, session.pending, session.open = now, false, true
	session.shown_zoom = session.zoom or 1
	session.party_sig = W.party_signature(player, session)
	session.sends = (session.sends or 0) + 1
	session.bytes = #form
	core.show_formspec(name, W.FORMNAME, form)
end

-- Something the open window shows changed: send it (now or owed).
function W.request(player)
	local name = player:get_player_name()
	local session = sessions[name]
	if not session or not W.is_open(name) then return end
	if session.busy then
		session.dirty = true
		return
	end
	local now = core.get_us_time()
	if W.may_send(session, now) then send(player, session, now) end
end

-- The pass (every PASS seconds) serves the open windows that are due: an
-- owed send once SEND_GAP_US has passed since the last, else in a party the
-- arrows' check every PARTY_US after the last check or send. Longest
-- waiting first, at most CHECKS_PER_PASS party checks and BUILDS_PER_PASS
-- sends per pass (AGENTS.md: no pass handles every player in one step), so
-- many windows opened together drift apart; a send the budget defers stays
-- owed and is first in the next pass.
W.CHECKS_PER_PASS, W.BUILDS_PER_PASS = 8, 2
local function due_at(session)
	local at = session.pending and session.sent + W.SEND_GAP_US or
		math.max(session.party_checked or 0, session.sent) + W.PARTY_US
	return math.max(at, session.quiet_until or 0)
end
function W.pass(now)
	local due = {}
	for name, session in pairs(sessions) do
		if session.sent and W.is_open(name) then
			local at = due_at(session)
			local player = now >= at and core.get_player_by_name(name)
			if player then due[#due + 1] = {at = at, name = name, player = player, session = session} end
		end
	end
	table.sort(due, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.name < b.name
	end)
	local builds, checks = 0, 0
	for _, row in ipairs(due) do
		local session = row.session
		if not session.pending then
			if checks < W.CHECKS_PER_PASS then
				checks = checks + 1
				session.party_checked = now
				if W.party_signature(row.player, session) ~= session.party_sig or
     window_signature(core.get_player_window_information(row.name)) ~= session.window_sig then
					session.pending = true
				end
			end
		end
		if session.pending and builds < W.BUILDS_PER_PASS then
			builds = builds + 1
			send(row.player, session, now)
		end
	end
end

-- Opens the window (Z, the Map tab): always sent at once, at zoom 1 over
-- the whole map, with no quest selected (targets show only after a click).
function W.open(player)
	if sfinv.inventory_suspended(player) or (player:get_hp() or 1) <= 0 then return false end
	local name = player:get_player_name()
	local session = sessions[name] or W.new_state()
	sessions[name] = session
	session.zoom, session.scroll_x, session.scroll_y, session.follow = 1, 0, 0, true
	session.quest_selected, session.quest_abandon, session.quest_notice = nil, nil, nil
	session.pending, session.dirty, session.busy, session.party_checked = false, nil, nil, nil
	session.quiet_until = nil
	send(player, session, core.get_us_time())
	return true
end

function W.handle_fields(player, fields)
	local name = player:get_player_name()
	local session = sessions[name]
	if not session then return end
	if fields.quit then
		session.open = false
		return
	end
	local target, clicked = grug_inventory.navigation_target(player, session, fields)
	if clicked then
		if target and target ~= "grug_map:atlas" then
			session.open, session.pending = false, false
			if not sfinv.inventory_suspended(player) then
				sfinv.set_page(player, target)
				core.show_formspec(name, "", sfinv.get_formspec(player,
					sfinv.get_or_create_context(player)))
			else
				core.close_formspec(name, W.FORMNAME)
			end
		end
		return
	end
	session.open = true
	-- Every event carries both scrollbars (VAL, or CHG for the moved one):
	-- kept first, so a send below echoes the current view. A scrollbar
	-- event alone changes nothing else and sends nothing; it holds every
	-- send for QUIET_US. The player's own scrolling at 2x-8x ends the soft
	-- lock (atlas.zoom_view, atlas.scroll_event).
	if atlas.scroll_event(session, fields[SCROLL_X], fields[SCROLL_Y], session.shown_zoom, session.layout) then
		session.quiet_until = core.get_us_time() + W.QUIET_US
	end
	local changed = false
	session.busy = true
	if fields.grug_map_minimap and grug_map.minimap.available() then
		grug_map.minimap.set_enabled(player, fields.grug_map_minimap == "true")
		changed = true
	end
	if fields.grug_map_zoom_in or fields.grug_map_zoom_out then
		-- The player cannot walk while the window is open: the position at
		-- the click is the soft lock's centre.
		atlas.zoom_view(session, fields.grug_map_zoom_in ~= nil, atlas.view(), player:get_pos(), session.layout)
		changed = true
	end
	-- A layer button (ruling 2): that layer, and the quest deselected. No
	-- layer touches the zoom or the scroll (Round 84 ruling 13; Zones
	-- entered at 2x until then).
	for _, layer in ipairs(layers.LIST) do
		if fields["grug_map_layer_" .. layer.id] then
			if session.layer ~= layer.id or session.quest_selected then
				session.layer = layer.id
				quest_box.deselect(session)
				changed = true
			end
			break
		end
	end
	local quest_changed, quest_scrolled = quest_box.handle(player, session, fields)
	-- The quest rows share the map's form: refreshing party arrows or quest
	-- progress while their scrollbar is dragged would interrupt that drag too.
	if quest_scrolled then session.quiet_until = core.get_us_time() + W.QUIET_US end
	session.busy = nil
	if changed or quest_changed or session.dirty then
		session.dirty = nil
		W.request(player)
	end
end

core.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= W.FORMNAME then return false end
	W.handle_fields(player, fields)
	return true
end)

-- A quest change (accept, kill credit, abandon, held objective items, a
-- level) while the window is open: the boxes and marks follow.
grug_quests.register_on_markers_changed(function(player) W.request(player) end)

grug_keys.register_on_press("zoom", function(player) W.open(player) end)

local elapsed = 0
core.register_globalstep(function(dtime)
	elapsed = elapsed + dtime
	if elapsed < PASS then return end
	elapsed = 0
	W.pass(core.get_us_time())
end)

core.register_on_leaveplayer(function(player)
	sessions[player:get_player_name()] = nil
end)

return W
