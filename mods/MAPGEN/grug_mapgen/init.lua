-- WP40 R7 production cutover. Legacy biome/ore/decoration/ocean/structure
-- loaders are deliberately absent: r7_loader owns the one reviewed native
-- allowlist, mapgen script, generated callback and VM transaction.

grug_mapgen = {}

local modpath = core.get_modpath(core.get_current_modname())
-- LuaJIT side-exit tuning before the construction below (jit_tuning.lua).
dofile(modpath .. "/jit_tuning.lua")()
dofile(modpath .. "/world_nodes.lua")(core, modpath, grug_nodes, grug_gathering)
dofile(modpath .. "/poi_displays.lua")(core)
-- The Miner's Guild lift rooms' nodes (Round 58).
dofile(modpath .. "/guild_room_nodes.lua")(core, grug_materials)
-- The Stonewright's stones and machines (Round 70): the guild's own file, run
-- here because the templates place them (its header says why).
dofile(core.get_modpath("grug_guild") .. "/nodes.lua")(core)
grug_mapgen.wp40 = dofile(modpath .. "/wp40/r7_loader.lua")(
	core, modpath, grug_materials, grug_gathering, grug_core)
-- The Miner's Guild lift rooms of this world (wp40/guild_rooms.lua: the
-- rooms by camp, room_at, rooms_in), for the lift, the foremen and the spawn
-- gates; the zone authority already protects their boxes.
grug_mapgen.guild_rooms = grug_mapgen.wp40.guild_rooms

-- The arena "Breach Road" of this world (Round 85, wp40/breach_layout.lua
-- world(): footprint, halls with their interiors and waystones, protected and
-- fringe boxes), for its territory, waystones, spawn rules and name. The
-- world protection holds its protected box already (kind "arena": no digging
-- or building for anyone); the terrain guard below keeps every system change
-- out of it too (fire, explosions, water, growth: grug_core.world_alterable).
grug_mapgen.breach = grug_mapgen.wp40.breach
do
	local box = grug_mapgen.breach.protected
	local min_x, min_y, min_z = box.min.x, box.min.y, box.min.z
	local max_x, max_y, max_z = box.max.x, box.max.y, box.max.z
	local floor = math.floor
	grug_core.register_world_alteration_guard(function(pos)
		local x, y, z = floor(pos.x + 0.5), floor(pos.y + 0.5), floor(pos.z + 0.5)
		return not (x >= min_x and x <= max_x and y >= min_y and y <= max_y and
			z >= min_z and z <= max_z)
	end)
end

-- The camps of the Miner's Guild of this world (Round 58, `wp40/r58_camps.lua`):
-- every camp with its lift column and levels, the camps under construction,
-- `get(id)` and `near(pos)`. The mapgen environment builds the same lists
-- from its `placement_layout`.
grug_mapgen.mining_camps = dofile(modpath .. "/wp40/r58_camps.lua").index(
	grug_mapgen.wp40.placement_layout_text,
	{raw_sha256 = function(bytes) return core.sha256(bytes, true) end,
		full_seed = grug_mapgen.wp40.full_seed})

-- The wayposts the mapgen stands at the road junctions (Round 70): the emerge
-- environment writes no metadata, so a stack's text comes here, once its
-- chunk is finished (wp40/wayposts.lua says why not an LBM).
do
	local wayposts = dofile(modpath .. "/wp40/wayposts.lua")
	local rows = grug_mapgen.wp40.waypost_rows
	local function is_waypost(pos)
		return core.get_node(pos).name == wayposts.NODE
	end
	local function write(pos, text)
		core.get_meta(pos):set_string("text", text)
		grug_text.refresh(pos)
	end
	core.register_on_generated(function(minp, maxp)
		wayposts.write_texts(rows, minp, maxp, is_waypost, write)
	end)
end

-- The arena "Breach Road"'s hearth smoke (Round 85 lane BUILD), at the
-- hearths of the layout published above.
dofile(modpath .. "/breach_smoke.lua")(core, grug_core.particles, grug_mapgen.breach)

