-- The Nether's generator, mapgen environment (Round 90 lane GEN): the last step of the
-- one generated callback (wp40/r7_mapgen.lua). Every chunk at and below the border chunk
-- is written whole, its shell included: the engine cannot switch its own generator off
-- by depth (its caves write lava into air, dungeons have only a depth setting), so
-- nothing native survives there (the prototype PROTOJUNCTION measured it; round90-plan.md
-- section 2.3). Nothing above the border chunk's top is written, so the overworld chunk
-- above generates byte for byte as before.
--
--   local pass = dofile(dir .. "/mapgen.lua")(core, severe, dir, Z)
--   pass(vmanip, minp, maxp)
--
-- A chunk whose emerged area lies below the border chunk and meets no shape of the
-- layout (the fast path) gets a cached all-brimstone area; every other one the
-- rasterizer's nodes, then their exact light (R.light: the layout's lava and its glowing rock
-- are the only light).
-- A failure never stops the server: the area becomes solid rock and a [GRUG-SEVERE]
-- line names the chunk (the overworld's degrade.lua pattern).
return function(core, severe, dir, Z)
	local IPC_KEY = "grug_mapgen:nether_v1"
	local N = dofile(dir .. "/layout.lua")
	local R = dofile(dir .. "/raster.lua")(Z)
	local payload = core.ipc_get(IPC_KEY)
	local layout = type(payload) == "table" and payload.layout or nil
	if type(payload) ~= "table" then
		severe.report("mapgen", "the Nether's layout did not reach the mapgen environment: " ..
			"the band below the border is solid rock", "ipc key " .. IPC_KEY, "nether:ipc")
	end
	local c = R.compile(layout or {shapes = {}}, N.shape_box)
	local solid = R.compile({shapes = {}}, N.shape_box)
	local cid = core.get_content_id
	local ids = {rock = cid("grug_nether:border_rock"), brimstone = cid("grug_nether:brimstone"),
		air = core.CONTENT_AIR, lava = cid("grug_nether:lava"),
		stair = cid("grug_nether:brimstone_stair"),
		outer = cid("grug_nether:brimstone_stair_outer"), slab = cid("grug_nether:brimstone_slab"),
		water = cid("grug_nether:poison_water_source"),
		glow = cid("grug_nether:glowing_brimstone")}
	-- (the places' nodes, Round 91 PLACES: an unregistered one is air, the altar's until ALTAR's
	-- node exists; `levels` the light of those that give it, R.light's point sources)
	local place_ids, levels = R.place_ids(core.registered_nodes, cid, core.CONTENT_AIR)
	for kind, id in pairs(place_ids) do ids[kind] = id end
	core.log("action", ("[grug_nether] emerge: layout %s, %d shapes"):format(
		layout and tostring(layout.digest):sub(1, 16) or "none", #c.prims))

	-- the nodes that stay where they stand (R.kept_names: groups torch and nether_keep)
	-- the written nodes' light classes (raster.lua R.light reads the area it just wrote)
	local class = {[ids.rock] = 1, [ids.brimstone] = 2, [ids.air] = 3, [ids.lava] = 4, [ids.stair] = 5,
		[ids.water] = 6, [ids.slab] = 7, [ids.outer] = 8, [ids.glow] = 9}
	for kind, id in pairs(place_ids) do
		if id ~= ids.air then class[id] = R.L_IDS[kind] end
	end
	local keep = {}
	for _, name in ipairs(R.kept_names(core.registered_nodes)) do keep[cid(name)] = true end
	local kept = {}
	local KEPT_IPC = "grug_mapgen:nether_kept_v1"

	local buf_data, buf_p2, buf_light = {}, {}, {}
	local lava_def = core.registered_nodes["grug_nether:lava"]
	local lava_level = math.min(14, lava_def and lava_def.light_source or 0)
	local glow_def = core.registered_nodes["grug_nether:glowing_brimstone"]
	local glow_level = math.min(14, glow_def and glow_def.light_source or 0)
	local min = math.min
	local const_brim, const_zero, const_n

	local function write(compiled, vm, minp, maxp)
		local emin, emax = vm:get_emerged_area()
		if emax.y < R.BORDER_BOTTOM and #R.prims_in(compiled, emin, emax) == 0 then
			local n = (emax.x - emin.x + 1) * (emax.y - emin.y + 1) * (emax.z - emin.z + 1)
			if const_n ~= n then
				const_brim, const_zero, const_n = {}, {}, n
				for i = 1, n do const_brim[i] = ids.brimstone; const_zero[i] = 0 end
			end
			vm:set_data(const_brim)
			vm:set_param2_data(const_zero)
			vm:set_light_data(const_zero)
			return
		end
		-- every node of the area below the border chunk's top is the layout's, except what
		-- stands in the shell's generated blocks at runtime (R.write_keeping); the border
		-- chunk keeps its shell above. (The fast path above is exact too: a kept node
		-- stands only in a cell the layout leaves open, and an area no shape meets has none.)
		-- Kept nodes are looked for only when the main environment noted a block of the area
		-- in which one was built (main.lua "kept:"); otherwise the engine's bytes need not
		-- be read at all below the border chunk's top.
		local border = emax.y > R.BORDER_TOP
		local look = false
		local blocks = core.ipc_get(KEPT_IPC)
		if type(blocks) == "table" and next(blocks) ~= nil then
			local f = math.floor
			for bz = f(emin.z / 16), f(emax.z / 16) do
				for by = f(emin.y / 16), f(emax.y / 16) do
					for bx = f(emin.x / 16), f(emax.x / 16) do
						if blocks[bx .. "," .. by .. "," .. bz] then look = true end
					end
				end
			end
		end
		local data, n = buf_data, 0
		if look or border then data = vm:get_data(buf_data) end
		if look then
			n = R.find_kept(data, (emax.x - emin.x + 1) * (emax.y - emin.y + 1) *
				(emax.z - emin.z + 1), keep, kept)
		end
		local p2 = buf_p2
		if n > 0 or border then p2 = vm:get_param2_data(buf_p2) end
		R.write_keeping(compiled, ids, emin, emax, data, p2, kept, n)
		vm:set_data(data)
		vm:set_param2_data(p2)
		-- the band's exact light (raster.lua R.light), never the engine's: the engine's own
		-- pass lit its lava into the shell, and calc_lighting spreads whatever light the
		-- shell holds (src/mapgen/mapgen.cpp spreadLight). The border chunk keeps the light
		-- of its shell above the border's top (the world's). A kept node's light (a torch,
		-- ENTRY's veil) and the light of one near the area is the main environment's
		-- (main.lua relights them after the chunk is in the map).
		local light = buf_light
		if emax.y > R.BORDER_TOP then light = vm:get_light_data(buf_light) end
		R.light(compiled, lava_level, emin, emax, light, emin,
			{x = emax.x, y = min(emax.y, R.BORDER_TOP), z = emax.z}, glow_level, {data = data, class = class},
			next(levels) and levels or nil)
		vm:set_light_data(light)
	end

	return function(vm, minp, maxp)
		if minp.y > R.BORDER_BOTTOM then return end
		local ok, err = pcall(write, c, vm, minp, maxp)
		if ok then return end
		local chunk = ("(%d,%d,%d)"):format(minp.x, minp.y, minp.z)
		pcall(write, solid, vm, minp, maxp)
		severe.report("mapgen", "the Nether chunk at " .. chunk .. " was generated as solid " ..
			"rock", "error=" .. tostring(err):match("^[^\n]*"), "nether:" .. chunk)
	end
end
