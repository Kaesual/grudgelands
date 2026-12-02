-- Pure atlas geometry and marker collection. The per-world base image
-- (base.lua) is rendered over these exact bounds; runtime markers and labels
-- never become pixels in it.

local M = {}

-- The atlas bounds (Round 51 S2: +-4050 x +-3600, 9:8, room for the coastal
-- belt; inside the world's query bounds, +-4190 x +-3740, simple_map.lua).
local WORLD = {label = "World", texture = "",
	min_x = -4050, max_x = 4050, min_z = -3600, max_z = 3600}
local providers = {}

-- Set once at load time to the rendered base's media name (or a fallback).
function M.set_base_texture(texture)
	assert(type(texture) == "string" and texture ~= "",
		"[grug_map] invalid base texture")
	WORLD.texture = texture
end

function M.views()
	return {{id = "world", view = M.view()}}
end

function M.view()
	return {label = WORLD.label, texture = WORLD.texture, min_x = WORLD.min_x,
		max_x = WORLD.max_x, min_z = WORLD.min_z, max_z = WORLD.max_z}
end

-- Zoom levels 1, 2, 4 and 8. Every level draws the same base image, only
-- larger: at 8x each base pixel (about 6.7 nodes at normal quality, 2.25 at
-- high) covers several screen pixels and may look pixelated; the gain is
-- marker precision.
M.MAX_ZOOM = 8

function M.step_zoom(zoom, zoom_in)
	zoom = zoom or 1
	return zoom_in and math.min(M.MAX_ZOOM, zoom * 2) or math.max(1, zoom / 2)
end

-- Scroll units represent one thousandth of the unzoomed viewport on each axis.
-- Thus both axes use the same integer range despite the 9:8 viewport aspect.
function M.scroll_limit(zoom)
	return (zoom - 1) * 1000
end

function M.clamp_scroll(value, zoom)
	if type(value) ~= "number" or value ~= value then return 0 end
	return math.floor(math.max(0, math.min(M.scroll_limit(zoom), value)) + 0.5)
end

function M.zoom_scroll(value, old_zoom, new_zoom)
	return M.clamp_scroll((value + 500) * new_zoom / old_zoom - 500, new_zoom)
end

-- The scroll pair that puts world `position` in the middle of the viewport
-- at `zoom`, as far as the clamp allows (near the map's edge the point is
-- shown off centre).
function M.centre_scroll(view, position, zoom)
	local fx = (position.x - view.min_x) / (view.max_x - view.min_x)
	local fy = (view.max_z - position.z) / (view.max_z - view.min_z)
	return M.clamp_scroll(fx * 1000 * zoom - 500, zoom),
		M.clamp_scroll(fy * 1000 * zoom - 500, zoom)
end

-- The map image keeps its aspect while its clipper uses the whole column.
-- Scroll ranges stay normalized; only the conversion to visible units changes.
function M.scroll_factor(image_extent, viewport_extent, zoom)
	local limit = M.scroll_limit(zoom)
	return limit > 0 and math.max(0, image_extent * zoom - viewport_extent) / limit or 0
end

local function geometry_scroll(value, old_zoom, new_zoom, image_extent, viewport_extent)
	local offset = value * M.scroll_factor(image_extent, viewport_extent, old_zoom)
	local origin = math.max(0, (viewport_extent - image_extent * old_zoom) / 2)
	local fraction = (offset + viewport_extent / 2 - origin) / (image_extent * old_zoom)
	local factor = M.scroll_factor(image_extent, viewport_extent, new_zoom)
	return factor > 0 and M.clamp_scroll((fraction * image_extent * new_zoom -
		viewport_extent / 2) / factor, new_zoom) or 0
end

local function geometry_centre(fraction, zoom, image_extent, viewport_extent)
	local factor = M.scroll_factor(image_extent, viewport_extent, zoom)
	return factor > 0 and M.clamp_scroll((fraction * image_extent * zoom -
		viewport_extent / 2) / factor, zoom) or 0
end

-- The map window's view {zoom, scroll_x, scroll_y, follow} (0.45.1, the
-- user's soft lock). While `follow` is set (every opening, and again at
-- each return to 1x) every zoom step centres on the player's position, in
-- and out alike, recomputed each time so edges cause no drift. The player's
-- own scrolling at 2x-8x clears it; from then on a zoom step keeps the
-- current centre of the view.
function M.zoom_view(state, zoom_in, view, position, geometry)
	local old = state.zoom or 1
	local zoom = M.step_zoom(old, zoom_in)
	if zoom == 1 then state.follow = true end
	if geometry and geometry.viewport_w then
		if state.follow and position then
			state.scroll_x = geometry_centre((position.x - view.min_x) / (view.max_x - view.min_x),
				zoom, geometry.map_w, geometry.viewport_w)
			state.scroll_y = geometry_centre((view.max_z - position.z) / (view.max_z - view.min_z),
				zoom, geometry.map_h, geometry.viewport_h)
		else
			state.scroll_x = geometry_scroll(state.scroll_x or 0, old, zoom, geometry.map_w, geometry.viewport_w)
			state.scroll_y = geometry_scroll(state.scroll_y or 0, old, zoom, geometry.map_h, geometry.viewport_h)
		end
	elseif state.follow and position then
		state.scroll_x, state.scroll_y = M.centre_scroll(view, position, zoom)
	else
		state.scroll_x = M.zoom_scroll(state.scroll_x or 0, old, zoom)
		state.scroll_y = M.zoom_scroll(state.scroll_y or 0, old, zoom)
	end
	state.zoom = zoom
end

