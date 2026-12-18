-- The Nether's generator, main environment (Round 90 lane GEN; docs/technical/
-- nether-generator.md). At load: the level's layout from the world seed and the Nether
-- record (grug_core.nether_reset.applied) and nothing else, proved on its own nodes
-- (proofs.lua) unless this exact layout was proved before, handed to the mapgen
-- environment in one payload (core.ipc_set; mapgen.lua writes it), the arrival hall's
-- box given to the zone (grug_core.nether.set_hall). Then the read interface MOBS,
-- ENTRY and the probes use (grug_mapgen.nether).
--
-- Saved state (grug_mapgen's mod storage, cleared by the Nether reset and the map reset):
--   nether_layout  "<record>:<level>:<digest>" of the layout the band was generated
--                  with; the same record with another digest means the generator
--                  changed without a Nether reset (the band then has seams): a
--                  [GRUG-SEVERE] report, the server plays on
--   nether_proved  "<proof version>:<digest>" of the last layout the proofs passed, then
--                  ";-<digest>" for each attempt they rejected before it
--   kept:<bx>,<by>,<bz>  a map block of the band in which a node that stays was built
--                  (mapgen.lua keeps it there, the relight sets its light again)
return function(core, grug_core, modpath)
	local dir = modpath .. "/nether"
	local Z = grug_core.nether
	local N = dofile(dir .. "/layout.lua")
	local R = dofile(dir .. "/raster.lua")(Z)
	local Wk = dofile(dir .. "/walk.lua")(R)
	local P = dofile(dir .. "/proofs.lua")(R, Wk)
	local IPC_KEY = "grug_mapgen:nether_v1"
	-- 3: the ways out of the liquids, the leash boxes, the pack rule's targets where the
	-- ways meet the cavern, the waystone (Round 90 GEN follow-up 5); 4: every cavern
	-- occupied, the lava's way to the altar, the leash over a creature's place (SIZE); 5:
	-- occupied reads the nodes (a creature or a place of interest off a walking cell fails);
	-- 6: the hall's calm, a poison lake's guards off the pack rule (COMPACT); 7: the calm
	-- feet to feet (COMPACT step 2); 8: the mini-boss's nest, the hall's exits by direction
	-- (PACK)
	-- 9: a poison lake's exits and banks judge only its own water (PACK fix round 1); 10: a
	-- statue gallery's guard off the pack rule (GEN2); 11: the altar's long hall (Round 91
	-- HALL: proofs.lua arena; no creature in it); 12: the places of interest (Round 91
	-- PLACES: proofs.lua places, their creatures in occupied, calm and leash; the altar's node
	-- in its cell; every way into the beach reaches its return point); 13: the altar's hall's
	-- footprint as its natural walls draw it (Round 91 SHAPE: arena's ways and reach over it);
	-- 14: the places' art (Round 91 WIRE: the Fallen Camp's pieces by the art's plans, the Bone
	-- Bridge's rail pieces, no vent stone under a brood sac; the proofs read them as before);
	-- 15: the Worm Nest's sacs and vents (Round 91 NEST: seven or eight sacs on its rim, up to
	-- nine vents; the proofs read them as before); 16: a Worm Nest's vents on its plain floor
	-- (Round 91 VENT: no vent stone; the proofs read them as before)
	local PROOF_VERSION = 16
	local LEVEL = 1
	local storage = core.get_mod_storage()
	local us = core.get_us_time
	local function log(level, message) core.log(level, "[grug_nether] " .. message) end

	-- The map blocks of the band in which a node that stays was built (raster.lua
	-- R.kept_names; "kept:<bx>,<by>,<bz>"), also handed to the mapgen environment
	-- (core.ipc_set): mapgen.lua looks for kept nodes only in an emerged area that holds
	-- such a block, and the relight below sets their light again.
	local KEPT, KEPT_IPC = "kept:", "grug_mapgen:nether_kept_v1"
	local kept = {}
	for _, k in ipairs(storage:get_keys()) do
		if k:sub(1, #KEPT) == KEPT then kept[k:sub(#KEPT + 1)] = true end
	end
	core.ipc_set(KEPT_IPC, kept)
	local function note_kept(pos)
		local f = math.floor
		local key = f(pos.x / 16) .. "," .. f(pos.y / 16) .. "," .. f(pos.z / 16)
		if not kept[key] then
			kept[key] = true
			storage:set_string(KEPT .. key, "1")
			core.ipc_set(KEPT_IPC, kept)
		end
	end
	local function forget_kept(key)
		kept[key] = nil
		storage:set_string(KEPT .. key, "")
		core.ipc_set(KEPT_IPC, kept)
	end

	local function clear()
		storage:set_string("nether_layout", "")
		storage:set_string("nether_proved", "")
		for key in pairs(kept) do storage:set_string(KEPT .. key, "") end
		kept = {}
		core.ipc_set(KEPT_IPC, kept)
	end
	grug_core.nether_reset.clear("grug_mapgen:nether", clear)
	grug_core.map_reset.clear("grug_mapgen:nether", clear)

	-- A deterministic text of plain data (sorted keys, exact numbers), for the digest.
	local function ser(v, out)
		local t = type(v)
		if t == "number" then
			-- (a zero as "0" whatever its sign: layout.lua nz, Round 91.1)
			out[#out + 1] = v == 0 and "0" or (v == math.floor(v) and tostring(v) or ("%.17g"):format(v))
		elseif t == "string" then
			out[#out + 1] = ("%q"):format(v)
		elseif t == "boolean" then
			out[#out + 1] = tostring(v)
		elseif t == "table" then
			local keys = {}
			for k in pairs(v) do keys[#keys + 1] = k end
			table.sort(keys, function(a, b)
				local ta, tb = type(a), type(b)
				if ta ~= tb then return ta < tb end
				return a < b
			end)
			out[#out + 1] = "{"
			for _, k in ipairs(keys) do
				out[#out + 1] = tostring(k)
				out[#out + 1] = "="
				ser(v[k], out)
				out[#out + 1] = ","
			end
			out[#out + 1] = "}"
		end
	end

	local record = grug_core.nether_reset.applied
	local seed = core.get_mapgen_setting("seed")
	local params = N.params({level = LEVEL, level_top = Z.BORDER_BOTTOM_Y - 1,
		level_bottom = Z.level_bottom(LEVEL)})
	local text = N.seed_text(seed, record, LEVEL)
	local proved = storage:get_string("nether_proved")
	local t0 = us()
	local proof_us, proof_report = 0, nil
	local function digest_of(layout)
		local out = {}
		ser({schema = layout.schema, seed = layout.seed, params = layout.params,
			shapes = layout.shapes, sites = layout.sites, ways = layout.ways,
			placements = layout.placements, hall = layout.hall}, out)
		return core.sha256(table.concat(out))
	end
	-- `nether_proved`: "<proof version>:<accepted digest>", then ";-<digest>" for each
	-- attempt the proofs rejected before it (PACK fix round 1: a later start skips them
	-- instead of proving them again, some 6 s each)
	local known_bad, rejected = {}, {}
	local stored_ok
	do
		local head, rest = proved:match("^([^;]*)(.*)$")
		if head and head:sub(1, #tostring(PROOF_VERSION) + 1) == PROOF_VERSION .. ":" then
			stored_ok = head
			for d in rest:gmatch(";%-([^;]+)") do known_bad[d] = true end
		end
	end
	local function accept(layout)
		local digest = digest_of(layout)
		layout.digest = digest
		if stored_ok == PROOF_VERSION .. ":" .. digest then return true end
		if known_bad[digest] then
			rejected[#rejected + 1] = digest
			return false, "proofs: rejected at an earlier start (proof version " .. PROOF_VERSION .. ")"
		end
		local t1 = us()
		local c = R.compile(layout, N.shape_box)
		local report = P.run(layout, c, N.site_index(layout), {gas_reach = N.GAS_REACH})
		proof_us = proof_us + us() - t1
		proof_report = report
		if #report.failures > 0 then
			rejected[#rejected + 1] = digest
			return false, "proofs: " .. table.concat(report.failures, "; ", 1, math.min(5, #report.failures))
		end
		local text_ = PROOF_VERSION .. ":" .. digest
		for _, d in ipairs(rejected) do text_ = text_ .. ";-" .. d end
		storage:set_string("nether_proved", text_)
		return true
	end
	local layout, why = N.build(params, text, accept)
	local build_us = us() - t0

	-- The read interface is safe to call in every state: with no layout (every attempt
	-- rejected, the band solid rock) `ready` is false, the placements are empty and every
	-- function answers nil (links an empty list); a caller checks `ready` first (ENTRY
	-- refuses entry, MOBS places nothing; docs/technical/nether-generator.md).
	local EMPTY = {packs = {}, bosses = {}, pois = {}, gas = {}, lurks = {}}
	local M = {level = LEVEL, record = record, ready = layout ~= nil, placements = EMPTY}
	function M.site() return nil end
	function M.site_at() return nil end
	function M.floor() return nil end
	function M.walk_at() return nil end
	function M.links() return {} end
	function M.expected() return 0 end
	if not layout then
		grug_core.severe.report("mapgen", "no Nether layout passed its checks: the band " ..
			"below the border is solid rock", tostring(why), "nether:layout")
		core.ipc_set(IPC_KEY, {schema = N.SCHEMA, layout = false})
		return M
	end
	-- the generator must not change under a Nether record
	local stored = storage:get_string("nether_layout")
	local mine = ("%d:%d:%s"):format(record, LEVEL, layout.digest)
	local prefix = ("%d:%d:"):format(record, LEVEL)
	if stored ~= "" and stored:sub(1, #prefix) == prefix and stored ~= mine then
		grug_core.severe.report("mapgen", "the Nether's generator changed without a Nether " ..
			"reset: the band already generated does not match the new layout",
			"stored " .. stored .. ", now " .. mine, "nether:changed")
	elseif stored ~= mine then
		storage:set_string("nether_layout", mine)
	end
	local t2 = us()
	core.ipc_set(IPC_KEY, {schema = N.SCHEMA, layout = layout})
	local ipc_us = us() - t2
	Z.set_hall(layout.hall.box)

	local c = R.compile(layout, N.shape_box)
	local by = N.site_index(layout)
	do
		local out = {}
		ser(layout, out)
		local counts = {}
		for _, w in ipairs(layout.ways) do counts[w.t] = (counts[w.t] or 0) + 1 end
		log("action", ("level %d record %d: layout %s (attempt %d), %d caverns, ways floor %d " ..
			"descent %d ramp %d, %d drops, %d lakes, %d shapes, %d packs, %d worms, %d mini-boss sites, " ..
			"%d places of interest, payload %d bytes, built %.0f ms (proofs %s), ipc_set %.1f ms"):format(LEVEL, record,
			layout.digest:sub(1, 16), layout.attempt, #layout.sites, counts.floor or 0,
			counts.descent or 0, counts.ramp or 0, #layout.drops, #layout.lakes, #layout.shapes,
			#layout.placements.packs, #layout.placements.lurks, #layout.placements.bosses,
			#layout.placements.pois, #table.concat(out),
			build_us / 1000, proof_report and ("%.0f ms"):format(proof_us / 1000) or "skipped, proved before",
			ipc_us / 1000))
	end

	-- The gas clouds (grug_nether gas.lua, lane HAZARD): no saved state, so every start
	-- puts this layout's set back, after every mod has loaded (grug_nether, a dependency
	-- for its nodes, loads first; the set is read here all the same). A burst reaches
	-- through walls; the proofs hold each cloud's reach inside its grotto (proofs.lua
	-- "gas", with HAZARD's REACH).
	core.register_on_mods_loaded(function()
		local gas = rawget(_G, "grug_nether") and grug_nether.gas
		if not gas then return end
		if (gas.REACH or 0) > N.GAS_REACH then
			grug_core.severe.report("mapgen", "the gas burst's reach grew past the one the " ..
				"Nether's layout was proved with", ("gas.REACH %s, layout %d"):format(
				tostring(gas.REACH), N.GAS_REACH), "nether:gas_reach")
		end
		gas.clear()
		local added = 0
		for _, gs in ipairs(layout.placements.gas) do
			-- (a Sulphur Geysers' vent grows back within its place's period, Round 91 PLACES:
			-- grug_nether places.lua bursts it on the place's clock)
			if gas.add(gs.id, {x = gs.pos.x, y = gs.pos.y, z = gs.pos.z, r = gs.radius,
					regrow = gs.period and gs.period - 1 or nil}) then
				added = added + 1
			end
		end
		log("action", ("gas: %d of %d clouds of the layout added"):format(added,
			#layout.placements.gas))
	end)

	-- The light of what stands in the band at runtime (raster.lua R.kept_names: torches,
	-- ENTRY's portal). mapgen.lua keeps such a node where it stands in the shell of a chunk
	-- generated later, but writes the layout's light over the whole emerged area (the
	-- engine's own pass lit its lava there, so the light it finds is not the world's), so
	-- the light of a kept node in that shell, and of one outside the area that shone into
	-- it, is gone there. Every map block in which a kept node was built is noted (its
	-- on_construct: core.set_node and a player's placing call it). After each
	-- band chunk is in the map, every such block within the light's reach of the emerged
	-- area is loaded (it exists: a node was built in it) and its light-giving kept nodes
	-- are set again in place, through air (core.swap_node twice, metadata kept: the engine
	-- takes the light away and spreads it again, voxelalgorithms.cpp
	-- update_lighting_nodes). A noted block where no kept node stands any more is
	-- forgotten then. The engine's light is then the world's light again in
	-- every order of chunks, whether the block was in memory or not.
	local kept_names, light_names, light_reach = nil, nil, 0
	core.register_on_mods_loaded(function()
		kept_names, light_names = R.kept_names(core.registered_nodes), {}
		for _, name in ipairs(kept_names) do
			local def = core.registered_nodes[name]
			local level = def.light_source or 0
			if level > 0 then
				light_names[#light_names + 1] = name
				light_reach = math.max(light_reach, math.min(level, 14) - 1)
			end
			local construct = def.on_construct
			core.override_item(name, {on_construct = function(pos)
				if pos.y <= Z.TOP_Y then note_kept(pos) end
				if construct then return construct(pos) end
			end})
		end
	end)
	M.relit = {chunks = 0, blocks = 0, nodes = 0, us = 0}
	core.register_on_generated(function(minp, maxp)
		if minp.y > Z.BORDER_BOTTOM_Y or not kept_names or next(kept) == nil then
			return
		end
		local t = us()
		local m = 16 + light_reach
		local floor = math.floor
		local b0x, b0y, b0z = floor((minp.x - m) / 16), floor((minp.y - m) / 16),
			floor((minp.z - m) / 16)
		local b1x, b1y, b1z = floor((maxp.x + m) / 16),
			floor((math.min(maxp.y + m, Z.TOP_Y)) / 16), floor((maxp.z + m) / 16)
		for bz = b0z, b1z do
			for by = b0y, b1y do
				for bx = b0x, b1x do
					local key = bx .. "," .. by .. "," .. bz
					if kept[key] then
						local p1 = {x = bx * 16, y = by * 16, z = bz * 16}
						local p2 = {x = p1.x + 15, y = p1.y + 15, z = p1.z + 15}
						core.load_area(p1)
						if #core.find_nodes_in_area(p1, p2, kept_names) == 0 then forget_kept(key) end
						local found = #light_names > 0 and
							core.find_nodes_in_area(p1, p2, light_names) or {}
						for _, pos in ipairs(found) do
							-- through air: a swap to a node with the same lighting flags copies
							-- the old light and updates nothing (map.cpp addNodeAndUpdate)
							local node = core.get_node(pos)
							core.swap_node(pos, {name = "air"})
							core.swap_node(pos, node)
						end
						M.relit.blocks = M.relit.blocks + 1
						M.relit.nodes = M.relit.nodes + #found
					end
				end
			end
		end
		M.relit.chunks = M.relit.chunks + 1
		M.relit.us = M.relit.us + (us() - t)
	end)

	-- ---- the read interface (docs/technical/nether-generator.md) --------------------
	M.layout = layout
	M.hall = layout.hall
	M.placements = layout.placements
	-- the altar's long hall, the encounter's data (Round 91 HALL; layout.lua N.arena_data,
	-- docs/technical/nether-generator.md "The read interface"): a copy, so a consumer that
	-- changes it changes no layout (HALL's review backlog, Round 91 PLACES)
	local function copy(v)
		if type(v) ~= "table" then return v end
		local o = {}
		for k, x in pairs(v) do o[k] = copy(x) end
		return o
	end
	M.altar = copy(layout.arena)
	function M.site(id) return by[id] end
	-- The site whose space holds pos (a cavern, or a chasm for its gallery), or nil.
	function M.site_at(pos)
		for _, s in ipairs(layout.sites) do
			local b = Wk.site_box(by, s)
			if pos.x >= b.x1 and pos.x <= b.x2 and pos.z >= b.z1 and pos.z <= b.z2 and
					pos.y >= b.y1 and pos.y <= b.y2 then
				return s
			end
		end
		return nil
	end
	local floors, links = {}, nil
	-- Floor k's walk grid (built on first use, kept for the session).
	function M.floor(k)
		if not layout.floors[k] then return nil end
		if not floors[k] then
			local t3 = us()
			floors[k] = Wk.floor(c, layout, k)
			log("action", ("walk grid of floor %d: %d x %d columns, %d walking cells, %.0f ms"):format(
				k, floors[k].sx, floors[k].sz, floors[k].cells, (us() - t3) / 1000))
		end
		return floors[k]
	end
	-- The walk grid holding the feet cell pos and the cell's index in it, or nil.
	function M.walk_at(pos)
		local p = layout.params
		for k, y in ipairs(layout.floors) do
			if pos.y >= y - p.vary - 3 + Wk.REL_LO and pos.y <= y + p.vary + 3 + Wk.REL_HI then
				local f = M.floor(k)
				local x, z = math.floor(pos.x + 0.5) - f.x0, math.floor(pos.z + 0.5) - f.z0
				if x >= 0 and z >= 0 and x < f.sx and z < f.sz then
					return f, z * f.sx + x + 1
				end
			end
		end
		return nil
	end
	-- The links where floors meet (ramps and descents), built on first use.
	function M.links()
		if not links then links = Wk.links(c, layout, by) end
		return links
	end
	-- The nodes the generator writes over wmin..wmax, as content ids into flat arrays
	-- over emin..emax (the probes compare the world against it).
	local ids
	function M.expected(emin, emax, data, param2, wmin, wmax)
		if not ids then
			ids = {rock = core.get_content_id("grug_nether:border_rock"),
				brimstone = core.get_content_id("grug_nether:brimstone"), air = core.CONTENT_AIR,
				lava = core.get_content_id("grug_nether:lava"),
				stair = core.get_content_id("grug_nether:brimstone_stair"),
				outer = core.get_content_id("grug_nether:brimstone_stair_outer"),
				slab = core.get_content_id("grug_nether:brimstone_slab"),
				water = core.get_content_id("grug_nether:poison_water_source"),
				glow = core.get_content_id("grug_nether:glowing_brimstone")}
			-- (the places' nodes, Round 91 PLACES; the altar's air where it is not registered)
			for kind, id in pairs((R.place_ids(core.registered_nodes, core.get_content_id, core.CONTENT_AIR))) do
				ids[kind] = id
			end
		end
		local w0 = {x = wmin.x, y = wmin.y, z = wmin.z}
		local w1 = {x = wmax.x, y = math.min(wmax.y, Z.TOP_Y), z = wmax.z}
		return R.write(c, ids, emin, emax, data, param2, w0, w1)
	end
	return M
end
