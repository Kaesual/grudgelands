local ENTITY_NAME = "grug_mounts:mount"
local VISUAL_NAME = "grug_mounts:mount_visual"
local STATUS_ID = "mount"
local WARNING_INTERVAL = 1
-- Boats (docs/design/boats.md): the water-contact check runs once per second
-- (ruling 8); a boat is summoned only by a player whose feet are in the top
-- SURFACE_DEPTH + 1 water nodes (0.45.1: at the surface, never pulled up from
-- the depth); a boat answers input at this many times its speed per second
-- (full speed in 2/3 s).
local WATER_CHECK_INTERVAL = 1
local SURFACE_DEPTH = 1
local BOAT_RESPONSE = 1.5
local LANDING_RADIUS = 2
-- Ride sounds (Round 45 PT6): a ground mount's gallop pauses once the mount
-- has been off the ground this long (a jump, a fall deeper than about two
-- nodes). A step down a slope (0.32 s for one node) keeps the gallop going.
local AIRBORNE_PAUSE = 0.5
-- A ground mount falls with the player's gravity (Round 56 ruling 4): the
-- engine's player gravity is 2 x movement_gravity x the gravity override
-- (clientenvironment.cpp:133); the game keeps movement_gravity at 9.81 and
-- an active player's override at 1.
local MOUNT_GRAVITY = 19.62
-- The jump (ruling 5): 9.3 nodes/s lifts the mount's box 9.3^2 / (2 x 19.62)
-- = 2.2 nodes, just over a 2-node step (the box bottom is its feet).
local JUMP_SPEED = 9.3
-- Fall damage of a ground mount's rider (Round 45 PT6, Round 56 ruling 6):
-- the engine's own player rule (clientenvironment.cpp, which an attached
-- player never runs) on the drop less FALL_ALLOWANCE nodes: the impact speed
-- of that height at MOUNT_GRAVITY, times the fall_damage_add_percent factor,
-- minus a 14 nodes/s tolerance, is the damage. The rule reads the height,
-- which the mount's own fall at the same gravity matches.
local FALL_ALLOWANCE = 5
-- Water is for boats (Round 45 PT6): a riding or flying mount ends where it
-- enters a liquid (water or lava), and none is summoned there; a ground
-- mount is summoned only by a player standing on solid ground.
local WATER_DISMOUNT = "Mounts cannot enter water."
local LAVA_DISMOUNT = "Mounts cannot enter lava."
local WATER_REFUSAL = "Only boats can be summoned in water."
local LAVA_REFUSAL = "Mounts cannot be summoned in lava."
local GROUND_REFUSAL = "Stand on solid ground to summon this mount."
local FLYER_ROOM_REFUSAL = "There is not enough room here for a flying mount."
local FALL_TOLERANCE = 14
-- The camera (2026-10-27): mounting switches the rider to third person,
-- dismounting back to first; F7 stays free during the ride. The switch is a
-- forced mode released after this many seconds: a release sent in the same
-- step can reach the client in the same frame, which then sees only the
-- release and switches nothing (game.cpp Game::updateCameraMode).
local CAMERA_RELEASE_DELAY = 1
-- The warning band (fix 0.53.1: 40 nodes, catalog.lua WARNING_WIDTH).
local WARNING_DISTANCES = {1, 2, 4, 8, 16, 32, grug_mounts.WARNING_WIDTH}
local WARNING_DIRECTIONS = {}
for index = 0, 15 do
	local angle = index * math.pi / 8
	WARNING_DIRECTIONS[#WARNING_DIRECTIONS + 1] = {
		x = math.cos(angle), z = math.sin(angle),
	}
end
local active = {}
local activating_players = {}
-- The latest camera switch per player; a newer one (a tier change dismounts
-- and mounts in one step) supersedes an older one's release.
local camera_switches = {}
local camera_serial = 0

grug_mounts.active = active

local function valid_player(player)
	return player and player.is_player and player:is_player()
end

function grug_mounts.is_mounted(player)
	return valid_player(player) and active[player:get_player_name()] ~= nil
end

-- True while the player sits on a flying mount (the minimap's no-fly
-- overlay, grug_map minimap.lua, asks this every step: one table read).
function grug_mounts.is_flying(player)
	local record = valid_player(player) and active[player:get_player_name()]
	return record and record.flying or false
end

local function position_node(pos)
	return {x = math.floor(pos.x + 0.5), y = math.floor(pos.y + 0.5),
		z = math.floor(pos.z + 0.5)}
end

local function free_dismount_pos(pos)
	local offsets = {
		{x = 1, y = 0, z = 0}, {x = -1, y = 0, z = 0},
		{x = 0, y = 0, z = 1}, {x = 0, y = 0, z = -1},
		{x = 1, y = 1, z = 0}, {x = -1, y = 1, z = 0},
		{x = 0, y = 1, z = 1}, {x = 0, y = 1, z = -1},
	}
	for _, offset in ipairs(offsets) do
		local candidate = vector.add(pos, offset)
		local node = core.get_node_or_nil(position_node(candidate))
		local definition = node and core.registered_nodes[node.name]
		if definition and not definition.walkable and definition.liquidtype == "none" then
			candidate.y = candidate.y + 0.5
			return candidate
		end
	end
	return pos
end

local function is_water(pos)
	local node = core.get_node_or_nil(position_node(pos))
	return node ~= nil and core.get_item_group(node.name, "water") > 0
end

local function node_definition(pos)
	local node = core.get_node_or_nil(pos)
	return node and node.name ~= "ignore" and core.registered_nodes[node.name]
end

local function open_cell(pos)
	local definition = node_definition(pos)
	return definition and not definition.walkable and
		(definition.liquidtype or "none") == "none" and
		(definition.damage_per_second or 0) <= 0
end