-- The scrollbar fields of one window event ("CHG:<n>" for the bar the
-- player moved, "VAL:<n>" for the other; the engine sends CHG only for the
-- player's own moves, never for a form the server sent). `shown_zoom` is the
-- zoom of the form the values come from (a zoom step may still be owed).
-- A CHG at 2x-8x ends the soft lock; while it holds the server owns the
-- view and the echoed values are ignored. True when a bar was moved.
function M.scroll_event(state, raw_x, raw_y, shown_zoom, geometry)
	local values, moved = {}, false
	for axis, raw in pairs({x = raw_x, y = raw_y}) do
		local kind, value
		if type(raw) == "string" then kind, value = raw:match("^(%u+):([+-]?%d+)$") end
		if kind == "CHG" or kind == "VAL" then
			values[axis] = tonumber(value)
			moved = moved or kind == "CHG"
		end
	end
	local zoom = state.zoom or 1
	if moved and zoom > 1 then state.follow = false end
	if state.follow then return moved end
	local shown = shown_zoom or zoom
	for axis, value in pairs(values) do
		value = M.clamp_scroll(value, shown)
		if geometry and geometry.viewport_w and shown ~= zoom then
			local extent, viewport = geometry.map_w, geometry.viewport_w
			if axis == "y" then extent, viewport = geometry.map_h, geometry.viewport_h end
			state["scroll_" .. axis] = geometry_scroll(value, shown, zoom, extent, viewport)
		else
			state["scroll_" .. axis] = shown == zoom and value or M.zoom_scroll(value, shown, zoom)
		end
	end
	return moved
end

function M.contains(view, position)
	return type(position) == "table" and type(position.x) == "number" and
		type(position.z) == "number" and position.x >= view.min_x and
		position.x <= view.max_x and position.z >= view.min_z and
		position.z <= view.max_z
end

function M.world_to_screen(view, position, x, y, width, height)
	if not M.contains(view, position) then return nil end
	local sx = x + (position.x - view.min_x) /
		(view.max_x - view.min_x) * width
	local sy = y + (view.max_z - position.z) /
		(view.max_z - view.min_z) * height
	return sx, sy
end

-- World nodes an arrow stays inside the edge, so all of it is drawn at 1x.
local EDGE_MARGIN = 200

-- `position`, or the nearest place on the map for a position beyond its bounds:
-- where the map window draws the arrow of a player in an Expedition, whose box
-- lies far out at sea (Round 71). Any other marker there stays undrawn.
function M.on_map(view, position)
	if type(position) ~= "table" or M.contains(view, position) then return position end
	return {x = math.max(view.min_x + EDGE_MARGIN, math.min(view.max_x - EDGE_MARGIN, position.x)),
		z = math.max(view.min_z + EDGE_MARGIN, math.min(view.max_z - EDGE_MARGIN, position.z))}
end

-- The Nether (Round 90, plan section 3.2; grug_core.nether): no map shows
-- anything there, and no map shows a player across the border, in either
-- direction. A stub grug_core without the zone (a fixture) has no Nether.
function M.in_nether(position)
	local core_table = rawget(_G, "grug_core")
	local nether = core_table and core_table.nether
	return nether ~= nil and type(position) == "table" and nether.place_at(position) ~= nil
end

-- Whether a player at `b` may be drawn on the map of a player at `a`: both
-- in the Nether or both outside it.
function M.same_side(a, b)
	return M.in_nether(a) == M.in_nether(b)
end

function M.register_marker_provider(name, callback)
	assert(type(name) == "string" and name ~= "" and
		type(callback) == "function", "[grug_map] invalid marker provider")
	assert(not providers[name], "[grug_map] duplicate marker provider " .. name)
	providers[name] = callback
end

-- `only`, if given, is a set of provider names to ask (the minimap asks only
-- the providers of the kinds it shows).
function M.collect_markers(player, only)
	local result, ids = {}, {}
	for name, callback in pairs(providers) do
		local rows = (not only or only[name]) and callback(player) or {}
		assert(type(rows) == "table", "[grug_map] marker provider returned non-table")
		for index = 1, #rows do
			local row = rows[index]
			assert(type(row) == "table" and type(row.id) == "string" and
				row.id ~= "" and type(row.label) == "string" and
				type(row.position) == "table" and
				type(row.position.x) == "number" and
				type(row.position.z) == "number",
				"[grug_map] invalid marker from " .. name)
			local id = name .. ":" .. row.id
			assert(not ids[id], "[grug_map] duplicate marker " .. id)
			ids[id] = true
			result[#result + 1] = {id = id, label = row.label,
				detail = row.detail or row.label, kind = row.kind or "poi",
				heading = row.heading, status = row.status, texture = row.texture,
				faction = row.faction, personal = row.personal,
				position = {x = row.position.x, y = row.position.y,
					z = row.position.z}}
		end
	end
	-- The Steward and the capital services draw above the trainer books that
	-- often stand beside them. Zone markers (Round 28 M1) draw under
	-- everything else.
	local layers = {zone = 0.5, settlement = 1, hostile = 1, trainer = 2, boss = 2,
		innkeeper = 2, home = 2, waypoint = 2, steward = 2.5, service = 2.5,
		quest = 3, party = 4, player = 5}
	table.sort(result, function(a, b)
		local al, bl = layers[a.kind] or 1, layers[b.kind] or 1
		if al ~= bl then return al < bl end
		return a.id < b.id
	end)
	return result
end

-- Injective field identity survives marker insertion/removal and list reordering.
function M.field_id(id)
	return "grug_map_marker_" .. id:gsub(".", function(c)
		return ("%02x"):format(string.byte(c))
	end)
end

function M.heading_frame(yaw)
	return math.floor((yaw or 0) / (2 * math.pi) * 16 + 0.5) % 16
end

return M
