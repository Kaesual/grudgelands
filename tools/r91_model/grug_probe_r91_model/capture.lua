-- Isolated Round 91 studio. Freeze each encounter beat, then compare the cathedral nodes.
local P = "[r91_model] "
local NAME = "grugcap"
local SETTLE = tonumber(core.settings:get("r91model_settle") or "") or 2

return function(cast, mod)
	local function log(msg) core.log("action", P .. msg) end

	-- The hand reaches far enough to point at the boss from its camera spot,
	-- so the client draws the selection box.
	core.override_item("", {range = 16})

	-- Wielded in every shot but the scale profile: a range of 0 points at
	-- nothing, so no node outline lands behind the creature.
	core.register_craftitem(mod .. ":blind", {description = "Probe blindfold",
		inventory_image = "blank.png", range = 0})

	core.register_entity(mod .. ":glass", {
		initial_properties = {
			visual = "cube", textures = {"default_glass.png", "default_glass.png", "default_glass.png",
				"default_glass.png", "default_glass.png", "default_glass.png"},
			use_texture_alpha = true, backface_culling = false, pointable = false,
			physical = false, collisionbox = {0, 0, 0, 0, 0, 0}, static_save = false,
		},
	})
	core.register_entity(mod .. ":marker", {
		initial_properties = {
			visual = "cube", textures = {"[fill:1x1:#ff00ff", "[fill:1x1:#ff00ff", "[fill:1x1:#ff00ff",
				"[fill:1x1:#ff00ff", "[fill:1x1:#ff00ff", "[fill:1x1:#ff00ff"},
			visual_size = {x = 0.08, y = 0.08, z = 0.08}, glow = 14, pointable = false,
			physical = false, collisionbox = {0, 0, 0, 0, 0, 0}, static_save = false,
		},
	})
	core.register_entity(mod .. ":figure", {
		initial_properties = {
			visual = "mesh", mesh = "character.b3d", textures = {"character.png"},
			pointable = false, physical = false, collisionbox = {0, 0, 0, 0, 0, 0}, static_save = false,
		},
	})

	-- Camera spots, as an orbit around the creature's selection-box centre:
	-- azimuth 0 is the front (+Z), 90 the +X side; elevation looks down.
	local shots = {}
	local function add(row, name, frame, view, extra)
		local s = extra or {}
		s.row, s.name, s.frame, s.view = row, row.id .. "_" .. name, frame, view
		shots[#shots + 1] = s
	end
	local folder = core.get_modpath(mod)
	local manifest = io.open(folder .. "/look2.json", "rb")
	local dead_poses = core.settings:get_bool("r91model_dead_poses")
	local second_pass = manifest ~= nil or dead_poses
	if manifest then
		local studies = assert(core.parse_json(manifest:read("*a")))
		manifest:close()
		local by_id = {}
		for _, row in ipairs(cast) do by_id[row.id] = row end
		for _, study in ipairs(studies) do
			local row = assert(by_id[study.row])
			for _, version in ipairs({"before", "after"}) do
				local prefix = "look2_step4_boss"
				local mesh = version == "before" and (prefix .. ".b3d") or row.mesh
				local suffix = study.clip == "paid" and "_lit.png" or ".png"
				local skin = (version == "before" and prefix or "grug_mobs_nether_boss") .. suffix
				shots[#shots + 1] = {
					row = row, mesh = mesh, name = study.name .. "_" .. version, frame = study.frame,
					view = {azimuth = study.angle, elevation = study.elevation, distance = study.distance},
					study = study, night = true, figure = study.figure_offset > 0,
					skin = skin,
				}
			end
		end
	elseif dead_poses then
		for _, row in ipairs(cast) do
			if row.id == "nether_demon" or row.id == "nether_demon_boss" then
				for _, clip in ipairs(row.clips) do
					if clip[1] == "die" then
						local study = {clip = "die", light = "Torch", target_x = 0, target_z = -0.5,
							target_y = 0.16, distance = 5.4, figure_offset = 0, fov = 45}
						for _, view in ipairs({{"side", -90, 0}, {"above", -135, 38}}) do
							add(row, "dead_" .. view[1], clip[3],
								{azimuth = view[2], elevation = view[3], distance = study.distance},
								{study = study, night = true})
						end
					end
				end
			end
		end
		assert(#shots == 4)
	else
		local night = {}
		for _, row in ipairs(cast) do
			local d = math.max(3, row.selection[5] * 2.5)
			for _, clip in ipairs(row.clips) do
				local view = {azimuth = 32, elevation = 12, distance = d}
				local frame = clip[6]
				if row.id == "nether_boss" and clip[1] == "die" then
					frame = clip[3] -- Photograph the corpse at the playback endpoint.
				end
				add(row, clip[1], frame, view, {clip = clip})
				local markers = {}
				for _, anchor in ipairs(row.anchors) do
					if anchor[2] == clip[6] then markers[#markers + 1] = anchor end
				end
				if #markers > 0 and (clip[1] == "sweep" or clip[1] == "plumb_drop"
						or clip[1] == "seam_send" or clip[1] == "draw_hold") then
					add(row, clip[1] .. "_anchors", clip[6], view, {markers = markers})
				end
				if clip[1] == "perch" then
					add(row, "cathedral", clip[6], {azimuth = 0, elevation = 6, distance = 10}, {statues = true})
					add(row, "ember", clip[6], view, {skin = "grug_mobs_nether_gargoyle_ember.png"})
				end
				if clip[1] == "stand" then
					add(row, "scale", clip[6], {azimuth = 68, elevation = 10, distance = math.max(4,d)},
						{glass = true, figure = true, pointed = true})
					night[#night + 1] = {row, "torch", clip[6], view, {night = true, torch = true}}
				end
			end
		end
		for _, n in ipairs(night) do add(n[1], n[2], n[3], n[4], n[5]) end
	end

	local S, eye
	local state = {phase = "wait", clock = 0}

	local function submit(player, fields)
		for _, fn in ipairs(core.registered_on_player_receive_fields) do
			if fn(player, "", fields) then return end
		end
	end

	local function read_ack()
		local file = io.open(core.get_worldpath() .. "/r91model_ack", "r")
		if not file then return "" end
		local text = file:read("*l") or ""
		file:close()
		return text
	end

	-- A floor x/z -12..12, its top at y 0.5 relative to S, in one-node squares.
	local function build_studio()
		local span = second_pass and 18 or 14
		local minp, maxp = vector.offset(S, -span, -2, -span), vector.offset(S, span, 12, span)
		local vm = core.get_voxel_manip()
		local emin, emax = vm:read_from_map(minp, maxp)
		local area = VoxelArea(emin, emax)
		local data = vm:get_data()
		local cid = core.get_content_id
		local rock = second_pass and cid("grug_nether:brimstone")
		local air, light, dark = cid("air"), cid("default:silver_sandstone"), cid("default:stone")
		for z = minp.z, maxp.z do
			for y = minp.y, maxp.y do
				for x = minp.x, maxp.x do
					local rx, ry, rz = x - S.x, y - S.y, z - S.z
					local id = air
					if second_pass then
						if ry <= 0 or ry == 12 or math.abs(rx) == span or math.abs(rz) == span then id = rock end
					elseif math.abs(rx) <= 12 and math.abs(rz) <= 12 and ry <= 0 and ry >= -1 then
						id = (rx + rz) % 2 == 0 and light or dark
					end
					data[area:index(x, y, z)] = id
				end
			end
		end
		vm:set_data(data)
		vm:write_to_map(true)
	end

	local live, torch, tread = {}, nil, 0
	local lights = {}
	local function clear()
		for _, obj in ipairs(live) do
			if obj:get_pos() then obj:remove() end
		end
		live = {}
		for _, saved in ipairs(lights) do core.set_node(saved.pos, saved.node) end
		lights = {}
		if torch then core.remove_node(torch) torch = nil end
		if S then
			if tread > 0 then
				for x = -1, 1 do core.remove_node(vector.offset(S, x, tread, 0)) end
			end
			tread = 0
			core.remove_node(vector.offset(S, -2, 1, 0))
			core.remove_node(vector.offset(S, 2, 1, 0))
		end
	end

	local function rel(x, y, z) return vector.offset(S, x, y + tread + 0.5, z) end

	local function place(shot)
		clear()
		local row = shot.row
		local c, sel = row.collision, row.selection
		if row.id == "nether_demon_boss" and (not shot.study or shot.study.clip == "plumb_drop") then
			-- A projecting shelf supports the feet. The plumb hangs clear of
			-- its edge so the camera sees the entire fall to the lower tread.
			tread = 4
			for x = -1, 1 do core.set_node(vector.offset(S, x, tread, 0), {name = "default:stone"}) end
		end
		local obj = assert(core.add_entity(rel(0, 0, 0), mod .. ":" .. row.id))
		obj:set_yaw(0)
		obj:set_properties({pointable = shot.pointed == true, mesh = shot.mesh or row.mesh})
		if shot.statues then
			core.set_node(vector.offset(S, -2, 1, 0), {name = mod .. ":statue"})
			core.set_node(vector.offset(S, 2, 1, 0), {name = mod .. ":statue_broken"})
		end
		local skin = shot.skin
		if shot.clip and shot.clip[1] == "paid" then skin = "grug_mobs_nether_boss_lit.png" end
		if skin then obj:set_properties({textures = {skin}}) end
		local player = core.get_player_by_name(NAME)
		local inv = player:get_inventory()
		for i = 1, player:hud_get_hotbar_itemcount() do
			inv:set_stack("main", i, shot.pointed and "" or (mod .. ":blind"))
		end
		if shot.clip then
			local clip = shot.clip
			obj:set_animation({x = clip[2], y = clip[3]}, clip[4], 0, clip[5])
			local range, fps, _, looping = obj:get_animation()
			assert(range.x == clip[2] and range.y == clip[3] and fps == clip[4] and looping == clip[5])
			core.after(0.25, function()
				if obj:get_pos() then obj:set_animation({x = shot.frame, y = shot.frame}, 0, 0, false) end
			end)
		else
			obj:set_animation({x = shot.frame, y = shot.frame}, 0, 0, false)
		end
		live[#live + 1] = obj
		for _, a in ipairs(shot.markers or {}) do
			local at = a[3]
			live[#live + 1] = core.add_entity(rel(at[1], at[2], at[3]), mod .. ":marker")
			log(("marker %s frame %d at object-local (%g, %g, %g)"):format(a[1], a[2], at[1], at[2], at[3]))
		end
		if shot.glass then
			local g = core.add_entity(rel((c[1] + c[4]) / 2, (c[2] + c[5]) / 2, (c[3] + c[6]) / 2), mod .. ":glass")
			g:set_properties({visual_size = {x = c[4] - c[1], y = c[5] - c[2], z = c[6] - c[3]}})
			live[#live + 1] = g
		end
		if shot.figure then
			-- The player model, one node behind the selection box's back edge
			-- (screen left in the profile, clear of the HUD's quest list).
			local own = player:get_properties()
			local at = rel(0, 0, sel[3] - 1)
			if shot.study then
				local a = math.rad(shot.view.azimuth)
				at = rel(-math.cos(a) * shot.study.figure_offset, 0, math.sin(a) * shot.study.figure_offset)
			end
			local f = assert(core.add_entity(at, mod .. ":figure"))
			f:set_properties({mesh = own.mesh, textures = own.textures, visual_size = own.visual_size})
			f:set_yaw(shot.study and 0 or 3 * math.pi / 2) -- facing +X, the camera
			f:set_animation({x = 0, y = 0}, 0, 0, false)
			live[#live + 1] = f
		end
		if shot.study then
			local function lamp(x, y, z, name, param2)
				local pos = vector.offset(S, x, y + tread, z)
				lights[#lights + 1] = {pos = pos, node = core.get_node(pos)}
				core.set_node(pos, {name = name, param2 = param2})
			end
			if shot.study.light == "Lava" then
				lamp(0, 0, 0, "grug_nether:lava")
				lamp(1, 0, 0, "grug_nether:lava")
			elseif shot.study.light == "Torch" then
				lamp(2, 1, 1, "default:torch", 1)
			else
				-- The closed cavern keeps only the faint glow of a floor cell.
				lamp(3, 0, 0, "grug_nether:glowing_brimstone")
			end
		elseif shot.torch then
			torch = vector.round(rel(sel[4] + 0.7, 0, (sel[3] + sel[6]) / 2 + 0.6))
			core.set_node(torch, {name = "default:torch", param2 = 1})
		end
		local got = obj:get_properties()
		assert(got.mesh == (shot.mesh or row.mesh) and got.textures[1] == (skin or row.texture))
		assert(got.selectionbox.rotate and got.visual_size.x == 1 and got.visual_size.y == 1)
		for i = 1, 6 do
			assert(math.abs(got.collisionbox[i] - c[i]) < 0.0001)
			assert(math.abs(got.selectionbox[i] - sel[i]) < 0.0001)
		end
		local range, speed = obj:get_animation()
		log(("placed %s: mesh %s texture %s frame %d..%d speed %g yaw %g%s"):format(shot.name, got.mesh,
			got.textures[1], range.x, range.y, speed, obj:get_yaw(), torch and (" torch "
			.. core.pos_to_string(torch) .. " light " .. tostring(core.get_node_light(
			vector.round(rel(0, 0.5, 0))))) or ""))
	end

	-- The camera eye on the orbit around the selection box's centre.
	local function aim(player, shot)
		local sel, v = shot.row.selection, shot.view
		local plumb = shot.name:find("plumb_", 1, true)
		local dy = plumb and -1.5 or 0
		local target = rel((sel[1] + sel[4]) / 2, (v.height or sel[5]) * 0.42 + dy, (sel[3] + sel[6]) / 2)
		local a, e = math.rad(v.azimuth), math.rad(v.elevation)
		local distance = v.distance + (plumb and 3 or 0)
		if shot.study then
			local st = shot.study
			local offset = st.figure_offset > 0 and 0.46 or 0
			target = rel(st.target_x - offset * math.cos(a), st.target_y, st.target_z + offset * math.sin(a))
			distance = st.distance
		end
		local cam = vector.offset(target, distance * math.sin(a) * math.cos(e),
			distance * math.sin(e), distance * math.cos(a) * math.cos(e))
		player:set_pos(vector.offset(cam, 0, -eye, 0))
		player:set_look_horizontal(math.atan2(math.sin(a), -math.cos(a)))
		player:set_look_vertical(e)
	end

	core.register_globalstep(function(dtime)
		state.clock = state.clock + dtime
		if state.clock < 0.2 then return end
		local step = state.clock
		state.clock = 0
		local player = core.get_player_by_name(NAME)
		if not player then return end
		if state.phase == "wait" then
			if not grug_core.world_preparation_status().ready then return end
			if player:get_meta():get_string("grug_classes:arriving") ~= "" then return end
			if not grug_classes.get_class(player) then
				submit(player, {faction_accord = "Accord"})
				submit(player, {race_human = "Human"})
				submit(player, {class_warrior = "Warrior"})
				submit(player, {create_character = "Create"})
				return
			end
			core.close_formspec(NAME, "")
			player:set_physics_override({gravity = 0, speed = 0, jump = 0})
			player:set_armor_groups({immortal = 1})
			player:get_inventory():set_list("main", {})
			player:set_fov(45)
			player:hud_set_flags({hotbar = false, healthbar = false, crosshair = false,
				wielditem = false, breathbar = false, minimap = false, minimap_radar = false})
			-- A low lens with the player's feet still clear of the solid studio floor.
			if dead_poses then player:set_properties({eye_height = 0.12}) end
			eye = player:get_properties().eye_height
			local at = vector.round(player:get_pos())
			log("character complete at " .. core.pos_to_string(at) .. " eye " .. eye)
			S = vector.offset(at, 0, 40, 0)
			state.phase = "emerge"
			core.emerge_area(vector.offset(S, -20, -16, -20), vector.offset(S, 20, 16, 20),
				function(_, _, remaining)
					if remaining > 0 then return end
					core.after(0, function()
						build_studio()
						log("studio at " .. core.pos_to_string(S) .. ", " .. #shots .. " shots")
						state.phase, state.shot, state.waited, state.logged = "shoot", 1, 0, false
						log("READY")
					end)
				end)
		elseif state.phase == "shoot" then
			local shot = shots[state.shot]
			if not shot then
				state.phase = "done"
				clear()
				log("shutdown")
				core.request_shutdown("probe done", false, 0)
				return
			end
			core.set_timeofday(shot.night and 0 or 0.5)
			if state.waited == 0 then
				place(shot)
				if shot.study then player:set_fov(shot.study.fov) end
			end
			aim(player, shot)
			state.waited = state.waited + step
			-- The first shot and the first night shot wait for the media and
			-- for the sky to change.
			local first = state.shot == 1 or (shot.night and not shots[state.shot - 1].night)
			if not state.logged and state.waited >= SETTLE + (first and 4 or 0) then
				state.logged = true
				log("SHOT " .. shot.name)
			elseif state.logged and read_ack() == shot.name then
				state.shot = state.shot + 1
				state.waited, state.logged = 0, false
			end
		end
	end)
end