-- The surface above a player whose feet are in water (ruling 5): the top of
-- the water column, with open space above it, the feet in its top node or
-- the one below (the surface at most 2 nodes over the feet: a swimmer at the
-- surface, a wader). nil and the refusal otherwise.
function grug_mounts.boat_surface(pos)
	if not is_water(pos) then
		return nil, "A boat can only be summoned while you stand or swim in water."
	end
	local top = position_node(pos)
	for _ = 0, SURFACE_DEPTH do
		local above = {x = top.x, y = top.y + 1, z = top.z}
		if not is_water(above) then
			local definition = node_definition(above)
			if not definition or definition.walkable then
				return nil, "There is no open water surface here."
			end
			-- Centred on the water node: the hull box stays inside its column.
			return {x = top.x, y = top.y + 0.5, z = top.z}
		end
		top = above
	end
	return nil, "Swim up to the surface to summon a boat."
end

local function sign(value)
	return value > 0 and 1 or (value < 0 and -1 or 0)
end

-- Disembarking: the nearest free land cell within LANDING_RADIUS of the boat
-- (feet on a solid, dry floor, two free cells), else the boat's own position
-- in the water. A cell two nodes out also needs the cell between it and the
-- boat open at its height, so a landing never crosses a one-node wall.
function grug_mounts.boat_landing(pos)
	local base = position_node(pos)
	local best, best_distance
	for dx = -LANDING_RADIUS, LANDING_RADIUS do
		for dz = -LANDING_RADIUS, LANDING_RADIUS do
			local distance = dx * dx + dz * dz
			if distance > 0 and (not best or distance < best_distance) then
				for dy = 0, 1 do
					local cell = {x = base.x + dx, y = base.y + dy, z = base.z + dz}
					local floor = node_definition({x = cell.x, y = cell.y - 1, z = cell.z})
					local way = true
					if math.max(math.abs(dx), math.abs(dz)) > 1 then
						local between = {x = cell.x - sign(dx), y = cell.y, z = cell.z - sign(dz)}
						way = open_cell(between) and
							open_cell({x = between.x, y = between.y + 1, z = between.z})
					end
					if way and floor and floor.walkable and (floor.liquidtype or "none") == "none" and
							open_cell(cell) and
							open_cell({x = cell.x, y = cell.y + 1, z = cell.z}) then
						best = {x = cell.x, y = cell.y - 0.5, z = cell.z}
						best_distance = distance
						break
					end
				end
			end
		end
	end
	return best or pos
end

local function remove_warning(player, record)
	if record and record.hud_id and valid_player(player) then
		player:hud_remove(record.hud_id)
	end
	if record then
		record.hud_id = nil
		record.warning_kind = nil
	end
end

local function switch_camera(player, mode)
	local name = player:get_player_name()
	camera_serial = camera_serial + 1
	local serial = camera_serial
	camera_switches[name] = serial
	player:set_camera({mode = mode})
	core.after(CAMERA_RELEASE_DELAY, function()
		if camera_switches[name] ~= serial then return end
		camera_switches[name] = nil
		local current = core.get_player_by_name(name)
		if current then current:set_camera({mode = "any"}) end
	end)
end