-- The one-off rewrite of the camps under construction (Round 69): resumes a
-- pending rewrite at this start, and the migration 0.69.0 requests it.
grug_mapgen.camp_rewrite = dofile(modpath .. "/camp_rewrite.lua")(core,
	core.get_mod_storage(), grug_mapgen.wp40.camp_sites, grug_core.map_reset,
	grug_core.severe)
grug_mapgen.wp40.camp_sites = nil

-- The rewrite of the arena Breach Road's two halls (Round 89):
-- resumes a pending rewrite at this start, and the migrations 0.89.0 and
-- 0.89.1 request it.
grug_mapgen.hall_rewrite = dofile(modpath .. "/hall_rewrite.lua")(core,
	core.get_mod_storage(), dofile(modpath .. "/wp40/r89_hall_sites.lua")(modpath .. "/wp40",
		core, grug_mapgen.wp40.placement_layout_text,
		grug_mapgen.wp40.planner_source.column_values_at),
	grug_core.map_reset, grug_core.severe)

-- Planned water flow for grug_core's water guard (world_zones.md §7.4): at a
-- step between two planned inland surfaces, river or canal, the higher water
-- flows over the lower one. That flow is generated world, also inside
-- protected territory: a position above a wet planned column and no higher
-- than the highest planned surface among its four neighbours.
do
	local column_values_at = grug_mapgen.wp40.planner_source.column_values_at
	local function planned_surface(x, z)
		local _, _, _, _, _, terrain_y, water_y, water_id = column_values_at(x, z)
		if water_id ~= nil and water_y ~= nil and water_y > terrain_y then
			return water_y
		end
		return nil
	end
	local NEIGHBOUR_X, NEIGHBOUR_Z = {1, -1, 0, 0}, {0, 0, 1, -1}
	grug_core.register_planned_water_flow(function(pos)
		local x, y, z = pos.x, pos.y, pos.z
		local own = planned_surface(x, z)
		if own == nil or y <= own then return false end
		for direction = 1, 4 do
			local surface = planned_surface(x + NEIGHBOUR_X[direction],
				z + NEIGHBOUR_Z[direction])
			if surface ~= nil and y <= surface then return true end
		end
		return false
	end)
end

-- The Nether (Round 90): the level's layout from the world seed and the Nether
-- record, proved, handed to the mapgen environment, and its read interface (the
-- placements, the walk data, the hall; docs/technical/nether-generator.md).
grug_mapgen.nether = dofile(modpath .. "/nether/main.lua")(core, grug_core, modpath)

-- Boot memory (Round 30 P3): the construction above leaves several hundred
-- MiB of garbage; collecting it here, before the other mods load and the
-- region maps and the map base are made, lowers the server's peak memory
-- (VmHWM, measured 2.12 -> 1.76 GB on a first start, 1.84 -> 1.71 GB on a
-- later one). The heap after a full collection at the first server step is
-- logged as a regression guard.
do
	local loaded, started = collectgarbage("count"), core.get_us_time()
	collectgarbage("collect")
	core.log("action", ("[grug_mapgen] Lua heap after loading %.0f MiB, %.0f MiB after a " ..
		"full collection (%.0f ms)"):format(loaded / 1024, collectgarbage("count") / 1024,
		(core.get_us_time() - started) / 1000))
	core.after(0, function()
		-- A first start's whole-world sweeps (the world layouts, the map base,
		-- the region maps, the zone grid) leave the bounded query caches full;
		-- a later start reads those from the world folder and never fills
		-- them. Emptied here, the session starts with the same heap either
		-- way (Round 31 C); queries at runtime refill what they use.
		grug_mapgen.wp40.planner_source.drop_caches()
		collectgarbage("collect")
		core.log("action", ("[grug_mapgen] Lua heap at the first server step after a full " ..
			"collection: %.0f MiB"):format(collectgarbage("count") / 1024))
	end)
end
