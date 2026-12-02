-- Disposable engine probe (Round 89.2 lane MODELS): the three boss bodies in
-- the real client (tools/r892_models/capture.sh). Never shipped.
-- The driver (character creation, the SHOT / ack handshake) follows
-- tools/r89_halls' probe; the steps run in one coroutine.
--
-- r892models_mode = load: the load proof. One draft file (staged into this
-- probe's models/ by capture.sh) on a throwaway entity on a platform in the
-- open sky: a playing clip at two moments, then three held frames.
--
-- r892models_mode = proof: the pictures for the user. For each boss in turn a
-- run of his Expedition is prepared (nobody enters it, so no pack and no trap
-- wakes) and the camera stands in his room. The REAL registered boss
-- (grug_mobs:<boss>) is spawned at his marker and given his body from
-- grug_mobs.boss_bodies at runtime, as wave 2's definitions will carry it
-- (mesh, textures, the boxes and the visual size as the normal tier's base,
-- the animation table, `_grug_no_tint`), then made an elite through
-- levels.lua (set_tier, ensure_init): the elite scale, its room check and
-- the nametag are the game's own. Its step is stopped, so only the probe
-- animates it. A player figure (the camera player's own model and skin)
-- stands beside it; the crosshair points at the body, so the client draws
-- its selection box. Shots: front, three-quarter and side; the elite tier's
-- gold tint for comparison; every clip of the body at three moments, each a
-- held frame at the table's speed (frame = first + speed * t); Duewarden's
-- three heat textures. BODY lines log the live properties.

local P = "[r892models] "
local NAME = "grugcap"
local MOD = core.get_current_modname()
local SETTLE = tonumber(core.settings:get("r892models_settle") or "") or 4
local MODE = core.settings:get("r892models_mode") or "load"

local function log(msg) core.log("action", P .. msg) end

local function read_ack()
	local file = io.open(core.get_worldpath() .. "/r892models_ack", "r")
	if not file then return "" end
	local text = file:read("*l") or ""
	file:close()
	return text
end

local function submit(player, formname, fields)
	for _, fn in ipairs(core.registered_on_player_receive_fields) do
		if fn(player, formname, fields) then return end
	end
end

-- coroutine helpers
local function sleep(seconds)
	local t = 0
	while t < seconds do t = t + coroutine.yield() end
end
local function shot(name)
	log("SHOT " .. name)
	while read_ack() ~= name do coroutine.yield() end
end

local function eye_height(player)
	return grug_core.player_body(player).eye_height or 1.47
end
local function look_at(player, eye, to)
	local dx, dy, dz = to.x - eye.x, to.y - eye.y, to.z - eye.z
	player:set_look_horizontal(math.atan2(-dx, dz))
	player:set_look_vertical(math.atan2(-dy, math.sqrt(dx * dx + dz * dz)))
end
local function view(player, eye, to)
	player:set_pos(vector.offset(eye, 0, -eye_height(player), 0))
	look_at(player, eye, to)
end
local function still(player)
	player:set_physics_override({gravity = 0, speed = 0, jump = 0})
	local v = player:get_velocity()
	if v then player:add_velocity(vector.multiply(v, -1)) end
end
local function emerge(minp, maxp)
	local done = false
	core.emerge_area(minp, maxp, function(_, _, remaining) if remaining == 0 then done = true end end)
	while not done do coroutine.yield() end
end

-- The load proof's throwaway body: the draft file as it is, at size 1.
core.register_entity(MOD .. ":draft", {
	initial_properties = {
		visual = "mesh", mesh = MOD .. "_mantle.b3d",
		textures = {MOD .. "_materials.png"},
		visual_size = {x = 1, y = 1},
		physical = false, pointable = true, static_save = false,
		collisionbox = {-0.99, 0, -1.87, 0.99, 2.06, 1.87},
		selectionbox = {-0.99, 0, -1.87, 0.99, 2.06, 1.87},
	},
})

local function load_proof(player)
	local base = vector.new(0, 160, 0)
	emerge(vector.offset(base, -24, -8, -24), vector.offset(base, 24, 16, 24))
	for x = -6, 6 do
		for z = -6, 10 do
			core.set_node(vector.offset(base, x, -1, z), {name = "default:stone"})
		end
	end
	view(player, vector.offset(base, 4.5, 2.2, 5.5), vector.offset(base, 0, 1, 0))
	sleep(SETTLE + 2)
	local obj = core.add_entity(base, MOD .. ":draft")
	obj:set_yaw(math.pi * 0.25)
	-- Stamp, the engine frames of clips.json, at the draft's 18 fps
	obj:set_animation({x = 84, y = 105}, 18, 0, true)
	sleep(SETTLE)
	shot("load_stamp_playing_a")
	sleep(0.45)
	shot("load_stamp_playing_b")
	-- held frames: the stand's first, the stamp's held warning, the roll's half turn
	for _, frame in ipairs({0, 97, 136}) do
		obj:set_animation({x = frame, y = frame}, 0, 0, false)
		sleep(SETTLE)
		shot("load_frame_" .. frame)
	end
	local props = obj:get_properties()
	log(("LOAD mesh %s visual %s size %.2f"):format(props.mesh, props.visual, props.visual_size.x))
	obj:remove()
	log("RESULT PASS load (read the pictures and client.log)")
end

-- ---- proof -----------------------------------------------------------------------------

-- A pointer with a long reach, so the client points (and boxes) the body from afar.
core.register_tool(MOD .. ":pointer", {
	description = "Probe pointer", inventory_image = "default_stick.png", range = 30,
})

-- The player figure: the camera player's own model and skin, standing.
core.register_entity(MOD .. ":figure", {
	initial_properties = {visual = "mesh", physical = false, pointable = false, static_save = false},
})

local E = grug_expeditions
local BOSSES = {
	{boss = "flintback", expedition = "stilled_seam"},
	{boss = "auditor_nemm", expedition = "second_shift"},
	{boss = "duewarden", expedition = "last_mint"},
}
-- the clips shown, mobs_redo's names first
local BASIC = {{"walk", "walk"}, {"attack", "punch"}, {"die", "die"}}
local MOMENTS = {1 / 3, 2 / 3, 1}

local function fmt_box(b)
	local parts = {}
	for i = 1, 6 do parts[i] = ("%.3f"):format(b[i]) end
	return "{" .. table.concat(parts, ", ") .. (b.rotate and ", rotate" or "") .. "}"
end

local function walkable(pos)
	local def = core.registered_nodes[core.get_node(pos).name]
	return def == nil or def.walkable ~= false
end
-- The feet height of the floor in the column (x, z) near y, with two free nodes over it.
local function floor_at(x, y, z)
	for fy = math.floor(y + 0.5) + 3, math.floor(y + 0.5) - 4, -1 do
		if walkable({x = x, y = fy - 1, z = z}) and not walkable({x = x, y = fy, z = z})
				and not walkable({x = x, y = fy + 1, z = z}) then
			return fy - 0.5
		end
	end
end
local function yaw_to(from, to) return math.atan2(-(to.x - from.x), to.z - from.z) end

-- The camera's place in the room: from the marker towards the room's middle (then
-- turned step by step), on the floor, with the body's middle in sight.
local function camera(marker, centre, mid)
	local base = math.atan2(centre.z - marker.z, centre.x - marker.x)
	for _, turn in ipairs({0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180}) do
		local a = base + math.rad(turn)
		for _, d in ipairs({6.5, 6, 5.5, 5, 7, 8}) do
			local x, z = math.floor(marker.x + d * math.cos(a) + 0.5), math.floor(marker.z + d * math.sin(a) + 0.5)
			local feet = floor_at(x, marker.y, z)
			if feet then
				local eye = vector.new(x, feet + 2.4, z)
				if core.line_of_sight(eye, mid) then return eye, feet end
			end
		end
	end
end

local function freeze(obj)
	local ent = obj and obj:get_luaentity()
	if not ent then return end
	ent.on_step = function() end
	obj:set_velocity({x = 0, y = 0, z = 0})
	obj:set_acceleration({x = 0, y = 0, z = 0})
end

-- The real boss with his new body, made an elite by the game's own tier code.
local function spawn_body(boss, pos, level, tint)
	local body = grug_mobs.boss_bodies[boss]
	local obj = core.add_entity(pos, "grug_mobs:" .. boss, core.serialize({_grug_spawn_level = level}))
	local ent = obj and obj:get_luaentity()
	if not ent then return nil end
	freeze(obj)
	ent.animation = table.copy(body.animation)
	ent.base_size = table.copy(body.visual_size)
	ent.base_colbox = table.copy(body.collisionbox)
	ent.base_selbox = table.copy(body.selectionbox)
	ent.base_texture = table.copy(body.textures)
	ent.textures = table.copy(body.textures)
	ent._grug_base_texture = nil
	ent._grug_no_tint = not tint and body.no_tint or nil
	ent._grug_visual_tier, ent._grug_visual_scale = "normal", 1
	obj:set_properties({mesh = body.mesh, textures = table.copy(body.textures),
		visual_size = table.copy(body.visual_size), collisionbox = table.copy(body.collisionbox),
		selectionbox = table.copy(body.selectionbox)})
	ent._grug_cbox = mobs.grug_obstacle.physics_box(table.copy(body.collisionbox), ent)
	grug_core.sync_tag_carrier_box(obj)
	grug_mobs.set_tier(ent, "elite")
	grug_mobs.ensure_init(ent)
	grug_mobs.place_on_ground(obj, pos)
	return obj, ent
end

local function hold(obj, frame)
	obj:set_animation({x = frame, y = frame}, 0, 0, false)
end

local function clear_hud(player)
	player:hud_set_flags({hotbar = false, healthbar = false, breathbar = false, wielditem = false,
		minimap = false, minimap_radar = false, chat = false})
	for id = 0, 400 do
		if player:hud_get(id) then player:hud_remove(id) end
	end
end

local function boss_room(player, row)
	local boss, id = row.boss, row.expedition
	local run, why = E.create(player, id, 0)
	if not run then
		log("RESULT FAIL no run of " .. id .. ": " .. tostring(why))
		return
	end
	while run.state == "preparing" do coroutine.yield() end
	local marker
	for _, enc in ipairs(run.encounters) do
		if enc.tier == "boss" then marker = enc.pos end
	end
	local a, b = run.places.boss_room_min, run.places.boss_room_max
	local centre = vector.new((a.x + b.x) / 2, marker.y, (a.z + b.z) / 2)
	local body = grug_mobs.boss_bodies[boss]
	local height = body.selectionbox[5] / body.visual_size.y
	local feet = vector.new(marker.x, floor_at(marker.x, marker.y, marker.z) or marker.y - 0.5, marker.z)
	local mid = vector.offset(feet, 0, height / 2, 0)
	local eye = camera(marker, centre, mid)
	if not eye then
		log("RESULT FAIL " .. boss .. ": no camera place in his room")
		E.end_run(run, "probe")
		return
	end
	-- stand in the room first: the client loads its blocks
	view(player, eye, mid)
	clear_hud(player)
	sleep(SETTLE + 6)
	local face = yaw_to(feet, eye)
	-- the figure beside him, to the camera's right, a node clear of his widest side
	local right = vector.new(math.cos(face), 0, math.sin(face))
	local half = math.max(-body.selectionbox[1], body.selectionbox[4]) / body.visual_size.x
	local figure_pos
	for _, side in ipairs({1, -1}) do
		local p = vector.add(feet, vector.multiply(right, side * (half + 1.1)))
		local fy = floor_at(math.floor(p.x + 0.5), p.y, math.floor(p.z + 0.5))
		if fy and not figure_pos then figure_pos = vector.new(p.x, fy, p.z) end
	end
	local figure
	if figure_pos then
		figure = core.add_entity(figure_pos, MOD .. ":figure")
		local props = player:get_properties()
		figure:set_properties({mesh = props.mesh, textures = props.textures, visual_size = props.visual_size})
		local range, speed = player:get_animation()
		figure:set_animation(range or {x = 0, y = 79}, speed or 30, 0, true)
		figure:set_yaw(yaw_to(figure_pos, eye))
	end
	local level = run.level
	-- the elite tier's tint, for comparison
	local tinted = spawn_body(boss, feet, level, true)
	if tinted then
		tinted:set_yaw(face + math.rad(35))
		hold(tinted, 0)
		sleep(SETTLE)
		shot(boss .. "_tinted")
		tinted:remove()
	end
	local obj, ent = spawn_body(boss, feet, level, false)
	if not obj then
		log("RESULT FAIL " .. boss .. ": the body did not spawn")
		E.end_run(run, "probe")
		return
	end
	local props = obj:get_properties()
	log(("BODY %s run %s level %d marker %d,%d,%d room %d..%d x %d..%d tier %s scale %s"):format(boss, id, level,
		marker.x, marker.y, marker.z, math.min(a.x, b.x), math.max(a.x, b.x), math.min(a.z, b.z),
		math.max(a.z, b.z), tostring(ent._grug_tier), tostring(ent._grug_visual_scale)))
	log(("BODY %s mesh %s textures %s visual %.3f x %.3f"):format(boss, props.mesh,
		table.concat(props.textures, " "), props.visual_size.x, props.visual_size.y))
	log(("BODY %s collisionbox %s selectionbox %s"):format(boss, fmt_box(props.collisionbox),
		fmt_box(props.selectionbox)))
	log(("BODY %s camera %.1f,%.1f,%.1f light at the body %s, at the camera %s"):format(boss, eye.x, eye.y,
		eye.z, tostring(core.get_node_light(vector.offset(feet, 0, 1, 0))), tostring(core.get_node_light(eye))))
	-- the views, standing (frame 0)
	for _, v in ipairs({{"front", 0}, {"quarter", 35}, {"side", 90}}) do
		obj:set_yaw(face + math.rad(v[2]))
		hold(obj, 0)
		sleep(SETTLE)
		shot(boss .. "_" .. v[1])
	end
	-- every clip at three moments, at the table's speed, three-quarter view
	obj:set_yaw(face + math.rad(35))
	local clips = {}
	for _, c in ipairs(BASIC) do
		local an = body.animation
		clips[#clips + 1] = {c[1], an[c[2] .. "_start"], an[c[2] .. "_end"], an[c[2] .. "_speed"]}
	end
	local names = {}
	for name in pairs(body.clips) do names[#names + 1] = name end
	table.sort(names, function(x, y) return body.clips[x].frames.x < body.clips[y].frames.x end)
	for _, name in ipairs(names) do
		local c = body.clips[name]
		clips[#clips + 1] = {name, c.frames.x, c.frames.y, c.speed}
	end
	for _, c in ipairs(clips) do
		local name, first, last, speed = c[1], c[2], c[3], c[4]
		for i, k in ipairs(MOMENTS) do
			local frame = first + math.floor((last - first) * k + 0.5)
			hold(obj, frame)
			sleep(SETTLE)
			log(("CLIP %s %s %d frame %d at %.2f s of %.2f s (%d fps)"):format(boss, name, i, frame,
				(frame - first) / speed, (last - first) / speed, speed))
			shot(boss .. "_clip_" .. name .. "_" .. i)
		end
	end
	if body.heat_textures then
		obj:set_yaw(face)
		hold(obj, 0)
		for i, tex in ipairs(body.heat_textures) do
			obj:set_properties({textures = {tex}})
			sleep(SETTLE)
			shot(boss .. "_heat_" .. (i - 1))
		end
	end
	obj:remove()
	if figure then figure:remove() end
	E.end_run(run, "probe")
end

local function proof(player)
	grug_xp.set_xp(player, grug_xp.xp_for_level(69))
	player:set_wielded_item(ItemStack(MOD .. ":pointer"))
	log("BODY wielding " .. player:get_wielded_item():get_name())
	for _, row in ipairs(BOSSES) do boss_room(player, row) end
	log("RESULT PASS proof (read the pictures and the BODY lines)")
end

local function main(player)
	core.set_timeofday(0.5)
	still(player)
	player:hud_set_flags({hotbar = false, healthbar = false, breathbar = false, wielditem = false,
		minimap = false, minimap_radar = false, chat = false})
	if MODE == "load" then
		load_proof(player)
	else
		proof(player)
	end
end

local state = {phase = "wait", clock = 0}
local co
core.register_globalstep(function(dtime)
	if state.phase == "run" then
		local player = core.get_player_by_name(NAME)
		if not player then return end
		local ok, err = coroutine.resume(co, dtime)
		if not ok then
			log("RESULT FAIL error " .. tostring(err))
			state.phase = "done"
		elseif coroutine.status(co) == "dead" then
			state.phase = "done"
		end
		if state.phase == "done" then
			log("shutdown")
			core.request_shutdown("probe done", false, 0)
		end
		return
	end
	if state.phase ~= "wait" then return end
	state.clock = state.clock + dtime
	if state.clock < 0.5 then return end
	state.clock = 0
	local player = core.get_player_by_name(NAME)
	if not player then return end
	if not grug_core.world_preparation_status().ready then return end
	if player:get_meta():get_string("grug_classes:arriving") ~= "" then return end
	if not grug_classes.get_class(player) then
		submit(player, "", {faction_accord = "Accord"})
		submit(player, "", {race_human = "Human"})
		submit(player, "", {class_warrior = "Warrior"})
		submit(player, "", {create_character = "Create"})
		return
	end
	core.close_formspec(NAME, "")
	grug_xp.set_xp(player, grug_xp.xp_for_level(20))
	log("READY")
	co = coroutine.create(function() main(player) end)
	state.phase = "run"
	coroutine.resume(co, 0)
end)