-- Mounting and dismounting re-ensure the rider's nametag carrier (Round 78
-- ruling 7, grug_factions). The check keeps loads of this file beside a
-- partial grug_factions (the mount fixtures' stubs) working.
local function ensure_tag(player)
	if grug_factions.refresh_player_tag then grug_factions.refresh_player_tag(player) end
end

local function restore_player(player, skip_animation)
	local name = player:get_player_name()
	player_api.player_attached[name] = false
	player:set_eye_offset({x = 0, y = 0, z = 0}, {x = 0, y = 0, z = 0})
	if not skip_animation then
		player_api.set_animation(player, "stand", 30)
	end
	if core.global_exists("grug_visuals") then
		grug_visuals.apply(player)
	else
		player:set_properties({visual_size = {x = 1, y = 1}})
	end
end

local function dismount(player, reason, hard, skip_animation, teardown)
	if not valid_player(player) then return false end
	local name = player:get_player_name()
	local record = active[name]
	if not record then return false end
	local object = record.object
	local pos = object and object:is_valid() and object:get_pos() or player:get_pos()
	active[name] = nil
	grug_core.clear_status(player, STATUS_ID)
	remove_warning(player, record)
	if object and object:is_valid() then
		local entity = object:get_luaentity()
		if entity then
			entity._grug_removing = true
			entity.driver = nil
			entity._grug_rider = nil
			-- The gallop or wing beat ends with the ride, not 2 s later.
			if entity._grug_ride_sound then
				grug_sounds.stop(entity._grug_ride_sound, object)
				entity._grug_ride_sound = nil
			end
		end
	end
	player:set_detach()
	-- Leave callbacks may run after player_api and grug_visuals have discarded
	-- their player records. Teardown owns attachment cleanup, not appearance.
	if teardown then
		player_api.player_attached[name] = nil
		player:set_eye_offset({x = 0, y = 0, z = 0}, {x = 0, y = 0, z = 0})
		camera_switches[name] = nil
	else
		restore_player(player, skip_animation)
		switch_camera(player, "first")
	end
	-- No velocity is subtracted after the detach: an attached player's client
	-- holds zero velocity (the engine nulls it every step while attached),
	-- while the server-side get_velocity() still carries the stale speed from
	-- before mounting, so cancelling it launched the rider (Round 28 ruling 16).
	if hard then
		if pos then player:set_pos(pos) end
	elseif pos and record.mode == "water" then
		player:set_pos(grug_mounts.boat_landing(pos))
	elseif pos then
		player:set_pos(free_dismount_pos(pos))
	end
	if object and object:is_valid() then object:remove() end
	if record.visual and record.visual:is_valid() then record.visual:remove() end
	-- The nametag is re-ensured (Round 78); a leaving player's goes with them.
	if not teardown then ensure_tag(player) end
	-- Mount notices go to the message feed (never chat), one keyed line.
	if reason and reason ~= "manual" then
		grug_core.feed(player, "notice", reason, "mount")
	end
	return true
end

function grug_mounts.dismount(player, reason, hard, skip_animation)
	return dismount(player, reason, hard, skip_animation, false)
end

-- The flight rule lives in flight.lua (grug_mounts.flight_rule), shared
-- with the minimap's no-fly overlay.
local column_flight_state = grug_mounts.column_flight_state

function grug_mounts.flight_state(player, pos)
	return column_flight_state(grug_factions.get_faction(player), pos.x, pos.z)
end

-- No mount or boat in an enemy town (Round 72 ruling 2.7): a start town or
-- capital city (its hard "town" footprint, grug_zones.hard_footprint_in) of
-- the other faction. The summon refusal and the per-step dismount ask
-- grug_mounts.enemy_town_at, for every tier. A town's faction is its
-- settlement's: the race of the settlement whose anchor lies in the
-- footprint (as grug_map location.lua finds a town), the race's faction from
-- the start identities. Built at the first question, after every settlement
-- is registered; without the world authority (a bare test world) there are
-- no towns. A town reaches down to UNDER_TOWN nodes below the ground of the
-- column (grug_core.depth_below_surface: the graded ground, or a water
-- surface): deeper, in a cave or a mine below it, riding is free (user ruling
-- 2026-11-08). The ground, not the anchor: a capital's outer districts and
-- wall stand on natural terrain well below its civic core (delta review).
local UNDER_TOWN = 16
local ENEMY_TOWN_REFUSAL = "Mounts and boats are forbidden in enemy towns."
local ENEMY_TOWN_DISMOUNT = "You entered an enemy town and were dismounted."
local town_factions

local function town_faction_table()
	if town_factions then return town_factions end
	town_factions = {}
	if not (grug_core.zone_authority_installed and grug_core.zone_authority_installed()) then
		return town_factions
	end
	local faction_of_race = {}
	for _, identity in ipairs(grug_core.start_identities()) do
		faction_of_race[identity.race_id] = identity.faction_id
	end
	for _, row in ipairs(grug_core.settlement_socket_settlements()) do
		local a = row.anchor
		local id, kind = grug_zones.hard_footprint_in(a.x, a.z, a.x, a.z)
		if kind == "town" and faction_of_race[row.race_id] then
			town_factions[id] = faction_of_race[row.race_id]
		end
	end
	return town_factions
end

-- Whether node (x, y, z) lies in a town of the other faction (its column
-- in the footprint, y not more than UNDER_TOWN below the column's ground;
-- without y the column alone); never for a character without a faction.
function grug_mounts.enemy_town_at(faction, x, z, y)
	if faction ~= "accord" and faction ~= "throng" then return false end
	local towns = town_faction_table()
	if next(towns) == nil then return false end
	local id = grug_zones.hard_footprint_in(x, z, x, z)
	local town = id and towns[id]
	if town == nil or town == faction then return false end
	local depth = y and grug_core.depth_below_surface and
		grug_core.depth_below_surface({x = x, y = y, z = z})
	return not (depth and depth > UNDER_TOWN)
end

-- No mount in the Nether (Round 90, plan section 3.2; grug_core.nether):
-- no riding and no flying mount below the border, both refused at the summon
-- and ended at the node change that reaches the band. A boat is no mount in
-- this sense: it crosses the Nether's poison water. The refusal and the
-- dismount line for a tier of `mode` ("land", "flight" or "water") at `pos`,
-- or nil. A fixture's stub grug_core without the zone has no Nether.
local NETHER_REFUSAL = "Mounts cannot be used in the Nether."
local NETHER_DISMOUNT = "You entered the Nether and were dismounted."

function grug_mounts.nether_refusal(mode, pos)
	local nether = grug_core.nether
	if mode == "water" or nether == nil or nether.place_at(pos) == nil then
		return nil
	end
	return NETHER_REFUSAL, NETHER_DISMOUNT
end

-- 16 directions x 7 distances; the rider's faction is read once per sweep
-- (Round 30, perf review #14).
function grug_mounts.warning_state(player, pos)
	local faction = grug_factions.get_faction(player)
	for _, distance in ipairs(WARNING_DISTANCES) do
		for _, direction in ipairs(WARNING_DIRECTIONS) do
			local legal, kind = column_flight_state(faction,
				pos.x + direction.x * distance, pos.z + direction.z * distance)
			if not legal then return kind end
		end
	end
	return nil
end

local function warning_text(kind)
	if kind == "ocean" then
		return ("Flight boundary: ocean within %d nodes"):format(grug_mounts.WARNING_WIDTH)
	end
	return ("Flight boundary: restricted territory within %d nodes"):format(
		grug_mounts.WARNING_WIDTH)
end

local function update_warning(player, record, kind)
	if not kind then
		remove_warning(player, record)
		return
	end
	local text = warning_text(kind)
	if not record.hud_id then
		-- Below the zone banner (grug_core.hud_layout.flight_warning_offset).
		local layout = grug_core.hud_layout
		record.hud_id = player:hud_add({
			hud_elem_type = "text",
			position = layout.anchors.flight_warning.position,
			offset = layout.flight_warning_offset(
				core.get_player_window_information(player:get_player_name())),
			alignment = {x = 0, y = 0},
			number = 0xffbf35,
			text = text,
			z_index = 80,
		})
	elseif record.warning_kind ~= kind then
		player:hud_change(record.hud_id, "text", text)
	end
	if record.warning_kind ~= kind then
		grug_core.feed(player, "notice", text .. ". Crossing dismounts immediately.", "mount")
	end
	record.warning_kind = kind
end

local function set_animation(self, name)
	if self._grug_animation == name or not self._grug_model.animation then return end
	-- A ridden-only clip (catalog `ride_<name>`) replaces the shared one.
	local clip = self._grug_model.animation["ride_" .. name] or self._grug_model.animation[name]
	local record = active[self._grug_owner]
	local visual = record and record.visual
	if visual and visual:is_valid() then
		visual:set_animation({x = clip[1], y = clip[2]}, clip[3], 0, true)
	end
	self._grug_animation = name
end

-- The ride sound (gallop, wing beats) plays while `moving` (grug_sounds'
-- interval paces it, one clip per stride sequence) and stops at once
-- otherwise. Read on the mount's own step: no extra timer.
local function ride_sound(self, event, moving)
	if moving then
		if grug_sounds.play(event, self.object) then self._grug_ride_sound = event end
	elseif self._grug_ride_sound then
		grug_sounds.stop(self._grug_ride_sound, self.object)
		self._grug_ride_sound = nil
	end
end

local function angle_delta(a, b)
	local delta = (a - b) % (math.pi * 2)
	if delta > math.pi then delta = delta - math.pi * 2 end
	return delta
end

-- The physical controller owns translation only. A player attached with zero
-- relative rotation keeps a stale rendered body yaw on the client even though
-- controller velocity already follows the camera. Put the requested yaw on the
-- rider attachment itself; the visible mount is the rider's child so both turn
-- together, in first person too (the child is forced visible there).
local function orient_rider(self, player, yaw)
	if self._grug_attach_yaw and
			math.abs(angle_delta(yaw, self._grug_attach_yaw)) < math.rad(0.5) then
		return
	end
	local model = self._grug_model
	local seat = model.attach_y * model.visual_size.y
	-- Free CAO yaw is negated by content_cao before scene rotation; attachment
	-- rotation is applied directly, so matching the same visible yaw needs -deg.
	player:set_attach(self.object, "", {x = 0, y = seat, z = 0},
		{x = 0, y = -math.deg(yaw), z = 0})
	self._grug_attach_yaw = yaw
end

-- Camera-relative horizontal input. Backpedalling keeps its existing 35%
-- speed, while strafing and forward travel use full speed. Normalizing the
-- requested direction prevents W+A/W+D from gaining diagonal speed.
local function horizontal_input(control, yaw)
	local forward = 0
	if control.up then forward = 1 elseif control.down then forward = -0.35 end
	local side = 0
	if control.right then side = 1 elseif control.left then side = -1 end
	local length = math.sqrt(forward * forward + side * side)
	if length == 0 then return 0, 0, 0 end
	local scale = math.max(math.abs(forward), math.abs(side))
	forward = forward / length
	side = side / length
	return -math.sin(yaw) * forward + math.cos(yaw) * side,
		math.cos(yaw) * forward + math.sin(yaw) * side, scale
end

-- The fall-damage factor of a landing: the floor node's and the rider's
-- `fall_damage_add_percent` (like the engine), nil for an immortal rider.
local function fall_factor(self, player, pos)
	local armor = player:get_armor_groups() or {}
	if (armor.immortal or 0) ~= 0 then return nil end
	local floor = node_definition(position_node({x = pos.x,
		y = pos.y + self._grug_model.collisionbox[2] - 0.1, z = pos.z}))
	local node_percent = floor and floor.groups and floor.groups.fall_damage_add_percent or 0
	return (1 + node_percent / 100) * (1 + (armor.fall_damage_add_percent or 0) / 100)
end

-- The rider's fall damage for a drop of `height` nodes, as the engine deals
-- it to a player falling FALL_ALLOWANCE nodes less: the native amount with
-- reason type "fall", which the shared fall modifier (grug_core/combat.lua)
-- scales to the HP pool (5 % per point) and which leaves the rider mounted
-- (the HP observer below). Returns true when damage was dealt.
local function fall_damage(self, player, pos, height)
	local factor = fall_factor(self, player, pos)
	if not factor or factor <= 0 or height <= FALL_ALLOWANCE then return false end
	local damage = math.floor(factor *
		math.sqrt(2 * MOUNT_GRAVITY * (height - FALL_ALLOWANCE)) - FALL_TOLERANCE + 0.5)
	local hp = player:get_hp()
	if damage <= 0 or hp <= 0 then return false end
	player:set_hp(hp - damage, {type = "fall"})
	return true
end

local function in_liquid(pos)
	local inside = node_definition(position_node(pos))
	return inside and (inside.liquidtype or "none") ~= "none"
end

-- The fall: the peak height while the mount is off the ground (a liquid
-- breaks the fall, as it slows a swimmer: the peak follows the mount down
-- through it), the drop below it on landing. A landing in a liquid is no
-- drop at all, however fast the fall was (a pool floor reached between two
-- steps; water already ends the ride in on_step). A new mount starts without
-- a peak. Returns the drop on the step the mount lands.
local function track_fall(self, moveresult, pos)
	if not moveresult or moveresult.touching_ground then
		local peak = self._grug_fall_peak
		self._grug_fall_peak = nil
		if not peak or in_liquid(pos) then return nil end
		return peak - pos.y
	end
	if not self._grug_fall_peak or pos.y > self._grug_fall_peak or in_liquid(pos) then
		self._grug_fall_peak = pos.y
	end
	return nil
end

local function land_step(self, control, yaw, dtime, moveresult)
	local tier = grug_mounts.TIERS[self._grug_tier]
	local velocity = self.object:get_velocity() or {x = 0, y = 0, z = 0}
	local input_x, input_z, input_scale = horizontal_input(control, yaw)
	local target = tier.speed * input_scale
	local rate = tier.speed * 5 * dtime
	local horizontal = math.sqrt(velocity.x * velocity.x + velocity.z * velocity.z)
	if horizontal < target then horizontal = math.min(target, horizontal + rate)
	elseif horizontal > target then horizontal = math.max(target, horizontal - rate) end
	if input_scale == 0 then horizontal = 0 end
	local y_velocity = velocity.y
	if control.jump and math.abs(y_velocity) < 0.05 then
		local pos = self.object:get_pos()
		local foot = pos and position_node({x = pos.x,
			y = pos.y + self._grug_model.collisionbox[2] - 0.1, z = pos.z})
		local node = foot and core.get_node_or_nil(foot)
		local definition = node and core.registered_nodes[node.name]
		if definition and definition.walkable then y_velocity = JUMP_SPEED end
	end
	self.object:set_yaw(0)
	self.object:set_velocity({x = input_x * horizontal, y = y_velocity,
		z = input_z * horizontal})
	self.object:set_acceleration({x = 0, y = -MOUNT_GRAVITY, z = 0})
	set_animation(self, input_scale == 0 and "stand" or "move")
	-- A landing from more than about ten nodes hurts the rider, who stays
	-- mounted; a lethal one ends the ride through the death (this mount gone).
	local pos = self.object:get_pos()
	local drop = pos and track_fall(self, moveresult, pos)
	if drop and drop > 0 and fall_damage(self, self.driver, pos, drop) and
			not self.object:is_valid() then
		return
	end
	-- Ground contact is the engine's collision result of this step (nil only
	-- off-engine: counted as ground).
	if moveresult and not moveresult.touching_ground then
		self._grug_airborne = (self._grug_airborne or 0) + dtime
	else
		self._grug_airborne = 0
	end
	ride_sound(self, "mount_gallop",
		horizontal > tier.speed * 0.5 and self._grug_airborne < AIRBORNE_PAUSE)
end

local function flight_step(self, control, yaw)
	local tier = grug_mounts.TIERS[self._grug_tier]
	local input_x, input_z, input_scale = horizontal_input(control, yaw)
	local vertical = 0
	local climb = tier.vertical_speed or tier.speed
	if control.jump then vertical = climb
	elseif control.sneak then vertical = -climb end
	local pos = self.object:get_pos()
	if pos.y >= grug_mounts.FLIGHT_CEILING and vertical > 0 then vertical = 0 end
	if pos.y > grug_mounts.FLIGHT_CEILING then
		pos.y = grug_mounts.FLIGHT_CEILING
		self.object:set_pos(pos)
	end
	self.object:set_yaw(0)
	self.object:set_acceleration({x = 0, y = 0, z = 0})
	self.object:set_velocity({x = input_x * tier.speed * input_scale,
		y = vertical, z = input_z * tier.speed * input_scale})
	-- In the air a flyer always plays its flight loop, hovering too; on the
	-- ground, idle or moving, it holds its still `ground` frame, level and
	-- without a wing beat or the wing sound (0.45.1, the user's ruling). On
	-- the ground: a walkable node right under the box's bottom (0.1 node) at
	-- its middle. The engine reports no ground contact for a still object, so
	-- the step reads that node itself (one node read a step).
	local floor = node_definition(position_node({x = pos.x,
		y = pos.y + self._grug_model.collisionbox[2] - 0.1, z = pos.z}))
	local grounded = floor and floor.walkable
	set_animation(self, grounded and "ground" or "move")
	ride_sound(self, "mount_wings", not grounded and (input_scale > 0 or vertical ~= 0))
end

-- A boat glides toward the requested velocity (accelerating and braking alike)
-- and floats with its origin on the surface of the water node it sits in. Off
-- the water it falls; the once-per-second contact check then removes it.
local function water_step(self, control, yaw, dtime)
	local tier = grug_mounts.TIERS[self._grug_tier]
	local velocity = self.object:get_velocity() or {x = 0, y = 0, z = 0}
	local input_x, input_z, input_scale = horizontal_input(control, yaw)
	local dx = input_x * tier.speed * input_scale - velocity.x
	local dz = input_z * tier.speed * input_scale - velocity.z
	local change = math.sqrt(dx * dx + dz * dz)
	local limit = tier.speed * BOAT_RESPONSE * dtime
	if change > limit then
		dx, dz = dx * limit / change, dz * limit / change
	end
	local pos = self.object:get_pos()
	local hull = {x = pos.x, y = pos.y - 0.5, z = pos.z}
	local y_velocity, y_acceleration = 0, 0
	if is_water(hull) then
		if is_water({x = pos.x, y = pos.y + 0.5, z = pos.z}) then
			y_velocity = 2
		else
			local surface = math.floor(pos.y) + 0.5
			y_velocity = math.max(-2, math.min(2, (surface - pos.y) * 4))
		end
	else
		y_velocity, y_acceleration = velocity.y, -9.81
	end
	self.object:set_yaw(0)
	self.object:set_velocity({x = velocity.x + dx, y = y_velocity, z = velocity.z + dz})
	self.object:set_acceleration({x = 0, y = y_acceleration, z = 0})
	if input_scale > 0 and y_acceleration == 0 then grug_sounds.play("boat_splash", self.object) end
end

-- Ruling 8: a boat whose own node and the node below hold no water is gone.
function grug_mounts.boat_touches_water(pos)
	return is_water(pos) or is_water({x = pos.x, y = pos.y - 1, z = pos.z})
end

local entity_definition = {
	initial_properties = {
		physical = true,
		collide_with_objects = false,
		pointable = true,
		visual = "sprite",
		textures = {"grug_mobs_blank.png"},
		-- Attachment children inherit the parent's visual transform. Keep the
		-- invisible controller at neutral scale so the rider is never shrunk.
		visual_size = {x = 1, y = 1},
		collisionbox = {-0.7, -0.01, -0.7, 0.7, 1.59, 0.7},
		selectionbox = {-0.7, -0.01, -0.7, 0.7, 3.06, 0.7},
		static_save = false,
		hp_max = 100000,
	},

	on_activate = function(self, staticdata)
		local data = core.deserialize(staticdata or "")
		if type(data) ~= "table" or type(data.owner) ~= "string" or
				type(data.tier) ~= "number" then
			self.object:remove()
			return
		end
		local tier = grug_mounts.TIERS[data.tier]
		local player = core.get_player_by_name(data.owner) or activating_players[data.owner]
		local model = valid_player(player) and grug_mounts.model_for(player, data.tier)
		if not tier or not model then self.object:remove() return end
		self._grug_owner = data.owner
		self._grug_tier = data.tier
		self._grug_model = model
		self.object:set_armor_groups({immortal = 1})
		self.object:set_properties({
			collisionbox = model.collisionbox,
			selectionbox = model.selectionbox,
			stepheight = tier.mode == "land" and 1.01 or 0,
		})
	end,

	get_staticdata = function()
		return ""
	end,

	on_step = function(self, dtime, moveresult)
		local player = self.driver
		if not valid_player(player) then
			if not self._grug_removing then self.object:remove() end
			return
		end
		if player:get_attach() ~= self.object then
			local record = active[self._grug_owner]
			if record and record.object == self.object then
				grug_mounts.dismount(player, nil, true)
			elseif not self._grug_removing then
				self.object:remove()
			end
			return
		end
		local record = active[self._grug_owner]
		if not record or record.object ~= self.object then self.object:remove() return end
		local pos = self.object:get_pos()
		local tier = grug_mounts.TIERS[self._grug_tier]
		-- Water is for boats: a riding or flying mount whose body (its
		-- origin, at its feet) enters a liquid node ends at once, and the
		-- rider stays there, in it: a swimmer in water, in lava under the
		-- engine's own lava damage. This runs before the land step, so a fall
		-- into a liquid deals no mount fall damage.
		if tier.mode ~= "water" and in_liquid(pos) then
			grug_mounts.dismount(player, is_water(pos) and WATER_DISMOUNT or LAVA_DISMOUNT, true)
			return
		end
		-- An enemy town (ruling 2.7), every tier: asked only when the mount
		-- enters another node (the first step asks too), so a rider coming up
		-- from below the town is asked as well. The rider stays where the
		-- mount was; a boat's rider in the water.
		local column_x, column_z = math.floor(pos.x + 0.5), math.floor(pos.z + 0.5)
		local node_y = math.floor(pos.y + 0.5)
		if column_x ~= record.town_x or column_z ~= record.town_z or node_y ~= record.town_y then
			record.town_x, record.town_z, record.town_y = column_x, column_z, node_y
			if grug_mounts.enemy_town_at(grug_factions.get_faction(player), column_x, column_z, node_y) then
				grug_mounts.dismount(player, ENEMY_TOWN_DISMOUNT, true)
				return
			end
			-- The Nether (Round 90), asked at the same node change: a ride
			-- that reaches the band ends there; a boat goes on.
			local _, nether_line = grug_mounts.nether_refusal(tier.mode, pos)
			if nether_line then
				grug_mounts.dismount(player, nether_line, true)
				return
			end
		end
		if tier.mode == "flight" then
			local legal = grug_mounts.flight_state(player, pos)
			if not legal then
				grug_mounts.dismount(player,
					"You crossed the flight boundary and were dismounted.", true)
				return
			end
			record.warning_elapsed = (record.warning_elapsed or 0) + dtime
			if record.warning_elapsed >= WARNING_INTERVAL then
				record.warning_elapsed = 0
				update_warning(player, record, grug_mounts.warning_state(player, pos))
			end
		elseif tier.mode == "water" then
			record.water_elapsed = (record.water_elapsed or 0) + dtime
			if record.water_elapsed >= WATER_CHECK_INTERVAL then
				record.water_elapsed = 0
				if not grug_mounts.boat_touches_water(pos) then
					grug_mounts.dismount(player, "Your boat left the water.", true)
					return
				end
			end
		end
		-- The camera needs the sit pose: a pose change mid-ride would also
		-- reset the eye height, so it is undone here (one table read a step).
		if player_api.get_animation(player).animation ~= "sit" then
			player_api.set_animation(player, "sit", 30)
			grug_mounts.apply_camera(player, self._grug_model)
		end
		local control = player:get_player_control()
		local yaw = player:get_look_horizontal() or self.object:get_yaw() or 0
		orient_rider(self, player, yaw)
		if tier.mode == "flight" then flight_step(self, control, yaw)
		elseif tier.mode == "water" then water_step(self, control, yaw, dtime)
		else land_step(self, control, yaw, dtime, moveresult) end
	end,

	on_punch = function(self, puncher, time_from_last_punch, tool_capabilities, dir)
		local player = self._grug_rider
		if valid_player(player) and player:get_attach() == self.object then
			local wear = player:punch(puncher, time_from_last_punch,
				tool_capabilities, dir)
			-- PlayerRef:punch returns the wear earned by this nested hit. Re-fetch
			-- after the call because callbacks may have changed the wielded stack.
			if type(wear) == "number" and wear > 0 and valid_player(puncher) then
				local stack = puncher:get_wielded_item()
				if stack and not stack:is_empty() then
					stack:add_wear(wear)
					puncher:set_wielded_item(stack)
				end
			end
		end
	end,

	on_death = function(self)
		local player = self.driver
		if valid_player(player) then grug_mounts.dismount(player, nil, false) end
	end,

	on_rightclick = function(self, clicker)
		if clicker == self.driver then grug_mounts.dismount(clicker, "manual", false) end
	end,

	on_deactivate = function(self)
		if self._grug_removing then return end
		local player = self.driver
		if valid_player(player) then grug_mounts.dismount(player, nil, false) end
	end,
}

core.register_entity(ENTITY_NAME, entity_definition)

local visual_definition = {
	initial_properties = {
		physical = false, pointable = false, static_save = false,
		visual = "mesh", mesh = "grug_mounts_horse.b3d",
		textures = {"grug_mobs_blank.png"},
	},
	on_activate = function(self, staticdata)
		local data = core.deserialize(staticdata or "")
		local player = type(data) == "table" and
			core.get_player_by_name(data.owner or "")
		local model = valid_player(player) and grug_mounts.model_for(player, data.tier)
		if not model then self.object:remove() return end
		local rider_size = (player:get_properties() or {}).visual_size or {x = 1, y = 1}
		local seat = model.attach_y * model.visual_size.y
		self.object:set_properties({mesh = model.mesh, textures = model.textures,
			visual_size = {x = model.visual_size.x / rider_size.x,
				y = model.visual_size.y / rider_size.y}})
		-- forced_visible: the rider sees the mount's front half, or the boat's
		-- hull, in first person too (the engine hides a child of the local
		-- player there unless the attachment forces it; Round 45 PT6).
		self.object:set_attach(player, "", {x = (model.attach_x or 0) / rider_size.x,
			y = -seat / rider_size.y, z = (model.attach_z or 0) / rider_size.x},
			{x = 0, y = 0, z = 0}, true)
	end,
	get_staticdata = function() return "" end,
}
core.register_entity(VISUAL_NAME, visual_definition)

-- The rider's camera (catalog `camera`). While attached, the engine puts the
-- camera at the PARENT's position plus the eye height plus the eye offset
-- (camera.cpp Camera::update; the attach position does not count), and the
-- server measures reach from the same eye height (PlayerSAO::getEyePosition).
-- So the first-person height becomes the eye height itself, which keeps the
-- third-person offset inside the engine's clamp (l_object.cpp
-- l_set_eye_offset) on the tallest flyers too. Offsets are in tenths of a
-- node and turn with the rider's look yaw, which the mount follows. Applied
-- after the sit pose (its eye height is replaced here); player_api's next
-- pose change (the dismount's `stand`) brings the standing eye height back.
function grug_mounts.apply_camera(player, model)
	local first, third = model.camera.first, model.camera.third
	player:set_properties({eye_height = first.y})
	-- grug_core's cached eye height follows (combat_ray.lua player_body;
	-- Round 81). The check keeps this file's loads beside the mount
	-- fixtures' partial grug_core stubs working, as ensure_tag above.
	if grug_core.player_body_changed then grug_core.player_body_changed(player) end
	player:set_eye_offset({x = 0, y = 0, z = first.z * 10},
		{x = 0, y = (third.y - first.y) * 10, z = third.z * 10})
end

local function attach(player, object, model, skip_animation)
	local name = player:get_player_name()
	player_api.player_attached[name] = true
	local seat = model.attach_y * model.visual_size.y
	player:set_attach(object, "", {x = 0, y = seat, z = 0},
		{x = 0, y = -math.deg(player:get_look_horizontal() or 0), z = 0})
	if not skip_animation then player_api.set_animation(player, "sit", 30) end
	grug_mounts.apply_camera(player, model)
end

function grug_mounts.spawn_entity(player, tier_id, pos, skip_animation)
	local tier = grug_mounts.TIERS[tier_id]
	local model = grug_mounts.model_for(player, tier_id)
	if not tier or not model then return false, "Mount appearance is unavailable." end
	local name = player:get_player_name()
	-- One ride at a time: one already there ends first (its controller and
	-- visual removed), whichever path summons.
	if active[name] then grug_mounts.dismount(player, nil, true) end
	activating_players[name] = player
	local object = core.add_entity(pos, ENTITY_NAME,
		core.serialize({owner = name, tier = tier_id}))
	activating_players[name] = nil
	if not object then return false, "The mount could not be summoned here." end
	local entity = object:get_luaentity()
	if not entity then object:remove() return false, "The mount failed to activate." end
	entity.driver = player
	entity._grug_rider = player
	active[name] = {object = object, tier = tier_id, flying = tier.mode == "flight",
		mode = tier.mode, model = model}
	attach(player, object, model, skip_animation)
	ensure_tag(player)
	switch_camera(player, "third")
	local visual = core.add_entity(pos, VISUAL_NAME,
		core.serialize({owner = name, tier = tier_id}))
	if not visual then
		grug_mounts.dismount(player, nil, false)
		return false, "The mount appearance failed to activate."
	end
	active[name].visual = visual
	-- A flyer starts in its still ground frame, never the perched `stand`.
	set_animation(entity, tier.mode == "flight" and "ground" or "stand")
	local bonus = math.floor((tier.speed / 4 - 1) * 100 + 0.5)
	grug_core.set_status(player, STATUS_ID, {
		label = tier.name,
		detail = tier.mode == "water" and ("%g nodes/s on water"):format(tier.speed) or
			("+%d%% speed%s"):format(bonus, tier.mode == "flight" and ", flying" or ""),
		kind = "buff", untimed = true,
		variant = tier.mode,
	})
	return true
end

-- A player standing at `pos` (the feet) has a walkable node under the middle
-- or a corner of the player's box (0.3 around the middle, like its width).
local function on_ground(pos)
	for _, offset in ipairs({{0, 0}, {-0.29, -0.29}, {-0.29, 0.29}, {0.29, -0.29}, {0.29, 0.29}}) do
		local floor = node_definition(position_node({x = pos.x + offset[1],
			y = pos.y - 0.1, z = pos.z + offset[2]}))
		if floor and floor.walkable then return true end
	end
	return false
end

-- Places no mount or boat goes (Round 71: an Expedition's box). A guard is
-- fn(player, pos) -> the refusal to show, or nil. Every summon asks here.
local summon_guards = {}

function grug_mounts.register_summon_guard(guard)
	assert(type(guard) == "function", "summon guard must be a function")
	summon_guards[#summon_guards + 1] = guard
end

-- Where tier_id may be summoned for this player right now, or nil and why.
-- `seated`: the player's position is a ride's seat saved at logout
-- (restore.lua), for a boat its origin on the water's surface.
local function summon_position(player, tier_id, seated)
	if grug_core.in_combat(player) then return nil, "You cannot mount while in combat." end
	local tier = grug_mounts.TIERS[tier_id]
	local pos = player:get_pos()
	if not tier or not pos or player:get_hp() <= 0 then
		return nil, "The mount cannot be summoned."
	end
	for index = 1, #summon_guards do
		local refusal = summon_guards[index](player, pos)
		if refusal then return nil, refusal end
	end
	if grug_mounts.enemy_town_at(grug_factions.get_faction(player),
			math.floor(pos.x + 0.5), math.floor(pos.z + 0.5), math.floor(pos.y + 0.5)) then
		return nil, ENEMY_TOWN_REFUSAL
	end
	local nether = grug_mounts.nether_refusal(tier.mode, pos)
	if nether then return nil, nether end
	if tier.mode == "water" then
		-- On a boat the player's position is the boat's, on the water surface:
		-- the water node is the half node below it.
		local record = active[player:get_player_name()]
		if seated or (record and record.mode == "water") then pos.y = pos.y - 0.5 end
		return grug_mounts.boat_surface(pos)
	end
	-- Feet in water, or on its surface (a boat's seat, a swimmer at the top):
	-- only boats.
	if grug_mounts.boat_touches_water(pos) then return nil, WATER_REFUSAL end
	if in_liquid(pos) then return nil, LAVA_REFUSAL end
	-- A ground mount needs the player on solid ground: summoned in the air it
	-- would start at rest and cut a fall short. A flyer may be summoned in a
	-- fall.
	if tier.mode == "land" and not on_ground(pos) then return nil, GROUND_REFUSAL end
	if tier.mode == "flight" then
		local legal = grug_mounts.flight_state(player, pos)
		if not legal then return nil, "Flying mounts are forbidden here." end
		if pos.y > grug_mounts.FLIGHT_CEILING then
			return nil, "The flight ceiling is y = " .. grug_mounts.FLIGHT_CEILING .. "."
		end
		-- Round 67 ruling 23: a flyer may be summoned underground too, but
		-- only where its body fits at the rider's feet (grug_mobs room.lua;
		-- a slab, a stair's lower step or snow beside or under the feet is
		-- footing). The body is tested from the feet up: the flyer's box
		-- reaches 0.1 below its origin, which would leave only 0.4 of
		-- footing. A ground mount keeps the rule above: it fits 1-wide
		-- tunnels and doorways.
		local model = grug_mounts.model_for(player, tier_id)
		local b = model and model.collisionbox
		local body = b and {b[1], math.max(b[2], 0), b[3], b[4], b[5], b[6]}
		if body and grug_mobs.box_blocked(pos, body) then
			-- Round 78 ruling 13: one more try a node higher (a slope, a step
			-- beside the feet), which needs room but no footing; the rider
			-- attaches up there as usual. The same body test, so a ceiling or a
			-- wall (protected or not) still refuses; the column is the same,
			-- so the flight rule above holds; the ceiling is checked again.
			local raised = {x = pos.x, y = pos.y + 1, z = pos.z}
			if raised.y > grug_mounts.FLIGHT_CEILING or
					grug_mobs.box_blocked(raised, body) then
				return nil, FLYER_ROOM_REFUSAL
			end
			return raised
		end
	end
	return pos
end

function grug_mounts.mount(player, tier_id)
	local pos, message = summon_position(player, tier_id)
	if not pos then return false, message end
	return grug_mounts.spawn_entity(player, tier_id, pos)
end

-- The ride saved at logout, summoned again at login (restore.lua) under every
-- rule of a summon: true, or false and the refusal.
function grug_mounts.mount_saved(player, tier_id)
	local pos, message = summon_position(player, tier_id, true)
	if not pos then return false, message end
	return grug_mounts.spawn_entity(player, tier_id, pos)
end

-- The quickbar's button of a tier (grug_quickbar): the active tier's button
-- dismounts. Another tier's button replaces the active mount or boat when
-- that tier may be summoned here; otherwise the current one stays and the
-- refusal is shown.
function grug_mounts.toggle(player, tier_id)
	local name = player:get_player_name()
	local record = active[name]
	if record and record.tier == tier_id then
		return grug_mounts.dismount(player, "manual", false)
	end
	local pos, message = summon_position(player, tier_id)
	local ok = false
	if pos then
		if record then grug_mounts.dismount(player, nil, true) end
		ok, message = grug_mounts.spawn_entity(player, tier_id, pos)
	end
	if not ok and message then grug_core.feed(player, "notice", message, "mount") end
	return ok, message
end

-- Any damage dismounts; a boat's rider stays in the water where the boat was.
-- A fall does not (Round 56 ruling 7: a rider's only fall is a ground
-- mount's landing, fall_damage above). The max-HP clamp is no damage (an
-- expiring pool buff, a gear swap): the rider stays up, also in flight. A
-- boat's rider also stays seated through hazard damage (Round 90 ruling 4:
-- poison water, lava, gas; grug_core.is_hazard_damage): only an attack
-- throws a rider out of a boat. Mounts keep the rule of mounts.md §3.1.
core.register_on_player_hpchange(function(player, hp_change, reason)
	local record = hp_change < 0 and active[player:get_player_name()]
	if record and not (reason and reason.type == "fall") and
			not grug_core.is_max_hp_clamp(reason) and
			not (record.mode == "water" and reason and grug_core.is_hazard_damage(reason)) then
		grug_mounts.dismount(player, nil, record.mode == "water")
	end
end, false)

core.register_on_dieplayer(function(player)
	grug_mounts.dismount(player, nil, true)
end)

-- Logout and shutdown keep the teardown dismount (fix 6a120d54: nothing
-- of the appearance is restored after player_api dropped its records); the
-- ride's tier is saved first, and the next login summons it again
-- (restore.lua; Round 74, user ruling 2026-11-10). The player is set where
-- the mount was, the seat restore.lua summons at. Only a ride sets the key:
-- a shutdown's teardown comes before the leave, which finds no ride.
local LOGOUT_RIDE_KEY = "grug_mounts:logout_ride"
grug_mounts.LOGOUT_RIDE_KEY = LOGOUT_RIDE_KEY

local function teardown(player)
	local record = active[player:get_player_name()]
	if record then player:get_meta():set_int(LOGOUT_RIDE_KEY, record.tier) end
	dismount(player, nil, true, true, true)
end

core.register_on_leaveplayer(teardown)

core.register_on_shutdown(function()
	local names = {}
	for name in pairs(active) do names[#names + 1] = name end
	for _, name in ipairs(names) do
		local player = core.get_player_by_name(name)
		if player then teardown(player) end
	end
end)

grug_classes.register_on_race_chosen(function(player)
	if active[player:get_player_name()] then grug_mounts.dismount(player, nil, true) end
end)

grug_factions.register_on_faction_chosen(function(player)
	if active[player:get_player_name()] then grug_mounts.dismount(player, nil, true) end
end)
