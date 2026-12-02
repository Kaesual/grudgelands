-- Emerge-environment half of the R7 cutover. This file is the sole registered
-- mapgen script and owns the sole generated callback and VM transaction.

local IPC_KEY = "grug_mapgen:r7_runtime_v1"
-- LuaJIT side-exit tuning for this environment (see ../jit_tuning.lua).
dofile(core.get_modpath("grug_mapgen") .. "/jit_tuning.lua")()
local function fail(message)
	error("WP40 R7 emerge: " .. message, 0)
end
local function plain_engine_position(value, label)
	if type(value) ~= "table" then fail(label .. " differs") end
	local metatable = getmetatable(value)
	if metatable ~= nil and (type(vector) ~= "table" or
			metatable ~= vector.metatable) then
		fail(label .. " metatable differs")
	end
	local count = 0
	for key in pairs(value) do
		if key ~= "x" and key ~= "y" and key ~= "z" then
			fail(label .. " field differs")
		end
		count = count + 1
	end
	if count ~= 3 or rawget(value, "x") == nil or rawget(value, "y") == nil or
			rawget(value, "z") == nil then
		fail(label .. " fields differ")
	end
	return {x = rawget(value, "x"), y = rawget(value, "y"),
		z = rawget(value, "z")}
end
local function exact_payload(value)
	if type(value) ~= "table" or getmetatable(value) ~= nil then
		fail("IPC payload differs")
	end
	local allowed = {schema = true, manifest_sha256 = true,
		full_seed = true, projection = true, placement_layout = true,
		water_layout = true, road_layout = true,
		capital_layout = true, prepared_blueprints = true}
	for key in pairs(value) do
		if not allowed[key] then fail("unexpected IPC field " .. tostring(key)) end
	end
	if value.schema ~= "grug_wp40_r7_ipc_v1" or
		type(value.manifest_sha256) ~= "string" or
		#value.manifest_sha256 ~= 64 or type(value.full_seed) ~= "string" or
		type(value.projection) ~= "table" or
		type(value.placement_layout) ~= "string" or value.placement_layout == "" or
		type(value.water_layout) ~= "string" or value.water_layout == "" or
		type(value.road_layout) ~= "string" or value.road_layout == "" or
		type(value.capital_layout) ~= "string" or value.capital_layout == "" or
		type(value.prepared_blueprints) ~= "table" then
		fail("IPC identity differs")
	end
	return value
end

local modpath = core.get_modpath("grug_mapgen")
local default_path = core.get_modpath("default")
local gathering_path = core.get_modpath("grug_gathering")
local core_path = core.get_modpath("grug_core")
if type(modpath) ~= "string" or type(default_path) ~= "string" or
		type(gathering_path) ~= "string" or type(core_path) ~= "string" then
	fail("required mod path differs")
end
-- The severe-error helper the main environment loads as grug_core.severe.
local severe = dofile(core_path .. "/severe.lua")
local wp40 = modpath .. "/wp40"
local native = dofile(wp40 .. "/r7_native.lua")
local payload = exact_payload(core.ipc_get(IPC_KEY))
-- The derived native rows (ores, cave plants) read the projection main sent.
native.validate_emerge(wp40, payload.projection)
local catalog = dofile(gathering_path .. "/catalog.lua")
local runtime = dofile(wp40 .. "/r7_runtime.lua")(core, wp40,
	default_path .. "/schematics", payload.projection, catalog,
	payload.water_layout, payload.road_layout, payload.capital_layout,
	payload.prepared_blueprints, payload.placement_layout)
local emerge_started = os.clock()
local built = runtime.build(native.identities(), payload.manifest_sha256)
if built.full_seed ~= payload.full_seed then fail("main/emerge seed differs") end
-- The world's generated trees (Round 47): the same roll-up as main's line,
-- which the manifest digest comparison above already holds equal.
core.log("action", ("[grug_mapgen] emerge tree templates: roll-up %s, %.3f s CPU " ..
	"(runtime build %.2f s)"):format(
	built.manifest.values.r6_generated_templates_sha256:sub(1, 16),
	built.template_seconds or 0, os.clock() - emerge_started))
local native_baseline = core.settings and
	type(core.settings.get_bool) == "function" and
	core.settings:get_bool("grug_mapgen_r8_native_baseline", false) or false

local water_level = tonumber(core.get_mapgen_setting("water_level"))
if not water_level then fail("water level differs") end
local air_chunks = dofile(wp40 .. "/air_chunks.lua")(built.writer_bounds, water_level)
local function get_heightmap() return core.get_mapgen_object("heightmap") end

-- The chunk's refinement: plan and write the one R7 transaction.
local function refine(vmanip, minp, maxp)
	minp = plain_engine_position(minp, "generated minp")
	maxp = plain_engine_position(maxp, "generated maxp")
	-- Rock below or native air above everything the writer can place: the
	-- transaction would change nothing (air_chunks.lua), so it is not run.
	if air_chunks.below(minp, maxp) then return end
	if air_chunks.untouched(minp, maxp, get_heightmap) then return end
	local plan, generation = built.session.plan_slice(minp, maxp)
	local result = built.writer.apply(vmanip, minp, maxp, plan, generation)
	if type(result) ~= "string" then fail("writer result differs") end
end

-- A failed refinement never stops the server: the chunk keeps the engine's
-- terrain and the failure is reported once (degrade.lua, Round 41 ruling 8).
local refine_or_degrade = dofile(wp40 .. "/degrade.lua")(severe,
	core.get_name_from_content_id)

-- The Miner's Guild rooms (Round 58, `guild_room_writer.lua`): their own
-- step after the refinement and outside it, with its own degrade, so it runs
-- in every chunk a room box meets, the early-out chunks above and a chunk
-- whose refinement failed included. The rooms come from the same placement
-- layout text main reads (r7_loader.lua logs the same digest).
local rooms_module = dofile(wp40 .. "/guild_rooms.lua")
local guild_rooms = rooms_module.index(rooms_module.lift_camps(wp40,
	payload.placement_layout))
core.log("action", ("[grug_mapgen] emerge guild rooms: %d rooms, digest %s"):format(
	#guild_rooms.list, core.sha256(guild_rooms.summary()):sub(1, 16)))
local room_writer = dofile(wp40 .. "/guild_room_writer.lua")
local rooms_or_degrade = room_writer.or_degrade(severe,
	room_writer.new(rooms_module, guild_rooms))

-- The Nether (Round 90, `nether/mapgen.lua`): the last step, writing every chunk at
-- and below the border chunk whole (the refinement and the rooms change nothing that
-- deep); nothing above the border chunk's top. Its layout comes from main
-- (`nether/main.lua`) in its own payload.
local nether_pass = dofile(modpath .. "/nether/mapgen.lua")(core, severe,
	modpath .. "/nether", dofile(core_path .. "/nether.lua"))

core.register_on_generated(function(vmanip, minp, maxp, blockseed)
	-- Measurement-only comparison mode: retain the untouched v7 VM bytes so
	-- the external R8 cave checker can prove the component the real writer saw.
	if native_baseline then return end
	refine_or_degrade(refine, vmanip, minp, maxp)
	rooms_or_degrade(vmanip, minp, maxp)
	nether_pass(vmanip, minp, maxp)
end)
