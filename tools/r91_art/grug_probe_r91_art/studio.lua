-- Stage one scene at a time, wait for the real client's capture acknowledgement.
return function(mod, scenes)
	local log = function(msg) core.log("action", "[r91_art] " .. msg) end
	local settle = tonumber(core.settings:get("r91art_settle")) or 1
	local anchor, live = nil, {}
	local function pos(x, y, z) return vector.offset(anchor, x, y, z) end
	local function node(x, y, z, name, p2)
		core.set_node(pos(x, y, z), {name = name, param2 = p2 or 0})
	end
	local function entity(x, y, z, id)
		local obj = assert(core.add_entity(pos(x, y, z), mod .. ":" .. id))
		live[#live + 1] = obj
		return obj
	end
	local function room(bright)
		for _, obj in ipairs(live) do obj:remove() end
		live = {}
		local lo, hi = pos(-14, -4, -14), pos(14, 11, 14)
		local vm = core.get_voxel_manip()
		local emin, emax = vm:read_from_map(lo, hi)
		local area = VoxelArea(emin, emax)
		local data, p2 = vm:get_data(), vm:get_param2_data()
		local air, rock = core.get_content_id("air"), core.get_content_id("grug_nether:brimstone")
		for z = lo.z, hi.z do
			for y = lo.y, hi.y do
				for x = lo.x, hi.x do
					local solid = y <= anchor.y or x == lo.x or x == hi.x or z == lo.z or z == hi.z
						or (y == hi.y and not bright)
					local i = area:index(x, y, z)
					data[i], p2[i] = solid and rock or air, 0
				end
			end
		end
		vm:set_data(data)
		vm:set_param2_data(p2)
		vm:write_to_map(true)
	end
	local function submit(player, fields)
		for _, fn in ipairs(core.registered_on_player_receive_fields) do
			if fn(player, "", fields) then return end
		end
	end
	local function ack()
		local file = io.open(core.get_worldpath() .. "/r91art_ack", "r")
		if not file then return nil end
		local name = file:read("*l")
		file:close()
		return name
	end
	local phase, index, clock, waited = "join", 1, 0, 0
	local exposures = {"dim", "torch", "bright"}
	core.register_globalstep(function(dtime)
		clock = clock + dtime
		if clock < 0.2 then return end
		local step = clock
		clock = 0
		local player = core.get_player_by_name("grugcap")
		if not player then return end
		if phase == "join" then
			if not grug_core.world_preparation_status().ready then return end
			if player:get_meta():get_string("grug_classes:arriving") ~= "" then return end
			if not grug_classes.get_class(player) then
				submit(player, {faction_accord = "Accord"})
				submit(player, {race_human = "Human"})
				submit(player, {class_warrior = "Warrior"})
				submit(player, {create_character = "Create"})
				return
			end
			core.close_formspec("grugcap", "")
			player:set_physics_override({gravity = 0, speed = 0, jump = 0})
			player:set_armor_groups({immortal = 1})
			player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false,
				wielditem = false, breathbar = false, minimap = false, minimap_radar = false})
			anchor = vector.offset(vector.round(player:get_pos()), 0, 48, 0)
			phase = "emerge"
			core.emerge_area(pos(-16, -16, -16), pos(16, 16, 16), function(_, act, left)
				assert(act ~= core.EMERGE_ERRORED and act ~= core.EMERGE_CANCELLED)
				if left == 0 then core.after(0, function()
					log("studio at " .. core.pos_to_string(anchor) .. ", " .. #scenes * 3 .. " shots")
					phase = "place"
				end) end
			end)
			return
		end
		if phase == "emerge" or phase == "done" then return end
		local scene = scenes[math.ceil(index / 3)]
		if not scene then
			phase = "done"
			log("shutdown")
			core.request_shutdown("Art capture complete", false, 0)
			return
		end
		local light = exposures[(index - 1) % 3 + 1]
		local id = scene.id .. "_" .. light
		if phase == "place" then
			local bright = light == "bright"
			core.set_timeofday(bright and 0.5 or 0)
			player:override_day_night_ratio(bright and 1 or 0)
			room(bright)
			scene.build({node = node, entity = entity, player = player})
			for _, q in ipairs(scene.glow or {{-3, 0, -1}, {2, 0, 1}}) do
				node(q[1], q[2], q[3], "grug_nether:glowing_brimstone")
			end
			if light == "torch" then
				local t = scene.torch or {0, 1, -1}
				node(t[1], t[2], t[3], "default:torch", 1)
			end
			phase, waited = "settle", 0
		end
		player:set_fov(scene.fov or 52)
		local eye, target = pos(unpack(scene.eye)), pos(unpack(scene.target))
		local d = vector.subtract(target, eye)
		player:set_pos(vector.offset(eye, 0, -player:get_properties().eye_height, 0))
		player:set_look_horizontal(math.atan2(-d.x, d.z))
		player:set_look_vertical(-math.atan2(d.y, math.sqrt(d.x * d.x + d.z * d.z)))
		waited = waited + step
		if phase == "settle" and waited >= settle + 2 then
			for hud_id in pairs(player:hud_get_all() or {}) do player:hud_remove(hud_id) end
			log("SHOT " .. id)
			phase = "ack"
		elseif phase == "ack" and ack() == id then
			index, phase = index + 1, "place"
		end
	end)
end
