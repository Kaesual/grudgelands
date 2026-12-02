-- Graphical receipt of the three Nether meshes (Round 90 lane MODEL), for
-- tools/r90_model/capture.sh. Loaded by init.lua only when the staged copy of
-- this probe carries the empty marker file `capture_studio`; never shipped.
-- The driver (character creation, the SHOT / ack handshake) is
-- tools/r54_model's.
--
-- After the character is made the probe builds a checkered floor 40 nodes
-- above the player (one node per square) and, one creature at a time at the
-- studio origin with yaw 0 (the mesh's front is +Z):
--   <id>_<clip>        the clip frozen on its key pose (the catalog's still),
--                      daylight, three-quarter front view from the +X side;
--   <id>_front         stand, straight from the front (+Z): the mouth must
--                      face the camera;
--   <id>_anchor[_eggs] the handover's attach frame with a magenta marker at
--                      each published object-local anchor position;
--   <id>_scale         stand in profile from +X, the collision box drawn as
--                      a glass cube, the player model beside it and the
--                      selection box shown by pointing at the creature;
--   <id>_night_<clip>  midnight with a floor torch beside the creature.
-- Each shot logs "SHOT <name>" once it has settled; capture.sh answers by
-- writing the name into <world>/r90model_ack.
local P = "[r90_model] "
local NAME = "grugcap"
local preview = core.settings:get("r90model_skin") or ""
local SETTLE = tonumber(core.settings:get("r90model_settle") or "") or 2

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
	local spec = {
		nether_worm = {distance = 4.2, night = {"stand", "attack"}},
		nether_imp = {distance = 2.4, night = {"stand", "fuse_warn"}},
		nether_worm_boss = {distance = 6.6, night = {"stand", "attack"}},
	}
	local shots = {}
	local function add(row, name, frame, view, extra)
		local s = extra or {}
		s.row, s.name, s.frame, s.view = row, row.id .. "_" .. name, frame, view
		shots[#shots + 1] = s
	end
	local night = {}
	for _, row in ipairs(cast) do
		local d = spec[row.id].distance
		local stills = {}
		for _, clip in ipairs(row.clips) do
			stills[clip[1]] = clip[6]
			add(row, clip[1], clip[6], {azimuth = 35, elevation = 14, distance = d})
		end
		add(row, "front", stills.stand, {azimuth = 0, elevation = 8, distance = d})
		local by_frame = {}
		for _, a in ipairs(row.anchors) do
			by_frame[a[2]] = by_frame[a[2]] or {}
			table.insert(by_frame[a[2]], a)
		end
		local frames = {}
		for f in pairs(by_frame) do frames[#frames + 1] = f end
		table.sort(frames)
		for i, f in ipairs(frames) do
			add(row, i == 1 and "anchor" or "anchor_eggs", f,
				{azimuth = 30, elevation = 12, distance = d * 0.85}, {markers = by_frame[f]})
		end
		add(row, "scale", stills.stand, {azimuth = 90, elevation = 6, distance = math.max(d * 1.15, 4.2),
			height = math.max(row.selection[5], 1.9)},
			{glass = true, figure = true, pointed = true})
		for _, clip in ipairs(spec[row.id].night) do
			night[#night + 1] = {row, "night_" .. clip, stills[clip],
				{azimuth = 35, elevation = 14, distance = d}, {night = true, torch = true}}
		end
	end
	for _, n in ipairs(night) do add(n[1], n[2], n[3], n[4], n[5]) end

	local S, eye
	local state = {phase = "wait", clock = 0}

	local function submit(player, fields)
		for _, fn in ipairs(core.registered_on_player_receive_fields) do
			if fn(player, "", fields) then return end
		end
	end

	local function read_ack()
		local file = io.open(core.get_worldpath() .. "/r90model_ack", "r")
		if not file then return "" end
		local text = file:read("*l") or ""
		file:close()
		return text
	end

	-- A floor x/z -12..12, its top at y 0.5 relative to S, in one-node squares.
	local function build_studio()
		local minp, maxp = vector.offset(S, -14, -2, -14), vector.offset(S, 14, 12, 14)
		local vm = core.get_voxel_manip()
		local emin, emax = vm:read_from_map(minp, maxp)
		local area = VoxelArea(emin, emax)
		local data = vm:get_data()
		local cid = core.get_content_id
		local air, light, dark = cid("air"), cid("default:silver_sandstone"), cid("default:stone")
		for z = minp.z, maxp.z do
			for y = minp.y, maxp.y do
				for x = minp.x, maxp.x do
					local rx, ry, rz = x - S.x, y - S.y, z - S.z
					local id = air
					if math.abs(rx) <= 12 and math.abs(rz) <= 12 and ry <= 0 and ry >= -1 then
						id = (rx + rz) % 2 == 0 and light or dark
					end
					data[area:index(x, y, z)] = id
				end
			end
		end
		vm:set_data(data)
		vm:write_to_map(true)
	end

	local live, torch = {}, nil
	local function clear()
		for _, obj in ipairs(live) do
			if obj:get_pos() then obj:remove() end
		end
		live = {}
		if torch then core.remove_node(torch) torch = nil end
	end

	local function rel(x, y, z) return vector.offset(S, x, y + 0.5, z) end

	local function place(shot)
		clear()
		local row = shot.row
		local c, sel = row.collision, row.selection
		local obj = assert(core.add_entity(rel(0, 0, 0), mod .. ":" .. row.id))
		obj:set_yaw(0)
		obj:set_properties({pointable = shot.pointed == true})
		if preview ~= "" and row.id ~= "nether_imp" then
			obj:set_properties({textures = {preview}})
		end
		local player = core.get_player_by_name(NAME)
		local inv = player:get_inventory()
		for i = 1, player:hud_get_hotbar_itemcount() do
			inv:set_stack("main", i, shot.pointed and "" or (mod .. ":blind"))
		end
		obj:set_animation({x = shot.frame, y = shot.frame}, 0, 0, false)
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
			local f = core.add_entity(rel(0, 0, sel[3] - 1), mod .. ":figure")
			f:set_properties({mesh = own.mesh, textures = own.textures, visual_size = own.visual_size})
			f:set_yaw(3 * math.pi / 2) -- facing +X, the camera
			f:set_animation({x = 0, y = 0}, 0, 0, false)
			live[#live + 1] = f
		end
		if shot.torch then
			torch = vector.round(rel(sel[4] + 0.7, 0, (sel[3] + sel[6]) / 2 + 0.6))
			core.set_node(torch, {name = "default:torch", param2 = 1})
		end
		local got = obj:get_properties()
		local range, speed = obj:get_animation()
		log(("placed %s: mesh %s texture %s frame %d..%d speed %g yaw %g%s"):format(shot.name, got.mesh,
			got.textures[1], range.x, range.y, speed, obj:get_yaw(), torch and (" torch "
			.. core.pos_to_string(torch) .. " light " .. tostring(core.get_node_light(
			vector.round(rel(0, 0.5, 0))))) or ""))
	end

	-- The camera eye on the orbit around the selection box's centre.
	local function aim(player, shot)
		local sel, v = shot.row.selection, shot.view
		local target = rel((sel[1] + sel[4]) / 2, (v.height or sel[5]) * 0.42, (sel[3] + sel[6]) / 2)
		local a, e = math.rad(v.azimuth), math.rad(v.elevation)
		local cam = vector.offset(target, v.distance * math.sin(a) * math.cos(e),
			v.distance * math.sin(e), v.distance * math.cos(a) * math.cos(e))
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
			if state.waited == 0 then place(shot) end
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
